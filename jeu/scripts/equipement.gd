extends Node3D
const Soldier=preload("res://scripts/soldat.gd")

var weapon:=Node3D.new()
var flash:=OmniLight3D.new()
var kick:=0.0
# Réduire uniformément le modèle et sa distance à la caméra évite de traverser le décor.
const VIEW_SCALE:=0.28
var scenes:Array[PackedScene]=[]
var hands:Array[PackedScene]=[]
var chest_scene:PackedScene
var ammo_scene:PackedScene
var selected:=-1
var view:Node3D
var left:MeshInstance3D
var support:Vector3
var sight_height:float
var scoped:=false
var aim_fraction:=0.0
var blade:Node3D
var knife_scene:PackedScene
var spark:MeshInstance3D
var spark_mesh:=SphereMesh.new()
var fire_color:=paint(Color("ffbb55"),0.0,true)

func paint(c:Color,metal:=0.0,lit:=false)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=c
	mat.metallic=metal
	mat.roughness=0.56
	if lit:
		mat.emission_enabled=true
		mat.emission=c
		mat.emission_energy_multiplier=1.3
	return mat

# Le pivot arrière est intégré au GLB. Chaque calibre occupe un compartiment.
func supply(body:Node3D)->Node3D:
	var model:Node3D=chest_scene.instantiate()
	body.add_child(model)
	var lid:Node3D=model.find_child("Couvercle",true,false)
	for role in Soldier.AMMO_TYPES.size():
		var pack:=Node3D.new()
		pack.name="Lot"+str(role)
		pack.position=Vector3((role-1)*0.27,0.314,0)
		body.add_child(pack)
		for row in [-1,1]:
			var tray:Node3D=ammo_scene.instantiate()
			tray.position.z=0.056*row
			pack.add_child(tray)
		pack.hide()
	return lid

func rifle(role:int)->Node3D:
	var model:Node3D=scenes[role].instantiate()
	var flare:=MeshInstance3D.new()
	flare.name="Eclair"
	flare.mesh=spark_mesh
	flare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.position.z=-0.036
	flare.hide()
	model.find_child("Bouche",true,false).add_child(flare)
	return model

func knife()->Node3D:
	return knife_scene.instantiate()

func equip(role:int):
	blade=null
	if view:view.free()
	selected=role
	kick=0
	aim_fraction=0
	view=rifle(role)
	weapon.add_child(view)
	var arms:Node3D=hands[role].instantiate()
	view.add_child(arms)
	var soldier:Node3D=get_parent().models[role].instantiate()
	var skin:Material=soldier.find_children("*","MeshInstance3D",true,false)[0].get_active_material(0)
	soldier.free()
	for arm in arms.get_children():arm.material_override=skin
	left=arms.get_node("Gauche")
	if role==Soldier.TRAVERSE:
		blade=knife()
		view.add_child(blade)
		blade.hide()
	support=view.find_child("Appui",true,false).position
	if role==0:
		left.scale.x=0.78
		support.x-=0.013
	sight_height=view.find_child("Viseur",true,false).position.y
	flash.position=view.find_child("Bouche",true,false).position+Vector3.FORWARD*0.075
	spark=view.find_child("Eclair",true,false)
	for item in view.find_children("*","MeshInstance3D",true,false):
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.ignore_occlusion_culling=true

func build(cam:Camera3D):
	knife_scene=load("res://art/armes/CouteauTraverse.glb")
	chest_scene=load("res://art/Coffre.glb")
	ammo_scene=load("res://art/Munitions.glb")
	for role in get_parent().ROLES:
		scenes.append(load("res://art/armes/Arme"+role+".glb"))
		hands.append(load("res://art/armes/Bras"+role+".glb"))
	spark_mesh.radius=0.036
	spark_mesh.height=0.072
	spark_mesh.radial_segments=10
	spark_mesh.rings=4
	spark_mesh.material=fire_color
	cam.add_child(weapon)
	weapon.scale=Vector3.ONE*VIEW_SCALE
	flash.light_color=Color("ffc279")
	flash.omni_range=2
	flash.light_energy=0
	weapon.add_child(flash)

