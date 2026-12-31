# Run Suvarna on an Android phone

The Android runner uses the existing ignored `app/.env.home.json` config.
It needs only the Supabase project URL and the `sb_publishable_…` key.

## Windows setup

In Android Studio, open **Tools → SDK Manager**. Under **SDK Tools** install
**Android SDK Command-line Tools (latest)** and **Android SDK Platform-Tools**.
This Flutter SDK's runner uses **Android SDK Platform 36** under **SDK
Platforms** and **NDK (Side by side) 28.2.13676358** under **SDK Tools →
Show Package Details**. Install those if they are missing. Then review the
licenses in PowerShell:

```powershell
flutter doctor --android-licenses
flutter doctor -v
```

## Phone settings and launch

1. Open **Settings → About phone**, find **Build number** (sometimes under
   **Software information**), tap it seven times and enter your PIN if asked.
2. Open **Developer options** and enable **USB debugging**.
3. Connect the unlocked phone with a USB data cable. Tap **Allow** on the USB
   debugging prompt. If Windows shows no device, try **File transfer** in
   the USB notification and install your phone maker's Windows USB driver.

From the repository root:

```powershell
cd app
git check-ignore -v -- .env.home.json
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices -l
flutter devices
flutter pub get
flutter run -d YOUR_ANDROID_DEVICE_ID --dart-define-from-file=.env.home.json
```

Replace `YOUR_ANDROID_DEVICE_ID` with the Android device ID shown by
`flutter devices`. If ADB reports `unauthorized`, unlock the phone and
accept the prompt before running Flutter. Home should show published prices
from Supabase on the phone's Wi-Fi or mobile data.

## Release smoke test

```powershell
flutter build apk --release --dart-define-from-file=.env.home.json
& "$env:LOCALAPPDATA\Android\Sdk\build-tools\36.0.0\aapt2.exe" dump permissions build\app\outputs\flutter-apk\app-release.apk
flutter run --release -d YOUR_ANDROID_DEVICE_ID --dart-define-from-file=.env.home.json
```

The permission list should include `android.permission.INTERNET` from the
main manifest. The generated Android application ID and debug signing are
for local testing. Production release signing is a separate setup.

For the current tester APK, add `--dart-define=ENABLE_SPOT_HISTORY_PREVIEW=true`
to the build command. The app can then show the clearly labelled daily spot
series from Supabase when it has more observations than published history.
The app’s live quote and previous-rate comparison use the published rate
tables.
