extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const Link=Game.Link
const DT:=1.0/60
const FRONT:=Vector3(1.45,5.77,5.32)
var game:=Game.new()
var failures:=0
var checks:=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		push_error(label)
		failures+=1

func bindings():
	var cfg:=Game.Bindings.new()
	cfg.path="user://test-melee-%d.cfg"%OS.get_process_id()
	check(cfg.bindings["Corps à corps"]==KEY_V,"V par défaut")
	cfg.bindings.erase("Corps à corps")
	cfg.bindings.erase("Capacité secondaire")
	cfg.bindings["Grenade"]=KEY_V
	cfg.save()
	var old:=Game.Bindings.new()
	old.path=cfg.path
	old.read()
	check(old.bindings["Capacité secondaire"]==KEY_V and old.bindings["Corps à corps"]!=KEY_V,"Migration sans conflit")
	for button in [MOUSE_BUTTON_XBUTTON1,MOUSE_BUTTON_XBUTTON2]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.pressed=true
		check(old.assign("Corps à corps",old.event_code(e)),"Bouton latéral")
		var restored:=Game.Bindings.new()
		restored.path=old.path
		restored.read()
		check(restored.bindings["Corps à corps"]==-button,"Bouton conservé")
		e.pressed=false
		check(restored.event_code(e)==0,"Pas de seconde attaque au relâchement")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg.path))

func face_rail(p:Soldier):
	p.spawn()
	p.position=FRONT
	p.pitch=-0.76
	p.yaw=PI

func across(x:float)->Dictionary:
	return game.ray(Vector3(x,6.67,5.45),Vector3(x,6.67,6.6),[],1)

func grenades(p:Soldier,client:Game,codec:Link):
	var t:=game.tactics
	var rails:=game.breakables
	for role in [Game.Tactics.SMOKE,Game.Tactics.SENSOR,Game.Tactics.FRAG]:
		p.role=role
		game.new_round()
		p.position=Vector3(0.72,5.77,1.6)
		p.yaw=PI
		p.pitch=-0.8
		p.keys=Soldier.SECONDARY
		game.tick(p,DT)
		if role!=Game.Tactics.FRAG:
			check(t.devices.is_empty() and rails.broken==0,"Aucun projectile pour "+game.ROLES[role])
			continue
		var grenade:Game.Tactics.Device=t.devices[p.slot]
		for frame in 120:
			if grenade.deployed:break
			t.advance(DT)
		check(grenade.deployed,"Activation de la grenade "+str(role))
		check(rails.broken&3==3 and not rails.broken&(1<<19),"Plusieurs sections proches et rampe éloignée intacte")
		codec.receive_state(codec.state(game),client)
		check(client.breakables.broken==rails.broken,"Brèches de grenade synchronisées")
	game.new_round()
	var frag:=Game.Tactics.Device.new()
	frag.kind=Game.Tactics.FRAG
	frag.owner=p.slot
	frag.team=p.team
	frag.pos=Vector3(0,5.84,1.6)
	t.explode(frag)
	check(rails.broken==0,"Hors des quatre mètres")
	frag.pos=Vector3(0,5.84,2.4)
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(8,2.6,0.25)
	shape.shape=box
	wall.add_child(shape)
	wall.position=Vector3(0,6.4,4.2)
	game.add_child(wall)
	await physics_frame
	t.explode(frag)
	check(rails.broken==0,"Mur interposé")
	wall.free()
	await physics_frame
	for id in [2,3]:
		var sensor:=Game.Tactics.Device.new()
		sensor.kind=Game.Tactics.SENSOR
		sensor.owner=id
		sensor.team=game.players[id].team
		sensor.pos=frag.pos+Vector3.UP*0.3
		sensor.deployed=true
		t.devices[id]=sensor
	t.explode(frag)
	check(rails.broken==3,"Souffle aux extrémités malgré les centres à plus de 4 m")
	check(not t.devices.has(2) and t.devices.has(3),"Détecteur ennemi neutralisé, détecteur allié épargné")
	game.new_round()

