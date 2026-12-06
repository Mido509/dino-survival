class_name SaveGame
extends RefCounted
## World save/load, host only. One JSON file per world in user://saves/.
## Version 2: a COMMON part (ship, field, players, stasis, bosses) and one part PER ERA
## (seed, resources, wildlife, structures). Only one era is loaded at a time; the others
## stay serialized as they were left. Version 1 saves are migrated on read.
## Players are matched by their STABLE id (Steam ID later), never by session peer id.

const VERSION := 2
## Saves folder. A dedicated server can move it (--data-dir), e.g. to a Docker volume.
static var DIR := "user://saves"


static func path_for(world_name: String) -> String:
	return "%s/%s.json" % [DIR, world_name.validate_filename()]


## The structured map of an era, generated once and kept next to the world's save
## (binary, compressed: a few MB). The seed is in the name so a reused world name never
## picks up the map of an older world.
static func map_path(world_name: String, era: String, seed: int) -> String:
	return "%s/%s.%s.%d.map" % [DIR, world_name.validate_filename(), era, seed]


static func write_map(world_name: String, era: String, seed: int, data: PackedByteArray) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(map_path(world_name, era, seed), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_buffer(data)
	f.close()
	return OK


static func read_map(world_name: String, era: String, seed: int) -> PackedByteArray:
	var path := map_path(world_name, era, seed)
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


## Removes the saved maps of a world (when a new world takes its name).
static func delete_maps(world_name: String) -> void:
	if not DirAccess.dir_exists_absolute(DIR):
		return
	var prefix := world_name.validate_filename() + "."
	for f in DirAccess.get_files_at(DIR):
		if f.begins_with(prefix) and f.ends_with(".map"):
			DirAccess.remove_absolute(DIR + "/" + f)


static func exists(world_name: String) -> bool:
	return FileAccess.file_exists(path_for(world_name))


static func v2a(v: Vector2) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1)]


static func a2v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## State of the era currently loaded (host only).
static func capture_era(world: Node) -> Dictionary:
	var e := {"seed": world.world_seed, "left_at": Time.get_unix_time_from_system(), "nodes": [], "wild": [], "structures": [],
		"waystones_on": world.waystones_on.duplicate(),
		"explored": world.exploration.to_save() if world.exploration else ""}
	if world.res_field:
		e["res_depleted"] = world.res_field.save_state()
	for n in ([] if world.res_field else world.nodes_root.get_children()):
		var node := n as ResourceNode
		if node.is_queued_for_deletion():
			continue
		e["nodes"].append({"kind": node.kind, "pos": v2a(node.position), "depleted": node.depleted,
			"hits_left": node.hits_left, "respawn_t": node._respawn_t})
	for st in world.structures_root.get_children():
		if not st.is_queued_for_deletion():
			var entry := {"kind": (st as Structure).kind, "pos": v2a((st as Node2D).position), "rot": (st as Structure).rot}
			if (st as Structure).is_post():
				entry["stock"] = (st as Structure).stock.duplicate()
				entry["progress"] = (st as Structure).progress.duplicate()
			if (st as Structure).is_outpost():
				entry["stock"] = (st as Structure).stock.duplicate()
				entry["energy"] = (st as Structure).energy
			e["structures"].append(entry)
	e["workers"] = []
	for d in world.dinos_root.get_children():
		var dino := d as Dino
		if dino.is_queued_for_deletion() or dino.is_boss() or (dino.is_mini() and not dino.is_tamed()):
			continue   # bosses are not saved
		if dino.order == Dino.Order.WORK and is_instance_valid(dino.work_post):
			dino.record.health = dino.health.current_health
			e["workers"].append({"record": dino.record.to_dict(), "hp": dino.health.current_health, "post": v2a(dino.work_post.position)})
			continue   # workers stay with their era
		if dino.is_tamed():
			continue   # other tamed dinos belong to the common part
		var w := {"species": String(dino.species_id), "pos": v2a(dino.position), "hp": dino.health.current_health}
		if dino.elite != "":
			w["elite"] = dino.elite
		e["wild"].append(w)
	return e


## Whole world (host only).
static func capture(world: Node) -> Dictionary:
	var eras: Dictionary = world.era_states.duplicate(true)
	eras[world.era_id] = capture_era(world)
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(true),
		"current_era": world.era_id,
		"counters": {"dino": world._dino_counter, "node": world._node_counter, "structure": world._structure_counter},
		"bosses_defeated": world.bosses_defeated,
		"field": {"level": world.field.level, "energy": world.field.energy},
		"hold": world.ship_hold.to_dict(),
		"modules": world.field.installed.keys(),
		"codex": world.codex.to_dict(),
		"quests": world.quests.to_dict(),
		"clock": world.clock.to_dict(),
		"saved_unix": Time.get_unix_time_from_system(),
		"ship": [],
		"tamed": [],
		"players": {},
		"eras": eras,
	}
	for d in world.dinos_root.get_children():
		var dino := d as Dino
		if dino.is_tamed() and not dino.is_queued_for_deletion() and dino.order != Dino.Order.WORK:
			data["tamed"].append({"order": dino.order, "hp": dino.health.current_health, "record": dino.record.to_dict()})
	for rec in world.ship_storage:
		data["ship"].append(rec.to_dict())
	var players: Dictionary = world.known_players.duplicate(true)
	for p in world.players_root.get_children():
		var pl := p as Player
		players[pl.stable_id] = player_state(pl)
	data["players"] = players
	return data


static func player_state(pl: Player) -> Dictionary:
	return {
		"pos": v2a(pl.position), "hp": pl.health.current_health,
		"inventory": pl.inventory.to_dict(), "order": pl.ally_order, "equipped": pl.equipped,
		"hunger": pl.hunger, "sated": pl.sated_t,
	}


static func write(world_name: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := path_for(world_name) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	# atomic-ish replace: never leave a half-written save behind
	return DirAccess.rename_absolute(tmp, path_for(world_name))


static func read(world_name: String) -> Dictionary:
	var f := FileAccess.open(path_for(world_name), FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) > VERSION:
		return {}
	return migrate(d)


## Upgrades older formats to the current one.
static func migrate(d: Dictionary) -> Dictionary:
	if int(d.get("version", 1)) == 1:
		var era: String = d.get("era", "trias")
		var wild := []
		for w in d.get("wild", []):
			wild.append({"species": w["species"], "pos": w["pos"], "hp": w["hp"]})
		var nodes := []
		for n in d.get("nodes", []):
			nodes.append({"kind": n["kind"], "pos": n["pos"], "depleted": n["depleted"], "hits_left": n["hits_left"], "respawn_t": n["respawn_t"]})
		d = {
			"version": 2, "saved_at": d.get("saved_at", ""), "current_era": era,
			"counters": d.get("counters", {}), "bosses_defeated": d.get("bosses_defeated", []),
			"field": d.get("field", {"level": 1, "energy": 30}), "ship": d.get("ship", []),
			"tamed": d.get("tamed", []), "players": d.get("players", {}),
			"eras": {era: {"seed": d.get("seed", 1), "left_at": 0, "nodes": nodes, "wild": wild,
				"structures": d.get("structures", [])}},
		}
	return d
