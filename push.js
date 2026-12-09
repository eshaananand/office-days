// Browser side of the reminder, called from the Flutter app (lib/push).
//
// Every function answers with a short word and never throws, so the Dart
// side stays simple. Nothing here runs until the user switches the reminder
// on: no permission prompt, no service worker, no network call.
(function () {
  var api = '';
  var key = '';

  function supported() {
    return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window;
  }

  function keyBytes() {
    var b64 = key.replace(/-/g, '+').replace(/_/g, '/');
    var raw = atob(b64 + '==='.slice((b64.length + 3) % 4));
    var out = new Uint8Array(raw.length);
    for (var i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
    return out;
  }

  // This device's push subscription; made on demand when `create` is true.
  async function subscription(create) {
    await navigator.serviceWorker.register('push_sw.js');
    var reg = await navigator.serviceWorker.ready;
    var sub = await reg.pushManager.getSubscription();
    if (sub || !create) return sub;
    var options = { userVisibleOnly: true, applicationServerKey: keyBytes() };
    try {
      return await reg.pushManager.subscribe(options);
    } catch (e) {
      // Left over from an older signing key: drop it and subscribe again.
      var old = await reg.pushManager.getSubscription();
      if (!old) throw e;
      await old.unsubscribe();
      return reg.pushManager.subscribe(options);
    }
  }

  async function post(path, body) {
    var res = await fetch(api + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body),
    });
    var json = {};
    try { json = await res.json(); } catch (e) {}
    return { ok: res.ok, body: json };
  }

  window.officeDaysPush = {
    configure: function (apiUrl, publicKey) { api = apiUrl; key = publicKey; },

    // 'unsupported' | 'default' | 'granted' | 'denied'
    status: function () { return supported() ? Notification.permission : 'unsupported'; },

    timeZone: function () {
      try { return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC'; } catch (e) { return 'UTC'; }
    },

    // Ask for permission and subscribe. Must be called straight from a tap:
    // the permission request is the first thing it does.
    enable: async function () {
      if (!supported()) return 'unsupported';
      try {
        var permission = await Notification.requestPermission();
        if (permission !== 'granted') return permission;
        await subscription(true);
        return 'granted';
      } catch (e) {
        return 'error';
      }
    },

    // Send the schedule (JSON text from the app) for this device.
    sync: async function (json) {
      if (!supported() || Notification.permission !== 'granted') return 'not-allowed';
      try {
        var sub = await subscription(true);
        var body = JSON.parse(json);
        body.subscription = { endpoint: sub.endpoint };
        var res = await post('/sync', body);
        return res.ok ? 'ok' : 'error';
      } catch (e) {
        return 'error';
      }
    },

    // Forget this device on the service. The browser subscription is kept,
    // so switching the reminder back on is instant.
    disable: async function () {
      if (!supported()) return 'ok';
      try {
        var reg = await navigator.serviceWorker.getRegistration();
        var sub = reg && (await reg.pushManager.getSubscription());
        if (sub) await post('/unsubscribe', { endpoint: sub.endpoint });
        return 'ok';
      } catch (e) {
        return 'error';
      }
    },

    // Ask the service to push to this device right now.
    test: async function () {
      if (!supported() || Notification.permission !== 'granted') return 'not-allowed';
      try {
        var sub = await subscription(false);
        if (!sub) return 'error';
        var res = await post('/test', { endpoint: sub.endpoint });
        return res.ok && res.body.ok ? 'ok' : 'error';
      } catch (e) {
        return 'error';
      }
    },
  };
})();
