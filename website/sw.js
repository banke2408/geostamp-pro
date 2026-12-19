// Only the public camera shell is cached. No user photos or GPS data.
const version = 'geostamp-camera-3';
const shell = [
  '/camera/', '/camera/camera.css', '/camera/camera.js', '/camera/stamp.js', '/camera/place.js', '/assets/map.svg',
  '/camera/branding.js', '/camera/vendor/qrcode.js',
  '/assets/braies.webp', '/assets/dm.woff2', '/assets/mark.svg',
  '/assets/app-180.png', '/assets/app-192.png', '/assets/app-512.png', '/manifest.webmanifest'
];
self.addEventListener('install', event=>{
  event.waitUntil(caches.open(version).then(cache=>cache.addAll(shell)).then(()=>self.skipWaiting()));
});
self.addEventListener('activate', event=>{
  event.waitUntil((async()=>{
    for(const key of await caches.keys()){
      if(key.startsWith('geostamp-camera-') && key!==version) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});
self.addEventListener('fetch',event=>{
  const {request} = event;
  const url = new URL(request.url);
  if(request.method!=='GET'||url.origin!==self.location.origin) return;
  const path=['/camera','/camera/index.html'].includes(url.pathname)?'/camera/':url.pathname;
  if(!shell.includes(path)) return;
  event.respondWith((async()=>{
    const cache = await caches.open(version);
    const hit=await cache.match(path);
    if(hit) return hit;
    return fetch(request);
  })());
});
