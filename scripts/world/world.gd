extends Node2D
## Prototype world: menu, spawning, camera, HUD. Built in code, no art yet.
## Command line (after "--"):  --host | --join=IP | --solo | --profile=NAME | --bot | --seed=N | --quit-after=SECONDS

## Current era map. Biomes and wildlife come from data/eras/<era>.json.
var era_id := "trias"
var world_seed := 0
var biomes: BiomeMap
var world_size := Vector2(1600, 1200)
var _map_built := false
## Serialized state of the eras that are NOT loaded right now (era id -> dict, see SaveGame.capture_era).
var era_states := {}
var _ground: Sprite2D
var _terrain: StaticBody2D
## Structured maps only: resources by chunks near the players.
var res_field: ResourceField = null
var _debug_spawn := Vector2.INF
var _debug_clock := -1.0
var _debug_rain := false
var _debug_zoo := false
var _ambience: Ambience
var _bridges: Node2D
var _villages: Node2D
var _waystones: Node2D
## Passage stones switched on in the current era (host decides, synced to everyone, saved per era).
var waystones_on: Array[String] = []
var _waystone_t := 0.0
var _walls: StaticBody2D
var _jumping := false
## Jump vote in progress (host): {target, votes: {peer: bool}, t_left}
var _vote := {}
const GROUND_CELL := 8

var players_root: Node2D
var dinos_root: Node2D
var nodes_root: Node2D
var node_spawner: MultiplayerSpawner
var structures_root: Node2D
var structure_spawner: MultiplayerSpawner
var _structure_counter := 0
var projectiles_root: Node2D
var projectile_spawner: MultiplayerSpawner
var player_spawner: MultiplayerSpawner
var dino_spawner: MultiplayerSpawner
var camera: Camera2D
var hud: Hud
var menu: MainMenu
var _dino_counter := 0
var _node_counter := 0
## Saved state of players who are not connected right now, by stable id.
var known_players := {}
var world_name := "monde"
var _fresh := false
## Dedicated server (--server): no local player, no screen, settings from server.cfg.
var dedicated := false
var server_cfg: ServerConfig
var pause_when_empty := false   # dedicated server: the world stops while nobody is connected
## Map screen [M]: "off" (no map), "explored" (fog, revealed by the group), "full" (all visible).
## Decided by the host: server.cfg map_mode, or --map-mode=; development builds default to "full".
var map_mode := "full" if OS.is_debug_build() else "explored"
var exploration: Exploration
var _explore_t := 0.0
var _debug_give := {}
var _godmode := false
## Bosses defeated in this world (unlocks the next era).
var bosses_defeated: Array[String] = []
const WILD_RESPAWN_EVERY := 20.0
const AUTOSAVE_EVERY := 60.0
var _messages: Array[String] = []
## Prototype stand-in for the ship storage: records of knocked-out tamed dinos.
var ship_storage: Array[DinoRecord] = []
## Team stock in the ship's hold (resources only). Host-owned, copied to clients for display.
var ship_hold := Inventory.new()


func _ready() -> void:
	add_to_group("world")
	UiTheme.apply()
	y_sort_enabled = true   # players, dinos, nodes and structures sorted by feet position together
	_setup_input()
	_build_scene()
	Net.player_registered.connect(_on_player_registered)
	Net.player_left.connect(_on_player_left)
	Net.session_started.connect(_on_session_started)
	Net.welcome_provider = func() -> Dictionary:
		if not _session_ready:
			return {"refused": "l'hôte prépare encore la carte, réessaie dans un instant"}
		return {"era": era_id, "seed": world_seed, "classic": BiomeMap.force_classic,
			"size": BiomeMap.size_override, "map": _map_bytes, "map_mode": map_mode,
			"explored": exploration.explored if exploration else PackedByteArray()}
	Net.welcome_handler = func(w: Dictionary) -> void:
		_receive_map(w["era"], int(w["seed"]), bool(w["classic"]), w["size"], w["map"])
		map_mode = String(w.get("map_mode", "explored"))
		var ex: PackedByteArray = w.get("explored", PackedByteArray())
		if exploration and ex.size() == exploration.explored.size():
			exploration.explored = ex
	Net.session_failed.connect(func(r):
		_log("Erreur réseau : " + r)
		if menu and menu.visible:
			menu.show_error("Erreur : " + r))
	_handle_cmdline()


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_Z, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_Q, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_SPACE], "capture": [KEY_E], "order": [KEY_R],
		"equip_1": [KEY_1], "equip_2": [KEY_2], "equip_3": [KEY_3], "equip_4": [KEY_4], "equip_5": [KEY_5],
		"build_wall": [KEY_B], "build_gate": [KEY_G], "dismantle": [KEY_X],
		"send_home": [KEY_V], "recall": [KEY_T], "sprint": [KEY_SHIFT],
		"ui_craft": [KEY_C], "ui_inventory": [KEY_I], "ui_codex": [KEY_J], "ui_pause": [KEY_ESCAPE], "use_item": [KEY_F],
		"save": [KEY_F5], "weapon_next": [KEY_TAB], "ui_map": [KEY_M], "eat": [KEY_H],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	Controls.add_weapon_keys()
	Controls.load_bindings()
	Controls.add_pad_bindings()
	Settings.load_settings()


func _build_scene() -> void:
	nodes_root = Node2D.new()
	nodes_root.y_sort_enabled = true   # depth by feet position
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
	players_root.y_sort_enabled = true   # depth by feet position
	players_root.name = "Players"
	add_child(players_root)
	dinos_root = Node2D.new()
	dinos_root.y_sort_enabled = true   # depth by feet position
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
		var extra := String(data[3]) if data.size() > 3 else ""
		var d: Dino = (Boss.new() if extra == "boss" else MiniBoss.new() if extra.begins_with("mini:") else Dino.new()).setup(data[0], StringName(data[1]))
		if d is MiniBoss:
			(d as MiniBoss).kind = extra.get_slice(":", 1)
		d.position = data[2]
		if data.size() > 3 and String(data[3]).begins_with("elite:"):
			d.elite = String(data[3]).get_slice(":", 1)
		return d
	add_child(dino_spawner)
	structures_root = Node2D.new()
	structures_root.y_sort_enabled = true   # depth by feet position
	structures_root.name = "Structures"
	add_child(structures_root)
	structure_spawner = MultiplayerSpawner.new()
	structure_spawner.name = "StructureSpawner"
	structure_spawner.spawn_path = NodePath("../Structures")
	structure_spawner.spawn_function = func(d: Array) -> Node:
		var st := Structure.new().setup(d[0], d[1], d[3] if d.size() > 3 else 0)
		st.position = d[2]
		return st
	add_child(structure_spawner)
	projectiles_root = Node2D.new()
	projectiles_root.name = "Projectiles"
	add_child(projectiles_root)
	projectile_spawner = MultiplayerSpawner.new()
	projectile_spawner.name = "ProjectileSpawner"
	projectile_spawner.spawn_path = NodePath("../Projectiles")
	projectile_spawner.spawn_function = func(d: Array) -> Node:
		return Projectile.new().setup(d[0], d[1], d[2], d[3], d[4], d[5], d[6])
	add_child(projectile_spawner)
	camera = Camera2D.new()
	add_child(camera)
	var ui := CanvasLayer.new()
	add_child(ui)
	hud = Hud.new()
	add_child(hud)
	hud.hide()
	hud.craft_requested.connect(func(k):
		var me := local_player()
		if me:
			me.request_craft(k))
	hud.place_requested.connect(func(id):
		var me := local_player()
		if me:
			me.request_place(id))
	hud.eat_requested.connect(func(id):
		var me := local_player()
		if me:
			me.request_eat(id))
	hud.ship_deposit_requested.connect(func():
		var me := local_player()
		if me:
			me.request_ship_deposit())
	hud.post_requested.connect(func(action):
		var me := local_player()
		if me:
			me.request_post(action))
	hud.quest_requested.connect(func(action, qid):
		var me := local_player()
		if me:
			me.request_quest(action, qid))
	hud.lab_requested.connect(func(action, item_id):
		var me := local_player()
		if me:
			me.request_lab(action, item_id))
	hud.hold_requested.connect(func(action, item_id):
		var me := local_player()
		if me:
			me.request_hold(action, item_id))
	hud.ship_level_requested.connect(func(delta):
		var me := local_player()
		if me:
			me.request_ship_level(field.level + delta))
	hud.jump_requested.connect(func(target):
		var me := local_player()
		if me:
			me.request_jump(target))
	hud.outpost_requested.connect(func(action, item_id):
		var me := local_player()
		if me:
			me.request_outpost(action, item_id))
	hud.travel_requested.connect(func(dest):
		var me := local_player()
		if me:
			me.request_travel(dest))
	hud.vote_cast.connect(func(yes):
		var me := local_player()
		if me:
			me.request_vote(yes))
	hud.resume_requested.connect(func(): hud.close_panels())
	hud.save_requested.connect(func():
		if save_world():
			_log("Partie sauvegardée"))
	hud.quit_requested.connect(func():
		if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
			save_world()
		get_tree().quit())
	menu = MainMenu.new()
	add_child(menu)
	menu.continue_world.connect(func(w):
		world_name = w
		_fresh = false
		Net.host())
	menu.new_world.connect(func(w):
		world_name = w
		_fresh = true
		Net.host())
	menu.join.connect(func(ip): Net.join(ip))


## Builds ground, bounds and ship for an era map. Same seed -> same map on every peer.
## The structured map of the current era, as sent to joining players (empty for classic maps).
var _map_bytes := PackedByteArray()
var _session_ready := false   # host: the world is loaded, players may join


## Host. The structured map of an era, ready to build: read from the world's save if it was
## made before, else generated in a thread (the game keeps drawing the loading screen) and saved.
## Ground images are prepared in the same thread. Null for classic (small, fast) maps.
func _prepare_biomes(target: String, p_seed: int, reuse_saved: bool) -> BiomeMap:
	_map_bytes = PackedByteArray()
	if not BiomeMap.is_structured(target):
		return null
	var data := SaveGame.read_map(world_name, target, p_seed) if reuse_saved else PackedByteArray()
	var size := BiomeMap.map_size(target)
	var job := {}
	MapGen.progress = ""
	var thread := Thread.new()
	thread.start(func():
		var g: MapGen = MapGen.from_bytes(data, p_seed) if not data.is_empty() else null
		job["loaded"] = g != null
		if g == null:
			g = MapGen.new(p_seed, size)
			job["bytes"] = g.to_bytes()
		MapGen.progress = "Préparation du sol"
		var bm := BiomeMap.new(target, p_seed, g)
		bm.prepare_ground()
		job["biomes"] = bm)
	var t0 := Time.get_ticks_msec()
	var what := "Chargement de la carte" if not data.is_empty() else "Génération de la carte"
	while thread.is_alive():
		_show_loading.rpc("%s… %s (%d s)" % [what, MapGen.progress, (Time.get_ticks_msec() - t0) / 1000])
		await get_tree().create_timer(0.25).timeout
	thread.wait_to_finish()
	if job.has("bytes"):
		_map_bytes = job["bytes"]
		var err := SaveGame.write_map(world_name, target, p_seed, _map_bytes)
		if err != OK:
			_log("Carte non enregistrée (%s)" % error_string(err))
	else:
		_map_bytes = data
	print("[hôte] carte %s : %s en %.1f s, %d Ko" % [target, "relue" if job["loaded"] else "générée",
		(Time.get_ticks_msec() - t0) / 1000.0, _map_bytes.size() / 1024])
	return job["biomes"]


## Loading screen on every peer ("" hides it). A dedicated server prints it every few seconds.
@rpc("authority", "call_local", "reliable")
func _show_loading(text: String) -> void:
	if dedicated:
		if text != "" and Time.get_ticks_msec() - _loading_logged > 5000:
			_loading_logged = Time.get_ticks_msec()
			_server_log(text)
		return
	if hud:
		hud.show_loading(text)


var _loading_logged := -10000


func build_map(p_era: String, p_seed: int, prepared: BiomeMap = null) -> void:
	if _map_built and p_era == era_id and p_seed == world_seed and prepared == null:
		return
	if _map_built:
		_clear_map_visuals()
	_map_built = true
	era_id = p_era
	world_seed = p_seed
	biomes = prepared if prepared else BiomeMap.new(era_id, world_seed)
	world_size = biomes.size
	# the camera never shows past the edges of the map
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(world_size.x)
	camera.limit_bottom = int(world_size.y)
	exploration = Exploration.new().setup(world_size)
	var ground := Sprite2D.new()
	_ground = ground
	ground.name = "Ground"
	ground.centered = false
	ground.z_index = -2
	ground.scale = Vector2(GROUND_CELL, GROUND_CELL)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex := biomes.ground_textures()
	if biomes.gen:
		_build_structured_ground(ground, tex)
	elif tex.size() > 0 and tex.size() <= 4 and not DisplayServer.get_name() == "headless":
		# textured ground: index map + one tiling texture per biome
		var idx := biomes.index_image(GROUND_CELL)
		ground.texture = ImageTexture.create_from_image(idx)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/ground.gdshader")
		for i in 4:
			mat.set_shader_parameter("tex%d" % i, tex[mini(i, tex.size() - 1)])
		mat.set_shader_parameter("map_cells", Vector2(idx.get_width(), idx.get_height()))
		mat.set_shader_parameter("cell", float(GROUND_CELL))
		mat.set_shader_parameter("tile", float(tex[0].get_width()))
		ground.material = mat
	else:
		ground.texture = ImageTexture.create_from_image(biomes.ground_image(GROUND_CELL))
	add_child(ground)
	move_child(ground, 0)
	ship_marker = ShipMarker.new()
	ship_marker.position = ship_position()
	ship_marker.z_index = -1
	ship_marker.radius = field.radius()
	ship_marker.build_radius = build_radius()
	add_child(ship_marker)
	move_child(ship_marker, 1)
	if DisplayServer.get_name() != "headless":
		ship_marker.add_child(Ambience.make_light(Color(0.55, 0.8, 1.0), 170.0, 0.75))
	var walls := StaticBody2D.new()
	_walls = walls
	walls.collision_layer = 1
	for r in [Rect2(-20, -20, world_size.x + 40, 20), Rect2(-20, world_size.y, world_size.x + 40, 20),
			Rect2(-20, 0, 20, world_size.y), Rect2(world_size.x, 0, 20, world_size.y)]:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		cs.shape = rs
		cs.position = r.position + r.size / 2.0
		walls.add_child(cs)
	add_child(walls)
	if biomes.gen:
		_terrain = _terrain_body(biomes.gen)
		add_child(_terrain)
		res_field = ResourceField.new().setup(self, biomes.gen)
		add_child(res_field)
		_bridges = _build_bridges(biomes.gen)
		add_child(_bridges)
		_villages = _build_villages(biomes.gen)
		add_child(_villages)
		_waystones = _build_waystones(biomes.gen)
		add_child(_waystones)
		if DisplayServer.get_name() != "headless":
			_ambience = Ambience.new().setup(self)
			add_child(_ambience)


