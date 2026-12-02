extends Node2D
## Prototype world: menu, spawning, camera, HUD. Built in code, no art yet.
## Command line (after "--"):  --host | --join=IP | --solo | --profile=NAME | --bot | --seed=N | --quit-after=SECONDS

## Current era map. Biomes and wildlife come from data/eras/<era>.json.
var era_id := "trias"
var world_seed := 0
var biomes: BiomeMap
var world_size := Vector2(1600, 1200)
var _map_built := false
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
var _debug_give := {}
var _godmode := false
## Bosses defeated in this world (unlocks the next era).
var bosses_defeated: Array[String] = []
const WILD_RESPAWN_EVERY := 20.0
const AUTOSAVE_EVERY := 60.0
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
		"ui_craft": [KEY_C], "ui_inventory": [KEY_I], "ui_pause": [KEY_ESCAPE], "use_item": [KEY_F],
		"save": [KEY_F5], "weapon_next": [KEY_TAB],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _build_scene() -> void:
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
		var d: Dino = (Boss.new() if data.size() > 3 and data[3] == "boss" else Dino.new()).setup(data[0], StringName(data[1]))
		d.position = data[2]
		return d
	add_child(dino_spawner)
	structures_root = Node2D.new()
	structures_root.name = "Structures"
	add_child(structures_root)
	structure_spawner = MultiplayerSpawner.new()
	structure_spawner.name = "StructureSpawner"
	structure_spawner.spawn_path = NodePath("../Structures")
	structure_spawner.spawn_function = func(d: Array) -> Node:
		var st := Structure.new().setup(d[0], d[1])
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
	hud.ship_deposit_requested.connect(func():
		var me := local_player()
		if me:
			me.request_ship_deposit())
	hud.ship_level_requested.connect(func(delta):
		var me := local_player()
		if me:
			me.request_ship_level(field.level + delta))
	hud.resume_requested.connect(func(): hud.close_panels())
	hud.save_requested.connect(func():
		save_world()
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
func build_map(p_era: String, p_seed: int) -> void:
	if _map_built:
		return
	_map_built = true
	era_id = p_era
	world_seed = p_seed
	biomes = BiomeMap.new(era_id, world_seed)
	world_size = biomes.size
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.centered = false
	ground.texture = ImageTexture.create_from_image(biomes.ground_image(GROUND_CELL))
	ground.scale = Vector2(GROUND_CELL, GROUND_CELL)
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(ground)
	move_child(ground, 0)
	ship_marker = ShipMarker.new()
	ship_marker.position = world_size / 2.0
	ship_marker.radius = field.radius()
	add_child(ship_marker)
	move_child(ship_marker, 1)
	var walls := StaticBody2D.new()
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


@rpc("authority", "reliable")
func _receive_map(p_era: String, p_seed: int) -> void:
	build_map(p_era, p_seed)


func _handle_cmdline() -> void:
	# options first, actions (--host, --join) after
	var args: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if not _is_action_arg(a):
			args.append(a)
	for a in OS.get_cmdline_user_args():
		if _is_action_arg(a):
			args.append(a)
	for a in args:
		if a == "--host" or a == "--solo":
			Net.host()
		elif a.begins_with("--join="):
			Net.join(a.get_slice("=", 1))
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
					hud.toggle_ship())
		elif a == "--godmode" and OS.is_debug_build():
			_godmode = true
		elif a == "--bot=field":
			add_child(preload("res://scripts/world/test_bot_field.gd").new())
		elif a == "--bot=weapons":
			add_child(preload("res://scripts/world/test_bot_weapons.gd").new())
		elif a.begins_with("--give=") and OS.is_debug_build():
			# test/debug only: items given to every player on arrival, e.g. --give=gourdin:1,fleche:10
			for pair in a.get_slice("=", 1).split(","):
				_debug_give[pair.get_slice(":", 0)] = int(pair.get_slice(":", 1))
		elif a.begins_with("--world="):
			world_name = a.get_slice("=", 1)
		elif a == "--fresh":
			_fresh = true
		elif a.begins_with("--seed="):
			world_seed = int(a.get_slice("=", 1))
			seed(world_seed)
		elif a.begins_with("--quit-after="):
			get_tree().create_timer(float(a.get_slice("=", 1))).timeout.connect(_quit_with_report)


