extends SceneTree
const Game=preload("res://scripts/partie.gd")
var game:=Game.new()
var frames:=0
var start_time:=0
var totals:=[0,0]
var captures:=[0,0]
var sides:=[0,0]
var scores:=[0.0,0.0]
var rounds:=0
var decided:=false
var actions:=[0,0,0]
var grenades:=[0,0,0]
var last_round:=0

func _initialize():call_deferred("run")

func run():
	var args:=OS.get_cmdline_user_args()
	seed(int(args[0]) if args else 123456)
	root.add_child(game)
	game.start(0,true)
	for id in range(1,31):game.add_player(id,true)
	start_time=Time.get_ticks_msec()

func _physics_process(_dt):
	if not game.active:return false
	frames+=1
	if game.round_no!=last_round:
		last_round=game.round_no
		rounds+=1
	if game.winner>=0:
		if not decided:
			totals[game.winner]+=1
			sides[game.winner^(game.round_no%2)]+=1
			print("Manche ",game.round_no," • ",game.score)
		decided=true
	else:decided=false
	if game.winner<0 and game.held in [0,1]:
		var side:int=game.held^(game.round_no%2)
		captures[side]+=1
		scores[side]+=1.35/60 if game.contested else 3.0/60
	for p in game.players.values():
		if p.action>0:actions[p.role]+=1
		if p.grenade_cd>p.GRENADE_DELAY[p.role]-0.01:grenades[p.role]+=1
	if "detail" in OS.get_cmdline_user_args() and frames in [300,600]:
		for p in game.players.values():
			print(p.slot," side ",p.team," rôle ",p.role," (",snappedf(p.position.x,0.1),",",snappedf(p.position.z,0.1),") vie ",p.hp," tirs ",p.shots," dégâts ",p.dealt," cible ",p.enemy_id," action ",snappedf(p.action,0.1))
	if frames%600==0:
		var kills:=[0,0]
		var near:=[0,0]
		var stats:=[0,0,0,0]
		for p in game.players.values():
			kills[p.team]+=p.kills
			if p.hp>0 and p.position.distance_to(game.POINT)<5:near[p.team]+=1
			stats[0]+=p.saves
			stats[1]+=p.restored
			stats[2]+=p.blocked
			stats[3]+=p.spotted
		print("SIM ",frames/60," s score ",game.score," élim. ",kills," sur A ",near," réa, soin, bloc, repérage ",stats)
		if frames>=10800:
			print("BILAN 180 s manches ",rounds," victoires ",totals," côtés ",sides," points ",scores," actions ",actions," grenades ",grenades," tps calcul ms/tick ",(Time.get_ticks_msec()-start_time)/float(frames))
			game.leave()
			quit(0 if actions.min()>0 and grenades.min()>0 and rounds>0 else 1)
	return false
