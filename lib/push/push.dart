/// Reminder notifications. On the web this talks to `web/push.js`; on other
/// platforms it is a stub that reports "unsupported" until native
/// notifications are added.
library;

export 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart';
