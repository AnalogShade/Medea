extends SceneTree
# Test d’intégration négatif. Une seule tentative DTLS avec un billet factice.
const Link=preload("res://scripts/liaison.gd")
var net:=Link.new()
var since:=0
var graphics:=false
var chosen:=0
var args:=[]
var accepted:=false
var reason:=""
func _initialize():
	since=Time.get_ticks_msec()
	var crt:=FileAccess.get_file_as_string(OS.get_environment("MEDEA_CERT_PUBLIC"))
	net.ticket="0".repeat(64)
	if not net.enter(crt):
		print("Connexion impossible.")
		quit(1)

func start(_id:int,_online:bool):
	accepted=true

func leave(why:=""):
	reason=why

func _process(dt):
	net.poll(self,dt)
	if reason or accepted or Time.get_ticks_msec()-since>18000:
		var ok:=not accepted and reason.begins_with("Accès refusé")
		print("Serveur joint, billet invalide refusé." if ok else "Vérification incomplète. "+reason)
		net.disconnect_game()
		quit(0 if ok else 1)
	return false
