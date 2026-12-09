/// Used where there is no browser (Android, iOS, desktop, tests).
class Push {
  static void configure(String api, String publicKey) {}
  static String status() => 'unsupported';
  static String timeZone() => 'UTC';
  static Future<String> enable() async => 'unsupported';
  static Future<String> sync(String json) async => 'not-allowed';
  static Future<String> disable() async => 'ok';
  static Future<String> test() async => 'not-allowed';
}
