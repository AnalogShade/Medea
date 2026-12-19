extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const Teams=Game.Teams
const Tactics=Game.Tactics
const DT:=1.0/60
var game:=Game.new()
var failures:=0
var ok_count:=0

func _initialize():call_deferred("run")

func check(ok:bool,what:String):
	if ok:ok_count+=1
	else:
		push_error("ÉCHEC "+what)
		failures+=1

func check_teams(humans:int):
	var a:=Teams.humans(game,0)
	var b:=Teams.humans(game,1)
	check(absi(a-b)<=1 and a+b==humans,"Nombre d'humains")
	for team in 2:
		var lanes:={}
		var roles:=[0,0,0,0]
		for p in game.players.values():
			if p.team!=team:continue
			lanes[p.spawn_lane]=true
			roles[p.role]+=1
		check(lanes.size()==15 and roles.reduce(func(total,value):return total+value,0)==15,"Places et départs uniques")
		for r in 4:
			if roles[r]>4:check(Teams.humans(game,team,r)==roles[r],"Priorité aux rôles sous-représentés")

func run():
	root.add_child(game)
	game.set_physics_process(false)
	var t:=game.tactics
	for r in 4:
		game.chosen=r
		game.start(1,false)
		for team in 2:
			var roles:={}
			for p in game.players.values():
				if p.team==team:roles[p.role]=true
			check(roles.size()==3 and game.players[1].role==r,"Trio complet")
		game.leave()
		await physics_frame
	var seats:=[]
	for i in 30:
		var role:=0 if i<16 else i%4
		var id:=Teams.enter(game,role)
		seats.append(id)
		check(not game.players[id].bot and game.players[id].role==role,"Place humaine")
		check_teams(seats.size())
	for p in game.players.values():p.position=Vector3(15,0,15)
	var majority:=[]
	for p in game.players.values():
		if p.team==0 and majority.size()<3:majority.append(p)
		if p.team==1:p.position=Vector3(18,0,0)
	for p in game.players.values():
		if p.team==1:
			p.position=game.POINT
			break
	majority[0].position=game.POINT
	majority[1].position=game.POINT
	game.control_point(1)
	check(game.held==2 and game.score[0]==0,"Deux contre un reste contesté")
	majority[2].position=game.POINT
	game.control_point(1)
	check(game.contested and game.held==0 and game.score[0]==1.35,"Trois contre un, progression lente")
	var first=game.players[seats[0]]
	var side:int=first.end_of_field()
	game.new_round()
	check(first.end_of_field()!=side,"Inversion des départs")
	game.score[1]=37.0
	while seats.size()>1:
		var id=seats.pop_at(1 if seats.size()>2 else 0)
		Teams.depart(game,id,seats)
		check_teams(seats.size())
		check(game.score[1]==37,"Continuité")
	game.leave()
	await physics_frame
	game.chosen=0
	game.start(1,false)
	for p in game.players.values():
		p.bot=false
		p.position=Vector3(18,0,16)
		p.safe=0
	var doc:Soldier=game.players[1]
	var foe:Soldier=game.players[2]
	foe.change_role(1)
	var ally:Soldier=game.players[3]
	var guard:Soldier=game.players[5]
	doc.position=Vector3(0,0,19)
	ally.position=Vector3(0,0,16.5)
	foe.position=Vector3(0,0,11)
	guard.position=Vector3(2,0,18)
	doc.yaw=0
	await physics_frame
	var codec:=Game.Link.new()
	var input:=PackedByteArray()
	input.resize(codec.INPUT_SIZE)
	input[0]=doc.slot
	input[11]=codec.VERSION
	input[12]=1
	input[3]=16 # Touche maintenue, sans tirer ni utiliser la lunette.
	input.encode_s16(4,15708)
	ally.hp=20
	var initial_position:=doc.position
	codec.receive_input(input,game.players)
	game.tick(doc,DT)
	check(doc.seeking_heal and doc.cooldown==0,"Maintien avant de pointer un blessé")
	input.encode_s16(4,0)
	codec.receive_input(input,game.players)
	check(not doc.keys&16 and doc.keys&Soldier.CHANNEL,"Maintien réseau sans deuxième pression")
	game.tick(doc,DT)
	check(doc.healing==ally.slot and not doc.seeking_heal,"Accrochage du blessé après la pression")
	input[3]=0
	codec.receive_input(input,game.players)
	game.tick(doc,DT)
	check(doc.healing==0 and t.healers.is_empty(),"Relâchement réseau")
	doc.position=initial_position
	doc.velocity=Vector3.ZERO
	doc.ability_seq=0
	doc.cooldown=0
	ally.hp=ally.max_hp()
	doc.keys=16|Soldier.CHANNEL
	t.ability(doc,DT)
	check(doc.cooldown==0,"Aucun soin gaspillé")
	doc.keys=0
	t.ability(doc,DT)
	ally.hp=20
	doc.keys=Soldier.CHANNEL
	t.ability(doc,DT)
	check(not doc.seeking_heal and doc.action==0,"Relâcher annule la recherche de cible")
	doc.keys=16|Soldier.CHANNEL|1
	t.ability(doc,DT)
	check(doc.action==0 and doc.cooldown==0,"Tirer empêche le soin")
	doc.bot=true
	game.brain(doc)
	check(doc.keys&16 and doc.hp==125,"Médecin en pleine santé soigne un allié")
	doc.bot=false
	doc.yaw=0
	for i in 120:
		t.ability(doc,DT)
		doc.keys=Soldier.CHANNEL
		if i==2:
			guard.role=0
			guard.bot=true
			guard.keys=16|Soldier.CHANNEL
			t.ability(guard,DT)
			check(guard.action==0,"Pas de cumul")
			guard.role=1
			guard.bot=false
	check(ally.hp==80 and doc.restored==60 and doc.action==0,"Soin ciblé sur 2 s")
	doc.cooldown=0
	doc.keys=16|Soldier.CHANNEL
	t.ability(doc,DT)
	doc.keys=0
	t.ability(doc,DT)
	check(doc.cooldown>0 and doc.action==0 and t.healers.is_empty(),"Interruption du soin")
	ally.position=Vector3(5,0,17)
	guard.position=Vector3(0,0,17)
	guard.yaw=0
	guard.keys=16
	t.ability(guard,DT)
	var from:=Vector3(0,1.5,14)
	check(t.intercept(foe,from,guard.eye()) and guard.shield==228 and guard.blocked==22,"Interception de face")
	check(not t.intercept(foe,Vector3(2,1.5,17),guard.eye()),"Flanc vulnérable")
	check(t.intercept(doc,doc.eye(),from) and guard.blocked==22,"Interception alliée sans points")
	for i in 11:t.intercept(foe,from,guard.eye())
	check(guard.action==0 and guard.shield==0 and guard.blocked==250,"Rupture et plafond du bouclier")
	var frag:=Tactics.Device.new()
	frag.kind=1
	frag.owner=foe.slot
	frag.team=foe.team
	frag.pos=guard.position+Vector3.UP*0.25
	t.explode(frag)
	check(guard.hp==258 and guard.armor==12 and doc.hp==90 and foe.hp==300,"Explosion et atténuation")
	guard.cooldown=0
	guard.keys=16
	game.tick(guard,DT)
	guard.keys=Soldier.SECONDARY
	game.tick(guard,DT)
	check(guard.shield==250 and guard.secondary_cd==0 and t.devices.is_empty(),"Aucun lancer sous le bouclier")
	frag.pos=guard.position+Vector3(0,0.5,-2)
	t.explode(frag)
	check(guard.hp==258 and guard.armor==12 and guard.shield==215,"Explosion devant le bouclier")
	guard.keys=16
	game.tick(guard,DT)
	guard.keys=Soldier.SECONDARY
	game.tick(guard,DT)
	check(guard.action==0 and guard.secondary_cd==25 and t.devices[guard.slot].kind==Tactics.FRAG,"Grenade de Rempart après rangement")
	t.devices.erase(guard.slot)
	guard.position=Vector3(6,0,17)
	foe.position=Vector3(0,0,15.6)
	doc.role=2
	doc.refill()
	doc.keys=32
	doc.pitch=-0.08
	await physics_frame
	for i in 48:t.observe(doc,DT)
	check(doc.spotted==1 and doc.mark_time==3,"Marquage à la lunette")
	var saved:=doc.mark_pos
	foe.position.x+=1.2
	check(saved==doc.mark_pos,"Repère fixe")
	var fog:=Tactics.Device.new()
	fog.owner=ally.slot
	fog.team=0
	fog.pos=Vector3(0,0,17)
	fog.kind=0
	fog.deployed=true
	fog.time=5
	t.devices[fog.owner]=fog
	check(not t.sees(doc.eye(),foe.eye()),"Fumée opaque")
	var radar:=Tactics.Device.new()
	radar.kind=2
	radar.owner=doc.slot
	radar.team=0
	radar.pos=doc.eye()
	radar.deployed=true
	radar.time=6
	t.devices[doc.slot]=radar
	foe.is_moving=true
	t.scan(radar,0.3)
	check(radar.alert==0,"Capteur occulté")
	t.devices.erase(ally.slot)
	t.scan(radar,0.3)
	check(radar.alert>0,"Mouvement détecté")
	var allies:=codec.effects(game,0)
	var opponents:=codec.effects(game,1)
	check(allies.size()==opponents.size()+codec.MARK_SIZE and opponents[7]==0,"Aucune information tactique adverse")
	var client:=Game.new()
	root.add_child(client)
	client.set_physics_process(false)
	client.start(1,true)
	codec.receive_state(codec.state(game),client)
	codec.read_effects(allies,client)
	codec.read_board(codec.board(game),client)
	check(client.players[1].restored==60 and client.players[1].mark_time>0 and client.tactics.devices[1].alert>0,"Bilan et repères synchronisés")
	client.leave()
	client.queue_free()
	check(t.intercept(foe,foe.eye(),doc.eye()) and t.devices.is_empty(),"Détecteur destructible")
	var packet:=PackedByteArray()
	packet.resize(codec.INPUT_SIZE)
	packet[0]=1
	packet[8]=2
	packet[11]=codec.VERSION
	packet[13]=1
	codec.receive_input(packet,game.players)
	game.tick(doc,DT)
	check(doc.secondary_cd==22 and doc.cloak==5 and t.devices.is_empty(),"Camouflage synchronisé")
	codec.receive_input(packet,game.players)
	check(not doc.keys&Soldier.SECONDARY,"Pas de double activation")
	doc.spawn()
	check(doc.secondary_cd>0 and doc.cooldown>0,"Délais préservés à la réapparition")
	game.new_round()
	check(t.devices.is_empty() and doc.secondary_cd==0,"Réinitialisation")
	game.leave()
	await physics_frame
	game.chosen=0
	game.start(1,false,1)
	doc=game.players[1]
	doc.hp=40
	doc.keys=16|Soldier.CHANNEL
	for i in 120:
		t.ability(doc,DT)
		doc.keys=Soldier.CHANNEL
	check(doc.hp==70 and doc.restored==0,"Auto-soin en duel")
	game.leave()
	print("TACTIQUE ",ok_count," contrôles, ",failures," erreurs")
	quit(failures)
