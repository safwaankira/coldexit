"""How often does a casual phone player bank anything? Simulated: gas always on, reacts late, steers at the arrow with error."""
from playwright.sync_api import sync_playwright
import subprocess,time,json,sys
s=subprocess.Popen(['node','server.mjs'],stdout=-3,stderr=-3,env={'PATH':'/opt/node22/bin:/usr/bin:/usr/local/bin','PORT':'8199','DATA_DIR':'/tmp/ce-data','NO_CHAIN':'1'});time.sleep(1)
JS="""(cfg)=>{window.__still=1;window.__hold=1;const G=thinIce,S=G.S,out=[];const ang=a=>Math.atan2(Math.sin(a),Math.cos(a));
for(const lag of cfg.lags)for(let run=0;run<cfg.n;run++){G.job(cfg.k);let q=[],near=1e9,picked=0,sinks=0,lm='run',stuck=0,maxl=0,wob=0,lost=0;for(let i=0;i<75*60+400&&S.mode!=='shore';i++){let x=G.BX,z=G.BZ;const bank=S.load>=75||S.load&&S.t<Math.hypot(x-S.x,z-S.z)/9+9;if(!bank){let m=1e9;for(const o of G.bags)if(o.on){const e=Math.hypot(o.x-S.x,o.z-S.z);if(e<m){m=e;x=o.x;z=o.z}}}
if(i%20===0)wob=(Math.random()-.5)*cfg.err;const d=ang(Math.atan2(x-S.x,z-S.z)-S.a)+wob;q.push(Math.max(-1,Math.min(1,d*2.2)));const st=q.length>lag?q.shift():0;const pl=S.load;G.step(1/60,{s:st,g:1});if(S.load>pl)picked++;if(S.load)near=Math.min(near,Math.hypot(G.BX-S.x,G.BZ-S.z));maxl=Math.max(maxl,S.load);if(lm!=='sink'&&S.mode==='sink'){sinks++;lost+=pl}lm=S.mode;if(Math.abs(S.vf)<1)stuck++}
out.push({lag,bank:S.bank,picked,sinks,lost,near:Math.round(near),maxl,left:S.load,stuck:Math.round(stuck/60)})}return out}"""
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']);g=b.new_context(viewport={'width':390,'height':844},has_touch=True,is_mobile=True).new_page();g.goto('http://127.0.0.1:8199/');g.wait_for_function('window.thinIce',timeout=120000)
    for k in [0,1]:
        r=g.evaluate(JS,{'k':k,'n':12,'lags':[10,25,40],'err':1.0})
        for lag in [10,25,40]:
            q=[x for x in r if x['lag']==lag];z=sum(x['bank']==0 for x in q);a=lambda f:round(sum(x[f] for x in q)/len(q),1);print('job',k,'reaction',round(lag/60,2),'s | banked nothing',f'{z}/{len(q)}','| avg bank',a('bank'),'picked',a('picked'),'sinks',a('sinks'),'nearest to bank',a('near'),'left on sled',a('left'),'stuck s',a('stuck'))
    b.close()
s.kill()
