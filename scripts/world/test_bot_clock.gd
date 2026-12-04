extends Node
## Day, night and seasons (--bot=clock, host). Night spawn weights and night-only species, predators
## spotting from further at night, rain only in the wet season, clock kept in the save.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _clock_run := 1
var _t := 0.0
var _step := 0
var _pred: Dino


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null:
		return
	var c: Clock = world.clock
	var day := float(Clock.data()["day_seconds"])
	_t += delta
	match _step:
		0:
			if _t < 1.0:
				return
			_step = -1
			if c.day_index() == 4:
				_clock_run = 2
				_log("saved", c.season()["id"] == "humide")
				return
			var base := {"coelophysis": 1.0, "plateosaurus": 1.0}
			c.t = day * 0.5
			var wd: Dictionary = world.spawn_weights(base)
			c.t = day * 0.85
			var wn: Dictionary = world.spawn_weights(base)
			_log("night_predators", wn["coelophysis"] > wd["coelophysis"] and wn["plateosaurus"] < wd["plateosaurus"])
			var sp: SpeciesData = load("res://data/species/coelophysis.tres")
			sp.activity = SpeciesData.Activity.NIGHT
			c.t = day * 0.5
			var only_night_day: bool = not world.spawn_weights(base).has("coelophysis")
			c.t = day * 0.85
			_log("night_only_species", only_night_day and world.spawn_weights(base).has("coelophysis"))
			sp.activity = SpeciesData.Activity.ALWAYS
			# a predator 75 px away: ignores the player by day, spots them at night
			world.field.set_level(0)
			c.t = day * 0.5
			_pred = world.spawn_wild(&"coelophysis", me.position + Vector2(75, 0))
			_t = 0.0
			_step = 1
		1:
			if _t < 0.5:
				return
			_log("day_ignores", _pred._target == null)
			c.t = day * 0.85
			_t = 0.0
			_step = 2
		2:
			if _t < 0.5:
				return
			_log("night_spots", _pred._target == me)
			_pred.queue_free()
			c.t = day * 0.3   # dry season
			c.raining = true
			_t = 0.0
			_step = 3
		3:
			if _t < 0.3:
				return
			_log("no_rain_dry", not c.raining)
			c.t = day * 3.3   # wet season, day 4
			world.save_world()
			_step = 9
