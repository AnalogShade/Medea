extends CharacterBody3D

const TRAVERSE:=3
const ROLES:=["Suture","Rempart","Vigie","Traverse"]
# Traverse et Suture prennent les mêmes munitions légères.
const CALIBER:=[0,1,2,0]
const AMMO_TYPES:=["Légères","Soutien","Précision"]
const CAPACITY:=[30,40,5,24]
# Les trois premières places desservent trois voies. Décaler les suivantes
# pour répartir aussi les rôles des robots (cycle de trois) entre les voies.
const DEPLOYMENT:=[0,5,10, 6,11,1, 12,2,7, 3,8,13, 9,14,4]
const ALLEY_REINFORCEMENTS:=[
	Vector3(-3.1,-0.87,47),Vector3(3.1,-0.87,47),Vector3(-4.7,-0.87,48.5),
	Vector3(4.7,-0.87,48.5),Vector3(-3.1,-0.87,50)
]
const TERRACE_REINFORCEMENTS:=[
	Vector3(-1.5,5.9,-7.2),Vector3(1.5,5.9,-7.2),Vector3(-3.0,5.9,-7.6),
	Vector3(3.0,5.9,-7.6),Vector3(0,5.9,-7.6)
]
const BODY:=[18,22,55,20]
const HEAD:=[32,40,100,40]
const CADENCE:=[0.115,0.13,1.1,0.10]
const ABILITY_DELAY:=[8.0,18.0,12.0,16.0]
const MAX_HP:=[125,300,175,150]
const ARMOR_MAX:=40
const ARMOR_RATIO:=0.40
const ARMOR_WAIT:=6.0
const ARMOR_RATE:=8.0
const DASH_TIME:=0.30
const DASH_DISTANCE:=6.0
const CLOAK_TIME:=5.0
const REVEAL_TIME:=0.5
const SECONDARY_DELAY:=[10.0,25.0,22.0,9.0]
const SECONDARY:=512
const CHANNEL:=1024
const MELEE:=2048
const SILENCE:=5.0
const VAULT_TIME:=0.8
const AMBUSH_TIME:=0.6
const SWING:=0.6
const CONTACT:=0.2
const REACH:=1.45
const MELEE_DAMAGE:=40
const INTERACT:=256
const RELOAD_SECONDS:=1.8
const STANDING_HEIGHT:=1.82
const LOW_HEIGHT:=1.25
const CROUCH:=128
const LOW_CLIPS:=["Local_Accroupi_Avant","Local_Accroupi_Arriere","Local_Accroupi_Gauche","Local_Accroupi_Droite"]

var slot:int
var spawn_lane:=-1
var entry:=-1
var reinforcement:=false
var team:int
var reverse_start:=false
var team_size:=3
var bot:=false
var role:=0
var role_set:=false
var hp:int=MAX_HP[0]
var armor:=0
var armor_wait:=0.0
var armor_fraction:=0.0
var dash:=0.0
var dash_dir:=Vector3.ZERO
var cloak:=0.0
var reveal:=0.0
var ammo:=0
var reserve:=0
var reload_time:=0.0
var crouched:=false
var stride:=0
var chest:=-1
var use_seq:=0
var reload_seq:=0
var pickups:=0
var last_gain:=0
var down:=0.0
var revived:=false
var safe:=0.0
var ability_seq:=0
var secondary_seq:=0
var melee_seq:=0
var quiet:=0.0
var vault:=0.0
var vault_dir:=Vector3.FORWARD
var ambush:=0
var swing:=0.0
var swing_pitch:=0.0
var secondary_cd:=0.0
var shield:=0
var seeking_heal:=false
var healing:=0
var healing_time:=0.0
var aiding:=0
var observing:=0
var focus:=0.0
var mark_cd:=0.0
var mark_time:=0.0
var mark_pos:=Vector3.ZERO
var mark_target:=0
var damage_log:={}
var assists:=0
var dealt:=0
var restored:=0
var saves:=0
var blocked:=0
var spotted:=0
var on_point:=0.0
var enemy_id:=0
var react:=0.0
var flank:=1
var stuck:=0.0
var last_pos:=Vector3.ZERO
var cooldown:=0.0
var action:=0.0
var aid:=0.0
var yaw:=0.0
var pitch:=0.0
var move:=Vector2.ZERO
var keys:=0
var next_shot:=0.0
var shots:=0
var remote_floor:=0
var surface_hit:=0
var impact_cm:=0
var hits:=0
var kills:=0
var since_input:=0.0
var damaged:=0.0
var phase:=0
var lookout:=-1
var target:=Vector3.ZERO
var route:Array[Vector3]=[]
var visual:Node3D
var anim:AnimationPlayer
var gun:Node3D
var flash_time:=0.0
var muzzle_flash:MeshInstance3D
var rig:Skeleton3D
var hurt_shape:CollisionShape3D
var clip:=""
var choice:=-1
var walk:=0.0
var is_moving:=false
var camouflaged:=false
var hidden_meshes:={}

