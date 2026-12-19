extends "res://scripts/style_hud.gd"

const PAPER:=Color("fffdf3")
const INK:=Color("0a151bed")
const MINT:=Color("83fad9")
const AZURE:=Color("83d8ff")
const AMBER:=Color("ffbc68")
const RED:=Color("ff735d")
const MENU_WIDTH:=584.0

var buttons:Dictionary[String,Rect2]={}
var hover_levels:Dictionary[String,float]={}
var pressed_key:=""
var hovered_key:=""
var pointer:=Vector2.ZERO
var bold:=SystemFont.new()
var font:=SystemFont.new()
# Un style réutilisable pour les couleurs interpolées, hors du cache des jauges.
var surface:=StyleBoxFlat.new()

func setup_menu():
	setup_hud()
	bold.font_names=["Bahnschrift","Helvetica Neue","Arial"]
	bold.font_weight=800
	font.font_names=["Segoe UI","Helvetica Neue","Arial"]
	surface.set_border_width_all(1)

func button_at(point:Vector2)->String:
	for key in buttons:
		var rect:=buttons[key]
		if not rect.has_point(point):continue
		# Exclure les coins transparents de la zone sensible.
		var radius:=minf(16,rect.size.y*0.5)
		var inside:=rect.grow(-radius)
		if point.distance_to(point.clamp(inside.position,inside.end))<=radius:return key
	return ""

func animate_menu(dt:float,enabled:bool,position_in_menu:Vector2):
	pointer=position_in_menu
	hovered_key=button_at(pointer) if enabled else ""
	if not enabled:pressed_key=""
	mouse_default_cursor_shape=CURSOR_POINTING_HAND if hovered_key else CURSOR_ARROW
	mouse_filter=MOUSE_FILTER_PASS if enabled else MOUSE_FILTER_IGNORE
	if hovered_key:hover_levels.get_or_add(hovered_key,0.0)
	for key in hover_levels.keys():
		var active:bool=key==hovered_key
		hover_levels[key]=move_toward(hover_levels[key],1.0 if active else 0.0,dt*(8.0 if active else 5.0))
		if not hover_levels[key]:hover_levels.erase(key)

func menu_box(rect:Rect2,r:int,fill:Color,edge:Color,shade:Color,blur:int):
	surface.set_corner_radius_all(r)
	surface.bg_color=fill
	surface.border_color=edge
	surface.shadow_color=shade
	surface.shadow_size=blur
	draw_style_box(surface,rect)

func button(key:String,caption:String,x:float,y:float,w:float,hi:=false,h:=54.0):
	var rect:=Rect2(x,y,w,h)
	buttons[key]=rect
	var over:=smoothstep(0,1,hover_levels.get(key,0.0))
	var down:=pressed_key==key and hovered_key==key
	var tone:=CORAL if key in ["quit","back"] else JADE
	var accent:=Color("11252b") if hi else tone
	var fg:=accent if hi else PAPER.lerp(tone,over*0.65)
	var fill:=Color("62f3d4").lerp(Color("baffec"),over) if hi else Color("101b24ee").lerp(Color("183b40"),over)
	if tone==CORAL:fill=Color("171d25ee").lerp(Color("48282c"),over)
	if down:fill=fill.darkened(0.18)
	rect.position.y+=1 if down else -2*over
	var c:=rect.get_center()
	var edge:=Color("ffffff55") if hi else Color("cedfe747")
	var intensity:=maxf(0.22 if hi else 0.0,over*0.52)
	var shadow:=Color(tone,intensity)
	if not hi:shadow=Color("00000066").lerp(shadow,over)
	menu_box(rect,16,fill,edge.lerp(tone,over),shadow,roundi(7+11*over))
	if over>0:
		var width:=minf(w,192)
		var spot:=clampf(pointer.x,x+width*0.4,x+w-width*0.4)
		glow(Vector2(spot,c.y),Vector2(width,h+8),Color.WHITE if hi else tone,over*0.19)

	if key=="online":
		menu_icon(key,Vector2(x+32,c.y),accent)
		label_at(caption,x+59,c.y+8,22,fg,HORIZONTAL_ALIGNMENT_LEFT,true)
		label_at("15 × 15",x+w-66,c.y+7,19,fg,HORIZONTAL_ALIGNMENT_RIGHT)
		menu_icon("next",Vector2(x+w-34+5*over,c.y),accent)
	elif key=="rival":
		label_at(caption,c.x-13,c.y+6,16,fg,HORIZONTAL_ALIGNMENT_CENTER)
		menu_icon(key,Vector2(x+w-23,c.y),accent)
	else:
		var icon:=key in ["0","1","2","3","practice","duel","solo","full","controls","quit","resume","back","return","reset","browser"]
		var px:=19 if h>=50 else 17
		var space:=w-(48 if icon else 20)
		while px>13 and bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>space:px-=1
		var text_width:=bold.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var start:=c.x-(text_width+(34 if icon else 0))*0.5
		if icon:
			menu_icon(key,Vector2(start+11,c.y),accent)
			start+=34
		draw_string(bold,Vector2(roundf(start),roundf(c.y+px*0.34)),caption,HORIZONTAL_ALIGNMENT_LEFT,space+1,px,fg)

