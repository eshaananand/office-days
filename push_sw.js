// Reminder service worker.
//
// It does one job: when the reminder service sends a push, show the
// notification, and open the app when it is tapped. It has no fetch handler
// and caches nothing, so it never serves an old build.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => event.waitUntil(self.clients.claim()));

self.addEventListener('push', (event) => {
  event.waitUntil(
    self.registration.showNotification('Office Days', {
      body: 'At the office today? Tap to log it.',
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      tag: 'office-day', // a repeat replaces the earlier one, never stacks
      silent: true,
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    (async () => {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      for (const w of windows) {
        if ('focus' in w) return w.focus();
      }
      return self.clients.openWindow(self.registration.scope);
    })(),
  );
});