func _is_action_arg(a: String) -> bool:
	return a == "--host" or a == "--solo" or a.begins_with("--join=")


func _on_session_started(is_host: bool) -> void:
	menu.hide()
	hud.show()
	_log("Session %s (id %d)" % ["hôte" if is_host else "client", multiplayer.get_unique_id()])
	if is_host:
		if not _fresh and SaveGame.exists(world_name) and load_world():
			_log("Monde « %s » chargé" % world_name)
		else:
			if world_seed == 0:
				world_seed = randi() % 1000000 + 1
			build_map(era_id, world_seed)
			_spawn_resources()
			_spawn_wildlife()
			_log("Nouveau monde « %s » (%s, graine %d)" % [world_name, biomes.era["name"], world_seed])
		var rt := Timer.new()
		rt.wait_time = WILD_RESPAWN_EVERY
		rt.autostart = true
		rt.timeout.connect(_respawn_wildlife)
		add_child(rt)
		var t := Timer.new()
		t.wait_time = AUTOSAVE_EVERY
		t.autostart = true
		t.timeout.connect(save_world)
		add_child(t)


func _on_player_registered(peer_id: int, sid: String) -> void:
	if not multiplayer.is_server():
		return
	if peer_id != 1:
		_receive_map.rpc_id(peer_id, era_id, world_seed)
	var saved: Dictionary = known_players.get(sid, {})
	var pos := SaveGame.a2v(saved["pos"]) if saved.has("pos") else ship_position() + Vector2(players_root.get_child_count() * 20, 0)
	var p: Player = player_spawner.spawn([peer_id, sid, pos])
	if not saved.is_empty():
		p.health.current_health = float(saved.get("hp", p.health.max_health))
		for id in saved.get("inventory", {}):
			p.inventory.add(id, int(saved["inventory"][id]))
		p.ally_order = int(saved.get("order", 0)) as Dino.Order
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
	_log("Joueur %d arrivé%s" % [peer_id, " (%d dinos sortis du vaisseau)" % back if back else ""])


func _on_player_left(peer_id: int) -> void:
	var p := players_root.get_node_or_null("P%d" % peer_id) as Player
	if p and multiplayer.is_server():
		known_players[p.stable_id] = SaveGame.player_state(p)
		# their dinos go into stasis in the ship until they come back
		for d in dinos_root.get_children():
			var dino := d as Dino
			if dino.owner_peer == peer_id and not dino.is_queued_for_deletion():
				dino.record.stasis = "owner_away"
				dino.record.health = dino.health.current_health
				store_in_ship(dino.record)
				dino.queue_free()
	if p:
		p.queue_free()
	_log("Joueur %d parti" % peer_id)


## Host only. Spawns a tamed dino from its record.
func _spawn_tamed(rec: DinoRecord, pos: Vector2, order: int, hp: float, peer_id: int) -> Dino:
	_dino_counter += 1
	var d: Dino = dino_spawner.spawn(["D%d" % _dino_counter, String(rec.species_id), pos])
	d.become_tamed(peer_id, rec)
	if hp > 0.0:
		d.health.current_health = hp
	d.set_order(order as Dino.Order)
	return d


func save_world() -> void:
	if not multiplayer.is_server():
		return
	var err := SaveGame.write(world_name, SaveGame.capture(self))
	if err == OK:
		print("[hôte] sauvegarde « %s »" % world_name)
	else:
		_log("Échec de la sauvegarde (%s)" % error_string(err))


