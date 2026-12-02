extends Node2D
## Prototype world: menu, spawning, camera, HUD. Built in code, no art yet.
## Command line (after "--"):  --host | --join=IP | --solo | --profile=NAME | --bot | --seed=N | --quit-after=SECONDS

const WORLD_SIZE := Vector2(900, 600)
const WILD_COUNT := {&"coelophysis": 6, &"plateosaurus": 4, &"herrerasaurus": 2}
const NODE_COUNT := {"arbre": 25, "rocher": 15, "buisson": 20, "fougere": 14, "prele": 10, "cycas": 8}

var players_root: Node2D
var dinos_root: Node2D
var nodes_root: Node2D
var node_spawner: MultiplayerSpawner
var player_spawner: MultiplayerSpawner
var dino_spawner: MultiplayerSpawner
var camera: Camera2D
var hud_label: Label
var log_label: Label
var menu: Control
var _dino_counter := 0
var _messages: Array[String] = []
## Prototype stand-in for the ship storage: records of knocked-out tamed dinos.
var ship_storage: Array[DinoRecord] = []


func _ready() -> void:
	add_to_group("world")
	_setup_input()
	_build_scene()
	Net.player_registered.connect(_on_player_registered)
	Net.player_left.connect(_on_player_left)
	Net.session_started.connect(_on_session_started)
	Net.session_failed.connect(func(r): _log("Erreur réseau : " + r))
	_handle_cmdline()


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_Z, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_Q, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE], "capture": [KEY_E], "order": [KEY_R],
		"craft_1": [KEY_1], "craft_2": [KEY_2], "craft_3": [KEY_3],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _build_scene() -> void:
	var ground := ColorRect.new()
	ground.color = Color(0.35, 0.48, 0.23)
	ground.size = WORLD_SIZE
	add_child(ground)
	# world bounds
	var walls := StaticBody2D.new()
	walls.collision_layer = 1
	for r in [Rect2(-20, -20, WORLD_SIZE.x + 40, 20), Rect2(-20, WORLD_SIZE.y, WORLD_SIZE.x + 40, 20),
			Rect2(-20, 0, 20, WORLD_SIZE.y), Rect2(WORLD_SIZE.x, 0, 20, WORLD_SIZE.y)]:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		cs.shape = rs
		cs.position = r.position + r.size / 2.0
		walls.add_child(cs)
	add_child(walls)
	nodes_root = Node2D.new()
	nodes_root.name = "Nodes"
	add_child(nodes_root)
	node_spawner = MultiplayerSpawner.new()
	node_spawner.name = "NodeSpawner"
	node_spawner.spawn_path = NodePath("../Nodes")
	node_spawner.spawn_function = func(data: Array) -> Node:
		var n := ResourceNode.new().setup(data[0], data[1])
		n.position = data[2]
		return n
	add_child(node_spawner)
	players_root = Node2D.new()
	players_root.name = "Players"
	add_child(players_root)
	dinos_root = Node2D.new()
	dinos_root.name = "Dinos"
	add_child(dinos_root)
	player_spawner = MultiplayerSpawner.new()
	player_spawner.name = "PlayerSpawner"
	player_spawner.spawn_path = NodePath("../Players")
	player_spawner.spawn_function = func(data: Array) -> Node:
		var p := Player.new().setup(data[0], data[1])
		p.position = data[2]
		return p
	add_child(player_spawner)
	dino_spawner = MultiplayerSpawner.new()
	dino_spawner.name = "DinoSpawner"
	dino_spawner.spawn_path = NodePath("../Dinos")
	dino_spawner.spawn_function = func(data: Array) -> Node:
		var d := Dino.new().setup(data[0], StringName(data[1]))
		d.position = data[2]
		return d
	add_child(dino_spawner)
	camera = Camera2D.new()
	add_child(camera)
	var ui := CanvasLayer.new()
	add_child(ui)
	hud_label = Label.new()
	hud_label.position = Vector2(4, 2)
	hud_label.add_theme_font_size_override("font_size", 8)
	ui.add_child(hud_label)
	log_label = Label.new()
	log_label.position = Vector2(4, 300)
	log_label.add_theme_font_size_override("font_size", 8)
	ui.add_child(log_label)
	menu = _build_menu()
	ui.add_child(menu)


func _build_menu() -> Control:
	var box := VBoxContainer.new()
	box.position = Vector2(240, 120)
	var title := Label.new()
	title.text = "Prototype : boucle de capture"
	box.add_child(title)
	var solo := Button.new()
	solo.text = "Jouer seul / Héberger"
	solo.pressed.connect(func(): Net.host())
	box.add_child(solo)
	var ip := LineEdit.new()
	ip.text = "127.0.0.1"
	box.add_child(ip)
	var join := Button.new()
	join.text = "Rejoindre"
	join.pressed.connect(func(): Net.join(ip.text))
	box.add_child(join)
	return box


