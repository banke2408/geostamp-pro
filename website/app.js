const menu = document.querySelector('#menu');
const nav = document.querySelector('#nav');
const dialog = document.querySelector('dialog');
function expand(open) {
  nav.classList.toggle('open',open);
  menu.setAttribute('aria-expanded',String(open));
}
menu.onclick = () => expand(!nav.classList.contains('open'));
document.addEventListener('click',e=>{if(!menu.contains(e.target)) expand(false)});
document.addEventListener('keydown',e=>{
  if(e.key==='Escape' && nav.classList.contains('open')) {
    expand(false);
    menu.focus();
  }
});
document.querySelector('#qr').onclick=()=>dialog.showModal();
dialog.onclick = e=>{
  const r=dialog.getBoundingClientRect();
  if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom) dialog.close();
};

const byId = id => document.getElementById(id);
const installTabs = document.querySelectorAll('.install-tabs button');
function instructions(ios) {
  installTabs[0].setAttribute('aria-pressed',String(!ios));
  installTabs[1].setAttribute('aria-pressed',String(ios));
  byId('iosSteps').hidden = !ios;
  byId('androidSteps').hidden = ios;
}
function platform(ios) {
  byId('androidTab').setAttribute('aria-pressed',String(!ios));
  byId('iosTab').setAttribute('aria-pressed',String(ios));
  byId('webPanel').hidden = !ios;
  byId('apkPanel').hidden = ios;
  const image = ios ? 'assets/camera-qr.png' : 'assets/download.png';
  const title = ios ? 'Scan to open camera' : 'Scan to download';
  byId('qr').querySelector('img').src = image;
  byId('qr').querySelector('span').textContent = ios ? 'Scan to open' : title;
  byId('qr').setAttribute('aria-label',ios?'Enlarge iPhone camera QR code':'Enlarge download QR code');
  byId('qr-title').textContent = title;
  dialog.querySelector('img').src = image;
  dialog.querySelector('img').alt = ios ? 'iPhone web camera QR code' : 'Android APK QR code';
  dialog.querySelector('p').textContent = ios ? 'GeoStamp Pro · iPhone web app' : 'GeoStamp Pro 1.0.0 · Android ARM64';
  dialog.querySelector('a').href = image;
  dialog.querySelector('a').download = ios ? 'GeoStamp-iPhone-QR.png' : 'GeoStamp-Android-QR.png';
  instructions(ios);
}
byId('iosTab').onclick=()=>platform(true);
byId('androidTab').onclick=()=>platform(false);
installTabs.forEach((btn,i)=>btn.onclick=()=>instructions(i===1));
platform(/iPhone|iPod|iPad/.test(navigator.userAgent) || (navigator.platform==='MacIntel' && navigator.maxTouchPoints>1));
