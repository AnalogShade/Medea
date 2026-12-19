extends "res://scripts/style_hud.gd"
const Soldier=preload("res://scripts/soldat.gd")
const Tactics=preload("res://scripts/tactique.gd")
const MINT:=Color("83fad9")
const AZURE:=Color("83d8ff")
const AMBER:=Color("ffbc68")
const RED:=Color("ff735d")
const PAPER:=Color("fffdf3")
const INK:=Color("0a151bed")
const POWERS:=["Soin ciblé","Bouclier","Repli","Pas feutrés"]
const CLASSES:=["MÉDECIN","PROTECTION","DPS","INFILTRATION"]
const SECONDARY:=["Ruée","Fragmentation","Camouflage","Franchir"]
const DETAILS:=["6 m en 0,3 s, deux charges","Explose après 1,6 s","5 s, se dissipe au tir ou à l’impact","Face à un obstacle bas"]
const WEAPONS:=["Carabine compacte","Fusil de soutien","Fusil à lunette","Carabine silencieuse"]
var game
var buttons:=[]
var bold:=SystemFont.new()
var font:=SystemFont.new()
var configuring:=false
var waiting:=""
var tip:=""
var keys

func _ready():
	setup_hud()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	bold.font_names=["Bahnschrift","Arial"]
	bold.font_weight=800
	font.font_names=["Segoe UI","Arial"]
	keys=game.controls_map

