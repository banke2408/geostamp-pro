import {setupLogo} from './branding.js';
import {fresh,drawStamp} from './stamp.js';

import {requestPlace,nearPlace,forgetPlace} from './place.js';

const $ = id => document.getElementById(id);
const video = document.querySelector('video');
const overlay = document.querySelector('#finder canvas');
const ctx = overlay.getContext('2d');
const geo = $('geo');
let facing = 'environment', stream, state = 'idle', generation = 0;
let position, watch, locationRun = 0, gpsIssue = '', outputUrl, file;
let nativeImage;
const online = $('online');
let previewRequested=false;
let photo=null;
let companyLogo=null;
const sampleMap=new Image();
const display=$('display');
function fitFrame() {
  const ratio=state==='live' && video.videoWidth ? video.videoHeight/video.videoWidth :
    state==='review' && photo ? photo.base.height/photo.base.width : 0;
  display.classList.toggle('media',!!ratio);
  if(ratio)display.style.setProperty('--frame-height',Math.round(display.clientWidth*ratio)+'px');
  else display.style.removeProperty('--frame-height');
}
function options(){
  return {caption:$('caption').value.trim(),theme:$('theme').value,corner:$('corner').value,
    logo:companyLogo,qr:$('locationQR').checked};
}
function sampleStamp() {
  const canvas=$('demoStamp');
  if(!canvas.clientWidth||!canvas.clientHeight)return;
  canvas.width=Math.round(canvas.clientWidth*3);
  canvas.height=Math.round(canvas.clientHeight*3);
  const detail=geo.checked && online.checked;
  $('sample').classList.toggle('top',$('corner').value==='top');
  drawStamp(canvas.getContext('2d'),{
    ...options(),
    coords:geo.checked?{latitude:46.69470,longitude:12.0854}:null,
    date:new Date(2026,5,14,8,42,15),
    address:detail?'Lago di Braies, Braies, South Tyrol, 39030, Italy':'',
    map:detail&&sampleMap.naturalWidth?{illustration:sampleMap}:null,manual:true
  });
}

function onlineStatus(text){
  if($('placeStatus').textContent!==text) $('placeStatus').textContent=text;
}
function onlinePreview(data) {
  if(!online.checked || !data.coords){
    onlineStatus('');
    return;
  }
  // Request once on enabling this option or starting the camera, never per GPS tick.
  if(!previewRequested && data.coords.accuracy<=100){
    previewRequested=true;
    requestPlace(data.coords).done.then(()=>{if(state==='live'||state==='backup')update()});
  }
  const hit=nearPlace(data.coords);
  if(!hit){
    onlineStatus('Map and address will update when you take a photo.');
    return;
  }
  data.address=hit.address;
  data.map=hit.map;
  onlineStatus(hit.loading ? 'Getting map and address…' :
    hit.map && hit.address ? 'Check the address after capture.' :
    'Some details are unavailable. Retry or enter the address after capture.');
}


