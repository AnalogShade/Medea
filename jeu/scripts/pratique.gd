extends Node3D

const Soldier=preload("res://scripts/soldat.gd")
# Au-dessus du parvis, hors de portée de la caméra et des tirs. Le plan XZ
# reste dans les limites de déplacement communes à tous les soldats.
const START:=Vector3(0,400,32)
const CHEST:=START+Vector3(-3.5,0,-4.8)
const ALLY:=3
const MOVING:=4
const LOW_HP:=40
const TARGETS:={
	2:Vector3(0,0,-10),
	ALLY:Vector3(-3.6,0,-7),
	MOVING:Vector3(6,0,-20),
	6:Vector3(-6,0,-30)
}
var reset_in:=0.0
var direction:=1

func place(p:Soldier):
	p.position=START+TARGETS.get(p.slot,Vector3.ZERO)
	p.target=p.position
	p.last_pos=p.position
	p.yaw=atan2(p.position.x-START.x,p.position.z-START.z) if p.bot else 0.0
	p.safe=0
	if p.slot==ALLY:
		p.hp=LOW_HP
		reset_in=0
	if p.slot==MOVING:p.yaw=PI

func update_target(p:Soldier,hero:Soldier,dt:float):
	if p.hp<=0:return
	if p.slot==ALLY and p.hp>LOW_HP:
		if hero.healing==ALLY or reset_in<=0:
			reset_in=4.0
		else:
			reset_in-=dt
			if reset_in<=0:
				p.hp=LOW_HP
				# Le retour à 40 PV ne correspond pas à un impact.
				if get_parent().sounds:get_parent().sounds.tracks.erase(ALLY)
	elif p.slot==MOVING:
		var offset:float=p.position.x-START.x-TARGETS[MOVING].x
		if offset>=1.5:direction=-1
		elif offset<=-1.5:direction=1
		p.keys=Soldier.CROUCH
		p.move.x=-direction*0.42

func build(gear):
	position=START
	var floor_mat:StandardMaterial3D
	var wall:StandardMaterial3D
	if gear:
		floor_mat=concrete("concrete_floor_worn_02",Color("889db5"))
		wall=concrete("concrete_wall_009",Color("cedde4"))
	surface(Vector3(0,-0.15,-16),Vector3(24,0.3,40),floor_mat)
	surface(Vector3(0,7.15,-16),Vector3(24,0.3,40),wall)
	for x in [-12.15,12.15]:
		surface(Vector3(x,3.5,-16),Vector3(0.3,7,40),wall)
	for z in [-36.15,4.15]:
		surface(Vector3(0,3.5,z),Vector3(24,7,0.3),wall)
	if not gear:return

	var dark=gear.paint(Color("253c43"))
	var yellow=gear.paint(Color("ffb33f"))
	var mint=gear.paint(Color("62ebc8"),0,true)
	var white=gear.paint(Color("e1eeec"),0,true)
	for side in [-1,1]:
		box(Vector3(side*11.99,1.1,-16),Vector3(0.02,2.2,40),dark)
		box(Vector3(side*11.97,2.25,-16),Vector3(0.02,0.1,40),yellow)
		box(Vector3(side*9,0,-16),Vector3(0.07,0.01,40),yellow)
		for i in 8:
			var z:=1.5-i*5
			box(Vector3(side*11.91,3.5,z),Vector3(0.15,7,0.18),dark)
			box(Vector3(side*5,6.91,z),Vector3(8,0.16,0.35),dark)
			box(Vector3(side*5,6.82,z),Vector3(7.8,0.04,0.24),white)
		for distance in [10,20,30]:
			lettering("%d m"%distance,Vector3(side*11.94,4.8,-distance),-side*PI/2)
	for x in [-6,0,6]:
		box(Vector3(x,3.5,-35.97),Vector3(5.9,7,0.06),dark)
		box(Vector3(x,0,-16),Vector3(0.035,0.008,32),yellow)
		box(Vector3(x,5.6,-35.92),Vector3(4,0.09,0.04),yellow)
	for id in TARGETS:
		var pos:Vector3=TARGETS[id]
		var color=mint if id==ALLY else yellow
		for side in [-1,1]:
			box(pos+Vector3(0,0,side*0.9),Vector3(4,0.014,0.08),color)
			box(pos+Vector3(side*1.96,0,0),Vector3(0.08,0.014,1.8),color)
	box(Vector3(0,0,0),Vector3(18,0.018,0.14),yellow)

func concrete(folder:String,tint:Color)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=load("res://art/PBR/"+folder+"/Diffuse.jpg")
	mat.albedo_color=tint
	mat.uv1_triplanar=true
	mat.uv1_scale=Vector3.ONE*0.25
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

func surface(pos:Vector3,dimensions:Vector3,mat:StandardMaterial3D):
	var body:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=dimensions
	shape.shape=bounds
	body.add_child(shape)
	body.position=pos
	add_child(body)
	if mat:box(pos,dimensions,mat)

func box(pos:Vector3,dimensions:Vector3,mat:StandardMaterial3D):
	var mesh:=BoxMesh.new()
	mesh.size=dimensions
	mesh.material=mat
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.position=pos
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)

func lettering(caption:String,pos:Vector3,angle:float):
	var label:=Label3D.new()
	label.text=caption
	label.font_size=128
	label.pixel_size=0.007
	label.outline_size=0
	label.position=pos
	label.rotation.y=angle
	add_child(label)
