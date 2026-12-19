extends Node3D

const Soldier=preload("res://scripts/soldat.gd")
# Ordre partagé par le serveur et les clients.
const SPOTS:=[
	Vector3(-7.8,-0.03,11.7),Vector3(7.8,-0.03,11.7),
	Vector3(-7.8,-0.03,16.8),Vector3(7.8,-0.03,16.8),
	Vector3(-4.9,-0.37,30),Vector3(4.9,-0.37,30)
]
const WAIT:=15.0
const REACH:=2.15
const SIZE:=Vector3(0.96,0.48,0.55)
const STOCKS:=6*3
var spots:Array=SPOTS
var delays:=PackedFloat32Array()
var cases:Array[Node3D]=[]
var packs:Array[Node3D]=[]

func build(gear,locations:=SPOTS):
	assert(STOCKS==SPOTS.size()*Soldier.AMMO_TYPES.size())
	spots=locations
	delays.resize(spots.size()*Soldier.AMMO_TYPES.size())
	for pos in spots:
		var chest:=StaticBody3D.new()
		chest.position=pos
		chest.rotation.y=-signf(pos.x)*(1.1 if pos.z<20 else 0.45)
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=SIZE
		shape.shape=box
		shape.position.y=SIZE.y/2
		chest.add_child(shape)
		add_child(chest)
		if gear:
			cases.append(gear.supply(chest))
			for role in Soldier.AMMO_TYPES.size():packs.append(chest.get_node("Lot"+str(role)))

func reset():
	delays.fill(0)
	for lid in cases:lid.rotation.x=0

func animate(players:Dictionary,dt:float):
	var opened:=0
	for p in players.values():
		if p.chest>=0:opened|=1<<p.chest
	for i in cases.size():
		var lid:=cases[i]
		var angle:=-1.85 if opened&(1<<i) else 0.0
		lid.rotation.x=move_toward(lid.rotation.x,angle,dt*6)
		var visible_inside:=lid.rotation.x< -0.03
		for role in Soldier.AMMO_TYPES.size():
			packs[i*Soldier.AMMO_TYPES.size()+role].visible=visible_inside and delay(i,role)<=0

func delay(i:int,role:int)->float:
	return delays[i*Soldier.AMMO_TYPES.size()+Soldier.CALIBER[role]]

func advance(dt:float):
	for i in delays.size():
		if delays[i]>0:
			delays[i]=maxf(0,delays[i]-dt)

func nearest(p:Soldier,in_reach:bool)->int:
	var best:=-1
	var limit:=REACH*REACH if in_reach else INF
	for i in spots.size():
		if not in_reach and delay(i,p.role)>0:continue
		var dist:=p.position.distance_squared_to(spots[i])
		if dist>limit:continue
		if in_reach and not get_parent().ray(p.eye(),spots[i]+Vector3.UP*0.55,[],1).is_empty():continue
		limit=dist
		best=i
	return best

# Chaque joueur doit ouvrir puis prendre. Le stock de chaque calibre est partagé.
func interact(p:Soldier):
	if p.hp<=0:return
	var i:=nearest(p,true)
	if i<0 or p.chest!=i:
		p.chest=i
		return
	p.chest=-1
	if delay(i,p.role)>0 or p.reserve>=2*p.capacity():return
	delays[i*Soldier.AMMO_TYPES.size()+Soldier.CALIBER[p.role]]=WAIT
	p.last_gain=mini(p.capacity(),2*p.capacity()-p.reserve)
	p.reserve+=p.last_gain
	p.pickups=(p.pickups+1)%256
