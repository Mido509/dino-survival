extends Node
## Journal and lab (--bot=codex, host at the ship). First run: observation, flora, kill sample, lab analysis,
## refusals, lab upgrade, boss analysis left running in the save. Second run (--offline-skew): the lab
## finished while nobody was here.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _codex_run := 1
var _t := 0.0
var _step := 0
var _prey: Dino


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	var c: Codex = world.codex
	_t += delta
	match _step:
		0:
			if _t < 1.0:
				return
			_step = -1
			if me.inventory.count("echantillon_coelophysis") == 0:
				# second run: only check what the lab did during the absence
				_codex_run = 2
				_log("boss_done_offline", c.level("postosuchus") == Codex.COMPLETE and not c.busy())
				_log("module_saved", world.field.installed.has("labo_avance"))
				_step = 9
				return
			var e0: float = world.field.energy
			me.request_lab("analyse", "echantillon_coelophysis")
			_log("lab_busy", c.busy())
			_log("energy_paid", is_equal_approx(e0 - world.field.energy, c.cost_of(false)))
			_log("sample_used", me.inventory.count("echantillon_coelophysis") == 0)
			me.request_lab("analyse", "echantillon_eoraptor")
			_log("one_at_a_time", me.inventory.count("echantillon_eoraptor") == 1)
			world._tick_lab(1000.0)
			_log("lab_complete", c.level("coelophysis") == Codex.COMPLETE and not c.busy())
			world.field.energy = 100.0
			me.request_lab("analyse", "echantillon_postosuchus")
			_log("boss_needs_module", me.inventory.count("echantillon_postosuchus") == 1 and not c.busy())
			me.request_lab("install", "module_labo")
			_log("lab_upgraded", c.lab_level == 2 and me.inventory.count("module_labo") == 0 and world.field.installed.has("labo_avance"))
			world.codex_harvested("fougere")
			world.codex_harvested("rocher")
			_log("flora", c.level("flore:fougere") == Codex.COMPLETE and c.level("flore:rocher") == 0)
			world.codex_tamed("plateosaurus")
			_log("tamed_complete", c.level("plateosaurus") == Codex.COMPLETE)
			world.spawn_wild(&"eoraptor", me.position + Vector2(40, 0))
			_prey = world.spawn_wild(&"herrerasaurus", me.position + Vector2(-60, 0))
			_t = 0.0
			_step = 1
		1:
			if _t < 4.0:
				return
			_log("observed", c.level("eoraptor") == Codex.OBSERVED)
			if is_instance_valid(_prey):
				_prey.take_hit(10000.0, me)
			_t = 0.0
			_step = 2
		2:
			if _t < 0.5:
				return
			_log("kill_sample", me.inventory.count("echantillon_herrerasaurus") == 1)
			me.request_lab("analyse", "echantillon_postosuchus")
			_log("boss_lab_started", c.busy())
			world.save_world()
			_step = 9
