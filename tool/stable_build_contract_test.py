from pathlib import Path
import unittest
import xml.etree.ElementTree as ET

from generate_maia3_reference import CASES


REPO = Path(__file__).resolve().parents[1]


class StableBuildContractTest(unittest.TestCase):
    def test_ci_actions_are_node24_releases_pinned_by_full_sha(self):
        workflow = (REPO / '.github/workflows/checks.yml').read_text()
        self.assertIn(
            'actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1',
            workflow,
        )
        self.assertIn(
            'actions/setup-java@de7274f081f381c8f8158605e0321c36c376e2e6 # v6.0.1',
            workflow,
        )
        self.assertIn(
            'actions/upload-artifact@043fb46d1a93c77aae656e7c1c64a875d1fc6a0a # v7.0.1',
            workflow,
        )
        self.assertNotRegex(workflow, r'uses: actions/[^@]+@v\d')

    def test_native_themes_allow_flutter_navigation_icon_brightness(self):
        # Android 16 DecorView otherwise forces icon brightness from the native
        # window background, which can disagree with the user's app theme.
        for variant in ('values', 'values-night'):
            with self.subTest(variant=variant):
                root = ET.parse(REPO / 'android/app/src/main/res' / variant / 'styles.xml')
                normal = root.find("style[@name='NormalTheme']")
                self.assertIsNotNone(normal)
                color = normal.find("item[@name='android:navigationBarColor']")
                self.assertIsNotNone(color)
                self.assertEqual(color.text, '@android:color/transparent')

    def test_release_is_universal_r8_minified_and_jni_safe(self):
        gradle = (REPO / 'android/app/build.gradle.kts').read_text()
        rules = (REPO / 'android/app/proguard-rules.pro').read_text()
        wrapper = (REPO / 'tool/build_android_release.sh').read_text()

        self.assertIn('isMinifyEnabled = true', gradle)
        self.assertIn('isShrinkResources = false', gradle)
        self.assertIn('-keep class ai.onnxruntime.**', rules)
        self.assertNotIn('--split-per-abi', wrapper)
        self.assertNotIn('--target-platform', wrapper)
        self.assertIn('prepare_reproducible_flutter_sdk.py', wrapper)
        self.assertIn('prepare_reproducible_stockfish.py', wrapper)
        self.assertNotIn('--flavor', wrapper)
        self.assertNotIn('app-preview-release.apk', wrapper)
        self.assertIn('build apk --release --config-only', wrapper)
        self.assertIn('build apk --release --no-pub', wrapper)

    def test_ci_verifies_the_stable_universal_abi_set(self):
        workflow = (REPO / '.github/workflows/checks.yml').read_text()
        self.assertIn('app-release.apk', workflow)
        for abi in ('armeabi-v7a', 'arm64-v8a', 'x86_64'):
            self.assertIn('--allow-abi ' + abi, workflow)
        self.assertNotIn('app-arm64-v8a-release.apk', workflow)

    def test_stable_identity_model_and_signer_remain_unflavored(self):
        gradle = (REPO / 'android/app/build.gradle.kts').read_text()
        manifest = (REPO / 'android/app/src/main/AndroidManifest.xml').read_text()
        pubspec = (REPO / 'pubspec.yaml').read_text()
        self.assertIn('applicationId = "com.dash1971.maia_chess"', gradle)
        self.assertIn('android:label="Mobile Maia"', manifest)
        self.assertIn('android:icon="@mipmap/ic_launcher"', manifest)
        self.assertIn('signingConfig = signingConfigs.findByName("mobileMaiaRelease")', gradle)
        self.assertNotIn('signingConfigs.getByName("debug")', gradle)
        self.assertNotIn('productFlavors', gradle)
        self.assertNotIn('default-flavor:', pubspec)
        self.assertNotIn('maia3-5m.onnx', pubspec)
        self.assertIn('    - assets/models/maia3-79m.onnx', pubspec)
        self.assertIn('316034244L', gradle)
        self.assertIn('3454b03ae78baa64a87b345fdb1a457265d912caec531039b074f07eda0d8010', gradle)
        version = next(line for line in pubspec.splitlines() if line.startswith('version: '))
        self.assertRegex(version, r'^version: \d+\.\d+\.\d+\+\d+$')
        self.assertGreaterEqual(int(version.rsplit('+', 1)[1]), 85)

    def test_sound_effect_is_app_owned_and_uses_the_fixed_kotlin_toolchain(self):
        settings = (REPO / 'android/settings.gradle.kts').read_text()
        root_gradle = (REPO / 'android/build.gradle.kts').read_text()
        pubspec = (REPO / 'pubspec.yaml').read_text()
        dart_bridge = (REPO / 'lib/src/sound_effect.dart').read_text()
        android_bridge = (REPO / 'android/app/src/main/kotlin/com/dash1971/'
                          'maia_chess/SoundEffectBridge.kt').read_text()

        self.assertIn('version "2.4.20"', settings)
        self.assertNotIn('version "2.4.0"', settings)
        self.assertNotIn('name == "sound_effect"', root_gradle)
        self.assertNotIn('sound_effect:', pubspec)
        self.assertIn("MethodChannel('maia_chess/sound_effect')", dart_bridge)
        self.assertIn('CHANNEL = "maia_chess/sound_effect"', android_bridge)
        self.assertIn('context.assets.openFd(assetPath).use', android_bridge)
        self.assertNotIn('kotlin-gradle-plugin', android_bridge)

    def test_maia3_reference_gate_is_test_only_and_pinned(self):
        fixture = (REPO / 'integration_test/fixtures/maia3_reference.dart').read_text()
        integration = (REPO / 'integration_test/review_android_test.dart').read_text()
        pubspec = (REPO / 'pubspec.yaml').read_text()

        self.assertIn('1e13597c42d4858b7cfd7cfdae01e297263364b2', fixture)
        self.assertIn('3fc6181d5db789b45a15305732148757ae74efa3e0028e81ba335b462dac45c2', fixture)
        self.assertIn('3454b03ae78baa64a87b345fdb1a457265d912caec531039b074f07eda0d8010', fixture)
        for case in ('initial-1500', 'after-e4-black-1600-vs-2100',
                     'ruy-lopez-middlegame-1800', 'black-promotion-1200'):
            self.assertIn(case, fixture)
        self.assertIn("import 'fixtures/maia3_reference.dart';", integration)
        self.assertIn('MaiaEncoding.historicalTokens([reference.fen])', integration)
        self.assertIn('MaiaInferenceQueue.predict', integration)
        self.assertIn('closeTo(expected.value, 0.002)', integration)
        self.assertNotIn('integration_test/fixtures', pubspec)
        self.assertIn("appFlavor == 'dev'", integration)
        self.assertIn("expect(appFlavor, anyOf(isNull, '', 'stable'))", integration)
        self.assertIn('maia3ReferenceCases.take(1)', integration)
        self.assertIn('if (useDevModel) continue;', integration)

    def test_reference_cases_preserve_distinct_rating_inputs(self):
        fixture = (REPO / 'integration_test/fixtures/maia3_reference.dart').read_text()
        self.assertTrue(any(self_elo != opponent_elo
                            for _, _, self_elo, opponent_elo in CASES))
        for name, fen, self_elo, opponent_elo in CASES:
            with self.subTest(case=name):
                marker = f"name: '{name}',"
                self.assertIn(marker, fixture)
                fields = fixture.split(marker, 1)[1].split('legalMoveLogits:', 1)[0]
                self.assertIn(f"fen: '{fen}',", fields)
                self.assertIn(f'selfElo: {self_elo},', fields)
                self.assertIn(f'opponentElo: {opponent_elo},', fields)


if __name__ == '__main__':
    unittest.main()
