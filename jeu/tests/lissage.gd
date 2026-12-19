extends SceneTree

# Vérifie les normales réellement importées, y compris aux coutures UV.
const Game = preload("res://scripts/partie.gd")
var failures := 0

func check_model(name: String):
	var scene := load("res://art/" + name + ".glb") as PackedScene
	if not scene:
		failures += 1
		return
	var model := scene.instantiate()
	var seams := 0
	var triangles := 0
	var flat := 0
	for instance in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = instance.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if normals.size() != positions.size() or indices.is_empty():
				failures += 1
				push_error(name + " : normales ou indices absents")
				continue
			var seen := {}
			for i in positions.size():
				var n: Vector3 = seen.get_or_add(positions[i], normals[i])
				# Tolérance pour la compression des normales à l'import.
				if n.dot(normals[i]) < 0.999:
					seams += 1
			for i in range(0, indices.size(), 3):
				triangles += 1
				var n := normals[indices[i]]
				if n.is_equal_approx(normals[indices[i+1]]) and n.is_equal_approx(normals[indices[i+2]]):
					flat += 1
	model.free()
	print(name, " — triangles à normale constante ", flat, "/", triangles, ", ruptures ", seams)
	# Un panneau plan peut avoir des normales identiques même en Shade Smooth.
	if triangles == 0 or flat * 10 > triangles or seams > 0:
		failures += 1
		push_error("Lissage à vérifier sur " + name)

func _initialize():
	for role in Game.ROLES:
		check_model(role)
		check_model("armes/Bras" + role)
		check_model("armes/Arme" + role)
	for name in ["armes/CouteauTraverse", "Coffre", "Munitions", "parvis/Glacier", "parvis/Rotonde", "parvis/Conteneur", "parvis/Satellite"]:
		check_model(name)
	quit(failures)
