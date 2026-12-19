// Une seule arène. Le navigateur garde le cookie Supabase, le client ne reçoit qu'un numéro de place.
const home = 'https://louisconumerique.ca'
const prefix = '/medea/'
const headers = {
  'Cache-Control': 'private, no-store',
  'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
  'Referrer-Policy': 'same-origin', 'X-Content-Type-Options': 'nosniff',
  'Content-Type': 'text/html; charset=utf-8'
}
function page(message = '', done = false, status = 200) {
  return new Response(`<!doctype html><html lang="fr-CA"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Medea · LouisCo Numérique</title>
<style>body{margin:0;background:#0c171b;color:#fffaf1;font:17px/1.5 system-ui;display:grid;min-height:100svh;place-items:center}
main{width:min(450px,85%);padding:32px 0}small{color:#89ecd3;letter-spacing:3px;font-weight:bold}
h1{font:900 clamp(50px,13vw,96px)/1 system-ui;letter-spacing:-.07em;margin:12px 0 20px}
p{color:#c8d3d7}a{color:#9be3d2}form{margin:25px auto 15px}input,button{display:block;box-sizing:border-box;width:100%;padding:16px;background:#17282f;color:white;border:1px solid #516b70;font:600 24px monospace;letter-spacing:.12em;margin-top:10px;border-radius:4px}
button{background:#99eed7;color:#152224;cursor:pointer;font:700 17px system-ui;border:none}strong{color:#ffcc90}footer{font-size:14px;color:#a8c4c6}</style>
<main><small>LOUISCO NUMÉRIQUE &nbsp; / &nbsp; 15 × 15</small><h1>MEDEA</h1>
${message?'<strong>'+message+'</strong>':''}
${done?'<p>Tu peux retourner dans le jeu et fermer cet onglet.</p>':`<p>Connecte-toi sur <a href="/" target="_blank" rel="noopener">LouisCo Numérique</a> si nécessaire, puis saisis le code affiché dans ton jeu. Il expire après trois minutes.</p>
<form action="/medea/valider" method="post"><label>Code personnel<input name="code" inputmode="numeric" autocomplete="off" pattern="[0-9]{10}" maxlength="10" required placeholder="0000000000"></label>
<button>Autoriser ma partie</button></form>
<footer>Utilise uniquement le code affiché sur ton propre ordinateur. La partie se déroule sur le serveur de Beauharnois. Un seul joueur par compte.</footer>`}
</main></html>`,{headers,status})
}

export default {
  async fetch(req,env){
    const u=new URL(req.url)
    if (u.origin !== home) return new Response('Accès refusé',{status:403})
    const room=env.ARENE.get(env.ARENE.idFromName('Medea-v2'))
    if (req.method==='GET' && u.pathname===prefix) return page()
    if (req.method==='GET' && u.pathname===prefix+'v2' && req.headers.get('Upgrade')?.toLowerCase()==='websocket'){
      if(req.headers.has('Origin') && req.headers.get('Origin')!==home) return new Response(null,{status:403})
      if(!env.GAME_CERT) return new Response('Maintenance',{status:503})
      return room.fetch('https://interne/jeu',{headers:{Upgrade:'websocket'}})
    }
    if(req.method==='POST' && u.pathname===prefix+'billet'){
      if(req.headers.has('Origin'))return new Response(null,{status:403})
      const ticket=req.headers.get('authorization')?.match(/^Bearer ([0-9a-f]{64})$/)?.[1]
      if(!ticket)return new Response(null,{status:400})
      return room.fetch('https://interne/billet',{method:'POST',body:ticket})
    }
    if(req.method!=='POST' || u.pathname!==prefix+'valider') return new Response('Introuvable',{status:404})
    if(req.headers.get('Origin')!==home || !req.headers.get('Content-Type')?.startsWith('application/x-www-form-urlencoded') ||
       !req.body || Number(req.headers.get('Content-Length'))>100) return page('Demande refusée.',false,403)
    let body=''
    const decoder=new TextDecoder()
    for await (const part of req.body){
      if(part.length+body.length>100)return page('Code invalide.',false,400)
      body+=decoder.decode(part)
    }
    const code=new URLSearchParams(body).get('code') || ''
    if(!/^\d{10}$/.test(code))return page('Code invalide.',false,400)
    const token=(req.headers.get('Cookie')||'').match(/(?:^|;\s*)sb-access-token=([\w.-]+)/)?.[1]
    if(!token || token.length>8192)return page('Connecte-toi au site et réessaie.',false,401)
    let member
    try {
      const r=await fetch('https://xvbmbnlxbioymuvqcgoi.supabase.co/auth/v1/user',{
        headers:{apikey:env.SUPABASE_PUBLIC,Authorization:'Bearer '+token},redirect:'manual'})
      if(r.ok) member=await r.json()
    } catch {return page('Service de connexion indisponible.',false,503)}
    if(!member?.id || member.is_anonymous!==false || !member.email_confirmed_at || member.role!=='authenticated')
      return page('Session expirée ou adresse non confirmée. Reconnecte-toi au site.',false,401)
    const uid=hex(await crypto.subtle.digest('SHA-256',new TextEncoder().encode('medea:'+member.id)))
    const r=await room.fetch('https://interne/autoriser',{method:'POST',body:JSON.stringify({code,uid})})
    if(r.ok) return page('Accès autorisé. Le jeu se connecte au serveur.',true)
    return page('Code expiré ou inconnu. Relance la connexion dans le jeu.',false,r.status)
  }
}

