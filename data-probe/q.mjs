import {AggregatorClient} from '@cetusprotocol/aggregator-sdk'
import {Transaction} from '@mysten/sui/transactions'
import BN from 'bn.js'
import fs from 'fs'
const c=new AggregatorClient({}), SUI='0x2::sui::SUI', W='0x935029ca5219502a47ac9b69f556ccf6e2198b5e7815cf50f68846f723739cbd'
const toks=new Map()
for(let p=1;p<=8;p++){const r=await fetch(`https://api.geckoterminal.com/api/v2/networks/sui-network/pools?page=${p}&include=base_token`);if(!r.ok){console.log('gt',r.status);await new Promise(s=>setTimeout(s,8000));continue}
 const j=await r.json();for(const d of j.data){const id=d.relationships.base_token.data.id.replace('sui-network_','');const t=(j.included||[]).find(x=>x.id.endsWith(id));if(!toks.has(id))toks.set(id,{sym:t?.attributes.symbol,liq:+d.attributes.reserve_in_usd})}
 await new Promise(s=>setTimeout(s,2500))}
console.log('tokens',toks.size)
const skip=/USD|SUI|BTC|ETH/i, out=[]
const list=[...toks].filter(([k,v])=>!skip.test(v.sym||'')).slice(0,45)
const SZ=200
for(const [t,v] of list){ const o={sym:v.sym,liq:Math.round(v.liq)}
 try{
  const amt=new BN(SZ).mul(new BN(1e9))
  const r=await c.findRouters({from:SUI,target:t,amount:amt,byAmountIn:true}); if(!r||!r.amountOut||r.error) throw Error('no buy route '+JSON.stringify(r?.error))
  const b=await c.findRouters({from:t,target:SUI,amount:new BN(r.amountOut.toString()),byAmountIn:true}); if(!b||b.error) throw Error('no sell route')
  o.settled=+(Number(b.amountOut.toString())/1e9).toFixed(2)
  try{ const tx=new Transaction(); tx.setSender(W)
   const [i]=tx.splitCoins(tx.gas,[amt.toString()])
   const got=await c.routerSwap({router:r,txb:tx,inputCoin:i,slippage:0.95})
   const back=await c.routerSwap({router:b,txb:tx,inputCoin:got,slippage:0.95})
   tx.transferObjects([back],W)
   const s=await c.client.simulateTransaction({transaction:tx,include:{balanceChanges:true,effects:true}})
   const x=s.Transaction||s.FailedTransaction
   if(s.FailedTransaction||x.status?.success===false) o.same='FAIL '+JSON.stringify(x.status).slice(0,120)
   else {const g=x.effects.gasUsed; const gas=(+g.computationCost + +g.storageCost - +g.storageRebate)/1e9
    const ch=x.balanceChanges.find(z=>z.address===W&&/::sui::SUI$/.test(z.coinType)); o.same=+(SZ+ +ch.amount/1e9+gas).toFixed(2)}
  }catch(e){o.same='ERR '+e.message.slice(0,120)}
 }catch(e){o.err=e.message.slice(0,80)}
 out.push(o); console.log(JSON.stringify(o)); await new Promise(s=>setTimeout(s,250))
}
fs.writeFileSync('out.json',JSON.stringify(out,null,1))
