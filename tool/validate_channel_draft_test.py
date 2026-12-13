import copy
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
import zipfile

import yaml

from channel_build import configuration
from validate_channel_draft import (BASE_CHECKS, FEEDS, PREVIEW_CHECKS,
                                    assets_snapshot, check_live_version, metadata_digest,
                                    newest_published, validate_ci_provenance, validate_manifest)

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
            'ci_artifact_id': 456, 'additional_assets': {'CI_PROVENANCE.zip': 'd' * 64},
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

    def test_live_feed_is_ordered_by_publication_and_ignores_empty_drafts(self):
        latest = {'id': 7, 'tag_name': 'v2.8.0-beta.7', 'draft': False,
                  'published_at': '2026-12-11T16:00:00Z', 'assets': [{'name': 'app.apk'}]}
        older = dict(latest, id=8, published_at='2026-12-09T12:00:00Z')
        draft = dict(latest, id=9, draft=True, published_at='2026-12-13T12:00:00Z')
        self.assertEqual(newest_published([older, draft, latest]), latest)
        config = configuration('preview')
        baseline = {'identity': {'name': config['package'], 'versionCode': '2807', 'versionName': '2.8.0-beta.7'}}
        self.assertEqual(check_live_version(record(), latest, baseline, config), 2807)
        for changed_latest, changed_baseline in [
            (dict(latest, tag_name='v2.8.0-beta.8'), baseline),
            (latest, {'identity': dict(baseline['identity'], versionCode='2810')}),
        ]:
            with self.assertRaises(ValueError):
                check_live_version(record(), changed_latest, changed_baseline, config)
        candidate = record()
        candidate['version_code'] = 2807
        with self.assertRaises(ValueError):
            check_live_version(candidate, latest, baseline, config)

    def test_official_ci_digest_binds_unsigned_hash_channel_source_and_version(self):
        candidate = record()
        report = {'status': 'passed', 'channel': 'preview', 'apk_sha256': 'c' * 64,
                  'identity': {'name': candidate['package'], 'versionName': candidate['version_name'], 'versionCode': '2901'}}
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'CI_PROVENANCE.zip'

            def write(info):
                with zipfile.ZipFile(path, 'w') as archive:
                    archive.writestr('apk.json', json.dumps(info))
                    archive.writestr('build-environment.txt', 'source_commit=' + SOURCE + '\nbuild_channel=preview\nrunner_os=Linux\n')
                    archive.writestr('chess-upstream-review.json', '{}')
                return {'id': 456, 'name': 'channel-provenance-preview-' + SOURCE, 'expired': False,
                        'digest': 'sha256:' + hashlib.sha256(path.read_bytes()).hexdigest(),
                        'workflow_run': {'id': 123, 'head_sha': SOURCE}}

            artifact = write(report)
            validate_ci_provenance(path, candidate, artifact)
            with self.assertRaises(ValueError):
                validate_ci_provenance(path, candidate, dict(artifact, digest='sha256:' + 'e' * 64))
            for key, value in [('channel', 'stable'), ('apk_sha256', 'e' * 64)]:
                bad = dict(report, **{key: value})
                with self.subTest(key=key), self.assertRaises(ValueError):
                    validate_ci_provenance(path, candidate, write(bad))
            bad = copy.deepcopy(report)
            bad['identity']['versionCode'] = '2809'
            with self.assertRaises(ValueError):
                validate_ci_provenance(path, candidate, write(bad))

    def test_write_job_cannot_execute_the_supplied_source(self):
        root = Path(__file__).resolve().parents[1]
        workflow = yaml.safe_load((root / '.github/workflows/publish-qualified-channel.yml').read_text())
        jobs = workflow['jobs']
        self.assertEqual(workflow['permissions'], {})
        self.assertEqual(jobs['publish']['permissions'], {'contents': 'write'})
        self.assertEqual(set(jobs), {'publish'})
        self.assertFalse(any('uses' in step for step in jobs['publish']['steps']))
        code = jobs['publish']['steps'][0]['run']
        self.assertNotIn('checkout', code)
        self.assertNotIn('validate_channel_draft.py', code)
        self.assertIn('Source tag changed after validation', code)
        self.assertIn('Refusing to alter a public release', code)
        self.assertIn('Live published baseline changed', code)
        self.assertIn('Local validation hash mismatch', code)


if __name__ == '__main__':
    unittest.main()
