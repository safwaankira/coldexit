import {AggregatorClient} from '@cetusprotocol/aggregator-sdk'
import BN from 'bn.js'
import fs from 'fs'
const c=new AggregatorClient({}),SUI='0x2::sui::SUI'
const T={LOFI:'0xf22da9a24ad027cccb5f2d496cbe91de953d363513db08a3a734d361c7c17503::LOFI::LOFI',CETUS:'0x06864a6f921804860930db6ddbe2e16acdf8504495ea7481637a1c8b9a8fe54b::cetus::CETUS',TURBOS:'0x5d1f47ea69bb0de31c313d7acf89b890dbb8991ea8e03c6c355171f84bb1ba4a::turbos::TURBOS',VICTORY:'0xbfac5e1c6bf6ef29b12f7723857695fd2f4da9a11a7d88162c15e9124c243a4a::victory_token::VICTORY_TOKEN',MEMEFI:'0x506a6fc25f1c7d52ceb06ea44a3114c9380f8e2029b4356019822f248b49e411::memefi::MEMEFI'}
const out={at:new Date().toISOString()}
for(const [n,t] of Object.entries(T)){out[n]=[]
 for(const s of [10,25,50,100,150,200,300,400]){try{
  const r=await c.findRouters({from:SUI,target:t,amount:new BN(s).mul(new BN(1e9)),byAmountIn:true})
  const b=await c.findRouters({from:t,target:SUI,amount:new BN(r.amountOut.toString()),byAmountIn:true})
  if(r.error||b.error) throw Error('route'); out[n].push([s,+(Number(b.amountOut.toString())/1e9).toFixed(1)])
 }catch(e){out[n].push([s,null])} await new Promise(r=>setTimeout(r,200))}
 console.log(n,JSON.stringify(out[n]))}
console.log(out.at);fs.writeFileSync('curve.json',JSON.stringify(out))
