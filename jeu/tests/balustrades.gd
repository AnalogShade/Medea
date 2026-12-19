extends RefCounted

# Préparation hors ligne de Geo_037. Les joints des mains courantes
# correspondent aux piliers. L'ordre des travées fixe leurs bits réseau.
var spans:Array[Vector2]=[]
var axes:Array[Vector3]=[]
var pillars:Array[Vector2]=[]

func row(a:Vector2,b:Vector2,count:int):
	for i in count:
		pillars.append(a.lerp(b,float(i)/count))
		spans.append(a.lerp(b,(i+0.5)/count))
		axes.append(Vector3(b.x-a.x,0,b.y-a.y)/count)
	pillars.append(b)

func nearest(points:Array[Vector2],p:Vector2)->int:
	var index:=-1
	var distance:=INF
	for i in points.size():
		var d:=points[i].distance_squared_to(p)
		if d<distance:
			distance=d
			index=i
	return index

func section(material:String,box:AABB,normal:Vector3)->int:
	var pos:=box.get_center()
	# L'étage supérieur, les fondations et la plinthe restent dans sol.res.
	if pos.y<5.90 or pos.y>7.0:return -1
	var point:=Vector2(pos.x,pos.z)
	var size:=maxf(box.size.x,box.size.z)
	if material=="Mat_006":
		if pos.y<6.5:return -1
		# Pour une face d'extrémité, se décaler vers l'intérieur du bloc.
		if size<0.5:point-=Vector2(normal.x,normal.z)*1.35
	elif material=="Mat_000":
		if size>0.30:point=pillars[nearest(pillars,point)]
	else:return -1
	return nearest(spans,point)

func save_scene(node:Node3D,path:String)->Error:
	var scene:=PackedScene.new()
	var result:=scene.pack(node)
	if result==OK:result=ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS)
	node.free()
	return result

func bake(mesh:Mesh,tr:Transform3D)->PackedVector3Array:
	row(Vector2(-2.9,6.15),Vector2(2.9,6.15),2)
	for side in [-1,1]:
		row(Vector2(side*2.9,6.15),Vector2(side*8,3.10),2)
		row(Vector2(side*8,3.10),Vector2(side*8,-3.06),2)
		row(Vector2(side*11.30,-2.92),Vector2(side*11.30,2.48),2)
		row(Vector2(side*11.30,2.48),Vector2(side*14.35,2.48),1)
	row(Vector2(-14,-9.24),Vector2(14,-9.24),8)
	var pieces:={}
	for id in range(-1,spans.size()):pieces[id]=ArrayMesh.new()
	for s in mesh.get_surface_count():
		var material:=mesh.surface_get_material(s).resource_name
		var arrays:=mesh.surface_get_arrays(s)
		var vertices:PackedVector3Array=tr*arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var surfaces:={}
		for i in range(0,indices.size(),3):
			var a:=vertices[indices[i]]
			var bounds:=AABB(a,Vector3.ZERO).expand(vertices[indices[i+1]]).expand(vertices[indices[i+2]])
			var id:=section(material,bounds,tr.basis*normals[indices[i]])
			if not surfaces.has(id):
				surfaces[id]=SurfaceTool.new()
				surfaces[id].begin(Mesh.PRIMITIVE_TRIANGLES)
			var st:SurfaceTool=surfaces[id]
			for j in 3:
				var k:=indices[i+j]
				st.set_uv(uv[k])
				st.set_normal(tr.basis*normals[k])
				st.add_vertex(vertices[k])
		for id in surfaces:
			var st:SurfaceTool=surfaces[id]
			st.index()
			st.generate_tangents()
			var part:ArrayMesh=st.commit(pieces[id])
			part.surface_set_name(part.get_surface_count()-1,material)
	var fixed:=MeshInstance3D.new()
	fixed.name="Socle"
	fixed.mesh=pieces[-1]
	var faces:=fixed.mesh.get_faces()
	var bodies:=Node3D.new()
	bodies.name="Balustrades"
	for id in spans.size():
		var part:=MeshInstance3D.new()
		part.name="Rampe%d"%id
		part.mesh=pieces[id]
		part.set_meta("centre",Vector3(spans[id].x,6.32,spans[id].y))
		part.set_meta("axe",axes[id])
		fixed.add_child(part)
		part.owner=fixed
		var body:=StaticBody3D.new()
		body.name=part.name
		bodies.add_child(body)
		body.owner=bodies
		var collider:=CollisionShape3D.new()
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		var geometry:=part.mesh.get_faces()
		shape.set_faces(geometry)
		# Conserver des points réels sur les balustres et les piliers pour
		# tester l'exposition au souffle sans charger le rendu sur le serveur.
		var samples:={}
		for point in geometry:samples[point.snapped(Vector3.ONE*0.18)]=point
		for k in 16:
			var top:Vector3=part.get_meta("centre")+axes[id]*((k+0.5)/16-0.5)+Vector3.UP*0.36
			samples[top]=top
		body.set_meta("souffle",PackedVector3Array(samples.values()))
		collider.shape=shape
		body.add_child(collider)
		collider.owner=bodies
		print(part.name," ",part.get_aabb())
	var physics:=save_scene(bodies,"res://art/rampes.scn")
	var visuals:=save_scene(fixed,"res://art/balustrades.scn")
	if physics!=OK or visuals!=OK:return PackedVector3Array()
	return faces
