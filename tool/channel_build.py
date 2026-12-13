#!/usr/bin/env python3
"""Explicit channel builds; the no-argument Stable/F-Droid wrapper stays canonical."""
import argparse
import base64
from contextlib import contextmanager
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
CHANNELS = ('stable', 'preview', 'dev')
PRODUCTION_SIGNER = 'cd6c07c4efacf52bcccb83009b522c1dcad4a171197505a486f0a58edb6f172e'


def configuration(channel, root=ROOT):
    if channel not in CHANNELS:
        raise ValueError('Unknown build channel: ' + channel)
    return json.loads((root / 'tool/build_channels.json').read_text())[channel]


def verify_model(path, config):
    if not path.is_file() or path.stat().st_size != config['model_bytes']:
        raise ValueError('Selected model missing or wrong size; retrieve its pinned Git LFS object: ' + str(path))
    with path.open('rb') as source:
        digest = hashlib.file_digest(source, 'sha256').hexdigest()
    if digest != config['model_sha256']:
        raise ValueError('Selected model SHA-256 mismatch: ' + str(path))


def validate_version(channel, name, number):
    if channel == 'stable':
        if name is not None or number is not None:
            raise ValueError('Stable uses the committed pubspec version; do not override the F-Droid source version.')
        return
    if not name or not re.fullmatch(r'\d+\.\d+\.\d+-[A-Za-z0-9][A-Za-z0-9.-]*', name):
        raise ValueError('Preview/Dev requires an explicit prerelease --build-name.')
    config = configuration(channel)
    minimum = max(config['minimum_version_code'], config['last_published_version_code'] + 1)
    if not number or not re.fullmatch(r'[1-9]\d*', str(number)) or not minimum <= int(number) <= 2100000000:
        raise ValueError(f'{channel} requires --build-number >= {minimum}, greater than its last published code {config["last_published_version_code"]}.')
    if name.endswith('-dev') != (channel == 'dev'):
        raise ValueError('Only Dev build names must end in -dev.')


def flutter_arguments(channel, name, number, arm64_only=False):
    validate_version(channel, name, number)
    if arm64_only and channel != 'dev':
        raise ValueError('ARM64-only packaging is restricted to Dev snapshots.')
    if channel == 'stable':
        return []
    args = [f'--build-name={name}', f'--build-number={number}',
            f'--dart-define=MOBILE_MAIA_CHANNEL={channel}',
            f'--android-project-arg=mobileMaiaChannel={channel}']
    if arm64_only:
        args += ['--target-platform=android-arm64',
                 '--android-project-arg=mobileMaiaArm64Only=true',
                 '--android-project-arg=disable-abi-filtering=true']
    return args


@contextmanager
def model_manifest(root, config):
    """Stage only Dev's asset declaration, always restoring the exact source bytes."""
    path = root / 'pubspec.yaml'
    original = path.read_bytes()
    committed = subprocess.check_output(['git', '-C', str(root), 'show', 'HEAD:pubspec.yaml'])
    if original != committed:
        raise ValueError('pubspec.yaml differs from HEAD; use a clean task-owned checkout.')
    stable_asset = b'    - assets/models/maia3-79m.onnx\n'
    if original.count(stable_asset) != 1:
        raise ValueError('Expected exactly one canonical Stable model declaration.')
    replacement = ('    - ' + config['model_asset'] + '\n').encode()
    try:
        if replacement != stable_asset:
            path.write_bytes(original.replace(stable_asset, replacement))
        yield
    finally:
        if not path.exists() or path.read_bytes() != original:
            path.write_bytes(original)


def native_checks(root):
    """Exercise the actual Gradle configuration, without compiling or loading models."""
    for channel in CHANNELS:
        config = configuration(channel, root)
        args = [str(root / 'android/gradlew'), '--no-daemon', '--console=plain',
                f'-PmobileMaiaChannel={channel}', ':app:printMaiaChannel']
        if channel != 'stable':
            defines = base64.b64encode(f'MOBILE_MAIA_CHANNEL={channel}'.encode()).decode()
            args.append('-Pdart-defines=' + defines)
        result = subprocess.run(args, cwd=root / 'android', capture_output=True, text=True)
        if result.returncode:
            raise ValueError(result.stdout + result.stderr)
        records = [line.removeprefix('MAIA_CHANNEL=') for line in result.stdout.splitlines()
                   if line.startswith('MAIA_CHANNEL=')]
        if len(records) != 1:
            raise ValueError('Missing native channel audit output for ' + channel)
        actual = json.loads(records[0])
        expected = {key: config[key] for key in ('package', 'label', 'icon', 'round_icon', 'model_sha256')}
        expected['channel'] = channel
        if actual != expected:
            raise ValueError(f'Native channel mismatch: {actual!r} != {expected!r}')
        print(json.dumps(actual, sort_keys=True), flush=True)


