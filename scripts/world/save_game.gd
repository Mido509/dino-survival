class_name SaveGame
extends RefCounted
## World save/load, host only. One JSON file per world in user://saves/.
## Players are matched by their STABLE id (Steam ID later), never by session peer id.
## Format is versioned so later changes can migrate old saves.

const VERSION := 1
const DIR := "user://saves"


static func path_for(world_name: String) -> String:
	return "%s/%s.json" % [DIR, world_name.validate_filename()]


static func exists(world_name: String) -> bool:
	return FileAccess.file_exists(path_for(world_name))


static func v2a(v: Vector2) -> Array:
	return [snappedf(v.x, 0.1), snappedf(v.y, 0.1)]


static func a2v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## Collects the whole world state (host only).
static func capture(world: Node) -> Dictionary:
	var data := {
		"version": VERSION,
		"saved_at": Time.get_datetime_string_from_system(true),
		"era": world.era_id,
		"seed": world.world_seed,
		"bosses_defeated": world.bosses_defeated,
		"field": {"level": world.field.level, "energy": world.field.energy},
		"counters": {"dino": world._dino_counter, "node": world._node_counter},
		"nodes": [],
		"structures": [],
		"wild": [],
		"tamed": [],
		"ship": [],
		"players": {},
	}
	for n in world.nodes_root.get_children():
		var node := n as ResourceNode
		data["nodes"].append({
			"name": String(node.name), "kind": node.kind, "pos": v2a(node.position),
			"depleted": node.depleted, "hits_left": node.hits_left, "respawn_t": node._respawn_t,
		})
	for st in world.structures_root.get_children():
		data["structures"].append({"kind": (st as Structure).kind, "pos": v2a((st as Node2D).position)})
	for d in world.dinos_root.get_children():
		var dino := d as Dino
		if dino.is_queued_for_deletion() or dino.is_boss():
			continue   # a boss fight is not saved: the offering is lost if you quit mid-fight
		if dino.is_tamed():
			data["tamed"].append({
				"name": String(dino.name), "pos": v2a(dino.position), "order": dino.order,
				"hp": dino.health.current_health, "record": dino.record.to_dict(),
			})
		else:
			data["wild"].append({
				"name": String(dino.name), "species": String(dino.species_id),
				"pos": v2a(dino.position), "hp": dino.health.current_health,
			})
	for rec in world.ship_storage:
		data["ship"].append(rec.to_dict())
	# players: those connected now, plus those who left earlier this session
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
	return d