func menu_icon(key:String,c:Vector2,tone:Color):
	match key:
		"0":
			rounded(Rect2(c.x-10,c.y-3,20,6),2,tone)
			rounded(Rect2(c.x-3,c.y-10,6,20),2,tone)
		"1":
			draw_polyline([c+Vector2(0,-11),c+Vector2(9,-7),c+Vector2(8,3),c+Vector2(5,7),c+Vector2(0,11),c+Vector2(-5,7),c+Vector2(-8,3),c+Vector2(-9,-7),c+Vector2(0,-11)],tone,2,true)
			draw_line(c+Vector2.UP*6,c+Vector2.DOWN*5,tone,2,true)
		"2","practice":
			draw_arc(c,8.5,0,TAU,32,tone,2,true)
			draw_circle(c,2.5,tone,true,-1,true)
			if key=="practice":draw_arc(c,12,0,TAU,32,tone,1.5,true)
			else:
				for d in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:draw_line(c+d*6,c+d*12,tone,2,true)
		"3":
			for i in [-1,0,1]:
				var p:=c+Vector2(i*7,0)
				draw_line(p+Vector2(-4,8),p+Vector2(4,-8),tone,3,true)
		"online","browser":
			draw_arc(c,12,0,TAU,40,tone,2,true)
			draw_line(c+Vector2.LEFT*11,c+Vector2.RIGHT*11,tone,2,true)
			for side in [-1,1]:
				draw_polyline([c+Vector2(0,-12),c+Vector2(side*4,-6),c+Vector2(side*5,0),c+Vector2(side*4,6),c+Vector2(0,12)],tone,1.8,true)
		"next","return","back":
			var d:=1 if key=="next" else -1
			draw_line(c+Vector2(-10*d,0),c+Vector2(10*d,0),tone,2.5,true)
			draw_polyline([c+Vector2(d,-8),c+Vector2(10*d,0),c+Vector2(d,8)],tone,2.5,true)
		"duel":
			for side in [-1,1]:
				draw_line(c+Vector2(-9*side,9),c+Vector2(9*side,-9),tone,2.5,true)
				draw_line(c+Vector2(-9*side,3),c+Vector2(-3*side,9),tone,2.5,true)
		"solo","full":
			for i in [-1,1,0]:
				var p:=c+Vector2(i*8,abs(i)*3)
				draw_circle(p+Vector2.UP*5,3.2,tone,true,-1,true)
				draw_arc(p+Vector2.DOWN*6,4.5,PI,TAU,14,tone,2,true)
		"controls":
			for i in [-1,0,1]:
				var p:=c+Vector2(0,i*7)
				draw_line(p+Vector2.LEFT*10,p+Vector2.RIGHT*10,tone,2,true)
				draw_circle(p+Vector2(4 if i==0 else -4,0),3.2,tone,true,-1,true)
		"quit":
			draw_arc(c,9,-0.93,PI+0.93,32,tone,2.5,true)
			draw_line(c+Vector2.UP*11,c,tone,2.5,true)
		"rival","reset":
			draw_arc(c,8,-0.18,PI*1.85,32,tone,2,true)
			draw_polyline([c+Vector2(2,-3),c+Vector2(8,-2),c+Vector2(9,-8)],tone,2,true)
		"resume":
			draw_colored_polygon([c+Vector2(-7,-10),c+Vector2(10,0),c+Vector2(-7,10)],tone)