def build(args, root=ROOT):
    extra = flutter_arguments(args.channel, args.build_name, args.build_number, args.arm64_only)
    if args.channel == 'stable':
        subprocess.run([str(root / 'tool/build_android_release.sh')], cwd=root, check=True)
        return
    config = configuration(args.channel, root)
    signing = any(os.environ.get(key) for key in (
        'MOBILE_MAIA_KEYSTORE', 'MOBILE_MAIA_STORE_PASSWORD', 'MOBILE_MAIA_KEY_PASSWORD'))
    if args.channel == 'dev' and signing:
        raise ValueError('Dev builds are unsigned here. Sign separately with the existing Dev key, never the production key.')
    def run(*command):
        subprocess.run([str(part) for part in command], cwd=root, check=True)
    python = sys.executable
    run(python, 'tool/build_workspace.py', 'preflight')
    operator_python = os.environ.get('MAIA_OPERATOR_PYTHON', python)
    run(operator_python, 'tool/review_chess_upstream.py')
    run(python, 'tool/verify_gradle_wrapper.py')
    run(python, 'tool/check_release_source.py', '--ref', 'HEAD')
    run(python, 'tool/check_release_source.py')
    verify_model(root / config['model_asset'], config)
    flutter = os.environ.get('FLUTTER_BIN', 'flutter')
    import shutil
    flutter_path = shutil.which(flutter)
    if flutter_path is None:
        raise ValueError('Flutter not found: ' + flutter)
    dart = os.environ.get('DART_BIN', str(Path(flutter_path).parent / 'dart'))
    os.environ.setdefault('SOURCE_DATE_EPOCH', subprocess.check_output(
        ['git', '-C', str(root), 'log', '-1', '--format=%ct'], text=True).strip())
    lock_path = subprocess.check_output(['git', '-C', str(root), 'rev-parse', '--git-path',
                                         'maia-channel-build.lock'], text=True).strip()
    original_manifest = (root / 'pubspec.yaml').read_bytes()
    staged_manifest = original_manifest.replace(b'    - assets/models/maia3-79m.onnx\n',
        ('    - ' + config['model_asset'] + '\n').encode())
    with (root / lock_path).open('a') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError as error:
            raise ValueError('Another channel build owns this checkout.') from error
        with model_manifest(root, config):
            run(python, 'tool/prepare_reproducible_flutter_sdk.py', '--flutter-bin', flutter_path)
            run(flutter, 'clean')
            run(flutter, 'pub', 'get', '--enforce-lockfile')
            run(python, 'tool/prepare_reproducible_stockfish.py', '--package-config', '.dart_tool/package_config.json')
            run(flutter, 'build', 'apk', '--release', '--config-only', *extra)
            run(dart, 'tool/prepare_reproducible_package_config.dart', '.dart_tool/package_config.json')
            run(flutter, 'build', 'apk', '--release', '--no-pub', *extra,
                '--android-project-arg=mobileMaiaSourceDateEpoch=' + os.environ['SOURCE_DATE_EPOCH'])
    report = root / 'release-checks/channel-build-inputs.json'
    report.parent.mkdir(parents=True, exist_ok=True)
    report.write_text(json.dumps({
        'channel': args.channel, 'build_name': args.build_name,
        'build_number': args.build_number, 'arm64_only': args.arm64_only,
        'source_commit': subprocess.check_output(['git', '-C', str(root), 'rev-parse', 'HEAD'], text=True).strip(),
        'source_date_epoch': os.environ['SOURCE_DATE_EPOCH'],
        'pubspec_source_sha256': hashlib.sha256(original_manifest).hexdigest(),
        'pubspec_build_sha256': hashlib.sha256(staged_manifest).hexdigest(),
        'flutter_arguments': extra, 'model_sha256': config['model_sha256'],
    }, indent=2) + '\n')
    apk = 'build/app/outputs/flutter-apk/app-release.apk'
    verify = [python, 'tool/verify_release_apk.py', apk, '--channel', args.channel,
              '--version-name', args.build_name, '--version-code', args.build_number,
              '--output', 'release-checks/channel-apk.json']
    for abi in (['arm64-v8a'] if args.arm64_only else ['armeabi-v7a', 'arm64-v8a', 'x86_64']):
        verify += ['--allow-abi', abi]
    if signing:
        verify.append('--require-signature')
    run(*verify)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--channel', choices=CHANNELS, default='stable')
    parser.add_argument('--build-name')
    parser.add_argument('--build-number')
    parser.add_argument('--arm64-only', action='store_true')
    parser.add_argument('--check-native', action='store_true')
    args = parser.parse_args()
    # Convert normal termination into Python unwinding so Dev's manifest is restored.
    def terminate(signum, frame):
        raise SystemExit(128 + signum)
    for signum in (signal.SIGTERM, signal.SIGHUP):
        signal.signal(signum, terminate)
    try:
        if args.check_native:
            native_checks(ROOT)
        else:
            build(args)
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        parser.exit(1, str(error) + '\n')


if __name__ == '__main__':
    main()
