"""Exercise docs-only classification with actual Git histories and CI outcomes."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import ci_changes as ci


class ChangesTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.root = Path(self.temporary.name)
        self.git('init', '-q', '-b', 'main')
        self.git('config', 'user.name', 'CI test')
        self.git('config', 'user.email', 'ci@example.invalid')
        self.write('README.md', '# Readme\n')
        self.write('lib/main.dart', 'original\n')
        self.write('pubspec.yaml', 'flutter:\n  assets:\n    - THIRD_PARTY_NOTICES.md\n')
        self.base = self.commit()

    def git(self, *args):
        return ci.git(self.root, *args).decode().strip()

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)

    def commit(self):
        self.git('add', '-A')
        self.git('commit', '-qm', 'Test change')
        return self.git('rev-parse', 'HEAD')

    def push_result(self, base=None):
        head = self.git('rev-parse', 'HEAD')
        return ci.classify(self.root, 'push',
                           {'before': base or self.base, 'after': head}, head)

    def test_readme_and_new_guide_use_lightweight_checks(self):
        self.write('README.md', '# Updated\n')
        self.write('docs/new guide.md', '# Guide\n')
        self.commit()
        self.assertTrue(self.push_result()['docs_only'])

    def test_mixed_code_and_documentation_use_full_checks(self):
        self.write('README.md', '# Updated\n')
        self.write('lib/main.dart', 'changed\n')
        self.commit()
        self.assertFalse(self.push_result()['docs_only'])

    def test_app_licenses_assets_metadata_and_workflows_are_not_docs_only(self):
        for name in ('THIRD_PARTY_NOTICES.md', 'assets/readme.md',
                     'pubspec.yaml', '.github/workflows/checks.yml',
                     'fastlane/metadata/android/en-US/full_description.txt',
                     'docs/screenshot.png', 'AGENTS.md', 'docs/AGENTS.md',
                     'third_party/README.md', 'unknown.md'):
            self.assertFalse(ci.documentation_path(name), name)
        self.assertFalse(ci.documentation_path('../docs/guide.md'))
        self.assertFalse(ci.documentation_path('/docs/guide.md'))

    def test_a_code_file_renamed_to_markdown_cannot_hide_its_deletion(self):
        (self.root / 'docs').mkdir()
        self.git('mv', 'lib/main.dart', 'docs/moved.md')
        self.commit()
        result = self.push_result()
        self.assertFalse(result['docs_only'])
        self.assertIn('lib/main.dart', result['files'])

    def test_documentation_rename_is_allowed(self):
        (self.root / 'docs').mkdir()
        self.git('mv', 'README.md', 'docs/moved.md')
        self.commit()
        self.assertTrue(self.push_result()['docs_only'])

    def test_a_document_added_to_app_assets_cannot_use_the_fast_path(self):
        self.write('pubspec.yaml', 'flutter:\n  assets:\n    - docs/\n')
        base = self.commit()
        self.write('docs/bundled.md', '# App input\n')
        self.commit()
        self.assertFalse(self.push_result(base)['docs_only'])
        self.write('pubspec.yaml', 'flutter:\n  assets:\n    - README.md\n')
        base = self.commit()
        self.write('README.md', '# App input\n')
        self.commit()
        self.assertFalse(self.push_result(base)['docs_only'])

    def test_missing_app_asset_manifest_does_not_enable_the_fast_path(self):
        (self.root / 'pubspec.yaml').unlink()
        base = self.commit()
        self.write('README.md', '# Updated\n')
        self.commit()
        self.assertFalse(self.push_result(base)['docs_only'])

    def test_symlinks_and_executable_changes_use_full_checks(self):
        (self.root / 'README.md').chmod(0o755)
        self.commit()
        self.assertFalse(self.push_result()['docs_only'])
        self.git('reset', '--hard', self.base)
        (self.root / 'README.md').unlink()
        (self.root / 'README.md').symlink_to('lib/main.dart')
        self.commit()
        self.assertFalse(self.push_result()['docs_only'])

    def test_pr_uses_integrated_content_when_main_advanced(self):
        self.git('checkout', '-qb', 'docs')
        self.write('README.md', '# Updated\n')
        feature = self.commit()
        self.git('checkout', '-q', 'main')
        self.write('lib/main.dart', 'upstream change\n')
        base = self.commit()
        self.git('merge', '-q', '--no-ff', 'docs', '-m', 'PR merge')
        head = self.git('rev-parse', 'HEAD')
        event = {'pull_request': {'base': {'sha': base}, 'head': {'sha': feature}}}
        self.assertTrue(ci.classify(self.root, 'pull_request', event, head)['docs_only'])
        clone = self.root / 'clone'
        subprocess.run(['git', 'clone', '-q', '--depth=2', self.root.as_uri(), str(clone)],
                       check=True)
        self.assertTrue(ci.classify(clone, 'pull_request', event, head)['docs_only'])
        event['pull_request']['base']['sha'] = self.base
        self.assertFalse(ci.classify(self.root, 'pull_request', event, head)['docs_only'])

    def test_all_files_are_considered_beyond_githubs_300_file_filter_limit(self):
        for i in range(305):
            self.write(f'docs/{i}.md', '# Text\n')
        self.write('zz_code.py', 'changed\n')
        self.commit()
        result = self.push_result()
        self.assertEqual(306, len(result['files']))
        self.assertFalse(result['docs_only'])

    def test_multi_commit_push_fetches_missing_shallow_base(self):
        self.write('README.md', '# Second\n')
        self.commit()
        self.write('README.md', '# Third\n')
        head = self.commit()
        clone = self.root / 'clone'
        subprocess.run(['git', 'clone', '-q', '--depth=1', self.root.as_uri(), str(clone)],
                       check=True)
        event = {'before': self.base, 'after': head}
        self.assertTrue(ci.classify(clone, 'push', event, head)['docs_only'])

    def test_manual_events_empty_diffs_and_uncertain_inputs_use_full_checks(self):
        for event_name in ('workflow_dispatch', 'schedule', 'merge_group', None):
            self.assertFalse(ci.classify(self.root, event_name, {}, self.base)['docs_only'])
        self.assertFalse(self.push_result()['docs_only'])
        for event, head in (({}, self.base),
                            ({'before': '0' * 40, 'after': self.base}, self.base),
                            ({'before': '--bad', 'after': self.base}, self.base),
                            ({'before': self.base, 'after': self.base}, 'a' * 40)):
            self.assertFalse(ci.classify(self.root, 'push', event, head)['docs_only'])

    def test_cli_bad_event_falls_back_to_full_checks(self):
        event = self.root / 'event.json'
        event.write_text('{invalid')
        output = self.root / 'output'
        result = subprocess.run(['python3', str(Path(ci.__file__)), 'classify'],
                                env={**os.environ, 'GITHUB_EVENT_PATH': str(event),
                                     'GITHUB_OUTPUT': str(output)},
                                text=True, capture_output=True)
        self.assertEqual(0, result.returncode, result.stderr)
        self.assertEqual('docs_only=false\n', output.read_text())
        self.assertFalse(json.loads(result.stdout)['docs_only'])


class RequiredStatusTest(unittest.TestCase):
    def test_manual_release_gate_rejects_a_misclassified_fast_path(self):
        for event in ('workflow_dispatch', 'schedule', None):
            self.assertFalse(ci.checks_pass('true', 'success', 'success', 'skipped',
                                           event_name=event))
            self.assertFalse(ci.checks_pass('true', 'success', 'success', 'success',
                                           event_name=event))
            self.assertTrue(ci.checks_pass('false', 'success', 'success', 'success',
                                          event_name=event))

    def test_gate_accepts_only_completed_required_work(self):
        self.assertTrue(ci.checks_pass('true', 'success', 'success', 'skipped'))
        self.assertTrue(ci.checks_pass('false', 'success', 'success', 'success'))
        self.assertTrue(ci.checks_pass('true', 'success', 'success', 'success'))
        for state in ('failure', 'cancelled', 'skipped', ''):
            self.assertFalse(ci.checks_pass('false', 'success', 'success', state))
            self.assertFalse(ci.checks_pass('true', state, 'success', 'skipped'))
            self.assertFalse(ci.checks_pass('true', 'success', state, 'skipped'))
        for state in ('failure', 'cancelled', ''):
            self.assertFalse(ci.checks_pass('true', 'success', 'success', state))
        for docs in ('', 'unknown', 'TRUE'):
            self.assertFalse(ci.checks_pass(docs, 'success', 'success', 'success'))


if __name__ == '__main__':
    unittest.main()