function message(text) { if($('notice').textContent !== text) $('notice').textContent = text; }
function show(mode) {
  state = mode;
  const live = mode === 'live', backup = mode === 'backup';
  $('sample').hidden = !['idle','starting','backup'].includes(mode);
  $('finder').hidden = !live;
  $('busy').hidden = !['starting','saving'].includes(mode);
  $('busy').textContent = mode === 'saving' ? 'Preparing photo…' : 'Starting camera…';
  $('setup').hidden = mode !== 'idle';
  $('entry').hidden = mode !== 'idle' && !backup;
  $('start').querySelector('span').textContent = backup ? 'Retry camera' : 'Start camera';
  $('install').hidden = backup || matchMedia('(display-mode: standalone)').matches || !!navigator.standalone;
  $('prefs').hidden = !live && !backup && mode !== 'idle';
  $('onlineRow').hidden=$('prefs').hidden || !geo.checked;
  $('disclosure').hidden=mode!=='idle' && online.checked;
  if(mode==='idle') onlineStatus('');
  $('capture').hidden = !live;
  $('backup').hidden = !backup;
  $('failure').hidden = !backup;
  $('result').hidden = $('review').hidden = mode !== 'review';
  fitFrame();
  if(!$('sample').hidden)sampleStamp();
  update();
}
function stopWatching() {
  ++locationRun;
  previewRequested=false;
  if(watch != null) navigator.geolocation.clearWatch(watch);
  watch = position = undefined;
  gpsIssue = '';
}
function locate() {
  stopWatching();
  if(!geo.checked) return;
  const run = locationRun;
  const fail = error => {
    if(run!==locationRun) return;
    position = undefined;
    gpsIssue = error.code===1 ? 'Location blocked. Allow it in website settings or turn GPS off.' :
      'No recent location. Move outdoors, retry GPS or switch it off.';
    update();
  };
  try {
    watch = navigator.geolocation.watchPosition(fix=>{
      if(run!==locationRun) return;
      position=fix;
      gpsIssue='';
      update();
    },fail,{enableHighAccuracy:true,maximumAge:0,timeout:14000});
  } catch { fail({}); }
}
function stampData(date) {
  return {date,coords:geo.checked && fresh(position,date.getTime()) ? position.coords : null,
    ...options()};
}
function update() {
  const active = state==='live' || state==='backup';
  const data=stampData(new Date());
  const ready = active && !!data.coords;
  const status = !geo.checked ? 'Time stamp only' : !active ? 'Include GPS location' :
    ready ? 'GPS ± '+Math.ceil(data.coords.accuracy)+' m' : gpsIssue ? 'GPS unavailable' : 'Finding GPS…';
  if($('geoText').textContent!==status) $('geoText').textContent=status;
  geo.parentElement.classList.toggle('ready',ready);
  if(!active) return;
  if(geo.checked && position && !ready && !gpsIssue) gpsIssue='Location reading expired. Switch GPS off and on to retry, or leave it off for time only.';
  onlinePreview(data);
  const waiting = geo.checked && !ready;
  $('shutter').disabled = waiting || video.readyState<2 || !video.videoWidth;
  $('native').disabled = waiting;
  if(state==='live'){
    message(waiting ? gpsIssue || 'Waiting for a GPS fix. Switch GPS off for time only.' :
      data.coords?.accuracy>100 ? 'Approximate location. Check accuracy before sharing.' : '');
    if(video.videoWidth && video.videoHeight){
      const scale=Math.min(1,1280/Math.max(video.videoWidth,video.videoHeight));
      const w=Math.round(video.videoWidth*scale), h=Math.round(video.videoHeight*scale);
      if(overlay.width!==w || overlay.height!==h){overlay.width=w;overlay.height=h;}
      ctx.clearRect(0,0,w,h);
      drawStamp(ctx,data);
    }
  } else if(!waiting && !nativeImage) {
    message('');
  } else if(nativeImage && !waiting) {
    message('Tap Finish photo to stamp the current time and selected location settings.');
  } else if(waiting) {
    message(gpsIssue || 'Waiting for GPS. Turn it off to use the phone camera without coordinates.');
  }
}
function stopMedia() {
  generation++;
  stopWatching();
  if(stream) stream.getTracks().forEach(track=>{track.onended=null;track.stop()});
  stream=null;
  video.srcObject=null;
}
function reset() {
  stopMedia();
  if(outputUrl) URL.revokeObjectURL(outputUrl);
  if(photo)photo.base.width=photo.base.height=1;
  photo=null;
  $('addressField').value='';
  if(nativeImage) URL.revokeObjectURL(nativeImage.src);
  file = outputUrl = nativeImage = null;
  $('result').removeAttribute('src');
  $('download').removeAttribute('href');
  $('nativeFile').value='';
  $('native').textContent='Use phone camera';
  message('');
  show('idle');
}
function fallback(text) {
  stopMedia();
  $('failure').textContent=text;
  show('backup');
  locate();
}
async function start() {
  reset();
  show('starting');
  const id=generation;
  if(!navigator.mediaDevices?.getUserMedia) {
    fallback('Live preview is unavailable. Use the phone camera or open this page in Safari.');
    return;
  }
  try {
    const feed = await navigator.mediaDevices.getUserMedia({
      video:{facingMode:{ideal:facing},width:{ideal:2560},height:{ideal:1920}},audio:false
    });
    if(generation!==id){feed.getTracks().forEach(t=>t.stop());return;}
    stream=feed;
    stream.getVideoTracks()[0].onended=()=>{
      if(generation===id) {reset();message('Camera paused. Tap Start camera to resume.');}
    };
    video.srcObject=stream;
    await video.play();
    if(generation!==id) return;
    show('live');
    locate();
  }catch(error){
    if(generation!==id) return;
    fallback(error.name==='NotAllowedError' ?
      'Camera access is blocked. Allow it in website settings or use the phone camera below.' :
      'Could not start live video. Close other camera apps or use the phone camera below.');
  }
}
function prepareShare(blob, data) {
  if(outputUrl) URL.revokeObjectURL(outputUrl);
  outputUrl=URL.createObjectURL(blob);
  const name='GeoStamp-'+data.date.toISOString().replace(/[:.]/g,'-')+'.jpg';
  file = new File([blob],name,{type:'image/jpeg'});
  $('result').src=outputUrl;
  $('download').href=outputUrl;
  $('download').download=name;
  let canShare=false;
  try { canShare=!!navigator.share && !!navigator.canShare?.({files:[file]}); } catch {}
  $('share').hidden=!canShare;
  $('corrections').hidden=!data.coords;
  const missing=[];
  if(data.online && !data.map) missing.push('Map unavailable.');
  if(data.online && !data.address && !data.manual) missing.push('Address unavailable.');
  $('retryPlace').hidden=missing.length===0;
  $('addressEdit').textContent=data.address?'Edit address':'Add address';
  $('reviewText').textContent = !data.coords ? 'Time stamp only. No GPS coordinates added.' :
    [...missing, data.address ? 'Check the address before sharing.' : 'Your GPS coordinates are visible.'].join(' ');
  $('saveHint').textContent = canShare ?
    'On iPhone, tap Share, then Save Image. Save before leaving this page.' :
    'Download the JPEG or press and hold the photo to save it before leaving.';
  message('');
  show('review');
}
function capture(source,date) {
  if(!['live','backup'].includes(state)) return;
  const data=stampData(date);
  if(geo.checked && !data.coords){
    message('No fresh GPS fix. Wait for location or turn GPS off.');
    return;
  }
  const canvas=document.createElement('canvas');
  const w=source.videoWidth||source.naturalWidth, h=source.videoHeight||source.naturalHeight;
  if(!w || !h){message('Waiting for the camera image. Try again.');return;}
  const ratio=Math.min(1,4096/Math.max(w,h),Math.sqrt(12000000/(w*h)));
  canvas.width=Math.round(w*ratio);
  canvas.height=Math.round(h*ratio);
  try{
    const out=canvas.getContext('2d');
    out.drawImage(source,0,0,canvas.width,canvas.height);
    data.online=!!(online.checked && data.coords);
    photo={base:canvas,data};
    stopMedia();
    show('saving');
    if(nativeImage){URL.revokeObjectURL(nativeImage.src);nativeImage=null;}
    finishPhoto();
  } catch {
    reset();
    message('Could not process this image. Try a smaller photo.');
  }
}

