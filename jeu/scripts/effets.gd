extends Node3D

const Tactics=preload("res://scripts/tactique.gd")
const Soldier=preload("res://scripts/soldat.gd")
var game
var props:={}
var smoke:=ShaderMaterial.new()
var alloy:StandardMaterial3D
var trim:StandardMaterial3D
var glass:StandardMaterial3D
var lights:=[]
var seen:={}
var rubble:Array[Shard]=[]
var rng:=RandomNumberGenerator.new()
var dust:=StandardMaterial3D.new()

class Shard:
	var node:MeshInstance3D
	var velocity:Vector3
	var spin:Vector3
	var radius:float
	var life:float

func setup(match_node):
	game=match_node
	var puff:=GradientTexture2D.new()
	puff.fill=GradientTexture2D.FILL_RADIAL
	puff.fill_from=Vector2(0.5,0.5)
	puff.fill_to=Vector2(1,0.5)
	puff.gradient=Gradient.new()
	puff.gradient.colors=PackedColorArray([Color("d6c7af8c"),Color("d6c7af00")])
	dust.albedo_texture=puff
	dust.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	dust.billboard_keep_scale=true
	dust.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	alloy=game.gear.paint(Color("243137"),0.65)
	trim=game.gear.paint(Color("566663"),0.44)
	glass=game.gear.paint(Color("47757e42"),0.08)
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	for tint in ["7af6be","ff823c","ffcf62"]:
		lights.append(game.gear.paint(Color(tint),0.1,true))
	smoke.shader=Shader.new()
	smoke.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_prepass_alpha;
