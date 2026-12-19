const grid=2**16;
const tileSize=256;

export function distance(a,b) {
  const degrees=Math.PI/180;
  const hav=Math.sin((a.latitude-b.latitude)*degrees/2)**2+
    Math.cos(a.latitude*degrees)*Math.cos(b.latitude*degrees)*
    Math.sin((a.longitude-b.longitude)*degrees/2)**2;
  return 12742000*Math.asin(Math.sqrt(Math.min(1,hav)));
}

export function project({latitude,longitude}) {
  const lat=Math.max(-85.0511,Math.min(85.0511,latitude))*Math.PI/180;
  return [(longitude+180)/360*grid*tileSize,
    (1-Math.asinh(Math.tan(lat))/Math.PI)/2*grid*tileSize];
}

async function mapImage(coords, signal) {
  if(Math.abs(coords.latitude)>85.0511) return null;
  const [cx,cy]=project(coords);
  const canvas=document.createElement('canvas');
  const ctx=canvas.getContext('2d');
  canvas.width=canvas.height=tileSize;
  const left=Math.round(cx)-128, top=Math.round(cy)-128;
  const tasks=[];
  for(let x=Math.floor(left/256);x<=Math.floor((left+255)/256);x++){
    for(let y=Math.floor(top/256);y<=Math.floor((top+255)/256);y++){
      if(y<0 || y>=grid) return null;
      const url='https://tile.openstreetmap.org/16/'+((x+grid)%grid)+'/'+y+'.png';
      tasks.push((async()=>{
        const response=await fetch(url,{signal,mode:'cors',credentials:'omit',referrerPolicy:'strict-origin-when-cross-origin'});
        if(!response.ok) throw Error('Tile unavailable');
        const img=new Image();
        img.src=URL.createObjectURL(await response.blob());
        try {
          await img.decode();
          if(img.naturalWidth!==tileSize) throw Error('Invalid tile');
          ctx.drawImage(img,x*256-left,y*256-top);
        } finally { URL.revokeObjectURL(img.src); }
      })());
    }
  }
  await Promise.all(tasks);
  return {canvas,left,top};
}

async function addressAt(coords,signal) {
  const response=await fetch('/api/address',{
    method:'POST',signal,headers:{'Content-Type':'application/json'},
    body:JSON.stringify({lat:+coords.latitude.toFixed(5),lon:+coords.longitude.toFixed(5)})
  });
  if(!response.ok) return '';
  const {address}=await response.json();
  return typeof address==='string'?address:'';
}

// Reuse one nearby result in memory. No background polls or location history.
let current;
export function forgetPlace() {
  current?.controller.abort();
  current=undefined;
}

export function nearPlace(coords) {
  if(!current || !coords || distance(current.coords,coords)>16) return;
  const [x,y]=project(coords);
  const map=current.map;
  if(map && (Math.abs(x-map.left-128)>93 || Math.abs(y-map.top-128)>93)) return;
  return current;
}

export function requestPlace(coords, retry=false) {
  const existing=nearPlace(coords);
  if(existing && !retry) return existing;
  forgetPlace();
  const controller=new AbortController();
  const item={coords,controller,map:null,address:'',loading:true};
  current=item;
  const timer=setTimeout(()=>controller.abort(),7500);
  item.done=Promise.allSettled([
    mapImage(coords,controller.signal).then(map=>item.map=map),
    addressAt(coords,controller.signal).then(address=>item.address=address)
  ]).finally(()=>{
    clearTimeout(timer);
    item.loading=false;
  });
  return item;
}

export function paintMap(ctx,map,coords,x,y,size) {
  const [wx,wy]=project(coords);
  ctx.save();
  ctx.translate(x,y);
  ctx.scale(size/256,size/256);
  ctx.beginPath();
  if(ctx.roundRect)ctx.roundRect(0,0,256,256,18);
  else ctx.rect(0,0,256,256);
  ctx.clip();
  ctx.drawImage(map.canvas,0,0);
  const px=wx-map.left,py=wy-map.top;
  for(const [r,color] of [[25,'rgba(31,114,255,.24)'],[15,'white'],[11,'#0b6cf5']]){
    ctx.fillStyle=color;
    ctx.beginPath();
    ctx.arc(px,py,r,0,Math.PI*2);
    ctx.fill();
  }
  ctx.restore();
}
