# Does exactly what public/agents.md tells an agent to do, by running the code block from that file.
import os,re,subprocess,time
from playwright.sync_api import sync_playwright
U=os.environ.get('URL');srv=None
if not U: srv=subprocess.Popen(['node','server.mjs'],stdout=-3,env={**os.environ,'PORT':'8127','DATA_DIR':'/tmp/ce-agent','NO_CHAIN':'1'});time.sleep(1);U='http://localhost:8127'
bad=0
def ck(n,ok,x=''):
    global bad;print('PASS' if ok else 'FAIL',n,x);bad+=not ok
try:
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']);g=b.new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)[:200]))
        md=g.request.get(U+'/agents.md').text();code=re.search(r'```js\n(.*?)```',md,re.S).group(1);ck('contract source is served','module cold_exit::lake' in g.request.get(U+'/lake.move').text())
        t=time.time();g.goto(U+'/?lite');g.wait_for_function('window.thinIce',timeout=120000);l=time.time()-t
        for i in range(3):
            t=time.time();r=g.evaluate('()=>eval('+repr(code).replace("\\'","'")+')') if False else g.evaluate('c=>(0,eval)("(()=>{"+c.replace(/\\(\\{ banked/,"return ({ banked")+"})()")',code);ck('the documented script plays a round',r['banked']>0,f'{r} in {time.time()-t:.1f} s, page ready in {l:.0f} s')
        ck('no page errors',not errs,errs);b.close()
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--disable-gpu','--disable-3d-apis','--disable-software-rasterizer']);g=b.new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)[:200]))
        g.goto(U+'/');ck('this browser really has no WebGL',not g.evaluate("!!document.createElement('canvas').getContext('webgl2')"));errs.clear()
        g.goto(U+'/?lite')
        try: g.wait_for_function('window.thinIce',timeout=60000)
        except Exception: pass
        r=g.evaluate('c=>window.thinIce?(0,eval)("(()=>{"+c.replace(/\\(\\{ banked/,"return ({ banked")+"})()"):0',code);ck('the script plays a round with no WebGL (claim 11688)',r and r['banked']>0,r);ck('no page errors without WebGL',not errs,errs);b.close()
finally:
    if srv: srv.kill()
print('failed' if bad else 'all passed')