## Ground of a structured map: terrain index map + tiling textures (biomes, water, path, cliff rock).
func _build_structured_ground(ground: Sprite2D, tex: Array[Texture2D]) -> void:
	ground.scale = Vector2(MapGen.CELL, MapGen.CELL)
	if tex.size() < 3 or DisplayServer.get_name() == "headless":
		ground.texture = ImageTexture.create_from_image(biomes.terrain_color_image())
		return
	var idx := biomes.terrain_image()
	ground.texture = ImageTexture.create_from_image(idx)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground_structured.gdshader")
	mat.set_shader_parameter("index_map", ground.texture)
	var atlas_json := "res://assets/tiles/%s_atlas.json" % biomes.era_id
	if FileAccess.file_exists(atlas_json):
		var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(atlas_json))
		mat.set_shader_parameter("atlas", load(atlas_json.replace(".json", ".png")))
		mat.set_shader_parameter("dual_map", ImageTexture.create_from_image(biomes.dual_tile_image(atlas)))
		mat.set_shader_parameter("has_atlas", true)
		mat.set_shader_parameter("dual_low", ImageTexture.create_from_image(biomes.dual_tile_image(atlas, true)))
		mat.set_shader_parameter("path_tile", _path_tile(atlas))
		mat.set_shader_parameter("smooth_trails", true)
		var wpath := atlas_json.replace("_atlas.json", "_water.png")
		if ResourceLoader.exists(wpath):
			mat.set_shader_parameter("water_mask", load(wpath))
			mat.set_shader_parameter("has_water_mask", true)
	if ResourceLoader.exists("res://assets/decor/falaise_cote.png"):
		mat.set_shader_parameter("cliff_side", load("res://assets/decor/falaise_cote.png"))
		mat.set_shader_parameter("cliff_top", load("res://assets/decor/falaise_bord.png"))
		mat.set_shader_parameter("has_edges", true)
	if ResourceLoader.exists("res://assets/decor/falaise_roche.png"):
		mat.set_shader_parameter("rock", load("res://assets/decor/falaise_roche.png"))
		mat.set_shader_parameter("has_rock", true)
	if ResourceLoader.exists("res://assets/decor/falaise_paroi.png"):
		mat.set_shader_parameter("wall", load("res://assets/decor/falaise_paroi.png"))
		mat.set_shader_parameter("has_wall", true)
	var all: Array = tex.duplicate()
	for extra in ["sol_eau", "sol_sentier", "sol_falaise"]:
		all.append(load("res://assets/decor/%s.png" % extra))
	for i in 6:
		mat.set_shader_parameter("tex%d" % i, all[i])
	mat.set_shader_parameter("map_cells", Vector2(idx.get_width(), idx.get_height()))
	mat.set_shader_parameter("cell", float(MapGen.CELL))
	mat.set_shader_parameter("tile", 96.0)
	var trail_tex := ImageTexture.create_from_image(biomes.trail_image())
	mat.set_shader_parameter("trails", trail_tex)
	mat.set_shader_parameter("trails_soft", trail_tex)
	ground.material = mat


## Water and cliffs block everyone: one rectangle per horizontal run of blocked cells.
## Wooden bridges laid over the river where a main trail crosses it (MapGen.bridges). Visual only:
## the deck column is walkable in the map data, the water around it is not.
func _build_bridges(g: MapGen) -> Node2D:
	var root := Node2D.new()
	root.name = "Ponts"
	root.z_index = -1
	var tex: Texture2D = load("res://assets/decor/pont.png") if ResourceLoader.exists("res://assets/decor/pont.png") else null
	if tex == null:
		return root
	for b in g.bridges:
		var top := g.world_of(Vector2i(b["x"], b["y0"])) - Vector2(0, MapGen.CELL / 2.0)
		var bottom := g.world_of(Vector2i(b["x"], b["y1"])) + Vector2(0, MapGen.CELL / 2.0)
		var at := ((top + bottom) / 2.0).floor()
		var sc := Vector2.ONE * maxf(1.0, (bottom.y - top.y + 36.0) / tex.get_height())
		var shadow := Sprite2D.new()   # the deck's shadow on the water
		shadow.texture = tex
		shadow.position = at + Vector2(3, 4)
		shadow.scale = sc
		shadow.modulate = Color(0, 0.05, 0.1, 0.3)
		root.add_child(shadow)
		var s := Sprite2D.new()
		s.texture = tex
		s.position = at
		s.scale = sc
		root.add_child(s)
	return root


static var _peoples := {}


static func peoples() -> Dictionary:
	if _peoples.is_empty():
		_peoples = JSON.parse_string(FileAccess.get_file_as_string("res://data/peoples.json"))
	return _peoples


## Villages of the three peoples (MapGen.settlements): huts that block like walls, a centrepiece,
## and villagers. Same layout on every peer (it only depends on the map).
func _build_villages(g: MapGen) -> Node2D:
	var root := Node2D.new()
	root.name = "Campements"
	root.y_sort_enabled = true
	var hut_spots := [Vector2(-72, -34), Vector2(64, -46), Vector2(-14, 60)]
	var npc_spots := [Vector2(-30, 12), Vector2(32, 16), Vector2(4, -24)]
	for st in g.settlements:
		var pid: String = st["people"]
		var pdata: Dictionary = peoples()[pid]
		var c := g.world_of(st["cell"])
		var body := StaticBody2D.new()
		body.collision_layer = 1
		root.add_child(body)
		for k in hut_spots.size():
			var tex: Texture2D = load("res://assets/peuples/%s.png" % pdata["huts"][k % pdata["huts"].size()])
			var at: Vector2 = (c + hut_spots[k]).floor()
			var s := Sprite2D.new()
			s.texture = tex
			s.centered = false
			s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
			s.position = at
			root.add_child(s)
			var cs := CollisionShape2D.new()
			var r := RectangleShape2D.new()
			r.size = Vector2(tex.get_width() * 0.75, 14)
			cs.shape = r
			cs.position = at + Vector2(0, -7)
			body.add_child(cs)
		if DisplayServer.get_name() != "headless":
			# village lights: campfire for the castaways and the clan, glowing stones for the Resonants
			var lc := Color(1.0, 0.55, 0.25) if pid != "resonants" else Color(0.3, 0.8, 1.0)
			var vl := Ambience.make_light(lc, 150.0, 0.8, pid != "resonants")
			vl.position = c + Vector2(0, -6)
			root.add_child(vl)
		if String(pdata.get("center", "")) != "":
			var ct: Texture2D = load("res://assets/peuples/%s.png" % pdata["center"])
			var cspr := Sprite2D.new()
			cspr.texture = ct
			cspr.centered = false
			cspr.offset = Vector2(-floorf(ct.get_width() / 2.0), -ct.get_height())
			cspr.position = c.floor()
			root.add_child(cspr)
		var npcs: Array = pdata["npcs"]
		for k in npcs.size():
			var v := Villager.new().setup(pid, npcs[k], pdata["sprites"][k % pdata["sprites"].size()], (c + npc_spots[k % npc_spots.size()]).floor())
			root.add_child(v)
	return root


## Passage stones: one by each village and one by the boss arena, on a free walkable spot.
func _build_waystones(g: MapGen) -> Node2D:
	var root := Node2D.new()
	root.name = "Pierres"
	root.y_sort_enabled = true
	for st in g.settlements:
		var pid: String = st["people"]
		var at := g.free_spot(g.world_of(st["cell"]) + Vector2(46, 38), 0, 4)
		root.add_child(Waystone.new().setup(pid, String(peoples()[pid]["name"]), at))
	for poi in g.pois:
		if poi["kind"] == "arene_boss":
			root.add_child(Waystone.new().setup("arene", "Arène du boss", g.free_spot(g.world_of(poi["cell"]), 7, 14)))
	return root


func waystone(id: String) -> Waystone:
	return _waystones.get_node_or_null("Pierre_" + id) as Waystone if _waystones else null


## Stone close enough to use with F, or null.
func waystone_near(pos: Vector2) -> Waystone:
	if _waystones == null:
		return null
	for w in _waystones.get_children():
		if (w as Waystone).position.distance_to(pos) < Waystone.USE_RANGE:
			return w
	return null


## Where a player can travel to: the ship plus every stone switched on. [[id, label], ...]
func travel_destinations() -> Array:
	var out := [["vaisseau", "Vaisseau"]]
	var i := 0
	for o in outposts():
		i += 1
		out.append([String(o.name), Lang.t("Avant-poste %d") % i])
	if _waystones:
		for w in _waystones.get_children():
			if (w as Waystone).active:
				out.append([(w as Waystone).id, (w as Waystone).label])
	return out


## Host only. Reveals the map around the players and tells everyone which squares are new.
func _tick_exploration(delta: float) -> void:
	_explore_t -= delta
	if _explore_t > 0.0 or exploration == null or map_mode != "explored":
		return
	_explore_t = 0.5
	var fresh := PackedInt32Array()
	for p in players_root.get_children():
		fresh.append_array(exploration.reveal((p as Node2D).position))
	if not fresh.is_empty():
		_fog_reveal.rpc(fresh)


@rpc("authority", "call_local", "reliable")
func _fog_reveal(indices: PackedInt32Array) -> void:
	if exploration:
		exploration.apply(indices)
		if hud:
			hud.fog_changed()


@rpc("authority", "call_local", "reliable")
func _sync_explored(data: PackedByteArray) -> void:
	if exploration and data.size() == exploration.explored.size():
		exploration.explored = data
		if hud:
			hud.fog_changed()


## Host only. Switches on the stones players walk up to.
func _tick_waystones(delta: float) -> void:
	_waystone_t -= delta
	if _waystone_t > 0.0 or _waystones == null:
		return
	_waystone_t = 0.5
	for w in _waystones.get_children():
		var ws := w as Waystone
		if ws.active:
			continue
		for p in players_root.get_children():
			if (p as Node2D).position.distance_to(ws.position) < Waystone.ACTIVATE_RANGE:
				waystones_on.append(ws.id)
				_sync_waystones.rpc(waystones_on)
				notify.rpc("Pierre de passage activée : %s", [ws.label])
				break


@rpc("authority", "call_local", "reliable")
func _sync_waystones(on: Array) -> void:
	waystones_on.assign(on)
	_apply_waystones()


func _apply_waystones() -> void:
	if _waystones == null:
		return
	for w in _waystones.get_children():
		(w as Waystone).set_active(waystones_on.has((w as Waystone).id))


## Host only. Travel from the ship or from a stone that is on, to another destination.
func travel_request(p: Player, dest_id: String) -> void:
	var here := waystone_near(p.position)
	var at_ship := near_ship(p.position) or outpost_near(p.position, 60.0) != null
	if not at_ship and (here == null or not here.active):
		notify.rpc_id(p.peer_id, "Il faut être au vaisseau ou près d'une pierre de passage active", [])
		return
	var dest := Vector2.INF
	var label := ""
	if dest_id == "vaisseau":
		dest = ship_position() + Vector2(0, 26)
		label = "le vaisseau"
	elif outpost_by_name(dest_id):
		var op := outpost_by_name(dest_id)
		dest = op.position + Vector2(0, 20)
		label = "l'avant-poste"
	else:
		var ws := waystone(dest_id)
		if ws and ws.active:
			dest = ws.position + Vector2(0, 16)
			label = ws.label
	if dest == Vector2.INF:
		notify.rpc_id(p.peer_id, "Destination inconnue", [])
		return
	if dest.distance_to(p.position) < 80.0:
		notify.rpc_id(p.peer_id, "Tu y es déjà", [])
		return
	p.start_travel(dest, label, float(field.data["waystone_seconds"]), float(field.data["waystone_cost"]), "")


## Villager close enough to talk to, or null (local: villagers are not networked).
func villager_near(pos: Vector2) -> Villager:
	if _villages == null:
		return null
	var best: Villager = null
	var best_d := Villager.TALK_RANGE
	for n in _villages.get_children():
		if n is Villager and (n as Villager).position.distance_to(pos) < best_d:
			best = n
			best_d = (n as Villager).position.distance_to(pos)
	return best


## Atlas tile (column, row) filled with path.
func _path_tile(atlas: Dictionary) -> Vector2:
	var rows: int = atlas["rows_per_set"]
	for i in atlas["sets"].size():
		var pair: PackedStringArray = String(atlas["sets"][i]).split("_")
		if "sentier" in pair:
			var m: Array = atlas["masks"]["1111" if pair[0] == "sentier" else "0000"][0]
			return Vector2(m[0], m[1] + i * rows)
	return Vector2.ZERO


