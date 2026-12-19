extends SceneTree

var game
var winner_at:=-1
var ticks:=0
var reversed:=false

func _initialize():
	seed(1804)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.call_deferred("start",1,false,1)

func _physics_process(_dt):
	if not game.active:return false
	ticks+=1
	var bot=game.players[2]
	if ticks%600==0:print("Robot ",bot.position," tirs ",bot.shots," PV joueur ",game.players[1].hp)
	if winner_at<0 and game.winner==1:
		winner_at=ticks
		print("Duel gagné par le robot après ",ticks," ticks")
	if winner_at>=0 and game.winner==-1:
		print("Reprise après ",ticks-winner_at," ticks")
		var ok:bool=(ticks-winner_at in [120,121] and game.players[1].hp==300 and bot.hp==300 and bot.armor==40)
		if not ok or reversed:
			game.leave()
			quit(0 if ok else 1)
		else:
			reversed=true
			winner_at=-1
			ticks=0
	if ticks>=3600:
		print("Duel sans conclusion")
		game.leave()
		quit(1)
	return false
