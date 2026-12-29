'use strict';
const MANIFEST = 'flutter-app-manifest';
const TEMP = 'flutter-temp-cache';
const CACHE_NAME = 'flutter-app-cache';

const RESOURCES = {"index.html": "e8251418d0ef1e904666623f1a5920fe",
"/": "e8251418d0ef1e904666623f1a5920fe",
"manifest.json": "78b6acadc74bbda1fb33cf1997cd1284",
"version.json": "ac8a61ab068e766b78fff1d38fba4733",
"flutter.js": "24bc71911b75b5f8135c949e27a2984e",
"assets/AssetManifest.bin": "24c4413d8746507a6fa43eb6180de5e5",
"assets/fonts/MaterialIcons-Regular.otf": "d9fa0680fcff00ea64a47ae2c382c030",
"assets/NOTICES": "ce67937baaf6542a4ad623ef76e2b91b",
"assets/AssetManifest.bin.json": "ad40b8a32474feb7d3655f0352e317c9",
"assets/assets/fonts/Barlow-Bold.ttf": "0fbd2e1393bfaf19c6c86b3bb7360139",
"assets/assets/fonts/Barlow-SemiBold.ttf": "5d62ce69283b4f9fb9a09828697c2a3f",
"assets/assets/fonts/Barlow-Medium.ttf": "09726238ea0044aac8f6944abb7ea008",
"assets/assets/fonts/Bitter-Bold.ttf": "3110725045c86ae7308c87689ec7893f",
"assets/assets/fonts/JosefinSans-Bold.ttf": "f25fb738bf47debb2a6ea80e1d27e26b",
"assets/assets/fonts/DMSerifDisplay-Regular.ttf": "771987d35b54bf597422306d61309d65",
"assets/assets/fonts/BarlowCondensed-ExtraBold.ttf": "3d3ce19d63ed4b3d5a78b592853747d0",
"assets/assets/sounds/slide.wav": "bf729ed4f43c977072babbf197f60230",
"assets/assets/sounds/boom.wav": "72051646c5d136cea2ba4f5bbfbd0291",
"assets/assets/sounds/slam.wav": "9e20fea52342014d49b403cd8b83e002",
"assets/assets/sounds/pat.wav": "42aee18c24d9610951d3c6abd30c654e",
"assets/assets/sounds/purr.wav": "59d6073ed7b7d937b70eeea1b5951a90",
"assets/assets/sounds/air.wav": "e9ff3365683d67388d9bfdb41d400705",
"assets/assets/sounds/card.wav": "b1866c78b8d4629b17f7f215e4510d30",
"assets/assets/sounds/book.wav": "e48304738c1450d941e5b97cdb762c2e",
"assets/assets/sounds/note.wav": "22282baeba1b1eb0a61e9d4173af1a4f",
"assets/assets/sounds/stamp.wav": "01a1e6b19faa498f7a13fb6197694751",
"assets/assets/sounds/creak.wav": "277429d01d1c2dd4ff95625af6ec7cd8",
"assets/shaders/stretch_effect.frag": "40d68efbbf360632f614c731219e95f0",
"assets/shaders/ink_sparkle.frag": "ecc85a2e95f5e9f53123dcaf8cb9b6ce",
"assets/packages/cupertino_icons/assets/CupertinoIcons.ttf": "33b7d9392238c04c131b6ce224e13711",
"assets/FontManifest.json": "31bfaf9b24a9a0c79b1a708939a82443",
"icons/Icon-192.png": "17fd23c26f08ba3085fa48e25f11d891",
"icons/Icon-512.png": "72df8a4abb0b09e056934e999fd0d772",
"icons/Icon-maskable-512.png": "21d5c7a0e72d195bd14feb63ab622e7b",
"icons/Icon-maskable-192.png": "181751846b62caeecada428f320009e4",
"canvaskit/skwasm.js": "8060d46e9a4901ca9991edd3a26be4f0",
"canvaskit/skwasm_heavy.js": "740d43a6b8240ef9e23eed8c48840da4",
"canvaskit/chromium/canvaskit.js": "a80c765aaa8af8645c9fb1aae53f9abf",
"canvaskit/chromium/canvaskit.js.symbols": "e2d09f0e434bc118bf67dae526737d07",
"canvaskit/chromium/canvaskit.wasm": "a726e3f75a84fcdf495a15817c63a35d",
"canvaskit/skwasm_heavy.js.symbols": "0755b4fb399918388d71b59ad390b055",
"canvaskit/canvaskit.js": "8331fe38e66b3a898c4f37648aaf7ee2",
"canvaskit/skwasm.js.symbols": "3a4aadf4e8141f284bd524976b1d6bdc",
"canvaskit/canvaskit.js.symbols": "a3c9f77715b642d0437d9c275caba91e",
"canvaskit/skwasm.wasm": "7e5f3afdd3b0747a1fd4517cea239898",
"canvaskit/skwasm_heavy.wasm": "b0be7910760d205ea4e011458df6ee01",
"canvaskit/canvaskit.wasm": "9b6a7830bf26959b200594729d73538e",
"favicon.png": "4e65d13c720bcf9ac97f35777cb9d12d",
"flutter_bootstrap.js": "81ab967c275e2a4485a8092dce9f1b2d",
"main.dart.js": "b114c3228e8aec35dc427f869f3ad067"};
// The application shell files that are downloaded before a service worker can
// start.
const CORE = ["main.dart.js",
"index.html",
"flutter_bootstrap.js",
"assets/AssetManifest.bin.json",
"assets/FontManifest.json"];

