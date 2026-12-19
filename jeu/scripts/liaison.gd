extends RefCounted

const Soldier=preload("res://scripts/soldat.gd")
const Supplies=preload("res://scripts/ravitaillement.gd")
const Tactics=preload("res://scripts/tactique.gd")
const VERSION:=6
# Neuf bits pour les PV, les autres pour le rôle. Conserver les 38 octets
# par joueur permet de rester à 1 170 octets par état complet à 30 joueurs.
const HP_BITS:=9
const HP_MASK:=(1<<HP_BITS)-1
const INPUT_SIZE:=15
const EFFECTS:=240
const BOARD:=241
const DEVICE_SIZE:=10
const MARK_SIZE:=8
const STATS_SIZE:=13
const BREAKS:=8+Supplies.STOCKS
const HEADER:=BREAKS+4
const PLAYER_SIZE:=38

# Un billet temporaire est fourni par le site sur WSS. Les entrées et les
# instantanés passent ensuite directement entre le jeu et le serveur ENet.
const ENDPOINT:="wss://louisconumerique.ca/medea/v2"
const PAGE:="https://louisconumerique.ca/medea/"
const SERVER:="jeu.louisconumerique.ca"
const PORT:=27620
var socket:WebSocketPeer
var udp:ENetConnection
var remote:ENetPacketPeer
var pending_bits:=0
var ability_seq:=0
var secondary_seq:=0
var melee_seq:=0
var use_seq:=0
var reload_seq:=0
var code:=""
var ticket:=""
var since:=0.0
var first:=true
var armed:=false
var local_test:=false
var ping:=0

func connect_game(url:=ENDPOINT):
	local_test=OS.has_feature("editor") and url.begins_with("ws://127.0.0.1:")
	socket=WebSocketPeer.new()
	socket.heartbeat_interval=10
	return socket.connect_to_url(url)

func disconnect_game():
	if socket:socket.close()
	if udp:
		if remote and remote.get_state()==ENetPacketPeer.STATE_CONNECTED:
			remote.peer_disconnect_now()
		udp.destroy()
		udp=null
	ticket=""

func enter(cert:String)->bool:
	var public_cert:=X509Certificate.new()
	if public_cert.load_from_string(cert)!=OK:return false
	udp=ENetConnection.new()
	if udp.create_host(1,2)!=OK:
		udp=null
		return false
	if udp.dtls_client_setup(SERVER,TLSOptions.client(public_cert))!=OK:return false
	remote=udp.connect_to_host("127.0.0.1" if local_test else SERVER,PORT,2)
	return remote!=null

