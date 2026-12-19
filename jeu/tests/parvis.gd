extends SceneTree

const Parvis=preload("res://scripts/parvis.gd")
var game=preload("res://scripts/partie.gd").new()
var failures:=0

func _initialize():call_deferred("run")

func blocks(body:StaticBody3D,center:Vector3,axis:Vector3)->bool:
	return (game.ray(center+axis,center-axis,[],1).get("collider")==body
		and game.ray(center-axis,center+axis,[],1).get("collider")==body)

func check_routes(team_size:int,reverse:=false,reinforcements:=false):
	game.start(1,false,team_size)
	if reverse:game.new_round()
	# Neutraliser les cibles pendant l'essai de trajet. Une Vigie qui voit
	# un adversaire au loin s'arrêterait volontairement pour l'observer.
	for p in game.players.values():
		p.bot=true
		if reinforcements:game.respawn(p)
		p.safe=15
		p.secondary_cd=15
		p.cooldown=15
	for frame in (600 if reinforcements else 840):
		for p in game.players.values():
			if frame%4==p.slot%4:game.brain(p)
			p.keys&=~1
			game.tick(p,1.0/60)
		await physics_frame
	for p in game.players.values():
		if team_size==15 and p.role==2:
			if p.lookout<0:
				failures+=1
				continue
			var post:Vector3=p.route[p.lookout]
			post.y=p.position.y
			if p.phase!=p.lookout or p.position.distance_to(post)>1.1 or post.distance_to(game.POINT)<12:
				print("Poste de Vigie non atteint ",p.slot," ",p.position," -> ",post)
				failures+=1
			continue
		var reach:float=[9.0,5.0,13.0,9.0][p.role]
		if p.position.distance_to(game.POINT)>=reach:
			print("Robot bloqué ",p.slot," ",p.position)
			failures+=1
	game.leave()

func capture(label:String,from:Vector3,target:Vector3):
	game.cam.position=from
	game.cam.look_at(target)
	for frame in 12:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path("res://../outils/parvis_"+label+".png"))

func run():
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var counts:={}
	for node in game.get_children():
		if not node is Parvis:continue
		for body in node.get_children():
			var asset:String=body.get_child(0).shape.resource_path.get_file().get_basename()
			counts[asset]=counts.get(asset,0)+1
			var pos:Vector3=body.position
			var floor_hit=game.ray(pos+Vector3.UP,pos-Vector3.UP,[body.get_rid()],1)
			if floor_hit.is_empty() or absf(floor_hit.position.y-pos.y)>0.08:
				print("Appui au sol incorrect ",body.name," ",pos)
				failures+=1
				continue
			var ground:Vector3=floor_hit.position
			var axis:Vector3=body.basis.z*2.1
			var low:=blocks(body,ground+Vector3.UP*1.06,axis)
			var eye:=ground+Vector3.UP*1.62
			var high:=blocks(body,eye,axis)
			print(body.name," ",pos," accroupi ",low," debout ",high)
			if not low or high!=(asset=="Conteneur"):failures+=1
			var metallic:=asset in ["Glacier","Satellite","Conteneur"]
			if body.is_in_group("metal")!=metallic:failures+=1
			if asset=="Conteneur":
				if not blocks(body,eye,body.basis.x*3.6):failures+=1
				for x in [-2.0,2.0]:
					if not blocks(body,eye+body.basis.x*x,axis):failures+=1
	if counts!={"Rotonde":7,"Glacier":2,"Satellite":1,"Conteneur":8}:failures+=1
	if game.graphics:
		game.ui.hide()
		game.set_quality(1)
		game.ring.show()
		game.cam.fov=78
		await capture("approche",Vector3(0.6,1.27,30.8),Vector3(0,1.55,16))
		await capture("conteneur",Vector3(2.1,1.35,21.9),Vector3(-3.75,0.9,25.35))
		await capture("allee",Vector3(-0.6,1.2,38.2),Vector3(0,2.1,15))
		await capture("survol",Vector3(-2,13,36),Vector3(0,0.75,18))
		await capture("terrasse",Vector3(8,7.35,-4.5),Vector3(0,6.9,-1.5))
		await capture("ensemble",Vector3(0,1.85,22),Vector3(0,1.65,14))
		await capture("satellite",Vector3(1.5,1.6,17.5),Vector3(0,0.8,14))
		await capture("glacier",Vector3(-4.8,1.55,20.7),Vector3(-5.35,0.7,17.65))
	else:
		await check_routes(3)
		await physics_frame
		await check_routes(15)
		await physics_frame
		await check_routes(15,true)
		for reverse in [false,true]:
			await physics_frame
			await check_routes(15,reverse,true)
	print("PARVIS erreurs ",failures)
	quit(failures)
