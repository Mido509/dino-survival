extends Node
## Mini-bosses (--bot=minibosses, host, godmode, --give=breuvage_herbivore:2) (#223).
## Lairs found on the map; the queen's pack comes back, her death unlocks the studded armour;
## the old Fasolasuchus dives and throws down, gives the ancient heart; the ancient Plateosaurus
## can be tamed when spared, not once its herd was threatened.

var report_tag := "MINI"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _m: MiniBoss


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _group(world: Node, m: Dino) -> Array:
	return world.dinos_root.get_children().filter(func(d): return d != m and (d as Dino).group_id == m.group_id and not d.is_queued_for_deletion())


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	match _step:
		0:
			var l: Dictionary = world.lairs()
			_log("lairs", l.size())
			var g: MapGen = world.biomes.gen
			_log("lair_kinds_ok", l.has("reine") and world.lair_cell_ok("arid", Vector2i(l["reine"]) / MapGen.CELL)
				and l.has("fasolasuchus") and world.lair_cell_ok("ford", Vector2i(l["fasolasuchus"]) / MapGen.CELL)
				and l.has("plateosaurus") and world.lair_cell_ok("dense", Vector2i(l["plateosaurus"]) / MapGen.CELL))
			me.position = l["reine"] + Vector2(300, 0)
		1, 2:
			pass   # the lair tick spawns the queen
		3:
			_m = world.miniboss_alive("reine")
			_log("queen_appears", _m != null)
			if _m == null:
				_step = 99
				return
			var coelo: SpeciesData = load("res://data/species/coelophysis.tres")
			_log("queen_hp", int(_m.health.max_health) == int(coelo.max_health * 4.0))
			var pack := _group(world, _m)
			_log("queen_pack", pack.size())
			for d in pack:
				d.queue_free()
			_m._pack_t = 0.0
		4:
			_log("pack_returns", _group(world, _m).size() >= 1)
			_log("studded_locked", not world.recipe_unlocked("armure_cuir_cloute"))
			_m.take_hit(100000.0, me)
		5, 6:
			pass
		7:
			_log("studded_unlocked", world.recipe_unlocked("armure_cuir_cloute"))
			_log("queen_gone", world.miniboss_alive("reine") == null)
			_log("trophy", me.inventory.count("trophee_elite"))
			# fasolasuchus
			me.position = world.lairs()["fasolasuchus"] + Vector2(200, 0)
			_m = world.spawn_miniboss("fasolasuchus")
			_m.position = me.position + Vector2(80, 0)
			_m._target = me
			_m._dive_t = 0.0
		8:
			_log("dives", MiniBoss.dives >= 1 and not _m.visible)
			var hp := _m.health.current_health
			_m.take_hit(50.0, me)
			_log("untouchable_under", is_equal_approx(_m.health.current_health, hp))
		9, 10, 11:
			pass
		12:
			_log("surfaces", _m.visible and _m.global_position.distance_to(me.global_position) < 140.0)
			_m._on_bite(me)
			_log("thrown_down", me._stun_t > 0.0 and me._push_v.length() > 100.0)
			_m.take_hit(100000.0, me)
		13:
			_log("ancient_heart", me.inventory.count("coeur_ancien"))
			_log("iron", me.inventory.count("minerai_fer"))
			# plateosaurus: threatened herd, then spared
			me.position = world.lairs()["plateosaurus"] + Vector2(150, 0)
			_m = world.spawn_miniboss("plateosaurus")
			var herd := _group(world, _m)
			_log("herd", herd.size())
			_log("tameable_spared", _m.can_be_tamed())
			if not herd.is_empty():
				(herd[0] as Dino).take_hit(1.0, me)
			_log("wary_when_threatened", _m.provoked and not _m.can_be_tamed())
			_m.queue_free()
			for d in herd:
				d.queue_free()
		14:
			_m = world.spawn_miniboss("plateosaurus")
			_m.position = me.position + Vector2(20, 0)
		15:
			me._do_capture()
			for i in 5:
				if not _m.is_tamed():
					me.inventory.add("breuvage_herbivore", 1)
					me._do_capture()
			_log("tamed", _m.is_tamed())
			_log("unique_mount", _m.is_tamed() and is_equal_approx(_m.mount_speed_mult(), 1.2) and _m.record.traits.has(&"mini_plateosaurus"))
			_log("never_again", world.bosses_defeated.has("plateosaurus_ancien"))
	_step += 1
