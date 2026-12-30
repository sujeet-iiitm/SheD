// Shows order notifications in the browser, even when the SheD tab is closed.
// The Firebase web SDK registers this file by name, so do not rename it.

self.addEventListener('push', (event) => {
  let message = {};
  try {
    message = event.data.json();
  } catch (_) {
    // No readable payload: still show something, because browsers require it.
  }
  const { title = 'SheD', body = 'You have an order update.' } = message.notification ?? {};
  const data = message.data ?? {};
  event.waitUntil(
    self.registration.showNotification(title, {
      body,
      tag: data.tag,
      renotify: Boolean(data.tag),
      icon: 'icons/Icon-192.png',
      // A new order stays on screen until the shop reacts.
      requireInteraction: data.event === 'PLACED',
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((tabs) =>
      tabs.length ? tabs[0].focus() : self.clients.openWindow('/'),
    ),
  );
});
