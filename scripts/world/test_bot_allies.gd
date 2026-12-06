extends Node
## Allies scenario (--bot=allies, host, no godmode). A weakened Coelophysis is tamed and gets
## enough health to fight (#185). Knocked out, it rests in the ship and comes back by itself,
## twice as fast with the infirmary.

var report_tag := "ALLIES"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _ally: Dino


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
	if _t < 0.5:
		return
	_t = 0.0
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			me.position = ship + Vector2(60, 40)
			_ally = world.spawn_wild(&"coelophysis", me.position + Vector2(30, 0))
		1:
			_ally.health.current_health = _ally.health.max_health * 0.1   # weakened by the player
			_ally.become_tamed(me.peer_id, DinoRecord.create(&"coelophysis", me.stable_id))
			_log("tame_ratio", snappedf(_ally.health.ratio(), 0.01))
			_log("fights_at_once", _ally.health.ratio() >= Dino.ALLY_RETREAT)
			var t0: float = world.ko_recovery_time()
			world.field.installed["infirmerie"] = true
			var t1: float = world.ko_recovery_time()
			world.field.installed.erase("infirmerie")
			_log("ko_time", int(t0))
			_log("infirmary_halves", is_equal_approx(t1 * 2.0, t0))
			_ally.health.apply_damage(100000.0, 0)   # knocked out
		2:
			var rec: DinoRecord = null
			for r in world.ship_storage:
				if r.species_id == &"coelophysis":
					rec = r
			_log("in_ship", rec != null and rec.stasis == "ko")
			_log("not_back_yet", world.dinos_root.get_children().filter(func(d): return (d as Dino).is_tamed()).is_empty())
			if rec:
				rec.ko_left = 0.2   # fast-forward the rest
		3, 4:
			pass
		5:
			var back: Array = world.dinos_root.get_children().filter(func(d): return (d as Dino).is_tamed() and not d.is_queued_for_deletion())
			_log("back", back.size())
			if back.size() == 1:
				var d := back[0] as Dino
				_log("back_full", is_equal_approx(d.health.ratio(), 1.0))
				_log("back_at_ship", d.global_position.distance_to(ship) < 80.0)
				_log("waits", d.order == Dino.Order.STAY)
			_log("storage_empty", world.ship_storage.is_empty())
			# a recovery that ends while the owner is away keeps the dino in the ship
			var rec2 := DinoRecord.create(&"eoraptor", "someone_else")
			rec2.stasis = "ko"
			rec2.ko_left = 0.1
			world.store_in_ship(rec2)
		7:
			var r2: DinoRecord = world.ship_storage.back() if not world.ship_storage.is_empty() else null
			_log("away_waits", r2 != null and r2.stasis == "owner_away")
			# save round trip keeps the rest timer
			var r3 := DinoRecord.create(&"eoraptor", "x")
			r3.stasis = "ko"
			r3.ko_left = 42.0
			_log("save_keeps_timer", is_equal_approx(DinoRecord.from_dict(r3.to_dict()).ko_left, 42.0))
	_step += 1
