import copy
from pathlib import Path
import unittest

import yaml

from channel_build import configuration
from validate_channel_draft import (BASE_CHECKS, FEEDS, PREVIEW_CHECKS,
                                    assets_snapshot, metadata_digest, validate_manifest)

SOURCE = 'a' * 40
APK_HASH = 'b' * 64


def record(channel='preview'):
    config = configuration(channel)
    names = BASE_CHECKS | (PREVIEW_CHECKS if channel == 'preview' else set())
    version = '2.9.0-beta.1' + ('-dev' if channel == 'dev' else '')
    return {'schema': 1, 'channel': channel, 'source_repository': 'Dash1971/maia-chess-android',
            'source_commit': SOURCE, 'version_name': version, 'version_code': 2901, 'tag': 'v' + version,
            'apk': {'name': 'Mobile-Maia-v' + version + '.apk', 'sha256': APK_HASH, 'bytes': 123},
            'package': config['package'], 'signer_sha256': config['signer_sha256'],
            'model_sha256': config['model_sha256'],
            'canonical_unsigned_sha256': 'c' * 64, 'independent_unsigned_sha256': 'c' * 64,
            'ci_run_id': 123,
            'checks': {name: {'status': 'passed', 'source_commit': SOURCE,
                             'signed_apk_sha256': APK_HASH} for name in names}}


class ChannelDraftTest(unittest.TestCase):
    def test_preview_requires_complete_source_and_apk_bound_evidence(self):
        self.assertEqual(validate_manifest(record(), FEEDS['preview'], SOURCE), 'preview')
        for check in BASE_CHECKS | PREVIEW_CHECKS:
            for field, value in [('status', 'pending'), ('source_commit', 'd' * 40),
                                 ('signed_apk_sha256', 'e' * 64)]:
                candidate = record()
                candidate['checks'][check][field] = value
                with self.subTest(check=check, field=field), self.assertRaises(ValueError):
                    validate_manifest(candidate, FEEDS['preview'], SOURCE)

    def test_dev_preserves_its_lighter_qualification(self):
        candidate = record('dev')
        for field in ('canonical_unsigned_sha256', 'independent_unsigned_sha256', 'ci_run_id'):
            del candidate[field]
        self.assertEqual(validate_manifest(candidate, FEEDS['dev'], SOURCE), 'dev')

    def test_stable_and_cross_channel_destinations_are_rejected(self):
        for repo in ('Dash1971/maia-chess-android', FEEDS['dev'], 'someone/preview'):
            with self.subTest(repo=repo), self.assertRaises(ValueError):
                validate_manifest(record(), repo, SOURCE)

    def test_original_identities_cannot_be_substituted(self):
        for channel in FEEDS:
            for field in ('package', 'signer_sha256', 'model_sha256'):
                candidate = record(channel)
                candidate[field] = 'wrong'
                with self.subTest(channel=channel, field=field), self.assertRaises(ValueError):
                    validate_manifest(candidate, FEEDS[channel], SOURCE)

    def test_source_version_tag_and_unsigned_pair_must_agree(self):
        for field, value in [('source_commit', 'd' * 40), ('source_repository', 'wrong/repo'),
                             ('version_code', 2807), ('version_code', True), ('tag', 'v2.8.0'),
                             ('independent_unsigned_sha256', 'd' * 64), ('ci_run_id', False)]:
            candidate = record()
            candidate[field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                validate_manifest(candidate, FEEDS['preview'], SOURCE)

    def test_paths_and_malformed_hashes_cannot_be_asset_names(self):
        for value in ('../app.apk', '/app.apk', 'app\n.apk', 'app.apk/other'):
            candidate = record()
            candidate['apk']['name'] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                validate_manifest(candidate, FEEDS['preview'], SOURCE)
        candidate = record()
        candidate['apk']['sha256'] = 'not-a-hash'
        with self.assertRaises(ValueError):
            validate_manifest(candidate, FEEDS['preview'], SOURCE)

    def test_draft_mutations_change_the_publication_snapshot(self):
        release = {'id': 1, 'tag_name': 'v2.9.0-beta.1', 'name': 'Preview', 'body': 'Notes',
                   'draft': True, 'prerelease': True, 'target_commitish': SOURCE,
                   'assets': [{'id': 2, 'name': 'app.apk', 'size': 123, 'digest': 'sha256:' + APK_HASH}]}
        changed = copy.deepcopy(release)
        changed['assets'][0]['id'] = 3
        self.assertNotEqual(assets_snapshot(release), assets_snapshot(changed))
        changed = copy.deepcopy(release)
        changed['body'] = 'Changed after review'
        self.assertNotEqual(metadata_digest(release), metadata_digest(changed))

    def test_write_job_cannot_execute_the_supplied_source(self):
        root = Path(__file__).resolve().parents[1]
        workflow = yaml.safe_load((root / '.github/workflows/publish-qualified-channel.yml').read_text())
        jobs = workflow['jobs']
        self.assertEqual(workflow['permissions'], {})
        self.assertEqual(jobs['validate']['permissions'], {'contents': 'read'})
        self.assertEqual(jobs['publish']['permissions'], {'contents': 'write'})
        self.assertEqual(jobs['publish']['needs'], 'validate')
        self.assertFalse(any('uses' in step for step in jobs['publish']['steps']))
        code = jobs['publish']['steps'][0]['run']
        self.assertNotIn('checkout', code)
        self.assertNotIn('validate_channel_draft.py', code)
        self.assertIn('Source tag changed after validation', code)
        self.assertIn('Refusing to alter a public release', code)


if __name__ == '__main__':
    unittest.main()