func bullet_damage(headshot:bool,distance:float)->int:
	var raw:int=HEAD[role] if headshot else BODY[role]
	if role==TRAVERSE:
		return roundi(raw*lerpf(1.0,0.43,smoothstep(10,30,distance)))
	if role==1:
		return roundi(raw*lerpf(1.0,0.65,smoothstep(15,38,distance)))
	return raw

func cancel_ambush():
	if ambush:
		ambush=0
		swing=0
		next_shot=maxf(next_shot,0.3)

func max_hp()->int:
	return MAX_HP[role]

func health_ratio()->float:
	return float(hp)/max_hp()

# Un robot peut changer de rôle pendant une partie. Conserver la proportion
# de vie restante sans relever un joueur à terre ni relancer son apparition.
func change_role(next:int):
	if role!=next:
		var ratio:=health_ratio()
		role=next
		hp=maxi(1,roundi(ratio*max_hp())) if hp>0 else 0
		reset_protection()
		secondary_cd=0
		mark_time=0
		mark_cd=0
	refill()

func reset_protection():
	quiet=0
	vault=0
	ambush=0
	swing=0
	armor=ARMOR_MAX if role==1 and hp>0 else 0
	armor_wait=0
	armor_fraction=0
	dash=0
	cloak=0
	reveal=0

func absorb(amount:int)->int:
	if role!=1:return amount
	armor_wait=ARMOR_WAIT
	armor_fraction=0
	var prevented:=mini(armor,roundi(amount*ARMOR_RATIO))
	armor-=prevented
	blocked+=prevented
	return amount-prevented

func uncloak():
	if cloak<=0:return
	cloak=0
	reveal=REVEAL_TIME
	next_shot=maxf(next_shot,reveal)

# Les deux charges se reconstituent en série. Le délai total peut atteindre 20 s.
func dash_charges()->int:
	if secondary_cd<=0:return 2
	return 1 if secondary_cd<=SECONDARY_DELAY[0] else 0

func update_secondary(dt:float):
	quiet=maxf(0,quiet-dt)
	if quiet<0.00001:quiet=0
	secondary_cd=maxf(0,secondary_cd-dt)
	if secondary_cd<0.00001:secondary_cd=0
	if hp<=0:return
	if role==1 and armor<ARMOR_MAX:
		var elapsed:=maxf(0,dt-armor_wait)
		armor_wait=maxf(0,armor_wait-dt)
		armor_fraction+=elapsed*ARMOR_RATE
		var gain:=floori(armor_fraction+0.00001)
		armor=mini(ARMOR_MAX,armor+gain)
		armor_fraction-=gain
	if reveal>0:reveal=maxf(0,reveal-dt)
	if cloak>0:
		if cloak<=dt+0.00001:uncloak()
		else:cloak-=dt

