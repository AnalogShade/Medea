extends RefCounted
signal blast(origin:Vector3,radius:float)

const Soldier=preload("res://scripts/soldat.gd")
const SMOKE:=0
const FRAG:=1
const SENSOR:=2
const SHIELD_WIDTH:=2.25
const SHIELD_HEIGHT:=2.1
const HEAL_RANGE:=12.0
const RADIUS:=4.0
const FUSE:=1.6
const SPEED:=34.0
const LIFT:=6.5
const GRAVITY:=26.0
const BOUNCE:=0.20

class Device:
	var owner:int
	var team:int
	var kind:int
	var pos:Vector3
	var velocity:=Vector3.ZERO
	var time:=0.0
	var deployed:=false
	var alert:=0.0
	var next_scan:=0.0

var game
var devices:={}
var healers:={}

func reset():
	devices.clear()
	healers.clear()

func forget(id:int):
	devices.erase(id)
	healers.erase(id)
	for p:Soldier in game.players.values():
		if p.ambush==id:p.cancel_ambush()
		if p.healing==id:stop(p)
		if p.mark_target==id:p.mark_target=0
		if p.aiding==id:
			p.aid=0
			p.aiding=0

func smoky(a:Vector3,b:Vector3)->bool:
	for d:Device in devices.values():
		if d.kind!=SMOKE or not d.deployed:continue
		if Geometry3D.get_closest_point_to_segment(d.pos,a,b).distance_squared_to(d.pos)<RADIUS*RADIUS:return true
	return false

func sees(a:Vector3,b:Vector3)->bool:
	return not smoky(a,b) and game.ray(a,b,[],1).is_empty()

static func shield_center(p:Soldier)->Vector3:
	return p.position+Vector3.UP*(SHIELD_HEIGHT*0.5+p.eye_height()-1.62)+Vector3.FORWARD.rotated(Vector3.UP,p.yaw)*0.82

# Un seul plan commun au rendu, aux balles et aux explosions. Test des deux faces.
func barrier(a:Vector3,b:Vector3)->Soldier:
	var best:=1.0
	var result:Soldier
	for p:Soldier in game.players.values():
		if p.role!=1 or p.action<=0 or p.shield<=0 or p.hp<=0:continue
		var normal:=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
		var den:=normal.dot(b-a)
		if absf(den)<0.00001:continue
		var center:=shield_center(p)
		var t:=normal.dot(center-a)/den
		if t<0 or t>best:continue
		var local:=a+(b-a)*t-center
		if absf(local.y)>SHIELD_HEIGHT*0.5 or absf(local.dot(normal.cross(Vector3.UP)))>SHIELD_WIDTH*0.5:continue
		best=t
		result=p
	return result

func block(p:Soldier,amount:int,team:int):
	if p.team==team:return
	p.blocked+=mini(amount,p.shield)
	p.shield=maxi(0,p.shield-amount)
	if not p.shield:p.clear_action()

func intercept(p:Soldier,a:Vector3,b:Vector3)->bool:
	var end:=b
	var detector:Device
	for d:Device in devices.values():
		if d.kind!=SENSOR or not d.deployed or d.team==p.team:continue
		var hit:=Geometry3D.get_closest_point_to_segment(d.pos,a,end)
		if hit.distance_squared_to(d.pos)<0.22*0.22:
			end=hit
			detector=d
	var guard:=barrier(a,end)
	if guard:
		block(guard,p.bullet_damage(false,a.distance_to(guard.position)),p.team)
		return true
	if detector:
		devices.erase(detector.owner)
		p.hits+=1
		return true
	return false

func stop(p:Soldier):
	if p.healing and healers.get(p.healing)==p.slot:healers.erase(p.healing)
	p.clear_action()

func wounded(p:Soldier)->Soldier:
	if game.duel():return p if p.hp<p.max_hp() and p.damaged<=0 else null
	var best:Soldier
	var weight:=-INF
	for q:Soldier in game.players.values():
		if q==p or q.team!=p.team or q.hp<=0 or q.hp>=q.max_hp() or healers.has(q.slot):continue
		var delta:=q.eye()-p.eye()
		delta.y=clampf(p.aim().y*delta.length(),delta.y-1.0,delta.y)
		if p.position.distance_squared_to(q.position)>HEAL_RANGE*HEAL_RANGE:continue
		var angle:=p.aim().dot(delta.normalized())
		if not p.bot and angle<0.94:continue
		var score:float=-100*q.health_ratio()-delta.length() if p.bot else angle
		if score>weight and sees(p.eye(),q.eye()):
			best=q
			weight=score
	return best

