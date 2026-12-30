// Static files plus one small endpoint that records anonymous test events. No dependencies.
import{createServer}from'node:http';import{readFile,stat}from'node:fs/promises';import{appendFileSync,mkdirSync,statSync,writeFileSync}from'node:fs';import{gzipSync,brotliCompressSync,constants}from'node:zlib';import{extname,join,normalize}from'node:path';
const ROOT=new URL('./public/',import.meta.url).pathname,DATA=process.env.DATA_DIR||'./data',PORT=+process.env.PORT||8080,MAX=5e6;
const MIME={'.html':'text/html; charset=utf-8','.js':'text/javascript','.jpg':'image/jpeg','.png':'image/png','.glb':'model/gltf-binary','.txt':'text/plain; charset=utf-8','.md':'text/plain; charset=utf-8','.move':'text/plain; charset=utf-8','.svg':'image/svg+xml','.json':'application/json','.webmanifest':'application/manifest+json'};
mkdirSync(DATA,{recursive:true});const LOG=join(DATA,'events.jsonl'),cache=new Map(),OK=new Set(['open','ready','start','end','fps','error','unsupported','feedback']);
// The chain part is optional: if it cannot load, the game still runs and scores simply stay on the device.
let L=null;if(!process.env.NO_CHAIN)try{const{lake}=await import('./chain.mjs');L=lake(DATA);console.log('referee',L.address);const tick=()=>L.refresh().then(houses).catch(e=>console.log('chain',String(e.message).slice(0,160)));
 setTimeout(tick,20000).unref();setInterval(tick,9e5).unref()}catch(e){console.log('no chain:',String(e.message).slice(0,200))}
// Houses are added by us, by writing "name|what they found|claim" lines into the data folder. There is no public way in.
async function houses(){const f=join(DATA,'houses.txt');let t='';try{t=(await readFile(f,'utf8')).trim()}catch{return}if(!t)return;writeFileSync(f,'');for(const l of t.split('\n')){const[n,w,c]=l.split('|').map(x=>x.trim());try{console.log('house',n,await L.house(n,w,c))}catch(e){console.log('house failed',l,String(e.message).slice(0,160))}}}
const json=(r,c,o)=>{r.statusCode=c;r.setHeader('Content-Type','application/json');r.setHeader('Cache-Control','no-store');r.end(JSON.stringify(o))};
const body=async q=>{let b='';for await(const c of q){b+=c;if(b.length>3600)throw Error('too big')}return JSON.parse(b)};
let win=0,seen=0; // whole-server cap: 600 events a minute
const file=async p=>{const f=join(ROOT,p),s=await stat(f);const k=f+s.mtimeMs;if(!cache.has(k)){const b=await readFile(f),t=/\.(js|html|txt|json|svg|md|move)$/.test(f);cache.set(k,{b,gz:t&&gzipSync(b),br:t&&brotliCompressSync(b,{params:{[constants.BROTLI_PARAM_QUALITY]:9}}),tag:'"'+Math.round(s.mtimeMs).toString(36)+s.size.toString(36)+'"'})}return cache.get(k)};
createServer(async(q,r)=>{try{const u=new URL(q.url,'http://x');
 r.setHeader('X-Content-Type-Options','nosniff');r.setHeader('Referrer-Policy','no-referrer');
 if(u.pathname==='/health')return r.end('ok');
 if(u.pathname==='/e'){if(q.method!=='POST'){r.statusCode=405;return r.end()}
  let b='';for await(const c of q){b+=c;if(b.length>900){r.statusCode=413;return r.end()}}
  const now=Date.now();if(now-win>6e4){win=now;seen=0}if(++seen>600){r.statusCode=429;return r.end()}
  let j;try{j=JSON.parse(b)}catch{r.statusCode=400;return r.end()}if(!j||!OK.has(j.ev)){r.statusCode=400;return r.end()}
  const o={t:new Date(now).toISOString()};for(const k of['ev','sid','dev','v','msg'])if(typeof j[k]==='string')o[k]=j[k].replace(/[\u0000-\u001f]/g,' ').slice(0,k==='msg'?400:24);for(const k of['ms','fps','job','bank','low','stars','bags','sinks','jams','left'])if(Number.isFinite(j[k]))o[k]=Math.round(j[k]);
  let n=0;try{n=statSync(LOG).size}catch{}if(n<MAX)appendFileSync(LOG,JSON.stringify(o)+'\n');r.statusCode=204;return r.end()}
 if(u.pathname==='/lake'){if(!L)return json(r,503,{error:'chain is resting'});try{return json(r,200,await L.read())}catch(e){return json(r,502,{error:'testnet did not answer'})}}
 if(u.pathname==='/run'||u.pathname==='/run/end'){if(q.method!=='POST')return json(r,405,{});if(!L)return json(r,503,{error:'chain is resting'});let b;try{b=await body(q)}catch{return json(r,400,{error:'bad request'})}
  if(u.pathname==='/run'){try{const t=await L.start(b?.job);return t?json(r,200,t):json(r,400,{error:'bad job'})}catch{return json(r,502,{error:'testnet did not answer'})}}
  try{return json(r,200,await L.finish(b||{}))}catch(e){return json(r,400,{error:String(e.message).slice(0,120)})}}
 if(q.method!=='GET'&&q.method!=='HEAD'){r.statusCode=405;return r.end()}
 let p=normalize(decodeURIComponent(u.pathname));if(p.includes('..')||p.includes('\0')){r.statusCode=400;return r.end()}if(p==='/')p='/index.html';
 let f;try{f=await file(p)}catch{r.statusCode=404;r.setHeader('Content-Type','text/plain');return r.end('Not found')}
 const e=extname(p),a=q.headers['accept-encoding']||'';r.setHeader('Content-Type',MIME[e]||'application/octet-stream');r.setHeader('ETag',f.tag);r.setHeader('Cache-Control',e==='.html'||e==='.js'?'no-cache':'public, max-age=86400');
 if(q.headers['if-none-match']===f.tag){r.statusCode=304;return r.end()}
 let b=f.b;if(f.br&&/\bbr\b/.test(a)){b=f.br;r.setHeader('Content-Encoding','br')}else if(f.gz&&/gzip/.test(a)){b=f.gz;r.setHeader('Content-Encoding','gzip')}if(f.gz)r.setHeader('Vary','Accept-Encoding');r.setHeader('Content-Length',b.length);r.end(q.method==='HEAD'?undefined:b)
}catch{r.statusCode=500;r.end()}}).listen(PORT,'0.0.0.0',()=>console.log('Cold Exit on',PORT));
