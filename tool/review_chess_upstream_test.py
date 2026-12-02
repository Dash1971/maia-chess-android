"""Offline review/parser/publication/reproduction tests and executable build hooks."""
import copy
from datetime import datetime, timedelta, timezone
from io import BytesIO
import json
import os
import re
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import review_chess_upstream as review

ROOT = Path(__file__).resolve().parents[1]
NOW = datetime(2026, 12, 2, 12, tzinfo=timezone.utc)
UPSTREAM = 'e' * 40


def package(name, version):
    return {'version': version, 'published': '2026-11-05T09:00:00Z',
            'pubspec': {'name': name, 'version': version,
                        'environment': {'sdk': '>=3.7.0 <4.0.0'}}}


def metadata(name):
    latest = package(name, '11.1.0' if name == 'chessground' else '0.15.0')
    return {'name': name, 'latest': latest,
            'versions': [package(name, '0.1.0'), latest, package(name, '99.0.0-dev.1')]}


class ReviewTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name) / 'source'
        self.root.mkdir()
        self.original = {}
        for name in review.INPUTS:
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            self.original[name] = (ROOT / name).read_bytes()
        # Keep realistic scoped formats, but make scenarios independent of future
        # app upgrades and the channel's current installed versions.
        contents = {name: data.decode() for name, data in self.original.items()}
        review.pins(contents)
        contents[review.INPUTS[2]] = re.sub(r'^version:.*$', 'version: 10.1.1', contents[review.INPUTS[2]], flags=re.M)
        for name, value in [('chessground', '10.1.1'), ('dartchess', '0.13.1')]:
            block = review.section(review.section(contents['pubspec.lock'], 'packages'), name, 2)
            changed = re.sub(r'^    version:.*$', '    version: "' + value + '"', block, flags=re.M)
            contents['pubspec.lock'] = contents['pubspec.lock'].replace(block, changed, 1)
        self.original = {name: text.encode() for name, text in contents.items()}
        for name, data in self.original.items():
            (self.root / name).write_bytes(data)
        (self.root / '.gitignore').write_text('/release-checks/\n')
        subprocess.run(['git', 'init', '-q', str(self.root)], check=True)
        subprocess.run(['git', '-C', str(self.root), 'add', '.'], check=True)
        self.commit()
        self.source = review.source_snapshot(self.root)
        self.calls = []

    def commit(self):
        subprocess.run(['git', '-C', str(self.root), '-c', 'user.name=Review test',
                        '-c', 'user.email=review@example.invalid', 'commit', '-qm',
                        'Synthetic review fixture', '--allow-empty'], check=True)

    def get(self, url):
        self.calls.append(url)
        if url == review.REF_URL:
            return json.dumps({'object': {'type': 'commit', 'sha': UPSTREAM}}).encode()
        if url.endswith('/' + UPSTREAM + '/pubspec.yaml'):
            return b'name: lichess_mobile\ndependencies:\n  chessground: ^11.1.0\n  dartchess: ^0.15.0\ndev_dependencies:\n  unused: any\n'
        return json.dumps(metadata(url.rsplit('/', 1)[-1])).encode()

    def receipt(self, reasons=None, source=None):
        return review.review(source or self.source, self.get, reasons, NOW)

    def test_real_pin_formats_are_scoped_and_include_all_input_hashes(self):
        self.assertEqual(set(self.source['pins']), set(review.PACKAGES))
        self.assertEqual(set(self.source['inputs_sha256']), set(review.INPUTS))
        self.assertTrue(self.source['clean'])
        self.assertEqual(review.source_snapshot(self.root, self.source['commit']), self.source)

    def test_quoted_scalars_inline_comments_and_unrelated_versions(self):
        data = {name: value.decode() for name, value in self.original.items()}
        data['pubspec.lock'] = data['pubspec.lock'].replace('    version: "0.13.1"', '    version: "0.13.1" # pinned')
        data['pubspec.yaml'] += '\nother:\n  dartchess: 999.0.0\n'
        self.assertEqual(review.pins(data), self.source['pins'])

    def test_malformed_duplicate_or_disagreeing_local_pins_fail(self):
        original = {name: value.decode() for name, value in self.original.items()}
        mutations = [
            (review.INPUTS[2], original[review.INPUTS[2]] + '\nversion: 99.0.0\n'),
            (review.INPUTS[2], original[review.INPUTS[2]].replace('version: 10.1.1', 'version: broken')),
            ('pubspec.lock', original['pubspec.lock'].replace('source: path', 'source: hosted')),
            ('pubspec.lock', original['pubspec.lock'].replace('https://pub.dev', 'https://mirror.invalid')),
            ('pubspec.yaml', original['pubspec.yaml'].replace('path: third_party/chessground', 'path: elsewhere')),
        ]
        for name, value in mutations:
            with self.subTest(name=name), self.assertRaises(ValueError):
                review.pins({**original, name: value})

    def test_latest_stable_ignores_prereleases_and_retracted_versions(self):
        data = metadata('dartchess')
        data['latest'] = package('dartchess', '99.0.0-dev.1')
        data['versions'].append({**package('dartchess', '90.0.0'), 'retracted': True})
        result = review.latest_stable(data, 'dartchess')
        self.assertEqual(result['version'], '0.15.0')
        self.assertIn('sdk', result['environment'])
        self.assertIn('/0.15.0/changelog', result['changelog'])

    def test_malformed_pub_dates_sdk_name_and_versions_are_unavailable(self):
        changes = [lambda d: d['versions'].append('malformed'), lambda d: d.update(name='wrong'), lambda d: d.update(versions=[]),
                   lambda d: d['versions'][1].update(published='not a date'),
                   lambda d: d['versions'][1]['pubspec'].pop('environment'),
                   lambda d: d['versions'][1]['pubspec'].update(version='wrong')]
        for change in changes:
            data = metadata('dartchess'); change(data)
            with self.subTest(change=change), self.assertRaises((ValueError, KeyError)):
                review.latest_stable(data, 'dartchess')

    def test_outdated_is_explicit_but_not_a_latest_only_source_build_gate(self):
        report = self.receipt()
        self.assertEqual(report['status'], 'OUTDATED')
        for row in report['packages'].values():
            self.assertEqual(row['status'], 'OUTDATED')
            self.assertEqual(row['decision'], 'upgrade_required')
        review.validate_receipt(report, self.source, now=NOW)
        self.assertEqual(len(self.calls), 4)

    def test_lichess_floor_detects_gap_even_when_pub_matches_installed(self):
        self.assertEqual(review.package_status('10.1.1', '10.1.1', '^11.1.0'), 'OUTDATED')
        self.assertEqual(review.package_status('11.2.0', '11.1.0', '^11.1.0'), 'CURRENT')
        self.assertEqual(review.package_status('11.1.0-rc.1', '11.1.0', '^11.1.0'), 'OUTDATED')
        self.assertEqual(review.package_status('11.2.0-rc.1', '11.1.0', '^11.1.0'), 'PRERELEASE')

    def test_timeout_malformed_and_unsupported_lichess_source_fail_closed(self):
        for get in [lambda _: (_ for _ in ()).throw(TimeoutError()), lambda _: b'not json',
                    lambda url: b'dependencies:\n  chessground:\n    git: upstream\n' if url.endswith('pubspec.yaml') else self.get(url)]:
            report = review.review(self.source, get, now=NOW)
            self.assertEqual(report['status'], 'UNAVAILABLE')
            self.assertIn('source', report['unavailable'])
            with self.assertRaises(ValueError):
                review.validate_receipt(report, self.source, now=NOW)

    def test_publication_requires_deferral_only_for_outdated_packages(self):
        with self.assertRaisesRegex(ValueError, 'rationale'):
            review.validate_receipt(self.receipt(), self.source, publication=True, now=NOW)
        approved = self.receipt({'chessground': 'Pending qualified upgrade.', 'dartchess': 'Pending qualified upgrade.'})
        review.validate_receipt(approved, self.source, publication=True, now=NOW)
        current = copy.deepcopy(self.source)
        current['pins'] = {'chessground': '11.1.0', 'dartchess': '0.15.0'}
        report = self.receipt(source=current)
        self.assertTrue(all(row['rationale'] is None for row in report['packages'].values()))
        review.validate_receipt(report, current, publication=True, now=NOW)

    def test_historical_receipt_reproduces_but_cannot_qualify_new_release(self):
        report = self.receipt({'chessground': 'Deferred for qualification.', 'dartchess': 'Deferred for qualification.'})
        later = NOW + timedelta(days=7)
        review.validate_receipt(report, self.source, now=later)
        with self.assertRaisesRegex(ValueError, '24 hours'):
            review.validate_receipt(report, self.source, publication=True, now=later)
        with self.assertRaisesRegex(ValueError, 'future'):
            review.validate_receipt(report, self.source, now=NOW - timedelta(minutes=6))
        report['mode'] = 'historical_reproduction'
        with self.assertRaisesRegex(ValueError, 'original live'):
            review.validate_receipt(report, self.source, publication=True, now=NOW)

    def test_reproduction_rejects_pin_hash_commit_and_dirty_source_changes(self):
        report = self.receipt()
        for key, value in [('commit', 'a' * 40), ('pins', {'chessground': '11.1.0', 'dartchess': '0.15.0'}),
                           ('inputs_sha256', {}), ('clean', False)]:
            changed = {**self.source, key: value}
            with self.subTest(key=key), self.assertRaises(ValueError):
                review.validate_receipt(report, changed, now=NOW)
        path = self.root / 'pubspec.lock'
        path.write_bytes(path.read_bytes() + b'\n# changed source\n')
        self.assertFalse(review.source_snapshot(self.root)['clean'])

    def test_receipt_rejects_incomplete_or_inconsistent_source_metadata(self):
        mutations = [lambda d: d['sources'].clear(), lambda d: d['lichess'].update(commit='bad'),
                     lambda d: d['packages']['dartchess']['latest_stable'].update(version='99.0.0-dev'),
                     lambda d: d['packages']['dartchess'].update(status='CURRENT'),
                     lambda d: d.update(status='REVIEWED')]
        for change in mutations:
            report = self.receipt(); change(report)
            with self.subTest(change=change), self.assertRaises(ValueError):
                review.validate_receipt(report, self.source, now=NOW)

    def test_bounded_http_fetch_uses_timeout_and_rejects_oversize(self):
        with patch.object(review, 'urlopen', return_value=BytesIO(b'{}')) as request:
            self.assertEqual(review.fetch(review.REF_URL), b'{}')
            self.assertEqual(request.call_args.kwargs['timeout'], 10)
        with patch.object(review, 'urlopen', return_value=BytesIO(b'x' * (review.MAX_BYTES + 1))):
            with self.assertRaisesRegex(ValueError, 'size limit'):
                review.fetch(review.REF_URL)

    def test_cli_live_and_explicit_reproduction_do_not_touch_build_inputs(self):
        output = self.root / 'release-checks/review.json'
        with patch.dict(os.environ, {}, clear=True), patch.object(review, 'fetch', side_effect=self.get):
            self.assertEqual(review.main(['--root', str(self.root), '--output', str(output)]), 0)
        with patch.object(review, 'fetch', side_effect=AssertionError('offline route fetched network')):
            self.assertEqual(review.main(['--root', str(self.root), '--reproduce', str(output)]), 0)
            self.assertEqual(review.main(['--root', str(self.root), '--reproduce', str(output), '--require-decisions']), 1)
        self.assertEqual({name: (self.root / name).read_bytes() for name in review.INPUTS}, self.original)

    def test_cli_unavailable_and_missing_release_rationale_are_nonzero(self):
        output = self.root / 'release-checks/review.json'
        with patch.dict(os.environ, {}, clear=True), patch.object(review, 'fetch', side_effect=TimeoutError()):
            self.assertEqual(review.main(['--root', str(self.root), '--output', str(output)]), 1)
        self.assertEqual(json.loads(output.read_text())['status'], 'UNAVAILABLE')
        with patch.dict(os.environ, {}, clear=True), patch.object(review, 'fetch', side_effect=self.get):
            self.assertEqual(review.main(['--root', str(self.root), '--output', str(output), '--require-decisions']), 1)

    def test_supported_release_wrapper_runs_review_before_any_flutter(self):
        bin_dir = Path(self.temporary.name) / 'bin'; bin_dir.mkdir()
        trace = Path(self.temporary.name) / 'calls'
        tools = self.root / 'tool'; tools.mkdir(exist_ok=True)
        wrapper = tools / 'build_android_release.sh'
        wrapper.write_bytes((ROOT / 'tool/build_android_release.sh').read_bytes())
        commands = {'python3': '#!/bin/sh\nprintf "python:%s\\n" "${1##*/}" >> "$CALLS"\ncase "${1##*/}" in review_chess_upstream.py) exit "${FAKE_REVIEW_EXIT:-0}";; esac\n',
                    'flutter': '#!/bin/sh\nprintf "flutter:%s\\n" "$*" >> "$CALLS"\n',
                    'dart': '#!/bin/sh\nexit 0\n', 'cp': '#!/bin/sh\nexit 0\n'}
        for name, source in commands.items():
            path = bin_dir / name; path.write_text(source); path.chmod(0o755)
        env = {**os.environ, 'PATH': str(bin_dir) + os.pathsep + '/usr/bin:/bin',
               'FLUTTER_BIN': 'flutter', 'DART_BIN': str(bin_dir / 'dart'),
               'SOURCE_DATE_EPOCH': '123', 'CALLS': str(trace)}
        for exit_code in (0, 1):
            trace.write_text(''); env['FAKE_REVIEW_EXIT'] = str(exit_code)
            result = subprocess.run(['sh', str(wrapper)], env=env, capture_output=True)
            calls = trace.read_text().splitlines()
            self.assertIn('python:review_chess_upstream.py', calls)
            if exit_code:
                self.assertNotEqual(result.returncode, 0)
                self.assertFalse(any(call.startswith('flutter:') for call in calls))
            else:
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertLess(calls.index('python:review_chess_upstream.py'), next(i for i, call in enumerate(calls) if call.startswith('flutter:')))

    def test_official_ci_requires_decisions_and_reuses_receipt_outside_apk(self):
        workflow = (ROOT / '.github/workflows/checks.yml').read_text()
        self.assertIn('--require-decisions', workflow)
        self.assertIn('inputs.chessground_rationale', workflow)
        self.assertIn('inputs.dartchess_rationale', workflow)
        self.assertIn('MAIA_CHESS_REVIEW_RECEIPT', workflow)
        self.assertLess(workflow.index('--require-decisions'), workflow.index('- name: Build release APK'))
        self.assertNotIn('chess-upstream-review', (ROOT / 'pubspec.yaml').read_text())


if __name__ == '__main__':
    unittest.main()
