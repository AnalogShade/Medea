extends Node

const Link=preload("res://scripts/liaison.gd")
const Teams=preload("res://scripts/equipes.gd")
const CLAIM:="https://louisconumerique.ca/medea/billet"
var local_test:=false
var game
var udp:=ENetConnection.new()
var codec:=Link.new()
var clients:={}
var seats:={}
var members:={}
var frames:=0

func listen(scene,local:bool)->bool:
	game=scene
	local_test=local and OS.has_feature("editor")
	var folder:=OS.get_environment("MEDEA_TLS")
	if folder.is_empty():return false
	var key:=CryptoKey.new()
	var cert:=X509Certificate.new()
	if key.load(folder.path_join("server.key"))!=OK or cert.load(folder.path_join("server.crt"))!=OK:return false
	if udp.create_host_bound("127.0.0.1" if local_test else "0.0.0.0",Link.PORT,48,2)!=OK:return false
	if udp.dtls_server_setup(TLSOptions.server(key,cert))!=OK:return false
	print("MEDEA READY UDP ",Link.PORT," DTLS")
	return true

func _exit_tree():
	if udp:udp.destroy()

func take_seat(peer,uid:String):
	if members.has(uid):return reject(peer,32)
	if seats.size()>=30:return reject(peer,31)
	var id:=Teams.enter(game,clients[peer].role)
	if not id:return reject(peer,31)
	clients[peer].slot=id
	clients[peer].uid=uid
	seats[id]=peer
	members[uid]=id
	peer.send(0,PackedByteArray([id]),ENetPacketPeer.FLAG_RELIABLE)
	print("MEMBRES ",seats.size()," ENTREE ",id)

func forget(peer):
	if not clients.has(peer):return
	var info:Dictionary=clients[peer]
	clients.erase(peer)
	if is_instance_valid(info.req):info.req.queue_free()
	if info.slot>0:
		seats.erase(info.slot)
		members.erase(info.uid)
		if seats.is_empty():game.leave()
		else:Teams.depart(game,info.slot,seats.keys())
		print("MEMBRES ",seats.size()," SORTIE ",info.slot)

func reject(peer,reason:=33):
	if not clients.has(peer):return
	forget(peer)
	peer.send(0,PackedByteArray([reason]),ENetPacketPeer.FLAG_RELIABLE)
	peer.peer_disconnect_later()

func validate(peer,bin:PackedByteArray):
	if bin.size()!=65 or bin[64]>=game.ROLES.size() or not bin.slice(0,64).get_string_from_ascii().is_valid_hex_number(false):
		reject(peer)
		return
	clients[peer].role=int(bin[64])
	bin=bin.slice(0,64)
	var req:=HTTPRequest.new()
	req.timeout=7
	req.max_redirects=0
	req.body_size_limit=1024
	add_child(req)
	clients[peer].req=req
	req.request_completed.connect(func(result,status,_headers,body):
		if not clients.has(peer) or clients[peer].req!=req:return
		clients[peer].req=null
		req.queue_free()
		var uid:String=body.get_string_from_ascii()
		if result!=HTTPRequest.RESULT_SUCCESS or status!=200 or uid.length()!=64 or not uid.is_valid_hex_number(false):
			reject(peer)
			return
		take_seat(peer,uid))
	var url:="http://127.0.0.1:8791/medea/billet" if local_test else CLAIM
	if req.request(url,["Authorization: Bearer "+bin.get_string_from_ascii()],HTTPClient.METHOD_POST)!=OK:
		reject(peer)

func poll():
	var now:=Time.get_ticks_msec()
	for n in 256:
		var event:=udp.service(0)
		var peer:ENetPacketPeer=event[1]
		match event[0]:
			ENetConnection.EVENT_NONE:break
			ENetConnection.EVENT_ERROR:
				push_error("Erreur de transport ENet")
				get_tree().quit(1)
				return
			ENetConnection.EVENT_CONNECT:
				peer.set_timeout(16,4000,11000)
				clients[peer]={"slot":0,"uid":"","req":null,"deadline":now+10000,"start":now,"count":0}
			ENetConnection.EVENT_DISCONNECT:forget(peer)
			ENetConnection.EVENT_RECEIVE:
				var b:=peer.get_packet()
				if not clients.has(peer):continue
				var info:Dictionary=clients[peer]
				if now-info.start>=1000:
					info.start=now
					info.count=0
				info.count+=1
				if info.count>100:
					reject(peer)
				elif info.slot==0:
					if event[3]==0 and info.req==null:validate(peer,b)
					else:reject(peer)
				elif event[3]==1 and b.size()==Link.INPUT_SIZE and b[11]==Link.VERSION and b[8]<game.ROLES.size():
					# La place vient uniquement de la session authentifiée.
					b[0]=info.slot
					codec.receive_input(b,game.players)
				else:reject(peer)
	for peer in clients.keys():
		if clients[peer].slot==0 and now>=clients[peer].deadline:reject(peer)

func broadcast():
	var b:=codec.state(game)
	var effects:=[]
	if frames%2==0:
		for team in 2:effects.append(codec.effects(game,team))
	var board:=codec.board(game) if frames%10==0 or game.winner>=0 else PackedByteArray()
	for id in seats:
		var peer:ENetPacketPeer=seats[id]
		if peer.get_state()!=ENetPacketPeer.STATE_CONNECTED:continue
		peer.send(1,b,0)
		if effects:peer.send(1,effects[game.players[id].team],0)
		if not board.is_empty():peer.send(1,board,0)
	udp.flush()
	frames+=1
	if local_test and frames%60==0:print("ETATS ",frames," MEMBRES ",members.size())
