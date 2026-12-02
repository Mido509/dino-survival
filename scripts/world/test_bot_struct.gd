extends Node
## Structured map scenario (--bot=struct), host and client.
## Host: waits for the client, empties a resource near itself, checks water blocks a player,
##       checks wildlife stays near players, then saves. Client: reports what it sees.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _t := 0.0
var _step := 0
var _uid := -1


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.res_field == null:
		return
	_t += delta
	if not multiplayer.is_server():
		if _step == 0 and _t > 12.0:
			_step = 1
			_log("client_loaded_chunks", world.res_field.loaded.size())
			_log("client_nodes", world.nodes_root.get_child_count())
			_log("client_depleted", ",".join(world.res_field.depleted.keys().map(func(u): return str(u))))
		return
	match _step:
		0:
			if _t < 4.0 or world.players_root.get_child_count() < 2:
				return
			_step = 1
			_log("host_nodes", world.nodes_root.get_child_count())
			_log("total_resources", world.res_field.gen.nodes.size())
			# empty the nearest resource with the normal harvest code
			var best: ResourceNode = null
			for n in world.nodes_root.get_children():
				if best == null or (n as Node2D).position.distance_to(me.position) < best.position.distance_to(me.position):
					best = n
			_uid = best.uid
			var guard := 0
			while not best.depleted and guard < 20:
				best.harvest(me.inventory)
				guard += 1
			_log("harvested_uid", _uid)
			_log("host_depleted", world.res_field.depleted.has(_uid))
			# water blocks: find a water cell and try to walk into it from next to it
			var g: MapGen = world.res_field.gen
			var blocked := false
			for y in range(1, g.cells.y - 1):
				for x in range(1, g.cells.x - 1):
					var c := Vector2i(x, y)
					if g.river[g.idx(c)] == 1 and g.walkable(c + Vector2i(0, -1)) and not blocked:
						var from := g.world_of(c + Vector2i(0, -1))
						blocked = me.test_move(Transform2D(0, from), Vector2(0, 40))
						break
				if blocked:
					break
			_log("water_blocks", blocked)
		1:
			if _t < 16.0:
				return
			_step = 2
			var far := 0
			var wild := 0
			for d in world.dinos_root.get_children():
				if not (d as Dino).is_tamed():
					wild += 1
					if world.players_root.get_children().all(func(p): return p.position.distance_to(d.position) > 1700.0):
						far += 1
			_log("wild", wild)
			_log("wild_far", far)
			world.save_world()
			var data := SaveGame.read(world.world_name)
			_log("saved_depleted", data["eras"]["trias"].get("res_depleted", {}).has(str(_uid)))
			_log("saved_nodes", data["eras"]["trias"]["nodes"].size())
