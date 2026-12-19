extends SceneTree

const Game=preload("res://scripts/partie.gd")
const Soldier=Game.Soldier
const DT:=1.0/60
var game:=Game.new()
var failures:=0

func _initialize():call_deferred("run")

func check(ok:bool,what:String):
	if ok:return
	push_error(what)
	failures+=1

func exposed_pairs()->int:
	var count:=0
	for p:Soldier in game.players.values():
		for q:Soldier in game.players.values():
			if p.team==q.team:continue
			if game.tactics.sees(p.eye(),q.eye()) or game.tactics.sees(p.eye(),q.eye()-Vector3.UP*0.38):
				count+=1
	return count

func deployment(size_per_team:int):
	var groups:=[[0,0,0],[0,0,0]]
	var gap:=INF
	await physics_frame
	var exposed:=exposed_pairs()
	for i in 24:
		for p:Soldier in game.players.values():p.travel(DT)
		await physics_frame
	exposed+=exposed_pairs()
	for p:Soldier in game.players.values():
		groups[p.team][p.wing()+1]+=1
		check(p.is_on_floor() and p.position.distance_to(p.start_position(p.entry))<0.4,"Appui %d"%p.slot)
		check(p.position.distance_to(game.POINT)>21,"Départ trop près de A")
		for q:Soldier in game.players.values():
			if p==q:continue
			var distance:=p.position.distance_to(q.position)
			check(distance>1,"Départs superposés")
			if p.team==q.team:continue
			gap=minf(gap,distance)
		for x in [-4,0,4]:
			for z in [12,14,16]:
				check(not game.tactics.sees(Vector3(x,1.6,z),p.eye()),"Départ %d visible depuis A"%p.slot)
	print("DÉPART ",size_per_team," × ",size_per_team," groupes ",groups," distance minimale ",snappedf(gap,0.1)," m, lignes directes ",exposed)
	for group in groups:check(group.min()==size_per_team/3,"Équipes mal réparties")
	check(gap>62 and exposed==0,"Camps trop proches ou exposés")

func opening():
	var shot:=-1
	var hit:=-1
	var frag:=-1
	var hero:Soldier=game.players[1]
	for frame in 720:
		game._physics_process(DT)
		for p:Soldier in game.players.values():
			if shot<0 and p.shots>0:shot=frame
			if hit<0 and p.hp<p.max_hp():hit=frame
			if frag<0 and p.role==1 and p.secondary_cd>0:frag=frame
		await physics_frame
	print("OUVERTURE camp ",hero.end_of_field()," premier tir ",shot*DT," premiers dégâts ",hit*DT," première fragmentation ",frag*DT," Rempart immobile ",hero.hp," PV")
	check(shot*DT>=8 and hit*DT>=8 and (frag<0 or frag*DT>=8),"Combat immédiat ou inexistant")
	check(hero.hp==300 and hero.armor==40,"Rempart touché derrière son abri")
	var start:=hero.entry
	for i in 3:
		hero.hp=0
		hero.down=0
		game.tick(hero,DT)
		check(hero.entry==(start+5*(i+1))%15 and hero.safe==4.5,"Alternance des voies")
		check(hero.position==hero.reinforcement_position(hero.entry),"Renfort hors de son abri")
		check(hero.spawn_lane==start and hero.yaw==game.yaw,"Place ou orientation perdue")
	var enemy:Soldier=game.players[2]
	enemy.hp=100
	enemy.position=hero.reinforcement_position((start+5)%15)+Vector3.RIGHT*3
	game.respawn(hero)
	check(hero.entry!=(start+5)%15,"Renfort envoyé près d'un adversaire")

func run():
	seed(123456)
	root.add_child(game)
	game.set_physics_process(false)
	game.chosen=1
	for size_per_team in [1,3,15]:
		for side in (2 if size_per_team==15 else 1):
			game.start(1,false,size_per_team)
			if side:game.new_round()
			await deployment(size_per_team)
			if size_per_team>1:await opening()
			game.leave()
			await physics_frame
	print("DÉPARTS erreurs ",failures)
	quit(failures)