func setup(id:int,ai:bool):
	slot=id
	spawn_lane=DEPLOYMENT[floori((id-1)/2.0)]
	team=(id-1)%2
	bot=ai
	role=(id-1)%3
	collision_layer=2
	collision_mask=1
	floor_snap_length=0.32
	floor_max_angle=deg_to_rad(48.0)
	hurt_shape=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.height=STANDING_HEIGHT
	capsule.radius=0.34
	hurt_shape.shape=capsule
	hurt_shape.position.y=STANDING_HEIGHT/2
	add_child(hurt_shape)

func clear_action():
	action=0
	seeking_heal=false
	healing=0
	healing_time=0
	shield=0
	focus=0
	observing=0

func reset_round():
	kills=0
	assists=0
	dealt=0
	restored=0
	saves=0
	blocked=0
	spotted=0
	on_point=0
	cooldown=0
	secondary_cd=0
	mark_cd=0
	mark_time=0
	mark_target=0
	spawn()

func end_of_field()->int:
	return 1-team if reverse_start else team

func wing(lane:=entry)->int:
	if lane<5:return 0
	return -1 if lane<10 else 1

# À l'ouverture, même les flancs partent du fond de la carte.
# Les rangs de l'allée restent à couvert derrière les deux conteneurs.
func start_position(lane:int)->Vector3:
	var side:=wing(lane)
	var index:=lane%5
	if end_of_field()==0:
		if side==0:
			return Vector3(4.6 if index%2 else -4.6,-1.63,55.3+1.15*floori(index/2.0))
		return Vector3(side*(6.0 if index%2==0 else 7.4),-1.5,55.5+index*0.6)
	if side==0:
		return Vector3([-1.35,1.35,-0.7,0.7,0.0][index],5.78,-6.75 if index in [0,1,4] else -8.0)
	return Vector3(side*(2.1+index*0.65),5.78,-8.0 if index%2==0 else -6.75)

# Après une élimination, les trois abris avancés restent disponibles.
func reinforcement_position(lane:int)->Vector3:
	var alley:=end_of_field()==0
	var side:=wing(lane)
	if side==0:return ALLEY_REINFORCEMENTS[lane] if alley else TERRACE_REINFORCEMENTS[lane]
	var index:=lane%5
	var offset:float=[0.0,-1.1,1.1,0.55,-0.55][index]
	var row:float=[0.0,1.1,1.1,2.4,2.4][index]
	if alley:return Vector3(side*(15.9+offset),-0.03 if side<0 else -0.5,39.4+row)
	return Vector3(side*(22.2+offset),0.03,4.85-row*0.83)

func spawn(lane:=spawn_lane,reinforcing:=false):
	entry=lane
	reinforcement=reinforcing
	flank=-1 if lane%2==0 else 1
	position=reinforcement_position(lane) if reinforcing else start_position(lane)
	var side:=wing()
	var alley:=end_of_field()==0
	var exit_pos:Vector3
	if side==0:
		exit_pos=Vector3(0,0,42) if alley else Vector3(flank*10,0,-6.3)
	elif not reinforcing:
		exit_pos=Vector3(side*11,0,45) if alley else Vector3(side*10,0,-6.3)
	else:
		exit_pos=Vector3(side*10.8,0,38.5) if alley else Vector3(side*15,0,2.6)
	yaw=atan2(position.x-exit_pos.x,position.z-exit_pos.z)
	pitch=0
	velocity=Vector3.ZERO
	hp=max_hp()
	reset_protection()
	down=0
	safe=4.5 if reinforcing else 8.5
	refill()
	set_low(false)
	aid=0
	swing=0
	swing_pitch=0
	reload_time=0
	damage_reset()
	clear_action()
	damage_log.clear()
	aiding=0
	enemy_id=0
	react=0
	stuck=0
	last_pos=position
	phase=0
	lookout=-1
	route.clear()
	revived=false
	keys=0
	move=Vector2.ZERO
	target=position

func damage_reset():
	damaged=0
	next_shot=0

