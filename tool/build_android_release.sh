#!/bin/sh

set -eu

repo_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
# Explicit channel arguments use the canonical channel builder. No arguments
# retain the existing unflavored Stable/F-Droid command sequence below.
if [ "$#" -gt 0 ]; then
  exec python3 "$repo_root/tool/channel_build.py" "$@"
fi

# A killed Dev build may leave a temporary 5M asset declaration. Refuse it
# before SDK/dependency work or model copying, including staged source changes.
git -C "$repo_root" diff --quiet HEAD -- pubspec.yaml || {
  echo "pubspec.yaml differs from HEAD; inspect and restore the source manifest before a Stable build." >&2
  exit 1
}

python3 "$repo_root/tool/build_workspace.py" preflight
"${MAIA_OPERATOR_PYTHON:-python3}" "$repo_root/tool/review_chess_upstream.py"
flutter_bin=${FLUTTER_BIN:-flutter}
flutter_path=$(command -v "$flutter_bin")
dart_bin=${DART_BIN:-$(dirname -- "$flutter_path")/dart}

cd "$repo_root"

python3 tool/verify_gradle_wrapper.py

# Check both the committed source and local metadata before an expensive build.
python3 tool/check_release_source.py --ref HEAD
python3 tool/check_release_source.py
python3 tool/verify_model.py assets/models/maia3-79m.onnx

# A fixed source timestamp and locked dependencies keep independent release
# builds reproducible. Dart obfuscation is deliberately not enabled: its
# randomized symbol mapping prevents reproducible builds and provides no
# meaningful secrecy for an open-source application.
SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct)}
export SOURCE_DATE_EPOCH

python3 tool/prepare_reproducible_flutter_sdk.py --flutter-bin "$flutter_path"
"$flutter_bin" clean
"$flutter_bin" pub get --enforce-lockfile
python3 tool/prepare_reproducible_stockfish.py \
  --package-config .dart_tool/package_config.json
# Run Flutter's release configuration pass before changing package_config.json.
# This filters test-only native plugins from the generated release registrant.
"$flutter_bin" build apk --release --config-only
# Flutter 3.47.8 otherwise embeds the absolute path to its generated Dart
# plugin registrant in libapp.so. Give that generated source a stable package
# URI before compiling so release artifacts remain private and reproducible
# across different checkout paths. --no-pub preserves the prepared config.
"$dart_bin" tool/prepare_reproducible_package_config.dart \
  .dart_tool/package_config.json
"$flutter_bin" build apk --release --no-pub \
  --android-project-arg="mobileMaiaSourceDateEpoch=$SOURCE_DATE_EPOCH"

python3 tool/verify_native_build_ids.py build/app/outputs/flutter-apk/app-release.apk
