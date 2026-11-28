
  (function(){
    window.__lynnayaPWA = window.__lynnayaPWA || {installPrompt:null};
    window.installLynnayaApp = async function(){
      const p = window.__lynnayaPWA.installPrompt;
      if(p){ p.prompt(); try{ await p.userChoice; }catch(e){} window.__lynnayaPWA.installPrompt=null; return; }
      alert('If your browser does not show the install prompt, open the browser menu and choose “Install app” or “Add to Home screen”.');
    };
    window.addEventListener('beforeinstallprompt', function(e){ e.preventDefault(); window.__lynnayaPWA.installPrompt=e; window.dispatchEvent(new Event('lynnaya-pwa-install-available')); });
    window.addEventListener('appinstalled', function(){ window.__lynnayaPWA.installPrompt=null; window.dispatchEvent(new Event('lynnaya-pwa-installed')); });
    if ('serviceWorker' in navigator) navigator.serviceWorker.register('./sw.js?v=35-pwa-logo',{updateViaCache:'none'}).catch(function(err){ console.warn('PWA service worker registration failed', err); });
  })();
   