func eye()->Vector3:
	return position+Vector3.UP*(eye_height() if hp>0 else 0.48)

func eye_height()->float:
	return 1.06 if crouched else 1.62

func capacity()->int:
	return CAPACITY[role]

func refill():
	ammo=capacity()
	reserve=2*capacity()
	chest=-1
	reload_time=0

func set_low(low:bool):
	if crouched==low:return
	crouched=low
	var height:=LOW_HEIGHT if low else STANDING_HEIGHT
	hurt_shape.shape.height=height
	hurt_shape.position.y=height/2

func begin_reload():
	if hp>0 and ammo<capacity() and reserve>0 and reload_time<=0 and swing<=0:
		reload_time=RELOAD_SECONDS

# Même courbe pour les deux vues. Armé, accélération, contact puis retour.
func strike_time()->float:
	if ambush:return (SWING-CONTACT+AMBUSH_TIME-swing)*CONTACT/AMBUSH_TIME
	return SWING-swing

func strike_pose()->Vector2:
	var t:=strike_time()
	var pull:=smoothstep(0,0.10,t)*(1-smoothstep(0.10,CONTACT,t))
	var thrust:=smoothstep(0.09,CONTACT,t)*(1-smoothstep(0.23,0.52,t))
	return Vector2(pull,thrust)

func advance_reload(dt:float):
	if reload_time<=0:return
	reload_time=maxf(0,reload_time-dt)
	if reload_time<0.00001:
		reload_time=0
		var rounds:=mini(capacity()-ammo,reserve)
		ammo+=rounds
		reserve-=rounds

func aim()->Vector3:
	return -Basis.from_euler(Vector3(pitch,yaw,0)).z

func travel(dt:float):
	var grounded:=is_on_floor()
	# Le balayage de la capsule basse couvre exactement le volume à dégager.
	if hp>0 and vault<=0 and keys&CROUCH:set_low(true)
	elif crouched and not test_move(transform,Vector3.UP*(STANDING_HEIGHT-LOW_HEIGHT)):
		set_low(false)
	var pace:=6.7 if keys&2 else 4.6
	if keys&32:pace=3.0
	if action>0:pace=[3.0,3.2,9.8,4.6][role]
	if quiet>0:pace=minf(pace,5.0)
	if crouched:pace=1.55 if keys&32 else 2.15
	var wish:=Basis(Vector3.UP,yaw)*Vector3(move.x,0,move.y).limit_length()*pace
	if hp<=0:wish=Vector3.ZERO
	if vault>0:
		# Laisser monter la capsule avant de traverser le rebord.
		var speed:=0.0 if vault>0.55 else 5.1
		velocity.x=vault_dir.x*speed
		velocity.z=vault_dir.z*speed
	elif dash>0:
		var speed:=DASH_DISTANCE/DASH_TIME*minf(1,dash/dt)
		velocity.x=dash_dir.x*speed
		velocity.z=dash_dir.z*speed
	else:
		velocity.x=move_toward(velocity.x,wish.x,dt*42)
		velocity.z=move_toward(velocity.z,wish.z,dt*42)
	if grounded and hp>0 and dash<=0 and vault<=0 and not crouched and keys&4:velocity.y=6.2
	else:velocity.y=maxf(-32,velocity.y-20*dt)
	var horizontal:=Vector3(velocity.x,0,velocity.z)*dt
	if grounded and velocity.y<=0 and horizontal.length_squared()>0.00001:
		var obstacle:=KinematicCollision3D.new()
		if test_move(transform,horizontal,obstacle) and obstacle.get_normal().y<0.68:
			var lift:=Vector3.UP*0.25
			var landing:=KinematicCollision3D.new()
			if not test_move(transform,lift) and not test_move(transform.translated(lift),horizontal):
				if test_move(transform.translated(lift+horizontal),-lift,landing) and landing.get_normal().y>0.68:
					position+=lift+landing.get_travel()
	move_and_slide()
	if vault>0:
		vault=maxf(0,vault-dt)
		if vault<0.00001 or is_on_ceiling() or (velocity.y<0 and is_on_floor()):vault=0
	if dash>0:
		dash-=dt
		if dash<0.00001 or is_on_wall():
			dash=0
			velocity.x=0
			velocity.z=0
	position.x=clampf(position.x,-25,25)
	position.z=clampf(position.z,-18,60)
	is_moving=Vector2(velocity.x,velocity.z).length()>0.5
	if crouched:
		if absf(move.x)>absf(move.y):stride=2 if move.x<0 else 3
		else:stride=1 if move.y>0 else 0
	if is_moving and grounded:walk+=dt*pace*2.8

