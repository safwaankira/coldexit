// Gives the live game server the referee cap and some testnet gas. TO=<server address> KEY_FILE=<publisher key>
import{readFileSync}from'node:fs';import{SuiGrpcClient}from'@mysten/sui/grpc';import{Transaction}from'@mysten/sui/transactions';import{Ed25519Keypair}from'@mysten/sui/keypairs/ed25519';
const D=JSON.parse(readFileSync('deployed.json','utf8')),k=Ed25519Keypair.fromSecretKey(readFileSync(process.env.KEY_FILE,'utf8').trim()),client=new SuiGrpcClient({network:'testnet',baseUrl:'https://fullnode.testnet.sui.io:443'});
const tx=new Transaction();tx.setGasBudget(30000000n);tx.transferObjects([tx.object(D.referee)],process.env.TO);tx.moveCall({target:'0x2::balance::send_funds',typeArguments:['0x2::sui::SUI'],arguments:[tx.balance({balance:BigInt(process.env.GAS)}),tx.pure.address(process.env.TO)]});
const r=await client.signAndExecuteTransaction({transaction:tx,signer:k,include:{effects:true}});console.log(r.Transaction?.digest||JSON.stringify(r.FailedTransaction.status));
