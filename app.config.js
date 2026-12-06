// Bazargebeya Android app configuration (Expo). BUILD_NUMBER comes from the GitHub build.
module.exports = () => ({
  name: 'Bazargebeya',
  slug: 'bazargebeya',
  version: '1.1.0',
  orientation: 'portrait',
  icon: './assets/icon.png',
  userInterfaceStyle: 'light',
  backgroundColor: '#f4f4f2',
  android: {
    package: 'com.bazargebeya.app',
    versionCode: Number(process.env.BUILD_NUMBER || 1),
    adaptiveIcon: { foregroundImage: './assets/adaptive-icon.png', backgroundColor: '#ffffff' },
    permissions: ['ACCESS_COARSE_LOCATION', 'ACCESS_FINE_LOCATION'],
  },
  plugins: [
    ['expo-location', { locationWhenInUsePermission: 'Bazargebeya uses your location only to add your delivery point to a quote request.' }],
  ],
});
