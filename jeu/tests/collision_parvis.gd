extends SceneTree

# À relancer après import des GLB. Seules les formes sont livrées au serveur.
func _initialize():
	for asset in ["Rotonde","Glacier","Satellite","Conteneur"]:
		var path:String="res://art/parvis/"+asset
		var model:Node3D=load(path+".glb").instantiate()
		var meshes:=model.find_children("*","MeshInstance3D",true,false)
		assert(meshes.size()==1)
		var mesh:MeshInstance3D=meshes[0]
		var faces:=mesh.mesh.get_faces()
		var current:Node3D=mesh
		while current:
			faces=current.transform*faces
			current=current.get_parent() as Node3D
		var shape:=ConcavePolygonShape3D.new()
		shape.backface_collision=true
		shape.set_faces(faces)
		var err:=ResourceSaver.save(shape,path+".res",ResourceSaver.FLAG_COMPRESS)
		assert(err==OK)
		print(asset," ",mesh.get_aabb()," faces ",faces.size()/3)
		model.free()
	quit()
