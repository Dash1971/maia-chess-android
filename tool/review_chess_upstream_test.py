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
        vendor = review.yaml_document(contents[review.INPUTS[2]])
        vendor['version'] = '10.1.1'
        lock = review.yaml_document(contents['pubspec.lock'])
        for name, value in [('chessground', '10.1.1'), ('dartchess', '0.13.1')]:
            lock['packages'][name]['version'] = value
        import yaml
        contents[review.INPUTS[2]] = yaml.safe_dump(vendor)
        contents['pubspec.lock'] = yaml.safe_dump(lock)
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
        if url.endswith('/pubspec.yaml'):
            return b'name: lichess_mobile\ndependencies:\n  chessground: ^11.1.0\n  dartchess: ^0.15.0\ndev_dependencies:\n  unused: any\n'
        return json.dumps(metadata(url.rsplit('/', 1)[-1])).encode()

    def receipt(self, reasons=None, source=None):
        return review.review(source or self.source, self.get, reasons, NOW)

    def test_real_pin_formats_are_scoped_and_include_all_input_hashes(self):
        self.assertEqual(set(self.source['pins']), set(review.PACKAGES))
        self.assertEqual(set(self.source['inputs_sha256']), set(review.INPUTS))
        self.assertTrue(self.source['clean'])
        self.assertEqual(review.source_snapshot(self.root, self.source['commit']), self.source)

    def test_malformed_or_mismatched_local_pin_is_unavailable(self):
        original = dict(self.original)
        for raw in (b'version: [', original[review.INPUTS[2]].replace(b'10.1.1', b'99.0.0')):
            with self.subTest(raw=raw), self.assertRaises((ValueError, KeyError, TypeError)):
                review.pins({**original, review.INPUTS[2]: raw})

    def test_latest_stable_ignores_prereleases_and_retracted_versions(self):
        data = metadata('dartchess')
        data['latest'] = package('dartchess', '99.0.0-dev.1')
        data['versions'].append({**package('dartchess', '90.0.0'), 'retracted': True})
        result = review.latest_stable(data, 'dartchess')
        self.assertEqual(result['version'], '0.15.0')
        self.assertIn('sdk', result['environment'])
        self.assertIn('/0.15.0/changelog', result['changelog'])
        data['versions'][1]['published'] = None
        report = review.review(self.source, lambda url: json.dumps(data).encode() if url.endswith('/dartchess') else self.get(url), now=NOW)
        self.assertEqual(report['status'], 'UNAVAILABLE')

    def test_outdated_is_explicit_but_not_a_latest_only_source_build_gate(self):
        report = self.receipt()
        self.assertEqual(report['status'], 'OUTDATED')
        for row in report['packages'].values():
            self.assertEqual(row['status'], 'OUTDATED')
        review.validate_receipt(report, self.source, now=NOW)
        self.assertEqual(len(self.calls), 5)
        self.assertEqual(report['lichess']['commit'], self.source['lichess_baseline'])
        self.assertEqual(report['current_main']['commit'], UPSTREAM)

    def test_timeout_malformed_and_unsupported_lichess_source_fail_closed(self):
        for get in [lambda _: (_ for _ in ()).throw(TimeoutError()), lambda _: b'not json',
                    lambda url: b'dependencies:\n  chessground:\n    git: upstream\n' if url.endswith('pubspec.yaml') else self.get(url)]:
            report = review.review(self.source, get, now=NOW)
            self.assertEqual(report['status'], 'UNAVAILABLE')
            self.assertIn('source', report['unavailable'])
            with self.assertRaises(ValueError):
                review.validate_receipt(report, self.source, now=NOW)

    def test_current_main_is_observed_without_moving_pinned_compatibility(self):
        def get(url):
            if '/' + UPSTREAM + '/pubspec.yaml' in url:
                return b'dependencies: {chessground: {git: newer-main}, dartchess: ">=9.0.0 <10.0.0"}'
            return self.get(url)
        report = review.review(self.source, get, now=NOW)
        self.assertEqual(report['status'], 'OUTDATED')
        self.assertEqual(report['packages']['chessground']['lichess_constraint'], '^11.1.0')
        self.assertEqual(report['current_main']['dependencies']['chessground'], {'git': 'newer-main'})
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

    def test_optional_main_outage_does_not_block_pinned_pub_publication_review(self):
        for unavailable in (review.REF_URL, f'https://raw.githubusercontent.com/lichess-org/mobile/{UPSTREAM}/pubspec.yaml'):
            for malformed in (False, True):
                with self.subTest(source=unavailable, malformed=malformed):
                    def get(url):
                        if url == unavailable:
                            if malformed:
                                return b'not: ['
                            raise TimeoutError()
                        return self.get(url)
                    report = review.review(self.source, get, {
                        'chessground': 'Pending qualified upgrade.',
                        'dartchess': 'Pending qualified upgrade.',
                    }, now=NOW)
                    self.assertEqual(report['status'], 'OUTDATED')
                    self.assertEqual(report['current_main']['status'], 'UNAVAILABLE')
                    self.assertEqual(report['current_main']['source'], unavailable)
                    self.assertEqual(len(report['sources']), 3)
                    review.validate_receipt(report, self.source, publication=True, now=NOW)
                    report['sources'].pop('https://pub.dev/api/packages/dartchess')
                    with self.assertRaises(ValueError):
                        review.validate_receipt(report, self.source, publication=True, now=NOW)

    def test_historical_receipt_reproduces_but_cannot_qualify_new_release(self):
        report = self.receipt({'chessground': 'Deferred for qualification.', 'dartchess': 'Deferred for qualification.'})
        later = NOW + timedelta(days=7)
        review.validate_receipt(report, self.source, now=later)
        with self.assertRaisesRegex(ValueError, '24 hours'):
            review.validate_receipt(report, self.source, publication=True, now=later)
        with self.assertRaisesRegex(ValueError, 'future'):
            review.validate_receipt(report, self.source, now=NOW - timedelta(minutes=6))
        report['sources'].clear()
        with self.assertRaisesRegex(ValueError, 'source hashes'):
            review.validate_receipt(report, self.source, now=later)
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

    def test_cli_warns_for_ordinary_unavailable_but_release_requires_review(self):
        output = self.root / 'release-checks/review.json'
        with patch.dict(os.environ, {}, clear=True), patch.object(review, 'fetch', side_effect=TimeoutError()):
            self.assertEqual(review.main(['--root', str(self.root), '--output', str(output)]), 0)
            self.assertEqual(review.main(['--root', str(self.root), '--output', str(output), '--require-decisions']), 1)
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
               'SOURCE_DATE_EPOCH': '123', 'CALLS': str(trace),
               'MAIA_OPERATOR_PYTHON': str(bin_dir / 'python3')}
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
        self.assertLess(workflow.index('Install pinned review tools'), workflow.index('--require-decisions'))
        self.assertIn('MAIA_OPERATOR_PYTHON', workflow)
        self.assertIn('inputs.chessground_rationale', workflow)
        self.assertIn('inputs.dartchess_rationale', workflow)
        self.assertIn('MAIA_CHESS_REVIEW_RECEIPT', workflow)
        self.assertLess(workflow.index('--require-decisions'), workflow.index('- name: Build release APK'))
        self.assertNotIn('chess-upstream-review', (ROOT / 'pubspec.yaml').read_text())


if __name__ == '__main__':
    unittest.main()
