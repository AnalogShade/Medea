extends Control

const GLASS:=Color("0d1219df")
const SILVER:=Color("c4d1db")
const JADE:=Color("61ffdc")
const CORAL:=Color("ff7965")

var display:=SystemFont.new()
var caption_font:=SystemFont.new()
var halo:=GradientTexture2D.new()
var surfaces:={}

func setup_hud():
	display.font_names=["Segoe UI","Arial"]
	display.font_weight=900
	display.font_italic=true
	caption_font.font_names=["Segoe UI","Arial"]
	caption_font.font_weight=600
	halo.width=128
	halo.height=128
	halo.fill=GradientTexture2D.FILL_RADIAL
	halo.fill_from=Vector2(0.5,0.5)
	halo.fill_to=Vector2(1,0.5)
	halo.gradient=Gradient.new()
	halo.gradient.offsets=PackedFloat32Array([0,0.5,1])
	halo.gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.32),Color(1,1,1,0)])

func glow(center:Vector2,extent:Vector2,tone:Color,opacity:float):
	draw_texture_rect(halo,Rect2(center-extent/2,extent),false,Color(tone,opacity))

# Les styles sont partagés entre les jauges, quelle que soit leur longueur.
func rounded(rect:Rect2,radius:int,tint:Color,shadow:=0,frame:=false):
	var key:=[radius,tint,shadow,frame]
	var style:StyleBoxFlat=surfaces.get(key)
	if not style:
		style=StyleBoxFlat.new()
		style.set_corner_radius_all(radius)
		style.bg_color=tint
		style.shadow_size=shadow
		style.shadow_color=Color(tint,0.38)
		if frame:
			style.set_border_width_all(1)
			style.border_color=Color("ffffff45")
			style.shadow_color=Color("00000070")
			style.shadow_offset=Vector2(0,3)
		surfaces[key]=style
	draw_style_box(style,rect)

func glass(x:float,y:float,w:float,h:float,radius:=18):
	rounded(Rect2(x,y,w,h),radius,GLASS,9,true)

func label_at(s:String,x:float,y:float,px:int,tint:=Color.WHITE,align:=HORIZONTAL_ALIGNMENT_LEFT,heavy:=false):
	var face:=display if heavy else caption_font
	if align!=HORIZONTAL_ALIGNMENT_LEFT:
		var width:=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		x-=width/2 if align==HORIZONTAL_ALIGNMENT_CENTER else width
	draw_string(face,Vector2(roundf(x),roundf(y)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func badge(s:String,x:float,y:float,tone:Color,px:=17):
	var width:=caption_font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+36
	glass(x-width/2,y-18,width,36)
	label_at(s,x,y+px*0.35,px,tone,HORIZONTAL_ALIGNMENT_CENTER)

func gauge(rect:Rect2,ratio:float,tone:Color,shine:=6):
	var r:=ceili(rect.size.y/2)
	rounded(rect,r,Color("ffffff38"))
	if ratio<=0:return
	rect.size.x=clampf(rect.size.x*ratio,2,rect.size.x)
	rounded(rect,r,tone,shine)
