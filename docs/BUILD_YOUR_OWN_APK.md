# Build your own Stable APK

This guide takes you from installing the tools to building and installing your
own copy of Mobile Maia Stable. You do not need a GitHub account, an emulator,
or the project's signing key. Nothing here publishes a release.

The example builds **Stable 2.7.0**. It uses Flutter **3.47.8**, Java **17** and
Android SDK **36**, as pinned by that source version. If you build a different
Stable version later, use that version's tool requirements.

## Before you start

Use a Mac or an Ubuntu 24.04 computer with an Internet connection. Allow at least
**40 GiB of free disk space** for a first setup and keep **10 GiB free** while
building. The first build downloads several gigabytes of tools and dependencies.
Reuse tools you already have if they match the versions below.

On Windows, use [Ubuntu in WSL 2](https://learn.microsoft.com/en-us/windows/wsl/install)
and the Ubuntu instructions below. Install the **Linux** tools inside Ubuntu,
including Android Studio, and keep the project in your Linux home directory.
Do not mix a Windows Flutter/Android SDK with these Linux commands. The commands
below are not PowerShell commands.

**About installing your copy:** Android treats your signing key as the app's
identity. Your personal APK cannot update the official Mobile Maia installation.
You can build it without changing your phone. If you later install it in the
same Android profile, first export any games you want to keep to PGN files
outside the app, then uninstall the official app. Uninstalling deletes the
app's private games and settings. PGNs do not preserve app settings or live clocks.

Run each numbered step in order. Keep the same terminal open so it remembers
the paths set below. All commands use Bash; on a Mac, open Terminal and enter
`bash` first.

## 1. Install Git, Python and Java

### Ubuntu

Open Terminal and run:

```sh
sudo apt update
sudo apt install git git-lfs curl unzip xz-utils zip libglu1-mesa python3 python3-venv python3-pip openjdk-17-jdk
export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-$(dpkg --print-architecture)"
export PATH="$JAVA_HOME/bin:$PATH"
```

### macOS

Install [Homebrew](https://brew.sh/) if you do not already have it. Then run:

```sh
brew install git git-lfs python
brew install --cask temurin@17
export JAVA_HOME="$(/usr/libexec/java_home -v 17)"
export PATH="$JAVA_HOME/bin:$PATH"
```

### Check the tools

On either system, run:

```sh
git --version
git lfs version
python3 --version
java -version
```

Each command should print a version. Java should report version **17**. Use
Python **3.10 or newer**. If a command says it cannot be found, fix that before
continuing. [Git LFS](https://git-lfs.com/) is needed to download the model files.

## 2. Download the Stable source

These commands create a project folder in your home directory:

If `maia-chess-android` already exists under `projects`, choose a different
empty parent folder for this walkthrough. Do not overwrite existing work.

```sh
mkdir -p "$HOME/projects"
cd "$HOME/projects"
GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 --branch v2.7.0 https://github.com/Dash1971/maia-chess-android.git
cd maia-chess-android
git lfs install
git lfs pull
python3 tool/verify_model.py
```

The large Maia model download is expected: the main model is about **316 MB**.
The last command must finish successfully. If it reports a missing model or
checksum mismatch, stop and check the download; do not build with that file.

Git may describe the checkout as a "detached HEAD." That is normal here: you
are building a specific published version. Do not use GitHub's source ZIP;
its model files are small LFS pointers rather than usable weights.

## 3. Install the matching Flutter version

Use one persistent Flutter installation for this version. If you already have
Flutter 3.47.8, set `MAIA_FLUTTER_HOME` to its folder and skip the clone command.
Otherwise run:

```sh
mkdir -p "$HOME/development"
export MAIA_FLUTTER_HOME="$HOME/development/flutter-3.47.8"
git clone --depth 1 --branch 3.47.8 https://github.com/flutter/flutter.git "$MAIA_FLUTTER_HOME"
```

Then run:

```sh
export PATH="$MAIA_FLUTTER_HOME/bin:$PATH"
flutter --version
git -C "$MAIA_FLUTTER_HOME" rev-parse HEAD
```

Flutter should report **3.47.8**. Its Git revision must be:

```text
737ba8f885dc774b53b442759999a312c9461e4e
```

The build script checks this revision and prepares the SDK automatically. Do
not run `flutter upgrade` for this build. Dart comes with Flutter; you do not
need a separate Dart installation. See [Flutter's installation help](https://docs.flutter.dev/install/manual)
if the Flutter command will not start.

## 4. Install the Android build tools

Install [Android Studio](https://developer.android.com/studio) for macOS or
Linux and complete its first-run setup. In WSL, choose the **Linux** download,
not the Windows download. You do not need to create an Android project or
install an emulator.

1. On the welcome screen, choose **More Actions → SDK Manager**. If a project
   is already open, choose **Tools → SDK Manager**.
2. Note the **Android SDK Location** shown there.
3. Under **SDK Platforms**, install **Android 16 / API 36**.
4. Under **SDK Tools**, enable **Show Package Details** and install:
   - Android SDK Build-Tools **36.0.0**;
   - Android SDK Command-line Tools **latest**;
   - Android SDK Platform-Tools;
   - NDK (Side by side) **28.2.13676358**;
   - CMake **3.22.1**.
5. Click **Apply**, review the licenses and finish the installation.

Return to your terminal. On **Ubuntu**, run:

```sh
export ANDROID_HOME="$HOME/Android/Sdk"
```

On **macOS**, run instead:

```sh
export ANDROID_HOME="$HOME/Library/Android/sdk"
```

If SDK Manager showed a different location, replace that path with the one it
showed. Then, on either system, run:

```sh
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/build-tools/36.0.0:$PATH"
flutter config --android-sdk "$ANDROID_HOME" --jdk-dir "$JAVA_HOME"
flutter doctor --android-licenses
flutter doctor -v
```

Review and accept the Android licenses if prompted. The **Flutter** and
**Android toolchain** checks should pass. Warnings about Xcode, Chrome or Linux
desktop development do not prevent an Android APK build. A connected phone is
not required at this stage. [Flutter's Android setup help](https://docs.flutter.dev/platform-integration/android/setup)
explains the SDK Manager screens.

## 5. Prepare the small Python environment

You should still be inside `maia-chess-android`. Create a separate folder for
temporary build support files, outside the source folder:

```sh
mkdir -p ../mobile-maia-build
export MAIA_BUILD_DIR="$(cd ../mobile-maia-build && pwd)"
python3 -m venv "$MAIA_BUILD_DIR/python"
"$MAIA_BUILD_DIR/python/bin/python" -m pip install -r tool/requirements-release-test.txt
export MAIA_OPERATOR_PYTHON="$MAIA_BUILD_DIR/python/bin/python"
```

The build's dependency checker uses these pinned Python packages. They are
computer tools, not packages added to the Android app. You do not need to
activate the environment; the variable above tells the build where it is.

## 6. Build the APK

Run the existing build script from the source folder:

```sh
unset MOBILE_MAIA_KEYSTORE MOBILE_MAIA_STORE_PASSWORD MOBILE_MAIA_KEY_PASSWORD
tool/build_android_release.sh
```

Clearing those optional variables makes this step build an unsigned APK. You
will sign your own copy in the next step, without needing any project secrets.

The first build can take a while. It downloads dependencies and compiles the
engines. Let it finish; stop and read the error if it fails. The script checks
disk space, source files, tool versions and model integrity before building.

On success, the unsigned APK is here:

```text
build/app/outputs/flutter-apk/app-release.apk
```

It contains the 79M Maia model and supports ARMv7, ARM64 and x86_64 devices.
**This unsigned file is not yet installable.**

Check its alignment before signing:

```sh
zipalign -c -P 16 -v 4 build/app/outputs/flutter-apk/app-release.apk
```

The check should end with `Verification successful`. If it fails, stop and
report the error rather than signing that output.

## 7. Create your signing key and sign the APK

Create this key **once**. If you already made a personal Mobile Maia key, keep
using that key and skip the `keytool` command.

```sh
mkdir -p "$HOME/.config/mobile-maia"
keytool -genkeypair -v \
  -keystore "$HOME/.config/mobile-maia/mobile-maia-personal.p12" \
  -storetype PKCS12 -alias mobile-maia \
  -keyalg RSA -keysize 3072 -validity 10000
```

Choose a password when prompted and answer the certificate questions. This is
your personal signing certificate; you do not need to buy a certificate. Back
up the key file and password somewhere safe. Keep them outside the project and
the temporary build folder: you need the same key for future personal updates.

Now sign a separate copy of the APK:

```sh
apksigner sign \
  --ks "$HOME/.config/mobile-maia/mobile-maia-personal.p12" \
  --ks-key-alias mobile-maia \
  --out "$MAIA_BUILD_DIR/Mobile-Maia-personal.apk" \
  build/app/outputs/flutter-apk/app-release.apk
apksigner verify --verbose --print-certs "$MAIA_BUILD_DIR/Mobile-Maia-personal.apk"
```

Enter your key password when asked. Verification must succeed. Your installable
file is **`Mobile-Maia-personal.apk` in the `mobile-maia-build` folder beside the
source folder**. Do not modify the APK after signing it. Android documents
[APK signing and verification](https://developer.android.com/tools/apksigner);
Java documents [key creation](https://docs.oracle.com/en/java/javase/17/docs/specs/man/keytool.html).

Your certificate and APK checksum will differ from the official download
because you signed this copy with your own key. That is expected.

## 8. Install your personal APK

Copy `Mobile-Maia-personal.apk` to your Android phone using USB file transfer or
another transfer method you trust. Open it in the phone's file manager. Android
may ask you to allow that file manager to install apps; follow the prompt for
that app. No USB debugging is needed for this method.

If official Mobile Maia is already installed in that Android profile, remember
the export/uninstall instructions at the start of this guide. A signature
conflict is expected when switching between official and personal builds. Do
not uninstall until your exported PGNs are safely outside the app.

Once installed, Mobile Maia works offline. Keep your key for later builds; an
officially signed update also cannot replace your personally signed copy.

## 9. Keep the APK and clear temporary files

Copy the signed APK somewhere you want to keep it before cleaning up. From the
source folder, you can then run:

```sh
flutter clean
```

You can also delete the `mobile-maia-build` folder you created in step 5 once
you no longer need its APK and Python environment. Keep your signing key and
password safe. Reuse the source checkout, SDK installations and download caches
for your next build.

## Common problems

| Problem | What to check |
| --- | --- |
| `git lfs` is not a Git command | Install Git LFS in the same terminal environment as Git, then repeat step 2. |
| Model missing, tiny or wrong checksum | Run `git lfs pull`, then `python3 tool/verify_model.py`. Do not use a source ZIP's pointer as the model. |
| Flutter revision rejected | Check step 3. A different Flutter release is not interchangeable with the pinned one. |
| SDK, NDK, CMake or licenses missing | Check the exact packages in step 4 and rerun `flutter doctor -v`. |
| Python package missing | Repeat step 5 and check that `MAIA_OPERATOR_PYTHON` points to its Python executable. |
| Disk-space check fails | Free space on the build volume and rerun the script. Keep the reserve; do not bypass the check. |
| APK is unsigned or will not install | Install the signed `Mobile-Maia-personal.apk` from step 7, not `app-release.apk`. |
| Existing app has a different signature | Export your games before switching installations; see the start of this guide. |

For help, open a [Stable issue](https://github.com/Dash1971/maia-chess-android/issues)
with your computer's OS, the source tag and the first failing command/error.
Do not include signing keys, passwords or private games.