func ability(p:Soldier,dt:float):
	if p.keys&16 and p.action>0 and p.role==1:
		stop(p)
		return
	# Une pression peut précéder la visée. Une fois la cible trouvée,
	# garder la touche enfoncée ne déclenche pas un deuxième soin.
	if not p.keys&Soldier.CHANNEL or p.keys&1:p.seeking_heal=false
	if (p.keys&16 or p.seeking_heal) and p.cooldown<=0 and p.action<=0 and p.reload_time<=0:
		match p.role:
			0:
				if not p.keys&Soldier.CHANNEL or p.keys&1:return
				var target:=wounded(p)
				p.seeking_heal=not target and not p.bot and not game.duel()
				if not target:return
				p.healing=target.slot
				healers[target.slot]=p.slot
				p.action=2.0
				p.healing_time=0
			1:
				p.shield=250
				p.action=5.0
			2:p.action=3.0
			Soldier.TRAVERSE:
				if p.keys&1:return
				p.quiet=Soldier.SILENCE
		p.safe=0
		p.cooldown=Soldier.ABILITY_DELAY[p.role]
	if p.action<=0:return
	match p.role:
		0:
			var q:Soldier=game.players.get(p.healing)
			if not p.keys&Soldier.CHANNEL or not q or q.hp<=0 or q.team!=p.team or q.hp>=q.max_hp() or p.keys&1:
				stop(p)
				return
			if (q==p and p.damaged>0) or (q!=p and (p.position.distance_squared_to(q.position)>HEAL_RANGE*HEAL_RANGE or not sees(p.eye(),q.eye()))):
				stop(p)
				return
			var rate:=15 if q==p else 30
			var previous:=floori(p.healing_time*rate+0.0001)
			p.healing_time=minf(2,p.healing_time+dt)
			var amount:=mini(q.max_hp()-q.hp,floori(p.healing_time*rate+0.0001)-previous)
			q.hp+=amount
			if q!=p:p.restored+=amount
			if q.hp>=q.max_hp():stop(p)
		2:
			if p.keys&32:stop(p)
	p.action=maxf(0,p.action-dt)
	if p.action<0.00001:stop(p)

func observe(p:Soldier,dt:float):
	if p.role!=2:return
	var id:=0
	if p.keys&32 and p.action<=0 and p.reload_time<=0 and p.mark_cd<=0 and p.aid<=0:
		var hit:Dictionary=game.ray(p.eye(),p.eye()+p.aim()*140,[p.get_rid()],3)
		var q=hit.get("collider")
		if q is Soldier and q.team!=p.team and q.hp>0 and q.cloak<=0 and not smoky(p.eye(),hit.position):
			id=q.slot
	if id==0 or id!=p.observing:p.focus=0
	p.observing=id
	if not id:return
	p.focus+=dt
	if p.focus>=0.8-0.00001:
		p.mark_pos=game.players[id].eye()
		p.mark_target=id
		p.mark_time=3.0
		p.mark_cd=6.0
		p.spotted+=1
		p.focus=0

func damage(p:Soldier,q:Soldier,amount:int):
	if q.hp<=0 or q.safe>0 or amount<=0 or (q.team==p.team and q!=p):return
	q.uncloak()
	q.quiet=0
	q.cancel_ambush()
	amount=mini(q.absorb(amount),q.hp)
	if p!=q:
		p.hits+=1
		p.dealt+=amount
		q.damage_log[p.slot]=game.session_time
		if game.me==p.slot:game.hit=0.18
	if game.me==q.slot:game.red=0.45
	q.hp-=amount
	q.damaged=0.65
	q.aid=0
	if q.healing==q.slot:stop(q)
	if q.hp>0:return
	if p!=q:
		p.kills+=1
		for ally:Soldier in game.players.values():
			if ally==p or ally.team!=p.team:continue
			if game.session_time-q.damage_log.get(ally.slot,-100.0)<=6 or (ally.mark_time>0 and ally.mark_target==q.slot):
				ally.assists+=1
	q.damage_log.clear()
	q.down=3.0 if q.revived else 12.0
	q.reset_protection()
	q.armor_wait=Soldier.ARMOR_WAIT
	q.reload_time=0
	q.swing=0
	q.chest=-1
	stop(q)
	if game.duel():game.finish_duel(q)

# Un obstacle bas, de la place au-dessus et un sol à la réception.
# Le déplacement reste soumis aux collisions de la capsule à chaque tick.
func vault_direction(p:Soldier)->Vector3:
	if not p.is_on_floor() or p.crouched or p.vault>0:return Vector3.ZERO
	var dir:=Vector3.FORWARD.rotated(Vector3.UP,p.yaw)
	var start:=p.position+Vector3.UP*0.38
	if game.ray(start,start+dir*1.45,[],1).is_empty():return Vector3.ZERO
	var high:=p.position+Vector3.UP*1.5
	if not game.ray(high,high+dir*2.8,[],1).is_empty():return Vector3.ZERO
	if p.test_move(p.transform,Vector3.UP*1.7):return Vector3.ZERO
	var end:=high+dir*2.8
	var floor_hit:Dictionary=game.ray(end,end-Vector3.UP*2.5,[],1)
	if floor_hit.is_empty() or floor_hit.normal.y<0.68:return Vector3.ZERO
	return dir

