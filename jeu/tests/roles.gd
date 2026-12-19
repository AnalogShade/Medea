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

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.chosen=0
	game.start_practice()
	var doc:Soldier=game.players[1]
	var tank:Soldier=game.players[2]
	var scout:Soldier=game.players[3]
	scout.spawn()
	game.practice.place(scout)
	scout.hp=scout.max_hp()
	await physics_frame
	check([doc.hp,tank.hp,scout.hp]==[125,300,175] and tank.armor==40,"PV de départ")
	var t:=game.tactics
	t.damage(doc,tank,50)
	check(tank.hp==270 and tank.armor==20 and tank.blocked==20,"Atténuation à 40 %")
	t.damage(doc,tank,100)
	check(tank.hp==190 and tank.armor==0 and tank.blocked==40,"Seul le solde peut être absorbé")
	t.damage(doc,tank,20)
	check(tank.hp==170 and doc.dealt==130,"Dégâts sans réserve")
	for i in 360:tank.update_secondary(DT)
	check(tank.armor==0,"Six secondes avant reprise")
	for i in 60:tank.update_secondary(DT)
	check(tank.armor==8,"Récupération de huit points par seconde")
	t.damage(doc,tank,10)
	for i in 300:tank.update_secondary(DT)
	check(tank.armor==4,"Un impact interrompt la recharge")
	for i in 500:tank.update_secondary(DT)
	check(tank.armor==40 and tank.hp==164,"Plafond indépendant de la vie")
	tank.team=doc.team
	tank.hp=285
	tank.armor=3
	doc.keys=16|Soldier.CHANNEL
	for i in 120:
		t.ability(doc,DT)
		doc.keys=Soldier.CHANNEL
	check(tank.hp==300 and tank.armor==3 and doc.restored==15,"Soin au-delà de 255, sans réparer la protection")
	tank.team=1-doc.team
	t.damage(doc,tank,500)
	check(tank.hp==0 and tank.armor==0,"À terre sans protection")
	tank.spawn()
	game.practice.place(tank)
	check(tank.hp==300 and tank.armor==40,"Renfort entièrement équipé")
	doc.keys=0
	doc.yaw=0
	doc.move=Vector2.RIGHT
	var start:=doc.position
	t.secondary(doc)
	check(doc.dash_charges()==1 and doc.safe==0 and t.devices.is_empty(),"Première ruée")
	for i in 18:game.tick(doc,DT)
	check(absf(doc.position.x-start.x-6.0)<0.02 and doc.dash==0,"Six mètres en 0,3 s")
	t.secondary(doc)
	for i in 18:game.tick(doc,DT)
	check(doc.position.x<11.8 and doc.dash==0 and doc.dash_charges()==0,"Mur de la salle et seconde charge")
	t.secondary(doc)
	check(doc.dash==0,"Pas de troisième ruée")
	for i in 564:doc.update_secondary(DT)
	check(doc.dash_charges()==1,"Une charge après dix secondes")
	for i in 600:doc.update_secondary(DT)
	check(doc.dash_charges()==2,"Deuxième charge après vingt secondes")
	doc.spawn()
	game.practice.place(doc)
	scout.position=tank.position+Vector3.BACK*3
	scout.safe=0
	tank.safe=0
	await physics_frame
	check(game.bots.enemy(tank)==scout,"Cible visible du robot")
	t.secondary(scout)
	check(scout.cloak==5 and game.bots.enemy(tank)!=scout and t.devices.is_empty(),"Camouflage et visée des robots")
	game.leave()
	await physics_frame
	game.start(0,true)
	for id in [1,2,3]:game.add_player(id,false)
	doc=game.players[1]
	tank=game.players[2]
	scout=game.players[3]
	doc.yaw=0
	t.secondary(scout)
	var codec:=Game.Link.new()
	var room:=Game.new()
	root.add_child(room)
	room.set_physics_process(false)
	room.start(1,true)
	doc.move=Vector2.LEFT
	t.secondary(doc)
	for hp in [300,256,255,1,0]:
		tank.hp=hp
		tank.armor=40 if hp>0 else 0
		var state:=codec.state(game)
		codec.receive_state(state,room)
		var copy:Soldier=room.players[2]
		check(copy.hp==hp and copy.armor==tank.armor,"Décodage PV "+str(hp))
		state.encode_u16(Game.Link.HEADER+Game.Link.PLAYER_SIZE+1,(1<<Game.Link.HP_BITS)|301)
		codec.receive_state(state,room)
		check(copy.hp==hp,"Rejet des PV invalides")
	check(room.players[1].dash_dir.is_equal_approx(Vector3.LEFT) and room.players[1].dash_charges()==1,"Direction et charges envoyées")
	check(room.players[3].cloak==5 and room.players[3].hp==175,"Camouflage et PV envoyés")
	room.leave()
	room.queue_free()
	tank.hp=300
	scout.keys=1
	game.tick(scout,DT)
	check(scout.cloak==0 and scout.reveal>0 and scout.shots==0,"Dévoilement avant le tir")
	for i in 29:game.tick(scout,DT)
	check(scout.shots==0,"Tir verrouillé pendant 0,5 s")
	for i in 2:game.tick(scout,DT)
	check(scout.shots==1,"Reprise du tir")
	scout.keys=0
	scout.secondary_cd=0
	t.secondary(scout)
	t.damage(tank,scout,25)
	check(scout.cloak==0 and scout.hp==150 and scout.reveal>0,"Un impact dévoile Vigie")
	scout.reset_round()
	t.secondary(scout)
	for i in 300:scout.update_secondary(DT)
	check(scout.cloak==0 and scout.reveal>0,"Fin naturelle du camouflage")
	game.leave()
	print("RÔLES ",checks," contrôles, ",failures," erreurs")
	quit(failures)