func txt(s:String,x:float,y:float,px:int,c:=PAPER,strong:=false,center:=false):
	var face:=bold if strong else font
	if center:x-=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2
	draw_string(face,Vector2(x+1,y+2),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(0,0,0,0.58))
	draw_string(face,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func panel(x:float,y:float,w:float,h:float,c:Color):
	draw_rect(Rect2(x,y,w,h),c)

func button(key:String,caption:String,x:float,y:float,w:float,hi:=false):
	var rect:=Rect2(x,y,w,55)
	buttons.append([rect,key])
	var hover:=rect.has_point(get_local_mouse_position())
	draw_rect(rect,MINT if hover else (PAPER if hi else Color("213338ec")))
	if hi or hover:
		draw_string(bold,Vector2(x+18,y+35),caption,HORIZONTAL_ALIGNMENT_LEFT,w-24,21,INK)
	else:txt(caption,x+18,y+35,21,PAPER,true)

func _input(e):
	if configuring:
		if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:
			if waiting:waiting=""
			else:close_controls()
			get_viewport().set_input_as_handled()
			return
		if waiting:
			get_viewport().set_input_as_handled()
			var code:int=keys.event_code(e)
			if not keys.valid(code):return
			var previous=keys.bindings.find_key(code)
			var saved:bool=keys.assign(waiting,code)
			tip="Commandes enregistrées."
			if previous!=null and previous!=waiting:tip="Touches échangées entre « "+previous+" » et « "+waiting+" »."
			if not saved:tip="Échec de l’enregistrement. Changement valable pour cette session."
			waiting=""
			return
	if not e is InputEventMouseButton or not e.pressed or e.button_index!=MOUSE_BUTTON_LEFT:return
	if game.active and not game.paused:return
	for pair in buttons:
		if not pair[0].has_point(get_local_mouse_position()):continue
		get_viewport().set_input_as_handled()
		if configuring:
			match pair[1]:
				"return":close_controls()
				"reset":tip="Commandes réinitialisées." if keys.reset() else "Enregistrement impossible."
				_:waiting=pair[1]
			return
		match pair[1]:
			"controls":
				configuring=true
				tip=""
			"solo":game.start(1,false)
			"practice":game.start_practice()
			"full":game.start(1,false,15)
			"rival":game.duel_role=(game.duel_role+2)%(game.ROLES.size()+1)-1
			"duel":game.start(1,false,1)
			"online":game.begin_online()
			"resume":game.pause_match()
			"back":game.leave()
			"quit":get_tree().quit()
			"browser":OS.shell_open(game.net.PAGE)
			_:game.chosen=int(pair[1])
		break

func close_controls():
	configuring=false
	waiting=""

func draw_controls(x:float,y:float):
	var l:=x-437
	var t:=y-320
	panel(0,0,size.x,size.y,Color("061519de"))
	txt("COMMANDES",l,t+44,40,PAPER,true)
	txt("Clavier et souris",l,t+83,21,MINT)
	var i:=0
	for action in keys.bindings:
		var col:=l+(456 if i>=8 else 0)
		var line:=t+92+56*(i%8)
		txt(action,col,line+34,20,MINT if waiting==action else PAPER,true)
		button(action,"…" if waiting==action else keys.label(action),col+201,line,217,waiting==action)
		i+=1
	txt(("Nouvelle touche pour « "+waiting+" »   /   Échap pour annuler") if waiting else (tip if tip else "Une touche déjà utilisée échange les deux commandes."),l,t+556,20,AMBER)
	button("return","RETOUR",l,t+583,204,true)
	button("reset","RÉTABLIR PAR DÉFAUT",l+554,t+583,320)

func _process(_dt):
	queue_redraw()

func role_line(l:float,y:float,action:String,caption:String,delay:=0):
	var label:String=keys.label(action)
	var width:=clampf(bold.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+18,36,140)
	panel(l,y-22,width,30,AMBER)
	draw_string(bold,Vector2(l,y),label,HORIZONTAL_ALIGNMENT_CENTER,width,17,INK)
	var space:=516-width-12
	if delay:
		var cooldown:="Recharge %d s"%delay
		var cw:=font.get_string_size(cooldown,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		txt(cooldown,l+516-cw,y,16,PAPER)
		space-=cw+12
	var px:=19
	while px>13 and bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>space:px-=1
	txt(caption,l+width+12,y,px,AMBER,true)

func draw_role(l:float,t:float,r:int):
	panel(l,t,554,280,INK)
	panel(l,t,4,280,MINT)
	l+=19
	txt("%s   ·   %d PV"%[CLASSES[r],Soldier.MAX_HP[r]],l,t+30,18,MINT,true)
	var weapon:="%s   ·   %d coups"%[WEAPONS[r],Soldier.CAPACITY[r]]
	txt(weapon,l+516-bold.get_string_size(weapon,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x,t+30,18,PAPER,true)
	panel(l,t+43,516,1,Color("43515b"))
	var gesture:="Maintiens" if r==0 else "Appuie"
	role_line(l,t+80,"Capacité",POWERS[r]+"   ·   "+gesture,Soldier.ABILITY_DELAY[r])
	match r:
		0:
			txt("Pointe un allié blessé à %d m ou moins, sans tirer."%Tactics.HEAL_RANGE,l,t+112,18)
			txt("Garde-le en vue pour lui rendre jusqu’à 60 PV en 2 s.",l,t+138,18)
			txt("En duel, tu te soignes toi-même (30 PV maximum).",l,t+164,18)
		1:
			txt("Protection passive   ·   40 points, absorbe 40 % des dégâts.",l,t+112,17,AZURE)
			txt("Bouclier frontal   ·   250 points pendant 5 s maximum.",l,t+138,18)
			txt("Range-le d’un second appui pour tirer ou lancer la grenade.",l,t+164,17)
		2:
			txt("Déplace-toi plus vite pendant 3 s pour te mettre à l’abri.",l,t+112,18)
			txt("Viser met fin au repli.",l,t+138,18)
			role_line(l,t+172,"Viser","Vise un ennemi 0,8 s pour le signaler.")
		Soldier.TRAVERSE:
			txt("Pas silencieux pendant 5 s. Tir, coup ou dégâts y mettent fin.",l,t+113,17)
			txt("La carabine perd en puissance au-delà de 10 m.",l,t+139,17)
			role_line(l,t+172,"Corps à corps","Couteau  ·  De dos, reste au contact 0,6 s.")
	panel(l,t+190,516,1,Color("43515b"))
	role_line(l,t+223,"Interagir / aider","Maintiens %d s près d’un allié à terre pour le relever."%(2 if r==0 else 4))
	role_line(l,t+262,"Capacité secondaire",SECONDARY[r]+"   ·   "+DETAILS[r],Soldier.SECONDARY_DELAY[r])

func _draw():
	buttons.clear()
	var w:=size.x
	var h:=size.y
	var x:=w*0.5
	var y:=h*0.5
	if configuring:
		draw_controls(x,y)
		return
	if not game.active or game.paused:
		var shade:=Color(0.016,0.055,0.065,0.97)
		var clear:=Color(0.016,0.055,0.065,0)
		draw_polygon(PackedVector2Array([Vector2.ZERO,Vector2(w*0.84,0),Vector2(w*0.84,h),Vector2(0,h)]),PackedColorArray([shade,clear,clear,shade]))
		var l:=86.0
		var t:=y-230.0 if game.paused or game.net else y-372.0
		txt("MEDEA",l-6,t+88,120,PAPER,true)
		if game.paused:
			if game.online:txt("La partie continue en ligne.",l,t+140,21,AMBER)
			button("resume","REPRENDRE",l,t+174,435,true)
			button("controls","COMMANDES",l,t+242,435)
			button("back","QUITTER LA PARTIE",l,t+310,435)
			var performance:String=game.QUALITY_NAMES[game.quality]+"    ·    %d i/s"%Engine.get_frames_per_second()
			if game.online:performance+="    ·    %d ms"%game.net.ping
			txt(performance,l,t+409,17,MINT,true)
		elif game.net:
			if game.net.code:
				txt(game.net.code.left(5)+"  "+game.net.code.right(5),l,t+205,64,PAPER,true)
				txt("Saisis ce code sur le site dans les 3 minutes.",l,t+255,21)
				txt("louisconumerique.ca/medea/",l,t+288,20,MINT)
				button("browser","OUVRIR LE SITE",l,t+330,450,true)
			else:txt("Connexion…",l,t+215,25)
			button("back","ANNULER",l,t+398,450)
		else:
			var r:int=game.chosen
			for i in game.ROLES.size():button(str(i),game.ROLES[i],l+141*i,t+125,131,i==r)
			draw_role(l,t+192,r)
			t+=157
			button("online","JOUER EN LIGNE     /     15 × 15",l,t+331,554,true)
			txt("HORS LIGNE",l,t+420,15,MINT,true)
			var rival:="Même rôle" if game.duel_role<0 else str(game.ROLES[game.duel_role])
			var selector:=Rect2(l+254,t+394,300,33)
			buttons.append([selector,"rival"])
			panel(selector.position.x,selector.position.y,300,33,Color("34575d") if selector.has_point(get_local_mouse_position()) else Color("213338ec"))
			txt("Adversaire en duel   ·   "+rival+"   ›",l+404,t+416,17,PAPER,true,true)
			button("practice","PRATIQUE",l,t+435,148)
			button("duel","DUEL  1 × 1",l+158,t+435,156)
			button("solo","3 × 3",l+324,t+435,100)
			button("full","15 × 15",l+434,t+435,120)
			button("controls","COMMANDES",l,t+501,302)
			button("quit","QUITTER",l+312,t+501,242)
			txt(game.message,l,t+595,20,AMBER,true)
		return
	var hero=game.players.get(game.me)
	if not hero:return
	if game.gear.scoped:draw_scope(Vector2(x,y),minf(x,y)*0.92)
	if game.red>0:
		var c:=Color(1,0.12,0.035,game.red*0.45)
		panel(0,0,w,h,c)
		panel(0,h-10,w,10,RED)
	var team:int=hero.team
	if game.practice:draw_practice(hero,x,y)
	else:draw_score(team,x)
	draw_hud(hero,team,w,h,x,y)

func draw_practice(hero:Soldier,x:float,y:float):
	glass(x-213,25,426,56,28)
	glow(Vector2(x-138,53),Vector2(150,54),JADE,0.16)
	label_at("PRATIQUE",x-138,60,19,JADE,HORIZONTAL_ALIGNMENT_CENTER,true)
	draw_line(Vector2(x-65,41),Vector2(x-65,65),Color("ffffff40"))
	var count:="1 cible" if hero.kills==1 else "%d cibles"%hero.kills
	label_at("%s   ·   %d PV rendus"%[count,hero.restored],x+68,59,17,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	if hero.hp<=0 or game.gear.scoped or hero.action>0:return
	var key:String=keys.label("Interagir / aider")
	if game.near_case>=0:
		var verb:="Ouvrir le coffre"
		if hero.chest>=0:
			verb="Prendre les munitions" if hero.reserve<2*hero.capacity() and game.supplies.delay(hero.chest,hero.role)<=0 else "Fermer le coffre"
		badge("[%s]   %s"%[key,verb],x,y+131,AMBER,18)
	elif hero.role==0 and hero.cooldown<=0 and not hero.keys&Soldier.CHANNEL:
		txt("Vise l’allié et maintiens [%s] pour le soigner"%keys.label("Capacité"),x,111,19,MINT,true,true)

func draw_score(team:int,x:float):
	glass(x-198,24,396,62,31)
	var points=game.score.duplicate()
	if game.duel():
		for q in game.players.values():points[q.team]=q.hp
	for side in [-1,1]:
		var tone:=JADE if side<0 else CORAL
		var value:int=points[team if side<0 else 1-team]
		var c:=Vector2(x+side*134,55)
		glow(c,Vector2(130,62),tone,0.24)
		var angle:=PI if side<0 else 0.0
		draw_arc(c+Vector2(side*33,0),24,angle-0.9,angle+0.9,24,tone,3,true)
		label_at("%03d"%value,c.x-2,67,34,tone,HORIZONTAL_ALIGNMENT_CENTER,true)
	var status:="NEUTRE"
	var color:=AMBER
	if game.players.size()==1:
		status="EN ATTENTE"
		color=PAPER
	elif game.duel():
		status="PV"
		color=PAPER
	elif game.held==2:status="CONTESTÉ"
	elif game.held in [0,1]:
		status="ALLIÉ" if game.held==team else "ADVERSE"
		color=JADE if game.held==team else CORAL
		if game.contested:status+="  +1,35/s"
	label_at(status,x,61,16,color,HORIZONTAL_ALIGNMENT_CENTER)

func draw_hud(hero:Soldier,team:int,w:float,h:float,x:float,y:float):
	if game.transfer_time>0:
		badge("Changement d’équipe pour équilibrer les effectifs",x,119,JADE,18)
	var base:Vector3=game.POINT+Vector3.UP*2.4
	var dist:float=hero.position.distance_to(game.POINT)
	if game.ring.visible and not game.cam.is_position_behind(base) and dist>5:
		var marker:Vector2=game.cam.unproject_position(base)
		marker.x=clampf(marker.x,60,w-60)
		# Garder le viseur dégagé quand on pointe vers le centre de la zone.
		marker.y=clampf(marker.y-66,140,h-180)
		var opacity:=smoothstep(32,76,marker.distance_to(Vector2(x,y-14)))
		glow(marker,Vector2(64,64),AMBER,0.38*opacity)
		draw_circle(marker,19,Color(GLASS,GLASS.a*opacity),true,-1,true)
		draw_arc(marker,18,0,TAU,48,Color(AMBER,opacity),2,true)
		label_at("A",marker.x-1,marker.y+7,20,Color(AMBER,opacity),HORIZONTAL_ALIGNMENT_CENTER,true)
		# Limiter le nombre de styles d’arrière-plan conservés en cache.
		var bg:=Color(GLASS,GLASS.a*snappedf(opacity,0.05))
		rounded(Rect2(marker.x-28,marker.y+22,56,24),12,bg)
		label_at("%d m"%dist,marker.x,marker.y+40,16,Color(PAPER,opacity),HORIZONTAL_ALIGNMENT_CENTER)
	draw_markers(hero,team)
	draw_intel(hero,x,y)
	draw_reticle(hero,x,y)
	draw_loadout(hero,w,h,x,y)

func draw_markers(hero:Soldier,team:int):
	var labels:Array[Rect2]=[]
	for p in game.players.values():
		if p==hero or (p.team!=team and p.cloak>0):continue
		if p.hp<=0 and (p.team!=team or p.revived):continue
		var v:Vector3=p.eye()+Vector3.UP*0.20
		if game.cam.is_position_behind(v):continue
		var critical:bool=p.team==team and hero.role==0 and p.health_ratio()<0.55
		# Laisser la même marge au-dessus du casque, même à longue distance.
		var pt:Vector2=game.cam.unproject_position(v).round()-Vector2(0,25)
		var healing:bool=hero.healing==p.slot and p.hp>0
		var named:bool=p.team==team and game.players.size()<=8
		var width:=112 if game.practice else (84 if named else 42)
		var half:=width/2
		var box:=Rect2(pt-Vector2(27,9),Vector2(54,23))
		if named or game.practice:box=Rect2(pt-Vector2(half+18,35),Vector2(width+36,49))
		if p.hp<=0:box=Rect2(pt-Vector2(39,17),Vector2(78,34))
		elif critical or healing:box=box.grow_individual(26,0,0,0)
		if not box.intersects(Rect2(Vector2.ZERO,size)):continue
		if labels.any(func(r):return r.intersects(box)):continue
		if not critical and not game.tactics.sees(hero.eye(),p.eye()):continue
		labels.append(box)
		var col:=JADE if p.team==team else CORAL
		if p.hp<=0:
			rounded(box.grow(-2),15,GLASS)
			label_at("+  %d s"%ceili(p.down),pt.x,pt.y+6,17,AMBER,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		if named or game.practice:
			var title:String=game.ROLES[p.role]+" "+str(p.slot)
			if game.practice:
				var subject:="ALLIÉ" if p.team==team else "%d m"%roundi(hero.position.distance_to(p.position))
				title="%s   ·   %d PV"%[subject,p.hp]
			rounded(Rect2(pt-Vector2(half+14,33),Vector2(width+28,41)),13,GLASS,3,true)
			label_at(title,pt.x,pt.y-13,15,col,HORIZONTAL_ALIGNMENT_CENTER)
		else:
			rounded(Rect2(pt-Vector2(24,6),Vector2(48,13 if p.armor>0 else 10)),6,INK,3,true)
		if critical or healing:
			var cross:=Vector2(box.position.x+13,pt.y-2)
			draw_circle(cross,10,INK,true,-1,true)
			draw_cross(cross,6,JADE if healing else AMBER)
			if healing:
				draw_arc(cross,11,-PI/2,TAU*p.health_ratio()-PI/2,32,JADE,2,true)
		gauge(Rect2(pt.x-half,pt.y-4,width,5),p.health_ratio(),col,4)
		if p.armor>0:gauge(Rect2(pt.x-half,pt.y+3,width,2),float(p.armor)/Soldier.ARMOR_MAX,AZURE,2)
		var tip:=pt+Vector2(0,9 if named or game.practice or p.armor>0 else 6)
		draw_colored_polygon([tip+Vector2(-5,0),tip+Vector2(5,0),tip+Vector2(0,5)],col)

func draw_reticle(hero:Soldier,x:float,y:float):
	if hero.hp>0 and hero.aid<=0 and hero.action<=0:
		for i in 4:
			var dir:=Vector2.RIGHT.rotated(PI*i/2)
			if game.gear.aim_fraction<0.95:
				draw_line(Vector2(x,y)+dir*5,Vector2(x,y)+dir*13,Color.BLACK,4)
				draw_line(Vector2(x,y)+dir*5,Vector2(x,y)+dir*13,PAPER,2)
			if game.hit>0:
				dir=dir.rotated(PI/4)
				draw_line(Vector2(x,y)+dir*9,Vector2(x,y)+dir*20,RED,3)
		draw_circle(Vector2(x,y),3,Color.BLACK)
		draw_circle(Vector2(x,y),2,MINT)

func draw_cross(c:Vector2,r:float,tone:Color):
	var d:=r*0.68
	rounded(Rect2(c.x-r,c.y-d/2,2*r,d),2,tone)
	rounded(Rect2(c.x-d/2,c.y-r,d,2*r),2,tone)

func draw_health(hero:Soldier,a:float):
	var tone:=JADE if hero.health_ratio()>0.30 else CORAL
	glass(40,a,344,94,22)
	glow(Vector2(88,a+36),Vector2(100,82),tone,0.23)
	draw_cross(Vector2(76,a+31),12,tone)
	var value:=str(hero.hp)
	label_at(value,99,a+46,44,PAPER if tone==JADE else tone,HORIZONTAL_ALIGNMENT_LEFT,true)
	var end:=display.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,44).x+109
	label_at("/ %d PV"%hero.max_hp(),end,a+43,17,SILVER)
	label_at(game.ROLES[hero.role],363,a+40,21,PAPER,HORIZONTAL_ALIGNMENT_RIGHT,true)
	gauge(Rect2(62,a+56,300,9),hero.health_ratio(),tone,9)
	for i in range(1,4):
		draw_line(Vector2(62+75*i,a+56),Vector2(62+75*i,a+65),Color("0d121999"),2)
	if hero.role==1:
		label_at("PROTECTION   %d / %d"%[hero.armor,Soldier.ARMOR_MAX],62,a+84,13,AZURE)
		gauge(Rect2(216,a+77,146,4),float(hero.armor)/Soldier.ARMOR_MAX,AZURE,4)
	else:
		label_at(CLASSES[hero.role],62,a+84,13,tone)

func draw_loadout(hero:Soldier,w:float,h:float,x:float,y:float):
	var a:=h-126
	draw_health(hero,a)
	draw_ammo(hero,w,a)
	glass(x-224,a+6,448,82,41)
	draw_line(Vector2(x-14,a+26),Vector2(x-14,a+68),Color("ffffff40"))
	var unavailable:=""
	if hero.swing>0:unavailable="AU CONTACT"
	elif hero.vault>0:unavailable="FRANCHISSEMENT"
	elif hero.action>0:unavailable=["SOIN EN COURS","BOUCLIER LEVÉ","REPLI EN COURS"][hero.role]
	elif hero.reload_time>0:unavailable="RECHARGEMENT"
	elif hero.aid>0:unavailable="RÉANIMATION"
	draw_power(Vector2(x-178,a+47),6 if hero.role==Soldier.TRAVERSE else hero.role,hero.cooldown,Soldier.ABILITY_DELAY[hero.role],POWERS[hero.role],maxf(hero.action,hero.quiet),unavailable)
	var title:String=SECONDARY[hero.role]
	var remaining:=hero.secondary_cd
	if hero.role==0:
		title+="   %d / 2"%hero.dash_charges()
		if hero.dash_charges()==0:remaining-=Soldier.SECONDARY_DELAY[0]
	draw_power(Vector2(x+29,a+47),7 if hero.role==Soldier.TRAVERSE else hero.role+3,remaining,Soldier.SECONDARY_DELAY[hero.role],title,maxf(hero.vault,maxf(hero.dash,hero.cloak)),unavailable,hero.role==0 and hero.dash_charges()>0)
	if hero.hp>0 and game.winner<0:
		for rival:Soldier in game.players.values():
			if rival.ambush==hero.slot:
				badge("DANS TON DOS",x,y-132,CORAL,17)
				break
	if hero.role==Soldier.TRAVERSE and hero.hp>0 and game.winner<0:
		if hero.ambush:
			var progress:=1.0-clampf((hero.swing-Soldier.SWING+Soldier.CONTACT)/Soldier.AMBUSH_TIME,0,1)
			draw_arc(Vector2(x,y),23,-PI/2,TAU*progress-PI/2,36,AMBER,3,true)
			badge("PRISE EN COURS",x,y-85,AMBER,16)
		elif hero.swing<=0 and game.ambush_target(hero):
			badge(keys.label("Corps à corps")+"   ·   ÉGORGER",x,y-85,AMBER,16)
		elif hero.secondary_cd<=0 and hero.reload_time<=0 and hero.aid<=0 and hero.swing<=0 and not game.tactics.vault_direction(hero).is_zero_approx():
			badge(keys.label("Capacité secondaire")+"   ·   FRANCHIR",x,y-85,JADE,16)
	if hero.cloak>0 or hero.reveal>0:
		badge("CAMOUFLAGE   %.1f s"%hero.cloak if hero.cloak>0 else "RETOUR VISIBLE",x,y-97,AZURE)
	if hero.action>0:
		var detail:String=["SOIN EN COURS","BOUCLIER   %d / 250"%hero.shield,"REPLI"][hero.role]
		if hero.healing and game.players.has(hero.healing):detail+="   %d PV"%game.players[hero.healing].hp
		badge(detail,x,y+73,JADE,18)
	elif hero.role==0 and hero.keys&Soldier.CHANNEL and game.winner<0 and not game.duel():
		draw_heal_hint(hero,x,y)
	elif hero.role==2 and game.gear.scoped:
		txt("REPÉRAGE   %.1f s"%hero.mark_cd if hero.mark_cd>0 else "REPÉRAGE PRÊT",x,y+132,16,MINT,true,true)
	if game.winner<0:
		if hero.hp<=0:badge(("Renforts" if hero.revived else "À terre")+"   %d s"%ceili(hero.down),x,y+78,PAPER,20)
		elif hero.aid>0:badge("Réanimation   %.1f s"%maxf(0,(2 if hero.role==0 else 4)-hero.aid),x,y+78,JADE,18)
		elif hero.chest>=0:draw_stock(hero)
		elif hero.reserve==0 and game.near_case<0:draw_supply_marker(hero,x,y)
	if game.winner>=0 and game.duel():
		panel(0,y-100,w,200,INK)
		txt("VICTOIRE" if game.winner==hero.team else "DÉFAITE",x,y,66,PAPER,true,true)
		txt("Prochaine manche dans %d s"%ceili(game.restart),x,y+47,24,MINT,true,true)


	if keys.held("Bilan") or (game.winner>=0 and not game.duel()):draw_board(hero,x,y)

func draw_heal_hint(hero:Soldier,x:float,y:float):
	if hero.hp<=0 or hero.cooldown>0 or hero.aid>0 or hero.reload_time>0 or hero.swing>0:return
	var hint:="Pointe un allié blessé à %d m ou moins"%Tactics.HEAL_RANGE
	if game.patient(hero):
		hint="Allié à terre   ·   Maintiens [%s] pour le relever"%keys.label("Interagir / aider")
	elif hero.keys&1:hint="Arrête de tirer, puis relance le soin"
	elif game.host and not hero.seeking_heal:hint="Relâche puis maintiens la capacité"
	badge(hint,x,y+73,AMBER,18)

func draw_ammo(p:Soldier,w:float,a:float):
	var l:=w-332
	var tone:=CORAL if p.ammo==0 else (AMBER if p.ammo<=maxi(1,p.capacity()/6) else JADE)
	glass(l,a,292,94,22)
	glow(Vector2(l+44,a+38),Vector2(96,84),tone,0.23)
	for i in 3:
		var base:=Vector2(l+22+9*i,a+46)
		rounded(Rect2(base-Vector2(0,21),Vector2(6,21)),3,tone)
		rounded(Rect2(base+Vector2(0,1),Vector2(6,3)),1,tone)
	label_at("%02d"%p.ammo,l+58,a+54,48,PAPER if tone==JADE else tone,HORIZONTAL_ALIGNMENT_LEFT,true)
	label_at(Soldier.AMMO_TYPES[Soldier.CALIBER[p.role]],l+270,a+35,21,PAPER,HORIZONTAL_ALIGNMENT_RIGHT,true)
	label_at("RÉSERVE",l+224,a+57,14,SILVER,HORIZONTAL_ALIGNMENT_RIGHT)
	label_at("%02d"%p.reserve,l+270,a+58,22,AMBER if not p.reserve else PAPER,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var track:=Rect2(l+22,a+70,248,7)
	if p.reload_time>0:
		gauge(track,1-p.reload_time/Soldier.RELOAD_SECONDS,AMBER)
	else:gauge(track,float(p.ammo)/p.capacity(),tone)
	if p.hp<=0:return
	var status:=""
	if p.reload_time>0:status="RECHARGEMENT   %.1f s"%p.reload_time
	elif game.gain_time>0:status="+%d   MUNITIONS"%p.last_gain
	elif p.reserve==0:status="À SEC" if p.ammo==0 else "RÉSERVE VIDE"
	elif p.ammo==0:status="CHARGEUR VIDE"
	if status:
		glass(l,a-42,292,34)
		label_at(status,l+146,a-19,16,JADE if game.gain_time>0 else AMBER,HORIZONTAL_ALIGNMENT_CENTER)

func draw_stock(p):
	var pos:Vector3=game.supplies.spots[p.chest]+Vector3.UP*0.78
	if game.cam.is_position_behind(pos) or game.gear.scoped:return
	var pt:Vector2=game.cam.unproject_position(pos)
	var wait:float=game.supplies.delay(p.chest,p.role)
	var count:=mini(p.capacity(),2*p.capacity()-p.reserve)
	var label:String=Soldier.AMMO_TYPES[Soldier.CALIBER[p.role]]+("   %d s"%ceili(wait) if wait>0 else "   +%d"%count)
	if count==0:label="Réserve pleine"
	badge(label,pt.x,pt.y,JADE if wait<=0 and count else AMBER)

func draw_supply_marker(p,x:float,y:float):
	var i:int=game.supplies.nearest(p,false)
	if i<0:return
	var pos:Vector3=game.supplies.spots[i]+Vector3.UP*0.85
	var local:Vector3=game.cam.to_local(pos)
	var pt:=Vector2(98 if local.x<0 else 2*x-98,y)
	if local.z<0:
		pt=game.cam.unproject_position(pos)
		pt.x=clampf(pt.x,98,2*x-98)
		pt.y=clampf(pt.y,135,2*y-285)
	badge("COFFRE  %d m"%ceili(pos.distance_to(p.position)),pt.x,pt.y,AMBER)

func draw_scope(center:Vector2,radius:float):
	var wall:=size.length()
	draw_arc(center,radius+wall/2,0,TAU,192,Color(0.01,0.016,0.017,0.94),wall,true)
	draw_arc(center,radius-4,0,TAU,160,Color("283230"),8,true)
	draw_arc(center,radius-10,0,TAU,160,Color("818775"),1.5,true)
	for axis:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(center+axis*13,center+axis*(radius-10),Color.BLACK,1.6,true)
		draw_line(center+axis*radius*0.68,center+axis*(radius-10),INK,5,true)
		for i in range(1,6):
			var tick:=center+axis*radius*i*0.105
			var half:=axis.orthogonal()*(6 if i%2==0 else 3)
			draw_line(tick-half,tick+half,Color.BLACK,1.5,true)

func draw_power(c:Vector2,kind:int,remaining:float,delay:float,title:String,active:float,unavailable:="",spare_charge:=false):
	var tone:=AMBER if active>0 else (JADE if remaining<=0 else SILVER)
	var status:="%.1f s"%active if active>0 else ("%.1f s"%remaining if remaining>0 else "DISPONIBLE")
	if spare_charge and active<=0 and remaining>0:
		tone=JADE
		status="+1 dans %.1f s"%remaining
	if (remaining<=0 or spare_charge) and unavailable and active<=0:
		status=unavailable
		tone=AMBER
	glow(c,Vector2(84,84),tone,0.36 if tone!=SILVER else 0.1)
	draw_circle(c,25,Color(tone,0.08),true,-1,true)
	draw_arc(c,26,0,TAU,64,Color("ffffff35"),2,true)
	var progress:=clampf(1-remaining/delay,0,1)
	if progress>0:
		draw_arc(c,26,-PI/2,TAU*progress-PI/2,64,tone,2,true)
		if progress<1:draw_circle(c+Vector2.UP.rotated(TAU*progress)*26,3,tone,true,-1,true)
	# Un pictogramme par équipement, sans rappel de touche en partie.
	match kind:
		0:
			draw_cross(c,12,tone)
		1:
			draw_polyline([c+Vector2(0,-13),c+Vector2(11,-9),c+Vector2(9,5),c+Vector2(0,13),c+Vector2(-9,5),c+Vector2(-11,-9),c+Vector2(0,-13)],tone,2.5,true)
		2:
			for i in [-5,5]:draw_polyline([c+Vector2(i-6,-9),c+Vector2(i+3,0),c+Vector2(i-6,9)],tone,3,true)
		3:
			for i in [-5,0,5]:draw_line(c+Vector2(-14,i),c+Vector2(5-abs(i),i),tone,2,true)
			draw_polyline([c+Vector2(4,-10),c+Vector2(14,0),c+Vector2(4,10)],tone,3,true)
		4:
			draw_arc(c+Vector2(0,3),9,0,TAU,20,tone,2,true)
			draw_line(c+Vector2(0,-6),c+Vector2(0,-12),tone,5)
			draw_line(c+Vector2(0,-11),c+Vector2(10,-11),tone,2)
		5:
			draw_polyline([c+Vector2(-15,0),c+Vector2(0,-9),c+Vector2(15,0),c+Vector2(0,9),c+Vector2(-15,0)],tone,2,true)
			draw_circle(c,4,tone)
			draw_line(c+Vector2(-11,12),c+Vector2(11,-12),tone,3,true)
		6:
			for side in [-1,1]:
				var step:=c+Vector2(side*6,side*4)
				draw_line(step+Vector2.UP*5,step+Vector2.DOWN*2,tone,6,true)
				draw_circle(step+Vector2.DOWN*8,2.5,tone)
		7:
			draw_line(c+Vector2(-14,9),c+Vector2(14,9),tone,3,true)
			draw_polyline([c+Vector2(-14,1),c+Vector2(-4,-10),c+Vector2(4,-10),c+Vector2(13,0),c+Vector2(13,-8)],tone,2.5,true)
	label_at(title,c.x+40,c.y-2,18,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	label_at(status,c.x+40,c.y+19,14,tone)

func draw_intel(hero,x:float,y:float):
	for p in game.players.values():
		if p.healing==hero.slot and p!=hero and hero.hp>0:txt("SOINS REÇUS",x,y-78,18,MINT,true,true)
		if p.team!=hero.team or p.mark_time<=0 or game.cam.is_position_behind(p.mark_pos):continue
		var u:Vector2=game.cam.unproject_position(p.mark_pos)
		draw_polyline([u+Vector2(-12,0),u+Vector2(0,-12),u+Vector2(12,0),u+Vector2(0,12),u+Vector2(-12,0)],AMBER,3,true)
	for d in game.tactics.devices.values():
		var danger:bool=d.kind==1 and not d.deployed and (d.team!=hero.team or d.owner==hero.slot) and hero.position.distance_to(d.pos)<7
		var alarm:bool=d.alert>0 and d.team==hero.team
		if not danger and not alarm:continue
		var pt:Vector2
		if game.cam.is_position_behind(d.pos):
			pt=Vector2(x-250 if game.cam.to_local(d.pos).x<0 else x+250,y+125)
		else:pt=game.cam.unproject_position(d.pos)
		pt=pt.clamp(Vector2(75,135),size-Vector2(75,155))
		draw_circle(pt,19,INK)
		draw_arc(pt,19,0,TAU,24,RED if danger else AMBER,2,true)
		txt("!" if danger else "•",pt.x,pt.y+8,25,RED if danger else AMBER,true,true)
		txt("%.1f s"%d.time if danger else "MOUVEMENT",pt.x,pt.y+40,16,PAPER,true,true)

func draw_board(hero,x:float,y:float):
	panel(0,0,size.x,size.y,Color("061519e8"))
	if game.practice:
		txt("BILAN DE PRATIQUE",x,y-105,30,PAPER,true,true)
		txt("%d tirs   ·   %d dégâts   ·   %d éliminations"%[hero.shots,hero.dealt,hero.kills],x,y-25,24,AMBER,true,true)
		txt("%d PV rendus   ·   %d repérages"%[hero.restored,hero.spotted],x,y+25,24,MINT,true,true)
		return
	var title:="BILAN DE LA MANCHE"
	if game.winner>=0:title=("VICTOIRE" if hero.team==game.winner else "DÉFAITE")+"     /     %d s"%ceili(game.restart)
	txt(title,x,y-287,30,PAPER,true,true)
	for col in 2:
		var team:int=hero.team if col==0 else 1-hero.team
		var l:=x-763+col*775
		var tone:=MINT if col==0 else RED
		var list:=[]
		var humans:=0
		for p in game.players.values():
			if p.team!=team:continue
			list.append(p)
			if not p.bot:humans+=1
		list.sort_custom(func(a,b):return a.slot<b.slot)
		panel(l,y-252,748,52,INK)
		txt("ALLIÉS" if col==0 else "ADVERSAIRES",l+12,y-217,23,tone,true)
		txt("%d humain%s   /   %d robot%s"%[humans,"s" if humans>1 else "",list.size()-humans,"s" if list.size()-humans>1 else ""],l+222,y-219,17,PAPER)
		txt("%03d"%game.score[team],l+692,y-217,24,tone,true)
		var headers:=["Élim.","Aides","Dégâts","Soins","Réa.","Bloqué","Repér.","A (s)"]
		for i in headers.size():txt(headers[i],l+212+i*71,y-172,15,tone,true,true)
		for row in list.size():
			var p=list[row]
			var v:=y-145+row*31
			var own:bool=p==hero
			panel(l,v-20,748,29,Color("22504e") if own else (INK if row%2==0 else Color("192830ed")))
			var label:String=("Toi" if own else ("IA" if p.bot else "J"))+" %02d   %s"%[p.slot,game.ROLES[p.role]]
			txt(label,l+12,v,16,tone if own else PAPER,true)
			var values:=[p.kills,p.assists,p.dealt,p.restored,p.saves,p.blocked,p.spotted,floori(p.on_point)]
			for i in values.size():txt(str(values[i]),l+212+i*71,v,16,PAPER,false,true)
