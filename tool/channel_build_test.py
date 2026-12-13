"""Channel identity, source restoration and manual-CI boundaries."""
import hashlib
from pathlib import Path
import subprocess
import tempfile
import unittest

from channel_build import (configuration, flutter_arguments, model_manifest,
                           PRODUCTION_SIGNER, validate_version, verify_model)
from channel_ci import resolve
from verify_release_apk import check_launcher, check_signer


class ChannelBuildTest(unittest.TestCase):
    def test_identities_and_model_sets_remain_separate(self):
        channels = [configuration(name) for name in ('stable', 'preview', 'dev')]
        self.assertEqual(len({item['package'] for item in channels}), 3)
        self.assertEqual([item['package'] for item in channels], [
            'com.dash1971.maia_chess', 'com.dash1971.maia_chess.preview',
            'com.dash1971.maia_chess.preview.dev'])
        self.assertEqual(channels[0]['model_sha256'], channels[1]['model_sha256'])
        self.assertNotEqual(channels[1]['model_sha256'], channels[2]['model_sha256'])
        self.assertEqual(channels[2]['model_bytes'], 21346652)

    def test_default_stable_cannot_acquire_prerelease_or_arm64_overrides(self):
        self.assertEqual(flutter_arguments('stable', None, None), [])
        for name, number, arm in [('2.9.0-beta.1', '2901', False), (None, None, True)]:
            with self.assertRaises(ValueError):
                flutter_arguments('stable', name, number, arm)

    def test_prerelease_versions_are_explicit_and_dart_native_channel_agree(self):
        for channel, name in [('preview', '2.9.0-beta.1'), ('dev', '2.9.0-beta.1-dev')]:
            args = flutter_arguments(channel, name, '2901')
            self.assertIn('--dart-define=MOBILE_MAIA_CHANNEL=' + channel, args)
            self.assertIn('--android-project-arg=mobileMaiaChannel=' + channel, args)
        for channel, name, number in [
            ('preview', None, None), ('preview', '2.9.0', '2901'),
            ('preview', '2.9.0-beta.1-dev', '2901'), ('dev', '2.9.0-beta.1', '2901'),
            ('preview', '2.9.0-beta.1', '2074'), ('preview', '2.9.0-beta.1', '2901\nBAD=x'),
        ]:
            with self.subTest(channel=channel, name=name, number=number), self.assertRaises(ValueError):
                validate_version(channel, name, number)

    def test_published_preview_and_dev_codes_cannot_be_reused_or_downgraded(self):
        for channel, name in [('preview', '2.9.0-beta.1'), ('dev', '2.9.0-beta.1-dev')]:
            config = configuration(channel)
            minimum = config['minimum_version_code']
            self.assertGreater(minimum, config['last_published_version_code'])
            for code in [2075, config['last_published_version_code'], minimum - 1]:
                with self.subTest(channel=channel, code=code), self.assertRaisesRegex(ValueError, 'last published code'):
                    validate_version(channel, name, str(code))
            validate_version(channel, name, str(minimum))

    def test_plain_stable_wrapper_rejects_a_leftover_dev_manifest_before_tools(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(['git', 'init', '-q', folder], check=True)
            original = b'version: 2.8.0+87\nflutter:\n  assets:\n    - assets/models/maia3-79m.onnx\n'
            path = root / 'pubspec.yaml'; path.write_bytes(original)
            subprocess.run(['git', '-C', folder, 'add', 'pubspec.yaml'], check=True)
            subprocess.run(['git', '-C', folder, '-c', 'user.name=Test', '-c',
                            'user.email=test@example.invalid', 'commit', '-qm', 'fixture'], check=True)
            tool = root / 'tool/build_android_release.sh'; tool.parent.mkdir()
            tool.write_bytes(Path(__file__).with_name('build_android_release.sh').read_bytes())
            tool.chmod(0o755)
            dirty = original.replace(b'79m', b'5m'); path.write_bytes(dirty)
            result = subprocess.run([str(tool)], capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('pubspec.yaml differs from HEAD', result.stderr)
            self.assertEqual(path.read_bytes(), dirty)
            self.assertFalse((root / 'build').exists())

    def test_branch_auto_selection_does_not_choose_stable_for_preview(self):
        self.assertEqual(resolve('auto', 'refs/heads/main'), 'stable')
        self.assertEqual(resolve('auto', 'refs/heads/preview', '2.9.0-beta.1', '2901'), 'preview')
        with self.assertRaises(ValueError):
            resolve('auto', 'refs/heads/preview')
        with self.assertRaises(ValueError):
            resolve('auto', 'refs/heads/feature')
        self.assertEqual(resolve('preview', 'refs/heads/qualification', '2.9.0-beta.1', '2901'), 'preview')

    def test_asset_manifest_is_restored_after_failure_and_rejects_dirty_source(self):
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            subprocess.run(['git', 'init', '-q', folder], check=True)
            original = b'version: 2.8.0+87\nflutter:\n  assets:\n    - assets/models/maia3-79m.onnx\n'
            path = root / 'pubspec.yaml'
            path.write_bytes(original)
            subprocess.run(['git', '-C', folder, 'add', 'pubspec.yaml'], check=True)
            subprocess.run(['git', '-C', folder, '-c', 'user.name=Test', '-c',
                            'user.email=test@example.invalid', 'commit', '-qm', 'fixture'], check=True)
            for failure in [RuntimeError('compiler failed'), SystemExit(143), KeyboardInterrupt()]:
                with self.assertRaises(type(failure)):
                    with model_manifest(root, configuration('dev')):
                        self.assertIn(b'maia3-5m.onnx', path.read_bytes())
                        self.assertNotIn(b'maia3-79m.onnx', path.read_bytes())
                        raise failure
                self.assertEqual(path.read_bytes(), original)
            with model_manifest(root, configuration('preview')):
                self.assertEqual(path.read_bytes(), original)
            path.write_bytes(original + b'# user edit\n')
            with self.assertRaisesRegex(ValueError, 'differs from HEAD'):
                with model_manifest(root, configuration('dev')):
                    self.fail('must not enter')
            self.assertEqual(path.read_bytes(), original + b'# user edit\n')

    def test_selected_model_verification_rejects_corruption_and_lfs_pointer(self):
        config = {'model_bytes': 4, 'model_sha256': hashlib.sha256(b'good').hexdigest()}
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'model'
            path.write_bytes(b'good'); verify_model(path, config)
            path.write_bytes(b'evil')
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                verify_model(path, config)
            path.write_text('version https://git-lfs.github.com/spec/v1\n')
            with self.assertRaisesRegex(ValueError, 'Git LFS'):
                verify_model(path, config)

    def test_existing_production_signer_and_separate_dev_signer_are_enforced(self):
        signature = 'Signer #1 certificate SHA-256 digest: ' + PRODUCTION_SIGNER
        for channel in ('stable', 'preview'):
            self.assertEqual(check_signer(signature, channel), PRODUCTION_SIGNER)
            with self.assertRaises(ValueError):
                check_signer(signature.replace(PRODUCTION_SIGNER, '0' * 64), channel)
            with self.assertRaises(ValueError):
                check_signer(signature, channel, '0' * 64)
        with self.assertRaises(ValueError):
            check_signer(signature, 'dev', PRODUCTION_SIGNER)
        dev = configuration('dev')['signer_sha256']
        self.assertEqual(dev, '907a6e676235c52ade43c253e27b37aa4544ee8fb23e395715986cec62959d92')
        self.assertEqual(check_signer(signature.replace(PRODUCTION_SIGNER, dev), 'dev'), dev)
        self.assertEqual(check_signer(signature.replace(PRODUCTION_SIGNER, dev), 'dev', dev), dev)
        wrong = '65738f9342339f5959bf0bc280e04e0003c4d93a83f9aca44b233f842f247dff'
        with self.assertRaises(ValueError):
            check_signer(signature.replace(PRODUCTION_SIGNER, wrong), 'dev')
        with self.assertRaises(ValueError):
            check_signer(signature.replace(PRODUCTION_SIGNER, wrong), 'dev', wrong)

    def test_launcher_resources_must_match_the_selected_channel(self):
        config = configuration('preview')
        badging = "application-label:'Mobile Maia Preview'\n"
        xml = 'A: android:icon(0x01010002)=@0x7f0e0001\nA: android:roundIcon(0x0101052c)=@0x7f0e0002\n'
        resources = 'resource 0x7f0e0001 com.dash1971.maia_chess.preview:mipmap/ic_launcher_preview\nresource 0x7f0e0002 mipmap/ic_launcher_preview_round\n'
        check_launcher(badging, xml, resources, config)
        for wrong in [resources.replace('ic_launcher_preview', 'ic_launcher'), resources.replace('0002', '0003')]:
            with self.assertRaises(ValueError):
                check_launcher(badging, xml, wrong, config)
        with self.assertRaises(ValueError):
            check_launcher(badging.replace(' Preview', ''), xml, resources, config)


if __name__ == '__main__':
    unittest.main()