func show_model(models:Array,local:bool):
	if local:return
	if choice!=role:
		if visual:visual.queue_free()
		choice=role
		clip=""
		visual=models[role].instantiate()
		add_child(visual)
		rig=visual.find_child("Skeleton3D",true,false)
		gun=get_parent().gear.rifle(role)
		visual.add_child(gun)
		camouflaged=false
		hidden_meshes.clear()
		for mesh in visual.find_children("*","GeometryInstance3D",true,false):
			hidden_meshes[mesh]=mesh.cast_shadow
		muzzle_flash=gun.find_child("Eclair",true,false)
		var pose:=WeaponPose.new()
		pose.gun=gun
		if role==TRAVERSE:
			pose.blade=get_parent().gear.knife()
			visual.add_child(pose.blade)
			pose.blade.hide()
		pose.owner_body=self
		rig.add_child(pose)
		pose.bind(rig)
		anim=visual.find_child("AnimationPlayer",true,false)
		if anim:
			for a in ["Local_Visee","Local_Course_Fusil","Local_Appel_Aide","Local_Secours_A_Genoux","Running","Alert"]+LOW_CLIPS:
				if anim.has_animation(a):anim.get_animation(a).loop_mode=Animation.LOOP_LINEAR
	if camouflaged!=(cloak>0):
		camouflaged=cloak>0
		for mesh:GeometryInstance3D in hidden_meshes:
			mesh.transparency=0.93 if camouflaged else 0.0
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if camouflaged else hidden_meshes[mesh]
	visual.rotation.y=yaw+PI
	gun.visible=hp>0 and aid<=0 and action<=0
	flash_time=maxf(0,flash_time-get_physics_process_delta_time())
	muzzle_flash.visible=flash_time>0 and role!=TRAVERSE
	if not anim:return
	var next:="Local_Visee"
	if hp==0:next="Local_Appel_Aide" if down<10.65 else "Local_Chute_Cote"
	elif vault>0:next="Vault_with_Rifle"
	elif aid>0:next="Local_Secours_A_Genoux"
	elif reload_time>0:next="Kneeling_Reload" if crouched else "Standing_Reload"
	elif crouched:next=LOW_CLIPS[stride]
	elif is_moving:next="Local_Course_Fusil"
	if not anim.has_animation(next):next="Running" if is_moving else "Alert"
	if next!=clip and anim.has_animation(next):
		clip=next
		var speed:=anim.get_animation(clip).length/RELOAD_SECONDS if clip.ends_with("_Reload") else 1.0
		if clip=="Vault_with_Rifle":speed=anim.get_animation(clip).length/VAULT_TIME
		anim.play(clip,0.14,speed)
		if clip.ends_with("_Reload"):anim.seek((RELOAD_SECONDS-reload_time)*speed,true)
	# Figer le cycle seulement après le fondu vers la posture basse.
	anim.speed_scale=0.0 if clip in LOW_CLIPS and not is_moving and anim.current_animation_position>=0.15 else 1.0


