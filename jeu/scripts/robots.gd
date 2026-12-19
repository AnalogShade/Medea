extends RefCounted
const Soldier=preload("res://scripts/soldat.gd")
const Supplies=preload("res://scripts/ravitaillement.gd")
const STEP:=4.0/60
var game
var throws:={}

func reset():
	throws.clear()

func enemy(p:Soldier)->Soldier:
	var best:Soldier
	var limit:float=55.0 if game.duel() else [26.0,24.0,38.0,24.0][p.role]
	for q:Soldier in game.players.values():
		if q.team==p.team or q.hp<=0 or q.safe>0 or q.cloak>0:continue
		var dist:=p.position.distance_to(q.position)
		# Un infiltré reste visible devant soi, même en pas feutrés.
		if (q.quiet>0 or q.ambush==p.slot) and p.aim().dot(p.position.direction_to(q.position))<0.25:continue
		if p.enemy_id==q.slot:dist*=0.75
		if dist<limit and game.tactics.sees(p.eye(),q.eye()-Vector3.UP*0.38):
			best=q
			limit=dist
	return best

func rescue(p:Soldier)->Soldier:
	var nearest:Soldier
	var limit:=12.0
	for q:Soldier in game.players.values():
		if q.team!=p.team or q.hp>0 or q.revived:continue
		var covered:=false
		for other:Soldier in game.players.values():
			if other!=p and other.aiding==q.slot and other.aid>0:
				covered=true
				break
		if covered:continue
		var dist:=p.position.distance_to(q.position)
		if dist>=limit or q.down<2+maxf(0.0,dist-2.5)/4:continue
		if game.ray(p.eye(),q.eye(),[],1).is_empty():
			nearest=q
			limit=dist
	return nearest

# Les sorties suivent le relief. Garder la voie attribuée après un soin,
# une esquive ou un changement de cible, même si le robot change de côté.
func route(p:Soldier)->Array[Vector3]:
	var wing:=p.wing()
	var alley:=p.end_of_field()==0
	var branch:=p.flank if wing==0 else wing
	var offset:=(p.spawn_lane%5-2)*0.42
	var path:Array[Vector3]=[]
	var support:=p.role==2 and p.team_size==15
	if not alley and (wing==0 or not p.reinforcement):
		# Les deux escaliers desservent aussi les flancs au premier départ.
		var x:=branch*(10.35+offset*0.45)
		path.append(Vector3(x,0,-6.55))
		if support and wing==0:
			p.lookout=path.size()
			path.append(Vector3(x,0,3.5))
		path.append(Vector3(x,0,10.6 if p.reinforcement else 10.0))
		if support and wing!=0:
			p.lookout=path.size()
			path.append(Vector3(wing*14.0,0,9.8+offset))
			path.append(Vector3(wing*9.3,0,9.95))
		if game.duel():
			path.append(Vector3(0,0,14))
			path.append(Vector3(0,0,46))
			path.append(Vector3(0,0,55))
			return path
	elif wing==0:
		path.append(Vector3(offset,0,45))
		path.append(Vector3(offset,0,40))
		if support:
			p.lookout=path.size()
			path.append(Vector3(offset,0,29+offset*2))
		path.append(Vector3(offset,0,19))
		if game.duel():
			path.append(Vector3(0,0,14))
			path.append(Vector3(branch*10.4,0,10))
			path.append(Vector3(branch*10.4,0,-6.55))
			path.append(Vector3(0,0,-6.55))
	else:
		# Une partie du groupe contourne l'abri par l'extérieur.
		var outside:=p.spawn_lane%5 in [2,3]
		if alley:
			var x:=wing*(20.0 if outside else 10.8+offset)
			path.append(Vector3(x,0,39))
			path.append(Vector3(x,0,33))
			if support:
				p.lookout=path.size()
				path.append(Vector3(wing*(17.3 if outside else 12.0+offset),0,23.5+offset))
			path.append(Vector3(wing*(16.5 if outside else 9.4+offset),0,21.5))
		else:
			var x:=wing*(24.25 if outside else 14.15+offset*0.5)
			path.append(Vector3(x,0,2.8))
			if outside:
				path.append(Vector3(x,0,12.3))
				path.append(Vector3(wing*17.4,0,11.5))
			if support:
				p.lookout=path.size()
				path.append(Vector3(wing*(18.3 if outside else 13.8),0,9.8+offset))
			path.append(Vector3(wing*14.5,0,10.25))
		# Passage au sud du chariot ou au nord des deux obstacles du parvis.
		if alley:
			path.append(Vector3(wing*8.75,0,20.7))
			path.append(Vector3(wing*8.95,0,18.1))
			path.append(Vector3(wing*9.3,0,14.5))
		else:
			path.append(Vector3(wing*9.3,0,9.95))
	if wing!=0 or not alley:
		path.append(Vector3(branch*6.35,0,14.1+offset))
	return path