function hex(buffer){
  return Array.from(new Uint8Array(buffer),n=>n.toString(16).padStart(2,'0')).join('')
}

// Aucun paquet de simulation n'emprunte Cloudflare. Un billet n'existe
// que tant que la connexion d'origine est ouverte et pour 30 s au maximum.
export class Arene {
  constructor(state,env){this.state=state;this.env=env}
  sockets(){return this.state.getWebSockets().filter(s=>s.readyState===1)}
  find(field,value){
    return this.sockets().find(s=>{
      const p=s.deserializeAttachment()
      return p[field]===value && p.expires>Date.now()
    })
  }
  async schedule(expires){
    const next=await this.state.storage.getAlarm()
    if(!next || next>expires+500)await this.state.storage.setAlarm(expires+500)
  }
  async fetch(req){
    if(req.method==='GET' && req.headers.get('Upgrade')==='websocket'){
      if(this.sockets().length>=70)return new Response('Complet',{status:429})
      const pair=new WebSocketPair(), socket=pair[1]
      const code=Array.from(crypto.getRandomValues(new Uint32Array(2)),n=>String(n%100000).padStart(5,'0')).join('')
      if(this.find('code',code))return new Response('Réessayer',{status:503})
      const expires=Date.now()+180000
      this.state.acceptWebSocket(socket)
      socket.serializeAttachment({code,expires})
      socket.send(JSON.stringify({code}))
      await this.schedule(expires)
      return new Response(null,{status:101,webSocket:pair[0]})
    }
    if(req.method!=='POST')return new Response(null,{status:403})
    if(new URL(req.url).pathname==='/billet'){
      const ticket=await req.text()
      const s=this.find('ticket',ticket)
      if(!s)return new Response(null,{status:410})
      const {uid}=s.deserializeAttachment()
      s.serializeAttachment({expires:0})
      s.close(1000,'Billet utilisé')
      return new Response(uid,{headers:{'Cache-Control':'no-store','Content-Type':'text/plain'}})
    }
    const {code,uid}=await req.json()
    const s=this.find('code',code)
    if(!s)return new Response(null,{status:410})
    const ticket=hex(crypto.getRandomValues(new Uint8Array(32))), expires=Date.now()+30000
    s.serializeAttachment({uid,ticket,expires})
    s.send(JSON.stringify({ticket,cert:this.env.GAME_CERT}))
    await this.schedule(expires)
    return new Response('OK')
  }
  async alarm(){
    let next=Infinity
    for(const s of this.sockets()){
      const {expires}=s.deserializeAttachment()
      if(expires<=Date.now())s.close(4001,'Code expiré')
      else next=Math.min(next,expires)
    }
    if(Number.isFinite(next))await this.state.storage.setAlarm(next+500)
  }
  webSocketMessage(ws){ws.close(4003,'Lecture seule')}
  webSocketClose(ws){if(ws.readyState!==3)ws.close(1000,'Fin')}
  webSocketError(ws){this.webSocketClose(ws)}
}
