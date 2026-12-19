extends SceneTree
var game
var failed:=0

func _initialize():call_deferred("run")

func capture(label:String):
	for i in 15:await RenderingServer.frame_post_draw
	var path:=ProjectSettings.globalize_path("res://../outils/gameplay_"+label+".png")
	var im=root.get_texture().get_image()
	im.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	im.save_png(path)

func press(code:int,on:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func mouse(button:MouseButton,on:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.pressed=on
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_quality(1)
	await capture("accueil")
	for r in [0,2,3]:
		game.chosen=r
		await capture("fiche_"+game.ROLES[r])
	game.chosen=1
	game.ui.configuring=true
	await capture("commandes")
	game.controls_map.path="user://visuel-%d.cfg"%OS.get_process_id()
	game.ui.waiting="S’accroupir"
	press(KEY_C,true)
	press(KEY_C,false)
	if game.controls_map.bindings["S’accroupir"]!=KEY_C:failed+=1
	game.ui.waiting="Corps à corps"
	mouse(MOUSE_BUTTON_XBUTTON1,true)
	mouse(MOUSE_BUTTON_XBUTTON1,false)
	if game.controls_map.bindings["Corps à corps"]!=-MOUSE_BUTTON_XBUTTON1:failed+=1
	press(KEY_ESCAPE,true)
	press(KEY_ESCAPE,false)
	if game.ui.configuring:failed+=1
	game.start(1,false)
	var p=game.players[1]
	for frame in 24:
		for actor in game.players.values():actor.travel(1.0/60)
		await physics_frame
	game.cam.position=p.eye()
	game.cam.rotation=Vector3(0,p.yaw,0)
	for actor in game.players.values():actor.show_model(game.models,actor==p)
	await capture("depart")
	p.keys=16
	game.tick(p,1.0/60)
	game.gear.update(p,0.1)
	game.fx.sync(0.1)
	await capture("bouclier")
	p.clear_action()
	game.fx.sync(0.1)
	game.auto_test=false
	# La même commande, même réaffectée, produit une seule pression et un maintien.
	game.controls_map.assign("Capacité",KEY_K)
	for role in [0,2,1]:
		p.role=role
		press(KEY_K,true)
		game.controls(p)
		if not p.keys&16 or not p.keys&game.Soldier.CHANNEL:failed+=1
		game.controls(p)
		if p.keys&16 or not p.keys&game.Soldier.CHANNEL:failed+=1
		press(KEY_K,false)
		game.controls(p)
		if p.keys&(16|game.Soldier.CHANNEL):failed+=1
	press(KEY_C,true)
	game.controls(p)
	if not p.keys&128:failed+=1
	press(KEY_C,false)
	press(game.controls_map.bindings["Interagir / aider"],true)
	game.controls(p)
	if not p.keys&256:failed+=1
	game.controls(p)
	if p.keys&256:failed+=1
	press(game.controls_map.bindings["Interagir / aider"],false)
	press(game.controls_map.bindings["Recharger"],true)
	game.controls(p)
	if not p.keys&8:failed+=1
	press(game.controls_map.bindings["Recharger"],false)
	press(game.controls_map.bindings["Capacité secondaire"],true)
	game.controls(p)
	if not p.keys&game.Soldier.SECONDARY:failed+=1
	press(game.controls_map.bindings["Capacité secondaire"],false)
	mouse(MOUSE_BUTTON_XBUTTON1,true)
	game.controls(p)
	if not p.keys&game.Soldier.MELEE:failed+=1
	mouse(MOUSE_BUTTON_XBUTTON1,false)
	game.controls(p)
	if p.keys&game.Soldier.MELEE:failed+=1
	game.auto_test=true
	game.controls_map.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.controls_map.path))
	print("TEST entrées erreurs ",failed)
	p.position=game.Supplies.SPOTS[0]+Vector3(1.45,0.01,0.45)
	p.set_low(true)
	p.reserve=0
	p.ammo=0
	game.cam.position=p.eye()
	game.cam.look_at(game.Supplies.SPOTS[0]+Vector3(-0.18,0.35,0.0))
	game.near_case=game.supplies.nearest(p,true)
	await capture("ferme")
	game.supplies.interact(p)
	game.supplies.animate(game.players,1)
	await capture("coffre")
	game.supplies.interact(p)
	game.supplies.animate(game.players,1)
	p.begin_reload()
	p.reload_time=0.93
	game.gear.update(p,0.02)
	await capture("recharge")
	game.gear.weapon.hide()
	game.ui.hide()
	game.cam.position=Vector3(0.2,1.1,22.35)
	game.cam.look_at(Vector3(0,0.98,18.8))
	game.cam.fov=76
	for i in 3:
		var other=game.players[i+2]
		other.position=Vector3((i-1)*1.35,-0.03,17.95)
		other.role=i
		other.yaw=PI+0.53
		other.set_low(true)
		other.show_model(game.models,false)
	for j in 24:
		await process_frame
		for i in 3:game.players[i+2].show_model(game.models,false)
	await capture("postures")
	for i in 3:
		var other=game.players[i+2]
		if other.gun.position.y>1.16 or other.gun.position.y<0.65:failed+=1
		print("Main ",i," ",other.gun.position)
	game.leave()
	await physics_frame
	game.ui.show()
	game.chosen=0
	game.start(1,false,15)
	p=game.players[1]
	p.position=Vector3(-0.6,0,21.3)
	p.yaw=0
	game.cam.position=p.eye()
	game.cam.rotation=Vector3.ZERO
	var guard=game.players[5]
	guard.position=Vector3(-1.0,0,18.2)
	guard.yaw=0
	guard.hp=34
	guard.keys=16
	game.tick(guard,1.0/60)
	p.keys=16|game.Soldier.CHANNEL
	game.tick(p,1.0/60)
	if not p.healing or guard.shield!=250:failed+=1
	var scout=game.players[4]
	game.tactics.secondary(scout)
	for q in game.players.values():q.show_model(game.models,q==p)
	if not scout.camouflaged or scout.hidden_meshes.is_empty():failed+=1
	for mesh in scout.hidden_meshes:
		if mesh.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:failed+=1
	scout.uncloak()
	scout.show_model(game.models,false)
	for mesh in scout.hidden_meshes:
		if mesh.cast_shadow!=scout.hidden_meshes[mesh] or mesh.transparency!=0:failed+=1
	game.gear.update(p,0.1)
	game.fx.sync(0.1)
	await capture("soin")
	press(game.controls_map.bindings["Bilan"],true)
	await capture("bilan")
	press(game.controls_map.bindings["Bilan"],false)
	game.leave()
	print("VISUEL erreurs ",failed)
	quit(failed)
