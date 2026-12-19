extends SceneTree

const Tactics=preload("res://scripts/tactique.gd")
const Soldier=Tactics.Soldier
const DT:=1.0/60
var tactics:=Tactics.new()
var players:={}
var winner:=-1
var first_hit:=-1.0
var failures:=0

# Sol plat sans les obstacles de la carte.
func ray(a:Vector3,b:Vector3,_exclude:Array,_mask:int)->Dictionary:
	if b.y>0:return {}
	var hit:=a.lerp(b,a.y/(a.y-b.y))
	if first_hit<0:first_hit=-hit.z
	return {"position":hit,"normal":Vector3.UP}

func measure(p:Soldier,angle:float,minimum:float,maximum:float):
	tactics.reset()
	first_hit=-1
	p.secondary_cd=0
	p.pitch=deg_to_rad(angle)
	tactics.launch(p)
	var d:Tactics.Device=tactics.devices[p.slot]
	for i in 120:
		tactics.advance(DT)
		if d.deployed:break
	var distance:=-d.pos.z
	print("Rôle %d, %d° : sol %.1f m, activation %.1f m, hauteur %.2f m"%[p.role,angle,first_hit,distance,d.pos.y])
	if not d.deployed or first_hit<minimum or distance>maximum or d.pos.y>0.5:
		failures+=1

func _initialize():
	tactics.game=self
	var p:=Soldier.new()
	p.slot=1
	players[p.slot]=p
	for role in 3:
		tactics.reset()
		p.role=role
		if role!=1:
			p.secondary_cd=0
			tactics.launch(p)
			if tactics.devices.has(p.slot):failures+=1
			continue
		measure(p,-30,2,6)
		measure(p,0,20,26)
		measure(p,10,32,39)
		measure(p,20,43,50)
	p.free()
	print("GRENADES ",failures," erreurs")
	quit(failures)