func run():
	bindings()
	root.add_child(game)
	game.set_physics_process(false)
	game.start(0,true)
	for i in range(1,31):game.add_player(i,false)
	var p:Soldier=game.players[1]
	var q:Soldier=game.players[2]
	var rails:=game.breakables
	var codec:=Link.new()
	face_rail(p)
	await physics_frame
	check(rails.obstacles.size()==24,"24 sections")
	for body in rails.obstacles:
		var mesh:ConcavePolygonShape3D=body.get_child(0).shape
		var vertices:=mesh.get_faces()
		check(vertices.size()>30 and vertices[0].y>=5.89,"Section indépendante "+body.name)
	check(not across(1.45).is_empty(),"Main courante solide")
	p.move=Vector2.UP
	for i in 20:
		game.tick(p,DT)
		await physics_frame
	check(p.position.z<5.9,"Passage bloqué avant le coup")
	face_rail(p)
	game.fire(p)
	check(rails.broken==0,"Les balles ne cassent pas les rampes")
	face_rail(p)
	p.position.z-=2
	p.keys=Soldier.MELEE
	for i in 40:game.tick(p,DT)
	check(rails.broken==0 and p.swing==0,"Hors de portée")
	face_rail(p)
	p.reload_time=0.8
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	check(p.swing==0,"Pas de coup pendant le rechargement")
	p.reload_time=0
	p.role=1
	p.keys=16
	game.tick(p,DT)
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	check(p.swing==0 and p.shield>0,"Pas de coup derrière son bouclier")
	face_rail(p)
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	p.yaw=0
	for i in 13:game.tick(p,DT)
	check(rails.broken==0,"La cible est vérifiée au moment de l’impact")
	face_rail(p)
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	game.tactics.damage(q,p,340)
	for i in 14:game.tick(p,DT)
	check(p.hp==0 and p.swing==0 and rails.broken==0,"Interruption à terre")
	face_rail(p)
	var packet:=PackedByteArray()
	packet.resize(Link.INPUT_SIZE)
	packet[0]=1
	packet[11]=Link.VERSION
	packet[14]=1
	packet.encode_s16(4,31415)
	packet.encode_s16(6,-7600)
	packet[8]=p.role
	codec.receive_input(packet,game.players)
	codec.receive_input(packet,game.players)
	game.tick(p,DT)
	check(p.swing==Soldier.SWING and p.safe==0,"Pression brève conservée et protection retirée")
	p.keys=1|8|Soldier.SECONDARY|16
	for i in 11:game.tick(p,DT)
	check(p.ammo==p.capacity() and p.reload_time==0 and p.action==0 and game.tactics.devices.is_empty(),"Exclusion des actions simultanées")
	check(rails.broken==0,"Attente du contact")
	var v:=SubViewport.new()
	v.own_world_3d=true
	root.add_child(v)
	var client:=Game.new()
	v.add_child(client)
	client.set_physics_process(false)
	client.start(2,true)
	var state:=codec.state(game)
	check(state.size()<1200,"Taille à trente joueurs")
	codec.receive_state(state,client)
	check(absf(client.players[1].swing-p.swing)<0.006,"Même phase de frappe chez le témoin")
	game.tick(p,DT)
	await physics_frame
	check(rails.broken==2 and across(1.45).is_empty() and not across(-1.45).is_empty(),"Seule la section visée cède")
	state=codec.state(game)
	codec.receive_state(state,client)
	check(client.breakables.broken==2 and client.breakables.obstacles[1].collision_layer==0,"Passage ouvert chez le témoin")
	client.breakables.apply(0)
	Link.new().receive_state(state,client)
	check(client.breakables.broken==2,"Arrivée après le coup")
	state.encode_u32(Link.BREAKS,1<<28)
	codec.receive_state(state,client)
	check(client.breakables.broken==2,"Masque invalide ignoré")
	for i in 42:
		codec.receive_input(packet,game.players)
		p.move=Vector2.UP
		game.tick(p,DT)
		await physics_frame
	check(p.swing==0,"Une seule attaque pour la même séquence")
	check(p.position.z>7,"Capsule passée par la brèche "+str(p.position))
	game.new_round()
	codec.receive_state(codec.state(game),client)
	await physics_frame
	check(rails.broken==0 and not across(1.45).is_empty() and client.breakables.obstacles[1].collision_layer==1,"Restauration à la manche suivante")
	await grenades(p,client,codec)
	v.queue_free()
	for role in 4:
		face_rail(p)
		p.role=role
		p.pitch=0
		p.keys=Soldier.MELEE|(Soldier.CROUCH if role==1 else 0)
		for i in 13:game.tick(p,DT)
		check(rails.broken==2,"Frappe à l'horizontale "+game.ROLES[role])
		game.new_round()
	p.change_role(2)
	p.position=Vector3(0,0,18)
	p.yaw=0
	q.position=Vector3(0,0,17)
	q.safe=0
	await physics_frame
	p.keys=Soldier.MELEE
	for i in 40:game.tick(p,DT)
	check(q.hp==276 and q.armor==24 and p.dealt==24,"Une seule blessure atténuée")
	q.role=1
	q.yaw=PI
	q.action=2
	q.shield=250
	p.keys=Soldier.MELEE
	for i in 40:game.tick(p,DT)
	check(q.shield==250-Soldier.MELEE_DAMAGE and q.hp==276 and q.armor==24,"Bouclier de face")
	q.clear_action()
	q.team=p.team
	p.keys=Soldier.MELEE
	for i in 40:game.tick(p,DT)
	check(q.hp==276,"Allié épargné")
	game.leave()
	print("MELEE ",checks," contrôles, ",failures," erreurs")
	quit(failures)