// Freeze the pixels, time and fix before awaiting network responses. Edits are
// drawn from the clean frame, so a correction never leaves text underneath.
async function finishPhoto(retry=false, edit=false){
  const shot=photo;
  const {base,data}=shot;
  const canvas=document.createElement('canvas');
  show('saving');
  try {
    if(data.online && !edit){
      $('busy').textContent='Adding map and address…';
      const place=requestPlace(data.coords,retry);
      await place.done;
      if(photo!==shot) return;
      data.map=place.map || data.map;
      if(!data.manual) data.address=place.address || data.address;
    }
    canvas.width=base.width;
    canvas.height=base.height;
    const out=canvas.getContext('2d');
    out.drawImage(base,0,0);
    drawStamp(out,data);
    const blob=await new Promise(resolve=>canvas.toBlob(resolve,'image/jpeg',.94));
    if(photo!==shot) return;
    if(!blob) throw Error('JPEG encoding failed');
    prepareShare(blob,data);
  } catch {
    if(photo!==shot) return;
    if(outputUrl){
      show('review');
      message('Could not update the stamp. Your previous JPEG is still available.');
    }else if(data.online && !edit){
      data.map=null;
      finishPhoto(false,true);
    }else{
      reset();
      message('Could not make a JPEG. Try again.');
    }
  } finally {
    canvas.width=canvas.height=1;
  }
}
$('addressEdit').onclick=()=>{
  $('addressField').value=photo.data.address||'';
  $('addressDialog').showModal();
};
$('cancelEdit').onclick=()=>$('addressDialog').close();
$('addressForm').onsubmit=e=>{
  e.preventDefault();
  const address=$('addressField').value.trim().replace(/\s+/g,' ');
  $('addressDialog').close();
  if(address===(photo.data.address||''))return;
  photo.data.address=address;
  photo.data.manual=true;
  finishPhoto(false,true);
};
$('retryPlace').onclick=()=>finishPhoto(true);
online.onchange=()=>{
  sampleStamp();
  previewRequested=false;
  if(!online.checked) forgetPlace();
  $('disclosure').hidden=state!=='idle' && online.checked;
  update();
};
$('start').onclick=start;
$('again').onclick=()=>{if(confirm('Start a new photo? Save this one first if you want to keep it.'))start()};
$('stop').onclick=reset;
$('flip').onclick=()=>{facing=facing==='environment'?'user':'environment';start()};
$('shutter').onclick=()=>capture(video,new Date());
geo.onchange=()=>{
  if(!geo.checked){
    forgetPlace();
  }
  $('onlineRow').hidden=!geo.checked;
  sampleStamp();
  $('disclosure').hidden=false;
  if(state==='live'||state==='backup') {message('');locate();}
  update();
};
$('customize').onclick=$('edit').onclick=()=>$('options').showModal();
$('options').onclose=()=>{sampleStamp();update();};
setupLogo(logo=>{companyLogo=logo;sampleStamp();update()});
sampleMap.onload=sampleStamp;
sampleMap.src='/assets/map.svg';
document.fonts.ready.then(sampleStamp);
new ResizeObserver(()=>{fitFrame();sampleStamp()}).observe(display);
$('help').onclick=$('install').onclick=()=>$('guide').showModal();
$('share').onclick=async()=>{
  if(!file) return;
  try{await navigator.share({files:[file]});}
  catch(error){if(error.name!=='AbortError')message('Sharing is unavailable. Download or press and hold the photo to save.');}
};
$('native').onclick=()=>{
  if(nativeImage){capture(nativeImage,new Date());return;}
  $('nativeFile').click();
};
$('nativeFile').onchange=async e=>{
  const selected=e.currentTarget.files[0];
  if(!selected) return;
  const id=generation, img=new Image();
  img.src=URL.createObjectURL(selected);
  $('nativeFile').value='';
  try{await img.decode();}
  catch {URL.revokeObjectURL(img.src);$('failure').textContent='This image cannot be opened. Try a JPEG.';return;}
  if(id!==generation){URL.revokeObjectURL(img.src);return;}
  nativeImage=img;
  const returned = new Date();
  if(geo.checked && !fresh(position,Date.now())){
    $('native').textContent='Finish photo';
    message('Waiting for GPS. Tap Finish photo once ready, or switch GPS off.');
    locate();
  } else capture(img,returned);
};
video.addEventListener('resize',()=>{fitFrame();update()});
video.addEventListener('loadeddata',update);
setInterval(()=>{if(state==='live'||state==='backup')update();},1000);
document.addEventListener('visibilitychange',()=>{
  if(document.hidden && state==='live') {
    reset();
    message('Camera paused. Tap Start camera to resume.');
  }else if(document.hidden && state==='backup') stopWatching();
  else if(!document.hidden && state==='backup') locate();
});
window.addEventListener('pagehide',()=>{
  forgetPlace();
  if(state==='live'||state==='starting'||state==='backup')reset();
});
show('idle');
if('serviceWorker' in navigator) navigator.serviceWorker.register('/sw.js').catch(()=>{
  $('install').textContent='Installation help · offline mode unavailable';
});
