extends Node
## Herds and packs (--bot=groups, host, godmode) (#186). A herd spawns together and keeps together,
## flees together when one is hit; a pack attacks together; no pack near the ship.

var report_tag := "GROUPS"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _herd: Array = []
var _pack: Array = []


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _members(world: Node, sid: StringName) -> Array:
	return world.dinos_root.get_children().filter(func(d): return (d as Dino).species_id == sid and (d as Dino).group_id != 0 and not d.is_queued_for_deletion())


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var ship: Vector2 = world.ship_position()
	var far := ship + Vector2(2000, 0)
	match _step:
		0:
			me.position = far + Vector2(-400, 0)
			var n: int = world.spawn_wild_group(&"placerias", far)
			_herd = _members(world, &"placerias").filter(func(d): return (d as Dino).group_id == world._group_counter)
			_log("herd_size_ok", n >= 3 and n <= 5 and _herd.size() == n)
			var lone: int = world.spawn_wild_group(&"coelophysis", ship + Vector2(500, 0))
			_log("no_pack_near_ship", lone == 1)
		1, 2, 3, 4, 5, 6, 7, 8:
			pass
		9:
			var spread := 0.0
			for d in _herd:
				spread = maxf(spread, (d as Dino).global_position.distance_to((_herd[0] as Dino).global_position))
			_log("herd_together", spread < 200.0)
			var hy: int = world.spawn_wild_group(&"hyperodapedon", far + Vector2(0, 300))
			var gid: int = world._group_counter   # this herd only (the wildlife around may hold others)
			var hyp := _members(world, &"hyperodapedon").filter(func(d): return (d as Dino).group_id == gid)
			me.position = far + Vector2(0, 340)
			(hyp[0] as Dino).take_hit(1.0, me)
			_log("herd_flees_together", hyp.all(func(d): return (d as Dino)._target == me and (d as Dino)._flee_t > 0.0) and hy >= 2 and hyp.size() == hy)
			# a pack far from the ship: one sees the player, all come
			world.spawn_wild_group(&"coelophysis", far + Vector2(0, -300))
			_pack = _members(world, &"coelophysis").filter(func(d): return (d as Dino).group_id == world._group_counter)
			me.position = far + Vector2(0, -300) + Vector2(30, 0)
		10, 11:
			pass
		12:
			_log("pack_size_ok", _pack.size() >= 3 and _pack.size() <= 4)
			_log("pack_hunts_together", _pack.all(func(d): return not is_instance_valid(d) or (d as Dino)._target == me))
	_step += 1
