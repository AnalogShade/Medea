extends SceneTree
var game
var failed:=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	if not ok:
		failed+=1
		push_error(label)

func capture(label:String):
	for i in 5:await RenderingServer.frame_post_draw
	if not "images" in OS.get_cmdline_user_args():return
	var path:=ProjectSettings.globalize_path("res://../outils/arme_"+label+".png")
	root.get_texture().get_image().save_png(path)

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.auto_test=true
	game.set_physics_process(false)
	game.start(1,false)
	game.set_quality(1)
	var hero=game.players[1]
	var gear=game.gear
	hero.position=Vector3(0,0,24)
	game.cam.position=hero.eye()
	game.cam.rotation=Vector3.ZERO
	for i in range(2,7):
		var p=game.players[i]
		p.position=Vector3((i-3)*1.35,0,19 if i<=4 else 50)
		p.change_role((i-2)%3)
		p.yaw=PI+0.7
		p.show_model(game.models,false)
	for role in 4:
		hero.change_role(role)
		hero.keys=0
		hero.reload_time=0
		hero.refill()
		gear.update(hero,1.0/60)
		var label:String=game.ROLES[role]
		var model=gear.view.find_child("Arme"+label,true,false)
		check(model!=null and model.get_active_material(0).albedo_texture!=null,"Texture "+label)
		check(gear.weapon.visible and gear.left.position.is_equal_approx(gear.support),"Appui "+label)
		await capture(label)
		hero.keys=32
		for i in 12:gear.update(hero,1.0/60)
		check(gear.scoped==(role==2),"Lunette "+label)
		await capture(label+"_visee")
		game.fire(hero)
		gear.update(hero,1.0/60)
		check(gear.kick>0 and hero.ammo==hero.capacity()-1,"Tir "+label)
		hero.keys=8
		game.tick(hero,1.0/60)
		check(hero.reload_time>0,"Rechargement "+label)
		hero.keys=0
		for i in 56:
			game.tick(hero,1.0/60)
			gear.update(hero,1.0/60)
		await capture(label+"_charge")
		for i in 58:game.tick(hero,1.0/60)
		check(hero.ammo==hero.capacity() and hero.reserve==2*hero.capacity()-1,"Munitions "+label)
		hero.aid=1
		gear.update(hero,1.0/60)
		check(not gear.weapon.visible,"Secours "+label)
		hero.aid=0
		print(label," tests effectués")
	game.ui.hide()
	gear.weapon.hide()
	game.cam.position=Vector3(0.29,1.30,22.0)
	game.cam.fov=83
	for i in range(2,5):
		var p=game.players[i]
		check(p.gun.find_child("Arme"+game.ROLES[i-2],true,false)!=null,"Arme distante")
		check(p.gun.position.y>1.0,"Main distante")
	await capture("groupe")
	for i in range(2,5):
		var p=game.players[i]
		p.is_moving=true
		p.yaw=PI-0.9
		p.show_model(game.models,false)
	for i in 12:await process_frame
	await capture("course")
	var remote=game.players[2]
	remote.change_role(2)
	remote.pitch=0.36
	remote.is_moving=false
	remote.show_model(game.models,false)
	game.effect(remote)
	remote.show_model(game.models,false)
	await process_frame
	await process_frame
	check(remote.gun.find_child("ArmeVigie",true,false)!=null and remote.muzzle_flash.visible,"Changement du rôle distant et tir")
	check((-remote.gun.global_basis.z).dot(remote.aim())>0.96,"Orientation du tir distant")
	remote.hp=0
	remote.show_model(game.models,false)
	check(not remote.gun.visible,"Joueur à terre")
	remote.spawn()
	remote.show_model(game.models,false)
	check(remote.gun.visible,"Retour en jeu")
	game.leave()
	game.queue_free()
	await process_frame
	await process_frame
	print("ARMES erreurs ",failed)
	quit(failed)