## Host only. Rebuilds the world from the save file. Players are restored when they register.
func load_world() -> bool:
	var data := SaveGame.read(world_name)
	if data.is_empty():
		return false
	build_map(data.get("era", "trias"), int(data.get("seed", 1)))
	bosses_defeated.assign(data.get("bosses_defeated", []))
	if data.has("field"):
		field.level = int(data["field"]["level"])
		field.energy = float(data["field"]["energy"])
	for st in data.get("structures", []):
		place_structure(st["kind"], SaveGame.a2v(st["pos"]))
	_dino_counter = int(data["counters"]["dino"])
	_node_counter = int(data["counters"]["node"])
	for n in data["nodes"]:
		var node: ResourceNode = node_spawner.spawn([n["name"], n["kind"], SaveGame.a2v(n["pos"])])
		node.hits_left = int(n["hits_left"])
		node._respawn_t = float(n["respawn_t"])
		node.depleted = bool(n["depleted"])
	for w in data["wild"]:
		var d: Dino = dino_spawner.spawn([w["name"], w["species"], SaveGame.a2v(w["pos"])])
		d.health.current_health = float(w["hp"])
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
		if pos.distance_to(ship_position()) < field.max_radius() + 40:
			continue
		var weights: Dictionary = biomes.biome(biomes.biome_at(pos)).get("species", {})
		if weights.is_empty():
			continue
		_dino_counter += 1
		placed += 1
		dino_spawner.spawn(["D%d" % _dino_counter, BiomeMap.weighted_pick(weights, rng), pos])


## True if pos is within range of a station of this kind ("" = by hand, always true).
func near_station(pos: Vector2, station: String) -> bool:
	if station == "":
		return true
	for s in structures_root.get_children():
		var st := s as Structure
		if st.kind == station and st.position.distance_to(pos) <= st.station_range():
			return true
	return false


## True if a structure can be placed here (inside the map, not on another object).
func can_place_at(pos: Vector2) -> bool:
	if pos.x < 12 or pos.y < 12 or pos.x > world_size.x - 12 or pos.y > world_size.y - 12:
		return false
	for root in [structures_root, nodes_root]:
		for n in root.get_children():
			if (n as Node2D).position.distance_to(pos) < 16.0 and not (n is ResourceNode and n.depleted):
				return false
	return true


## Host only.
func place_structure(kind: String, pos: Vector2) -> Structure:
	_structure_counter += 1
	return structure_spawner.spawn(["S%d" % _structure_counter, kind, pos])


## Host only. Spawns one wild creature.
func spawn_wild(sid: StringName, pos: Vector2) -> Dino:
	_dino_counter += 1
	return dino_spawner.spawn(["D%d" % _dino_counter, String(sid), pos.clamp(Vector2(20, 20), world_size - Vector2(20, 20))])


## Host only. Keeps the wildlife population up: spawns far from every player, outside the safe zone.
func _respawn_wildlife() -> void:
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
		if pos.distance_to(ship_position()) < field.max_radius() + 40:
			continue
		var near_player := false
		for p in players_root.get_children():
			if (p as Node2D).position.distance_to(pos) < 350.0:
				near_player = true
		var weights: Dictionary = biomes.biome(biomes.biome_at(pos)).get("species", {})
		if near_player or weights.is_empty():
			continue
		spawn_wild(StringName(BiomeMap.weighted_pick(weights, rng)), pos)
		missing -= 1


## Host only.
func summon_boss(sid: StringName, pos: Vector2) -> void:
	_dino_counter += 1
	var b: Dino = dino_spawner.spawn(["B%d" % _dino_counter, String(sid), pos.clamp(Vector2(30, 30), world_size - Vector2(30, 30)), "boss"])
	notify.rpc("%s surgit !" % b.species.display_name)


## Host only. Rewards every connected player and records the victory.
func on_boss_defeated(sid: String) -> void:
	if not bosses_defeated.has(sid):
		bosses_defeated.append(sid)
	var reward := "coeur_" + sid
	for p in players_root.get_children():
		(p as Player).give(reward, 1)
	notify.rpc("Boss vaincu ! Le vaisseau capte une énergie nouvelle... (saut vers le Jurassique bientôt possible)")
	save_world()


