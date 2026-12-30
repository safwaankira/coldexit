# Rides the judge tour stop by stop, with sample houses in place of the live list, and saves a picture of each stop.
import json,os,subprocess,sys,time
from playwright.sync_api import sync_playwright
srv=subprocess.Popen(['node','server.mjs'],stdout=-3,env={**os.environ,'PORT':'8124','DATA_DIR':'/tmp/ce-tour','NO_CHAIN':'1'});time.sleep(1);bad=0
def ck(n,ok,x=''):
    global bad;print('PASS' if ok else 'FAIL',n,x);bad+=not ok
C=[[0,0],[10,10],[25,24.9],[50,49.7],[100,99.2],[150,148.6],[200,197.8],[300,295.8],[400,393.3]]
lake={'lake':'0x1','runs':2,'banked':1,'curves':[],'boards':[[{'name':'Fuzzy Yeti 7','banked':198,'trips':3}],[],[],[]],'houses':[{'name':n,'found':f,'claim':str(i),'windows':[i<3,i<2,i<1,i==0]} for i,(n,f) in enumerate([('Sample One','Sled stuck on the pier'),('Sample Two','Bank ring too small'),('Sample Three','Menu hid the sled'),('Sample Four','Radio too loud'),('Sample Five','Map would not close'),('Sample Six','Slow turn on phones')])]}
phone=len(sys.argv)>1;vp={'width':390,'height':844} if phone else {'width':1280,'height':760};tag='p' if phone else 'd'
try:
    with sync_playwright() as p:
        b=p.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox','--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']);c=b.new_context(viewport=vp,has_touch=phone,is_mobile=phone);g=c.new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)[:300]))
        g.route('**/lake',lambda r:r.fulfill(status=200,content_type='application/json',body=json.dumps(lake)))
        g.add_init_script('window.__still=1;window.__hold=1');g.goto('http://localhost:8124/?keep=1');g.wait_for_function('window.thinIce',timeout=120000)
        ck('village stands',g.evaluate('thinIce.S.village.length')==6,g.evaluate('JSON.stringify(thinIce.S.village)'));g.wait_for_timeout(700);g.evaluate("document.getElementById('tour').click()")
        for n in range(9):
            if not g.evaluate('!!thinIce.tour'): break
            secs=[9.5,3.2,5,4,2.5][min(g.evaluate('thinIce.tour.n'),4)];g.evaluate(f'thinIce.tourRun({secs})');st=g.evaluate("({n:thinIce.tour.n,bank:thinIce.S.bank,mode:thinIce.S.mode,cap:document.getElementById('capt').textContent})")
            g.evaluate('window.__still=0');g.wait_for_timeout(11000);g.screenshot(path=f'proof/tour-{tag}{st["n"]}.png',timeout=120000);g.evaluate('window.__still=1');print(st)
            if st['n']==0:
                g.evaluate('thinIce.tourRun(2.4)');ck('stays clear of the pier after banking',not g.evaluate('Math.abs(thinIce.S.x)<4&&thinIce.S.z<-80'),g.evaluate('[thinIce.S.x,thinIce.S.z,thinIce.S.vf]'))
                ck('first stop banks something',st['bank']>0,st['bank'])
            g.evaluate('thinIce.tourNext()')
        g.wait_for_timeout(500);ck('tour ends on the board','Top yetis' in g.inner_text('#panel'));ck('tour ends with a Play button',g.locator('#panel #go').count()==1);g.wait_for_timeout(600);g.evaluate("document.getElementById('home').click()");g.evaluate('()=>{window.__still=0;window.__cam=c=>{window.__cy=[c.position.y,c.position.z]}}');g.wait_for_timeout(9000);y=g.evaluate('[...window.__cy,thinIce.S.foot,thinIce.S.z]');ck('Back returns to the sled on the ice, above ground',y[2] is False and y[0]>1 and y[3]>-75,y);g.screenshot(path=f'proof/tour-{tag}-back.png',timeout=120000);ck('no page errors',not errs,errs[:2]);b.close()
finally: srv.kill()
print('failed' if bad else 'all passed')