func secondary(p:Soldier):
	if p.hp<=0 or p.action>0 or p.reload_time>0 or p.aid>0 or p.swing>0:return
	match p.role:
		0:
			if p.dash>0 or not p.dash_charges():return
			var dir:=Vector3(p.move.x,0,p.move.y)
			if dir.is_zero_approx():dir=Vector3.FORWARD
			p.dash_dir=dir.normalized().rotated(Vector3.UP,p.yaw)
			p.dash=Soldier.DASH_TIME
			p.secondary_cd+=Soldier.SECONDARY_DELAY[0]
			p.safe=0
			p.chest=-1
			p.seeking_heal=false
		1:launch(p)
		Soldier.TRAVERSE:
			if p.secondary_cd>0:return
			var dir:=vault_direction(p)
			if dir.is_zero_approx():return
			p.vault_dir=dir
			p.vault=Soldier.VAULT_TIME
			p.velocity.y=8.35
			p.secondary_cd=Soldier.SECONDARY_DELAY[p.role]
			p.quiet=0
			p.safe=0
		2:
			if p.secondary_cd>0 or p.keys&1:return
			p.cloak=Soldier.CLOAK_TIME
			p.secondary_cd=Soldier.SECONDARY_DELAY[2]
			p.safe=0

func launch(p:Soldier):
	if p.role!=1 or p.hp<=0 or p.secondary_cd>0 or p.action>0 or p.reload_time>0 or devices.has(p.slot):return
	var d:=Device.new()
	d.owner=p.slot
	d.kind=FRAG
	d.team=p.team
	d.pos=p.eye()
	d.time=FUSE
	d.velocity=p.aim()*SPEED+Vector3.UP*LIFT
	devices[p.slot]=d
	p.secondary_cd=Soldier.SECONDARY_DELAY[p.role]
	p.next_shot=maxf(p.next_shot,0.35)
	p.safe=0

func explode(d:Device):
	if d.kind!=FRAG:return
	var p:Soldier=game.players[d.owner]
	var guards:={}
	var victims:={}
	for q:Soldier in game.players.values():
		if q.hp<=0 or (q.team==d.team and q!=p):continue
		var center:=q.position+Vector3.UP*q.eye_height()*0.45
		var dist:=d.pos.distance_to(q.position+Vector3.UP*clampf(d.pos.y-q.position.y,0,q.eye_height()))
		if dist>=RADIUS or not game.ray(d.pos,center,[],1).is_empty():continue
		var amount:=ceili(70*(1-dist/RADIUS))
		var guard:=barrier(d.pos,center)
		if guard:guards[guard]=maxi(amount,guards.get(guard,0))
		else:victims[q]=amount
	# Comme un tir, le souffle peut neutraliser un détecteur adverse déployé.
	for sensor:Device in devices.values():
		if sensor.kind!=SENSOR or not sensor.deployed or sensor.team==d.team:continue
		if d.pos.distance_squared_to(sensor.pos)>RADIUS*RADIUS:continue
		if barrier(d.pos,sensor.pos) or not game.ray(d.pos,sensor.pos,[],1).is_empty():continue
		devices.erase(sensor.owner)
		p.hits+=1
	# Les abris et boucliers protègent encore de l'explosion qui les casse.
	blast.emit(d.pos,RADIUS)
	for guard in guards:block(guard,guards[guard],p.team)
	for q in victims:
		damage(p,q,victims[q])
		if game.winner>=0:break

func advance(dt:float):
	for d:Device in devices.values():
		if not devices.has(d.owner):continue
		d.time-=dt
		if d.deployed:
			if d.time<=0:
				devices.erase(d.owner)
				continue
			if d.kind==SENSOR:scan(d,dt)
			continue
		d.velocity.y-=GRAVITY*dt
		var end:=d.pos+d.velocity*dt
		var hit:Dictionary=game.ray(d.pos,end,[],1)
		if hit:
			d.pos=hit.position+hit.normal*0.07
			d.velocity=d.velocity.bounce(hit.normal)*BOUNCE
			if d.kind!=FRAG and hit.normal.y>0.55:d.time=0
		else:d.pos=end
		# Une balise ne s'active qu'une fois posée sur le sol.
		if d.kind==SENSOR and (not hit or hit.normal.y<=0.55):
			if d.pos.y< -8 or d.time< -4:devices.erase(d.owner)
			continue
		if d.time>0:continue
		d.deployed=true
		d.time=[5.0,0.32,6.0][d.kind]
		if d.kind==FRAG:
			explode(d)
			if game.winner>=0:return
		elif d.kind==SENSOR:d.pos.y+=0.09

func scan(d:Device,dt:float):
	d.alert=maxf(0,d.alert-dt)
	d.next_scan-=dt
	if d.next_scan>0:return
	d.next_scan=0.25
	for q:Soldier in game.players.values():
		if q.team==d.team or not q.is_moving or q.hp<=0 or d.pos.distance_squared_to(q.position)>49:continue
		if sees(d.pos,q.eye()):
			if d.alert<=0:game.players[d.owner].spotted+=1
			d.alert=1.0
			break
