// Same-origin requests only. Keep the coordinate out of URLs, logs and caches on this site.
export async function POST(request) {
  const reply = (status, address = '') => Response.json({address}, {
    status, headers:{'Cache-Control':'private, no-store'}
  });
  const origin = request.headers.get('origin');
  if (!origin || new URL(request.url).origin !== origin) return reply(403);
  if (request.headers.get('content-type') !== 'application/json' ||
      Number(request.headers.get('content-length')) > 256) return reply(400);
  const {lat, lon} = await request.json().catch(()=>null) || {};
  if(!Number.isFinite(lat) || !Number.isFinite(lon) ||
     Math.abs(lat)>90 || Math.abs(lon)>180) return reply(400);

  const url = new URL('https://photon.komoot.io/reverse');
  url.search = new URLSearchParams({lat:lat.toFixed(5),lon:lon.toFixed(5),
    lang:'en',radius:'0.25',limit:'3'});
  try {
    const result = await fetch(url, {
      headers:{'User-Agent':'GeoStampPro/1.0 (+https://geostamp-apk.vercel.app/)'},
      signal:AbortSignal.timeout(5000)
    });
    if(!result.ok) return reply(503);
    const {features} = await result.json();
    if(!Array.isArray(features)) return reply(503);
    // Never combine a house number or street with fields from a different feature.
    const matches = features.map(f=>{
      const [x,y] = f.geometry.coordinates;
      const offset = 111320 * Math.hypot(y-lat,(x-lon)*Math.cos(lat*Math.PI/180));
      return {p:f.properties, offset};
    }).sort((a,b)=>a.offset-b.offset);
    if(!matches.length) return reply(200);
    const {p,offset} = matches.find(m=>m.p.street && m.offset<30) || matches[0];
    const street = p.street || (p.type==='street' ? p.name : '');
    const line = [offset<=25 && p.housenumber,street].filter(Boolean).join(' ');
    const fields = [offset<=20 && p.type==='house' && !p.housenumber && p.name!==street && p.name,
      line,p.locality,p.district,p.city,p.county,p.state,p.postcode,p.country];
    const unique = new Set();
    const address=fields.filter(Boolean).map(s=>String(s).trim()).filter(s=>{
      const key=s.toLocaleLowerCase();
      if(!key || unique.has(key)) return false;
      unique.add(key);
      return true;
    }).join(', ');
    return reply(200,address);
  } catch { return reply(503); }
}
