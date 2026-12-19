extends Node3D

const Teams=preload("res://scripts/equipes.gd")
const Tactics=preload("res://scripts/tactique.gd")
const Bots=preload("res://scripts/robots.gd")
var tactics:=Tactics.new()
var bots:=Bots.new()
var fx
const Soldier=preload("res://scripts/soldat.gd")
const Link=preload("res://scripts/liaison.gd")
const Decor=preload("res://scripts/decor.gd")
const Display=preload("res://scripts/interface.gd")
const Gear=preload("res://scripts/equipement.gd")
const Sounds=preload("res://scripts/sons.gd")
const Supplies=preload("res://scripts/ravitaillement.gd")
const Practice=preload("res://scripts/pratique.gd")
const Bindings=preload("res://scripts/commandes.gd")
var field_supplies:=Supplies.new()
var supplies:=field_supplies
var practice:Practice
var breakables:=preload("res://scripts/destructibles.gd").new()
var controls_map:=Bindings.new()
const POINT:=Vector3(0,0.05,14)
const ROLES:=Soldier.ROLES
var duel_role:=-1
var graphics:=DisplayServer.get_name()!="headless"
var players:Dictionary={}
var me:=1
var host:=true
var online:=false
var active:=false
var paused:=false
var chosen:=1
var winner:=-1
var round_no:=0
var full_match:=false
var team_size:=3
var restart:=0.0
var held:=-1
var contested:=false
var score:=[0.0,0.0]
var models:=[]
var decor:Decor
var net:Link
var serveur:Node
var ui:Display
var gear:Gear
var sounds:Sounds
var cam:=Camera3D.new()
var hit:=0.0
var red:=0.0
var timer:=0
var message:=""
var yaw:=0.0
var pitch:=0.0
var buffered:=0
var wait_mouse_release:=false
var mouse_scale:=0.0023
var quality:=0
const QUALITY_NAMES:=["PERFORMANCE","ÉQUILIBRÉ","DENSE"]
var near_case:=-1
var gain_time:=0.0
var transfer_time:=0.0
var seen_pickups:=0
var auto_test:=false
var args:=OS.get_cmdline_user_args()
var ring:MeshInstance3D
var session_time:=0.0

func _ready():
	tactics.game=self
	bots.game=self
	Engine.max_fps=120 if graphics else 60
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=load("res://art/sol.res")
	body.add_child(shape)
	add_child(body)
	add_child(cam)
	if graphics:
		controls_map.read()
		if not args.has("capture") and not args.has("stress") and not args.has("visuel"):
			if DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			print("MEDEA PLEIN ECRAN ",DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN," ",DisplayServer.window_get_size())
		decor=Decor.new()
		add_child(decor)
		decor.build()
		set_quality(quality)
		for r in ROLES:models.append(load("res://art/"+r+".glb"))
		cam.keep_aspect=Camera3D.KEEP_WIDTH
		cam.near=0.015
		cam.far=350
		cam.current=true
		gear=Gear.new()
		add_child(gear)
		gear.build(cam)
		sounds=Sounds.new()
		add_child(sounds)
		sounds.build(cam)
		fx=preload("res://scripts/effets.gd").new()
		add_child(fx)
		fx.setup(self)
		ui=Display.new()
		ui.game=self
		add_child(ui)
		menu_camera()
	make_field()
	# Les parties créées directement par les tests (Game.new()) restent
	# locales, même si le test est exécuté avec le paquet du serveur.
	var dedicated:=OS.has_feature("dedicated_server") and not scene_file_path.is_empty()
	if not graphics and (args.has("serveur") or dedicated):
		serveur=preload("res://scripts/serveur.gd").new()
		add_child(serveur)
		if not serveur.listen(self,args.has("local")):
			push_error("Serveur indisponible. Vérifier MEDEA_TLS et le port UDP.")
			get_tree().quit(1)
		return
	auto_test=args.has("capture") or args.has("stress") or args.has("visuel")
	if args.has("solo") and not args.has("stress"):start(1,false)
	if args.has("relais-test") and OS.has_feature("editor"):
		net=Link.new()
		net.connect_game("ws://127.0.0.1:8791/medea/v2")
	if args.has("stress"):
		start(1,false,15)
	if args.has("capture") and OS.has_feature("editor"):capture()
	if args.has("stress") and graphics:stress()

