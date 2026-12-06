extends Node
## Autoload "Net". Host-authoritative co-op: the host owns the world state,
## clients only send inputs and action requests.

signal session_started(is_host: bool)
signal session_failed(reason: String)
signal player_registered(peer_id: int, stable_id: String)
signal player_left(peer_id: int)

const DEFAULT_PORT := 24680


## Port used when none is given: DINO_TEST_PORT in the environment if set (tests run side by side),
## otherwise DEFAULT_PORT.
static func default_port() -> int:
	var env := OS.get_environment("DINO_TEST_PORT")
	return int(env) if env.is_valid_int() else DEFAULT_PORT
## Design: 4 players at launch, maybe more later. Never hard-code 4 elsewhere.
var max_players := 4

## Stable id of the local player. Placeholder until Steam: a random id kept in user://.
## Will be replaced by the Steam ID (same field, same format "steam:<id>").
var stable_id := ""
## peer_id -> stable_id, known by the host for every connected player.
var players := {}
## Server password ("" = none). A joining player sends theirs in the handshake.
var server_password := ""
## Password typed by the local player when joining.
var join_password := ""
## Host: builds the welcome sent to a joining player during the handshake (map included).
## Set by the world. Returns a Dictionary.
var welcome_provider: Callable
## Client: receives the host's welcome and builds the map, before any game message can arrive.
var welcome_handler: Callable
var _pending_sid := {}   # host: peer_id -> stable id given in the handshake


## Handshake ("authentication" in Godot): nothing else reaches a peer until it is done, so a
## joining player gets the whole map before the first game message, and the host can refuse
## a wrong game version, a wrong password or a full server.
func _setup_auth() -> void:
	var sm := multiplayer as SceneMultiplayer
	sm.auth_timeout = 300.0   # a slow connection may take a while to get the map
	sm.auth_callback = _on_auth
	if not sm.peer_authenticating.is_connected(_on_peer_authenticating):
		sm.peer_authenticating.connect(_on_peer_authenticating)
		sm.peer_authentication_failed.connect(func(id):
			_pending_sid.erase(id)
			if not multiplayer.is_server():
				session_failed.emit(_refusal if _refusal != "" else "connexion refusée"))


var _refusal := ""


static func game_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "0"))


func _on_peer_authenticating(id: int) -> void:
	if multiplayer.is_server():
		_patient(id)
		return
	_patient(1)
	var hello := {"sid": stable_id, "version": game_version(), "password": join_password}
	(multiplayer as SceneMultiplayer).send_auth(1, var_to_bytes(hello))


func _on_auth(id: int, data: PackedByteArray) -> void:
	var sm := multiplayer as SceneMultiplayer
	var d = bytes_to_var(data)
	if not d is Dictionary:
		return
	if multiplayer.is_server():
		var why := ""
		if String(d.get("version", "")) != game_version():
			why = Lang.t("version différente (serveur %s, toi %s)") % [game_version(), d.get("version", "?")]
		elif server_password != "" and String(d.get("password", "")) != server_password:
			why = "mot de passe incorrect"
		elif players.size() + _pending_sid.size() >= max_players:   # the listen host counts as a player
			why = "serveur plein"
		if why != "":
			sm.send_auth(id, var_to_bytes({"refused": why}))
			get_tree().create_timer(0.5).timeout.connect(func(): sm.disconnect_peer(id))
			return
		_pending_sid[id] = String(d.get("sid", ""))
		var welcome: Dictionary = welcome_provider.call() if welcome_provider.is_valid() else {}
		if welcome.has("refused"):
			_pending_sid.erase(id)
			sm.send_auth(id, var_to_bytes(welcome))
			get_tree().create_timer(0.5).timeout.connect(func(): sm.disconnect_peer(id))
			return
		sm.send_auth(id, var_to_bytes(welcome))
		sm.complete_auth(id)
		return
	# client: the host's answer
	if d.has("refused"):
		_refusal = Lang.t("refusé par l'hôte : ") + Lang.t(String(d["refused"]))
		return
	if welcome_handler.is_valid():
		welcome_handler.call(d)
	sm.complete_auth(1)


func _ready() -> void:
	stable_id = _load_or_make_stable_id()
	_setup_auth()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func(): session_failed.emit("connexion impossible"))
	# After a refusal the host drops us: keep its reason on screen, not "hôte déconnecté".
	multiplayer.server_disconnected.connect(func(): session_failed.emit(_refusal if _refusal != "" else "hôte déconnecté"))


func host(port: int = 0) -> Error:
	if port <= 0:
		port = default_port()
	var peer := ENetMultiplayerPeer.new()
	# One spare ENet slot: a player over the limit must connect to hear "serveur plein".
	var err := peer.create_server(port, max_players)
	if err != OK:
		session_failed.emit("impossible d'ouvrir le port %d" % port)
		return err
	_setup_auth()
	multiplayer.multiplayer_peer = peer
	players[1] = stable_id
	session_started.emit(true)
	player_registered.emit(1, stable_id)
	return OK


## Dedicated server: the host has no player of its own, every slot is for a joining player.
var dedicated := false


func host_dedicated(port: int) -> Error:
	dedicated = true
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_players + 1)   # spare slot for the "serveur plein" refusal
	if err != OK:
		session_failed.emit("impossible d'ouvrir le port %d" % port)
		return err
	_setup_auth()
	multiplayer.multiplayer_peer = peer
	session_started.emit(true)
	return OK


func join(address: String, port: int = 0) -> Error:
	if port <= 0:
		port = default_port()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		session_failed.emit("adresse invalide")
		return err
	_refusal = ""
	_setup_auth()
	multiplayer.multiplayer_peer = peer
	return OK


func is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


## Building a big map blocks the game for a while (the client builds it when it joins, everyone
## builds a new one on a time jump): keep the connection alive through it.
func _patient(peer_id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet and enet.get_peer(peer_id):
		enet.get_peer(peer_id).set_timeout(64, 120000, 240000)


func _on_connected_to_server() -> void:
	_patient(1)
	session_started.emit(false)
	_register.rpc_id(1, stable_id)


@rpc("any_peer", "reliable")
func _register(sid: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	players[peer_id] = sid
	player_registered.emit(peer_id, sid)


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_patient(id)   # the player is spawned once it has registered its stable id
		_pending_sid.erase(id)


func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	player_left.emit(id)


func _load_or_make_stable_id() -> String:
	# --profile=<name> lets several instances run on one machine (tests, local co-op checks)
	var profile := "default"
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if arg.begins_with("--profile="):
			profile = arg.get_slice("=", 1)
	var path := "user://stable_id_%s.txt" % profile
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		var s := f.get_as_text().strip_edges()
		if s != "":
			return s
	var id := "local:" + Crypto.new().generate_random_bytes(8).hex_encode()
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w:
		w.store_string(id)
	return id
