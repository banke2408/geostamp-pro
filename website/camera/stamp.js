import {paintQR} from './branding.js';
import {paintMap} from './place.js';
// The same layout is used on the transparent preview and on the final JPEG.
export function fresh(position, now) {
  const c = position?.coords;
  return !!c && Number.isFinite(c.latitude) && Math.abs(c.latitude) <= 90 &&
    Number.isFinite(c.longitude) && Math.abs(c.longitude) <= 180 &&
    Number.isFinite(c.accuracy) && c.accuracy >= 0 &&
    now - position.timestamp <= 30000 && position.timestamp <= now + 2000;
}

export function coordinates({latitude,longitude}) {
  const lat = Math.abs(latitude).toFixed(5) + '° ' + (latitude < 0 ? 'S' : 'N');
  const lon = Math.abs(longitude).toFixed(5) + '° ' + (longitude < 0 ? 'W' : 'E');
  return lat + '   ' + lon;
}

export function timeLabel(date) {
  const pad = n => String(n).padStart(2,'0');
  const month = date.toLocaleString('en-US',{month:'short'});
  return pad(date.getDate())+' '+month+' '+date.getFullYear()+'   ·   '+
    [date.getHours(),date.getMinutes(),date.getSeconds()].map(pad).join(':');
}

export function drawStamp(ctx, data) {
  const {width:w,height:h}=ctx.canvas;
  const base=Math.min(w,h);
  const top=data.corner==='top';
  // Anchor the panel exactly to the selected photo edge. Keep the logo on
  // the inside of that edge, outside the panel, just like the Android camera.
  ctx.save();
  const height=paintPanel(ctx,data,top);
  ctx.restore();
  if(data.logo){
    const logo=data.logo;
    const scale=Math.min(base*.205/logo.width,base*.15/logo.height,(h-height)*.8/logo.height);
    if(scale<=0)return;
    const width=logo.width*scale, size=logo.height*scale;
    const gap=base*.014;
    ctx.save();
    ctx.shadowColor='rgba(0,0,0,.36)';
    ctx.shadowBlur=base*.008;
    ctx.drawImage(logo,w-base*.024-width,top?height+gap:h-height-gap-size,width,size);
    ctx.restore();
  }
}

function wrap(ctx,text,width) {
  let line='';
  const lines=[];
  for(const word of text.trim().split(/\s+/)){
    if(line && ctx.measureText(line+' '+word).width>width){
      lines.push(line);
      line='';
    }
    for(const ch of (line?' ':'')+word){
      if(ctx.measureText(line+ch).width>width){
        lines.push(line);
        line='';
      }
      line+=ch;
    }
  }
  if(line) lines.push(line);
  return lines;
}

function zoneLabel(date) {
  const m=-date.getTimezoneOffset();
  const pad=v=>String(v).padStart(2,'0');
  return 'UTC'+(m<0?'-':'+')+pad(Math.floor(Math.abs(m)/60))+':'+pad(Math.abs(m)%60);
}

function paintPanel(ctx,{date,coords,caption,theme,map,address,manual,qr},top) {
  const {width:w,height:h}=ctx.canvas;
  const base=Math.min(w,h);
  const light=theme==='light';
  const fg=light?'#152234':'#ffffff';
  const secondary=light?'#273e52':'#e1e9f2';
  const accent=light?'#0455ae':'#78baff';
  const margin=base*.018, pad=base*.022;
  const width=w-margin*2;
  const mapSize=map ? base*.255 : 0;
  const codeSize=qr && coords ? Math.round(base*.218) : 0;
  const textX=map?mapSize+pad*2:pad*1.35;
  const maxWidth=width-textX-pad-(codeSize?codeSize+pad:0);
  const raw=address?.trim()||'';
  const parts=raw.split(/,\s*/);
  const main=parts.shift();
  const font=(size,bold)=> (bold?'700 ':'500 ')+size+'px DM, sans-serif';
  const lines=[];
  let textHeight;
  // Fit all address components, including long street names and international scripts.
  for(let factor=1;factor>=.20;factor-=.04) {
    lines.length=0;
    textHeight=0;
    function add(text,ratio,bold,color) {
      if(!text) return;
      const size=ratio*base*factor;
      ctx.font=font(size,bold);
      for(const line of wrap(ctx,text,maxWidth)){
        const height=size*1.3;
        lines.push({line,size,bold,color,mid:textHeight+height/2});
        textHeight+=height;
      }
    }
    add(caption,.035,true,accent);
    add(main,.041,true,fg);
    add(parts.join(', '),.033,false,secondary);
    if(coords) add(coords.latitude.toFixed(6)+', '+coords.longitude.toFixed(6),.035,true,accent);
    add(timeLabel(date)+'   '+zoneLabel(date),coords ? .031 : .039,true,fg);
    if(textHeight<=base*.43) break;
  }
  const attr=map?.illustration?'Sample map':(map || (raw && !manual))?'© OpenStreetMap contributors':'';
  const creditHeight=attr?base*.034:0;
  const inner=Math.max(textHeight,mapSize+creditHeight,codeSize);
  const height=Math.ceil(inner+pad*2+(attr && !map?creditHeight:0));
  ctx.translate(Math.round(margin),top?0:h-height);
  ctx.beginPath();
  const r=base*.029;
  if(ctx.roundRect)ctx.roundRect(0,0,width,height,top?[0,0,r,r]:[r,r,0,0]);
  else ctx.rect(0,0,width,height);
  ctx.fillStyle=light?'rgba(252,252,250,.94)':'rgba(10,21,36,.91)';
  ctx.fill();
  ctx.clip();
  ctx.fillStyle='#4092fa';
  ctx.fillRect(0,0,base*.009,height);
  const mapY=pad+(inner-mapSize-creditHeight)/2;
  if(map?.illustration)ctx.drawImage(map.illustration,pad,mapY,mapSize,mapSize);
  else if(map)paintMap(ctx,map,coords,pad,mapY,mapSize);
  if(codeSize)paintQR(ctx,coords,width-pad-codeSize,(height-codeSize)/2,codeSize);
  ctx.textBaseline='middle';
  for(const item of lines){
    ctx.fillStyle=item.color;
    ctx.font=font(item.size,item.bold);
    ctx.fillText(item.line,textX,pad+(inner-textHeight)/2+item.mid);
  }
  if(attr){
    ctx.font=font(base*.022,false);
    ctx.fillStyle=secondary;
    ctx.fillText(attr,pad,map?mapY+mapSize+creditHeight*.65:height-pad-creditHeight*.3,map?mapSize:width-2*pad);
  }
  return height;
}
