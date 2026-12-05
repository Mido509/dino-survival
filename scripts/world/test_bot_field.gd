extends Node
## Force-field scenario (--bot=field, with --give=four:1,bois:6).
## Places the kiln, burns wood into charcoal, refuels the ship, sets level 3, watches the drain.

var wanted_dir := Vector2.ZERO
var phase := 0
var _cool := 0.0
var log_lines: Array[String] = []


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_cool -= delta
	var inv: Dictionary = me.inv_view
	match phase:
		0:   # kiln + charcoal
			if int(inv.get("charbon", 0)) >= 4:
				phase = 1
				return
			var to := BotUtil.go_to_station(me, world, "four", "four")
			if to == Vector2.ZERO:
				wanted_dir = Vector2.ZERO
				if _cool <= 0.0:
					_cool = 0.4
					me.request_craft(13)
			elif to != Vector2.INF:
				wanted_dir = to
		1:   # back to the ship
			var to_ship: Vector2 = world.ship_position() - me.position
			if to_ship.length() > 20.0:
				wanted_dir = to_ship.normalized()
			else:
				wanted_dir = Vector2.ZERO
				_mark("avant_depot", world)
				me.request_ship_deposit()
				phase = 2
				_cool = 0.5
		2:
			if _cool <= 0.0:
				_mark("apres_depot", world)
				me.request_ship_level(3)
				phase = 3
				_cool = 10.0
		3:
			if _cool <= 0.0:
				_mark("niveau3_10s", world)
				me.position = world.ship_position() + Vector2(world.build_radius() + 200.0, 0)
				phase = 4
				_cool = 2.0
		4:   # nobody at the ship: the field rests
			if _cool <= 0.0:
				_mark("repos_a", world)
				phase = 5
				_cool = 4.0
		5:
			if _cool <= 0.0:
				_mark("repos_b", world)
				me.position = world.ship_position() + Vector2(0, 30)
				phase = 6
				_cool = 2.0
		6:
			if _cool <= 0.0:
				_mark("retour", world)
				phase = 7


func _mark(tag: String, world: Node) -> void:
	log_lines.append("%s=%.2f/r%d" % [tag, world.field.energy, int(world.field.radius())])
