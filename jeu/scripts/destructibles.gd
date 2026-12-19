extends Node3D

# Un bit par obstacle. Seul le serveur décide des ruptures. Une copie
# complète tient dans chaque état, même pour une arrivée en cours de manche.
var broken:=0
var obstacles:Array[StaticBody3D]=[]
var visuals:Array[MeshInstance3D]=[]

func build(decor):
	var bodies:Node3D=load("res://art/rampes.scn").instantiate()
	add_child(bodies)
	var fixed:MeshInstance3D
	if decor:
		fixed=load("res://art/balustrades.scn").instantiate()
		add_child(fixed)
		for mesh:MeshInstance3D in [fixed]+fixed.get_children():
			for s in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(s,decor.mats[mesh.mesh.surface_get_name(s)])
	for body:StaticBody3D in bodies.get_children():
		obstacles.append(body)
		if fixed:visuals.append(fixed.get_node(NodePath(body.name)))
	assert(obstacles.size()<=32)

func apply(state:int,animate:=true):
	var changes:=broken^state
	if not changes:return
	broken=state
	for i in obstacles.size():
		if not changes&(1<<i):continue
		var destroyed:=bool(state&(1<<i))
		obstacles[i].collision_layer=0 if destroyed else 1
		if visuals.is_empty():continue
		visuals[i].visible=not destroyed
		if destroyed and animate:get_parent().fx.fracture(visuals[i])

func smash(body:StaticBody3D):
	var index:=obstacles.find(body)
	if index>=0:apply(broken|(1<<index))

func blast(origin:Vector3,radius:float):
	var game:=get_parent()
	var result:=broken
	var limit:=radius*radius
	for i in obstacles.size():
		if broken&(1<<i):continue
		var body:=obstacles[i]
		var samples:PackedVector3Array=body.get_meta("souffle")
		for point in samples:
			var delta:=point-origin
			if delta.length_squared()>limit:continue
			# Prolonger de 2 cm pour atteindre les faces dont le sommet
			# termine le rayon. La distance reste celle du premier contact.
			var hit:Dictionary=game.ray(origin,point+delta.normalized()*0.02,[],1)
			if hit.get("collider")!=body or origin.distance_squared_to(hit.position)>limit:continue
			if game.tactics.barrier(origin,hit.position):continue
			result|=1<<i
			break
	# Toutes les lignes de vue utilisent le décor d'avant l'explosion.
	apply(result)
