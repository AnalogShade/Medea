extends RefCounted

# Codes physiques pour le clavier, valeurs négatives pour les boutons de souris.
const DEFAULTS:={
	"Avancer":KEY_W, "Reculer":KEY_S, "Gauche":KEY_A, "Droite":KEY_D,
	"Sauter":KEY_SPACE, "S’accroupir":KEY_SHIFT, "Courir":KEY_CTRL,
	"Tirer":-MOUSE_BUTTON_LEFT, "Viser":-MOUSE_BUTTON_RIGHT,
	"Recharger":KEY_R, "Interagir / aider":KEY_E, "Capacité":KEY_Q,
	"Qualité graphique":KEY_F3, "Capacité secondaire":KEY_G, "Bilan":KEY_TAB,
	"Corps à corps":KEY_V
}
const MOUSE:={-1:"Clic gauche",-2:"Clic droit",-3:"Clic milieu",-8:"Souris 4",-9:"Souris 5"}
const NAMES:={KEY_SHIFT:"Maj",KEY_CTRL:"Ctrl",KEY_SPACE:"Espace",KEY_ENTER:"Entrée",KEY_TAB:"Tab"}
var defaults:=DEFAULTS.duplicate()
var bindings:Dictionary
var path:="user://commandes.cfg"

func _init(macos:=OS.has_feature("macos")):
	# Godot convertit Ctrl + clic en clic droit sous macOS.
	if macos:defaults["Courir"]=KEY_ALT
	bindings=defaults.duplicate()

func read():
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK:return
	var next:={}
	for action in DEFAULTS:
		var saved:String=action
		if action=="Capacité secondaire" and not cfg.has_section_key("commandes",action):saved="Grenade"
		if not cfg.has_section_key("commandes",saved):continue
		var key=cfg.get_value("commandes",saved)
		if not key is int or not valid(key) or next.find_key(key)!=null:return
		next[action]=key
	# Conserver les anciennes affectations, même si G, Tab ou V est déjà pris.
	for action in DEFAULTS:
		if next.has(action):continue
		for code in [defaults[action],KEY_G,KEY_TAB,KEY_F,KEY_B,KEY_T,KEY_X,KEY_Z,KEY_V,KEY_H,KEY_J,KEY_N,KEY_M,KEY_Y,KEY_U,KEY_P]:
			if next.find_key(code)==null:
				next[action]=code
				break
	for action in DEFAULTS:bindings[action]=next[action]

func save()->bool:
	var cfg:=ConfigFile.new()
	for action in bindings:cfg.set_value("commandes",action,bindings[action])
	return cfg.save(path)==OK

func valid(key:int)->bool:
	return MOUSE.has(key) or (key>0 and key<KEY_UNKNOWN and key!=KEY_ESCAPE)

func assign(action:String,key:int)->bool:
	if not valid(key) or not bindings.has(action):return false
	var conflict=bindings.find_key(key)
	if conflict!=null:bindings[conflict]=bindings[action]
	bindings[action]=key
	return save()

func reset()->bool:
	bindings=defaults.duplicate()
	return save()

func event_code(e:InputEvent)->int:
	if e is InputEventKey and e.pressed and not e.echo:return e.physical_keycode
	if e is InputEventMouseButton and e.pressed:return -e.button_index
	return 0

func label(action:String)->String:
	var k:int=bindings[action]
	if k<0:return MOUSE[k]
	if k==KEY_ALT and OS.has_feature("macos"):return "Option"
	if NAMES.has(k):return NAMES[k]
	var local:=DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(local if local!=KEY_NONE else k)

func held(action:String)->bool:
	var key:int=bindings[action]
	return Input.is_physical_key_pressed(key) if key>0 else Input.is_mouse_button_pressed(-key)

func movement()->Vector2:
	return Vector2(int(held("Droite"))-int(held("Gauche")),int(held("Reculer"))-int(held("Avancer"))).limit_length()
