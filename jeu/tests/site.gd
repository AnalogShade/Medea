extends SceneTree
# Test interactif d'une session membre. Aucun mot de passe dans le jeu.
var game
var shown:=false
var since:=0

func _initialize():
	since=Time.get_ticks_msec()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.call_deferred("begin_online")

func _process(_dt):
	if game.net and not game.net.code.is_empty() and not shown:
		shown=true
		print("Medea ",game.net.code)
	if game.active and game.net and not game.net.first and game.session_time>3.0:
		print("Accès membre validé, état de jeu reçu. Place ",game.me,", effectif ",game.players.size(),", aller-retour ",game.net.ping," ms")
		game.leave()
		quit()
	elif (not game.net and Time.get_ticks_msec()-since>2000) or Time.get_ticks_msec()-since>210000:
		print("Fin sans connexion. ",game.message)
		quit(1)
	return false
