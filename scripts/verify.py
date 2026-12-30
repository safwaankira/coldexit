"""npm run verify: plays Cold Exit the way a tester would, on four screen types, and saves proof/ .
URL=https://... checks a live copy. BREAK=1 sabotages steering on purpose, so you can see the check fail."""
import atexit,os,sys,json,time,subprocess,datetime
from playwright.sync_api import sync_playwright
URL=os.environ.get('URL');OUT='proof';os.makedirs(OUT,exist_ok=True);srv=None
if not URL:
    subprocess.run(['rm','-rf','/tmp/ce-data'])
    srv=subprocess.Popen(['node','server.mjs'],stdout=-3,stderr=-3,env={**os.environ,'PORT':'8199','DATA_DIR':'/tmp/ce-data','NO_CHAIN':'1'});atexit.register(srv.kill);URL='http://127.0.0.1:8199/';time.sleep(1)
rows=[]
def ck(dev,name,ok,note=''): rows.append((dev,name,bool(ok),str(note)));print('PASS' if ok else 'FAIL',dev,'|',name,'|',note)
DEV={'desktop':(1440,900,0),'phone':(390,844,1),'phone-sideways':(844,390,1),'tablet':(820,1180,1)}
soft=sys.platform=='linux'
exe=os.environ.get('CHROME') or next((p for p in['/usr/bin/google-chrome','/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'] if os.path.exists(p)),None)
with sync_playwright() as p:
    b=p.chromium.launch(executable_path=exe,args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'] if sys.platform=='linux' else [])
    for d,(w,h,t) in DEV.items():
        if os.environ.get('ONLY') and d not in os.environ['ONLY'].split(','): continue
        c=b.new_context(viewport={'width':w,'height':h},has_touch=bool(t),is_mobile=bool(t));g=c.new_page();errs=[];srv and g.add_init_script('window.__track=1')
        g.on('pageerror',lambda e:errs.append(str(e)[:200]));g.on('response',lambda r:r.status>=400 and not r.url.endswith(('/lake','/run')) and errs.append(f'{r.status} {r.url}'))
        t0=time.time();g.goto(URL+'?keep=1' if not t else URL)
        try: g.wait_for_function('window.thinIce',timeout=120000)
        except Exception: ck(d,'loads',False,g.inner_text('#go'));continue
        def shot(f):
            if soft: g.evaluate('window.__still=0');g.wait_for_timeout(9000)
            g.screenshot(path=f,timeout=120000)
            if soft: g.evaluate('window.__still=1')
        def press(q):
            r=g.evaluate("q=>{const e=document.querySelector(q);if(!e)return null;const r=e.getBoundingClientRect(),x=r.x+r.width/2,y=r.y+r.height/2,h=document.elementFromPoint(x,y);return [x,y,!!h&&(h===e||e.contains(h))]}",q)
            if not r or not r[2]: raise RuntimeError(q+' is missing or covered')
            (g.touchscreen.tap if t else g.mouse.click)(r[0],r[1]);g.wait_for_timeout(60)
        ck(d,'loads',True,f'{time.time()-t0:.1f}s (software graphics)');g.wait_for_timeout(1500);shot(f'{OUT}/{d}-1-start.png')
        fit=g.evaluate("()=>{const r=document.getElementById('go').getBoundingClientRect(),q=document.getElementById('roam').getBoundingClientRect();return r.top>=0&&q.bottom<=innerHeight&&r.left>=0&&r.right<=innerWidth}");ck(d,'both start buttons fully on screen',fit);t and h>w and ck(d,'menu leaves most of the screen to Lofi',g.evaluate("document.getElementById('panel').getBoundingClientRect().top/innerHeight")>.55)
        press('#go');g.evaluate('window.__hold=1');t and min(w,h)<700 and press('#more')
        if os.environ.get('BREAK'): g.evaluate("window.__hold=1;thinIce.step=()=>{}")
        S=lambda k:g.evaluate(f'thinIce.S.{k}')
        run=lambda n:g.evaluate(f'()=>{{for(let i=0;i<{n};i++)thinIce.step(1/60)}}')
        ck(d,'one tap starts a job',S('mode')=='run',S('mode'))
        a0,x0,z0=S('a'),S('x'),S('z')
        if t:
            cdp=c.new_cdp_session(g);tp=lambda ty,pts:cdp.send('Input.dispatchTouchEvent',{'type':ty,'touchPoints':pts});cx,cy=w*.35,h*.55
            tp('touchStart',[{'x':cx,'y':cy,'id':1}]);tp('touchMove',[{'x':cx+45,'y':cy,'id':1}]);run(50)
        else: g.keyboard.down('w');g.keyboard.down('d');run(50)
        a1=S('a');dist=((S('x')-x0)**2+(S('z')-z0)**2)**.5;ck(d,'steering turns the sled and it moves',abs(a1-a0)>.15 and dist>3,f'turned {a1-a0:.2f} rad, went {dist:.1f} m')
        if t:
            r=g.evaluate("()=>{const r=document.getElementById('tune').getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2]}")
            tp('touchStart',[{'x':cx+45,'y':cy,'id':1},{'x':r[0],'y':r[1],'id':2}]);tp('touchMove',[{'x':cx+45,'y':cy,'id':1}]);a2=S('a');run(30);ck(d,'tapping a button keeps the steering held',abs(S('a')-a2)>.08,f'{S("a")-a2:.2f} rad');ck(d,'steering stick shows',g.is_visible('#stick'))
        g.wait_for_timeout(2500);shot(f'{OUT}/{d}-2-ride.png')
        if t: tp('touchEnd',[])
        else: g.keyboard.up('w');g.keyboard.up('d')
        over=g.evaluate("""()=>{const v=[...document.querySelectorAll('.bar button,#radar,#clock,#stats')].map(e=>[e.id||e.textContent,e.getBoundingClientRect()]).filter(([,r])=>r.width);const bad=[];for(const[n,r]of v)if(r.left<-1||r.top<-1||r.right>innerWidth+1||r.bottom>innerHeight+1)bad.push(n+' off screen');for(let i=0;i<v.length;i++)for(let j=i+1;j<v.length;j++){const[a,p]=v[i],[b,q]=v[j];if(p.left<q.right-1&&q.left<p.right-1&&p.top<q.bottom-1&&q.top<p.bottom-1)bad.push(a+' overlaps '+b)}return bad}""");ck(d,'nothing overlaps or runs off screen',not over,over)
        ck(d,'an arrow points to the next bag','Bag' in (at:=g.evaluate("document.getElementById('aim').textContent.trim()")),at)
        stuck=g.evaluate("()=>{const G=thinIce,S=G.S,b=G.solids.find(q=>q[2]===3.1);S.x=b[0]-5;S.z=b[1];S.a=Math.PI/2;S.vx=S.vz=0;for(let i=0;i<360;i++)G.step(1/60,{s:0,g:1});return Math.hypot(S.x-b[0],S.z-b[1])}");ck(d,'a sled jammed on a hut frees itself',stuck>7,f'{stuck:.1f} m away after 6 s')
        g.evaluate("()=>{const G=thinIce,S=G.S;S.x=G.BX;S.z=G.BZ;S.vx=S.vz=0;S.load=100;S.ice=1}");run(2);ck(d,'cargo can be banked',S('bank')>0,S('bank'))
        g.evaluate("()=>{const G=thinIce,S=G.S;S.x=G.BX;S.z=G.BZ+25;S.vx=Math.sin(S.a)*15;S.vz=Math.cos(S.a)*15;S.vf=15}");press('#hop');run(150);ck(d,'Lofi gets off, even at speed',S('foot'));run(2);g.wait_for_timeout(1200);press('#hop');ck(d,'and back on',not S('foot'))
        g.evaluate("thinIce.S.t=.01");run(3);g.keyboard.press('Space');ck(d,'Space at the bell does not skip the results',S('mode')=='shore');g.wait_for_timeout(700);ck(d,'job ends with the next step offered','Next job' in g.inner_text('#panel'),g.inner_text('#go'));shot(f'{OUT}/{d}-3-end.png')
        rr=g.evaluate("()=>{const b=[...document.querySelectorAll('#panel button')].map(e=>e.getBoundingClientRect());return b.every(r=>r.top>=0&&r.bottom<=innerHeight)||document.getElementById('panel').scrollHeight>document.getElementById('panel').clientHeight}");ck(d,'end panel buttons reachable',rr)
        ck(d,'end screen shows goal bar and a rematch',g.evaluate("!!document.querySelector('.close i')&&!!document.getElementById('again')"))
        press('[data-r="3"]');ck(d,'fun rating accepts a tap','Thanks' in g.inner_text('#panel'))
        press('#go');ck(d,'next job starts',S('mode')=='run' and S('k')==1);g.evaluate("()=>{const G=thinIce,S=G.S;S.x=G.BX+30;S.z=G.BZ+10;S.load=75;S.bank=0;S.t=.01;G.step(1/60)}");shot(f'{OUT}/{d}-4-close.png');ck(d,'a near miss says how close, with one tap to go again','m from the bank' in g.inner_text('#panel') and 'Go again' in g.inner_text('#go'),g.inner_text('#panel h2'));press('#go');ck(d,'go again restarts the same job',S('mode')=='run' and S('k')==1);g.evaluate("()=>{thinIce.S.mode='run';document.getElementById('menu').click()}");g.wait_for_timeout(700);g.evaluate("document.getElementById('tour').click()");g.wait_for_timeout(200);g.keyboard.press('Escape');ck(d,'Esc ends the tour',not g.evaluate('!!thinIce.tour') and g.evaluate("document.getElementById('cap').hidden"))
        g.wait_for_timeout(700);g.evaluate("document.getElementById('go').click()");g.evaluate("()=>{const G=thinIce,S=G.S;S.x=G.BX;S.z=G.BZ;S.load=200;S.ice=1;for(let i=0;i<9;i++)G.step(1/60,{s:0,g:0});S.vx=S.vz=S.vf=0;G.hop();S.t=.01;G.step(1/60,{s:0,g:0})}");g.wait_for_timeout(700);press('#go');ck(d,'getting off before the storm still leads to the next job',S('k')==1,S('k'))
        g.evaluate("()=>{const G=thinIce,S=G.S;S.res=[];G.job(1);S.x=G.BX+40;S.z=G.BZ+60;S.load=50;G.toss()}");ck(d,'throwing a bag off updates the hint','24' in g.inner_text('#hint') or '23' in g.inner_text('#hint') or '25' in g.inner_text('#hint'),g.inner_text('#hint'));g.evaluate("()=>{const G=thinIce;G.S.res=[];G.job(3);G.S.bank=5;G.S.t=.01;G.step(1/60,{s:0,g:0})}");ck(d,'a later job can be started and finished on its own','SUI banked' in g.inner_text('#panel h2'));g.evaluate("()=>{const G=thinIce;document.getElementById('panel').hidden=true;document.body.classList.add('on');G.S.sum=500;G.finale();for(let i=0;i<60;i++)G.step(1/60,{s:0,g:1});document.getElementById('menu').click()}");g.wait_for_timeout(700);press('#go');ck(d,'a normal job works after leaving the finale',S('mode')=='run' and S('k')==0 and g.evaluate('!thinIce.S.fin&&thinIce.bags.some(b=>b.on||b.w<9)'));ck(d,'no page errors',not errs,errs[:3]);c.close()
    b.close()
if srv and not os.environ.get('BREAK'):
    ev=[json.loads(l) for l in open('/tmp/ce-data/events.jsonl')];kinds={e['ev'] for e in ev};ck('server','plays and ratings are recorded',{'open','ready','start','end','feedback'}<=kinds,sorted(kinds));ck('server','no names or addresses stored',all(set(e)<={'t','ev','sid','dev','v','ms','fps','job','bank','low','stars','msg','bags','sinks','jams','left'} for e in ev))
if srv: srv.kill(); srv.wait()
bad=[r for r in rows if not r[2]]
try: rev=subprocess.run(['git','rev-parse','--short','HEAD'],capture_output=True,text=True).stdout.strip()
except Exception: rev=''
open(f'{OUT}/summary.md','w').write(f'# Verify {datetime.datetime.now(datetime.timezone.utc):%Y-%m-%d %H:%M} UTC\n\nURL: {URL}  Commit: {rev}\n\n| Screen | Check | Result | Note |\n|---|---|---|---|\n'+'\n'.join(f"| {a} | {b} | {'pass' if c else 'FAIL'} | {n} |" for a,b,c,n in rows)+'\n')
print(len(rows)-len(bad),'passed',len(bad),'failed');sys.exit(1 if bad else 0)
