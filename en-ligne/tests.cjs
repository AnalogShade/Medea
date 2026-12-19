// Le faux service remplace uniquement les appels sortants du simulateur local.
const {Miniflare, Response}=require('miniflare')
const fs=require('node:fs'), assert=require('node:assert/strict')
const origin='https://louisconumerique.ca', base=origin+'/medea/'
const mf=new Miniflare({
 modules:true,script:fs.readFileSync(__dirname+'/worker.mjs','utf8'),
 compatibilityDate:'2026-06-01', bindings:{SUPABASE_PUBLIC:'fictive',GAME_CERT:'public-test'},
 durableObjects:{ARENE:{className:'Arene',useSQLite:true}},
 outboundService:async req=>{
  const m=req.headers.get('authorization')?.match(/^Bearer essai(\d+)$/)
  if(!m||!req.url.endsWith('/auth/v1/user'))return new Response('non',{status:401})
  return Response.json({id:m[1],email_confirmed_at:'2026-01-01',is_anonymous:false,role:'authenticated'})
 }
})
const delay=ms=>new Promise(r=>setTimeout(r,ms))
async function until(cond){for(let i=0;i<600;i++){if(cond())return;await delay(10)}throw Error('Délai de test dépassé')}
const clients=[]
async function open(){
 const r=await mf.dispatchFetch(base+'v2',{headers:{Upgrade:'websocket'}})
 assert.equal(r.status,101)
 const s=r.webSocket,c={s,json:[],bin:0,closed:false}
 s.addEventListener('message',e=>{if(typeof e.data==='string')c.json.push(JSON.parse(e.data));else{c.bin++;c.last=new Uint8Array(e.data)}})
 s.addEventListener('close',()=>{c.closed=true})
 s.accept()
 clients.push(c)
 await until(()=>c.json[0])
 c.code=c.json[0].code
 assert.match(c.code,/^\d{10}$/)
 return c
}
async function approve(code,i,site=origin){
 const r=await mf.dispatchFetch(base+'valider',{method:'POST',headers:{'content-type':'application/x-www-form-urlencoded',origin:site,cookie:'sb-access-token=essai'+i},body:'code='+code})
 await r.text()
 return r.status
}
async function test(){
 const f=await open()
 assert.equal(await approve(f.code,1,'https://invalid.example'),403)
 assert.equal(await approve(f.code,'non'),401)
 assert.equal(await approve(f.code,1),200)
 assert.equal(await approve(f.code,1),410)
 await until(()=>f.json.length===2)
 const redeem=ticket=>mf.dispatchFetch(base+'billet',{method:'POST',headers:{authorization:'Bearer '+ticket}})
 const {ticket,cert}=f.json[1]
 assert.match(ticket,/^[0-9a-f]{64}$/)
 assert.equal(cert,'public-test')
 assert.equal((await redeem('a'.repeat(64))).status,410)
 const races=await Promise.all([redeem(ticket),redeem(ticket)])
 assert.deepEqual(races.map(r=>r.status).sort(),[200,410])
 const uid=await races.find(r=>r.status===200).text()
 assert.match(uid,/^[0-9a-f]{64}$/)
 const next=await open()
 assert.equal(await approve(next.code,1),200)
 await until(()=>next.json.length===2)
 assert.notEqual(next.json[1].ticket,ticket)
 assert.equal(await (await redeem(next.json[1].ticket)).text(),uid)
 const lost=await open()
 assert.equal(await approve(lost.code,2),200)
 await until(()=>lost.json.length===2)
 lost.s.close()
 await until(()=>lost.closed)
 assert.equal((await redeem(lost.json[1].ticket)).status,410)
 console.log('OK : compte validé, origine, refus, course de deux validations, billet à usage unique, reconnexion et abandon')
}
test().catch(e=>{console.error(e);process.exitCode=1}).finally(async()=>{await mf.dispose()})
