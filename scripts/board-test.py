# Plays one short round in a phone-sized browser against the real testnet contract and checks what the player sees.
import os,subprocess,time
from playwright.sync_api import sync_playwright
env={**os.environ,'PORT':'8123','DATA_DIR':os.environ.get('DATA_DIR','/tmp/cl'),'MIN_RUN_MS':'1'}
srv=subprocess.Popen(['node','server.mjs'],env=env);time.sleep(2);bad=0
def ck(n,ok,x=''):
    global bad;print('PASS' if ok else 'FAIL',n,x);bad+=not ok
try:
    with sync_playwright() as p:
        b=p.chromium.launch(args=['--use-gl=swiftshader','--enable-webgl','--ignore-gpu-blocklist','--enable-unsafe-swiftshader']);c=b.new_context(viewport={'width':390,'height':844},has_touch=True,is_mobile=True);g=c.new_page();errs=[];g.on('pageerror',lambda e:errs.append(str(e)))
        g.goto('http://localhost:8123/?noaudio');g.wait_for_function("document.getElementById('go').textContent==='Play'",timeout=120000);g.evaluate("window.__still=1")
        ck('ice comes from the contract',g.evaluate("fetch('/lake').then(r=>r.json()).then(l=>l.curves.length===4)"))
        g.evaluate("document.getElementById('go').click()");g.wait_for_timeout(2500)
        g.evaluate("()=>{const G=thinIce,S=G.S;for(const l of [100,50]){S.x=G.BX;S.z=G.BZ;S.vx=S.vz=0;S.load=l;S.ice=1;for(let i=0;i<6;i++)G.step(1/60,{s:0,g:0})}S.t=.01;G.step(1/60);window.__still=0}")
        g.wait_for_function("/Saved on Sui|did not answer/.test(document.getElementById('saved')?.textContent||'')",timeout=40000);t=g.inner_text('#saved');ck('player sees the run saved',t.startswith('Saved on Sui'),t);g.wait_for_timeout(1500);g.screenshot(path='proof/board-1-end.png')
        ck('link opens this transaction',(g.get_attribute('#saved a','href') or '').startswith('https://suiscan.xyz/testnet/tx/'),g.get_attribute('#saved a','href'))
        g.evaluate("thinIce.menu?.()||0");g.evaluate("()=>{const G=thinIce;document.getElementById('go').click()}");g.wait_for_timeout(900);g.evaluate("document.getElementById('menu').click()");g.wait_for_timeout(900);g.evaluate("document.getElementById('tops').click()");g.wait_for_timeout(3000);ck('board lists runs from the chain',g.locator('.top li').count()>=2,g.inner_text('.top'));g.screenshot(path='proof/board-2-top.png')
        ck('no page errors',not errs,errs[:2]);b.close()
finally: srv.kill()
print('failed' if bad else 'all passed')