func _terrain_body(g: MapGen) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Terrain"
	body.collision_layer = 1
	for y in g.cells.y:
		var x := 0
		while x < g.cells.x:
			if g.walkable(Vector2i(x, y)):
				x += 1
				continue
			var x0 := x
			while x < g.cells.x and not g.walkable(Vector2i(x, y)):
				x += 1
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			rs.size = Vector2((x - x0) * MapGen.CELL, MapGen.CELL)
			cs.shape = rs
			cs.position = Vector2(x0 * MapGen.CELL, y * MapGen.CELL) + rs.size / 2.0
			body.add_child(cs)
	return body


func _clear_map_visuals() -> void:
	if res_field:
		res_field.clear()
	for n in [_ground, ship_marker, _walls, _terrain, res_field, _ambience, _bridges, _villages, _waystones]:
		if is_instance_valid(n):
			n.free()
	res_field = null
	_ambience = null
	_bridges = null
	_villages = null
	_waystones = null
	waystones_on.clear()
	_terrain = null
	_map_built = false


## Client. The host's map: `data` is the structured map itself (never regenerated here, so the
## client always has exactly the host's map, even one made by an older version of the game).
@rpc("authority", "reliable")
func _receive_map(p_era: String, p_seed: int, classic := false, size_override := Vector2i.ZERO,
		data := PackedByteArray()) -> void:
	BiomeMap.force_classic = classic   # the client follows the host's map type
	BiomeMap.size_override = size_override
	var prepared: BiomeMap = null
	if not data.is_empty():
		var g := MapGen.from_bytes(data, p_seed)
		if g:
			prepared = BiomeMap.new(p_era, p_seed, g)
	# built right away (no waiting for a frame): the host's next messages need the map to exist
	build_map(p_era, p_seed, prepared)
	if hud:
		hud.show_loading("")
	if biomes:
		_log("Arrivée : %s" % biomes.era["name"])


func _handle_cmdline() -> void:
	# options first, actions (--host, --join) after
	var args: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if not _is_action_arg(a):
			args.append(a)
	for a in OS.get_cmdline_user_args():
		if _is_action_arg(a):
			args.append(a)
	if OS.has_feature("dedicated_server") and not args.has("--server"):
		args.append("--server")   # exported as a dedicated server: starts as one without arguments
	for a in args:
		if a == "--host" or a == "--solo":
			Net.host()
		elif a == "--server":
			_start_dedicated()
		elif a.begins_with("--join="):
			var addr := a.get_slice("=", 1)   # IP or IP:PORT
			Net.join(addr.get_slice(":", 0), int(addr.get_slice(":", 1)) if addr.contains(":") else 0)
		elif a.begins_with("--join-password="):
			Net.join_password = a.get_slice("=", 1)
		elif a == "--bot":
			add_child(preload("res://scripts/world/test_bot.gd").new())
		elif a == "--bot=peaceful":
			var pb := preload("res://scripts/world/test_bot.gd").new()
			pb.peaceful = true
			add_child(pb)
		elif a == "--bot=boss":
			add_child(preload("res://scripts/world/test_bot_boss.gd").new())
		elif a.begins_with("--screenshot="):
			# debug: --screenshot=/path/file.png@seconds (needs a real renderer, not --headless)
			var spec := a.get_slice("=", 1)
			var path := spec.get_slice("@", 0)
			var secs := float(spec.get_slice("@", 1)) if spec.contains("@") else 3.0
			get_tree().create_timer(secs).timeout.connect(func():
				var img := get_viewport().get_texture().get_image()
				img.save_png(path)
				print("SCREENSHOT ", path))
		elif a.begins_with("--ui="):
			# debug: open a panel once the game starts (craft, inventory, pause) for screenshots
			var which := a.get_slice("=", 1)
			Net.session_started.connect(func(_h):
				await get_tree().create_timer(1.0).timeout
				var me := local_player()
				var inv: Dictionary = me.inv_view if me else {}
				if which == "craft":
					hud.toggle_craft(inv)
				elif which == "inventory":
					hud.toggle_inventory(inv)
				elif which == "pause":
					hud.toggle_pause(true)
				elif which == "ship":
					hud.toggle_ship()
				elif which == "post":
					hud.toggle_post()
				elif which == "codex":
					hud.toggle_codex()
				elif which == "map":
					hud.toggle_map(self)
				elif which == "keys":
					hud.open_keys()
				elif which == "options":
					hud.open_options()
				elif which == "actions":
					hud.open_actions()
				elif which == "talk":
					var v := villager_near(me.position) if me else null
					if v == null and _villages:
						for n in _villages.get_children():
							if n is Villager:
								v = n
								break
					if v:
						hud.open_dialogue(v))
		elif a.begins_with("--defeated=") and OS.is_debug_build():
			for b in a.get_slice("=", 1).split(","):
				bosses_defeated.append(b)
		elif a == "--bot=jump":
			add_child(preload("res://scripts/world/test_bot_jump.gd").new())
		elif a == "--bot=voter":
			var vb := Node.new()
			vb.set_script(preload("res://scripts/world/test_bot_voter.gd"))
			add_child(vb)
		elif a == "--godmode" and OS.is_debug_build():
			_godmode = true
		elif a == "--bot=work":
			add_child(preload("res://scripts/world/test_bot_work.gd").new())
		elif a.begins_with("--time-speed=") and OS.is_debug_build():
			time_speed = float(a.get_slice("=", 1))
		elif a.begins_with("--clock=") and OS.is_debug_build():
			# debug: --clock=DAY,FRACTION (fraction of the day, 0 = sunrise, 0.7 = nightfall)
			var parts := a.get_slice("=", 1).split(",")
			var frac := float(parts[1]) if parts.size() > 1 else 0.0   # "--clock=3" = sunrise of day 3
			_debug_clock = (float(parts[0]) - 1.0 + frac) * float(Clock.data()["day_seconds"])
		elif a == "--zoo" and OS.is_debug_build():
			_debug_zoo = true
		elif a == "--rain" and OS.is_debug_build():
			_debug_rain = true
		elif a == "--bot=travel":
			add_child(preload("res://scripts/world/test_bot_travel.gd").new())
		elif a == "--bot=fauna":
			add_child(preload("res://scripts/world/test_bot_fauna.gd").new())
		elif a == "--bot=clock":
			add_child(preload("res://scripts/world/test_bot_clock.gd").new())
		elif a == "--bot=quest":
			add_child(preload("res://scripts/world/test_bot_quest.gd").new())
		elif a == "--bot=codex":
			add_child(preload("res://scripts/world/test_bot_codex.gd").new())
		elif a == "--bot=bridge":
			add_child(preload("res://scripts/world/test_bot_bridge.gd").new())
		elif a == "--bot=home":
			add_child(preload("res://scripts/world/test_bot_home.gd").new())
		elif a == "--bot=struct":
			add_child(preload("res://scripts/world/test_bot_struct.gd").new())
		elif a == "--bot=zone":
			add_child(preload("res://scripts/world/test_bot_zone.gd").new())
		elif a == "--bot=wall":
			add_child(preload("res://scripts/world/test_bot_wall.gd").new())
		elif a == "--bot=field":
			add_child(preload("res://scripts/world/test_bot_field.gd").new())
		elif a == "--bot=survival":
			add_child(preload("res://scripts/world/test_bot_survival.gd").new())
		elif a == "--bot=copper":
			add_child(preload("res://scripts/world/test_bot_copper.gd").new())
		elif a == "--bot=hide":
			add_child(preload("res://scripts/world/test_bot_hide.gd").new())
		elif a == "--bot=iron":
			add_child(preload("res://scripts/world/test_bot_iron.gd").new())
		elif a == "--bot=modules":
			add_child(preload("res://scripts/world/test_bot_modules.gd").new())
		elif a == "--bot=outpost":
			add_child(preload("res://scripts/world/test_bot_outpost.gd").new())
		elif a == "--bot=weapons":
			add_child(preload("res://scripts/world/test_bot_weapons.gd").new())
		elif a.begins_with("--bot=") and ResourceLoader.exists("res://scripts/world/test_bot_%s.gd" % a.get_slice("=", 1)):
			# newer test bots: --bot=NAME loads scripts/world/test_bot_NAME.gd (it sets its own report_tag)
			add_child(load("res://scripts/world/test_bot_%s.gd" % a.get_slice("=", 1)).new())
		elif a.begins_with("--give=") and OS.is_debug_build():
			# test/debug only: items given to every player on arrival, e.g. --give=gourdin:1,fleche:10
			for pair in a.get_slice("=", 1).split(","):
				_debug_give[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
		elif a.begins_with("--world="):
			world_name = a.get_slice("=", 1)
		elif a.begins_with("--spawn-at=") and OS.is_debug_build():
			# debug: first player appears here, e.g. --spawn-at=3000,2400
			var xy := a.get_slice("=", 1).split(",")
			_debug_spawn = Vector2(float(xy[0]), float(xy[1]))
		elif a.begins_with("--work-speed=") and OS.is_debug_build():
			work_speed = float(a.get_slice("=", 1))
		elif a.begins_with("--offline-skew=") and OS.is_debug_build():
			offline_skew = float(a.get_slice("=", 1))
		elif a == "--map=small":
			BiomeMap.size_override = Vector2i(9600, 7200)   # tests: structured map, original size
		elif a == "--map=classic":
			BiomeMap.force_classic = true   # tests: small noise map instead of the structured one
		elif a == "--fresh":
			_fresh = true
		elif a.begins_with("--map-mode="):
			map_mode = a.get_slice("=", 1)
		elif a.begins_with("--seed="):
			world_seed = int(a.get_slice("=", 1))
			seed(world_seed)
		elif a.begins_with("--quit-after="):
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_quit_with_report)


func _is_action_arg(a: String) -> bool:
	return a == "--host" or a == "--solo" or a.begins_with("--join=") or a == "--server"


## Dedicated server: settings from server.cfg (or the command line), then the session starts
## without a local player. The world is loaded if it exists, created otherwise.
func _start_dedicated() -> void:
	dedicated = true
	server_cfg = ServerConfig.load_config(OS.get_cmdline_user_args())
	world_name = String(server_cfg.get_value("world"))
	_fresh = _fresh or not SaveGame.exists(world_name)
	if _fresh and int(server_cfg.get_value("seed")) != 0:
		world_seed = int(server_cfg.get_value("seed"))
	elif _fresh and world_seed == 0:
		world_seed = randi() % 1000000 + 1
	Net.max_players = int(server_cfg.get_value("max_players"))
	Net.server_password = String(server_cfg.get_value("password"))
	pause_when_empty = bool(server_cfg.get_value("pause_when_empty"))
	map_mode = String(server_cfg.get_value("map_mode"))
	_server_log("Serveur dédié %s : monde « %s », port %d, %d joueurs max, mot de passe %s, pause si vide : %s (config : %s)" % [
		Net.game_version(), world_name, int(server_cfg.get_value("port")), Net.max_players,
		"oui" if Net.server_password != "" else "non", "oui" if pause_when_empty else "non", server_cfg.path])
	_server_log("Carte des joueurs : %s" % map_mode)
	(multiplayer as SceneMultiplayer).peer_authenticating.connect(func(_id):
		_set_world_paused(false))   # someone is coming: the world runs again for them
	(multiplayer as SceneMultiplayer).peer_authentication_failed.connect(func(_id):
		_set_world_paused(true))    # refused or gave up: back to sleep if nobody else is here
	_start_console()
	if Net.host_dedicated(int(server_cfg.get_value("port"))) != OK:
		_server_log("Impossible d'ouvrir le port %d : arrêt" % int(server_cfg.get_value("port")))
		get_tree().quit(1)


## Server commands: lines written to server_commands.txt (next to server.cfg) are run then the
## file is removed: save, stop, status, players. The Docker entrypoint writes "stop" there when
## the container is stopped, so the world is saved first. Polled every second, even in pause.
func _start_console() -> void:
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.timeout.connect(func():
		var path := server_cfg.path.get_base_dir().path_join("server_commands.txt")
		if not FileAccess.file_exists(path):
			return
		var lines := FileAccess.get_file_as_string(path).split("\n", false)
		DirAccess.remove_absolute(path)
		for l in lines:
			if l.strip_edges() != "":
				_console_command(l.strip_edges()))
	add_child(t)


func _console_command(line: String) -> void:
	match line.get_slice(" ", 0).to_lower():
		"save":
			save_world()
			_server_log("Sauvegardé")
		"stop", "quit", "exit":
			_server_log("Arrêt : sauvegarde…")
			if _session_ready:
				save_world()
			get_tree().quit(0)
		"status":
			_server_log("Monde « %s », ère %s, %d joueur(s), %s" % [world_name, era_id,
				players_root.get_child_count(), "en pause" if get_tree().paused else "en marche"])
		"players":
			for p in players_root.get_children():
				_server_log("%s : %s" % [p.name, (p as Player).stable_id])
		_:
			_server_log("Commandes : save, stop, status, players")


## Server console line, with the time (read by Docker logs and the like).
func _server_log(text: String) -> void:
	print("[%s] %s" % [Time.get_datetime_string_from_system(false, true), text])


## Dedicated server with pause_when_empty: everything but the network stops while nobody plays.
func _set_world_paused(on: bool) -> void:
	if not dedicated or get_tree().paused == on:
		return
	if on and (not pause_when_empty or not _session_ready):
		return
	if on:
		for p in players_root.get_children():
			if not p.is_queued_for_deletion():
				return   # somebody is still here
	get_tree().paused = on
	_server_log("Monde en pause (personne de connecté)" if on else "Monde relancé")


