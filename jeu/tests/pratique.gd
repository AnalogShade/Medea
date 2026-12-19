extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const Practice=Game.Practice
const DT:=1.0/60
var game:=Game.new()
var failed:=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	print("OK " if ok else "ÉCHEC ",label)
	if not ok:failed+=1

func capture(label:String):
	if not game.graphics:return
	for i in 15:await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	im.resize(1440,810,Image.INTERPOLATE_LANCZOS)
	im.save_png(ProjectSettings.globalize_path("res://../outils/pratique_"+label+".png"))

func run():
	root.add_child(game)
	game.chosen=0
	await capture("menu")
	game.start_practice()
	for i in 30:await physics_frame
	var hero:Soldier=game.players[1]
	var ally:Soldier=game.players[Practice.ALLY]
	var moving:Soldier=game.players[Practice.MOVING]
	var enemy:Soldier=game.players[2]
	check(game.players.size()==5 and not game.duel() and not game.online,"Salle hors ligne")
	check(ally.hp==40 and ally.team==hero.team and hero.is_on_floor(),"Allié blessé et sol")
	for dir in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3.UP,Vector3.DOWN]:
		check(not game.ray(hero.eye(),hero.eye()+dir*50,[],1).is_empty(),"Paroi "+str(dir))
	await capture("salle")
	game.set_physics_process(false)
	hero.yaw=atan2(hero.position.x-ally.position.x,hero.position.z-ally.position.z)
	game.cam.rotation.y=hero.yaw
	hero.keys=16|Soldier.CHANNEL
	for i in 120:
		game.tick(hero,DT)
		game.practice.update_target(ally,hero,DT)
		if game.graphics and i==60:
			game.gear.update(hero,DT)
			game.fx.sync(DT)
			await capture("soin")
	check(ally.hp==100 and hero.restored==60 and hero.action==0,"Soin complet")
	for i in 250:game._physics_process(DT)
	check(ally.hp==40,"Nouvelle cible à soigner")
	hero.yaw=0
	for i in 80:
		hero.keys=1
		game.tick(hero,DT)
	check(enemy.hp==0 and hero.kills==1,"Tirs depuis la ligne de départ")
	for i in 130:game._physics_process(DT)
	check(enemy.hp==300 and enemy.armor==40 and enemy.safe==0 and enemy.position.distance_to(Practice.START+Practice.TARGETS[2])<0.05,"Retour de la cible sans invulnérabilité")
	var before:=moving.position
	var excursion:=0.0
	for i in 60:
		game._physics_process(DT)
		excursion=maxf(excursion,moving.position.distance_to(before))
	check(excursion>0.1 and excursion<1.1 and absf(moving.position.x-6)<1.6,"Déplacement lent")
	hero.position=Practice.CHEST+Vector3(0.8,0.01,1.2)
	hero.reserve=0
	game._physics_process(DT)
	game.cam.look_at(Practice.CHEST+Vector3.UP*0.35)
	game.supplies.interact(hero)
	check(hero.chest==0 and game.supplies.spots.size()==1,"Coffre unique")
	if game.graphics:
		game.supplies.animate(game.players,1)
		await capture("coffre")
	game.supplies.interact(hero)
	check(hero.reserve==hero.capacity() and game.supplies.delay(0,hero.role)>0,"Ravitaillement")
	for i in 2200:game._physics_process(DT)
	for p:Soldier in game.players.values():
		if p.bot:check(p.shots==0 and p.action==0 and p.is_on_floor(),"Cible passive %d"%p.slot)
	check(game.winner==-1 and game.held==-1 and game.score==[0.0,0.0],"Aucune manche ni capture")
	game.leave()
	await physics_frame
	for role in [1,2,3]:
		game.chosen=role
		game.start_practice()
		game._physics_process(DT)
		check(game.players[1].role==role and game.supplies.delay(0,role)==0,"Pratique "+game.ROLES[role])
		game.leave()
		await physics_frame
	game.start(1,false)
	check(not game.practice and game.players.size()==6 and game.supplies.spots==Game.Supplies.SPOTS,"Retour au parvis")
	game.leave()
	print("Tests de pratique, erreurs ",failed)
	quit(1 if failed else 0)
