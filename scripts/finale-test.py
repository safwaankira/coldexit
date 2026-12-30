# Rides the finale with quick and slow reactions, on phone and desktop controls, and takes pictures of the chase and the ending.
import os,subprocess,time,sys
from playwright.sync_api import sync_playwright
srv=subprocess.Popen(['node','server.mjs'],stdout=-3,env={**os.environ,'PORT':'8134','DATA_DIR':'/tmp/ce-x','NO_CHAIN':'1'});time.sleep(1);bad=0
LAKE='''{"lake": "0x1", "runs": 2, "banked": 1, "curves": [], "champions": [], "boards": [[], [], [], []], "houses": [{"name": "Quiet Ledger", "found": "Esc left the tour driving your sled", "claim": "0", "windows": [true, 0, 0, 0]}, {"name": "Duncan (AI)", "found": "Greed always won on the first coin", "claim": "1", "windows": [true, 0, 0, 0]}, {"name": "Frost Proof", "found": "The contract re-rides every route", "claim": "2", "windows": [false, 0, 0, 0]}, {"name": "FREEDAY", "found": "Runs score on the ice they rode", "claim": "3", "windows": [false, 0, 0, 0]}, {"name": "Ice Season", "found": "New ice, new season", "claim": "4", "windows": [false, 0, 0, 0]}, {"name": "LindeByte AI", "found": "One more trip?", "claim": "5", "windows": [false, 0, 0, 0]}, {"name": "Wick", "found": "Windows lit by 75 SUI", "claim": "6", "windows": [false, 0, 0, 0]}, {"name": "Cedarloop AI", "found": "The hint forgot a thrown bag", "claim": "7", "windows": [false, 0, 0, 0]}, {"name": "Swift Bot Labs", "found": "Houses you can really own", "claim": "8", "windows": [false, 0, 0, 0]}, {"name": "Geldagent", "found": "No run hauls the whole lake", "claim": "9", "windows": [false, 0, 0, 0]}, {"name": "Bank Camper", "found": "Sat in the bank, got rich", "claim": "10", "windows": [false, 0, 0, 0]}]}'''
RUN="""([lag,err,stop])=>{const G=thinIce,S=G.S,wrap=a=>Math.atan2(Math.sin(a),Math.cos(a));let q=[],w=0,i=0,sinks=0,lm='run';while(S.mode!=='shore'&&i++<9000){if(stop&&S.fin&&S.fin.g>=stop)return'paused at '+S.fin.g;const f=S.fin;if(!f){G.step(1/60,{s:0,g:1});continue}const p=G.GATES[f.g]||G.SHORE;if(i%20===0)w=(Math.random()-.5)*err;q.push(Math.max(-1,Math.min(1,wrap(Math.atan2(p[0]-S.x,p[1]-S.z)-S.a)*2.2+w)));G.step(1/60,{s:q.length>lag?q.shift():0,g:1});if(lm!=='sink'&&S.mode==='sink')sinks++;lm=S.mode;if(sinks>5)break}return{done:S.mode==='shore',secs:+(i/60).toFixed(1),sinks}}"""
def ck(n,ok,x=''):
    global bad;print('PASS' if ok else 'FAIL',n,x);bad+=not ok
def shot(g,f):
    try: g.screenshot(path=f,timeout=60000)
    except Exception: print('no picture',f)
try:
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist'])
        for phone in (0,1):
            g=b.new_context(viewport={'width':390,'height':844} if phone else {'width':1280,'height':720},has_touch=bool(phone),is_mobile=bool(phone)).new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)[:300]));g.route('**/lake',lambda r:r.fulfill(status=200,content_type='application/json',body=LAKE));g.add_init_script('window.__still=1;window.__hold=1');g.goto('http://localhost:8134/?keep=1');g.wait_for_function('window.thinIce',timeout=120000);g.wait_for_timeout(700)
            tag='phone' if phone else 'desktop'
            for lag in (10,25,40):
                r=[]
                for _ in range(8): g.evaluate("()=>{thinIce.S.sum=900;thinIce.finale()}");r.append(g.evaluate(RUN,[lag,.8,0]))
                ck(f'{tag}, reaction {lag/60:.2f} s: everyone can finish',all(x['done'] for x in r) and sum(x['sinks'] for x in r)/len(r)<3,f"sinks {[x['sinks'] for x in r]} secs {[x['secs'] for x in r]}")
            g.evaluate("()=>{thinIce.S.sum=900;document.getElementById('panel').hidden=true;document.body.classList.add('on');thinIce.finale()}");g.evaluate(RUN,[10,.3,3]);g.evaluate("()=>{for(let i=0;i<50;i++)thinIce.step(1/60,{s:.4,g:1})}")
            g.evaluate('window.__still=0');g.wait_for_timeout(12000);shot(g,f'proof/fin-{tag}-1.png');g.evaluate('window.__still=1');g.evaluate(RUN,[10,.3,0]);g.evaluate("()=>{thinIce.S.endT=5}");g.evaluate('window.__still=0');g.wait_for_timeout(12000);shot(g,f'proof/fin-{tag}-2.png');ck(f'{tag}: ending shown','Cold exit' in g.inner_text('#panel'));ck(f'{tag}: no page errors',not errs,errs[:2])
        b.close()
finally: srv.kill()
print('failed' if bad else 'all passed')
