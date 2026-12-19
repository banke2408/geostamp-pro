import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { mapsLink } from '../website/camera/branding.js';
import { drawStamp, fresh } from '../website/camera/stamp.js';
import { distance, project } from '../website/camera/place.js';
import { POST } from '../website/api/address.mjs';

const coords = {latitude: -12.345678, longitude: 65.432101, accuracy: 5};
const now = Date.UTC(2026, 5, 1);
test('GPS age and coordinate bounds', () => {
  for (const [offset,valid] of [[0,true],[-30000,true],[-30001,false],[2001,false]]) {
    assert.equal(fresh({coords,timestamp:now+offset},now),valid);
  }
  for (const bad of [{latitude:91},{longitude:181},{accuracy:-1},{latitude:NaN}]) {
    assert.equal(fresh({coords:{...coords,...bad},timestamp:now},now),false);
  }
  assert.equal(fresh(null,now), false);
});

test('QR target encodes the displayed signed coordinates', () => {
  const target = new URL(mapsLink(coords));
  assert.equal(target.origin,'https://www.google.com');
  assert.equal(target.searchParams.get('query'),'-12.345678,65.432101');
});

test('map projection and nearby distances', () => {
  assert.deepEqual(project({latitude:0,longitude:0}),[8388608,8388608]);
  assert.equal(distance(coords,coords),0);
  assert(distance(coords,{...coords,latitude:coords.latitude+.0002})>16);
});

test('stamp placement, QR visibility and logo rendering', () => {
  for (const [width,height] of [[1920,1080],[1080,1920]]) {
    for (const corner of ['top','bottom']) {
      for(const gps of [true,false]){
        const positions=[],images=[],rects=[];
        const ctx = {
          canvas:{width,height},save(){},restore(){},beginPath(){},fill(){},clip(){},
          translate(x,y){positions.push({x,y})},roundRect(x,y,w,h){this.panelHeight=h},
          fillRect(...args){rects.push(args)},fillText(){},drawImage(...args){images.push(args)},
          measureText(s){return {width:s.length*20}}
        };
        drawStamp(ctx,{coords:gps?coords:null,qr:true,logo:{width:200,height:70},
          date:new Date(now),corner,caption:'Test',theme:'dark'});
        assert.equal(positions[0].y,corner==='top'?0:height-ctx.panelHeight);
        assert.equal(rects.length>100,gps);
        assert.equal(images.length,1);
        const [,x,y,w,h]=images[0];
        assert(x>=0 && y>=0 && x+w<=width && y+h<=height);
        assert(corner==='top' ? y>=ctx.panelHeight : y+h<=positions[0].y);
      }
    }
  }
});

test('address service rejects other origins and invalid coordinates without network calls',async()=>{
  for(const [origin,lat,expected] of [['https://other.invalid',1,403],['https://test.invalid',91,400],['https://test.invalid',null,400]]){
    const res=await POST(new Request('https://test.invalid/api/address',{
      method:'POST',headers:{origin,'content-type':'application/json'},body:JSON.stringify({lat,lon:1})
    }));
    assert.equal(res.status,expected);
    assert.match(res.headers.get('cache-control'),/no-store/);
  }
});

test('GPS and online defaults and offline resources', async()=>{
  const web = new URL('../website/',import.meta.url);
  const html = await readFile(new URL('camera/index.html',web),'utf8');
  for (const id of ['geo','online','locationQR']) {
    assert.match(html,new RegExp('<input(?=[^>]*id="'+id+'")(?=[^>]*checked)[^>]*>'));
  }
  const worker = await readFile(new URL('sw.js',web),'utf8');
  for(const file of ['camera/branding.js','camera/vendor/qrcode.js','camera/place.js','camera/stamp.js']){
    assert(worker.includes('/'+file));
    assert((await readFile(new URL(file,web))).length);
  }
});
