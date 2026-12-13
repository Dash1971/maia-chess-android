"""Execute the actual workflow finalization code against a fake GitHub API."""
import contextlib
import copy
import hashlib
import io
import json
import os
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

import yaml

from validate_channel_draft import assets_snapshot, metadata_digest


class FinalizationTest(unittest.TestCase):
    def execute(self, scenario='valid'):
        source = 'a' * 40
        qualification = 'b' * 64
        repo = 'Dash1971/maia-chess-android-preview'
        apk = {'id': 21, 'name': 'app.apk', 'size': 456, 'digest': 'sha256:' + 'c' * 64}
        qual = {'id': 22, 'name': 'CHANNEL_QUALIFICATION.json', 'size': 100, 'digest': 'sha256:' + qualification}
        release = {'id': 10, 'tag_name': 'v2.9.0-beta.1', 'target_commitish': source,
                   'name': 'Preview', 'body': 'Reviewed notes', 'draft': True, 'prerelease': True,
                   'assets': [apk, qual]}
        baseline = dict(release, id=9, tag_name='v2.8.0-beta.7', draft=False,
                        published_at='2026-12-11T16:00:00Z', assets=[dict(apk, id=20)])
        record = {'schema': 1, 'repository': repo, 'release_id': 10, 'status': 'passed',
                  'source_commit': source, 'qualification_sha256': qualification,
                  'tag': release['tag_name'], 'assets': assets_snapshot(release),
                  'metadata_sha256': metadata_digest(release),
                  'baseline': {'release_id': 9, 'tag': baseline['tag_name'], 'version_code': 2807,
                               'metadata_sha256': metadata_digest(baseline), 'assets': assets_snapshot(baseline)}}
        raw = json.dumps(record).encode()
        validation_hash = hashlib.sha256(raw).hexdigest()
        release['assets'].append({'id': 23, 'name': 'CHANNEL_PUBLICATION.json', 'size': len(raw),
                                  'digest': 'sha256:' + validation_hash})
        env = {'GITHUB_REPOSITORY': repo, 'RELEASE_ID': '10', 'SOURCE_SHA': source,
               'QUALIFICATION_SHA256': qualification, 'VALIDATION_SHA256': validation_hash}
        if scenario == 'stable_destination':
            env['GITHUB_REPOSITORY'] = 'Dash1971/maia-chess-android'
        if scenario == 'source_injection':
            env['SOURCE_SHA'] = source + ';echo invalid'
        if scenario == 'changed_asset':
            release['assets'][0]['digest'] = 'sha256:' + 'd' * 64
        if scenario == 'changed_notes':
            release['body'] = 'Changed since validation'
        if scenario == 'already_public':
            release['draft'] = False
        if scenario == 'changed_validation':
            raw += b' '
        if scenario == 'changed_baseline':
            baseline['body'] = 'Changed since validation'
        calls, mutations = [], []

        def gh(command, **kwargs):
            self.assertEqual(command[:2], ['gh', 'api'])
            args = command[2:]
            calls.append(args)
            if args[0] == '--method':
                self.assertEqual(args[:3], ['--method', 'PATCH', f'repos/{repo}/releases/10'])
                mutations.append(args)
                result = dict(release, draft=False, html_url='https://github.com/' + repo + '/releases/tag/v2.9.0-beta.1')
            elif args[0] == f'repos/{repo}/releases/10':
                result = copy.deepcopy(release)
                if scenario == 'late_asset_change' and sum(c[0] == args[0] for c in calls) > 1:
                    result['assets'][0]['digest'] = 'sha256:' + 'e' * 64
            elif args[0] == f'repos/{repo}/releases/assets/23':
                return SimpleNamespace(returncode=0, stdout=raw, stderr=b'')
            elif args[0] == f'repos/{repo}/git/ref/tags/v2.9.0-beta.1':
                result = {'object': {'type': 'commit', 'sha': 'f' * 40 if scenario == 'changed_tag' else source}}
            elif args[0] == f'repos/{repo}/releases?per_page=100&page=1':
                result = [baseline, release]
            else:
                raise AssertionError('Unexpected external operation: ' + repr(args))
            return SimpleNamespace(returncode=0, stdout=json.dumps(result).encode(), stderr=b'')

        workflow = yaml.safe_load((Path(__file__).resolve().parents[1] / '.github/workflows/publish-qualified-channel.yml').read_text())
        shell = workflow['jobs']['publish']['steps'][0]['run']
        code = shell.split("python3 - <<'PYCODE'\n", 1)[1].rsplit('\nPYCODE', 1)[0]
        error = None
        with patch.dict(os.environ, env, clear=True), patch('subprocess.run', side_effect=gh), contextlib.redirect_stdout(io.StringIO()):
            try:
                exec(compile(code, 'reviewed-workflow-finalization', 'exec'), {})
            except SystemExit as failure:
                error = str(failure)
        return mutations, error

    def test_only_unchanged_qualified_draft_can_be_published(self):
        mutations, error = self.execute()
        self.assertIsNone(error)
        self.assertEqual(len(mutations), 1)

    def test_changed_or_unqualified_state_never_reaches_patch(self):
        for scenario in ('stable_destination', 'source_injection', 'changed_asset', 'changed_notes',
                         'already_public', 'changed_validation', 'changed_baseline', 'changed_tag', 'late_asset_change'):
            with self.subTest(scenario=scenario):
                mutations, error = self.execute(scenario)
                self.assertEqual(mutations, [])
                self.assertIsNotNone(error)


if __name__ == '__main__':
    unittest.main()
