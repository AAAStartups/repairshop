// Loaded both by the app and as a dedicated, narrowly scoped notification worker.
if (typeof window === "undefined") {
  self.addEventListener("install", e => e.waitUntil(self.skipWaiting()));
  self.addEventListener("push", e => {
    if (!e.data) return;
    const data = e.data.json();
    e.waitUntil(self.registration.showNotification(data.title, {
      body: data.body, tag: "repair-update", icon: "/icons/Icon-192.png"
    }));
  });
  self.addEventListener("notificationclick", e => {
    e.notification.close();
    e.waitUntil((async () => {
      const windows = await self.clients.matchAll({type:"window",includeUncontrolled:true});
      const tab = windows.find(w=>new URL(w.url).origin===self.location.origin);
      return tab ? tab.focus() : self.clients.openWindow("/");
    })());
  });
} else {
  window.fixilexPush = async (action,key) => {
    if (!("serviceWorker" in navigator && "PushManager" in window && "Notification" in window))
      throw Error("Notifications unavailable");
    if(action==="enable" && await Notification.requestPermission()!=="granted") throw Error("Permission denied");
    const scope="/repair-alerts/";
    let reg=await navigator.serviceWorker.getRegistration(scope);
    if(!reg || new URL(reg.scope).pathname!==scope){
      if(action!=="enable") return "";
      reg=await navigator.serviceWorker.register("/alerts.js",{scope});
    }
    const worker=reg.installing||reg.waiting;
    if(!reg.active && worker)await new Promise((resolve,reject)=>{
      const timer=setTimeout(()=>reject(Error("Worker activation timed out")),10000);
      const check=()=>{if(worker.state==="activated"){clearTimeout(timer);resolve()}};
      worker.addEventListener("statechange",check);check();
    });
    let sub=await reg.pushManager.getSubscription();
    if(action==="disable"){
      if(sub)await sub.unsubscribe();
      return sub?.endpoint||"";
    }
    if(action==="enable" && !sub){
      sub=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:key});
    }
    return sub?JSON.stringify(sub.toJSON()):"";
  };
  window.fixilexPosition=()=>new Promise((resolve,reject)=>
    navigator.geolocation.getCurrentPosition(p=>resolve(JSON.stringify({
      latitude:p.coords.latitude,longitude:p.coords.longitude
    })),reject,{timeout:12000,maximumAge:10000,enableHighAccuracy:true}));
}