func poll(game,dt:float):
	since+=dt
	if socket:
		socket.poll()
		while socket.get_available_packet_count()>0:
			var msg=JSON.parse_string(socket.get_packet().get_string_from_utf8())
			if not msg is Dictionary:continue
			if msg.has("code"):
				code=msg.code
				since=0
				if game.graphics:OS.shell_open(PAGE)
				elif local_test:print("LOCAL_PAIR ",code)
			elif msg.has("ticket") and not udp:
				ticket=msg.ticket
				code=""
				since=0
				if not enter(msg.cert):
					game.leave("Serveur de jeu indisponible.")
					return
		if socket.get_ready_state()==WebSocketPeer.STATE_CLOSED:
			socket=null
			if not udp:
				game.leave("Connexion au site interrompue. Réessaie.")
				return
	if not armed and since>(180.0 if code else 18.0):
		game.leave("Délai dépassé. Relance la connexion.")
		return
	if not udp:return
	for n in 96:
		var event:=udp.service(0)
		match event[0]:
			ENetConnection.EVENT_NONE:break
			ENetConnection.EVENT_ERROR,ENetConnection.EVENT_DISCONNECT:
				game.leave("Connexion au serveur interrompue.")
				return
			ENetConnection.EVENT_CONNECT:
				remote.set_timeout(16,4000,11000)
				var entry:=ticket.to_ascii_buffer()
				entry.append(game.chosen)
				remote.send(0,entry,ENetPacketPeer.FLAG_RELIABLE)
				ticket=""
			ENetConnection.EVENT_RECEIVE:
				var b:=remote.get_packet()
				if event[3]==0:
					if b.size()!=1 or b[0]<1 or b[0]>30 or armed:
						var why:={31:"Les 30 places sont occupées.",32:"Ce membre est déjà en jeu."}
						game.leave(why.get(b[0] if b.size() else 0,"Accès refusé. Relance la connexion."))
						return
					armed=true
					if socket:socket.close()
					socket=null
					game.start(int(b[0]),true)
				elif armed and not b.is_empty():
					match b[0]:
						EFFECTS:read_effects(b,game)
						BOARD:read_board(b,game)
						VERSION:receive_state(b,game)
	if armed:
		ping=roundi(remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func send_input(p):
	var b:=PackedByteArray()
	b.resize(INPUT_SIZE)
	b[0]=p.slot
	b.encode_s8(1,roundi(p.move.x*100))
	b.encode_s8(2,roundi(p.move.y*100))
	var keys:int=p.keys|pending_bits
	b[3]=(keys&239)|(16 if keys&Soldier.CHANNEL else 0)
	if keys&16:ability_seq=(ability_seq+1)%256
	if keys&Soldier.SECONDARY:secondary_seq=(secondary_seq+1)%256
	if keys&Soldier.MELEE:melee_seq=(melee_seq+1)%256
	b[12]=ability_seq
	b[13]=secondary_seq
	b[14]=melee_seq
	b.encode_s16(4,roundi(wrapf(p.yaw,-PI,PI)*10000))
	b.encode_s16(6,roundi(p.pitch*10000))
	b[8]=p.role
	# Les compteurs répétés permettent de récupérer une pression perdue
	# sans transformer une touche maintenue en deux interactions.
	if keys&Soldier.INTERACT:use_seq=(use_seq+1)%256
	if keys&8:reload_seq=(reload_seq+1)%256
	b[9]=use_seq
	b[10]=reload_seq
	b[11]=VERSION
	pending_bits=0
	remote.send(1,b,0)
	udp.flush()

func receive_input(b:PackedByteArray,players:Dictionary):
	if b.size()!=INPUT_SIZE or b[11]!=VERSION or b[0]<1 or not players.has(b[0]):return
	var p=players[b[0]]
	if p.bot:return
	p.move=Vector2(b.decode_s8(1),b.decode_s8(2)).limit_length(100)/100.0
	p.keys=(b[3]&~24)|(p.keys&(28|Soldier.INTERACT|Soldier.SECONDARY|Soldier.MELEE))
	if b[3]&16:p.keys|=Soldier.CHANNEL
	if p.ability_seq!=b[12]:
		p.keys|=16
		p.ability_seq=b[12]
	if p.secondary_seq!=b[13]:
		p.keys|=Soldier.SECONDARY
		p.secondary_seq=b[13]
	if p.melee_seq!=b[14]:
		p.keys|=Soldier.MELEE
		p.melee_seq=b[14]
	if p.use_seq!=b[9]:
		p.keys|=Soldier.INTERACT
		p.use_seq=b[9]
	if p.reload_seq!=b[10]:
		p.keys|=8
		p.reload_seq=b[10]
	p.yaw=b.decode_s16(4)/10000.0
	p.pitch=clampf(b.decode_s16(6)/10000.0,-1.48,1.48)
	if not p.role_set and b[8]<Soldier.ROLES.size():
		p.change_role(b[8])
		p.role_set=true
	p.since_input=0

func state(game)->PackedByteArray:
	var b:=PackedByteArray()
	b.resize(HEADER+PLAYER_SIZE*game.players.size())
	b[0]=VERSION
	b[1]=game.players.size()
	b[2]=int(game.score[0])
	b[3]=int(game.score[1])
	b[4]=game.winner+1
	b[5]=(game.held+1)|(4 if game.contested else 0)
	b[6]=ceili(game.restart)
	b[7]=game.round_no
	for k in Supplies.STOCKS:b[8+k]=ceili(game.supplies.delays[k]*10)
	b.encode_u32(BREAKS,game.breakables.broken)
	var i:=HEADER
	for id in game.players:
		var p=game.players[id]
		b[i]=id
		b.encode_u16(i+1,(p.role<<HP_BITS)|p.hp)
		b[i+3]=p.ammo
		for j in 3:b.encode_s16(i+4+j*2,roundi(p.position[j]*100))
		b.encode_s16(i+10,roundi(wrapf(p.yaw,-PI,PI)*10000))
		b.encode_s16(i+12,roundi(p.pitch*10000))
		b[i+14]=roundi(p.down*10)
		b[i+15]=ceili(p.reload_time*10)
		b[i+16]=roundi(p.cooldown*10)
		b[i+17]=ceili(p.action*10)
		b[i+18]=roundi(p.aid*10)
		b[i+19]=p.shots%256
		b[i+20]=p.hits%256
		b[i+21]=p.kills%256
		b[i+22]=int(p.is_moving)+2*int(p.bot)+4*int(p.revived)+8*p.team+16*int(p.crouched)+32*p.stride
		b[i+23]=roundi(p.safe*10)
		b[i+24]=p.reserve
		b[i+25]=p.chest+1
		b[i+26]=p.pickups
		b[i+27]=p.last_gain
		b[i+28]=1 if p.is_on_floor() else (3 if p.velocity.y>5.0 else 2)
		b[i+29]=p.surface_hit
		b.encode_u16(i+30,p.impact_cm)
		b[i+32]=ceili(p.secondary_cd*10)
		# Les trois octets d'équipement dépendent du rôle.
		match p.role:
			0:
				b[i+33]=roundi(p.dash*100)
				b[i+34]=p.healing
				b[i+35]=roundi(atan2(p.dash_dir.x,p.dash_dir.z)*256/TAU)&255
			1:
				b[i+33]=p.shield
				b[i+34]=p.armor
			2:
				b[i+33]=ceili(p.cloak*10)
				b[i+34]=ceili(p.reveal*10)
				b[i+35]=ceili(p.mark_cd*10)
			Soldier.TRAVERSE:
				b[i+33]=ceili(p.quiet*10)
				b[i+34]=roundi(p.vault*100)
				b[i+35]=p.ambush if p.vault<=0 else (roundi(atan2(p.vault_dir.x,p.vault_dir.z)*256/TAU)&255)
		b[i+36]=roundi(p.swing*100)
		b.encode_s8(i+37,roundi(p.swing_pitch*80))
		i+=PLAYER_SIZE
	return b

func receive_state(b:PackedByteArray,game):
	if b.size()<HEADER+PLAYER_SIZE or b[0]!=VERSION or b[1]>30 or b.size()!=HEADER+b[1]*PLAYER_SIZE:return
	var known:={}
	for i in range(HEADER,b.size(),PLAYER_SIZE):
		var id:=int(b[i])
		var packed_role:=b.decode_u16(i+1)
		var role:=packed_role>>HP_BITS
		if id<1 or id>30 or known.has(id) or role>=Soldier.ROLES.size():return
		if (packed_role&HP_MASK)>Soldier.MAX_HP[role]:return
		if role==0 and (b[i+33]>roundi(Soldier.DASH_TIME*100) or b[i+34]>30):return
		if role==1 and (b[i+33]>250 or b[i+34]>Soldier.ARMOR_MAX):return
		if role==2 and (b[i+33]>roundi(Soldier.CLOAK_TIME*10) or b[i+34]>roundi(Soldier.REVEAL_TIME*10)):return
		var capacity:int=Soldier.CAPACITY[role]
		if b[i+3]>capacity or b[i+24]>capacity*2 or b[i+25]>Supplies.SPOTS.size():return
		var limit:=Soldier.SWING
		if role==Soldier.TRAVERSE:
			if b[i+33]>roundi(Soldier.SILENCE*10) or b[i+34]>roundi(Soldier.VAULT_TIME*100):return
			if not b[i+34] and b[i+35]:
				if b[i+35]>30 or b[i+35]==id or not b[i+36]:return
				limit+=Soldier.AMBUSH_TIME-Soldier.CONTACT
		if b[i+36]>roundi(limit*100):return
		known[id]=true
	if not known.has(game.me):return
	var broken:=b.decode_u32(BREAKS)
	if broken>>game.breakables.obstacles.size():return
	for k in Supplies.STOCKS:game.supplies.delays[k]=b[8+k]*0.1
	game.score=[float(b[2]),float(b[3])]
	game.held=(int(b[5])&3)-1
	game.contested=bool(b[5]&4)
	game.winner=int(b[4])-1
	game.restart=float(b[6])
	var reset:bool=game.round_no!=b[7]
	if reset:
		game.tactics.reset()
		if game.fx:game.fx.reset()
		if game.sounds:game.sounds.reset()
	game.breakables.apply(broken,not first and not reset)
	game.round_no=b[7]
	for id in game.players.keys():
		if not known.has(id):game.drop_player(id)
	for i in range(HEADER,b.size(),PLAYER_SIZE):
		var id:=int(b[i])
		var fresh:bool=not game.players.has(id)
		if fresh:game.add_player(id,bool(b[i+22]&2))
		var p=game.players[id]
		var packed_role:=b.decode_u16(i+1)
		var hp:=packed_role&HP_MASK
		if id==game.me:
			if p.hp>hp:game.red=0.45
			if p.hits!=b[i+20]:game.hit=0.18
		else:
			p.yaw=b.decode_s16(i+10)/10000.0
			p.pitch=b.decode_s16(i+12)/10000.0
		p.target=Vector3(b.decode_s16(i+4),b.decode_s16(i+6),b.decode_s16(i+8))/100.0
		if fresh or first or reset or p.position.distance_to(p.target)>3:
			p.position=p.target
			p.velocity=Vector3.ZERO
		elif id==game.me and p.position.distance_to(p.target)>0.65:
			p.position=p.position.lerp(p.target,0.28)
		var side:=(b[i+22]>>3)&1
		if id==game.me and p.team!=side:
			game.tactics.reset()
			if not first:game.transfer_time=3.0
		if id==game.me and (first or reset or p.team!=side or (p.hp==0 and hp>0 and not (b[i+22]&4))):
			game.yaw=b.decode_s16(i+10)/10000.0
			game.pitch=0
		if p.team!=side or reset:
			p.mark_time=0
			p.assists=0
			p.spotted=0
			p.restored=0
			p.blocked=0
			p.dealt=0
			p.saves=0
			p.on_point=0
		p.team=side
		p.role=packed_role>>HP_BITS
		p.hp=hp
		p.ammo=b[i+3]
		p.reserve=b[i+24]
		p.chest=int(b[i+25])-1
		p.pickups=b[i+26]
		p.last_gain=b[i+27]
		p.stride=(b[i+22]>>5)&3
		p.set_low(bool(b[i+22]&16))
		p.down=b[i+14]*0.1
		p.reload_time=b[i+15]*0.1
		p.cooldown=b[i+16]*0.1
		p.action=b[i+17]*0.1
		p.aid=b[i+18]*0.1
		p.remote_floor=b[i+28]
		p.secondary_cd=b[i+32]*0.1
		p.shield=b[i+33] if p.role==1 else 0
		p.armor=b[i+34] if p.role==1 else 0
		p.healing=b[i+34] if p.role==0 else 0
		p.dash=b[i+33]*0.01 if p.role==0 else 0.0
		if p.dash>0:p.dash_dir=Vector3.BACK.rotated(Vector3.UP,b[i+35]*TAU/256)
		p.cloak=b[i+33]*0.1 if p.role==2 else 0.0
		p.reveal=b[i+34]*0.1 if p.role==2 else 0.0
		p.mark_cd=b[i+35]*0.1 if p.role==2 else 0.0
		p.quiet=b[i+33]*0.1 if p.role==Soldier.TRAVERSE else 0.0
		p.vault=b[i+34]*0.01 if p.role==Soldier.TRAVERSE else 0.0
		p.ambush=int(b[i+35]) if p.role==Soldier.TRAVERSE and p.vault<=0 else 0
		if p.vault>0:
			p.vault_dir=Vector3.BACK.rotated(Vector3.UP,b[i+35]*TAU/256)
			p.velocity.y=8.35-20*(Soldier.VAULT_TIME-p.vault)
		p.swing=b[i+36]*0.01
		p.swing_pitch=b.decode_s8(i+37)/80.0
		if p.shots!=b[i+19] and not first and not fresh and not reset:
			game.effect(p)
			if game.sounds and b[i+29] in [1,2]:
				var origin:Vector3=p.target+Vector3.UP*p.eye_height()
				var direction:Vector3=-Basis.from_euler(Vector3(b.decode_s16(i+12),b.decode_s16(i+10),0)/10000.0).z
				game.sounds.scenery(origin+direction*(b.decode_u16(i+30)*0.01),b[i+29]==2)
		p.shots=b[i+19]
		p.hits=b[i+20]
		p.kills=b[i+21]
		p.is_moving=bool(b[i+22]&1)
		p.bot=bool(b[i+22]&2)
		p.revived=bool(b[i+22]&4)
		p.safe=b[i+23]*0.1
	first=false

# Séparer les effets et les statistiques pour garder les trames sous 1 200 octets.
func effects(game,team:int)->PackedByteArray:
	var b:=PackedByteArray([EFFECTS,game.round_no,team,game.tactics.devices.size()])
	for d:Tactics.Device in game.tactics.devices.values():
		var i:=b.size()
		b.resize(i+DEVICE_SIZE)
		b[i]=d.owner
		b[i+1]=d.kind+4*d.team+8*int(d.deployed)
		b[i+2]=maxi(0,ceili(d.time*10))
		b[i+3]=ceili(d.alert*10) if d.team==team else 0
		for j in 3:b.encode_s16(i+4+j*2,clampi(roundi(d.pos[j]*100),-32768,32767))
	for p:Soldier in game.players.values():
		if p.team!=team or p.mark_time<=0:continue
		var i:=b.size()
		b.resize(i+MARK_SIZE)
		b[i]=p.slot
		b[i+1]=ceili(p.mark_time*10)
		for j in 3:b.encode_s16(i+2+j*2,roundi(p.mark_pos[j]*100))
	return b

func read_effects(b:PackedByteArray,game):
	if b.size()<4 or b[1]!=game.round_no or not game.players.has(game.me) or b[2]!=game.players[game.me].team:return
	var end:=4+int(b[3])*DEVICE_SIZE
	if b.size()<end or (b.size()-end)%MARK_SIZE!=0:return
	var devices:={}
	for i in range(4,end,DEVICE_SIZE):
		if (b[i+1]&3)>2 or not game.players.has(int(b[i])):return
		var d:=Tactics.Device.new()
		d.owner=b[i]
		d.kind=b[i+1]&3
		d.team=(b[i+1]>>2)&1
		d.deployed=bool(b[i+1]&8)
		d.time=b[i+2]*0.1
		d.alert=b[i+3]*0.1
		d.pos=Vector3(b.decode_s16(i+4),b.decode_s16(i+6),b.decode_s16(i+8))*0.01
		devices[d.owner]=d
	game.tactics.devices=devices
	for p:Soldier in game.players.values():p.mark_time=0
	for i in range(end,b.size(),MARK_SIZE):
		var p:Soldier=game.players.get(int(b[i]))
		if not p or p.team!=b[2]:continue
		p.mark_time=b[i+1]*0.1
		p.mark_pos=Vector3(b.decode_s16(i+2),b.decode_s16(i+4),b.decode_s16(i+6))*0.01

func board(game)->PackedByteArray:
	var b:=PackedByteArray([BOARD,game.round_no])
	for p:Soldier in game.players.values():
		var i:=b.size()
		b.resize(i+STATS_SIZE)
		b[i]=p.slot
		b[i+1]=mini(p.assists,255)
		b[i+2]=mini(p.saves,255)
		b.encode_u16(i+3,mini(p.dealt,65535))
		b.encode_u16(i+5,mini(p.restored,65535))
		b.encode_u16(i+7,mini(p.blocked,65535))
		b.encode_u16(i+9,mini(p.spotted,65535))
		b.encode_u16(i+11,mini(floori(p.on_point),65535))
	return b

func read_board(b:PackedByteArray,game):
	if b.size()<2 or b[1]!=game.round_no or (b.size()-2)%STATS_SIZE!=0:return
	for i in range(2,b.size(),STATS_SIZE):
		var p:Soldier=game.players.get(int(b[i]))
		if not p:continue
		p.assists=b[i+1]
		p.saves=b[i+2]
		p.dealt=b.decode_u16(i+3)
		p.restored=b.decode_u16(i+5)
		p.blocked=b.decode_u16(i+7)
		p.spotted=b.decode_u16(i+9)
		p.on_point=b.decode_u16(i+11)
