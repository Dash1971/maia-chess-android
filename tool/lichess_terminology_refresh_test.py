import copy
import io
from contextlib import redirect_stderr, redirect_stdout
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import check_lichess_terminology as checker
from check_localization import LOCALES


class TerminologyRefreshTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        base = Path(self.temp.name)
        self.root, self.mobile, self.website = base / 'app', base / 'mobile', base / 'website'
        (self.root / 'docs').mkdir(parents=True)
        for repo in (self.mobile, self.website):
            self.git(repo, 'init', str(repo), outside=True)
        self.reference = {
            'source': 'https://github.com/lichess-org/mobile', 'revision': '',
            'catalog_path': 'lib/l10n/app_{locale}.arb',
            'locale_mapping': {lang: 'pt_BR' if lang == 'pt' else lang for lang in LOCALES},
            'entries': {},
        }
        for local, upstream in [('pieceColor', 'colour'), ('gameCount', 'nbGames')]:
            values = {lang: ('Colour' if lang == 'en' else f'Color-{lang}')
                      if local == 'pieceColor' else f'Games-{lang} {{count}}' for lang in LOCALES}
            self.reference['entries'][local] = {
                'upstream_key': upstream, 'upstream': values,
                'adaptations': {'en': {'value': 'Color', 'reason': 'US English overlay.'}}
                if local == 'pieceColor' else {},
            }
        for lang in LOCALES:
            source = {'upstreamOnly': f'Never imported {lang}'}
            local = {'@@locale': lang, 'unmapped': f'Maia-only {lang}'}
            for key, entry in self.reference['entries'].items():
                source[entry['upstream_key']] = entry['upstream'][lang]
                local[key] = entry['adaptations'].get(lang, {}).get('value', entry['upstream'][lang])
            if lang == 'en':
                source['@nbGames'] = {'placeholders': {'count': {'type': 'int'}}}
                for key in ['unmapped', 'pieceColor', 'gameCount']:
                    local['@' + key] = {'description': key}
                local['@gameCount']['placeholders'] = {'count': {'type': 'int'}}
            self.put(self.mobile / self.reference['catalog_path'].format(
                locale=self.reference['locale_mapping'][lang]), source)
            self.put(self.root / f'lib/l10n/app_{lang}.arb', local)
        self.reference['revision'] = self.commit(self.mobile)
        self.save_reference()

    def git(self, repo, *args, outside=False):
        command = ['git', '-c', 'user.name=Fixture', '-c', 'user.email=fixture@example.invalid']
        if not outside:
            command += ['-C', str(repo)]
        return subprocess.run(command + list(args), check=True, capture_output=True,
                              text=True).stdout.strip()

    def commit(self, repo):
        self.git(repo, 'add', '.')
        self.git(repo, 'commit', '-m', 'Pinned fixture')
        return self.git(repo, 'rev-parse', 'HEAD')

    def put(self, path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')

    def save_reference(self):
        self.put(self.root / 'docs/lichess-terminology.json', self.reference)

    def source(self, lang='en'):
        return self.mobile / self.reference['catalog_path'].format(
            locale=self.reference['locale_mapping'][lang])

    def test_noop_is_empty_and_source_reads_cannot_fetch_or_use_replacements(self):
        original = subprocess.run
        with mock.patch.object(checker.subprocess, 'run', wraps=original) as run:
            patch, report = checker.propose_refresh(self.root, self.mobile)
        self.assertEqual(patch, '')
        self.assertEqual(report['mapped_keys'], 2)
        self.assertEqual(report['changes'], [])
        for call in run.call_args_list:
            self.assertIn('--no-replace-objects', call.args[0])
            self.assertIn('protocol.allow=never', call.args[0])
            self.assertNotIn('fetch', call.args[0])
            self.assertFalse(call.kwargs.get('shell', False))
            self.assertEqual(call.kwargs['env']['GIT_NO_LAZY_FETCH'], '1')
            self.assertEqual(call.kwargs['env']['GIT_NO_REPLACE_OBJECTS'], '1')
        path = self.root / 'lib/l10n/app_en.arb'
        data = json.loads(path.read_text())
        data['pieceColor'] = 'Unreviewed'
        self.put(path, data)
        out, err = io.StringIO(), io.StringIO()
        with (mock.patch.object(checker, '__file__', str(self.root / 'tool/checker.py')),
              mock.patch.object(sys, 'argv', ['checker.py']),
              redirect_stdout(out), redirect_stderr(err)):
            self.assertEqual(checker.main(), 1)
        self.assertEqual(out.getvalue(), '')
        self.assertEqual(err.getvalue(), 'en.pieceColor: differs from reviewed Lichess terminology\n')

    def test_new_pin_proposes_only_mapped_changes_and_preserves_overlay_and_originals(self):
        before = {p: p.read_bytes() for p in self.root.rglob('*') if p.is_file()}
        for lang, value in [('en', 'Updated colour'), ('ja', 'Updated Japanese')]:
            data = json.loads(self.source(lang).read_text())
            data['colour'] = value
            self.put(self.source(lang), data)
        pin = self.commit(self.mobile)
        patch, report = checker.propose_refresh(self.root, self.mobile, revision=pin)
        self.assertIn('Updated Japanese', patch)
        self.assertNotIn('a/lib/l10n/app_en.arb', patch)
        self.assertNotIn('upstreamOnly', patch)
        self.assertEqual(report['sources']['app']['revision'], pin)
        self.assertEqual(report['changes'][0]['retained_adaptation'],
                         self.reference['entries']['pieceColor']['adaptations']['en'])
        self.assertEqual(before, {p: p.read_bytes() for p in self.root.rglob('*') if p.is_file()})

    def test_missing_commit_abbreviated_pin_and_noncommit_are_rejected(self):
        blob = self.git(self.mobile, 'hash-object', '-w', 'lib/l10n/app_en.arb')
        for pin in ['', '0' * 40, self.reference['revision'][:12], blob]:
            with self.subTest(pin=pin), self.assertRaises(ValueError):
                checker.propose_refresh(self.root, self.mobile, revision=pin)

    def test_missing_locale_and_new_missing_key_emit_no_partial_proposal(self):
        for missing_file in [True, False]:
            with self.subTest(missing_file=missing_file):
                path = self.source('ja')
                original = path.read_bytes()
                if missing_file:
                    path.unlink()
                else:
                    data = json.loads(original)
                    data.pop('colour')
                    self.put(path, data)
                pin = self.commit(self.mobile)
                result = subprocess.run(
                    [sys.executable, str(Path(checker.__file__)), '--root', str(self.root),
                     '--propose-refresh', '--mobile-repo', str(self.mobile), '--revision', pin],
                    capture_output=True, text=True,
                )
                self.assertEqual(result.returncode, 1)
                self.assertEqual(result.stdout, '')
                self.assertIn('error', json.loads(result.stderr))
                path.write_bytes(original)
                self.commit(self.mobile)

    def test_only_previously_documented_missing_translation_uses_fallback(self):
        path = self.source('hi')
        data = json.loads(path.read_text())
        data.pop('colour')
        self.put(path, data)
        self.reference['revision'] = self.commit(self.mobile)
        entry = self.reference['entries']['pieceColor']
        entry['upstream']['hi'] = None
        entry['adaptations']['hi'] = {'value': 'Native fallback', 'reason': 'Missing upstream Hindi.'}
        local = self.root / 'lib/l10n/app_hi.arb'
        catalog = json.loads(local.read_text())
        catalog['pieceColor'] = 'Native fallback'
        self.put(local, catalog)
        self.save_reference()
        patch, report = checker.propose_refresh(self.root, self.mobile)
        self.assertEqual(patch, '')
        self.assertEqual(report['reviewed_missing_translations'], [
            {'key': 'pieceColor', 'locale': 'hi', 'reason': 'Missing upstream Hindi.'},
        ])

    def test_formatted_changes_and_placeholder_types_require_review(self):
        original = json.loads(self.source().read_text())
        for value, kind in [('{other}', 'renamed'), ('{count, plural, other{broken}', 'invalid ICU'),
                            ('Changed {count}', 'compatible but unreviewed'), (None, 'type')]:
            with self.subTest(kind=kind):
                data = copy.deepcopy(original)
                if value is None:
                    data['@nbGames']['placeholders']['count']['type'] = 'String'
                else:
                    data['nbGames'] = value
                self.put(self.source(), data)
                pin = self.commit(self.mobile)
                with self.assertRaisesRegex(ValueError, 'placeholder|ICU'):
                    checker.propose_refresh(self.root, self.mobile, revision=pin)

    def test_replacement_ref_cannot_spoof_the_pinned_catalogs(self):
        old = self.reference['revision']
        data = json.loads(self.source().read_text())
        data['colour'] = 'Spoofed source'
        self.put(self.source(), data)
        new = self.commit(self.mobile)
        self.git(self.mobile, 'replace', old, new)
        patch, _ = checker.propose_refresh(self.root, self.mobile)
        self.assertEqual(patch, '')

    def test_website_module_locale_xml_and_missing_fallback_are_explicit(self):
        config = {'source': 'https://github.com/lichess-org/lila',
                  'revision': '', 'catalog_path': 'translation/dest/{module}/{locale}.xml',
                  'english_source_path': 'translation/source/{module}.xml',
                  'locale_mapping': {lang: ('source' if lang == 'en' else lang + '-REGION')
                                     for lang in LOCALES}}
        for key, module in [('webPawn', 'nvui'), ('webDate', 'search')]:
            values = {lang: f'{module}-{lang}' for lang in LOCALES}
            self.reference['entries'][key] = {'source': 'website', 'module': module,
                                             'upstream_key': 'item', 'upstream': values,
                                             'adaptations': {}}
            for lang in LOCALES:
                path = (config['english_source_path'] if lang == 'en' else config['catalog_path'])
                path = self.website / path.format(module=module, locale=config['locale_mapping'][lang])
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(f'<resources><string name="item">{values[lang]}</string></resources>')
                local = self.root / f'lib/l10n/app_{lang}.arb'
                data = json.loads(local.read_text())
                data[key] = values[lang]
                if lang == 'en':
                    data['@' + key] = {'description': key}
                self.put(local, data)
        config['revision'] = self.commit(self.website)
        self.reference['website_reference'] = config
        self.save_reference()
        with self.assertRaisesRegex(ValueError, 'Website mappings require'):
            checker.propose_refresh(self.root, self.mobile)
        patch, report = checker.propose_refresh(self.root, self.mobile, website_repo=self.website)
        self.assertEqual(patch, '')
        self.assertEqual(report['sources']['website']['revision'], config['revision'])
        with self.assertRaisesRegex(ValueError, 'full commit SHAs'):
            checker.propose_refresh(self.root, self.mobile, website_repo=self.website,
                                    website_revision='')
        path = self.website / config['english_source_path'].format(module='nvui')
        path.write_text('<resources><plurals name="item"><item quantity="one">x</item></plurals></resources>')
        pin = self.commit(self.website)
        with self.assertRaisesRegex(ValueError, 'XML plural/markup'):
            checker.propose_refresh(self.root, self.mobile, website_repo=self.website,
                                    website_revision=pin)


if __name__ == '__main__':
    unittest.main()
