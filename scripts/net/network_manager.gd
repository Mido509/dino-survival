extends Node
## Autoload "Net". Host-authoritative co-op: the host owns the world state,
## clients only send inputs and action requests.

signal session_started(is_host: bool)
signal session_failed(reason: String)
signal player_registered(peer_id: int, stable_id: String)
signal player_left(peer_id: int)

const DEFAULT_PORT := 24680
## Design: 4 players at launch, maybe more later. Never hard-code 4 elsewhere.
var max_players := 4

## Stable id of the local player. Placeholder until Steam: a random id kept in user://.
## Will be replaced by the Steam ID (same field, same format "steam:<id>").
var stable_id := ""
## peer_id -> stable_id, known by the host for every connected player.
var players := {}


func _ready() -> void:
	stable_id = _load_or_make_stable_id()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func(): session_failed.emit("connexion impossible"))
	multiplayer.server_disconnected.connect(func(): session_failed.emit("hôte déconnecté"))


func host(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, max_players - 1)
	if err != OK:
		session_failed.emit("impossible d'ouvrir le port %d" % port)
		return err
	multiplayer.multiplayer_peer = peer
	players[1] = stable_id
	session_started.emit(true)
	player_registered.emit(1, stable_id)
	return OK


func join(address: String, port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		session_failed.emit("adresse invalide")
		return err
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
