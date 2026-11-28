
  (function(){
    function updateLynnayaNetworkStatus(){
      var el=document.getElementById('offline-status');
      if(!el) return;
      var online=navigator.onLine!==false;
      el.textContent=online?'🟢 Online':'🟠 Offline mode';
      el.classList.toggle('offline',!online);
      el.title=online?'Connected. Local hotel data remains stored on this device.':'Offline mode: local PMS/POS functions continue using data stored on this device. Internet-only services may be unavailable.';
    }
    window.addEventListener('online',updateLynnayaNetworkStatus);
    window.addEventListener('offline',updateLynnayaNetworkStatus);
    updateLynnayaNetworkStatus();
  })();
   