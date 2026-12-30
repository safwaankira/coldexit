// Real testnet round trip against the published contract. Needs a data folder whose key holds the referee cap.
import{lake}from'../chain.mjs';
const real=Date.now;let skew=0;Date.now=()=>real()+skew;const L=lake(process.env.DATA_DIR);let bad=0;const ck=(n,ok,x='')=>{console.log(ok?'PASS':'FAIL',n,x);bad+=!ok};
const no=async(n,f,why)=>{try{await f();ck(n,false,'was accepted')}catch(e){ck(n,e.message.includes(why),e.message.slice(0,60))}};
const a=await L.read();ck('lake read from testnet',a.curves.length===4,`${a.runs} runs`);
// the game's own rounding must match the contract for every load it can carry
const back=(c,v)=>{for(let i=1;i<c.length;i++)if(v<=c[i][0]){const[x,y]=c[i-1],[p,q]=c[i];return y+(q-y)*(v-x)/(p-x)}};
let diff=0;for(const{c}of a.curves)for(let v=1;v<=400;v++){let i=1;while(v>c[i][0])i++;const[x,p]=[c[i-1][0],c[i][0]],b=Math.round(c[i-1][1]*10),q=Math.round(c[i][1]*10),w=p-x;if(Math.floor((b*w+(q-b)*(v-x)+5*w)/(10*w))!==Math.round(back(c,v)))diff++}
ck('game and contract agree on all 1,600 scores',diff===0,diff+' differ');
const name='Fuzzy Yeti 7',loads=[100,75,25],t=L.start(0);
await no('a run finished in one second is refused',()=>L.finish({ticket:t,name,loads}),'too fast');
skew=8e4;await no('a changed ticket is refused',()=>L.finish({ticket:t.replace(/\.0\./,'.3.'),name,loads}),'bad ticket');
await no('a made-up name is refused',()=>L.finish({ticket:t,name:'buy my coin',loads}),'bad name');
await no('an impossible load is refused',()=>L.finish({ticket:t,name,loads:[5000]}),'bad loads');
const s=real(),r=await L.finish({ticket:t,name,loads});ck('run recorded onchain',!!r.digest,`${r.digest} in ${real()-s} ms`);
await no('the same run cannot count twice',()=>L.finish({ticket:t,name,loads}),'already');
await new Promise(q=>setTimeout(q,2500));const b=await L.read();const want=loads.reduce((x,v)=>x+Math.round(back(a.curves[0].c,v)),0);
ck('board shows the score the contract worked out',b.boards[0].some(e=>e.name===name&&e.banked===want)&&b.runs===a.runs+1,want+' SUI');
for(let j=0;j<4;j++)try{console.log('ice now',a.curves[j].coin,(await L.measure(j)).join(),'| was',a.curves[j].c.map(x=>Math.round(x[1]*10)).join())}catch(e){console.log('ice',j,e.message)}
console.log(bad?bad+' failed':'all passed');process.exit(bad?1:0);
