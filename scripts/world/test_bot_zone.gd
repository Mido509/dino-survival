extends Node
## Build zone scenario (--bot=zone, with --give=etabli:2,palissade:1). Host only.
## Far from the ship: the workbench is refused, the palisade is placed.
## Back near the ship: the workbench is placed.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _zone_run := true
var _step := 0
var _t := 0.0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _count(world: Node, kind: String) -> int:
	var n := 0
	for s in world.structures_root.get_children():
		if (s as Structure).kind == kind and not s.is_queued_for_deletion():
			n += 1
	return n


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 2.0:
		return
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			_log("carries_zoned", world._carries_zoned(me))
			_log("zone_ship", world.in_build_zone(ship + Vector2(world.build_radius() - 10.0, 0)))
			_log("zone_far", world.in_build_zone(ship + Vector2(world.build_radius() + 60.0, 0)))
			me.position = ship + Vector2(world.build_radius() + 300.0, 0)
			_step = 1
			_t = 1.0
		1:
			if _t < 1.5:
				return
			me.request_place("etabli")
			me.request_place("palissade")
			_step = 2
			_t = 1.0
		2:
			if _t < 1.5:
				return
			_log("far_etabli", _count(world, "etabli"))
			_log("far_palissade", _count(world, "palissade"))
			_log("still_carried", me.inventory.count("etabli"))
			me.position = ship + Vector2(80, 40)
			_step = 3
			_t = 1.0
		3:
			if _t < 1.5:
				return
			me.request_place("etabli")
			_step = 4
			_t = 1.0
		4:
			if _t < 1.5:
				return
			_log("near_etabli", _count(world, "etabli"))
			_step = 5