## Prototype: the ship sits in the middle of the map.
func ship_position() -> Vector2:
	return world_size / 2.0


## Ship force field (host simulates, clients get level/energy). Replaces the fixed safe zone.
var field := ForceField.new()
var _field_sync_t := 0.0
var ship_marker: ShipMarker


## Inside the active force field? (false when the field is down)
func in_safe_zone(pos: Vector2) -> bool:
	return pos.distance_to(ship_position()) < field.radius()


func near_ship(pos: Vector2) -> bool:
	return pos.distance_to(ship_position()) <= float(field.data["console_range"])


## Host only. A carnivore was pushed back by the field.
func field_repelled(attack_damage: float) -> void:
	if field.repel(attack_damage):
		_field_down()


func _field_down() -> void:
	notify.rpc("Le champ de force s'est éteint : plus d'énergie !")
	_sync_field.rpc(field.level, field.energy)


@rpc("authority", "call_local", "unreliable")
func _sync_field(level: int, energy: float) -> void:
	field.level = level
	field.energy = energy
	if ship_marker:
		ship_marker.radius = field.radius()
		ship_marker.queue_redraw()


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or biomes == null:
		return
	if field.tick(delta):
		_field_down()
	_field_sync_t -= delta
	if _field_sync_t <= 0.0:
		_field_sync_t = 0.5
		_sync_field.rpc(field.level, field.energy)


func store_in_ship(rec: DinoRecord) -> void:
	if rec:
		ship_storage.append(rec)


@rpc("authority", "call_local", "reliable")
func notify(text: String) -> void:
	_log(text)


func _log(text: String) -> void:
	print("[%s] %s" % ["hôte" if multiplayer.has_multiplayer_peer() and multiplayer.is_server() else "client", text])
	if hud:
		hud.message(text)


func local_player() -> Player:
	if not multiplayer.has_multiplayer_peer():
		return null
	return players_root.get_node_or_null("P%d" % multiplayer.get_unique_id())


func _unhandled_input(event: InputEvent) -> void:
	if not hud.visible:
		return
	var me := local_player()
	if event.is_action_pressed("save") and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		save_world()
		_log("Partie sauvegardée")
	elif event.is_action_pressed("ui_craft") and me:
		hud.toggle_craft(me.inv_view)
	elif event.is_action_pressed("ui_inventory") and me:
		hud.toggle_inventory(me.inv_view)
	elif event.is_action_pressed("ui_pause"):
		if hud.any_panel_open() and not hud.pause_panel.visible:
			hud.close_panels()
		else:
			hud.toggle_pause(multiplayer.has_multiplayer_peer() and multiplayer.is_server())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		save_world()


func _process(_delta: float) -> void:
	var me := local_player()
	if me:
		camera.position = me.position
		hud.refresh(me, self)


func _quit_with_report() -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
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
		print("FIELD ", " ".join(fb.log_lines))
	var wb := get_tree().get_first_node_in_group("bot")
	if wb and "arrows_fired" in wb:
		print("WEAPONS arrows_fired=%d club_kills=%d phase=%d" % [wb.arrows_fired, wb.club_kills, wb.phase])
	print("BOSSES defeated=%s alive=%d charge_hits=%d bite_hits=%d" % [",".join(bosses_defeated), get_tree().get_nodes_in_group("bosses").size(), Boss.hits_landed["charge"], Boss.hits_landed["bite"]])
	print("REPORT role=%s players=%d wild=%d tamed=%d ship=%d ally_hits=%d my_items=%d nodes_depleted=%d" % [
		"host" if multiplayer.is_server() else "client", players_root.get_child_count(), wild, tamed,
		ship_storage.size(), Dino.ally_hits, items, nodes_root.get_children().filter(func(n): return n.depleted).size()])
	get_tree().quit()
