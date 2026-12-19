extends RefCounted

const Soldier=preload("res://scripts/soldat.gd")

# Les identifiants des joueurs connectés restent stables pendant toute la partie.
# Le nombre de places ne dépend jamais du nombre de connexions.
static func humans(game,team:int,role:=-1)->int:
	var count:=0
	for p:Soldier in game.players.values():
		if p.team==team and not p.bot and (role<0 or p.role==role):count+=1
	return count

# Même voie et même rôle en face à l'ouverture. Le quatrième rôle
# remplace le tireur de précision dans le petit format.
static func opening(game):
	var roles:=[0,2,1, 3,0,2, 1,3,0, 2,1,3, 0,2,1]
	if game.team_size==3:
		roles=[0,3 if game.chosen==Soldier.TRAVERSE else 2,1]
	if game.me==1:
		var swap:=roles.find(game.chosen)
		roles[swap]=roles[0]
		roles[0]=game.chosen
	for p:Soldier in game.players.values():
		if p.bot:p.change_role(roles[(p.slot-1)>>1])

static func compose(game):
	for team in 2:
		var count:=[0,0,0,0]
		var bots:Array[Soldier]=[]
		for p:Soldier in game.players.values():
			if p.team!=team:continue
			count[p.role]+=1
			if p.bot:bots.append(p)
		# Corriger uniquement les excédents. Aucun changement pour un humain.
		for p in bots:
			var needed:=count.find(count.min())
			if count[p.role]<=count[needed]+1:continue
			count[p.role]-=1
			count[needed]+=1
			game.tactics.stop(p)
			p.change_role(needed)

static func enter(game,role:int)->int:
	if not game.active:
		game.start(0,true)
		for id in range(1,31):game.add_player(id,true)
	var gap:=humans(game,0)-humans(game,1)
	if gap==0:gap=humans(game,0,role)-humans(game,1,role)
	var team:=0 if gap<=0 else 1
	var seat:Soldier
	for p:Soldier in game.players.values():
		if not p.bot or p.team!=team:continue
		if not seat or (seat.role!=role and p.role==role):seat=p
	if not seat:return 0
	var id:=seat.slot
	var lane:=seat.spawn_lane
	game.retire(id)
	game.add_player(id,false)
	var member:Soldier=game.players[id]
	member.role=role
	member.role_set=true
	member.team=team
	member.spawn_lane=lane
	member.reset_round()
	compose(game)
	return id

static func depart(game,id:int,arrival_order:Array):
	var slot:Soldier=game.players[id]
	var team:=slot.team
	var lane:=slot.spawn_lane
	var role:=slot.role
	game.retire(id)
	game.add_player(id,true)
	var bot:Soldier=game.players[id]
	bot.team=team
	bot.spawn_lane=lane
	bot.role=role
	bot.reset_round()
	if humans(game,1-team)-humans(game,team)>1:
		# Échanger le dernier humain arrivé en surnombre avec le remplaçant.
		for i in range(arrival_order.size()-1,-1,-1):
			var p:Soldier=game.players[arrival_order[i]]
			if p.team==team or p.bot:continue
			game.tactics.forget(p.slot)
			for q:Soldier in game.players.values():q.damage_log.erase(p.slot)
			bot.team=p.team
			bot.spawn_lane=p.spawn_lane
			p.team=team
			p.spawn_lane=lane
			p.mark_time=0
			p.spawn()
			bot.spawn()
			break
	compose(game)