// During install, the TEMP cache is populated with the application shell files.
self.addEventListener("install", (event) => {
  self.skipWaiting();
  return event.waitUntil(
    caches.open(TEMP).then((cache) => {
      return cache.addAll(
        CORE.map((value) => new Request(value, {'cache': 'reload'})));
    })
  );
});
// During activate, the cache is populated with the temp files downloaded in
// install. If this service worker is upgrading from one with a saved
// MANIFEST, then use this to retain unchanged resource files.
self.addEventListener("activate", function(event) {
  return event.waitUntil(async function() {
    try {
      var contentCache = await caches.open(CACHE_NAME);
      var tempCache = await caches.open(TEMP);
      var manifestCache = await caches.open(MANIFEST);
      var manifest = await manifestCache.match('manifest');
      // When there is no prior manifest, clear the entire cache.
      if (!manifest) {
        await caches.delete(CACHE_NAME);
        contentCache = await caches.open(CACHE_NAME);
        for (var request of await tempCache.keys()) {
          var response = await tempCache.match(request);
          await contentCache.put(request, response);
        }
        await caches.delete(TEMP);
        // Save the manifest to make future upgrades efficient.
        await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
        // Claim client to enable caching on first launch
        self.clients.claim();
        return;
      }
      var oldManifest = await manifest.json();
      var origin = self.location.origin;
      for (var request of await contentCache.keys()) {
        var key = request.url.substring(origin.length + 1);
        if (key == "") {
          key = "/";
        }
        // If a resource from the old manifest is not in the new cache, or if
        // the MD5 sum has changed, delete it. Otherwise the resource is left
        // in the cache and can be reused by the new service worker.
        if (!RESOURCES[key] || RESOURCES[key] != oldManifest[key]) {
          await contentCache.delete(request);
        }
      }
      // Populate the cache with the app shell TEMP files, potentially overwriting
      // cache files preserved above.
      for (var request of await tempCache.keys()) {
        var response = await tempCache.match(request);
        await contentCache.put(request, response);
      }
      await caches.delete(TEMP);
      // Save the manifest to make future upgrades efficient.
      await manifestCache.put('manifest', new Response(JSON.stringify(RESOURCES)));
      // Claim client to enable caching on first launch
      self.clients.claim();
      return;
    } catch (err) {
      // On an unhandled exception the state of the cache cannot be guaranteed.
      console.error('Failed to upgrade service worker: ' + err);
      await caches.delete(CACHE_NAME);
      await caches.delete(TEMP);
      await caches.delete(MANIFEST);
    }
  }());
});
// The fetch handler redirects requests for RESOURCE files to the service
// worker cache.
self.addEventListener("fetch", (event) => {
  if (event.request.method !== 'GET') {
    return;
  }
  var origin = self.location.origin;
  var key = event.request.url.substring(origin.length + 1);
  // Redirect URLs to the index.html
  if (key.indexOf('?v=') != -1) {
    key = key.split('?v=')[0];
  }
  if (event.request.url == origin || event.request.url.startsWith(origin + '/#') || key == '') {
    key = '/';
  }
  // If the URL is not the RESOURCE list then return to signal that the
  // browser should take over.
  if (!RESOURCES[key]) {
    return;
  }
  // If the URL is the index.html, perform an online-first request.
  if (key == '/') {
    return onlineFirst(event);
  }
  event.respondWith(caches.open(CACHE_NAME)
    .then((cache) =>  {
      return cache.match(event.request).then((response) => {
        // Either respond with the cached resource, or perform a fetch and
        // lazily populate the cache only if the resource was successfully fetched.
        return response || fetch(event.request).then((response) => {
          if (response && Boolean(response.ok)) {
            cache.put(event.request, response.clone());
          }
          return response;
        });
      })
    })
  );
});
self.addEventListener('message', (event) => {
  // SkipWaiting can be used to immediately activate a waiting service worker.
  // This will also require a page refresh triggered by the main worker.
  if (event.data === 'skipWaiting') {
    self.skipWaiting();
    return;
  }
  if (event.data === 'downloadOffline') {
    downloadOffline();
    return;
  }
});
// Download offline will check the RESOURCES for all files not in the cache
// and populate them.
async function downloadOffline() {
  var resources = [];
  var contentCache = await caches.open(CACHE_NAME);
  var currentContent = {};
  for (var request of await contentCache.keys()) {
    var key = request.url.substring(origin.length + 1);
    if (key == "") {
      key = "/";
    }
    currentContent[key] = true;
  }
  for (var resourceKey of Object.keys(RESOURCES)) {
    if (!currentContent[resourceKey]) {
      resources.push(resourceKey);
    }
  }
  return contentCache.addAll(resources);
}
// Attempt to download the resource online before falling back to
// the offline cache.
function onlineFirst(event) {
  return event.respondWith(
    fetch(event.request).then((response) => {
      return caches.open(CACHE_NAME).then((cache) => {
        cache.put(event.request, response.clone());
        return response;
      });
    }).catch((error) => {
      return caches.open(CACHE_NAME).then((cache) => {
        return cache.match(event.request).then((response) => {
          if (response != null) {
            return response;
          }
          throw error;
        });
      });
    })
  );
}
