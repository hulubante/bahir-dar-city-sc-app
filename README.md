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