# Appliqué après l'animation. Le fusil suit la paume, y compris pendant la course.
class WeaponPose extends SkeletonModifier3D:
	var gun:Node3D
	var blade:Node3D
	var owner_body:CharacterBody3D
	var wrist:int
	var fingers:int
	var left_arm:int
	var elbow:int
	var fist:int
	var knuckles:int
	var digits:Array[int]=[]
	var right_arm:int
	var spine:int
	var hips:int
	var head:int
	var legs:Array[Vector3i]=[]

	func bind(skeleton:Skeleton3D):
		wrist=skeleton.find_bone("mixamorig_RightHand")
		fingers=skeleton.find_bone("mixamorig_RightHandMiddle1")
		left_arm=skeleton.find_bone("mixamorig_LeftArm")
		elbow=skeleton.find_bone("mixamorig_LeftForeArm")
		fist=skeleton.find_bone("mixamorig_LeftHand")
		knuckles=skeleton.find_bone("mixamorig_LeftHandMiddle1")
		for finger in ["Index","Middle","Ring","Pinky","Thumb"]:
			for joint in [1,2]:
				digits.append(skeleton.find_bone("mixamorig_LeftHand"+finger+str(joint)))
		right_arm=skeleton.find_bone("mixamorig_RightArm")
		spine=skeleton.find_bone("mixamorig_Spine2")
		hips=skeleton.find_bone("mixamorig_Hips")
		head=skeleton.find_bone("mixamorig_Head")
		for side in ["mixamorig_Left","mixamorig_Right"]:
			legs.append(Vector3i(skeleton.find_bone(side+"UpLeg"),skeleton.find_bone(side+"Leg"),skeleton.find_bone(side+"Foot")))

	# Les cycles importés laissent la tête à 1,35 m. Plier les jambes
	# jusqu’à la hauteur de tir, en conservant les appuis de chaque cycle.
	func bend(sk:Skeleton3D):
		var drop:=clampf(sk.get_bone_global_pose(head).origin.y-1.055,0,0.55)
		if drop<0.001:return
		var pelvis:=sk.get_bone_global_pose(hips)
		pelvis.origin.y-=drop
		sk.set_bone_global_pose(hips,pelvis)
		for leg in legs:
			var hip:=sk.get_bone_global_pose(leg.x)
			var knee:=sk.get_bone_global_pose(leg.y)
			var foot:=sk.get_bone_global_pose(leg.z)
			var thigh:=knee.origin-hip.origin
			var shin:=foot.origin-knee.origin
			foot.origin.y+=drop
			var axis:=foot.origin-hip.origin
			var d:=maxf(0.001,axis.length())
			axis/=d
			var along:=(thigh.length_squared()-shin.length_squared()+d*d)/(2*d)
			var pole:=Vector3(0.46 if leg==legs[0] else -0.46,0,1)
			var forward:=(pole-axis*pole.dot(axis)).normalized()
			var joint:=hip.origin+axis*along+forward*sqrt(maxf(0,thigh.length_squared()-along*along))
			hip.basis=Basis(Quaternion(thigh.normalized(),(joint-hip.origin).normalized()))*hip.basis
			knee.origin=joint
			knee.basis=Basis(Quaternion(shin.normalized(),(foot.origin-joint).normalized()))*knee.basis
			sk.set_bone_global_pose(leg.x,hip)
			sk.set_bone_global_pose(leg.y,knee)
			sk.set_bone_global_pose(leg.z,foot)

	# Conserver les longueurs du bras et le cycle de marche sous le geste.
	func punch(sk:Skeleton3D,tilt:Basis,pose:Vector2,weight:float):
		var right:=sk.get_bone_global_pose(right_arm)
		right.basis=Basis(Vector3.RIGHT,weight*0.57)*right.basis
		sk.set_bone_global_pose(right_arm,right)
		var arm:=sk.get_bone_global_pose(left_arm)
		var fore:=sk.get_bone_global_pose(elbow)
		var hand:=sk.get_bone_global_pose(fist)
		var upper:=fore.origin-arm.origin
		var lower:=hand.origin-fore.origin
		var palm:=sk.get_bone_global_pose(knuckles).origin-hand.origin
		var axis:=tilt*Vector3(0.20-0.43*pose.y,0.18,1).normalized()
		if blade:
			var sweep:=smoothstep(0.13,0.28,owner_body.strike_time())
			axis=tilt*Vector3(0.47-0.98*sweep,0.08,1).normalized()
		var d:=lerpf(0.23,upper.length()+lower.length()-0.006,pose.y)
		var along:=(upper.length_squared()-lower.length_squared()+d*d)/(2*d)
		var pole:=(tilt*Vector3(0.55,-1,0)).slide(axis).normalized()
		var joint:=axis*along+pole*sqrt(maxf(0,upper.length_squared()-along*along))
		var turn:=Quaternion(upper.normalized(),joint.normalized())
		arm.basis=Basis(Quaternion.IDENTITY.slerp(turn,weight))*arm.basis
		sk.set_bone_global_pose(left_arm,arm)
		turn=Quaternion(lower.normalized(),(axis*d-joint).normalized())
		fore.origin=sk.get_bone_global_pose(elbow).origin
		fore.basis=Basis(Quaternion.IDENTITY.slerp(turn,weight))*fore.basis
		sk.set_bone_global_pose(elbow,fore)
		hand.origin=sk.get_bone_global_pose(fist).origin
		turn=Quaternion(palm.normalized(),axis)
		hand.basis=Basis(axis,-2.48*weight)*Basis(Quaternion.IDENTITY.slerp(turn,weight))*hand.basis
		sk.set_bone_global_pose(fist,hand)
		var curl:=(sk.get_bone_global_pose(digits[6]).origin-sk.get_bone_global_pose(digits[0]).origin).normalized()
		var thumb:=axis.cross(curl).normalized()
		for i in digits.size():
			var joint_pose:=sk.get_bone_global_pose(digits[i])
			var degrees:float=[73,32,44,32,33,29,32,26,20,29][i]
			if blade and i<8:degrees+=12.0
			joint_pose.basis=Basis(curl if i<8 else thumb,deg_to_rad(degrees)*weight)*joint_pose.basis
			sk.set_bone_global_pose(digits[i],joint_pose)

	func _process_modification():
		if blade:blade.hide()
		if not gun.visible:return
		var sk:=get_skeleton()
		if owner_body.crouched:bend(sk)
		var pose:Vector2=owner_body.strike_pose()
		var weight:=minf(1,pose.x+pose.y)
		var angle:=clampf(lerpf(owner_body.pitch,owner_body.swing_pitch,pose.y),-1.1,1.1)
		var torso:=sk.get_bone_global_pose(spine)
		var tilt:=Basis(Vector3.RIGHT,-angle)
		torso.basis=tilt*Basis(Vector3.UP,0.32*pose.x-0.58*pose.y)*torso.basis
		torso.origin+=tilt*Vector3(0,-0.045,0.13)*pose.y
		sk.set_bone_global_pose(spine,torso)
		if weight>0:punch(sk,tilt,pose,weight)
		if blade and weight>0.25:
			var grip:=sk.get_bone_global_pose(fist).origin.lerp(sk.get_bone_global_pose(knuckles).origin,0.82)
			var edge:=tilt*Basis.looking_at(Vector3(-0.75,0.4,0.57),Vector3.UP)
			blade.global_transform=sk.global_transform*Transform3D(edge,grip)
			blade.show()
		var palm:=sk.get_bone_global_pose(wrist).origin.lerp(sk.get_bone_global_pose(fingers).origin,0.68)
		var reload_t:=sin(PI*clampf(owner_body.reload_time/RELOAD_SECONDS,0,1))
		var dip:=0.13 if owner_body.clip=="Local_Course_Fusil" else 0.0
		var pivot:=palm+tilt*Vector3(0.042,0.0,0)
		var direction:=tilt*Basis.from_euler(Vector3(0.37*reload_t-dip-0.52*weight,PI+0.12,0.28*reload_t-0.4*weight))
		gun.global_transform=sk.global_transform*Transform3D(direction,pivot)