func _handle_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--host" or a == "--solo":
			Net.host()
		elif a.begins_with("--join="):
			Net.join(a.get_slice("=", 1))
		elif a == "--bot":
			var bot := preload("res://scripts/world/test_bot.gd").new()
			add_child(bot)
		elif a.begins_with("--seed="):
			seed(int(a.get_slice("=", 1)))
		elif a.begins_with("--quit-after="):
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_quit_with_report)


func _on_session_started(is_host: bool) -> void:
	menu.hide()
	_log("Session %s (id %d)" % ["hôte" if is_host else "client", multiplayer.get_unique_id()])
	if is_host:
		_spawn_resources()
		_spawn_wildlife()


func _on_player_registered(peer_id: int, sid: String) -> void:
	if not multiplayer.is_server():
		return
	var pos := WORLD_SIZE / 2.0 + Vector2(players_root.get_child_count() * 20, 0)
	player_spawner.spawn([peer_id, sid, pos])
	_log("Joueur %d arrivé" % peer_id)


func _on_player_left(peer_id: int) -> void:
	var p := players_root.get_node_or_null("P%d" % peer_id)
	if p:
		p.queue_free()
	_log("Joueur %d parti" % peer_id)


func _spawn_resources() -> void:
	var i := 0
	for kind in NODE_COUNT:
		for k in NODE_COUNT[kind]:
			i += 1
			var pos := Vector2(randf_range(20, WORLD_SIZE.x - 20), randf_range(20, WORLD_SIZE.y - 20))
			if pos.distance_to(WORLD_SIZE / 2.0) < 30:
				pos += Vector2(0, 60)
			node_spawner.spawn(["N%d" % i, kind, pos])


func _spawn_wildlife() -> void:
	for sid in WILD_COUNT:
		for i in WILD_COUNT[sid]:
			_dino_counter += 1
			var pos := Vector2(randf_range(40, WORLD_SIZE.x - 40), randf_range(40, WORLD_SIZE.y - 40))
			if pos.distance_to(WORLD_SIZE / 2.0) < 80:
				pos += Vector2(120, 0)
			dino_spawner.spawn(["D%d" % _dino_counter, String(sid), pos])


## Prototype: the ship sits in the middle of the map.
func ship_position() -> Vector2:
	return WORLD_SIZE / 2.0


func store_in_ship(rec: DinoRecord) -> void:
	if rec:
		ship_storage.append(rec)


@rpc("authority", "call_local", "reliable")
func notify(text: String) -> void:
	_log(text)


func _log(text: String) -> void:
	print("[%s] %s" % ["hôte" if multiplayer.has_multiplayer_peer() and multiplayer.is_server() else "client", text])
	_messages.append(text)
	if _messages.size() > 6:
		_messages.pop_front()
	if log_label:
		log_label.text = "\n".join(_messages)


func local_player() -> Player:
	if not multiplayer.has_multiplayer_peer():
		return null
	return players_root.get_node_or_null("P%d" % multiplayer.get_unique_id())


func _process(_delta: float) -> void:
	var me := local_player()
	if me:
		camera.position = me.position
		var tamed := 0
		for d in dinos_root.get_children():
			if (d as Dino).owner_peer == me.peer_id:
				tamed += 1
		var orders := ["suivre", "attaquer", "rester"]
		var inv := []
		for id in me.inv_view:
			inv.append("%s %d" % [GameData.item_name(StringName(id)), me.inv_view[id]])
		hud_label.text = "PV %d   Dinos %d (ordre : %s)\n%s\n[ZQSD] bouger  [Espace] frapper/récolter  [E] breuvage  [R] ordre  [1] hache  [2] br. herbes  [3] br. chair" % [
			me.health.current_health, tamed, orders[me.ally_order], "  ".join(inv) if inv else "Inventaire vide"]


func _quit_with_report() -> void:
	var wild := 0
	var tamed := 0
	for d in dinos_root.get_children():
		if (d as Dino).is_tamed():
			tamed += 1
		else:
			wild += 1
	print("REPORT role=%s players=%d wild=%d tamed=%d ship=%d ally_hits=%d" % ["host" if multiplayer.is_server() else "client", players_root.get_child_count(), wild, tamed, ship_storage.size(), Dino.ally_hits])
	get_tree().quit()
