extends Node
## Trias fauna (--bot=fauna, host, structured map, spawned by a river). Swimmers stay in the water,
## rivers get their swimmers, hidden species only show up at their time and place.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _fauna := true
var _t := 0.0
var _step := 0
var _swimmer: Dino


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null or world.biomes.gen == null:
		return
	_t += delta
	match _step:
		0:
			if _t < 1.0:
				return
			_step = -1
			var water := Vector2.INF
			for r in range(1, 20):
				for a in 16:
					var pos: Vector2 = me.position + Vector2.from_angle(a * TAU / 16.0) * r * 32.0
					if water == Vector2.INF and world.biomes.is_water(pos) and world.biomes.is_water(pos + Vector2(32, 0)) and world.biomes.is_water(pos - Vector2(32, 0)):
						water = pos
			_log("water_found", water != Vector2.INF)
			if water == Vector2.INF:
				return
			_swimmer = world.spawn_wild(&"metoposaurus", water)
			var c: Clock = world.clock
			var day := float(Clock.data()["day_seconds"])
			c.t = day * 0.01
			var dawn_ok: bool = world.hidden_time_ok("aube")
			c.t = day * 0.5
			_log("hidden_time", dawn_ok and not world.hidden_time_ok("aube") and not world.hidden_time_ok("pluie") and world.hidden_time_ok("plateau"))
			_log("hidden_place", world.hidden_place_ok("aube", water) and not world.hidden_place_ok("aube", me.position))
			var g: MapGen = world.biomes.gen
			var plateau := false
			for st in g.settlements:
				if st["people"] == "resonants":
					for i in 400:
						var cc: Vector2i = st["cell"] + Vector2i(randi_range(-35, 35), randi_range(-35, 35))
						if world.hidden_place_ok("plateau", g.world_of(cc)):
							plateau = true
							break
			_log("plateau_spot", plateau)
			# a hidden species does not show up out of its time
			c.t = day * 0.5
			for i in 50:
				world._spawn_hidden(me, RandomNumberGenerator.new())
			var tany: bool = world.dinos_root.get_children().any(func(d): return d.species_id == &"tanystropheus")
			_log("no_hidden_at_noon", not tany)
			c.t = day * 0.01   # dawn: Tanystropheus comes to the river
			for i in 80:
				world._spawn_hidden(me, RandomNumberGenerator.new())
			var at_dawn: bool = world.dinos_root.get_children().any(func(d): return d.species_id == &"tanystropheus" and world.biomes.is_water(d.position))
			_log("hidden_at_dawn", at_dawn)
			c.t = day * 0.5
			_t = 0.0
			_step = 1
		1:
			if _t < 4.0:
				return
			_log("swimmer_in_water", is_instance_valid(_swimmer) and world.biomes.is_water(_swimmer.position))
			world._spawn_habitat(me, [me] as Array[Node2D], RandomNumberGenerator.new(), "water_species", "water_per_player", SpeciesData.Habitat.WATER)
			var n: int = 0
			for d in world.dinos_root.get_children():
				if (d as Dino).species.habitat == SpeciesData.Habitat.WATER and world.biomes.is_water((d as Dino).position):
					n += 1
			_log("rivers_have_swimmers", n >= 2)
			_step = 9