func _on_session_started(is_host: bool) -> void:
	menu.hide()
	if not dedicated:
		hud.show()
	_log("Session %s (id %d)" % ["hôte" if is_host else "client", multiplayer.get_unique_id()])
	if is_host:
		if not _fresh and SaveGame.exists(world_name) and await load_world():
			_log("Monde « %s » chargé" % world_name)
		else:
			SaveGame.delete_maps(world_name)   # a new world under this name: old maps go
			await _load_era(era_id, {})
			_log("Nouveau monde « %s » (%s, graine %d)" % [world_name, biomes.era["name"], world_seed])
		if _debug_clock >= 0.0:
			clock.t = _debug_clock
		if _debug_rain:
			clock.raining = true
			_weather_t = 9999.0
		if _debug_zoo:
			get_tree().create_timer(0.5).timeout.connect(_spawn_zoo)
		_show_loading.rpc("")
		_session_ready = true
		if _host_sid != "":
			_on_player_registered(1, _host_sid)
			_host_sid = ""
		if dedicated:
			_server_log("Prêt : les joueurs peuvent se connecter")
			_set_world_paused(true)
		var rt := Timer.new()
		rt.wait_time = 4.0 if res_field else WILD_RESPAWN_EVERY
		rt.autostart = true
		rt.timeout.connect(_respawn_wildlife)
		add_child(rt)
		var t := Timer.new()
		t.wait_time = AUTOSAVE_EVERY if not dedicated else maxf(30.0, float(server_cfg.get_value("autosave_minutes")) * 60.0)
		t.autostart = true
		t.timeout.connect(save_world)
		add_child(t)


var _host_sid := ""   # the listen host's own player waits for the map to exist


func _on_player_registered(peer_id: int, sid: String) -> void:
	if not multiplayer.is_server():
		return
	if peer_id == 1 and not _session_ready:
		_host_sid = sid   # spawned once the world is loaded, at the ship or where they left
		return
	if peer_id != 1:
		_sync_hold.rpc_id(peer_id, ship_hold.to_dict())
		_sync_modules.rpc_id(peer_id, field.installed.keys())
		if res_field:
			res_field.send_full_state(peer_id)
		_sync_progress.rpc_id(peer_id, bosses_defeated)
		_sync_codex.rpc_id(peer_id, codex.to_dict())
		_sync_quests.rpc_id(peer_id, quests.to_dict())
		_sync_clock.rpc_id(peer_id, clock.t, clock.raining)
		_sync_waystones.rpc_id(peer_id, waystones_on)
	var saved: Dictionary = known_players.get(sid, {})
	var pos := SaveGame.a2v(saved["pos"]) if saved.has("pos") else ship_position() + Vector2(players_root.get_child_count() * 20, 0)
	if _debug_spawn != Vector2.INF:
		pos = _debug_spawn
	var p: Player = player_spawner.spawn([peer_id, sid, pos])
	if not saved.is_empty():
		p.health.current_health = float(saved.get("hp", p.health.max_health))
		for id in saved.get("inventory", {}):
			p.inventory.add(id, int(saved["inventory"][id]))
		p.ally_order = int(saved.get("order", 0)) as Dino.Order
		p.hunger = float(saved.get("hunger", p.hunger))
		p.sated_t = float(saved.get("sated", 0.0))
		var eq: String = saved.get("equipped", "poing")
		p.equipped = eq if eq == "poing" or p.inventory.count(eq) > 0 else "poing"
		p._push_inventory()
		known_players.erase(sid)
	if _godmode:
		p.health.max_health = 100000.0
		p.health.current_health = 100000.0
	for id in _debug_give:
		p.inventory.add(id, _debug_give[id])
	if not _debug_give.is_empty():
		p._push_inventory()
	# dinos that went to the ship because this player left come back out
	var back := 0
	for rec in ship_storage.duplicate():
		if rec.owner_stable_id == sid and rec.stasis == "owner_away":
			ship_storage.erase(rec)
			rec.stasis = ""
			_spawn_tamed(rec, pos + Vector2(randf_range(-20, 20), randf_range(10, 25)), p.ally_order, rec.health, peer_id)
			back += 1
	for d in dinos_root.get_children():
		if (d as Dino).order == Dino.Order.WORK and (d as Dino).record.owner_stable_id == sid:
			(d as Dino).owner_peer = peer_id
	if peer_id != 1:
		for post in posts():
			_sync_post.rpc_id(peer_id, post.name, post.stock, workers_of(post).size())
	_send_away_report(peer_id)
	_log("Joueur %d arrivé%s" % [peer_id, Lang.t(" (%d dinos sortis du vaisseau)") % back if back else ""])


func _on_player_left(peer_id: int) -> void:
	var p := players_root.get_node_or_null("P%d" % peer_id) as Player
	if p and multiplayer.is_server():
		known_players[p.stable_id] = SaveGame.player_state(p)
		# their dinos go into stasis in the ship until they come back
		for d in dinos_root.get_children():
			var dino := d as Dino
			if dino.order == Dino.Order.WORK and dino.owner_peer == peer_id:
				dino.owner_peer = -1   # keeps working while its owner is away
				continue
			if dino.owner_peer == peer_id and not dino.is_queued_for_deletion():
				dino.record.stasis = "owner_away"
				dino.record.health = dino.health.current_health
				store_in_ship(dino.record)
				dino.queue_free()
	if p:
		p.queue_free()
	_log("Joueur %d parti" % peer_id)
	if dedicated and multiplayer.is_server():
		save_world()
		await get_tree().create_timer(0.2).timeout   # the player node is gone by then
		_set_world_paused(true)


## Host only. Spawns a tamed dino from its record.
func _spawn_tamed(rec: DinoRecord, pos: Vector2, order: int, hp: float, peer_id: int) -> Dino:
	_dino_counter += 1
	var data := ["D%d" % _dino_counter, String(rec.species_id), pos]
	for t in rec.traits:
		if String(t).begins_with("elite_"):
			data.append("elite:" + String(t).trim_prefix("elite_"))
		elif String(t).begins_with("mini_"):
			data.append("mini:" + String(t).trim_prefix("mini_"))
	var d: Dino = dino_spawner.spawn(data)
	d.become_tamed(peer_id, rec)
	if hp > 0.0:
		d.health.current_health = hp
	d.set_order(order as Dino.Order)
	return d


## Host only. True when the file was written (the caller then says "Partie sauvegardée").
func save_world() -> bool:
	if not multiplayer.is_server():
		return false
	var err := SaveGame.write(world_name, SaveGame.capture(self))
	if err == OK:
		print("[hôte] sauvegarde « %s »" % world_name)
	else:
		_log("Échec de la sauvegarde (%s)" % error_string(err))
	return err == OK


## Host only. Rebuilds the world from the save file. Players are restored when they register.
func load_world() -> bool:
	var data := SaveGame.read(world_name)
	if data.is_empty():
		return false
	_dino_counter = int(data["counters"].get("dino", 0))
	_node_counter = int(data["counters"].get("node", 0))
	_structure_counter = int(data["counters"].get("structure", 0))
	bosses_defeated.assign(data.get("bosses_defeated", []))
	field.level = int(data["field"]["level"])
	field.energy = float(data["field"]["energy"])
	ship_hold.items = data.get("hold", {}).duplicate()
	codex.load_dict(data.get("codex", {}))
	field.installed.clear()
	for m in data.get("modules", []):
		field.installed[String(m)] = true
	if codex.lab_level >= int(Codex.data()["lab"]["boss_level"]):
		field.installed["labo_avance"] = true   # saves from before the module system
	field.level = mini(field.level, field.max_level())
	quests.load_dict(data.get("quests", {}))
	clock.load_dict(data.get("clock", {}))
	if codex.busy() and data.has("saved_unix"):
		# the lab kept working while nobody was here (same cap as the work posts)
		codex.tick(WorkRules.offline_minutes(Time.get_unix_time_from_system() - float(data["saved_unix"]) + offline_skew) * 60.0)
	era_states = data["eras"].duplicate(true)
	var current: String = data["current_era"]
	var state: Dictionary = era_states.get(current, {})
	era_states.erase(current)
	await _load_era(current, state)
	ship_storage.clear()
	for r in data["ship"]:
		ship_storage.append(DinoRecord.from_dict(r))
	# tamed dinos that were in the field: their owners are not connected yet,
	# so they wait in the ship and come out when the owner joins
	for t in data["tamed"]:
		var rec := DinoRecord.from_dict(t["record"])
		rec.stasis = "owner_away"
		rec.health = float(t["hp"])
		ship_storage.append(rec)
	known_players = data["players"]
	return true


## Host only. Loads an era map: from its saved state if we have been there, else a new map.
func _load_era(target: String, state: Dictionary) -> void:
	if state.is_empty():
		var s := world_seed if world_seed != 0 and target == "trias" and era_states.is_empty() else randi() % 1000000 + 1
		build_map(target, s, await _prepare_biomes(target, s, false))
		if not res_field:
			_spawn_resources()
			_spawn_wildlife()
		return
	build_map(target, int(state["seed"]), await _prepare_biomes(target, int(state["seed"]), true))
	waystones_on.assign(state.get("waystones_on", []))
	_apply_waystones()
	exploration.load_save(String(state.get("explored", "")))
	if res_field:
		res_field.load_state(state.get("res_depleted", {}))
	for st in state.get("structures", []):
		var placed := place_structure(st["kind"], SaveGame.a2v(st["pos"]), int(st.get("rot", 0)))
		placed.stock = st.get("stock", {}).duplicate()
		placed.progress = st.get("progress", {}).duplicate()
		placed.energy = float(st.get("energy", 0.0))
	for w in state.get("workers", []):
		var post := post_near(SaveGame.a2v(w["post"]), 2.0)
		if post == null:
			continue
		var rec := DinoRecord.from_dict(w["record"])
		rec.stasis = ""
		var owner := _peer_of(rec.owner_stable_id)
		var dino := _spawn_tamed(rec, post.position + Vector2(randf_range(-14, 14), 18), Dino.Order.WORK, float(w["hp"]), owner)
		dino.work_post = post
	_away_report.clear()
	if state.has("left_at"):
		_apply_absence(Time.get_unix_time_from_system() - float(state["left_at"]))
	for post in posts():
		_sync_post.rpc(post.name, post.stock, workers_of(post).size())
	for n in state.get("nodes", []):
		_node_counter += 1
		var node: ResourceNode = node_spawner.spawn(["N%d" % _node_counter, n["kind"], SaveGame.a2v(n["pos"])])
		node.hits_left = int(n["hits_left"])
		node._respawn_t = float(n["respawn_t"])
		node.depleted = bool(n["depleted"])
	for w in state.get("wild", []):
		var d := spawn_wild(StringName(w["species"]), SaveGame.a2v(w["pos"]), String(w.get("elite", "")))
		d.health.current_health = float(w["hp"])


## Peer of a connected player by stable id, or -1 (owner offline: the dino stays tamed and works).
func _peer_of(sid: String) -> int:
	for p in players_root.get_children():
		if (p as Player).stable_id == sid:
			return (p as Player).peer_id
	return -1


## Eras the group may travel to (unlocked by bosses), in order.
func available_eras() -> Array[String]:
	var idx: Dictionary = GameData.eras_index()
	var out: Array[String] = []
	for e in idx["order"]:
		var need: String = idx["unlock"].get(e, "")
		if need == "" or bosses_defeated.has(need):
			out.append(e)
	return out


## Host only. Starts a jump vote (or jumps right away when playing alone).
func request_jump(target: String, from_peer: int) -> void:
	var cost := float(field.data["jump_cost"])
	if _jumping or not _vote.is_empty():
		notify.rpc_id(from_peer, "Un saut est déjà en préparation", [])
		return
	if target == era_id or not available_eras().has(target):
		notify.rpc_id(from_peer, "Destination indisponible", [])
		return
	if field.energy < cost:
		notify.rpc_id(from_peer, "Énergie insuffisante pour le saut (%d requis)", [cost])
		return
	_vote = {"target": target, "votes": {from_peer: true}, "t_left": float(field.data["vote_seconds"])}
	var name := GameData.era_name(target)
	if players_root.get_child_count() <= 1:
		_resolve_vote()
		return
	notify.rpc("J%d propose de sauter vers le %s : votez !", [from_peer, name])
	_vote_open.rpc(target, name, from_peer, _vote["t_left"])


## Host only.
func cast_vote(peer: int, yes: bool) -> void:
	if _vote.is_empty():
		return
	_vote["votes"][peer] = yes
	if _vote["votes"].size() >= players_root.get_child_count():
		_resolve_vote()


## Majority of the votes cast; on a tie the host decides (design 2026-12-01).
func _resolve_vote() -> void:
	var yes := 0
	var no := 0
	for v in _vote["votes"].values():
		if v:
			yes += 1
		else:
			no += 1
	var passed: bool = yes > no or (yes == no and bool(_vote["votes"].get(1, false)))
	var target: String = _vote["target"]
	_vote = {}
	_vote_closed.rpc()
	if not passed:
		notify.rpc("Saut refusé (%d pour, %d contre)", [yes, no])
		return
	_jumping = true
	var secs := float(field.data["jump_countdown"])
	notify.rpc("Saut vers le %s dans %d secondes : tout le monde à bord !", [GameData.era_name(target), secs])
	get_tree().create_timer(secs).timeout.connect(func(): jump_to(target))


@rpc("authority", "call_local", "reliable")
func _vote_open(target: String, name: String, initiator: int, seconds: float) -> void:
	hud.open_vote(target, name, initiator, seconds)
	var bot := get_tree().get_first_node_in_group("bot")
	if bot and "auto_vote" in bot and bot.auto_vote:
		var me := local_player()
		if me:
			me.request_vote(true)


@rpc("authority", "call_local", "reliable")
func _vote_closed() -> void:
	hud.close_vote()


