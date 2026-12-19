// Lancer le vrai client Godot sans affichage dans un réseau de test local.
const fs=require('node:fs'), assert=require('node:assert/strict'), path=require('node:path')
const {spawn}=require('node:child_process')
const {Miniflare,Response}=require('miniflare')
const {execFileSync}=require('node:child_process')
const folder=fs.mkdtempSync(path.join(require('node:os').tmpdir(),'medea-test-'))
execFileSync('python',[path.join(__dirname,'../serveur/test_tls.py'),folder],{windowsHide:true})
const origin='http://127.0.0.1:8791'
const mf=new Miniflare({
 modules:true,host:'127.0.0.1',port:8791,
 script:fs.readFileSync(__dirname+'/worker.mjs','utf8').replace('https://louisconumerique.ca',origin),
 compatibilityDate:'2026-06-01',bindings:{SUPABASE_PUBLIC:'fictive',GAME_CERT:fs.readFileSync(path.join(folder,'server.crt'),'utf8')},
 durableObjects:{ARENE:{className:'Arene',useSQLite:true}},
 outboundService:async req=>Response.json({id:req.headers.get('authorization').slice(7),email_confirmed_at:'2026-01-01',is_anonymous:false,role:'authenticated'})
})
const clients=[],procs=[],logs=[]
const delay=ms=>new Promise(r=>setTimeout(r,ms))
async function until(f){for(let i=0;i<3250;i++){if(f())return;await delay(20)}throw Error('Délai dépassé')}
async function approve(code,i){
 const r=await fetch(origin+'/medea/valider',{method:'POST',headers:{origin,cookie:'sb-access-token=test'+i},body:new URLSearchParams({code})})
 assert.equal(r.status,200)
}
function godot(args,auth=false){
 const p=spawn(process.argv[2],['--path',path.resolve(__dirname,'../jeu'),'--headless',...args],
   {windowsHide:true,env:{...process.env,MEDEA_TLS:folder}})
 procs.push(p)
 let log='',n=0
 p.stderr.on('data',s=>{logs.push(s.toString());console.error(s.toString().slice(0,300))})
 p.stdout.on('data',s=>{
   log+=s.toString()
   if(!auth)return
   let codes=Array.from(log.matchAll(/LOCAL_PAIR (\d{10})/g))
   while(n<codes.length){
     const code=codes[n++][1]
     approve(code,n===32?2:n===33?1:n).catch(e=>logs.push(e.message))
   }
 })
 return {p,log:()=>log}
}
async function test(){
 await mf.ready
 const server=godot(['--','serveur','local'])
 await until(()=>server.log().includes('MEDEA READY')||server.p.exitCode!=null)
 assert.equal(server.p.exitCode,null,server.log())
 const group=godot(['--script','res://tests/reseau.gd'],true)
 await until(()=>group.p.exitCode!=null || logs.some(s=>s.includes('SCRIPT ERROR')))
 const clean=s=>s.replace(/LOCAL_PAIR \d+/g,'')
 console.log(clean(group.log()).replace(/\n+/g,'\n').slice(-550))
 console.log(server.log().split('\n').filter(l=>/ETATS|ENTREE/.test(l)).slice(-6).join('\n'))
 assert.equal(group.p.exitCode,0)
 assert.match(group.log(),/REEQUILIBRAGE 14\/14 OK/)
 await until(()=>server.log().includes('MEMBRES 0 SORTIE'))
 const a=godot(['--','relais-test'],true)
 await until(()=>/PARTIE (?:[1-9]|[12]\d|30) en ligne true/.test(a.log())||logs.length)
 await delay(900)
 assert.ok(/PARTIE (?:[1-9]|[12]\d|30) en ligne true/.test(a.log()))
 assert.equal(a.p.exitCode,null)
 assert.equal(logs.filter(s=>s.includes('ERROR')).length,0)
 console.log('OK remise à zéro après dernier départ puis connexion du client Godot complet')
}
test().catch(e=>{console.error(e.message.slice(0,300));process.exitCode=1}).finally(async()=>{
 for(const p of procs)if(p.exitCode==null)p.kill()
 await mf.dispose()
 for(const f of ['server.key','server.crt'])fs.unlinkSync(path.join(folder,f))
 fs.rmdirSync(folder)
})
