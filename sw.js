/* Design Book offline cache. Bump VERSION whenever any file changes. */
const VERSION='designbook-v5';
const FILES=['./','index.html','config.js','supabase.js','manifest.webmanifest','icon-192.png','icon-512.png','icon-180.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(VERSION).then(c=>c.addAll(FILES)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==VERSION).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
self.addEventListener('fetch',e=>{
  const u=new URL(e.request.url);
  if(e.request.method!=='GET'||u.origin!==location.origin)return; /* backup traffic goes straight to the network */
  /* app files: use the network so updates arrive; on a weak signal, open from the cache after 4 seconds
     (the network copy still lands in the cache for next time); fall back to the cache offline */
  const net=fetch(e.request).then(r=>{if(r.ok){const c=r.clone();caches.open(VERSION).then(x=>x.put(e.request,c))}return r});
  const cached=()=>caches.match(e.request,{ignoreSearch:true}).then(r=>r||caches.match('index.html'));
  e.waitUntil(net.catch(()=>{}));
  e.respondWith(new Promise(res=>{let done=false;const give=r=>{if(!done&&r){done=true;res(r)}};
    const t=setTimeout(()=>cached().then(r=>r?give(r):null),4000);
    net.then(r=>{clearTimeout(t);give(r)}).catch(()=>{clearTimeout(t);cached().then(r=>give(r||Response.error()))})}));
});