func set_quality(level:int):
	quality=level
	decor.configure(level!=2)
	var vp:=get_viewport()
	vp.scaling_3d_mode=Viewport.SCALING_3D_MODE_FSR if level==0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale=0.84 if level==0 else 1.0
	decor.environment.ssao_enabled=level!=0
	if level==0:
		decor.sun.directional_shadow_max_distance=62
		for pair in decor.plants:
			if pair[1] in ["Canopy","Cedars"]:
				pair[0].visibility_range_end=70.0
				pair[0].lod_bias=0.18

func stress():
	for i in 75:await RenderingServer.frame_post_draw
	var before:=Time.get_ticks_usec()
	for i in 250:await RenderingServer.frame_post_draw
	print("STRESS ",players.size()," joueurs ",get_viewport().size," fps ",250000000.0/(Time.get_ticks_usec()-before))
	if OS.has_feature("editor"):get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../outils/stress.png"))
	# Comme au retour au menu, arrêter les sons avant la fermeture du moteur.
	leave()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func capture():
	for i in 35:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../outils/menu.png"))
	start(1,false)
	for i in 100:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../outils/jeu.png"))
	var hero=players[me]
	hero.position=Vector3(0,0.2,20)
	for i in 90:await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../outils/parvis.png"))
	get_tree().quit()

func slope(x:float,width:float,z0:float,y0:float,z1:float,y1:float,turn:=0.0):
	var body:=StaticBody3D.new()
	var c:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(width,0.16,Vector2(z0-z1,y1-y0).length())
	c.shape=box
	c.position.y=-0.08
	body.add_child(c)
	body.position=Vector3(x,(y0+y1)/2,(z0+z1)/2)
	body.rotation.x=atan2(y1-y0,z0-z1)
	if turn:body.transform=body.transform.rotated(Vector3.UP,turn)
	add_child(body)

func make_field():
	add_child(breakables)
	breakables.build(decor)
	tactics.blast.connect(breakables.blast)
	add_child(supplies)
	supplies.build(gear)
	# Rampes de collision sur les marches, indépendantes du maillage de rendu.
	for side in [-1,1]:
		# Raccord entre les sentiers en terre et la bordure latérale du parvis.
		slope(-side*11,14,16.5,-0.29,15.15,-0.024,side*PI/2)
		slope(side*9.4,6.6,20.65,-0.24,19.34,-0.024)
		slope(10.4*side,4.3,9.48,-0.025,3.48,3.00)
		slope(10.4*side,4.3,3.55,2.99,2.63,2.98)
		slope(10.4*side,4.3,2.93,2.92,-2.82,5.91)
		# Raccorder le haut de la rampe au palier pour la descente à pied.
		slope(10.4*side,4.3,-2.82,5.91,-3.65,5.77)
	slope(0,11.5,35.4,-1.0,33.35,-0.31)
	slope(0,11.5,20.9,-0.36,19.48,0.08)
	slope(0,11.5,19.53,0.08,18.55,0.0)
	slope(0,11.5,53.75,-1.63,50.65,-0.99)
	var parvis:=preload("res://scripts/parvis.gd").new()
	add_child(parvis)
	parvis.build(graphics)
	if graphics:
		ring=MeshInstance3D.new()
		var torus:=TorusMesh.new()
		torus.inner_radius=4.89
		torus.outer_radius=5.0
		ring.mesh=torus
		ring.position=POINT
		ring.material_override=gear.paint(Color("fac571"),0.2,true)
		add_child(ring)
		ring.hide()

func menu_camera():
	cam.position=Vector3(-3.8,3.7,46)
	cam.look_at(Vector3(-7.6,7.0,0))
	cam.fov=65
	gear.weapon.hide()

func begin_online():
	if net:return
	net=Link.new()
	message=""
	if net.connect_game()!=OK:leave("Connexion impossible.")

func start_practice():
	practice=Practice.new()
	add_child(practice)
	practice.build(gear)
	supplies=Supplies.new()
	add_child(supplies)
	supplies.build(gear,[Practice.CHEST])
	start(1,false)

