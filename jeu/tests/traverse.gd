extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const DT:=1.0/60
var game:=Game.new()
var checks:=0
var failures:=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func setup(p:Soldier,q:Soldier):
	p.reset_round()
	q.reset_round()
	p.position=Vector3(0,0.1,18)
	q.position=Vector3(0,0.1,17)
	p.yaw=0
	q.yaw=0
	p.safe=0
	q.safe=0
	await physics_frame

func run():
	root.add_child(game)
	game.set_physics_process(false)
	for role in Game.ROLES.size():
		game.chosen=role
		for size in [1,3,15]:
			game.start(1,false,size)
			var counts:=[0,0,0,0]
			for i in size:
				var a:Soldier=game.players[2*i+1]
				var b:Soldier=game.players[2*i+2]
				counts[a.role]+=1
				check(a.role==b.role and a.spawn_lane==b.spawn_lane,"Vis-à-vis par voie")
			check(game.players[1].role==role,"Choix conservé")
			if size==3:check(counts==([1,1,0,1] if role==3 else [1,1,1,0]),"Trio")
			if size==15:check(counts==[4,4,4,3],"Quinze joueurs")
			game.new_round()
			check(game.players[1].end_of_field()==1 and game.players[2].end_of_field()==0,"Alternance des côtés")
			if size==3:
				game.new_round()
				check(game.players[3].spawn_lane==10 and game.players[4].spawn_lane==10 and game.players[5].spawn_lane==5 and game.players[6].spawn_lane==5,"Permutation des flancs après le retour")
			game.leave()
			await physics_frame
	game.duel_role=2
	game.start(1,false,1)
	check(game.players[2].role==2,"Choix explicite de l'adversaire")
	game.leave()
	await physics_frame
	game.start(0,true)
	game.add_player(1,false)
	game.add_player(2,false)
	var p:Soldier=game.players[1]
	var q:Soldier=game.players[2]
	p.change_role(3)
	var link:=Game.Link.new()
	var client:=Game.new()
	root.add_child(client)
	client.set_physics_process(false)
	client.start(1,true)
	await setup(p,q)
	check(p.hp==150 and p.ammo==24 and p.reserve==48,"Équipement de Traverse")
	check(p.bullet_damage(false,8)==20 and p.bullet_damage(true,8)==40 and p.bullet_damage(false,35)==9,"Portée")
	q.yaw=PI
	p.keys=16
	game.tick(p,DT)
	check(p.quiet==5 and p.cooldown==16 and game.bots.enemy(q)==p,"Visible de face")
	q.yaw=0
	check(game.bots.enemy(q)==null,"Approche discrète de dos")
	link.receive_state(link.state(game),client)
	for replica in client.players.values():replica.collision_layer=0
	check(client.players[1].quiet==5 and client.players[1].role==3,"Pas feutrés transmis")
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	check(p.quiet==0 and p.ambush==2,"Début de prise")
	var data:=link.state(game)
	link.receive_state(data,client)
	check(client.players[1].ambush==2 and client.players[1].swing==1,"Prise transmise")
	data[link.HEADER+35]=31
	data[link.HEADER+3]=1
	link.receive_state(data,client)
	check(client.players[1].ammo==24,"Cible invalide rejetée")
	for i in 35:game.tick(p,DT)
	check(q.hp==300 and q.armor==40 and p.ambush==2,"Contact requis pendant 0,6 s")
	game.tick(p,DT)
	check(q.hp==0 and q.down==12 and p.kills==1 and p.ambush==0,"Mise à terre réanimable de Rempart")
	for i in 30:game.tick(p,DT)
	check(p.kills==1 and p.swing==0,"Un seul impact")
	for reason in ["rotation","distance","impact","visée","obstacle"]:
		await setup(p,q)
		p.keys=Soldier.MELEE
		game.tick(p,DT)
		check(p.ambush==2,"Prise engagée avant "+reason)
		var wall:StaticBody3D
		match reason:
			"rotation":q.yaw=PI/2
			"distance":q.position.z-=2
			"impact":game.tactics.damage(q,p,1)
			"visée":p.yaw=PI
			"obstacle":
				wall=StaticBody3D.new()
				var collider:=CollisionShape3D.new()
				var box:=BoxShape3D.new()
				box.size=Vector3(1,3,0.1)
				collider.shape=box
				wall.add_child(collider)
				wall.position=Vector3(0,1,17.5)
				game.add_child(wall)
		await physics_frame
		for i in 40:game.tick(p,DT)
		check(p.ambush==0 and p.swing==0 and q.hp==300 and q.armor==40,"Interruption par "+reason)
		if wall:wall.queue_free()
	await setup(p,q)
	q.safe=1
	check(not game.ambush_target(p),"Protection de départ")
	q.safe=0
	q.team=p.team
	check(not game.ambush_target(p),"Allié épargné")
	q.team=1
	q.yaw=PI
	p.keys=Soldier.MELEE
	game.tick(p,DT)
	for i in 12:game.tick(p,DT)
	check(q.hp==276 and q.armor==24,"Coup ordinaire de face")
	await setup(p,q)
	p.keys=16
	game.tick(p,DT)
	game.fire(p)
	check(p.quiet==0 and p.ammo==23,"Tirer rompt le silence")
	await setup(p,q)
	p.position=game.Supplies.SPOTS[0]+Vector3.BACK*1.05
	for i in 24:game.tick(p,DT)
	p.reserve=0
	game.supplies.interact(p)
	game.supplies.interact(p)
	check(p.reserve==24 and game.supplies.delay(0,0)==15 and game.supplies.delay(0,3)==15,"Lot léger partagé")
	p.yaw=PI
	game.tactics.secondary(p)
	check(p.vault==0 and p.secondary_cd==0,"Pas de saut gratuit dans le vide")
	p.yaw=0
	game.tactics.secondary(p)
	check(p.vault>0 and p.secondary_cd==9,"Franchissement du coffre")
	link.receive_state(link.state(game),client)
	check(client.players[1].vault>0 and client.players[1].vault_dir.is_equal_approx(Vector3.FORWARD),"Franchissement transmis")
	p.keys=1
	for i in 25:game.tick(p,DT)
	check(p.ammo==24,"Arme indisponible pendant le franchissement")
	p.keys=0
	for i in 40:game.tick(p,DT)
	check(p.vault==0 and p.position.z<game.Supplies.SPOTS[0].z-0.45 and p.is_on_floor(),"Réception derrière le coffre")
	game.leave()
	client.leave()
	client.queue_free()
	print("TRAVERSE ",checks," contrôles, ",failures," erreurs")
	quit(failures)