func approach(p:Soldier)->Vector3:
	if p.route.is_empty():p.route=route(p)
	var lane:=p.spawn_lane
	# Deux renforts par voie, répartis entre les trois rôles dans chaque camp.
	var push:bool=game.held==1-p.team and (p.team_size==3 or lane%5 in [1,3])
	if p.team_size==3 and not game.duel() and p.role!=1:
		# Relayer le défenseur au lieu d'attendre que l'adversaire marque.
		var guard_alive:=false
		for ally:Soldier in game.players.values():
			if ally.team==p.team and ally.role==1 and ally.hp>0:guard_alive=true
		if not guard_alive:push=true
	while p.phase<p.route.size():
		var step:=p.route[p.phase]
		# Une Vigie garde sa position d'appui jusqu'au besoin de renforts.
		if p.phase==p.lookout and p.role==2 and not push:return step
		var delta:=step-p.position
		delta.y=0
		if delta.length_squared()>1.0:return step
		p.phase+=1
	if game.duel():return game.POINT
	var side:=1.0 if p.end_of_field()==0 else -1.0
	var wing:=p.wing()
	var branch:=p.flank if wing==0 else wing
	if not push:
		if p.role==Soldier.TRAVERSE and wing!=0 and p.phase==p.route.size():
			var behind:=Vector3(branch*6.4,0,14-side*3.5)
			if p.position.distance_to(behind)>1.4:return behind
			p.phase+=1
		if p.role==2:
			if wing!=0:return Vector3(wing*(8.7+lane%3),0,14+side*4.8)
			return Vector3(branch*5.8,0,14+side*4.8)
		if p.role==0:
			var guard:Soldier
			var distance:=12.0
			for q:Soldier in game.players.values():
				if q.team!=p.team or q.role!=1 or q.hp<=0 or q.wing()!=wing or q.position.distance_to(game.POINT)>6:continue
				var d:=p.position.distance_to(q.position)
				if d<distance:
					distance=d
					guard=q
			if guard:return guard.position+Vector3(branch*1.3,0,side*2.5)
			return Vector3(branch*5.6,0,14+side*1.6)
	return game.POINT+Vector3(branch*(1.5+0.45*(lane%5)),0,side*(1.1+lane%3*0.45))

func move_to(p:Soldier,goal:Vector3):
	var delta:=goal-p.position
	delta.y=0
	if delta.length_squared()<0.85:
		p.stuck=0
		return
	if p.position.distance_squared_to(p.last_pos)<0.002:p.stuck+=STEP
	else:p.stuck=maxf(0,p.stuck-STEP*0.3)
	p.last_pos=p.position
	var dir:=delta.normalized()
	if p.stuck>0.28:
		dir=dir.rotated(Vector3.UP,p.flank*1.18)
		if p.stuck>0.6:p.keys|=4
		if p.stuck>1.25:
			p.flank*=-1
			p.stuck=0
	var local:=Basis(Vector3.UP,-p.yaw)*dir
	p.move=Vector2(local.x,local.z)*0.92

func face(p:Soldier,target:Vector3):
	var dir:=(target-p.eye()).normalized()
	p.yaw=atan2(-dir.x,-dir.z)
	p.pitch=asin(clampf(dir.y,-1,1))

func throw_at(p:Soldier,target:Vector3)->bool:
	if p.secondary_cd>0 or p.action>0 or p.reload_time>0 or p.next_shot>0.15:return false
	var key:=p.team*3+p.role
	if game.session_time<throws.get(key,0.0):return false
	var delta:=target-p.eye()
	var dist:=Vector2(delta.x,delta.z).length()
	if dist<2.0 or dist>21:return false
	var t:float=dist/game.Tactics.SPEED
	# Compenser le poids et l'impulsion verticale initiale du lancer.
	face(p,target+Vector3.UP*(0.5*game.Tactics.GRAVITY*t*t-game.Tactics.LIFT*t))
	p.keys|=Soldier.SECONDARY
	throws[key]=game.session_time+[7.0,4.0,6.0][p.role]
	return true

