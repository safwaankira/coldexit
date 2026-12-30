// Publishes the lake to Sui testnet and sets the four ice curves. The key is a throwaway testnet key kept outside the repo.
import{readFileSync,writeFileSync,existsSync}from'node:fs';
import{SuiGrpcClient}from'@mysten/sui/grpc';import{Transaction}from'@mysten/sui/transactions';import{Ed25519Keypair}from'@mysten/sui/keypairs/ed25519';import{requestSuiFromFaucetV2,getFaucetHost}from'@mysten/sui/faucet';
const KEY=process.env.KEY_FILE,BC=process.env.BYTECODE;
const k=existsSync(KEY)?Ed25519Keypair.fromSecretKey(readFileSync(KEY,'utf8').trim()):new Ed25519Keypair();if(!existsSync(KEY))writeFileSync(KEY,k.getSecretKey(),{mode:0o600});
const me=k.toSuiAddress(),client=new SuiGrpcClient({network:'testnet',baseUrl:'https://fullnode.testnet.sui.io:443'});
const bal=async()=>BigInt((await client.getBalance({owner:me})).balance.balance);
console.log('publisher',me,await bal());
if(await bal()<200000000n){console.log('faucet',JSON.stringify(await requestSuiFromFaucetV2({host:getFaucetHost('testnet'),recipient:me}).catch(e=>String(e))).slice(0,300));await new Promise(r=>setTimeout(r,4000));console.log(await bal())}
const run=async tx=>{tx.setGasBudget(process.env.BUDGET?BigInt(process.env.BUDGET):60000000n);const r=await client.signAndExecuteTransaction({transaction:tx,signer:k,include:{effects:true,objectTypes:true}});const t=r.Transaction||r.FailedTransaction;if(!r.Transaction)throw Error(JSON.stringify(t.status||t.effects?.status));await client.waitForTransaction({digest:t.digest});return t};
const{modules,dependencies}=JSON.parse(readFileSync(BC,'utf8'));
process.env.BUDGET="1100000000";let tx=new Transaction();const[cap]=tx.publish({modules,dependencies});tx.transferObjects([cap],me);
const p=await run(tx),ch=p.effects.changedObjects,ty=p.objectTypes||{};
delete process.env.BUDGET;const pkg=ch.find(o=>o.outputState==='PackageWrite').objectId,find=s=>ch.find(o=>(ty[o.objectId]||'').endsWith(s)).objectId;
const out={network:'testnet',package:pkg,lake:find('::lake::Lake'),referee:find('::lake::RefereeCap'),upgrade:find('::package::UpgradeCap'),publisher:find('::package::Publisher'),publishTx:p.digest};
const L=[0,10,25,50,100,150,200,300,400],C={LOFI:[0,100,249,497,992,1486,1978,2958,3933],TURBOS:[0,98,238,458,862,1226,1566,2166,2677],VICTORY:[0,97,235,446,804,1097,1275,1443,1522],MEMEFI:[0,89,208,378,637,826,960,1147,1257]};
tx=new Transaction();Object.entries(C).forEach(([n,s],j)=>tx.moveCall({target:pkg+'::lake::set_curve',arguments:[tx.object(out.referee),tx.object(out.lake),tx.pure.u64(j),tx.pure.string(n),tx.pure.vector('u64',L),tx.pure.vector('u64',s),tx.object.clock()]}));
// How a Deed looks in wallets
{const T=pkg+'::lake::Deed',R='0x2::display_registry::',[d,c]=tx.moveCall({target:R+'new_with_publisher',typeArguments:[T],arguments:[tx.object('0xd'),tx.object(out.publisher)]});
for(const[k,v]of Object.entries({name:"{name}'s house on the lake",description:'{found}. Earned by improving Cold Exit ({claim}).',image_url:'https://coldexit.fly.dev/assets/house.jpg',link:'https://coldexit.fly.dev'}))tx.moveCall({target:R+'set',typeArguments:[T],arguments:[d,c,tx.pure.string(k),tx.pure.string(v)]});
tx.moveCall({target:R+'share',typeArguments:[T],arguments:[d]});tx.transferObjects([c],me)}
out.curvesTx=(await run(tx)).digest;writeFileSync('deployed.json',JSON.stringify(out,null,1)+'\n');console.log(out);
