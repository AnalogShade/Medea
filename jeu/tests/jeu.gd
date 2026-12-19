extends SceneTree
var game
var failures:=0
func _initialize():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	call_deferred("test")

func check(ok:bool,what:String):
	print("OK " if ok else "ECHEC ",what)
	if not ok:failures+=1

func test():
	game.chosen=0
	game.start(1,false,1)
	check(game.duel() and game.players[2].bot and game.players.size()==2,"Duel contre un seul robot")
	game.leave()
	await physics_frame
	game.start(1,false)
	game.set_physics_process(false)
	for p in game.players.values():p.bot=false
	var hero=game.players[1]
	var other=game.players[2]
	other.change_role(1)
	var ally=game.players[3]
	for i in range(4,7):game.players[i].position=Vector3(18,0,16)
	hero.position=Vector3(0,0.1,18)
	other.position=Vector3(0,0.1,13)
	ally.position=Vector3(1,0.1,18)
	await physics_frame
	for i in 15:
		for p in [hero,ally,other]:p.travel(1.0/60)
		await physics_frame
	other.safe=0
	hero.yaw=0
	hero.pitch=0
	for i in 10:game.fire(hero)
	check(other.hp==20 and other.armor==0,"Rempart encaisse dix tirs à la tête")
	game.fire(hero)
	check(other.hp==0 and other.down>11 and hero.ammo==hero.capacity()-11,"Tir et mise à terre")
	other.position=Vector3(12,0,19)
	ally.hp=0
	ally.down=12
	hero.keys=64
	hero.role=0
	for i in 123:game.tick(hero,1.0/60)
	check(ally.hp==55 and ally.revived,"Réanimation Suture")
	hero.yaw=-PI/2
	hero.keys=16|game.Soldier.CHANNEL
	for i in 81:game.tick(hero,1.0/60)
	check(ally.hp==95 and hero.cooldown>6,"Soin et délai de recharge")
	hero.yaw=0
	hero.keys=8
	for i in 113:game.tick(hero,1.0/60)
	check(hero.ammo==hero.capacity() and hero.reserve==2*hero.capacity()-11,"Rechargement")
	hero.position=Vector3(0,0.1,14)
	game.control_point(1)
	check(game.score[0]==3,"Capture")
	other.hp=100
	other.position=Vector3(1,0.1,14)
	game.control_point(1)
	check(game.held==2 and game.score[0]==3,"Contestation")
	hero.position=Vector3(10.4,0.05,11)
	hero.move=Vector2(0,-1)
	hero.keys=0
	for i in 245:
		hero.travel(1.0/60)
		await physics_frame
	check(hero.position.y>5.4 and hero.position.z< -2,"Montée escalier "+str(hero.position))
	hero.position=Vector3(0,-0.9,40)
	hero.velocity=Vector3.ZERO
	for i in 328:
		hero.travel(1.0/60)
		await physics_frame
	check(hero.position.z<18,"Approche depuis l'allée "+str(hero.position))
	game.leave()
	await physics_frame
	game.start(1,false,1)
	game.players[2].bot=false
	hero=game.players[1]
	other=game.players[2]
	hero.yaw=0
	hero.position=Vector3(0,0.1,18)
	other.position=Vector3(0,0.1,13)
	other.safe=0
	other.hp=1
	await physics_frame
	game.control_point(40)
	check(game.score==[0.0,0.0] and game.winner==-1,"Duel sans capture ni bots")
	game.fire(hero)
	check(game.winner==0 and other.hp==0 and game.restart==2.0,"Duel fini au premier décès")
	for i in 121:game._physics_process(1.0/60.0)
	check(game.winner==-1 and hero.hp==125 and other.hp==125 and other.armor==0 and game.players.size()==2,"Reprise automatique en deux secondes")
	game.leave()
	game.start(1,false,15)
	check(not game.duel() and game.players.size()==30,"Entraînement complet avec 29 robots")
	game.leave()
	quit(failures)
