/// Shown in More → About. Keep in step with the version in pubspec.yaml.
const String appVersion = '2.6.0';

/// True only in the Google Play build (flutter build appbundle --dart-define=PLAY_STORE=true).
/// Google Play does not allow donations through payment systems other than Google Play billing
/// unless the receiver is a registered charity, so the Play build leaves out the Fan Fund.
/// The APK on bahirdarcitysc.com/app keeps it.
const bool playStore = bool.fromEnvironment('PLAY_STORE');