func start(id:int,via_web:bool,size_per_team:=3):
	breakables.apply(0)
	supplies.reset()
	tactics.reset()
	bots.reset()
	near_case=-1
	gain_time=0
	seen_pickups=0
	transfer_time=0
	active=true
	paused=false
	online=via_web
	team_size=15 if online else clampi(size_per_team,1,15)
	full_match=team_size==15
	round_no=0
	me=id
	host=not via_web or id==0
	score=[0.0,0.0]
	winner=-1
	restart=0
	buffered=0
	session_time=0
	held=-1
	contested=false
	message=""
	red=0
	hit=0
	if me>0:add_player(me,false)
	if practice:
		for slot in Practice.TARGETS:add_player(slot,true)
	elif not online:
		for i in range(2,2*team_size+1):add_player(i,true)
		if team_size>1:Teams.opening(self)
		else:players[2].change_role(chosen if duel_role<0 else duel_role)
	if graphics:
		ring.visible=not practice and team_size>1
		wait_mouse_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		gear.aim_fraction=0
		gear.kick=0
		gear.update(players[me],0)
		sounds.reset()
		if host:sounds.update(self,0.0)
		if not auto_test:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	print("PARTIE ",me," en ligne ",online)

func leave(text:=""):
	if net:net.disconnect_game()
	net=null
	active=false
	online=false
	paused=false
	message=text
	breakables.apply(0)
	tactics.reset()
	if fx:fx.reset()
	for p in players.values():p.queue_free()
	players.clear()
	if practice:
		practice.queue_free()
		practice=null
		supplies.queue_free()
		supplies=field_supplies
	if sounds:sounds.reset()
	if graphics:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		ui.close_controls()
		ring.hide()
		menu_camera()

func add_player(id:int,bot:bool):
	if id<1 or id>30:return
	if players.has(id):retire(id)
	var p:=Soldier.new()
	p.setup(id,bot)
	p.team_size=team_size
	p.reverse_start=round_no%2==1
	add_child(p)
	players[id]=p
	if id==me:p.role=chosen
	p.spawn()
	if practice:practice.place(p)
	if id==me:
		yaw=p.yaw
		pitch=0
	elif not bot:p.since_input=101
	if players.size()==30:
		if online and host and Teams.humans(self,0)+Teams.humans(self,1)==0:Teams.opening(self)
		print("ARENE 30 PLACES")

func retire(id:int):
	tactics.forget(id)
	for p in players.values():p.damage_log.erase(id)
	players[id].collision_layer=0
	players[id].queue_free()
	players.erase(id)

func drop_player(id:int):
	if not players.has(id) or id==me:return
	if sounds:sounds.tracks.erase(id)
	retire(id)
	if not online and id<=6:add_player(id,true)

func pause_match():
	paused=not paused
	if sounds and not online:sounds.pause_offline(paused)
	wait_mouse_release=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if net:net.pending_bits=0
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	buffered=0

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and active and not paused and graphics and not auto_test:
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active and not paused and graphics and not auto_test:
		pause_match()

func _unhandled_input(e):
	if not graphics or auto_test:return
	if ui.configuring:return
	var code:=controls_map.event_code(e)
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if active:pause_match()
			elif net:leave()
	if code==controls_map.bindings["Qualité graphique"]:set_quality((quality+1)%3)
	if not active or paused:return
	if code:
		match controls_map.bindings.find_key(code):
			"Tirer":buffered|=1
			"Sauter":buffered|=4
			"Recharger":buffered|=8
			"Capacité":buffered|=16
			"Capacité secondaire":buffered|=Soldier.SECONDARY
			"Corps à corps":buffered|=Soldier.MELEE
			"Interagir / aider":buffered|=Soldier.INTERACT
	if e is InputEventMouseMotion:
		var scale_aim:=mouse_scale*tan(deg_to_rad(cam.fov*0.5))
		yaw=wrapf(yaw-e.relative.x*scale_aim,-PI,PI)
		pitch=clampf(pitch-e.relative.y*scale_aim,-1.48,1.48)

func controls(p:Soldier):
	p.keys=0
	p.move=Vector2.ZERO
	if paused or auto_test or not graphics:return
	p.yaw=yaw
	p.pitch=pitch
	p.move=controls_map.movement()
	p.keys=buffered
	buffered=0
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):wait_mouse_release=false
	if controls_map.held("Tirer") and not wait_mouse_release:p.keys|=1
	if controls_map.held("Capacité"):p.keys|=Soldier.CHANNEL
	if controls_map.held("Courir"):p.keys|=2
	if controls_map.held("Viser"):p.keys|=32
	if controls_map.held("Interagir / aider"):p.keys|=64
	if controls_map.held("S’accroupir"):p.keys|=Soldier.CROUCH
	if not host and net:net.pending_bits|=p.keys&(29|Soldier.INTERACT|Soldier.SECONDARY|Soldier.MELEE)

