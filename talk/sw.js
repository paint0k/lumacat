// Opens at once from the phone, checks for a newer page behind it.
const N='lc-talk-1',F=['./','manifest.webmanifest','icon-192.png','icon-512.png','icon-m192.png','icon-m512.png'];
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(N).then(c=>c.addAll(F)))});
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==N&&x.startsWith('lc-talk')).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{if(e.request.method!=='GET')return;const u=new URL(e.request.url);if(!u.href.startsWith(self.registration.scope))return;const k=u.pathname===new URL(self.registration.scope).pathname?'./':e.request;
 e.respondWith(caches.open(N).then(async c=>{const h=await c.match(k),f=fetch(e.request).then(r=>{if(r.ok)c.put(k,r.clone());return r});if(h){e.waitUntil(f.catch(()=>{}));return h}return f}))});
