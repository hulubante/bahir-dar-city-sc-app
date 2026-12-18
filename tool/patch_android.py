"""Adjusts the Android project that `flutter create` generates:
signing with the club key, minimum Android version, permissions and the app name.
Fails loudly if Flutter's template has changed, so a bad build is never produced silently."""
import re, sys, pathlib

def die(msg):
    print('patch_android: ' + msg); sys.exit(1)

g = pathlib.Path('android/app/build.gradle.kts')
if not g.exists():
    die('android/app/build.gradle.kts not found')
s = g.read_text()

if 'import java.util.Properties' not in s:
    s = 'import java.util.Properties\nimport java.io.FileInputStream\n\n' + s

if 'keystoreProperties' not in s:
    s = s.replace('android {', '''val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {''', 1)

s, n = re.subn(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 23', s)
if n == 0 and 'minSdk = 23' not in s:
    die('minSdk line not found')

# Google Play: new apps and updates must target Android 16 (API 36) or higher (since 31 Aug 2026)
s, n = re.subn(r'targetSdk\s*=\s*flutter\.targetSdkVersion', 'targetSdk = maxOf(flutter.targetSdkVersion, 36)', s)
if n == 0 and 'targetSdk = maxOf(' not in s:
    die('targetSdk line not found')
s, n = re.subn(r'compileSdk\s*=\s*flutter\.compileSdkVersion', 'compileSdk = maxOf(flutter.compileSdkVersion, 36)', s)
if n == 0 and 'compileSdk = maxOf(' not in s:
    die('compileSdk line not found')

if 'signingConfigs {' not in s:
    s, n = re.subn(r'(\n\s*buildTypes\s*\{)', '''
    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }
\\1''', s, count=1)
    if n == 0:
        die('buildTypes block not found')

s, n = re.subn(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
               'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', s)
if n == 0 and 'signingConfigs.getByName("release")' not in s:
    die('release signingConfig line not found')

if 'applicationId = "com.bahirdarcitysc.app"' not in s:
    die('unexpected applicationId (must be com.bahirdarcitysc.app)')
g.write_text(s)

m = pathlib.Path('android/app/src/main/AndroidManifest.xml')
x = m.read_text()
perms = ['android.permission.INTERNET', 'android.permission.POST_NOTIFICATIONS']
for p in perms:
    if p not in x:
        x = x.replace('<application', f'<uses-permission android:name="{p}"/>\n    <application', 1)
x = re.sub(r'android:label="[^"]*"', 'android:label="Bahir Dar SC"', x, count=1)
m.write_text(x)
# Android developer verification: proof that this signing key belongs to our Play Console account
import shutil
a = pathlib.Path('android/app/src/main/assets'); a.mkdir(parents=True, exist_ok=True)
shutil.copy('tool/adi-registration.properties', a / 'adi-registration.properties')
print('patch_android: ok')
