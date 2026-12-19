import qrcode from './vendor/qrcode.js';

export function mapsLink({latitude,longitude}) {
  return 'https://www.google.com/maps/search/?api=1&query='+
    latitude.toFixed(6)+','+longitude.toFixed(6);
}

// Keep the quiet zone and module boundaries sharp, even in a compressed JPEG.
let lastCode;
export function paintQR(ctx,coords,x,y,width) {
  const url=mapsLink(coords);
  if(lastCode?.url!==url){
    const matrix=qrcode(0,'M');
    matrix.addData(url,'Byte');
    matrix.make();
    lastCode={url,matrix};
  }
  const {matrix}=lastCode;
  const count=matrix.getModuleCount();
  const unit=width/(count+8);
  const bounds=Array.from({length:count+1},(_,i)=>Math.round((i+4)*unit));
  ctx.save();
  ctx.translate(Math.round(x),Math.round(y));
  ctx.fillStyle='#fff';
  ctx.fillRect(0,0,Math.round(width),Math.round(width));
  ctx.fillStyle='#000';
  for(let row=0;row<count;row++){
    for(let col=0;col<count;col++){
      if(matrix.isDark(row,col)){
        ctx.fillRect(bounds[col],bounds[row],bounds[col+1]-bounds[col],bounds[row+1]-bounds[row]);
      }
    }
  }
  ctx.restore();
}

// Rasterize once. Only this reduced, metadata-free copy is remembered locally.
const key='geostamp.company-logo.v1';
async function decodeLogo(blob) {
  const img=new Image();
  img.src=URL.createObjectURL(blob);
  try{
    await img.decode();
    const ratio=Math.min(1,640/Math.max(img.naturalWidth,img.naturalHeight));
    const canvas=document.createElement('canvas');
    canvas.width=Math.max(1,Math.round(img.naturalWidth*ratio));
    canvas.height=Math.max(1,Math.round(img.naturalHeight*ratio));
    canvas.getContext('2d').drawImage(img,0,0,canvas.width,canvas.height);
    return canvas;
  } finally {URL.revokeObjectURL(img.src);}
}

export function setupLogo(onChange) {
  const $=id=>document.getElementById(id);
  const input=$('logoFile'), hint=$('logoHint'), thumb=$('logoThumb');
  let revision=0;
  function display(canvas,notice=''){
    if(canvas){
      thumb.width=canvas.width;
      thumb.height=canvas.height;
      thumb.getContext('2d').drawImage(canvas,0,0);
    }
    thumb.hidden=$('removeLogo').hidden=!canvas;
    $('chooseLogo').textContent=canvas?'Change logo':'Choose logo';
    hint.textContent=notice || (canvas ? 'Saved on this device until you remove it.' : 'Choose a PNG or JPEG. Your logo stays on this device.');
    onChange(canvas);
  }
  $('chooseLogo').onclick=()=>input.click();
  input.onchange=async()=>{
    const file=input.files[0];
    input.value='';
    if(!file)return;
    const id=++revision;
    if(!/^image\/(png|jpeg|webp|heic|heif)$/i.test(file.type) || file.size>12*1024*1024){
      hint.textContent='Choose a PNG or JPEG up to 12 MB.';
      return;
    }
    try{
      const logo=await decodeLogo(file);
      if(id!==revision)return;
      let notice='';
      try{localStorage.setItem(key,logo.toDataURL('image/png'));}
      catch {notice='Storage unavailable. Using this logo for this session only.';}
      display(logo,notice);
    }catch{hint.textContent='This logo could not be opened. Try a PNG or JPEG.';}
  };
  $('removeLogo').onclick=()=>{
    revision++;
    try{localStorage.removeItem(key);}catch{}
    display(null);
  };
  try{
    const data=localStorage.getItem(key);
    if(data?.startsWith('data:image/png;base64,')){
      const raw=atob(data.split(',')[1]);
      const png=new Blob([Uint8Array.from(raw,c=>c.charCodeAt(0))],{type:'image/png'});
      decodeLogo(png).then(canvas=>{if(!revision)display(canvas)}).catch(()=>{});
    }
  }catch{}
}