func _physics_process(dt):
	timer+=1
	if serveur:serveur.poll()
	if net:net.poll(self,dt)
	if not active or (paused and not online):return
	session_time+=dt
	var hero:Soldier=players.get(me)
	if hero:controls(hero)
	if host:
		if winner<0:
			supplies.advance(dt)
			tactics.advance(dt)
			for p in players.values():
				if winner>=0:break
				if p.bot:
					if practice:practice.update_target(p,hero,dt)
					elif timer%4==p.slot%4:brain(p)
				elif p.slot!=me:
					p.since_input+=dt
					if p.since_input>0.35:
						p.keys=0
						p.move=Vector2.ZERO
				tick(p,dt)
				if winner>=0:break
			if winner<0 and not practice:control_point(dt)
		else:
			restart=maxf(restart-dt,0)
			if restart<=0:
				new_round()
				if hero:
					yaw=hero.yaw
					pitch=0
		if serveur and online and timer%2==0:serveur.broadcast()
	else:
		if timer%2==0:
			hero.role=chosen
			net.send_input(hero)
		if winner<0:hero.travel(dt)
		for p in players.values():
			p.swing=maxf(0,p.swing-dt)
			if p.slot!=me:p.position=p.position.lerp(p.target,0.32)
	if graphics:
		ring.visible=not practice and players.size()>2
		near_case=supplies.nearest(hero,true) if hero.hp>0 else -1
		supplies.animate(players,dt)
		gain_time=maxf(0,gain_time-dt)
		transfer_time=maxf(0,transfer_time-dt)
		if seen_pickups!=hero.pickups:
			seen_pickups=hero.pickups
			gain_time=1.6
		for p in players.values():p.show_model(models,p.slot==me)
		var eye:=hero.eye()
		cam.position=Vector3(eye.x,lerpf(cam.position.y,eye.y,0.32) if absf(cam.position.y-eye.y)<0.9 else eye.y,eye.z)
		cam.rotation=Vector3(pitch,yaw,0)
		gear.update(hero,dt)
		fx.sync(dt)
		if host or (net and not net.first):sounds.update(self,dt)
		hit=maxf(0,hit-dt)
		red=maxf(0,red-dt)

func duel()->bool:
	return not online and players.size()==2

func finish_duel(loser:Soldier):
	if winner<0:
		winner=1-loser.team
		restart=2.0
		loser.hp=0
		loser.down=0.0

func new_round():
	if sounds:sounds.reset()
	breakables.apply(0)
	supplies.reset()
	gain_time=0
	tactics.reset()
	bots.reset()
	if fx:fx.reset()
	round_no=(round_no+1)%256
	score=[0.0,0.0]
	held=-1
	contested=false
	winner=-1
	restart=0.0
	for p in players.values():
		p.reverse_start=round_no%2==1
		# Après un aller-retour, alterner les flancs sans changer les rôles.
		if team_size==3 and not practice and round_no%2==0 and p.spawn_lane in [5,10]:
			p.spawn_lane=15-p.spawn_lane
		p.reset_round()

func control_point(dt:float):
	if players.size()<=2:
		held=-1
		return
	var count:=[0,0]
	for p in players.values():
		if p.hp>0 and p.position.distance_to(POINT)<5:
			if not p.revived:p.safe=0
			count[p.team]+=1
			p.on_point+=dt
	held=-1
	contested=count[0]>0 and count[1]>0
	if contested:
		held=2
		if full_match and absi(count[0]-count[1])>=2:held=0 if count[0]>count[1] else 1
	elif count[0]:held=0
	elif count[1]:held=1
	if held in [0,1]:
		score[held]=minf(100,score[held]+dt*(1.35 if contested else 3.0))
		if score[held]>=100:
			winner=held
			restart=7.0 if online else 9.0

func ray(a:Vector3,b:Vector3,exclude:Array,mask:int)->Dictionary:
	var q:=PhysicsRayQueryParameters3D.create(a,b,mask,exclude)
	return get_world_3d().direct_space_state.intersect_ray(q)

func patient(p:Soldier)->int:
	for other in players.values():
		if other.team!=p.team or other.hp>0 or other==p or other.revived:continue
		if p.position.distance_to(other.position)<2.65 and ray(p.eye(),other.eye(),[],1).is_empty():return other.slot
	return 0

