extends SceneTree
const Game=preload("res://scripts/partie.gd")
const DT:=1.0/60.0
var game:=Game.new()
var failed:=0
var mix:=Probe.new()
var recording:=AudioEffectRecord.new()

class Probe extends "res://scripts/sons.gd":
	var events:Array[String]=[]
	func play(key:String,own:bool,where:Vector3,db:float,reach:=20.0,pitch:=1.0,spread:=0.045):
		events.append(("local/" if own else "3D/")+key)
		super.play(key,own,where,db,reach,pitch,spread)

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	print("OK " if ok else "ECHEC ",label)
	if not ok:failed+=1

func run():
	root.add_child(game)
	game.set_physics_process(false)
	game.chosen=0
	game.start(1,false,1)
	game.cam.current=true
	game.sounds=mix
	game.add_child(mix)
	mix.build(game.cam)
	mix.rng.seed=2034
	var total:=0
	for key in mix.bank:
		for clip in mix.bank[key]:
			if clip is AudioStreamWAV and not clip.stereo and clip.get_length()>0.05:total+=1
		if mix.bank[key].size()>1:
			for i in 20:
				if mix.variant(key)==mix.variant(key):failed+=1
	check(total==73,"Banque des effets mono, variantes sans répétition immédiate")
	var p:Game.Soldier=game.players[1]
	var q:Game.Soldier=game.players[2]
	p.position=Vector3(2.8,0.1,19)
	p.yaw=0
	q.position=Vector3(-9,0,13)
	q.bot=false
	game.cam.position=p.eye()
	await physics_frame
	mix.update(game,DT)
	if "demo" in OS.get_cmdline_user_args():
		var bus:=AudioServer.get_bus_index(mix.BUS)
		AudioServer.add_bus_effect(bus,recording)
		recording.set_recording_active(true)
	# Déroulé de la démo. Les tirs et les sauts passent par la physique du jeu.
	for frame in 922:
		await physics_frame
		p.keys=0
		match frame:
			10:p.move=Vector2(0,-1)
			90:p.keys=4
			132:p.move=Vector2.ZERO
			165:
				p.position=Game.Supplies.SPOTS[0]+Vector3(1.43,.04,.25)
				p.reserve=0
			172,219:p.keys=Game.Soldier.INTERACT
			283:
				p.position=Vector3(0,.05,17)
				p.pitch=0.35
			298,305,312,319,326:p.keys=1
			365:p.keys=8
			500:
				p.role=1
				p.refill()
				p.ammo=3
			510,518,526,557,558,559:p.keys=1
			601:
				p.role=2
				p.refill()
				p.pitch=-0.38
				p.keys=1
			696:
				q.position=Vector3(-9,0,12)
				q.role=0
				mix.shot(q,false)
			721:
				q.position=Vector3(6,0,11)
				q.role=1
				mix.shot(q,false)
				p.hp=76
			729,736:
				mix.shot(q,false)
				p.hp-=12
			797:
				p.position=Vector3(2.8,.05,17)
				q.position=Vector3(2.8,.05,12)
				q.change_role(0)
				q.safe=0
				p.pitch=0
				p.role=0
				p.refill()
			805,830,837,844:p.keys=1
		game.tick(p,DT)
		game.cam.position=p.eye()
		mix.update(game,DT)
		if frame==127:check(mix.events.count("local/pas") in [3,4],"Pas au sol uniquement")
		if frame==760:check(mix.events.count("local/impact")==3 and mix.events.count("local/douleur2")==1,"Trois coups reçus et une seule plainte")
	if recording.is_recording_active():
		recording.set_recording_active(false)
		var stream:=recording.get_recording()
		check(stream.get_length()>14 and stream.save_to_wav(ProjectSettings.globalize_path("res://../outils/audio/Medea-extrait.wav"))==OK,"Enregistrement du mixeur")
	print(mix.events)
	for name in ["saut","effort0","reception","lot","vide","retrait","insertion","culasse","precision"]:
		check(mix.events.count("local/"+name)==1,name)
	for name in ["ouverture","fermeture","chute"]:
		check(mix.events.count("3D/"+name)==1,name)
	check(mix.events.count("local/carabine")==9 and mix.events.count("local/soutien")==3,"Cadences des rafales")
	check(mix.events.has("local/touche") and mix.events.has("3D/impact"),"Touche confirmée et dégâts distants")
	var codec:=Game.Link.new()
	var client:=Game.new()
	root.add_child(client)
	client.set_physics_process(false)
	client.start(1,true)
	var other:=Probe.new()
	client.add_child(other)
	client.sounds=other
	other.build(client.cam)
	p.hp=100
	q.spawn()
	q.position=p.position+Vector3(2,0,0)
	q.travel(DT)
	await physics_frame
	for i in 12:q.travel(DT)
	client.cam.position=p.eye()
	codec.receive_state(codec.state(game),client)
	other.update(client,DT)
	check(other.events.is_empty(),"Arrivée en milieu de partie silencieuse")
	q.keys=4
	q.shots+=1
	q.surface_hit=2
	q.impact_cm=430
	for i in 60:
		q.travel(DT)
		q.keys=0
		if i%2==0:codec.receive_state(codec.state(game),client)
		other.update(client,DT)
	check(other.events.count("3D/saut")==1 and other.events.count("3D/reception")==1,"Saut distant synchronisé")
	check(other.events.count("3D/metal")==1 and other.events.count("3D/carabine")==1,"Un impact au premier instantané du tir")
	for i in 80:mix.play("pas",false,Vector3(i%8,0,13),-18)
	check(mix.world.size()==48 and mix.close.size()==16,"Nombre de sources borné")
	game.leave()
	client.leave()
	check(mix.tracks.is_empty() and not mix.close.any(func(s):return s.playing) and not mix.world.any(func(s):return s.playing),"Retour silencieux au menu")
	# Le pilote audio travaille en temps réel, même si la simulation est accélérée.
	var end:=Time.get_ticks_msec()+150
	while Time.get_ticks_msec()<end:
		OS.delay_msec(5)
		await process_frame
	print("AUDIO erreurs ",failed)
	quit(failed)
