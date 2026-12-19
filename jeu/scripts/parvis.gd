extends Node3D

# Implantation fixe et décalée pour garder les mêmes lignes de tir en réseau.
func build(graphics:bool):
	# Terrasse, entre les colonnes et hors des départs.
	place("Rotonde",Vector3(-3.15,5.75,2.45),-32,graphics)
	place("Rotonde",Vector3(4.3,5.75,-3.1),63,graphics)

	# Point A et passages latéraux au pied des escaliers.
	place("Rotonde",Vector3(-4.35,-0.04,9.2),39,graphics)
	place("Rotonde",Vector3(4.8,-0.04,10.4),-23,graphics)
	place("Satellite",Vector3(0,-0.085,14),-18,graphics)
	place("Rotonde",Vector3(-10.8,-0.05,14.6),106,graphics)
	place("Conteneur",Vector3(11.4,-0.085,14.85),-69,graphics)
	place("Glacier",Vector3(-5.35,-0.045,17.65),-21,graphics)
	place("Rotonde",Vector3(5.95,-0.05,17.95),-132,graphics)

	# Allée, avec un passage central et un accès aux deux coffres.
	place("Glacier",Vector3(3.15,-0.39,23.55),156,graphics)
	place("Conteneur",Vector3(-3.75,-0.43,25.35),62,graphics)
	place("Rotonde",Vector3(2.7,-0.39,31.65),11,graphics)

	# Garder le milieu de l'allée libre et deux sorties à chaque abri.
	for side in [-1,1]:
		place("Conteneur",Vector3(side*4.55,-1.02,42.5),0,graphics)
		place("Conteneur",Vector3(side*15.35,-0.46 if side<0 else -0.85,36.7),side*14,graphics)
		place("Conteneur",Vector3(side*19.4,-0.17,7.0),-side*44,graphics)

func place(asset:String,location:Vector3,angle:float,graphics:bool):
	var base:="res://art/parvis/"+asset
	var body:=StaticBody3D.new()
	body.name=asset
	body.position=location
	body.rotation_degrees.y=angle
	if asset!="Rotonde":body.add_to_group("metal")
	var collider:=CollisionShape3D.new()
	collider.shape=load(base+".res")
	body.add_child(collider)
	if graphics:body.add_child(load(base+".glb").instantiate())
	add_child(body,true)
