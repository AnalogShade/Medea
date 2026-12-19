extends SceneTree
# Extraire à l'avance la partie jouable, sans décor ni ressources de rendu sur le serveur.
func _initialize():
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://art/source.json"))
	var library: Node = load("res://art/medea.glb").instantiate()
	var meshes := {}
	for n in library.find_children("*","MeshInstance3D",true,false):
		meshes[int(n.name.trim_prefix("Geo_"))] = n.mesh
	var axis := Basis(Vector3.RIGHT,-PI/2)
	var faces := PackedVector3Array()
	for row in data.instances:
		if not row[1].left(2).is_valid_int() or row[1].left(2) in ["11","12","15"]: continue
		var t: Array = row[2]
		var b := Basis(Vector3(t[0],t[4],t[8]),Vector3(t[1],t[5],t[9]),Vector3(t[2],t[6],t[10]))
		var tr := Transform3D(axis*b*axis.inverse(),axis*Vector3(t[3],t[7],t[11]))
		var mesh:Mesh=meshes[int(row[0])]
		var triangles:PackedVector3Array
		if row[1].begins_with("04 |"):
			triangles=preload("res://tests/balustrades.gd").new().bake(mesh,tr)
			if triangles.is_empty():
				push_error("Échec de l'export des balustrades")
				quit(1)
				return
		else:triangles=tr*mesh.get_faces()
		for i in range(0,triangles.size(),3):
			var a:=triangles[i]
			var c:=triangles[i+1]
			var d:=triangles[i+2]
			if minf(a.y,minf(c.y,d.y))>10 or minf(a.z,minf(c.z,d.z))>67 or maxf(a.z,maxf(c.z,d.z))< -24: continue
			if minf(a.x,minf(c.x,d.x))>32 or maxf(a.x,maxf(c.x,d.x))< -32: continue
			if (c-a).cross(d-a).length_squared() < 0.00000000001: continue
			faces.append(a)
			faces.append(c)
			faces.append(d)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision=true
	shape.set_faces(faces)
	var status := ResourceSaver.save(shape,"res://art/sol.res",ResourceSaver.FLAG_COMPRESS)
	print("COLLISIONS ",faces.size()/3," triangles, erreur ",status)
	library.free()
	quit(status)
