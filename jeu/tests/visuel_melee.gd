extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const DT:=1.0/60
var game:=Game.new()
var failures:=0
var directory:=ProjectSettings.globalize_path("res://../outils/melee/")
var film:=0
var wrist:=Vector3.ZERO

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	if not ok:
		push_error(label)
		failures+=1

func shot(role:int,local:bool):
	game.new_round()
	game.fx.rng.seed=1500
	var hero:Soldier=game.players[1]
	var other:Soldier=game.players[2]
	var p:=hero if local else other
	p.role=role
	p.position=Vector3(1.45,5.77,5.32)
	p.pitch=-0.76
	p.yaw=PI
	var label:=("fps" if local else "tps")+str(role)
	var record:=role==1 and "film" in game.args
	var hand:=game.gear
	if local:
		if other.visual:other.visual.hide()
		game.cam.position=p.eye()
		game.cam.rotation=Vector3(p.pitch,p.yaw,0)
	else:
		hand.weapon.hide()
		p.show_model(game.models,false)
		p.visual.show()
		# Le squelette restaure sa pose de base juste après le rendu.
		var modifier:SkeletonModifier3D=p.rig.find_children("*","SkeletonModifier3D",false,false)[0]
		modifier.modification_processed.connect(func():
			wrist=p.rig.get_bone_global_pose(p.rig.find_bone("mixamorig_LeftHand")).origin)
		game.cam.position=p.position+Vector3(-3.15,1.65,-0.52)
		game.cam.look_at(p.position+Vector3(0,1.08,0.30))
		game.cam.fov=53
	var windup:=Vector3.ZERO
	for frame in (108 if record else 64):
		p.keys=Soldier.MELEE if frame==19 else 0
		game.tick(p,DT)
		if local:hand.update(p,DT)
		else:p.show_model(game.models,false)
		game.fx.sync(DT)
		game.sounds.update(game,DT)
		await RenderingServer.frame_post_draw
		if record:
			root.get_texture().get_image().save_jpg(directory+"vue%03d.jpg"%film,0.975)
			film+=1
		if frame in [18,25,30,31,38,60] and "images" in game.args:
			var im:=root.get_texture().get_image()
			im.resize(960,540,Image.INTERPOLATE_LANCZOS)
			im.save_png(directory+label+"_%d.png"%frame)
		var rail:=game.breakables.visuals[1]
		if frame==25:
			check(rail.visible,"Rampe présente avant le coup "+label)
			if local:windup=hand.left.global_position
			else:windup=wrist
		if frame==31:
			check(not rail.visible and game.breakables.visuals[0].visible and not game.fx.rubble.is_empty(),"Brèche et éclats "+label)
			if local:
				check(hand.left.get_blend_shape_value(0)>0.99 and hand.left.global_position.distance_to(windup)>0.06 and not hand.scoped,"Frappe locale "+label)
			else:
				check(wrist.distance_to(windup)>0.24 and p.gun.visible,"Frappe distante "+label)
		if frame==60 and local:
			check(hand.left.get_blend_shape_value(0)==0 and hand.left.position.is_equal_approx(hand.support),"Retour à la prise "+label)

func explosion():
	game.new_round()
	game.gear.weapon.hide()
	if game.players[2].visual:game.players[2].visual.hide()
	game.cam.position=Vector3(-0.45,8.75,1.35)
	game.cam.look_at(Vector3(0.55,6.2,5.8))
	game.cam.fov=80
	var p:Soldier=game.players[1]
	p.role=Game.Tactics.FRAG
	p.position=Vector3(0.72,5.77,1.6)
	p.yaw=PI
	p.pitch=-0.8
	for frame in 184:
		if frame==12:game.tactics.launch(p)
		game.tactics.advance(DT)
		game.fx.sync(DT)
		await RenderingServer.frame_post_draw
		if "film" in game.args:
			root.get_texture().get_image().save_jpg(directory+"frag%03d.jpg"%frame,0.975)
		if frame==100:check(game.breakables.broken==0,"Rampe intacte avant explosion")
		if frame==113:
			check(not game.breakables.visuals[0].visible and not game.breakables.visuals[1].visible,"Deux sections détruites par le souffle")

func run():
	DirAccess.make_dir_recursive_absolute(directory)
	root.add_child(game)
	game.set_physics_process(false)
	game.set_quality(1)
	game.start(1,false)
	game.ui.hide()
	if not "frag" in game.args:
		for role in 4:
			await shot(role,true)
			await shot(role,false)
	await explosion()
	game.leave()
	check(game.fx.rubble.is_empty(),"Nettoyage au menu")
	print("VUES ",failures," erreurs")
	quit(failures)
