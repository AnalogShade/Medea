extends Node

const Soldier=preload("res://scripts/soldat.gd")
const GUNS:=["carabine","soutien","precision","carabine"]
const BUS:=&"Effets"
const CLIPS:="res://audio/"

# Les effets locaux gardent leurs propres lecteurs, même à trente joueurs.
var close:Array[AudioStreamPlayer]=[]
var world:Array[AudioStreamPlayer3D]=[]
var bank:={}
var last:={}
var tracks:={}
var lids:=0
var rng:=RandomNumberGenerator.new()
var listener:Camera3D

class Track:
	var position:Vector3
	var hp:int
	var shots:int
	var hits:int
	var pickups:int
	var reload:float
	var swing:float
	var grounded:=false
	var airborne:=0.0
	var stride:=0.0
	var dry:=false
	var voice:=0.0
	var reaction:=0.0
	var confirmation:=0.0
	var brass:=0.0
	var brass_at:Vector3
	var fall:=0.0

	func snapshot(p:Soldier):
		position=p.position
		hp=p.hp
		shots=p.shots
		hits=p.hits
		pickups=p.pickups
		reload=p.reload_time
		swing=p.swing

# Effets courts générés une seule fois, sans charger de fichiers côté serveur.
func tactical_sound(key:String,duration:float):
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=22050
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var pcm:=PackedByteArray()
	pcm.resize(2*roundi(duration*stream.mix_rate))
	var bass:=0.0
	var phase:=0.0
	for i in range(pcm.size()>>1):
		var t:=i/float(stream.mix_rate)
		var u:=t/duration
		var noise:=rng.randf_range(-1,1)
		bass=lerpf(bass,noise,0.065)
		var value:=0.0
		match key:
			"bip":value=sin(TAU*t*1180)*pow(1-u,2)*0.55
			"lancer":value=(bass*2+noise*0.1)*sin(PI*u)
			"fumee":value=(noise*0.25+bass)*pow(1-u,1.35)
			"explosion":
				phase+=TAU*(40+100*exp(-t*19))/stream.mix_rate
				value=(bass*3+0.46*sin(phase)+noise*exp(-t*13))*exp(-t*3.7)
		pcm.encode_s16(i*2,roundi(30500*clampf(value*minf(1,t*500),-1,1)))
	stream.data=pcm
	bank[key]=[stream]

func build(camera:Camera3D):
	tactical_sound("bip",0.16)
	tactical_sound("lancer",0.28)
	tactical_sound("fumee",1.65)
	tactical_sound("explosion",1.3)
	listener=camera
	for file in ResourceLoader.list_directory(CLIPS):
		if not file.ends_with(".wav"):continue
		var key:=file.get_basename().rsplit("_",true,1)[0]
		if not bank.has(key):bank[key]=[]
		bank[key].append(load(CLIPS+file))
	if AudioServer.get_bus_index(BUS)<0:
		var idx:=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(idx,BUS)
		var limiter:=AudioEffectHardLimiter.new()
		limiter.ceiling_db=-1.5
		AudioServer.add_bus_effect(idx,limiter)
	for i in 16:
		var player:=AudioStreamPlayer.new()
		player.bus=BUS
		add_child(player)
		close.append(player)
	for i in 48:
		var source:=AudioStreamPlayer3D.new()
		source.bus=BUS
		source.attenuation_filter_cutoff_hz=6500
		source.attenuation_filter_db=-13
		add_child(source)
		world.append(source)

func reset():
	for sound in close:sound.stop()
	for source in world:source.stop()
	pause_offline(false)
	tracks.clear()
	lids=0

func pause_offline(value:bool):
	for sound in close:sound.stream_paused=value
	for source in world:source.stream_paused=value

func variant(key:String)->AudioStream:
	var samples:Array=bank[key]
	if samples.size()==1:return samples[0]
	var index:=rng.randi_range(0,samples.size()-2 if last.has(key) else samples.size()-1)
	if last.has(key) and index>=last[key]:index+=1
	last[key]=index
	return samples[index]

func play(key:String,own:bool,where:Vector3,db:float,reach:=20.0,pitch:=1.0,spread:=0.045):
	var player
	if own:
		for sound in close:
			if not sound.playing:
				player=sound
				break
	else:
		# À saturation, remplacer uniquement une source moins audible.
		var dist:=where.distance_to(listener.global_position)
		if dist>=reach:return
		var radius:=minf(6.5,reach*0.16)
		var level:=db+linear_to_db(minf(1,radius/maxf(dist,0.01))*(1-dist/reach))
		var lowest:=level
		for source in world:
			if not source.playing:
				player=source
				break
			var gain:float=source.get_meta(&"niveau")
			if gain<lowest:
				lowest=gain
				player=source
		if player:
			player.global_position=where
			player.unit_size=radius
			player.max_distance=reach
			player.max_db=db
			player.set_meta(&"niveau",level)
	if not player:return
	player.stream=variant(key)
	player.volume_db=db
	player.pitch_scale=pitch*rng.randf_range(1-spread,1+spread)
	player.play()