func respawn(p:Soldier):
	if practice:
		p.spawn()
		practice.place(p)
		if p.slot==me:
			yaw=p.yaw
			pitch=0
		return
	# Une nouvelle vie permet d'essayer une autre approche. Ne pas déplacer
	# les coéquipiers ni modifier les places réservées au prochain départ.
	var lane:=p.spawn_lane
	if not p.bot and not duel():
		for step in [5,10,0]:
			var candidate:int=(p.entry+step)%15
			var pos:=p.reinforcement_position(candidate)
			var clear:=true
			for q:Soldier in players.values():
				if p==q:continue
				var dist:=q.position.distance_squared_to(pos)
				if dist<1 or (p.team!=q.team and q.hp>0 and dist<144):
					clear=false
					break
			if clear:
				lane=candidate
				break
	p.spawn(lane,true)
	if p.slot==me:
		yaw=p.yaw
		pitch=0

func tick(p:Soldier,dt:float):
	p.safe=maxf(0,p.safe-dt)
	p.cooldown=maxf(0,p.cooldown-dt)
	p.mark_cd=maxf(0,p.mark_cd-dt)
	p.mark_time=maxf(0,p.mark_time-dt)
	p.next_shot=maxf(0,p.next_shot-dt)
	p.update_secondary(dt)
	p.damaged=maxf(0,p.damaged-dt)
	p.travel(dt)
	if p.position.y< -8:
		tactics.stop(p)
		if duel():
			finish_duel(p)
			return
		respawn(p)
		return
	if p.hp==0:
		p.keys=0
		if practice:p.down=minf(p.down,2.0)
		p.down=maxf(0,p.down-dt)
		if p.down<=0:respawn(p)
		return
	p.advance_reload(dt)
	var interact:=bool(p.keys&Soldier.INTERACT)
	var requests:=p.keys
	p.keys&=~(4|8|Soldier.INTERACT|Soldier.SECONDARY|Soldier.MELEE)
	if p.cloak>0 and requests&(1|Soldier.MELEE|Soldier.SECONDARY):
		p.uncloak()
		requests&=~Soldier.SECONDARY
	if p.dash>0 or p.vault>0:
		p.keys&=~16
		return
	if p.swing>0:
		var before:=p.swing
		p.swing=maxf(0,before-dt)
		var impact:=Soldier.SWING-Soldier.CONTACT+0.00001
		if p.ambush:
			var victim:=ambush_target(p)
			if not victim or victim.slot!=p.ambush:
				p.cancel_ambush()
			elif p.swing<=impact:
				p.ambush=0
				tactics.damage(p,victim,victim.hp+victim.armor)
		elif before>impact and p.swing<=impact:
			strike(p,strike_target(p))
		p.keys&=~16
		return
	if p.chest>=0 and supplies.nearest(p,true)!=p.chest:p.chest=-1
	var ally_id:=patient(p) if interact or p.keys&64 else 0
	if ally_id and p.keys&64 and p.damaged<=0:
		tactics.stop(p)
		p.chest=-1
		p.keys&=~16
		if p.aiding!=ally_id:p.aid=0
		p.aiding=ally_id
		p.aid+=dt
		if p.aid>=(2 if p.role==0 else 4)-0.00001:
			var ally:Soldier=players[ally_id]
			ally.hp=55
			ally.down=0
			ally.revived=true
			ally.safe=1.5
			p.aid=0
			p.saves+=1
		return
	p.aid=0
	p.aiding=0
	if requests&Soldier.MELEE and p.reveal<=0 and p.action<=0 and p.reload_time<=0:
		p.seeking_heal=false
		p.swing=Soldier.SWING
		p.quiet=0
		var victim:=ambush_target(p)
		if victim:
			p.ambush=victim.slot
			p.swing+=Soldier.AMBUSH_TIME-Soldier.CONTACT
		p.swing_pitch=p.pitch
		p.chest=-1
		p.safe=0
		p.focus=0
		p.observing=0
		p.keys&=~16
		return
	tactics.ability(p,dt)
	p.keys&=~16
	tactics.observe(p,dt)
	if p.action>0:
		p.chest=-1
		return
	if interact and not ally_id:supplies.interact(p)
	if requests&Soldier.SECONDARY:tactics.secondary(p)
	elif requests&8:p.begin_reload()
	if p.keys&1 and p.next_shot<=0.000001:fire(p)

