extends Node
## Bridges (--bot=bridge, host, structured map): walks over a bridge, then tries to step off the deck sideways.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _bridge := {}
var _t := 0.0
var _step := 0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null or world.biomes.gen == null:
		return
	var g: MapGen = world.biomes.gen
	_t += delta
	var bx := 0.0
	if not _bridge.is_empty():
		bx = float(_bridge["x"]) * MapGen.CELL + MapGen.CELL / 2.0
	match _step:
		0:
			if _t < 1.0:
				return
			_step = -1
			_log("bridges", g.bridges.size())
			if g.bridges.is_empty():
				return
			_bridge = g.bridges[0]
			bx = float(_bridge["x"]) * MapGen.CELL + MapGen.CELL / 2.0
			me.position = Vector2(bx, float(_bridge["y0"]) * MapGen.CELL - 40.0)
			wanted_dir = Vector2.DOWN
			_t = 0.0
			_step = 1
		1:
			if _t < 3.0:
				return
			_log("crossed", me.position.y > float(_bridge["y1"] + 1) * MapGen.CELL + 4.0)
			me.position = Vector2(bx, (float(_bridge["y0"]) + float(_bridge["y1"] + 1)) * MapGen.CELL / 2.0)
			wanted_dir = Vector2.RIGHT
			_t = 0.0
			_step = 2
		2:
			if _t < 1.2:
				return
			_log("stays_on_deck", absf(me.position.x - bx) < 16.0)
			wanted_dir = Vector2.ZERO
			_step = 3
