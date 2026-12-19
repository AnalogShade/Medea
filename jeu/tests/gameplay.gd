extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const Supplies=Game.Supplies
const Link=Game.Link
const DT:=1.0/60
var failed:=0
var game:=Game.new()

func _initialize():call_deferred("run")

func check(ok:bool,what:String):
	print("OK " if ok else "ECHEC ",what)
	if not ok:failed+=1

func run():
	var config:=Game.Bindings.new()
	config.path="user://test-commandes-%d.cfg"%OS.get_process_id()
	var sprint:=KEY_ALT if OS.has_feature("macos") else KEY_CTRL
	check(config.bindings["Courir"]==sprint and config.assign("S’accroupir",sprint) and config.bindings["Courir"]==KEY_SHIFT,"Échange de touches")
	check(config.assign("Interagir / aider",-MOUSE_BUTTON_XBUTTON1),"Bouton latéral de souris")
	var restored:=Game.Bindings.new()
	restored.path=config.path
	restored.read()
	check(restored.bindings==config.bindings,"Préférences conservées")
	check(not restored.assign("Tirer",KEY_ESCAPE) and restored.reset() and restored.bindings==config.defaults,"Échap réservé et retour par défaut")
	var mac:=Game.Bindings.new(true)
	mac.path=config.path
	check(mac.bindings["Courir"]==KEY_ALT and mac.bindings["Tirer"]==-MOUSE_BUTTON_LEFT,"Course et tir sur Mac")
	mac.assign("Courir",KEY_F)
	var saved_mac:=Game.Bindings.new(true)
	saved_mac.path=config.path
	saved_mac.read()
	check(saved_mac.bindings["Courir"]==KEY_F and saved_mac.reset() and saved_mac.bindings["Courir"]==KEY_ALT,"Course personnalisée et réinitialisation sur Mac")
	check(Game.Bindings.new(false).bindings["Courir"]==KEY_CTRL,"Course hors Mac inchangée")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(config.path))
	root.add_child(game)
	game.set_physics_process(false)
	game.start(0,true)
	for id in [1,2,3]:game.add_player(id,false)
	var p:Soldier=game.players[1]
	var q:Soldier=game.players[2]
	var buddy:Soldier=game.players[3]
	await physics_frame
	for role in 4:
		p.role=role
		p.spawn()
		var cap:=p.capacity()
		check(p.ammo==cap and p.reserve==2*cap,"Dotation "+Soldier.AMMO_TYPES[Soldier.CALIBER[role]])
		p.ammo=1
		p.keys=1
		for i in 124:game.tick(p,DT)
		check(p.ammo==0 and p.reload_time==0 and p.reserve==2*cap,"Chargeur vide, tir maintenu sans recharge")
		p.reserve=3
		p.keys=9
		game.tick(p,DT)
		for i in 100:game.tick(p,DT)
		check(p.reload_time>0 and p.ammo==0 and p.reserve==3,"Tir bloqué pendant le changement")
		p.keys=0
		for i in 10:game.tick(p,DT)
		check(p.ammo==3 and p.reserve==0 and p.reload_time==0,"Dernier lot partiel")
		p.begin_reload()
		check(p.reload_time==0,"Aucune recharge gratuite")
	p.change_role(2)
	p.spawn()
	p.position=Vector3(4.8,-0.029,11.5)
	q.position=Vector3(4.8,-0.029,7.5)
	q.yaw=PI
	p.safe=0
	p.keys=Soldier.CROUCH|2|4
	game.tick(p,DT)
	await physics_frame
	check(p.crouched and p.hurt_shape.shape.height<1.3 and p.velocity.y<0.1 and p.eye().y<1.1,"Accroupissement et saut bloqué")
	game.fire(q)
	check(p.hp==175 and not game.ray(q.eye(),p.eye(),[],1).is_empty(),"Le couvert arrête les tirs")
	p.keys=0
	game.tick(p,DT)
	await physics_frame
	game.fire(q)
	check(not p.crouched and p.hp==135,"Tête exposée debout")
	var ceiling:=StaticBody3D.new()
	var cs:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(1,0.1,1)
	cs.shape=box
	ceiling.add_child(cs)
	ceiling.position=p.position+Vector3.UP*1.44
	p.set_low(true)
	game.add_child(ceiling)
	await physics_frame
	p.travel(DT)
	check(p.crouched,"Impossible de traverser un plafond bas")
	ceiling.queue_free()
	await physics_frame
	p.travel(DT)
	check(not p.crouched,"Relèvement automatique une fois dégagé")
	p.spawn()
	q.spawn()
	for i in Supplies.SPOTS.size():
		p.position=Supplies.SPOTS[i]+Vector3(-signf(Supplies.SPOTS[i].x)*1.5,0.01,0)
		check(game.supplies.nearest(p,true)==i,"Coffre accessible "+str(i))
	p.role=2
	p.reserve=0
	p.ammo=0
	var pos:=Supplies.SPOTS[0]+Vector3(1.6,0.01,0)
	p.position=pos
	p.role_set=true
	var codec:=Link.new()
	var packet:=PackedByteArray()
	packet.resize(Link.INPUT_SIZE)
	packet[0]=1
	packet[3]=64|Soldier.CROUCH
	packet[8]=1
	packet[9]=1
	packet[11]=Link.VERSION
	for i in 40:
		codec.receive_input(packet,game.players)
		game.tick(p,DT)
	check(p.role==2 and p.chest==0 and p.reserve==0,"Maintenir ouvre mais ne prend rien, rôle verrouillé")
	packet[9]=2
	codec.receive_input(packet,game.players)
	game.tick(p,DT)
	check(p.chest==-1 and p.reserve==5 and p.ammo==0 and game.supplies.delay(0,2)>0,"Deuxième pression, lot de précision, chargeur vide")
	q.change_role(2)
	q.reserve=0
	q.position=pos
	game.supplies.interact(q)
	game.supplies.interact(q)
	check(q.reserve==0 and q.chest==-1,"Deux joueurs ne prennent pas le même lot")
	q.change_role(0)
	q.reserve=58
	game.supplies.interact(q)
	game.supplies.interact(q)
	check(q.reserve==60 and q.last_gain==2,"Autre calibre indépendant et réserve plafonnée")
	p.keys=0
	packet[10]=1
	for i in 115:
		codec.receive_input(packet,game.players)
		game.tick(p,DT)
	check(p.ammo==5 and p.reserve==0 and p.chest<0,"Rechargement synchronisé sur pression distincte")
	game.supplies.interact(p)
	var client:=Game.new()
	root.add_child(client)
	client.set_physics_process(false)
	client.start(2,true)
	var data:=codec.state(game)
	codec.receive_state(data,client)
	var remote:Soldier=client.players[1]
	check(remote.crouched and remote.ammo==5 and remote.reserve==0 and remote.chest==0 and client.supplies.delay(0,2)>0,"Instantané reçu, posture, coffre et stocks")
	data[Link.HEADER+24]=255
	codec.receive_state(data,client)
	check(remote.reserve==0,"État invalide ignoré")
	client.queue_free()
	p.position=Vector3(0,0,14)
	game.tick(p,DT)
	game.supplies.interact(p)
	check(p.chest<0 and p.reserve==0,"Fermeture à distance")
	game.supplies.advance(Supplies.WAIT)
	check(game.supplies.delay(0,2)==0,"Retour du lot après délai")
	p.position=pos
	buddy.position=pos
	buddy.hp=0
	buddy.down=9
	p.keys=64|Soldier.INTERACT
	game.tick(p,DT)
	check(p.aid>0 and p.chest<0,"Priorité à la réanimation")
	buddy.hp=55
	p.bot=true
	p.ammo=0
	for i in 3:
		game.brain(p)
		game.tick(p,DT)
	check(p.reload_time>0 and p.reserve==5,"Robot à sec, ouverture, prise et rechargement")
	game.new_round()
	check(p.ammo==5 and p.reserve==10 and game.supplies.delay(0,2)==0 and not p.crouched,"Nouvelle manche")
	game.leave()
	print("GAMEPLAY erreurs ",failed)
	quit(failed)
