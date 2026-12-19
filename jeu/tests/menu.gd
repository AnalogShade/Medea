extends SceneTree

# Lancer en mode graphique avec -- visuel pour laisser la souris libre.
var game
var ui
var failures:=0

func _initialize():call_deferred("run")

func check(ok:bool,description:String):
	if ok:return
	failures+=1
	push_error(description)

func click(key:String,release_on:=""):
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		var target:=key if down or release_on.is_empty() else release_on
		event.position=ui.buttons[target].get_center()
		root.push_input(event,true)
	await RenderingServer.frame_post_draw

func run():
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	ui=game.ui
	await RenderingServer.frame_post_draw
	for key in ui.buttons:
		var bounds:Rect2=ui.buttons[key]
		check(ui.button_at(bounds.position)=="" and ui.button_at(bounds.get_center())==key,"Contour de "+key)
	var spot:Vector2=ui.buttons["practice"].get_center()
	ui.animate_menu(0.25,false,spot)
	ui.animate_menu(0.05,true,spot)
	check(ui.hover_levels["practice"]>0 and ui.hover_levels["practice"]<1,"Survol progressif")
	ui.animate_menu(0.25,true,spot)
	check(ui.hover_levels["practice"]==1 and ui.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND,"Bouton survolé")
	ui.animate_menu(0.25,true,Vector2.ZERO)
	check(ui.hover_levels.is_empty(),"Fin de la lueur")
	for i in 4:
		await click(str(i))
		check(game.chosen==i,"Rôle "+str(i))
	await click("0","1")
	check(game.chosen==3,"Annuler un clic hors du bouton")
	await click("rival")
	check(game.duel_role==0,"Choisir l’adversaire")
	await click("controls")
	check(ui.configuring,"Menu des commandes")
	await click("Courir")
	check(ui.waiting=="Courir","Attente de la touche")
	var cancel:=InputEventKey.new()
	cancel.keycode=KEY_ESCAPE
	cancel.pressed=true
	root.push_input(cancel,true)
	check(ui.waiting.is_empty(),"Annuler une affectation")
	await click("return")
	check(not ui.configuring,"Retour à l’accueil")
	await click("practice")
	check(game.active and game.practice!=null,"Lancer la pratique")
	game.paused=true
	await RenderingServer.frame_post_draw
	await click("back")
	check(not game.active and not game.paused,"Quitter la pratique")
	for mode in ["duel","solo","full"]:
		await click(mode)
		check(game.players.size()=={"duel":2,"solo":6,"full":30}[mode],"Mode "+mode)
		game.leave()
		await RenderingServer.frame_post_draw
	print("MENU erreurs ",failures)
	quit(failures)
