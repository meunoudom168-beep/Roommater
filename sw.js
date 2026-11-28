/* Lynnaya Oudom Resort PMS PWA service worker */
'use strict';
const CACHE_PREFIX = 'lynnaya-pms-pwa-';
const CACHE_VERSION = 'v82-booking-id-cache-repair-20261129';
const SHELL_CACHE = CACHE_PREFIX + CACHE_VERSION;
const RUNTIME_CACHE = CACHE_PREFIX + 'runtime-v82-booking-id-cache-repair-20261129';
const APP_SHELL = [
  './',
  './index.html',
  './manifest.webmanifest',
  './icon-192.png',
  './icon-512.png'
];

self.addEventListener('install', event => {
  event.waitUntil((async () => {
    const cache = await caches.open(SHELL_CACHE);
    await cache.addAll(APP_SHELL);
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.filter(key =>
      key.startsWith(CACHE_PREFIX) && key !== SHELL_CACHE && key !== RUNTIME_CACHE
    ).map(key => caches.delete(key)));
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);

  // Navigations: prefer the newest app, fall back to the cached app shell.
  if (request.mode === 'navigate') {
    event.respondWith((async () => {
      try {
        const response = await fetch(request);
        if (response && response.ok && url.origin === self.location.origin) {
          const cache = await caches.open(SHELL_CACHE);
          cache.put('./index.html', response.clone());
        }
        return response;
      } catch (_) {
        return (await caches.match(request)) ||
               (await caches.match('./index.html')) ||
               new Response('The app is not available offline yet. Open it once while online.', {
                 status: 503, headers: {'Content-Type':'text/plain; charset=utf-8'}
               });
      }
    })());
    return;
  }

  // Same-origin app files and external libraries: use cached copies when offline,
  // and save successful network responses for later use.
  event.respondWith((async () => {
    const cached = await caches.match(request);
    if (cached) return cached;
    try {
      const response = await fetch(request);
      if (response && (response.ok || response.type === 'opaque')) {
        const cache = await caches.open(RUNTIME_CACHE);
        cache.put(request, response.clone()).catch(() => {});
      }
      return response;
    } catch (_) {
      return cached || Response.error();
    }
  })());
});
