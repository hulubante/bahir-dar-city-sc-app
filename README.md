# Bahir Dar City SC — Android app

Official app of Bahir Dar City Sport Club (package `com.bahirdarcitysc.app`).
Built with Flutter. Data comes from the club system at https://bahirdarcitysc.com/bdk-admin/api.php.

## How a build happens
Every push to `main` runs **Actions → Build Android app**. When it finishes, open the run and download
the artifact **bahir-dar-city-sc-app** (contains `app-release.apk` and `app-release.aab`).

## Signing
Builds are signed with the club key when these repository secrets exist
(Settings → Secrets and variables → Actions):
`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`.
Without them the build is a test build that cannot be installed over the current app.
Never commit the keystore or its passwords to this repository.

## Google Play
- The `.aab` in each build is the Google Play file. It targets Android 16 (API 36), as Play requires since 31 Aug 2026.
- The Play build is made with `--dart-define=PLAY_STORE=true`: it leaves out the Fan Fund (Google Play only allows
  donations outside Play billing for registered charities). The `.apk` files for bahirdarcitysc.com/app keep it.
- Privacy policy: https://bahirdarcitysc.com/privacy-policy · Account deletion: https://bahirdarcitysc.com/delete-account
  (both are also in the app under More).
- Raise `version:` in pubspec.yaml (the number after `+` must go up) and `appVersion` in lib/version.dart for every Play upload.