# La cible est choisie par le premier rayon visible, jamais par le client.
# Le même contrôle sert à l'indication, au départ et pendant toute la prise.
func ambush_target(p:Soldier)->Soldier:
	if p.role!=Soldier.TRAVERSE or p.hp<=0 or p.vault>0 or p.aid>0 or p.reload_time>0:return null
	var origin:=p.eye()
	var hit:=ray(origin,origin+p.aim()*Soldier.REACH,[p.get_rid()],3)
	var q=hit.get("collider")
	if not q is Soldier or q.team==p.team or q.hp<=0 or q.safe>0:return null
	var offset:Vector3=p.position-q.position
	if offset.length_squared()>Soldier.REACH*Soldier.REACH:return null
	offset.y=0
	if offset.normalized().dot(Vector3.BACK.rotated(Vector3.UP,q.yaw))<0.70710678:return null
	if tactics.barrier(origin,hit.position):return null
	return q

func strike_target(p:Soldier)->Dictionary:
	var origin:=p.eye()
	var end:=origin+p.aim()*Soldier.REACH
	var exclude:=[p.get_rid()]
	var hit_info:=ray(origin,end,exclude,3)
	p.swing_pitch=p.pitch
	# Au contact, la main courante passe sous le réticule. Balayer vers
	# le bas depuis les yeux, sans jamais prolonger un rayon à travers un mur.
	if hit_info.is_empty() and p.pitch<=0.12:
		for angle in [0.22,0.42,0.55,0.70,0.83,1.0,1.12,1.28]:
			var dir:=-Basis.from_euler(Vector3(-angle,p.yaw,0)).z
			var low:=ray(origin,origin+dir*Soldier.REACH,exclude,3)
			if low and low.collider is StaticBody3D and low.collider in breakables.obstacles:
				p.swing_pitch=-angle
				return low
	return hit_info

func strike(p:Soldier,hit_info:Dictionary):
	var origin:=p.eye()
	var end:=origin+p.aim()*Soldier.REACH
	var guard:=tactics.barrier(origin,hit_info.get("position",end))
	if guard:
		tactics.block(guard,Soldier.MELEE_DAMAGE,p.team)
	elif hit_info:
		var target=hit_info.collider
		if target is Soldier:
			tactics.damage(p,target,Soldier.MELEE_DAMAGE)
		elif target is StaticBody3D:
			breakables.smash(target)

func fire(p:Soldier):
	if p.cloak>0:
		p.uncloak()
		return
	if p.reveal>0 or p.dash>0 or p.vault>0:return
	if p.hp<=0 or p.ammo<=0 or p.reload_time>0 or p.action>0 or p.aid>0 or p.swing>0:return
	p.quiet=0
	p.shots+=1
	p.ammo-=1
	p.next_shot=Soldier.CADENCE[p.role]
	if p.bot and p.role!=2 and p.shots%3==0:p.next_shot+=randf_range(0.18,0.36)
	p.safe=0
	p.surface_hit=0
	p.impact_cm=0
	effect(p)
	var dir:=p.aim()
	if p.bot:
		var spread:=0.023 if p.role==2 else 0.052
		dir=(dir+Vector3(randf_range(-spread,spread),randf_range(-spread,spread),randf_range(-spread,spread))).normalized()
	var result:=ray(p.eye(),p.eye()+dir*140,[p.get_rid()],3)
	if tactics.intercept(p,p.eye(),result.get("position",p.eye()+dir*140)):return
	if result.is_empty():return
	var other=result.collider
	if not other is Soldier:
		p.surface_hit=2 if other.get_parent()==supplies or other.is_in_group("metal") else 1
		p.impact_cm=roundi(p.eye().distance_to(result.position)*100)
		if sounds:sounds.scenery(result.position,p.surface_hit==2)
		return
	if other.team==p.team or other.hp<=0 or other.safe>0:return
	var headshot:bool=result.position.y-other.position.y>other.eye_height()-0.15
	tactics.damage(p,other,p.bullet_damage(headshot,p.eye().distance_to(result.position)))

func effect(p:Soldier):
	if sounds:sounds.shot(p,p.slot==me)
	if graphics:
		if p.slot!=me:p.flash_time=0.067
		if p.slot==me:
			gear.kick=1
			pitch=minf(pitch+0.006,1.48)

func brain(p:Soldier):
	bots.think(p)
