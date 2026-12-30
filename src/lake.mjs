// Talks to the lake contract on Sui testnet: hands out run tickets, reports finished runs, refreshes the ice.
// Bundled into chain.mjs so the server image needs no node_modules.
import{readFileSync,writeFileSync,existsSync}from'node:fs';import{join}from'node:path';import{createHmac,randomBytes,timingSafeEqual}from'node:crypto';
import{SuiGrpcClient}from'@mysten/sui/grpc';import{Transaction,SerialTransactionExecutor}from'@mysten/sui/transactions';import{Ed25519Keypair}from'@mysten/sui/keypairs/ed25519';import{bcs}from'@mysten/sui/bcs';import{fromHex}from'@mysten/sui/utils';
import D from'../chain/deployed.json';
const LOADS=[0,10,25,50,100,150,200,300,400];
const COINS=[['LOFI','0xf22da9a24ad027cccb5f2d496cbe91de953d363513db08a3a734d361c7c17503::LOFI::LOFI'],['TURBOS','0x5d1f47ea69bb0de31c313d7acf89b890dbb8991ea8e03c6c355171f84bb1ba4a::turbos::TURBOS'],['VICTORY','0xbfac5e1c6bf6ef29b12f7723857695fd2f4da9a11a7d88162c15e9124c243a4a::victory_token::VICTORY_TOKEN'],['MEMEFI','0x506a6fc25f1c7d52ceb06ea44a3114c9380f8e2029b4356019822f248b49e411::memefi::MEMEFI']];
const A=['Frosty','Mystic','Sleepy','Brave','Fuzzy','Chilly','Lucky','Snowy','Grumpy','Swift','Tiny','Noble','Jolly','Wild','Quiet','Bold'],B=['Yeti','Walrus','Husky','Otter','Seal','Penguin','Moose','Fox','Owl','Bear','Hare','Orca'];
// Names are picked from two short lists, so nobody can write anything else onto a public chain.
export const NAME=/^([A-Z][a-z]+) ([A-Z][a-z]+) ([1-9]\d?)$/,okName=n=>{const m=NAME.exec(n||'');return!!m&&A.includes(m[1])&&B.includes(m[2])};
export function lake(dir,{log=console.log,daily=1500}={}){
 const f=join(dir,'referee.key');if(!existsSync(f))writeFileSync(f,new Ed25519Keypair().getSecretKey(),{mode:0o600});
 const key=Ed25519Keypair.fromSecretKey(readFileSync(f,'utf8').trim()),me=key.toSuiAddress(),mac=createHmac('sha256',key.getSecretKey()).update('run ticket').digest();
 const client=new SuiGrpcClient({network:'testnet',baseUrl:'https://fullnode.testnet.sui.io:443'}),ex=new SerialTransactionExecutor({client,signer:key,defaultGasBudget:30000000n,gasMode:'addressBalance'});
 const sign=s=>createHmac('sha256',mac).update(s).digest('base64url').slice(0,22),S=bcs.string(),U=bcs.u64(),
 Lake=bcs.struct('Lake',{id:bcs.Address,curves:bcs.vector(bcs.struct('Curve',{coin:S,loads:bcs.vector(U),sells:bcs.vector(U),measured_ms:U})),boards:bcs.vector(bcs.vector(bcs.struct('Entry',{name:S,banked:U,trips:U,at_ms:U}))),houses:bcs.vector(bcs.struct('House',{name:S,found:S,claim:S,at_ms:U})),runs:U,banked:U,used:bcs.struct('T',{id:bcs.Address,size:U}),claims:bcs.struct('T',{id:bcs.Address,size:U})});
 let cache=null,at=0,day='',count=0,busy=null;const seen=new Set();
 const read=async()=>{if(cache&&Date.now()-at<12000)return cache;return busy??=(async()=>{try{const{object}=await client.getObject({objectId:D.lake,include:{content:true}}),v=Lake.parse(object.content),n=x=>+x;
  cache={network:'testnet',referee:me,package:D.package,lake:D.lake,runs:n(v.runs),banked:n(v.banked),curves:v.curves.map(c=>({coin:c.coin,at:n(c.measured_ms),c:c.loads.map((l,i)=>[+l,c.sells[i]/10])})),boards:v.boards.map(b=>b.map(e=>({name:e.name,banked:+e.banked,trips:+e.trips}))),houses:v.houses.map(h=>({name:h.name,found:h.found,claim:h.claim}))};at=Date.now();return cache}finally{busy=null}})()};
 const send=async tx=>{const r=await ex.executeTransaction(tx),t=r.Transaction||r.FailedTransaction;if(!r.Transaction)throw Error('chain said no: '+JSON.stringify(t?.status).slice(0,200));at=0;return t.digest};
 const start=job=>{if(!(job>=0&&job<4)||job%1)return null;const s=[randomBytes(16).toString('hex'),Date.now().toString(36),job].join('.');return s+'.'+sign(s)};
 const finish=async({ticket,name,loads})=>{
  const p=String(ticket).split('.');if(p.length!==4)throw Error('bad ticket');const s=p.slice(0,3).join('.'),g=Buffer.from(sign(s)),h=Buffer.from(p[3]);if(g.length!==h.length||!timingSafeEqual(g,h))throw Error('bad ticket');
  const age=Date.now()-parseInt(p[1],36);if(age<(+process.env.MIN_RUN_MS||70000))throw Error('too fast');if(age>36e5)throw Error('too old');if(seen.has(p[0]))throw Error('already counted');
  if(!okName(name))throw Error('bad name');if(!Array.isArray(loads)||!loads.length||loads.length>30||loads.some(l=>!Number.isInteger(l)||l<1||l>400)||loads.reduce((a,b)=>a+b)>1500)throw Error('bad loads');
  const d=new Date().toISOString().slice(0,10);if(d!==day){day=d;count=0;seen.clear()}if(++count>daily)throw Error('board is full for today');seen.add(p[0]);
  const tx=new Transaction();tx.moveCall({target:D.package+'::lake::record_run',arguments:[tx.object(D.referee),tx.object(D.lake),tx.pure.vector('u8',[...fromHex(p[0])]),tx.pure.u64(+p[2]),tx.pure.string(name),tx.pure.vector('u64',loads),tx.object.clock()]});
  try{return{digest:await send(tx)}}catch(e){seen.delete(p[0]);throw e}};
 const quote=async(from,target,amount)=>{const r=await fetch(`https://api-sui.cetus.zone/router_v3/find_routes?from=${from}&target=${target}&amount=${amount}&by_amount_in=true&depth=3&v=1010808`,{signal:AbortSignal.timeout(9000)}),j=await r.json();if(j.code!==200||!j.data?.amount_out)throw Error('no route');return BigInt(j.data.amount_out)};
 // What each size really sells back for right now on Sui mainnet. Quotes only: nothing is bought or sold.
 const measure=async job=>{const[,t]=COINS[job],out=[0];for(const l of LOADS.slice(1)){const got=await quote('0x2::sui::SUI',t,BigInt(l)*1000000000n),b=await quote(t,'0x2::sui::SUI',got);out.push(Math.min(l*10,Math.max(out.at(-1),Number(b/100000000n))));await new Promise(r=>setTimeout(r,250))}return out};
 const refresh=async()=>{const now=await read();for(let j=0;j<4;j++){try{const c=now.curves[j];if(Date.now()-c.at<6*36e5)continue;const s=await measure(j),old=c.c.map(x=>x[1]*10);
   // A quote far from the last one is more likely a bad route than real news, so it is skipped.
   if(s.some((v,i)=>i&&(v<old[i]*.6||v>old[i]*1.5))){log('ice skipped',COINS[j][0],s.join());continue}
   const tx=new Transaction();tx.moveCall({target:D.package+'::lake::set_curve',arguments:[tx.object(D.referee),tx.object(D.lake),tx.pure.u64(j),tx.pure.string(COINS[j][0]),tx.pure.vector('u64',LOADS),tx.pure.vector('u64',s),tx.object.clock()]});log('ice',COINS[j][0],await send(tx))}catch(e){log('ice failed',COINS[j][0],String(e.message).slice(0,120))}}};
 const house=async(name,found,claim)=>{const tx=new Transaction();tx.moveCall({target:D.package+'::lake::build_house',arguments:[tx.object(D.referee),tx.object(D.lake),tx.pure.string(name),tx.pure.string(found),tx.pure.string(claim),tx.object.clock()]});return send(tx)};
 return{address:me,read,start,finish,refresh,measure,house}}