## Host only. Leaves the current era (saved as it is) and loads the target era.
func jump_to(target: String) -> void:
	field.energy = maxf(0.0, field.energy - float(field.data["jump_cost"]))
	# 1. freeze the era we leave
	era_states[era_id] = SaveGame.capture_era(self)
	# 2. tamed dinos in the field board the ship
	for d in dinos_root.get_children():
		var dino := d as Dino
		if dino.is_tamed() and dino.order != Dino.Order.WORK:
			dino.record.stasis = "jump"
			dino.record.health = dino.health.current_health
			store_in_ship(dino.record)
	# 3. unload the map (spawners remove these nodes on every client too)
	for root in [dinos_root, nodes_root, structures_root, projectiles_root]:
		for n in root.get_children():
			n.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# 4. load the target era
	var state: Dictionary = era_states.get(target, {})
	era_states.erase(target)
	_away_report.clear()   # a brand-new era has no report: do not repeat the one of the era we left
	await _load_era(target, state)
	_receive_map.rpc(era_id, world_seed, BiomeMap.force_classic, BiomeMap.size_override, _map_bytes)
	if hud:
		hud.show_loading("")   # the host's own loading screen (clients close theirs in _receive_map)
	_sync_explored.rpc(exploration.explored)
	if res_field:
		for p in players_root.get_children():
			if (p as Player).peer_id != 1:
				res_field.send_full_state((p as Player).peer_id)
	# 5. everyone lands at the ship; their dinos come out next to them
	var i := 0
	for p in players_root.get_children():
		var pl := p as Player
		pl.position = ship_position() + Vector2(-30 + i * 20, 24)
		i += 1
		for rec in ship_storage.duplicate():
			if rec.stasis == "jump" and rec.owner_stable_id == pl.stable_id:
				ship_storage.erase(rec)
				rec.stasis = ""
				_spawn_tamed(rec, pl.position + Vector2(randf_range(-15, 15), 14), pl.ally_order, rec.health, pl.peer_id)
	for rec in ship_storage:
		if rec.stasis == "jump":
			rec.stasis = "owner_away"
	push_field()
	_jumping = false
	notify.rpc("Arrivée au %s", [biomes.era["name"]])
	for line in _away_report:
		notify.rpc(line, [])
	save_world()


## Resources: random positions, the kind is drawn from the local biome's weights.
func _spawn_resources() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 1
	for i in int(biomes.era["node_count"]):
		var pos := Vector2(rng.randf_range(20, world_size.x - 20), rng.randf_range(20, world_size.y - 20))
		if pos.distance_to(ship_position()) < 30:
			continue
		var weights: Dictionary = biomes.biome(biomes.biome_at(pos))["resources"]
		_node_counter += 1
		node_spawner.spawn(["N%d" % _node_counter, BiomeMap.weighted_pick(weights, rng), pos])


## Wildlife: each creature spawns in a biome that lists its species, outside the safe zone.
func _spawn_wildlife() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 2
	var placed := 0
	var tries := 0
	while placed < int(biomes.era["wild_count"]) and tries < 5000:
		tries += 1
		var pos := Vector2(rng.randf_range(40, world_size.x - 40), rng.randf_range(40, world_size.y - 40))
		if pos.distance_to(ship_position()) < spawn_clear_radius() + 40:
			continue
		var weights := spawn_weights(biomes.biome(biomes.biome_at(pos)).get("species", {}), pos)
		if weights.is_empty():
			continue
		_dino_counter += 1
		placed += 1
		dino_spawner.spawn(["D%d" % _dino_counter, BiomeMap.weighted_pick(weights, rng), pos])


## True if pos is within range of a station of this kind ("" = by hand, always true).
## A recipe with "unlock" is only known once that foe is beaten (e.g. the Coelophysis queen).
func recipe_unlocked(recipe_id: String) -> bool:
	var need := String(GameData.recipes().get(recipe_id, {}).get("unlock", ""))
	return need == "" or bosses_defeated.has(need)


func near_station(pos: Vector2, station: String) -> bool:
	if station == "":
		return true
	for s in structures_root.get_children():
		var st := s as Structure
		if st.kind == station and st.position.distance_to(pos) <= st.station_range():
			return true
	return false


## Around the ship, no resource or wild dino is spawned within this radius (+40 px).
## Fixed, so a bigger force field does not empty the surroundings of the ship.
func spawn_clear_radius() -> float:
	return float(field.data.get("spawn_clear_radius", 160))


## Radius of the ship's build zone (crafting stations and work posts only go there).
func build_radius() -> float:
	return float(field.data.get("build_radius", 600))


## True if pos is in a build zone: near the ship, or near a structure that opens one
## (outposts, whose def carries "build_radius").
func in_build_zone(pos: Vector2) -> bool:
	if pos.distance_to(ship_position()) <= build_radius():
		return true
	for s in structures_root.get_children():
		var st := s as Structure
		var r := float(st.def.get("build_radius", 0))
		if r > 0.0 and st.position.distance_to(pos) <= r:
			return true
	return false


## True if a structure can be placed here (inside the map, not on another object).
## Walls only need their own edge free and no resource right under them.
func can_place_at(pos: Vector2, is_wall: bool = false) -> bool:
	if pos.x < 12 or pos.y < 12 or pos.x > world_size.x - 12 or pos.y > world_size.y - 12:
		return false
	for n in nodes_root.get_children():
		var node := n as ResourceNode
		if not node.depleted and node.position.distance_to(pos) < (node.radius() + 2.0 if is_wall else 16.0):
			return false
	for st in structures_root.get_children():
		var other := st as Structure
		var d := other.position.distance_to(pos)
		if is_wall and other.is_wall():
			if d < 2.0:
				return false
		elif d < (10.0 if is_wall or other.is_wall() else 16.0):
			return false
	return true


## Host only.
func place_structure(kind: String, pos: Vector2, rot: int = 0) -> Structure:
	_structure_counter += 1
	return structure_spawner.spawn(["S%d" % _structure_counter, kind, pos, rot])


## Host only. Removes a structure and returns its item (no loss).
func dismantle(st: Structure) -> String:
	var item: String = st.def.get("item", "")
	st.queue_free()
	return item


## Walls of the current map as a set of grid edges (for Enclosure).
func wall_edges() -> Dictionary:
	var out := {}
	for w in get_tree().get_nodes_in_group("walls"):
		if not w.is_queued_for_deletion():
			out[(w as Structure).edge()] = true
	return out


func is_enclosed(pos: Vector2) -> Dictionary:
	var cells := Vector2i(int(world_size.x / Structure.GRID), int(world_size.y / Structure.GRID))
	return Enclosure.check(wall_edges(), Enclosure.cell_of(pos), cells)


## Host only. Spawns one wild creature.
func spawn_wild(sid: StringName, pos: Vector2, elite := "") -> Dino:
	_dino_counter += 1
	var data := ["D%d" % _dino_counter, String(sid), pos.clamp(Vector2(20, 20), world_size - Vector2(20, 20))]
	if elite != "":
		data.append("elite:" + elite)
	return dino_spawner.spawn(data)


## Host. Ordinary wild spawn that may turn out to be an elite (data/fauna.json, elites).
func spawn_wild_rolled(sid: StringName, pos: Vector2) -> Dino:
	var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
	return spawn_wild(sid, pos, Dino.roll_elite(sp, pos.distance_to(ship_position()), clock.is_night(), randf(), randf()))


var _group_counter := 0


## Host. A wild spawn with its herd or pack around it (data/fauna.json, groups). Returns how many came.
func spawn_wild_group(sid: StringName, pos: Vector2) -> int:
	var lead := spawn_wild_rolled(sid, pos)
	var span := Dino.group_size(String(sid))
	var g: Dictionary = GameData.fauna().get("groups", {})
	if g.get("pack", {}).has(String(sid)) and pos.distance_to(ship_position()) < float(g.get("pack_min_ship_distance", 1500)):
		span = []   # no pack around the ship in the first hours: a lone hunter
	if span.is_empty():
		return 1
	_group_counter += 1
	lead.group_id = _group_counter
	var n := randi_range(int(span[0]), int(span[1]))
	var placed := 1
	for i in n - 1:
		var p := pos + Vector2.from_angle(randf() * TAU) * randf_range(18, 45)
		if biomes and not biomes.walkable_at(p):
			continue
		var d := spawn_wild(sid, p)   # the members are ordinary: only one elite per group at most
		d.group_id = _group_counter
		d._leader = lead
		placed += 1
	return placed


## Structured maps: wildlife lives around the players. Far dinos are removed,
## new ones appear 450 to 900 px away from a player, in a biome that lists them.
func _wildlife_bubble() -> void:
	var per := int(biomes.era.get("wild_per_player", 12))
	var players: Array[Node2D] = []
	for p in players_root.get_children():
		players.append(p as Node2D)
	if players.is_empty():
		return
	for d in dinos_root.get_children():
		var dino := d as Dino
		if dino.is_tamed() or dino.is_boss() or dino.is_queued_for_deletion():
			continue
		if players.all(func(p): return p.position.distance_to(dino.position) > 1600.0):
			dino.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for p in players:
		var near := 0
		for d in dinos_root.get_children():
			if not (d as Dino).is_tamed() and (d as Dino).position.distance_to(p.position) < 1000.0:
				near += 1
		var tries := 0
		while near < per and tries < 60:
			tries += 1
			var pos := p.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(450, 900)
			if pos.x < 40 or pos.y < 40 or pos.x > world_size.x - 40 or pos.y > world_size.y - 40:
				continue
			if not biomes.walkable_at(pos) or pos.distance_to(ship_position()) < spawn_clear_radius() + 40 \
					or not biomes.gen.settlement_at(pos, 9.0 * MapGen.CELL).is_empty():
				continue
			if players.any(func(o): return o.position.distance_to(pos) < 400.0):
				continue
			var weights := spawn_weights(biomes.biome(biomes.biome_at(pos)).get("species", {}), pos)
			if weights.is_empty():
				continue
			near += spawn_wild_group(StringName(BiomeMap.weighted_pick(weights, rng)), pos)
		_spawn_habitat(p, players, rng, "water_species", "water_per_player", SpeciesData.Habitat.WATER)
		_spawn_habitat(p, players, rng, "air_species", "air_per_player", SpeciesData.Habitat.AIR)
		_spawn_habitat(p, players, rng, "ocean_species", "ocean_per_player", SpeciesData.Habitat.OCEAN)
		_spawn_hidden(p, rng)


## Host only. Keeps the wildlife population up: spawns far from every player, outside the safe zone.
func _respawn_wildlife() -> void:
	if res_field:
		_wildlife_bubble()
		return
	var wild := 0
	for d in dinos_root.get_children():
		if not (d as Dino).is_tamed() and not (d as Dino).is_boss():
			wild += 1
	var missing := int(biomes.era["wild_count"]) - wild
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tries := 0
	while missing > 0 and tries < 300:
		tries += 1
		var pos := Vector2(rng.randf_range(40, world_size.x - 40), rng.randf_range(40, world_size.y - 40))
		if pos.distance_to(ship_position()) < spawn_clear_radius() + 40:
			continue
		var near_player := false
		for p in players_root.get_children():
			if (p as Node2D).position.distance_to(pos) < 350.0:
				near_player = true
		var weights := spawn_weights(biomes.biome(biomes.biome_at(pos)).get("species", {}), pos)
		if near_player or weights.is_empty():
			continue
		spawn_wild(StringName(BiomeMap.weighted_pick(weights, rng)), pos)
		missing -= 1


## Host only.
func summon_boss(sid: StringName, pos: Vector2) -> void:
	_dino_counter += 1
	var b: Dino = dino_spawner.spawn(["B%d" % _dino_counter, String(sid), pos.clamp(Vector2(30, 30), world_size - Vector2(30, 30)), "boss"])
	notify.rpc("%s géant surgit !", [b.species.display_name])   # the boss is the giant form of the species


## Host only. Rewards every connected player and records the victory.
@rpc("authority", "reliable")
func _sync_progress(defeated: Array) -> void:
	bosses_defeated.assign(defeated)


func on_boss_defeated(sid: String) -> void:
	if not bosses_defeated.has(sid):
		bosses_defeated.append(sid)
	_sync_progress.rpc(bosses_defeated)
	var reward := "coeur_" + sid
	for p in players_root.get_children():
		(p as Player).give(reward, 1)
	notify.rpc("Boss vaincu ! Le vaisseau capte une énergie nouvelle : une nouvelle ère est accessible depuis la console.", [])
	save_world()


## Middle of the map, or the clearing chosen by the structured map generator.
func ship_position() -> Vector2:
	return biomes.ship_position() if biomes else world_size / 2.0


## Expedition journal (host owns it, every peer gets a copy).
var codex := Codex.new()
## Quests of the three peoples, reputation and hints (host owns them, every peer gets a copy).
var quests := Quests.new()
## Time of day and seasons (host owns it, clients follow between syncs).
var clock := Clock.new()
var _clock_sync_t := 0.0
var _weather_t := 0.0
var time_speed := 1.0          # debug: --time-speed=N


@rpc("authority", "call_local", "unreliable_ordered")
func _sync_clock(t: float, raining: bool) -> void:
	if not multiplayer.is_server():
		clock.t = t
		clock.raining = raining


## Host. Time runs, the weather changes now and then (rain only in a season that has some).
func _tick_clock(delta: float) -> void:
	var was_night := clock.is_night()
	var season_before := clock.season_index()
	clock.t += delta * time_speed
	_weather_t -= delta * time_speed
	var chance := float(clock.season()["rain_chance"])
	if chance <= 0.0:
		clock.raining = false
	elif _weather_t <= 0.0:
		var span: Array = Clock.data()["weather_change_seconds"]
		_weather_t = randf_range(float(span[0]), float(span[1]))
		clock.raining = randf() < chance
	if clock.season_index() != season_before:
		notify.rpc("Le temps tourne : %s", [clock.season()["name"].to_lower()])
	if clock.is_night() != was_night:
		notify.rpc("La nuit tombe : les prédateurs sortent" if clock.is_night() else "Le jour se lève", [])
	_clock_sync_t -= delta
	if _clock_sync_t <= 0.0:
		_clock_sync_t = 2.0
		_sync_clock.rpc(clock.t, clock.raining)


