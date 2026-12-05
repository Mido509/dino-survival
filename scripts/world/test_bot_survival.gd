extends Node
## Hunger and camp fire scenario (--bot=survival, with
## --give=feu_camp:1,viande:4,prele:2). Host only, no godmode.
## Far from the ship the camp fire is placed (not zoned), meals are cooked there,
## eating fills the hunger, raw meat hurts, an empty stomach drains health.

var report_tag := "SURVIVAL"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _hp := 0.0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 1.5:
		return
	_t = 0.0
	match _step:
		0:
			me.position = world.ship_position() + Vector2(world.build_radius() + 300.0, 0)
			_log("hunger_start", roundi(me.hunger))
		1:
			# a free spot (no tree or rock where the fire goes), still outside the build zone
			var base: Vector2 = me.position
			for i in 200:
				var c := base + Vector2(randf_range(-200, 200), randf_range(-200, 200))
				if world.can_place_at(c + me.facing * 20.0) and world.can_place_at(c) and not world.in_build_zone(c):
					me.position = c
					break
			_log("zone_here", world.in_build_zone(me.position))
		2:
			me.request_place("feu_camp")
		3:
			_log("fire_placed", world.structures_root.get_children().filter(func(s): return s.kind == "feu_camp").size())
			_log("near_fire", world.near_station(me.position, "feu_camp"))
			me.request_craft(int(GameData.recipes()["viande_grillee"]["key"]))
			me.request_craft(int(GameData.recipes()["brochette_prele"]["key"]))
		4:
			_log("grilled", me.inventory.count("viande_grillee"))
			_log("skewer", me.inventory.count("brochette_prele"))
			me.hunger = 20.0
			me.request_eat("")
		5:
			_log("best_eaten", me.inventory.count("brochette_prele") == 0)
			_log("hunger_after_meal", roundi(me.hunger))
			_hp = me.health.current_health
			me.request_eat("viande")
		6:
			_log("raw_hurts", me.health.current_health < _hp)
			_log("raw_left", me.inventory.count("viande"))
			me.hunger = 0.0
			_hp = me.health.current_health
		7:
			_log("starving_hurts", me.health.current_health < _hp)
	_step += 1
