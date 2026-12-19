extends SceneTree
const Link=preload("res://scripts/liaison.gd")

# Plusieurs vrais clients ENet/DTLS dans un seul processus de test.
class Sonde extends "res://scripts/liaison.gd":
	var got_devices:=false
	var got_board:=false
	var got_melee:=false
	func read_board(b:PackedByteArray,_game):
		got_board=b.size()==2+30*STATS_SIZE
	func read_effects(b:PackedByteArray,_game):
		got_devices=got_devices or b[3]>0
	var count:=0
	var last:=PackedByteArray()
	func receive_state(b:PackedByteArray,_game):
		count+=1
		last=b
		for i in range(HEADER,b.size(),PLAYER_SIZE):
			if b[i]==2 and b[i+36]>0:got_melee=true

class Visiteur:
	var graphics:=false
	var args:=[]
	var id:=0
	var error:=""
	var net:=Sonde.new()
	var move:=Vector2.ZERO
	var keys:=0
	var role:=0
	var chosen:=0
	var slot:=0
	var yaw:=0.0
	var pitch:=0.0
	func start(place:int,_web:bool):
		id=place
		slot=id
	func leave(reason:=""):
		error=reason
		net.disconnect_game()

var visitors:=[]
var age:=0.0
var last_sent:=0
var phase:=0
var before:=0
var launched:=0
func failure()->bool:
	push_error("Échec de synchronisation à la phase %d, %d clients"%[phase,visitors.size()])
	quit(1)
	return false

func add_visitor():
	var c:=Visiteur.new()
	var formation:=[0,2,1,3,0,2,1,3,0,2,1,3,0,2,1]
	c.chosen=formation[visitors.size()>>1] if visitors.size()<30 else 0
	c.role=c.chosen
	c.net.connect_game("ws://127.0.0.1:8791/medea/v2")
	visitors.append(c)

func _initialize():
	add_visitor()

func _physics_process(dt):
	age+=dt
	if age>55:
		print("TIMEOUT ",phase," ",visitors.size()," ",visitors.back().error)
		quit(1)
		return false
	launched+=1
	for c in visitors:
		if c.error!="":continue
		c.net.poll(c,dt)
		if c.id and c.error=="" and launched%2==0:
			c.keys=1 if c.id==3 else (128 if c.id==4 else 0)
			if c.id==2 and phase==3:
				# Passer à droite de la colonne du départ pour frapper la rampe du fond.
				c.pitch=-0.9
				c.move=Vector2(0.52,-1) if c.net.count<before+13 else Vector2.ZERO
				if c.net.count>=before+13 and c.net.melee_seq==0:c.keys|=Link.Soldier.MELEE
			if c.id==23 and phase==3 and c.net.ability_seq==0:c.keys|=16
			if c.id in [25,28,29] and phase==3 and c.net.secondary_seq==0:c.keys|=Link.Soldier.SECONDARY
			c.net.send_input(c)
	var tail=visitors.back()
	if not tail.error.is_empty() and phase not in [1,2]:
		print("REFUS ",phase," ",visitors.size()," ",tail.error)
		quit(1)
		return false
	match phase:
		0:
			if tail.id and tail.net.count>0:
				var state:PackedByteArray=tail.net.last
				var sizes:=[0,0]
				for i in range(Link.HEADER,state.size(),Link.PLAYER_SIZE):
					if state[i+22]&2:continue
					sizes[(state[i+22]>>3)&1]+=1
				if state[1]!=30 or sizes[0]+sizes[1]!=visitors.size() or absi(sizes[0]-sizes[1])>1:return failure()
				if visitors.size()<=4:print("HUMAINS ",sizes)
				if visitors.size()<30:add_visitor()
				else:
					print("PLEIN")
					add_visitor()
					phase=1
		1:
			if tail.error.contains("30 places"):
				visitors.pop_back()
				print("COMPLET OK")
				add_visitor()
				phase=2
		2:
			if tail.error.contains("déjà"):
				visitors.pop_back()
				print("DOUBLON OK")
				before=visitors[1].net.count
				phase=3
		3:
			if visitors[1].net.count>before+45:
				var min_count:=99999
				for c in visitors:
					var b:PackedByteArray=c.net.last
					min_count=mini(min_count,c.net.count)
					if not c.net.got_board or not c.net.got_devices:return failure()
					if not c.net.got_melee or not b.decode_u32(Link.BREAKS)&(1<<19):return failure()
					if b.size()!=Link.HEADER+30*Link.PLAYER_SIZE or b[1]!=30:return failure()
					var left:=0
					var right:=0
					var shots:=0
					for i in range(Link.HEADER,b.size(),Link.PLAYER_SIZE):
						if b[i+22]&2:continue
						if b[i] in [25,28,29] and not b[i+32]:return failure()
						var stats:=b.decode_u16(i+1)
						if b[i]==29 and (stats>>Link.HP_BITS!=1 or (stats&Link.HP_MASK)!=300 or b[i+34]!=40):return failure()
						if b[i]==23 and (stats>>Link.HP_BITS!=3 or b[i+33]==0 or b[i+24]!=48):return failure()
						if b[i]==28 and (stats>>Link.HP_BITS!=2 or b[i+33]==0):return failure()
						if b[i]==4 and (not b[i+22]&16 or b[i+24]!=10):return failure()
						if not b[i+22]&8:left+=1
						else:right+=1
						if b[i]==3:shots=b[i+19]
					if left!=15 or right!=15 or shots==0:return failure()
				print("30 ENET DTLS 15/15, tirs, accroupissement, réserve, frappe et brèche synchronisés, min ",min_count," états")
				visitors[0].leave("départ")
				before=visitors[1].net.count
				phase=4
		4:
			if visitors[1].net.count>before+36:
				var data:PackedByteArray=visitors[1].net.last
				var bots:=0
				for i in range(Link.HEADER,data.size(),Link.PLAYER_SIZE):
					if data[i+22]&2:bots+=1
				if data[1]!=30 or bots!=1:return failure()
				print("CONTINUITE OK, UN ROBOT")
				add_visitor()
				phase=5
		5:
			if tail.id==1 and tail.net.count>12:
				if not tail.net.last.decode_u32(Link.BREAKS)&(1<<19):return failure()
				print("PLACE 1 REPRISE OK")
				visitors[1].leave("départ")
				visitors[3].leave("départ")
				before=tail.net.count
				phase=6
		6:
			if tail.net.count>before+18:
				var b:PackedByteArray=tail.net.last
				var counts:=[0,0]
				for i in range(Link.HEADER,b.size(),Link.PLAYER_SIZE):
					if b[i+22]&2:continue
					counts[(b[i+22]>>3)&1]+=1
				if b[1]!=30 or counts!=[14,14]:return failure()
				print("REEQUILIBRAGE 14/14 OK + 2 robots")
				for c in visitors:
					if c.error.is_empty():c.leave()
				quit()
	return false