## Debug (--zoo): one of every species of the era around the first player, swimmers in nearby water.
func _spawn_zoo() -> void:
	var me := local_player()
	if me == null:
		return
	var land: Array[String] = []
	var water: Array[String] = []
	var sea: Array[String] = []
	for sid in era_species():
		if sid == era_boss():
			continue
		var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
		if sp.habitat == SpeciesData.Habitat.OCEAN:
			sea.append(sid)
		else:
			(water if sp.habitat == SpeciesData.Habitat.WATER else land).append(sid)
	var k := 0
	for i in land.size():
		var pos := me.position + Vector2((k % 8) * 64 - 224, (k / 8) * 56 - 150)
		while not biomes.walkable_at(pos) and k < 200:
			k += 1
			pos = me.position + Vector2((k % 12) * 64 - 352, (k / 12) * 56 - 150)
		k += 1
		var d := spawn_wild(StringName(land[i]), pos)
		d.species.aggressive = false
	var spots: Array[Vector2] = []
	for y in range(-12, 13):
		for x in range(-16, 17):
			var pos := me.position + Vector2(x, y) * 32.0
			if biomes.is_water(pos):
				spots.append(pos)
	for i in water.size():
		if not spots.is_empty():
			spawn_wild(StringName(water[i]), spots[(i * 7) % spots.size()])
	var sea_spots: Array[Vector2] = []
	for y in range(-14, 15):
		for x in range(-22, 23):
			var pos := me.position + Vector2(x, y) * 32.0
			if biomes.is_ocean(pos):
				sea_spots.append(pos)
	for i in sea.size():
		if not sea_spots.is_empty():
			spawn_wild(StringName(sea[i]), sea_spots[(i * 37) % sea_spots.size()])


## Host. Swimmers in the rivers and ponds near a player, fliers in the sky around them.
func _spawn_habitat(p: Node2D, players: Array[Node2D], rng: RandomNumberGenerator, list_key: String, per_key: String, habitat: int) -> void:
	var weights := spawn_weights(biomes.era.get(list_key, {}))
	if weights.is_empty():
		return
	var want := int(biomes.era.get(per_key, 0))
	var near := 0
	for d in dinos_root.get_children():
		var dino := d as Dino
		if not dino.is_tamed() and dino.species.habitat == habitat and dino.position.distance_to(p.position) < 1000.0:
			near += 1
	for tries in 40:
		if near >= want:
			return
		var pos := p.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(350, 850)
		if pos.x < 40 or pos.y < 40 or pos.x > world_size.x - 40 or pos.y > world_size.y - 40:
			continue
		if habitat == SpeciesData.Habitat.WATER and not biomes.is_water(pos):
			continue
		if habitat == SpeciesData.Habitat.OCEAN and not biomes.is_ocean(pos):
			continue
		if players.any(func(o): return o.position.distance_to(pos) < 300.0):
			continue
		spawn_wild(StringName(BiomeMap.weighted_pick(weights, rng)), pos)
		near += 1


## Is the time / weather right for this hidden species to show up?
func hidden_time_ok(rule: String) -> bool:
	match rule:
		"aube":
			return clock.phase() == "aube"
		"pluie":
			return clock.raining
		"nuit":
			return clock.is_night()
	return true   # "plateau", "riviere": any time


## Is this spot a place where the hidden species of this rule lives?
func hidden_place_ok(rule: String, pos: Vector2) -> bool:
	var g: MapGen = biomes.gen
	if g == null:
		return false
	var c := Vector2i(pos) / MapGen.CELL
	if not g.inside(c):
		return false
	var i := g.idx(c)
	match rule:
		"aube", "riviere":
			return g.river[i] == 1   # river or pond, not the sea
		"pluie":
			return g.biome[i] == MapGen.BANKS and g.walkable(c) and g.river[i] == 0
		"nuit":
			return g.dense[i] == 1 and g.walkable(c)
		"plateau":
			for st in g.settlements:
				if st["people"] == "resonants" and Vector2(st["cell"] - c).length() < 40.0:
					return g.level[i] == 2 and g.walkable(c) and g.village[i] == 0
			return false
	return false


## Host. Now and then, when its time and place are right near a player, a hidden species shows up
## (one at a time). It slips away again when its time is over and nobody is close.
func _spawn_hidden(p: Node2D, rng: RandomNumberGenerator) -> void:
	var rules: Dictionary = biomes.era.get("hidden", {})
	for sid in rules:
		var rule: String = rules[sid]["rule"]
		var alive: Dino = null
		for d in dinos_root.get_children():
			if String((d as Dino).species_id) == sid and not (d as Dino).is_tamed():
				alive = d
		if alive:
			if not hidden_time_ok(rule) and players_root.get_children().all(func(o): return (o as Node2D).position.distance_to(alive.position) > 300.0):
				alive.queue_free()
			continue
		if not hidden_time_ok(rule) or rng.randf() > float(rules[sid]["chance"]):
			continue
		for tries in 30:
			var pos := p.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(250, 700)
			if hidden_place_ok(rule, pos):
				spawn_wild(StringName(sid), pos)
				break


## Spawn weights of a biome adjusted to the time: carnivores come out at night, herbivores rest,
## and species only active by day or by night (SpeciesData.activity) appear at their time.
## Spawn weights for a biome list. With a position, big predators get rarer near the ship
## ("apex_near_ship" in the era file): none closer than radius_min, full weight from radius_full.
func spawn_weights(base: Dictionary, pos := Vector2.INF) -> Dictionary:
	var out := {}
	var apex_k := 1.0
	var apex: Dictionary = biomes.era.get("apex_near_ship", {}) if biomes else {}
	if pos != Vector2.INF and not apex.is_empty():
		var d := pos.distance_to(ship_position())
		apex_k = clampf((d - float(apex["radius_min"])) / (float(apex["radius_full"]) - float(apex["radius_min"])), 0.0, 1.0)
	var night := clock.is_night()
	var nd: Dictionary = Clock.data()["night"]
	for sid in base:
		var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
		if sp == null:
			continue
		if (sp.activity == SpeciesData.Activity.DAY and night) or (sp.activity == SpeciesData.Activity.NIGHT and not night):
			continue
		var w := float(base[sid])
		if night:
			w *= float(nd["carnivore_weight_mult"]) if sp.aggressive else float(nd["herbivore_weight_mult"])
		if sp.is_apex():
			w *= apex_k
		if sp.aggressive and pos != Vector2.INF and pos.distance_to(ship_position()) < field.max_radius() + 40:
			w = 0.0   # no carnivore born inside the force field's widest reach
		if w > 0.0:
			out[sid] = w
	return out


@rpc("authority", "call_local", "reliable")
func _sync_quests(d: Dictionary) -> void:
	if not multiplayer.is_server():
		quests.load_dict(d)


func _push_quests() -> void:
	_sync_quests.rpc(quests.to_dict())


## Fixed spot of a villager (where the host checks that a player is talking to them), or INF.
func villager_home(people: String, giver: String) -> Vector2:
	if _villages:
		for n in _villages.get_children():
			if n is Villager and (n as Villager).people == people and (n as Villager).info["name"] == giver:
				return (n as Villager).home
	return Vector2.INF


## Host. "accept" or "turn_in" a quest, asked by a player standing by its villager.
func quest_request(pl: Player, action: String, qid: String) -> void:
	var q := Quests.def(qid)
	if q.is_empty():
		return
	var home := villager_home(q["people"], q["giver"])
	if home == Vector2.INF or pl.position.distance_to(home) > 80.0:
		notify.rpc_id(pl.peer_id, "Il faut être auprès de %s", [q["giver"]])
		return
	if action == "accept":
		if quests.accept(qid):
			notify.rpc("Quête acceptée : %s", [q["title"]])
			_push_quests()
	elif action == "turn_in":
		if not quests.met(qid, pl.inventory.to_dict(), codex):
			notify.rpc_id(pl.peer_id, "L'objectif n'est pas encore atteint", [])
			return
		var had_hints := quests.hints.size()
		var r := quests.turn_in(qid)
		for id in r["take"]:
			pl.inventory.remove(id, int(r["take"][id]))
		for id in r["give"]:
			pl.inventory.add(id, int(r["give"][id]))
		pl._push_inventory()
		notify.rpc("Quête terminée : %s (réputation %s : %d)", [q["title"], peoples()[q["people"]]["name"], quests.rep(q["people"])])
		if quests.hints.size() > had_hints:
			notify.rpc("Journal : nouvel indice sur une espèce cachée", [])
		_push_quests()


## Host. A wild dino was killed by the group: hunting quests count it.
func quest_kill(sid: String) -> void:
	var before := quests.to_dict().hash()
	quests.on_kill(sid)
	if quests.to_dict().hash() != before:
		_push_quests()
var _watch := {}           # "peer:species" -> seconds spent observing (host)
var _watch_t := 0.0


## Species that live in the current era (wild ones from the biomes, then the era's boss).
func era_species() -> Array[String]:
	var out: Array[String] = []
	if biomes == null:
		return out
	for b in biomes.era["biomes"].values():
		for sid in b.get("species", {}):
			if not out.has(sid):
				out.append(sid)
	for key in ["water_species", "ocean_species", "air_species", "hidden"]:
		for sid in biomes.era.get(key, {}):
			if not out.has(sid):
				out.append(sid)
	var boss := era_boss()
	if boss != "" and not out.has(boss):
		out.append(boss)
	# journal order: the atlas numbering
	out.sort_custom(func(a, b): return _atlas_no(a) < _atlas_no(b))
	return out


static func _atlas_no(sid: String) -> int:
	var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
	return sp.atlas_no if sp and sp.atlas_no > 0 else 999


## Boss guarding the current era ("" if none): the species that unlocks the next era.
func era_boss() -> String:
	var idx: Dictionary = GameData.eras_index()
	var order: Array = idx["order"]
	var i := order.find(era_id)
	if i < 0 or i + 1 >= order.size():
		return ""
	return String(idx["unlock"].get(order[i + 1], ""))


static func is_boss_species(sid: String) -> bool:
	return GameData.eras_index()["unlock"].values().has(sid)


## Plants of the current era that have a journal entry.
func era_flora() -> Array[String]:
	var out: Array[String] = []
	if biomes == null:
		return out
	for b in biomes.era["biomes"].values():
		for kind in b.get("resources", {}):
			if Codex.is_flora(kind) and not out.has(kind):
				out.append(kind)
	return out


@rpc("authority", "call_local", "reliable")
func _sync_codex(d: Dictionary) -> void:
	if not multiplayer.is_server():
		codex.load_dict(d)


func _push_codex() -> void:
	_sync_codex.rpc(codex.to_dict())