func shot(p:Soldier,own:bool):
	if p.role==Soldier.TRAVERSE:
		play(GUNS[p.role],own,p.eye(),-14 if own else -23,27,1.23,0.025)
	else:play(GUNS[p.role],own,p.eye(),-6.5 if own else -10.5,100,[1.075,0.92,1.0][p.role],0.023)
	var state:Track=tracks.get(p.slot)
	if state and state.brass<=0 and (own or p.position.distance_to(listener.global_position)<9):
		state.brass=rng.randf_range(0.32,0.42)
		state.brass_at=p.position+Basis(Vector3.UP,p.yaw)*Vector3(0.94,0.09,-0.4)

func scenery(where:Vector3,metal:bool):
	play("metal" if metal else "pierre",false,where,-15 if metal else -10,34)

func movement(p:Soldier,s:Track,own:bool,remote:bool,dt:float):
	var ground:=p.remote_floor<=1 if remote else p.is_on_floor()
	var jumped:=p.remote_floor==3 if remote else p.velocity.y>5.0
	var delta:=p.position-s.position
	var distance:=Vector2(delta.x,delta.z).length()
	if not ground:
		if s.grounded and jumped:
			play("saut",own,p.position,-15)
			if s.voice<=0 and s.reaction<=0:
				play("effort"+str(p.role%3),own,p.eye(),-20,15,1,0.026)
				s.voice=0.44
		s.airborne+=dt
		s.stride=0
	elif not s.grounded:
		if s.airborne>0.16:
			play("reception",own,p.position,-13 if s.airborne>0.44 else -18,24)
		s.airborne=0
		s.stride=0
	elif p.quiet<=0 and p.is_moving and distance>0.003:
		var speed:=minf(distance/dt,9.8)
		var length:=0.95 if p.crouched else clampf(0.96+0.108*speed,1.14,1.98)
		s.stride+=minf(distance,dt*10)
		if s.stride>=length:
			s.stride-=length
			var db:=-28.0 if p.crouched else clampf(-23+speed,-21,-15)
			if p.cloak>0:db-=18
			play("pas",own,p.position,db if own else db+2,11 if p.crouched else 22,0.91+speed*0.025,0.065)
	else:
		s.stride=0.48
	s.grounded=ground

func update_player(p:Soldier,s:Track,own:bool,remote:bool,dt:float):
	s.voice=maxf(0,s.voice-dt)
	if s.brass>0:
		s.brass-=dt
		if s.brass<=0:play("douille",false,s.brass_at,-26,10)
	if s.fall>0:
		s.fall-=dt
		if s.fall<=0 and p.hp==0:play("chute",own,p.position,-13,22)
	if p.hp<s.hp:
		play("impact",own,p.eye(),-8 if own else -11,26)
		if s.voice<=0 and s.reaction<=0:s.reaction=0.115
		if p.hp==0:s.fall=0.29
	# Laisser passer l'attaque du tir avant la réaction humaine.
	if s.reaction>0:
		s.reaction-=dt
		if s.reaction<=0:
			var kind:="terre" if p.hp==0 else "douleur"
			play(kind+str(p.role%3),own,p.eye(),-12 if own else -10,35,1,0.028)
			s.voice=0.94
	if own and p.hits!=s.hits:s.confirmation=0.059
	if s.confirmation>0:
		s.confirmation-=dt
		if s.confirmation<=0:play("touche",true,p.eye(),-12)
	if p.hp<=0:return
	movement(p,s,own,remote,dt)
	if p.swing>s.swing+0.10:
		if p.role==Soldier.TRAVERSE:play("lancer",own,p.eye(),-14,6,1.75)
		else:play("lancer",own,p.eye(),-9,13,1.26)
		if s.voice<=0 and p.role!=Soldier.TRAVERSE:
			play("effort"+str(p.role%3),own,p.eye(),-15,16,1.06)
			s.voice=0.5
	var t:=p.reload_time
	var speed:float=[1.07,0.91,1.0,1.14][p.role]
	if t>0:
		# Franchissements des mêmes seuils à 60 Hz et avec les temps réseau au dixième.
		if s.reload>1.6 and t<=1.6:play("retrait",own,p.eye(),-12,17,speed)
		if s.reload>0.86 and t<=0.86:play("insertion",own,p.eye(),-10,17,speed)
		if s.reload>0.32 and t<=0.32:play("culasse",own,p.eye(),-9,17,speed)
	if p.pickups!=s.pickups:play("lot",own,p.eye(),-12,15,speed)
	if own:
		var dry:=p.ammo==0 and bool(p.keys&1) and t<=0 and p.aid<=0 and p.action<=0 and p.swing<=0
		if dry and not s.dry and p.shots==s.shots:play("vide",true,p.eye(),-10,15,speed)
		s.dry=dry

func update(game,dt:float):
	var open:=0
	for p:Soldier in game.players.values():
		if p.chest>=0:open|=1<<p.chest
		var own:bool=p.slot==game.me
		var remote:bool=not own and not game.host
		var s:Track=tracks.get(p.slot)
		if not s or s.position.distance_squared_to(p.position)>9 or (s.hp==0 and p.hp>0):
			s=Track.new()
			s.grounded=p.remote_floor<=1 if remote else p.is_on_floor()
			tracks[p.slot]=s
		else:update_player(p,s,own,remote,dt)
		s.snapshot(p)
	if lids!=open:
		for i in game.supplies.spots.size():
			if (lids^open)&(1<<i):
				play("ouverture" if open&(1<<i) else "fermeture",false,game.supplies.spots[i]+Vector3.UP*0.42,-14,18)
		lids=open
