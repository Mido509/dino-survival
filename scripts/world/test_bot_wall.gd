extends Node
## Palisade scenario (--bot=wall, host, with --give=palissade:4).
## 1. the player places palisades through the normal action (grid + rotation)
## 2. a 3x3 pen with one gate is built around a spot near the ship, checked as enclosed
## 3. physics: a wild dino is stopped by the wall and the gate, a tamed one passes the gate
## 4. a wild dino left inside for 6 s stays inside
## 5. dismantling a segment gives the item back and opens the pen

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _wild: Dino
var _origin := Vector2.ZERO


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_t += delta
	match _step:
		0:
			if _t < 1.0:
				return
			var before: int = world.structures_root.get_child_count()
			me.facing = Vector2.RIGHT
			me.request_place("palissade")
			me.facing = Vector2.DOWN
			me.request_place("palissade")
			me.request_place("palissade")   # same edge again: refused
			var walls: Array = world.structures_root.get_children().filter(func(s): return s.is_wall())
			var on_grid: bool = walls.all(func(s): return fmod(s.position.x, 8.0) == 0.0 and fmod(s.position.y, 8.0) == 0.0)
			var rots: Array = walls.map(func(s): return s.rot)
			_log("placed", world.structures_root.get_child_count() - before)
			_log("on_grid", on_grid)
			_log("rots", ",".join(rots.map(func(r): return str(r))))
			_log("left", int(me.inventory.count("palissade")))
			for w in walls:
				w.queue_free()
			_step = 1
			_t = 0.0
		1:
			if _t < 0.3:
				return
			# 3x3 cells pen, top-left cell c0; gate on the right side, middle row
			var c0 := Enclosure.cell_of(world.ship_position()) + Vector2i(6, -1)
			_origin = Vector2(c0) * 16.0
			for i in 3:
				var x := (c0.x + i) * 16.0 + 8.0
				world.place_structure("palissade", Vector2(x, c0.y * 16.0), 0)
				world.place_structure("palissade", Vector2(x, (c0.y + 3) * 16.0), 0)
				var y := (c0.y + i) * 16.0 + 8.0
				world.place_structure("palissade", Vector2(c0.x * 16.0, y), 1)
				world.place_structure("portail" if i == 1 else "palissade", Vector2((c0.x + 3) * 16.0, y), 1)
			_step = 2
			_t = 0.0
		2:
			if _t < 0.3:
				return
			_step = -1   # awaits below: don't re-enter
			var centre := _origin + Vector2(24, 24)
			var enc: Dictionary = world.is_enclosed(centre)
			_log("enclosed", enc["enclosed"])
			_log("cells", enc["cells"])
			# physics probes: 30 px moves to the right (gate) and to the left (palisade)
			# probes start from the centre with nobody else there
			var wild: Dino = world.spawn_wild(&"plateosaurus", centre)
			_wild = wild
			await get_tree().physics_frame
			var xf := Transform2D(0, centre)
			_log("wild_blocked_by_gate", wild.test_move(xf, Vector2(30, 0)))
			_log("wild_blocked_by_wall", wild.test_move(xf, Vector2(-30, 0)))
			wild.position = _origin + Vector2(8, 40)   # out of the way, bottom-left cell
			var tame: Dino = world.spawn_wild(&"plateosaurus", _origin + Vector2(40, 8))
			tame.become_tamed(me.peer_id, DinoRecord.create(&"plateosaurus", me.stable_id))
			await get_tree().physics_frame
			_log("tame_passes_gate", not tame.test_move(xf, Vector2(30, 0)))
			_log("tame_blocked_by_wall", tame.test_move(xf, Vector2(-30, 0)))
			_log("player_passes_gate", not me.test_move(xf, Vector2(30, 0)))
			tame.queue_free()
			_step = 3
			_t = 0.0
		3:
			if _t < 6.0:
				return
			var inside: bool = is_instance_valid(_wild) and Rect2(_origin, Vector2(48, 48)).grow(2).has_point(_wild.position)
			_log("wild_stays_inside", inside)
			# dismantle the bottom-left segment from just below it
			me.position = _origin + Vector2(8, 60)
			me.facing = Vector2.UP
			var before: int = me.inventory.count("palissade")
			me.request_dismantle()
			_step = 4
			_t = 0.0
			set_meta("before", before)
		4:
			if _t < 0.3:
				return
			_log("given_back", me.inventory.count("palissade") - int(get_meta("before")))
			_log("open_after", not world.is_enclosed(_origin + Vector2(24, 24))["enclosed"])
			_step = 5
