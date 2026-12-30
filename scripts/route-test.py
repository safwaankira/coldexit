# Rides many honest runs of every style and checks that none is refused by the route rules, and that the route gives the same loads the game banked.
import json,os,subprocess,time
from playwright.sync_api import sync_playwright
srv=subprocess.Popen(['node','server.mjs'],stdout=-3,env={**os.environ,'PORT':'8131','DATA_DIR':'/tmp/ce-x','NO_CHAIN':'1'});time.sleep(1)
JS="""(n)=>{const G=thinIce,S=G.S,wrap=a=>Math.atan2(Math.sin(a),Math.cos(a)),out=[];for(let r=0;r<n;r++){const k=r%4,cap=[50,75,100,200,400][r%5],err=(r%3)*.9,style=r%7;G.job(k);let g=0,wob=0;while((S.mode==='run'||S.mode==='sink')&&g++<6000){if(g%25===0)wob=(Math.random()-.5)*err;let x=G.BX,z=G.BZ;if(S.load<cap&&S.t>14){let m=1e9;for(const o of G.bags)if(o.on){const d=Math.hypot(o.x-S.x,o.z-S.z);if(d<m){m=d;x=o.x;z=o.z}}}
 if(style===5&&g%900===0)G.hop();if(style===6&&g%400===0&&S.load)G.toss();const i={s:Math.max(-1,Math.min(1,wrap(Math.atan2(x-S.x,z-S.z)-S.a)*2.2+wob)),g:style===4&&g%600<60?-.7:1};G.step(style===3?.033+Math.random()*.017:1/60,i)}out.push({k,style,path:[...S.path],trips:S.trips,sinks:S.ns})}return out}"""
with sync_playwright() as p:
    b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']);g=b.new_page();g.goto('http://localhost:8131/?lite');g.wait_for_function('window.thinIce',timeout=120000)
    json.dump(g.evaluate(JS,int(os.environ.get('N','280'))),open('/tmp/routes.json','w'));b.close()
srv.kill()
