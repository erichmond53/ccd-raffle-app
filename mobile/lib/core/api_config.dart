/// Build-time config for the WordPress REST API this app talks to.
///
/// Pass these at build/run time, e.g.:
///   flutter build ios --dart-define-from-file=defines.json (holds CCD_API_KEY)
/// DEVICE_ID is optional: without it each install generates its own ID
/// (see StaffSession).
class ApiConfig {
  static const String baseUrl = 'https://carsandcoffeedarien.com/wp-json/ccd-raffle/v1';

  static const String apiKey = String.fromEnvironment('CCD_API_KEY', defaultValue: '');

  static const String deviceIdOverride = String.fromEnvironment('DEVICE_ID', defaultValue: '');
}