varying vec3 coord;
float hash(vec3 p){
	p=fract(p*.1031);
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float mist(vec3 p){
	vec3 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
	mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){
	coord=VERTEX;
	VERTEX*=1.11;
}
void fragment(){
	vec3 p=coord*1.08-vec3(TIME*.11,TIME*.45,TIME*.08);
	float w=mist(p)*.56+mist(p*2.6)*.27+mist(p*6.0)*.12+mist(p*12.0)*.05;
	float facing=abs(dot(normalize(NORMAL),VIEW));
	float edge=smoothstep(.10,.66,facing+(w-.49)*.72);
	float shade=clamp(w*1.52-.23+coord.y*.057,0.,1.);
	ALBEDO=mix(vec3(.028,.036,.042),vec3(.31,.34,.36),shade);
	ALPHA=mix(edge,1.,1.-step(4.1,length(CAMERA_POSITION_WORLD-NODE_POSITION_WORLD)));
}
"""

func reset():
	for prop in props.values():prop.queue_free()
	props.clear()
	for shard in rubble:shard.node.queue_free()
	rubble.clear()

func broken_slab(block:BoxMesh)->Mesh:
	var arrays:=block.get_mesh_arrays()
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var shear:=Vector2(rng.randf_range(-0.8,0.8),rng.randf_range(-0.5,0.5))
	for i in points.size():
		var v:=points[i]
		points[i].x+=shear.dot(Vector2(v.y,v.z))*signf(v.x)*0.85
	arrays[Mesh.ARRAY_VERTEX]=points
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

# Les éclats sont purement visuels. Ils rebondissent sur le terrain sans
# pouvoir bloquer une capsule, une grenade ou le tir d'un autre joueur.
func fracture(rail:MeshInstance3D):
	var center:Vector3=rail.get_meta("centre")
	var axis:Vector3=rail.get_meta("axe")
	game.sounds.play("pierre",false,center,-3,38,0.65)
	game.sounds.play("reception",false,center,-5,28,0.78)
	if center.distance_squared_to(game.cam.position)>45*45:return
	var stone:StandardMaterial3D=game.decor.mats["Mat_006"].duplicate()
	stone.uv1_scale=Vector3(0.12,0.10,1)
	var chip:=PrismMesh.new()
	chip.size=Vector3(0.08,0.077,0.063)
	var column:=CylinderMesh.new()
	column.radial_segments=7
	column.top_radius=0.048
	column.bottom_radius=0.084
	column.height=0.29
	var cloud:=QuadMesh.new()
	var slab:=BoxMesh.new()
	slab.size=Vector3(axis.length()/8,0.145,0.31)
	for i in 68:
		var shard:=Shard.new()
		var pos:=center+axis*(rng.randf()-0.5)
		if i>=48:
			shard.node=piece(self,cloud,dust,pos+Vector3.UP*rng.randf_range(-0.12,0.35))
			shard.life=rng.randf_range(0.42,0.76)
			shard.velocity=Vector3(rng.randf_range(-0.6,0.6),rng.randf_range(0.25,1.1),rng.randf_range(-0.6,0.6))
			rubble.append(shard)
			continue
		var mesh:Mesh=chip
		if i<8:
			mesh=broken_slab(slab)
			pos=center+axis*((i+0.5)/8-0.5)
			pos.y+=0.32
		elif i<20:
			mesh=column
			pos.y+=rng.randf_range(-0.21,0.04)
		else:pos.y+=rng.randf_range(-0.12,0.38)
		shard.node=piece(self,mesh,stone,pos)
		shard.node.rotation.y=atan2(-axis.z,axis.x)
		shard.node.scale=Vector3.ONE*rng.randf_range(0.72,1.04)
		shard.radius=0.09 if i<20 else 0.028
		shard.life=rng.randf_range(1.3,2.1)
		var force:=1.0 if i<20 else 2.0
		shard.velocity=Vector3(rng.randf_range(-1.4,1.4),rng.randf_range(0.4,2.2),rng.randf_range(-1.4,1.4))*force
		shard.spin=Vector3(rng.randf_range(-7,7),rng.randf_range(-4,4),rng.randf_range(-7,7))*force
		rubble.append(shard)

func fall(dt:float):
	for i in range(rubble.size()-1,-1,-1):
		var shard:=rubble[i]
		shard.life-=dt
		if shard.life<=0:
			shard.node.queue_free()
			rubble.remove_at(i)
			continue
		if shard.node.material_override==dust:
			shard.node.position+=shard.velocity*dt
			shard.node.scale=Vector3.ONE*(1.35-shard.life*1.5)
			shard.node.transparency=1-smoothstep(0,0.55,shard.life)
			continue
		if shard.life<0.25:shard.node.scale*=shard.life/(shard.life+dt)
		if shard.velocity.is_zero_approx():continue
		shard.velocity.y-=18*dt
		var pos:=shard.node.position
		var end:=pos+shard.velocity*dt
		var hit:Dictionary=game.ray(pos,end+shard.velocity.normalized()*shard.radius,[],1)
		if hit:
			end=hit.position+hit.normal*shard.radius
			shard.velocity=shard.velocity.bounce(hit.normal)*0.32
			shard.spin*=0.45
			if hit.normal.y>0.6 and shard.velocity.length_squared()<0.45:shard.velocity=Vector3.ZERO
		shard.node.position=end
		shard.node.rotation+=shard.spin*dt

func piece(parent:Node3D,mesh:Mesh,mat:Material,pos:=Vector3.ZERO):
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.position=pos
	part.material_override=mat
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func box(parent:Node3D,size:Vector3,mat:Material,pos:Vector3):
	var mesh:=BoxMesh.new()
	mesh.size=size
	return piece(parent,mesh,mat,pos)

func cylinder(parent:Node3D,radius:float,height:float,mat:Material,y:float):
	var mesh:=CylinderMesh.new()
	mesh.top_radius=radius
	mesh.bottom_radius=radius
	mesh.height=height
	mesh.radial_segments=12
	piece(parent,mesh,mat,Vector3.UP*y)

func model(key:int)->Node3D:
	seen[key]=true
	if props.has(key):return props[key]
	var prop:=Node3D.new()
	add_child(prop)
	props[key]=prop
	return prop

func panel(p:Soldier):
	var key:=100+p.slot
	var fresh:=not props.has(key)
	var root:=model(key)
	root.position=Tactics.shield_center(p)
	root.rotation.y=p.yaw
	if not fresh:return
	var w:=Tactics.SHIELD_WIDTH
	var h:=Tactics.SHIELD_HEIGHT
	box(root,Vector3(w,1.27,0.056),alloy,Vector3(0,-0.415,0))
	box(root,Vector3(w,0.83,0.015),glass,Vector3(0,0.635,0))
	for y in [0.225,1.01,-1.01]:
		box(root,Vector3(w,0.072,0.088),trim,Vector3.UP*y)
	for x in [-1.08,1.08]:
		box(root,Vector3(0.1,h,0.12),alloy,Vector3.RIGHT*x)
		box(root,Vector3(0.045,0.44,0.135),lights[2],Vector3(x,-0.22,0))
	for x in [-0.72,0,0.72]:
		box(root,Vector3(0.66,1.07,0.077),trim,Vector3(x,-0.402,0))
		box(root,Vector3(0.61,1,0.082),alloy,Vector3(x,-0.402,0))
		for y in [-0.8,-0.72,-0.64]:
			box(root,Vector3(0.42,0.026,0.091),trim,Vector3(x,y,0))
		for dx in [-0.25,0.25]:
			for y in [-0.85,0.035]:
				box(root,Vector3(0.034,0.034,0.097),trim,Vector3(x+dx,y,0))
	for x in [-0.72,0.72]:
		for y in [-0.16,-0.31]:
			var stripe:MeshInstance3D=box(root,Vector3(0.27,0.055,0.09),lights[2],Vector3(x,y,0))
			stripe.rotation.z=signf(x)*0.5

func device(d:Tactics.Device,dt:float):
	var key:=d.owner+40*int(d.deployed)
	var fresh:=not props.has(key)
	var root:=model(key)
	root.position=d.pos
	if not d.deployed:root.rotate_x(dt*8)
	if fresh:
		if not d.deployed:
			cylinder(root,0.069,0.18,alloy,0)
			cylinder(root,0.072,0.036,lights[d.kind],0.035)
			cylinder(root,0.041,0.033,trim,0.104)
			box(root,Vector3(0.023,0.12,0.021),trim,Vector3(0.068,0.059,0))
			game.sounds.play("lancer",d.owner==game.me,d.pos,-12)
		elif d.kind==Tactics.SENSOR:
			cylinder(root,0.195,0.145,alloy,-0.05)
			cylinder(root,0.173,0.039,lights[2],0.036)
			cylinder(root,0.146,0.05,trim,0.063)
			cylinder(root,0.04,0.115,lights[2],0.13)
		else:
			var ball:=SphereMesh.new()
			ball.radius=Tactics.RADIUS
			ball.height=2*Tactics.RADIUS
			piece(root,ball,smoke)
			if d.kind==Tactics.FRAG:
				var light:=OmniLight3D.new()
				light.light_color=Color("ff9a47")
				light.omni_range=9.0
				root.add_child(light)
				game.sounds.play("explosion",false,d.pos,-6,75)
			else:game.sounds.play("fumee",false,d.pos,-14,25)
	if not d.deployed:return
	if d.kind==Tactics.SMOKE:
		root.scale=Vector3.ONE*clampf((5.05-d.time)*2.7,0.15,1.0)
	elif d.kind==Tactics.FRAG:
		root.scale=Vector3.ONE*lerpf(0.52,0.12,d.time/0.32)
		root.get_child(0).material_override=lights[1] if d.time>0.20 else smoke
		root.get_child(1).light_energy=10*d.time
	elif d.kind==Tactics.SENSOR:
		if d.alert>0 and not root.get_meta("alert",false):
			game.sounds.play("bip",true,d.pos,-15)
		root.set_meta("alert",d.alert>0)

func sync(dt:float):
	fall(dt)
	seen.clear()
	for p:Soldier in game.players.values():
		if p.role==1 and p.action>0 and p.shield>0:panel(p)
	for d:Tactics.Device in game.tactics.devices.values():device(d,dt)
	for key in props.keys():
		if not seen.has(key):
			props[key].queue_free()
			props.erase(key)