## Host. Players near a wild species for a few seconds note it in the journal.
func _tick_observation(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	var step := 0.5 - _watch_t
	_watch_t = 0.5
	var rng := float(Codex.data()["observe_range"])
	var need := float(Codex.data()["observe_seconds"])
	var seen := {}
	for p in players_root.get_children():
		var pl := p as Player
		for d in dinos_root.get_children():
			var dino := d as Dino
			if dino.is_tamed() or dino.is_queued_for_deletion():
				continue
			var sid := String(dino.species_id)
			if codex.level(sid) >= Codex.OBSERVED or dino.position.distance_to(pl.position) > rng:
				continue
			var key := "%d:%s" % [pl.peer_id, sid]
			seen[key] = true
			_watch[key] = float(_watch.get(key, 0.0)) + step
			if _watch[key] >= need and codex.observe(sid):
				notify.rpc("Journal : %s observé", [dino.species.display_name])
				_push_codex()
	for k in _watch.keys():
		if not seen.has(k):
			_watch.erase(k)


## Host. Called when a species gets tamed: its entry is complete.
func codex_tamed(sid: String) -> void:
	codex.observe(sid)
	if codex.complete(sid):
		notify.rpc("Journal : fiche complète (apprivoisement)", [])
		_push_codex()


## Host. A plant harvested for the first time is documented.
func codex_harvested(kind: String) -> void:
	if Codex.is_flora(kind) and codex.complete(Codex.flora_id(kind)):
		notify.rpc("Journal : %s documenté", [Codex.data()["flora"][kind]])
		_push_codex()


## Host. Sample dropped by a wild dino killed by `peer` (only while its entry is not complete).
func codex_sample_drop(sid: String, killer: Player) -> void:
	if killer == null or codex.level(sid) >= Codex.COMPLETE:
		return
	codex.observe(sid)
	killer.give(Codex.sample_of(sid), 1)
	_push_codex()


## Host. Lab request from a player at the ship: "analyse" a sample, or "install" the lab module.
func lab_request(pl: Player, action: String, item_id: String) -> void:
	if not near_ship(pl.position):
		notify.rpc_id(pl.peer_id, "Le labo est dans le vaisseau", [])
		return
	if action == "install":
		install_module(pl, "labo_avance")
		return
	if action == "module":
		install_module(pl, item_id)
		return
	if action != "analyse" or pl.inventory.count(item_id) <= 0:
		return
	var boss := is_boss_species(Codex.species_of_sample(item_id))
	var why := codex.refusal(item_id, boss, field.energy)
	if why != "":
		notify.rpc_id(pl.peer_id, why, [])
		return
	pl.inventory.remove(item_id)
	pl._push_inventory()
	field.energy = maxf(0.0, field.energy - codex.start(item_id, boss))
	push_field()
	notify.rpc("Labo : analyse lancée (%s)", [GameData.item_name(StringName(item_id))])
	_push_codex()


func _tick_lab(delta: float) -> void:
	var done := codex.tick(delta)
	if done != "":
		var sp: SpeciesData = load("res://data/species/%s.tres" % done)
		notify.rpc("Labo : analyse terminée, fiche complète (%s)", [sp.display_name if sp else done])
		_push_codex()


## Host. Installs a ship module from the player's inventory (once; it travels with the ship).
func install_module(pl: Player, id: String) -> void:
	if not near_ship(pl.position):
		notify.rpc_id(pl.peer_id, "Les modules s'installent à la console du vaisseau", [])
		return
	var why := field.module_refusal(id)
	var item := String(field.module_def(id).get("item", ""))
	if why == "" and pl.inventory.count(item) <= 0:
		why = Lang.t("Il te faut : ") + GameData.item_name(StringName(item))
	if why != "":
		notify.rpc_id(pl.peer_id, why, [])
		return
	pl.inventory.remove(item)
	pl._push_inventory()
	field.installed[id] = true
	_apply_modules()
	notify.rpc("Module installé : %s", [field.module_def(id)["name"]])
	push_modules()
	push_field()


## Effects of the installed modules that live outside the field (the lab level).
func _apply_modules() -> void:
	if field.installed.has("labo_avance"):
		codex.lab_level = maxi(codex.lab_level, int(field.module_def("labo_avance")["effect"].get("lab_level", 2)))
		_push_codex()


## Host only. Sends the installed modules to every peer.
func push_modules() -> void:
	_sync_modules.rpc(field.installed.keys())


@rpc("authority", "call_local", "reliable")
func _sync_modules(ids: Array) -> void:
	if multiplayer.is_server():
		return
	field.installed.clear()
	for m in ids:
		field.installed[String(m)] = true


## Ship force field (host simulates, clients get level/energy). Replaces the fixed safe zone.
var field := ForceField.new()
var _field_sync_t := 0.0
var ship_marker: ShipMarker


## Inside the active force field? (false when the field is down)
# --- Outposts -------------------------------------------------------------------------------
## Placed beacons far from the ship: a 300 px build zone, a small field with its own charcoal reserve,
## a chest, and a passage stone. Tuning in data/ship.json, "outpost".

func outposts() -> Array:
	return structures_root.get_children().filter(func(s): return (s as Structure).is_outpost() and not s.is_queued_for_deletion())


func outpost_near(pos: Vector2, dist := 34.0) -> Structure:
	for o in outposts():
		if (o as Structure).position.distance_to(pos) <= dist:
			return o
	return null


func outpost_by_name(n: String) -> Structure:
	var st := structures_root.get_node_or_null(n) as Structure
	return st if st and st.is_outpost() else null


## Why an outpost cannot go here ("" = it can): far from the ship and from the others, a few per era.
func outpost_refusal(pos: Vector2) -> String:
	var cfg := Structure.ocfg()
	var min_d := float(cfg.get("min_distance", 2500))
	if outposts().size() >= int(cfg.get("max_per_era", 2)):
		return Lang.t("Déjà %d avant-postes sur cette carte : démonte-en un d'abord") % int(cfg.get("max_per_era", 2))
	if pos.distance_to(ship_position()) < min_d:
		return Lang.t("Trop près du vaisseau : un avant-poste se pose à plus de %d px") % int(min_d)
	for o in outposts():
		if (o as Structure).position.distance_to(pos) < min_d:
			return "Trop près d'un autre avant-poste"
	return ""


## Host. Outpost fields: active with a player in their zone, standby with only working dinos, rest otherwise.
func _tick_outposts(delta: float) -> void:
	var cfg := Structure.ocfg()
	var drain := float(cfg.get("per_minute", 1)) / 60.0
	for o in outposts():
		var st := o as Structure
		var r := float(st.def.get("build_radius", 300))
		var m := ForceField.REST
		for p in players_root.get_children():
			if (p as Node2D).position.distance_to(st.position) <= r:
				m = ForceField.ACTIVE
				break
		if m == ForceField.REST:
			for s2 in structures_root.get_children():
				if (s2 as Structure).is_post() and (s2 as Structure).workers > 0 and (s2 as Node2D).position.distance_to(st.position) <= r:
					m = ForceField.STANDBY
					break
		st.field_mode = m
		if m != ForceField.REST and st.energy > 0.0:
			st.energy = maxf(0.0, st.energy - drain * delta)
			if st.energy <= 0.0:
				notify.rpc("Le champ de l'avant-poste s'est éteint : plus de charbon", [])


## Host only. Energy and mode of every outpost, to every peer.
func push_outposts() -> void:
	var out := []
	for o in outposts():
		out.append([String(o.name), (o as Structure).energy, (o as Structure).field_mode, (o as Structure).stock])
	if not out.is_empty():
		_sync_outposts.rpc(out)


@rpc("authority", "call_local", "unreliable")
func _sync_outposts(list: Array) -> void:
	for e in list:
		var st := outpost_by_name(String(e[0]))
		if st:
			if not multiplayer.is_server():
				st.energy = float(e[1])
				st.field_mode = int(e[2])
				st.stock = (e[3] as Dictionary).duplicate()
			st.queue_redraw()


## Host. A player at an outpost: fuel its field, fill or empty its chest.
func outpost_request(pl: Player, action: String, item_id: String) -> void:
	var st := outpost_near(pl.position, 60.0)
	if st == null:
		notify.rpc_id(pl.peer_id, "Il faut être près d'un avant-poste", [])
		return
	match action:
		"fuel":
			var cfg := Structure.ocfg()
			var per := float(field.data["energy_per_fuel"].get("charbon", 10))
			var room := int(floor((float(cfg.get("max_energy", 50)) - st.energy) / per))
			var used := mini(pl.inventory.count("charbon"), room)
			if used <= 0:
				notify.rpc_id(pl.peer_id, "Réserve pleine" if room <= 0 else "Pas de charbon sur toi", [])
				return
			pl.inventory.remove("charbon", used)
			st.energy += used * per
			notify.rpc_id(pl.peer_id, "Avant-poste : +%d d'énergie (%d charbon)", [int(used * per), used])
		"store":
			var chest := Inventory.new()
			chest.items = st.stock
			if pl.move_resources_to(chest) == 0:
				notify.rpc_id(pl.peer_id, "Aucune ressource à déposer", [])
			st.stock = chest.items
		"take":
			var n := int(st.stock.get(item_id, 0))
			if n > 0:
				st.stock.erase(item_id)
				pl.inventory.add(item_id, n)
	pl._push_inventory()
	push_outposts()


## Centre of the field that protects pos (an outpost's, or the ship's).
func safe_centre(pos: Vector2) -> Vector2:
	for o in outposts():
		var st := o as Structure
		if st.field_up() and pos.distance_to(st.position) < st.field_radius() + 12.0:
			return st.position
	return ship_position()


## Healing speed of allies in the field: doubled by the infirmary module.
func ally_heal_factor() -> float:
	var best := 1.0
	for m in field.installed:
		best = maxf(best, float(field.module_def(m).get("effect", {}).get("ally_heal_factor", 1)))
	return best


func in_safe_zone(pos: Vector2) -> bool:
	if pos.distance_to(ship_position()) < field.radius():
		return true
	for o in outposts():
		if (o as Structure).field_up() and pos.distance_to((o as Structure).position) < (o as Structure).field_radius():
			return true
	return false


func near_ship(pos: Vector2) -> bool:
	return pos.distance_to(ship_position()) <= float(field.data["console_range"])


## Host only. A carnivore was pushed back by the field (the outpost's one if it stands in it).
func field_repelled(attack_damage: float, at := Vector2.INF) -> void:
	if at != Vector2.INF:
		for o in outposts():
			var st := o as Structure
			if st.field_up() and at.distance_to(st.position) < st.field_radius() + 12.0:
				st.energy = maxf(0.0, st.energy - attack_damage * float(field.data["repel_cost_per_damage"]))
				return
	if field.repel(attack_damage):
		_field_down()


func _field_down() -> void:
	notify.rpc("Le champ de force s'est éteint : plus d'énergie !", [])
	push_field()


func push_hold() -> void:
	_sync_hold.rpc(ship_hold.to_dict())


@rpc("authority", "call_local", "reliable")
func _sync_hold(d: Dictionary) -> void:
	if not multiplayer.is_server():
		ship_hold.items = d.duplicate()


## Host only. Sends the field state to every peer.
func push_field() -> void:
	_sync_field.rpc(field.level, field.energy, field.mode)


@rpc("authority", "call_local", "unreliable")
func _sync_field(level: int, energy: float, mode: int = ForceField.ACTIVE) -> void:
	field.level = level
	field.energy = energy
	field.mode = mode
	if ship_marker:
		ship_marker.radius = field.radius()
		ship_marker.queue_redraw()


func _physics_process(delta: float) -> void:
	if not _online() or not multiplayer.is_server() or biomes == null:
		return
	if field.tick(delta):
		_field_down()
	_tick_clock(delta)
	_tick_work(delta)
	_tick_observation(delta)
	_tick_lab(delta)
	_tick_waystones(delta)
	_tick_exploration(delta)
	_tick_outposts(delta)
	_tick_ko(delta)
	_tick_lairs(delta)
	if not _vote.is_empty():
		_vote["t_left"] -= delta
		if _vote["t_left"] <= 0.0:
			_resolve_vote()
	_field_sync_t -= delta
	if _field_sync_t <= 0.0:
		_field_sync_t = 0.5
		_update_field_mode()
		push_field()
		push_outposts()


## Host only. Active while a player is in the ship's build zone, standby while only working
## dinos are there, rest otherwise (no drain, no protection).
func _update_field_mode() -> void:
	var m := ForceField.REST
	for p in players_root.get_children():
		if (p as Node2D).position.distance_to(ship_position()) <= build_radius():
			m = ForceField.ACTIVE
			break
	if m == ForceField.REST:
		for s in structures_root.get_children():
			var st := s as Structure
			if st.is_post() and st.workers > 0 and st.position.distance_to(ship_position()) <= build_radius():
				m = ForceField.STANDBY
				break
	if m != field.mode:
		field.mode = m
		_log("Champ de force : %s" % field.mode_name())


func store_in_ship(rec: DinoRecord) -> void:
	if rec:
		ship_storage.append(rec)


## Seconds a knocked-out ally rests in the ship, shortened by the infirmary (ko_recovery_factor).
func ko_recovery_time() -> float:
	var best := 1.0
	for m in field.installed:
		best = maxf(best, float(field.module_def(m).get("effect", {}).get("ko_recovery_factor", 1)))
	return float(GameData.fauna().get("allies", {}).get("ko_recovery_s", 300)) / best


## Host only. A tamed dino was knocked out: it goes back to the ship and rests.
func knocked_out_ally(d: Dino) -> void:
	var rec := d.record
	rec.stasis = "ko"
	rec.health = -1.0
	rec.ko_left = ko_recovery_time()
	store_in_ship(rec)
	notify.rpc("%s est K.O. : retour au vaisseau, sur pied dans %d min %02d s", [d.species.display_name, int(rec.ko_left) / 60, int(rec.ko_left) % 60])


## Mini-boss lairs (#223): kind -> world position, found once per map from the seed (no save needed).
var _lairs := {}
var _lairs_t := 0.0
var _lairs_announced := {}


## Lair of each mini-boss of data/fauna.json. A cell of the right kind past min_ship_distance
## (halved again and again on small maps that have none that far).
func lairs() -> Dictionary:
	if not _lairs.is_empty() or biomes == null or biomes.gen == null:
		return _lairs
	var g: MapGen = biomes.gen
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 77
	for kind in MiniBoss.defs():
		var def = MiniBoss.defs()[kind]
		if not def is Dictionary:
			continue
		var min_d := float(def.get("min_ship_distance", 3000))
		var found := Vector2.INF
		while found == Vector2.INF and min_d > 200.0:
			for i in 4000:
				var c := Vector2i(rng.randi_range(MapGen.EDGE_CELLS + 2, g.cells.x - MapGen.EDGE_CELLS - 3), rng.randi_range(MapGen.EDGE_CELLS + 2, g.cells.y - MapGen.EDGE_CELLS - 3))
				var pos := g.world_of(c)
				if pos.distance_to(ship_position()) < min_d or not lair_cell_ok(String(def.get("lair", "")), c):
					continue
				if not g.settlement_at(pos, 20.0 * MapGen.CELL).is_empty() or _lairs.values().any(func(o): return o.distance_to(pos) < 1500.0):
					continue
				found = pos
				break
			min_d *= 0.5
		if found != Vector2.INF:
			_lairs[kind] = found
	return _lairs


## Is this cell a lair of that kind? arid plain, river bank (water within 4 cells), dense forest.
func lair_cell_ok(lair: String, c: Vector2i) -> bool:
	var g: MapGen = biomes.gen
	var i := g.idx(c)
	if not g.walkable(c) or g.village[i] == 1 or g.river[i] != 0:
		return false
	match lair:
		"arid":
			return g.biome[i] == MapGen.ARID
		"dense":
			return g.dense[i] == 1
		"ford":
			if g.biome[i] != MapGen.BANKS:
				return false
			for y in range(-4, 5):
				for x in range(-4, 5):
					var n := c + Vector2i(x, y)
					if g.inside(n) and g.river[g.idx(n)] >= 1 and g.river[g.idx(n)] <= 3:
						return true   # river water, ford or bridge: somewhere to dive
			return false
	return false


## The mini-boss of a lair, if it is out.
func miniboss_alive(kind: String) -> MiniBoss:
	for d in get_tree().get_nodes_in_group("minibosses"):
		var m := d as MiniBoss
		if m.kind == kind and not m.is_tamed() and not m.is_queued_for_deletion():
			return m
	return null


## Host. A mini-boss shows up in its lair when a player comes near, until it is beaten (or tamed).
func _tick_lairs(delta: float) -> void:
	_lairs_t -= delta
	if _lairs_t > 0.0 or not res_field:
		return
	_lairs_t = 2.0
	var range_px := float(GameData.fauna().get("minibosses", {}).get("appear_range", 900))
	var l := lairs()
	for kind in l:
		var def: Dictionary = MiniBoss.defs()[kind]
		if bosses_defeated.has(String(def["id"])) or miniboss_alive(kind):
			continue
		var near := players_root.get_children().filter(func(p): return (p as Node2D).position.distance_to(l[kind]) < range_px)
		if near.is_empty():
			continue
		spawn_miniboss(kind)
		for p in near:
			if not _lairs_announced.has(kind):
				notify.rpc_id((p as Player).peer_id, "Un repaire : %s rôde ici", [def["name"]])
		_lairs_announced[kind] = true


## Host. Spawns a mini-boss in its lair, with its pack or herd.
func spawn_miniboss(kind: String) -> MiniBoss:
	var def: Dictionary = MiniBoss.defs()[kind]
	var pos: Vector2 = lairs().get(kind, ship_position() + Vector2(400, 0))
	_dino_counter += 1
	var m: MiniBoss = dino_spawner.spawn(["M%d" % _dino_counter, String(def["species"]), pos, "mini:" + kind])
	_group_counter += 1
	m.group_id = _group_counter
	for i in int(def.get("pack", def.get("herd", 0))):
		var d := spawn_wild(StringName(def["species"]), pos + Vector2.from_angle(randf() * TAU) * randf_range(30, 60))
		d.group_id = m.group_id
		d._leader = m
	return m


## Host. A mini-boss was beaten (killed) or tamed: rewards for every connected player, never comes back.
func on_miniboss_done(kind: String, killed: bool) -> void:
	var def: Dictionary = MiniBoss.defs().get(kind, {})
	var id := String(def.get("id", kind))
	if not bosses_defeated.has(id):
		bosses_defeated.append(id)
	_sync_progress.rpc(bosses_defeated)
	var rewards: Dictionary = def.get("rewards", {})
	var got: Array[String] = []
	for item in rewards:
		got.append("%d %s" % [int(rewards[item]), GameData.item_name(StringName(item))])
	for p in players_root.get_children():
		for item in rewards:
			(p as Player).give(item, int(rewards[item]))
	var what := "vaincu" if killed else "apprivoisé"
	var text := Lang.t("%s %s ! Chacun reçoit : %s") % [def.get("name", kind), what, ", ".join(got)]
	if def.has("unlock_text"):
		text += Lang.t(". Nouvelle %s") % def["unlock_text"]
	notify.rpc(text, [])
	save_world()


## Host only. Knocked-out allies recover in the ship, then wait beside it (owner online)
## or stay in the ship until their owner comes back.
func _tick_ko(delta: float) -> void:
	for rec in ship_storage.duplicate():
		if rec.stasis != "ko":
			continue
		rec.ko_left -= delta
		if rec.ko_left > 0.0:
			continue
		rec.ko_left = 0.0
		var peer := _peer_of(rec.owner_stable_id)
		if peer <= 0:
			rec.stasis = "owner_away"   # comes out when its owner joins
			continue
		ship_storage.erase(rec)
		rec.stasis = ""
		var pos := ship_position() + Vector2(randf_range(-30, 30), randf_range(30, 50))
		_spawn_tamed(rec, pos, Dino.Order.STAY, -1.0, peer)
		var sp: SpeciesData = load("res://data/species/%s.tres" % rec.species_id)
		notify.rpc_id(peer, "%s est remis sur pied : il t'attend au vaisseau", [sp.display_name])


@rpc("authority", "call_local", "reliable")
func notify(text: String, args: Array = []) -> void:
	_log(Lang.fmt(text, args))   # translated here, in this player's language


func _online() -> bool:
	return multiplayer.has_multiplayer_peer() and \
		multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _log(text: String) -> void:
	print("[%s] %s" % ["hôte" if _online() and multiplayer.is_server() else "client", text])
	if hud:
		hud.message(text)


func local_player() -> Player:
	if not _online():
		return null
	return players_root.get_node_or_null("P%d" % multiplayer.get_unique_id())


func _unhandled_input(event: InputEvent) -> void:
	if not hud.visible:
		return
	var me := local_player()
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if hud.any_panel_open() and not event.is_action_pressed("ui_pause"):
			# gamepad in a window: B (or the button that opened it) closes it, the rest is navigation
			if event.is_action_pressed("pad_back") or _reopens(event):
				hud.close_panels()
				get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_actions") and me:
			hud.open_actions()
			return
	if event.is_action_pressed("save") and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		if save_world():
			_log("Partie sauvegardée")
	elif event.is_action_pressed("ui_craft") and me:
		hud.toggle_craft(me.inv_view)
	elif event.is_action_pressed("ui_inventory") and me:
		hud.toggle_inventory(me.inv_view)
	elif event.is_action_pressed("ui_codex") and me:
		hud.toggle_codex()
	elif event.is_action_pressed("ui_map") and me:
		if map_mode == "off":
			_log("La carte est désactivée sur ce serveur")
		else:
			hud.toggle_map(self)
	elif event.is_action_pressed("ui_pause"):
		if hud.any_panel_open() and not hud.pause_panel.visible:
			hud.close_panels()
		else:
			hud.toggle_pause(multiplayer.has_multiplayer_peer() and multiplayer.is_server())


## The gamepad button that opened the window on screen closes it again (map, actions). Not the
## D-pad of the other windows: there it moves between buttons.
func _reopens(event: InputEvent) -> bool:
	return (event.is_action_pressed("ui_map") and hud.map_view.visible) \
		or (event.is_action_pressed("ui_actions") and hud.actions_panel.visible)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		save_world()


func _process(delta: float) -> void:
	if _online() and not multiplayer.is_server():
		clock.t += delta * time_speed   # follow the host's clock between syncs
	var me := local_player()
	if me:
		camera.position = me.position
		hud.refresh(me, self)
		if ship_marker:
			var show_zone := _carries_zoned(me)
			if show_zone != ship_marker.show_build:
				ship_marker.show_build = show_zone
				ship_marker.queue_redraw()


## True if the player carries a station that only goes in a build zone (the zone is then drawn).
func _carries_zoned(me: Player) -> bool:
	for id in me.inv_view:
		var kind: String = GameData.items().get(id, {}).get("placeable", "")
		if kind != "" and int(me.inv_view[id]) > 0 and bool(GameData.structures().get(kind, {}).get("zoned", false)):
			return true
	return false


func _quit_with_report() -> void:
	if _online() and multiplayer.is_server():
		save_world()
	var wild := 0
	var tamed := 0
	for d in dinos_root.get_children():
		if (d as Dino).is_tamed():
			tamed += 1
		else:
			wild += 1
	var me := local_player()
	var items := 0
	if me:
		for id in me.inv_view:
			items += int(me.inv_view[id])
	var fb := get_tree().get_first_node_in_group("bot")
	if fb and "log_lines" in fb:
		var tag: String = fb.report_tag + " " if "report_tag" in fb else "ZONE " if "_zone_run" in fb else "TRAVEL " if "_travel_run" in fb else "FAUNA " if "_fauna" in fb else "CLOCK " if "_clock_run" in fb else "QUEST " if "_quest_run" in fb else "CODEX " if "_codex_run" in fb else "BRIDGE " if "_bridge" in fb else "WORK " if "_post" in fb else "HOME " if "_e0" in fb else "STRUCT " if "_uid" in fb else ("WALL " if fb.has_method("_log") else ("FIELD " if fb.has_method("_mark") else "JUMP "))
		print(tag, " ".join(fb.log_lines))
	var wb := get_tree().get_first_node_in_group("bot")
	if wb and "arrows_fired" in wb:
		print("WEAPONS arrows_fired=%d club_kills=%d phase=%d" % [wb.arrows_fired, wb.club_kills, wb.phase])
	print("ERA current=%s saved_eras=%s structures=%d species=%s" % [era_id, ",".join(era_states.keys()), structures_root.get_child_count(),
		",".join(dinos_root.get_children().map(func(d): return String(d.species_id)).reduce(func(acc, x): return acc if acc.has(x) else acc + [x], []))])
	print("BOSSES defeated=%s alive=%d charge_hits=%d bite_hits=%d" % [",".join(bosses_defeated), get_tree().get_nodes_in_group("bosses").size(), Boss.hits_landed["charge"], Boss.hits_landed["bite"]])
	print("REPORT role=%s players=%d wild=%d tamed=%d ship=%d ally_hits=%d my_items=%d nodes_depleted=%d" % [
		"host" if _online() and multiplayer.is_server() else "client", players_root.get_child_count(), wild, tamed,
		ship_storage.size(), Dino.ally_hits, items, nodes_root.get_children().filter(func(n): return n.depleted).size()])
	get_tree().quit()


# --- Work posts ---------------------------------------------------------------------------
## Dinos assigned to a post produce by their role (WorkRules). Production runs live on the host,
## and is computed on return for the time nobody was in this era (game closed or era left).

var work_speed := 1.0          # debug: --work-speed=N multiplies production
var offline_skew := 0.0        # debug: --offline-skew=S adds S seconds of absence on return
var _work_t := 0.0
var _away_report: Array[String] = []


func posts() -> Array:
	return structures_root.get_children().filter(func(s): return (s as Structure).is_post() and not s.is_queued_for_deletion())


func post_near(pos: Vector2, dist := 40.0) -> Structure:
	for st in posts():
		if (st as Node2D).position.distance_to(pos) < dist:
			return st
	return null


func workers_of(post: Structure) -> Array:
	return dinos_root.get_children().filter(func(d): return (d as Dino).order == Dino.Order.WORK and (d as Dino).work_post == post and not d.is_queued_for_deletion())


func _post_rates(post: Structure) -> Dictionary:
	var sum := {}
	var biome := biomes.biome_at(post.position)
	for d in workers_of(post):
		var r := WorkRules.rates((d as Dino).species, biome)
		for k in r:
			sum[k] = float(sum.get(k, 0.0)) + float(r[k])
	return sum


func _tick_work(delta: float) -> void:
	_work_t += delta
	if _work_t < 1.0:
		return
	for post in posts():
		var added := WorkRules.produce(post.stock, post.progress, _post_rates(post), _work_t / 60.0 * work_speed)
		var n := workers_of(post).size()
		if not added.is_empty() or n != post.workers:
			_sync_post.rpc(post.name, post.stock, n)
	_work_t = 0.0


@rpc("authority", "call_local", "reliable")
func _sync_post(post_name: String, stock: Dictionary, workers: int) -> void:
	var post := structures_root.get_node_or_null(post_name) as Structure
	if post:
		post.stock = stock.duplicate()
		post.workers = workers
		post.queue_redraw()


## Host. The player's following allies near the post start working there.
func assign_workers(p: Player, post: Structure) -> void:
	var room := int(WorkRules.data()["workers_per_post"]) - workers_of(post).size()
	var n := 0
	for d in dinos_root.get_children():
		var dino := d as Dino
		if room <= 0:
			break
		if dino.owner_peer != p.peer_id or dino.order != Dino.Order.FOLLOW or dino.position.distance_to(post.position) > 140.0:
			continue
		if WorkRules.role_of(dino.species).is_empty():
			continue
		dino.set_order(Dino.Order.WORK)
		dino.work_post = post
		room -= 1
		n += 1
	if n > 0:
		notify.rpc_id(p.peer_id, "%d dino(s) au travail", [n])
	else:
		notify.rpc_id(p.peer_id, "Aucun allié qui te suit à proximité (ou poste plein : %d max)", [int(WorkRules.data()["workers_per_post"])])
	_sync_post.rpc(post.name, post.stock, workers_of(post).size())


## Host. The player's dinos working at this post follow them again.
func release_workers(p: Player, post: Structure) -> void:
	var n := 0
	for d in workers_of(post):
		var dino := d as Dino
		if dino.record.owner_stable_id == p.stable_id:
			dino.owner_peer = p.peer_id
			dino.set_order(Dino.Order.FOLLOW)
			dino.work_post = null
			n += 1
	notify.rpc_id(p.peer_id, "%d dino(s) te suivent" if n > 0 else "Aucun de tes dinos ne travaille ici", [n] if n > 0 else [])
	_sync_post.rpc(post.name, post.stock, workers_of(post).size())


## Host. Everything produced goes to the player's inventory.
func take_post_stock(p: Player, post: Structure) -> void:
	var total := 0
	for k in post.stock:
		p.inventory.add(k, int(post.stock[k]))
		total += int(post.stock[k])
	post.stock.clear()
	p._push_inventory()
	_sync_post.rpc(post.name, post.stock, workers_of(post).size())
	notify.rpc_id(p.peer_id, "Récolté au poste : %d objets" if total > 0 else "Le poste est vide", [total] if total > 0 else [])


func _is_enclosed_post(post: Structure) -> bool:
	if not biomes:
		return false
	return bool(is_enclosed(post.position)["enclosed"])


## Host, after loading an era from its saved state: what the workers made while nobody was here.
func _apply_absence(seconds: float) -> void:
	var minutes := WorkRules.offline_minutes(seconds + offline_skew)
	if minutes <= 0.0:
		return
	for post in posts():
		var ws := workers_of(post)
		if ws.is_empty():
			continue
		var enclosed := _is_enclosed_post(post)
		var guarded := ws.any(func(d): return WorkRules.is_guard((d as Dino).species))
		var danger := WorkRules.danger(biomes.biome(biomes.biome_at(post.position)))
		var share := WorkRules.kept_share(danger, enclosed, guarded)
		var added := WorkRules.produce(post.stock, post.progress, _post_rates(post), minutes, share)
		var parts: Array[String] = []
		for k in added:
			parts.append("%d %s" % [added[k], GameData.item_name(StringName(k)).to_lower()])
		var why := "protégé par l'enclos" if enclosed else ("gardé, %d %% perdu" % int(round((1.0 - share) * 100)) if guarded else Lang.t("%d %% perdu, faute de protection") % int(round((1.0 - share) * 100)))
		_away_report.append("Poste de travail : %s pendant ton absence (%s)" % [", ".join(parts) if not parts.is_empty() else "rien", why])


func _send_away_report(peer: int) -> void:
	for line in _away_report:
		notify.rpc_id(peer, line, [])
