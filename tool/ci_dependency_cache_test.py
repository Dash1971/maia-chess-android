"""Catch cache topology regressions that force parallel cold Maven downloads."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]


def job(text, name):
    match = re.search(r'^  ' + re.escape(name) + r':\n(.*?)(?=^  [\w-]+:|\Z)', text, re.M | re.S)
    if match is None:
        raise AssertionError(f'Missing job: {name}')
    return match[1]


def fingerprints(text):
    return re.findall(r'cache-dependency-path: \|\n((?:            [^\n]+\n)+)', text)


class DependencyCacheTopologyTest(unittest.TestCase):
    def setUp(self):
        self.checks = (ROOT / '.github/workflows/checks.yml').read_text()
        self.warmer = (ROOT / '.github/workflows/android-dependency-cache.yml').read_text()

    def test_checks_calls_the_producer(self):
        self.assertIn('uses: ./.github/workflows/android-dependency-cache.yml', job(self.checks, 'dependency-cache'))
        self.assertIn('  workflow_call:', self.warmer)
        triggers = self.warmer.split('permissions:')[0]
        self.assertNotIn('  pull_request:', triggers)
        self.assertNotIn('  push:', triggers)

    def test_audit_and_build_wait_for_successful_warming(self):
        consumers = ['android']
        if re.search(r'^  dependencies:', self.checks, re.M):
            consumers.append('dependencies')
        for name in consumers:
            with self.subTest(job=name):
                body = job(self.checks, name)
                self.assertRegex(body, r'needs:.*\bdependency-cache\b')
                self.assertIn("needs.dependency-cache.result == 'success'", body)

    def test_warmer_saves_and_consumers_cannot_claim_partial_cache(self):
        self.assertIn('cache-read-only: false', self.warmer)
        for setup in self.checks.split('uses: actions/setup-java@')[1:]:
            block = setup.split('      - ', 1)[0]
            if 'cache: gradle' in block:
                self.assertIn('cache-read-only: true', block)
        self.assertNotIn('pull_request_target:', self.warmer)
        self.assertIn('  contents: read', self.warmer)

    def test_producer_resolves_artifacts_not_only_metadata(self):
        self.assertIn(':app:warmReleaseDependencyCache', self.warmer)
        helper = (ROOT / 'tool/warm_gradle_cache.init.gradle').read_text()
        self.assertIn('ModuleComponentIdentifier', helper)
        self.assertIn('.files.files', helper)
        self.assertNotIn('isLenient', helper)

    def test_producer_and_consumers_share_the_complete_fingerprint(self):
        producer = fingerprints(self.warmer)
        consumers = fingerprints(self.checks)
        self.assertEqual(1, len(producer))
        self.assertTrue(consumers)
        for fingerprint in consumers:
            self.assertEqual(producer[0], fingerprint)
        for required in ['pubspec.lock', 'gradle-wrapper.properties', '.fvmrc', 'warm_gradle_cache.init.gradle']:
            self.assertIn(required, producer[0])


if __name__ == '__main__':
    unittest.main()
