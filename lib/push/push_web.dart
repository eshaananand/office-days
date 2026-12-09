import 'dart:js_interop';

@JS('officeDaysPush')
external _Bridge? get _bridge;

extension type _Bridge._(JSObject _) implements JSObject {
  external void configure(String api, String publicKey);
  external String status();
  external String timeZone();
  external JSPromise<JSString> enable();
  external JSPromise<JSString> sync(String json);
  external JSPromise<JSString> disable();
  external JSPromise<JSString> test();
}

/// Thin wrapper over `window.officeDaysPush` (web/push.js). Every call
/// answers with a short word such as 'granted', 'denied', 'ok' or 'error'.
class Push {
  static void configure(String api, String publicKey) => _bridge?.configure(api, publicKey);

  /// 'unsupported' | 'default' | 'granted' | 'denied'
  static String status() => _bridge?.status() ?? 'unsupported';

  static String timeZone() => _bridge?.timeZone() ?? 'UTC';

  /// Asks for permission, so call it directly from a tap handler.
  static Future<String> enable() => _run(_bridge?.enable(), 'unsupported');
  static Future<String> sync(String json) => _run(_bridge?.sync(json), 'not-allowed');
  static Future<String> disable() => _run(_bridge?.disable(), 'ok');
  static Future<String> test() => _run(_bridge?.test(), 'not-allowed');

  static Future<String> _run(JSPromise<JSString>? promise, String missing) async {
    if (promise == null) return missing;
    try {
      return (await promise.toDart).toDart;
    } catch (_) {
      return 'error';
    }
  }
}
