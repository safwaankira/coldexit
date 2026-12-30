# Real testnet round trip: a bot rides one honest round in the browser, the server and the contract check the route, then cheats are tried.
import base64,json,os,subprocess,time
from playwright.sync_api import sync_playwright
srv=subprocess.Popen(['node','server.mjs'],env={**os.environ,'PORT':'8132','DATA_DIR':os.environ.get('DATA_DIR','/tmp/cl'),'MIN_RUN_MS':'1'});time.sleep(2);U='http://localhost:8132';bad=0
def ck(n,ok,x=''):
    global bad;print('PASS' if ok else 'FAIL',n,x);bad+=not ok
DRIVE="""(trips)=>{const G=thinIce,S=G.S,wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));let g=0;while((S.mode==='run'||S.mode==='sink')&&g++<6000){let x=G.BX,z=G.BZ;const go=S.trips.length<trips;if(go&&S.load<75||!go){let m=1e9;if(go)for(const o of G.bags)if(o.on){const d=Math.hypot(o.x-S.x,o.z-S.z);if(d<m){m=d;x=o.x;z=o.z}}}G.step(1/60,{s:Math.max(-1,Math.min(1,wrap(Math.atan2(x-S.x,z-S.z)-S.a)*2.2)),g:go?1:0})}return{path:[...S.path],trips:S.trips,bank:S.bank}}"""
try:
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']);g=b.new_context(viewport={'width':390,'height':844},has_touch=True,is_mobile=True).new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)[:200]))
        g.add_init_script('window.__still=1;window.__hold=1');g.goto(U);g.wait_for_function('window.thinIce',timeout=120000);g.wait_for_timeout(700);lake=lambda:g.evaluate("fetch('/lake').then(r=>r.json())");a=lake();ck('four coins of ice on the new contract',len(a['curves'])==4)
        g.evaluate("document.getElementById('go').click()");g.wait_for_timeout(3000);r=g.evaluate(DRIVE,1);g.wait_for_function("/Saved on Sui|did not answer/.test(document.getElementById('saved')?.textContent||'')",timeout=40000);t=g.inner_text('#saved');ck('honest run saved with its place',t.startswith('Saved on Sui') and 'number' in t,t.replace('\n',' '))
        l=lake();e=l['boards'][0][0] if l['boards'][0] else {};ck('the contract worked out the same score from the route',any(e['banked']==r['bank'] for e in l['boards'][0]),f"{r['bank']} from {r['trips']}")
        post=lambda u,d:g.evaluate("([u,d])=>fetch(u,{method:'POST',body:JSON.stringify(d)}).then(async r=>[r.status,(await r.json()).error||'accepted'])",[u,d]);enc=lambda v:base64.b64encode(bytes(v)).decode();tick=lambda:g.evaluate("fetch('/run',{method:'POST',body:JSON.stringify({job:0})}).then(r=>r.json())")['ticket']
        P=r['path'];tele=P[:];tele[500:502]=[0,0];full=P[:];i=next(j for j in range(4,len(P),5) if P[j]>=128);full[i]=128+16;ring=P[:];ring[i-4:i-2]=[(P[i-4]*256+P[i-3]+110)>>8,(P[i-4]*256+P[i-3]+110)&255]
        for n,d,why in [('teleporting',tele,'jump'),('a fuller sled than the bags allow',full,'cargo'),('delivering outside the ring',ring,'route'),('sitting in the bank picking up bags',P[:5]+[16,14,13,122,130]*330,'cargo'),('half a run',P[:500],'samples')]:
            s=post('/run/end',{'ticket':tick(),'name':'Fuzzy Yeti 7','route':enc(d)});ck(n+' is refused',s[0]==400 and why in s[1],s[1])
        s=post('/run/end',{'ticket':'0'*32+'.a.0.1.abcdefghijklmnopqrstuv','name':'Fuzzy Yeti 7','route':enc(P)});ck('a made-up ticket is refused',s[1]=='bad ticket',s[1]);ck('no page errors',not errs,errs[:2]);b.close()
finally: srv.kill()
print('failed' if bad else 'all passed')