func update(p,dt:float):
	if selected!=p.role:equip(p.role)
	var ready:bool=p.hp>0 and p.aid<=0 and p.action<=0
	kick=maxf(0,kick-dt*9)
	var aim:bool=ready and bool(p.keys&32) and p.reload_time<=0 and p.swing<=0 and p.vault<=0
	aim_fraction=move_toward(aim_fraction,float(aim),dt*7.5)
	scoped=aim and selected==2 and aim_fraction>=0.95
	weapon.visible=(ready or (p.hp>0 and p.action>0 and p.role!=1)) and not scoped
	var camera:Camera3D=weapon.get_parent()
	var zoom:=42.0 if selected==2 else 65.0
	camera.fov=lerpf(90.0,zoom,smoothstep(0,1,aim_fraction))
	var bob:float=(0.005 if p.is_moving else 0.001)*(1-aim_fraction)
	var reload_fraction:=clampf(p.reload_time/Soldier.RELOAD_SECONDS,0,1)
	var reloading:=sin(PI*reload_fraction)
	var hip:=Vector3(0.167,-sight_height-0.066,-0.388)
	# Dégager le flanc de la carabine longue, sans décaler sa ligne de visée.
	if selected==Soldier.TRAVERSE:hip=Vector3(0.224,-sight_height-0.056,-0.484)
	# Centre de l'ouverture de chaque viseur sous son bord supérieur.
	var offset:float=[0.017,0.0225,-0.019,0.017][selected]
	var base:=hip.lerp(Vector3(0,-sight_height+offset,-0.435 if selected==1 else -0.363),aim_fraction)
	base+=Vector3(cos(p.walk)*bob,-absf(sin(p.walk))*bob-0.056*reloading,0.033*kick)
	if p.action>0 or p.vault>0:
		base+=Vector3(0.09,-0.085,0.015)
	weapon.position=base*VIEW_SCALE
	weapon.rotation=Vector3(kick*(0.049-0.026*aim_fraction)+reloading*0.24,0.118*(1-aim_fraction),-0.46*reloading)
	if selected==Soldier.TRAVERSE:weapon.rotation+=Vector3(0,0.163,-0.09)*(1-aim_fraction)
	if p.action>0 or p.vault>0:weapon.rotation+=Vector3(-0.23,0.48,-0.29)
	left.position=support.lerp(Vector3(-0.047,-0.073,-0.154),reloading)
	left.position.y-=0.103*sin(reload_fraction*TAU)*reloading
	left.rotation=Vector3(0,0,-0.32*reloading)
	left.scale=Vector3(0.78 if selected==0 else 1.0,1,1)
	left.set_blend_shape_value(0,0.0)
	if blade:blade.hide()
	if p.swing>0:jab(p)
	flash.light_energy=kick*(0.12 if selected==Soldier.TRAVERSE else 0.55)
	spark.visible=kick>0.55 and selected!=Soldier.TRAVERSE

func jab(p:Soldier):
	var pose:=p.strike_pose()
	var t:=p.strike_time()
	var release:=smoothstep(0,0.10,t)*(1-smoothstep(0.34,0.58,t))
	# La main gauche quitte l'appui. Le fusil reste dans la main droite.
	weapon.position+=Vector3(0.10,-0.135,0.05)*release*VIEW_SCALE
	weapon.rotation+=Vector3(-0.45,-0.24,-0.42)*release
	var target:=Vector3(-0.205,-0.13,-0.45)
	target+=Vector3(-0.020,0.038,0.065)*pose.x+Vector3(0.175,0.105,-0.165)*pose.y
	var angles:=Vector3(1.31,-1.22,-2.82-0.40*pose.y)
	if selected==0:angles=Vector3(1.20,-0.95,-3.1-0.4*pose.y)
	if selected==2:angles.z-=0.14
	if blade:
		# Sortir la lame par la gauche et ramener le poignet en travers.
		var sweep:=smoothstep(0.13,0.28,t)
		target=Vector3(lerpf(-0.23,0.09,sweep),-0.17+0.117*pose.y,-0.35-0.23*pose.y)
		angles=Vector3(1.18,-1.03,-2.95+0.65*sweep)
	var rotation:=Basis.from_euler(weapon.rotation).inverse()*Basis.from_euler(angles)
	left.position=support.lerp(weapon.transform.affine_inverse()*(target*VIEW_SCALE),release)
	left.scale=left.scale.lerp(Vector3.ONE,release)
	left.quaternion=Quaternion.IDENTITY.slerp(rotation.get_rotation_quaternion(),release)
	left.set_blend_shape_value(0,release)
	if blade and release>0.3:
		blade.show()
		var pivot:=left.position+Vector3(-0.009,-0.009,0.006)
		var orient:=Basis.from_euler(Vector3(0.88-0.52*pose.y,-0.94,-0.25))
		blade.transform=Transform3D(weapon.basis.orthonormalized().inverse()*orient,pivot)
		blade.scale=Vector3.ONE*smoothstep(0.30,0.8,release)