func think(p:Soldier):
	p.keys=0
	p.move=Vector2.ZERO
	if p.hp<=0 or p.vault>0:return
	if p.ambush:
		var victim:Soldier=game.players.get(p.ambush)
		if victim:
			face(p,victim.eye()-Vector3.UP*0.16)
			if p.position.distance_to(victim.position)>1:move_to(p,victim.position)
		return
	for d in game.tactics.devices.values():
		if d.kind!=1 or d.deployed or d.time>0.85 or (d.team==p.team and d.owner!=p.slot):continue
		var away:Vector3=p.position-d.pos
		if away.length_squared()<16 and game.tactics.sees(p.eye(),d.pos):
			away.y=0
			p.keys=2
			move_to(p,p.position+away.normalized()*5)
			return
	var down:int=game.patient(p)
	if down and p.damaged<=0:
		var assisting:=false
		for q:Soldier in game.players.values():
			if q!=p and q.aiding==down and q.aid>0:
				assisting=true
				break
		if not assisting:
			p.keys=64
			return
	if p.healing:
		var patient:Soldier=game.players.get(p.healing)
		if patient and patient!=p:face(p,patient.eye())
		p.keys=Soldier.CHANNEL
		return
	var goal:=approach(p)
	var fallen:Soldier=rescue(p) if p.role==0 else null
	if fallen:
		goal=fallen.position
		if p.position.distance_to(goal)>6 and p.dash_charges()>0 and p.dash<=0:
			move_to(p,goal)
			p.keys|=Soldier.SECONDARY
			return
	elif p.role==0 and p.cooldown<=0 and p.reload_time<=0:
		var q:Soldier=game.tactics.wounded(p)
		if q and q.max_hp()-q.hp>=18:
			if q!=p:face(p,q.eye()-Vector3.UP*0.35)
			p.keys=16|Soldier.CHANNEL
			return
	if p.ammo==0 and p.reserve>0:p.keys|=8
	if p.reserve==0 and p.ammo<=mini(5,p.capacity()-1):
		var i:int=game.supplies.nearest(p,false)
		if i>=0:
			goal=Supplies.SPOTS[i]
			if game.supplies.nearest(p,true)==i:
				p.keys|=Soldier.INTERACT
				return
	var target:=enemy(p)
	if target:
		if target.slot!=p.enemy_id:
			p.enemy_id=target.slot
			p.react=randf_range(0.28,0.55) if p.role!=2 else randf_range(0.66,0.95)
		p.react=maxf(0,p.react-STEP)
		face(p,target.eye()-Vector3.UP*0.38)
		var dist:=p.position.distance_to(target.position)
		if p.role==Soldier.TRAVERSE and p.reload_time<=0:
			if dist<=Soldier.REACH and game.ambush_target(p):
				p.keys=Soldier.MELEE
				return
			if dist<7 and target.aim().dot(target.position.direction_to(p.position))< -0.72:
				if p.cooldown<=0:p.keys|=16
				move_to(p,target.position)
				return
			if dist<1.35 and p.ammo==0:
				p.keys=Soldier.MELEE
				return
		if p.role==1 and not game.duel() and p.ammo>0:
			var cover:Soldier
			for friend:Soldier in game.players.values():
				if friend.team==p.team and friend.aid>0 and p.position.distance_squared_to(friend.position)<25:
					cover=friend
					break
			if cover and (p.action>0 or p.cooldown<=0):
				goal=cover.position+cover.position.direction_to(target.position)*1.15
			if p.cooldown<=0 and (cover or p.damaged>0 or (dist<16 and p.position.distance_to(game.POINT)>4)):
				p.keys|=16
			elif dist>7 and p.react<=0:throw_at(p,target.position)
		if p.role==2:
			if not game.duel() and p.damaged>0 and p.cooldown<=0 and p.health_ratio()<0.4 and p.ammo==0:
				p.keys|=16
				p.flank*=-1
			elif p.action<=0:
				if dist>10 and not game.duel() and p.ammo>0 and p.phase>=p.route.size() and game.held!=1-p.team:goal=p.position
				p.keys|=32
				if not game.duel() and p.mark_cd<=0 and p.focus>0 and p.focus<0.8:p.react=maxf(p.react,0.025)
		if p.role==0 and p.damaged>0 and p.dash_charges()==2 and dist<12:
			p.move=Vector2(p.flank,0)
			p.keys=Soldier.SECONDARY
			return
		if p.react<=0 and not p.keys&(16|Soldier.SECONDARY) and p.action<=0:p.keys|=1
	else:
		p.enemy_id=0
		if p.phase==p.lookout and Vector2(p.position.x-goal.x,p.position.z-goal.z).length_squared()<4:
			face(p,game.POINT+Vector3.UP*1.5)
		else:face(p,goal+Vector3.UP*1.5)
		# À l'ouverture, avancer au pas et compenser le trajet plus court
		# de la terrasse. Reprendre l'allure normale dès le contact.
		if not p.reinforcement and p.safe>0:
			move_to(p,goal)
			if p.end_of_field()==1:p.move*=0.6
			return
		if p.end_of_field()==0 and p.phase<p.route.size() and p.position.distance_to(game.POINT)>10:p.keys|=2
		if p.role==Soldier.TRAVERSE and p.safe<=0 and p.reload_time<=0:
			if p.stuck>0.15 and p.secondary_cd<=0:p.keys|=Soldier.SECONDARY
			elif p.cooldown<=0 and p.position.distance_to(game.POINT)<15:p.keys|=16
		if p.role==2 and p.safe<=0 and p.secondary_cd<=0 and not p.keys&8:
			if p.position.distance_to(game.POINT)<14 or p.phase==p.lookout:
				p.keys|=Soldier.SECONDARY
	move_to(p,goal)
