extends Node
## Ship hold and return anchor (--bot=home, host, with --give=bois:5,fibre:2,lance:1,balise_renvoi:1,ancre_retour:1 and --spawn-at far away).

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _t := 0.0
var _step := 0
var _e0 := 0.0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _log_once(k: String, v) -> void:
	for l in log_lines:
		if l.begins_with(k + "="):
			return
	_log(k, v)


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
			_step = -1   # never run this block twice, even if something below fails
			me.request_send_home()
			_log("hold_bois", world.ship_hold.count("bois"))
			_log("kept_lance", me.inventory.count("lance"))
			_log("beacon_used", me.inventory.count("balise_renvoi") == 0)
			me.request_send_home()   # no beacon left: refused
			_log("hold_bois_after_refusal", world.ship_hold.count("bois"))
			# no anchor: T does nothing
			me.inventory.remove("ancre_retour")
			me.request_recall()
			_log("needs_anchor", me._recall_t == 0.0)
			me.give("ancre_retour", 1)
			# recall interrupted by a hit
			me.request_recall()
			me.health.apply_damage(5.0, 0)
			_log("hit_cancels", me._recall_t == 0.0)
			# recall interrupted by moving
			me.request_recall()
			wanted_dir = Vector2.RIGHT
			_step = 1
			_t = 0.0
		1:
			if _t < 0.6:
				return
			_log("move_cancels", me._recall_t == 0.0)
			wanted_dir = Vector2.ZERO
			_e0 = world.field.energy
			me.request_recall()
			_step = 2
			_t = 0.0
		2:
			for d in world.dinos_root.get_children():   # a stray hit would cancel the 20 s anchor
				if not (d as Dino).is_tamed() and (d as Dino).position.distance_to(me.position) < 250.0:
					d.queue_free()
			if _t < 18.0:
				_log_once("not_yet", world.near_ship(me.position) == false) if _t > 10.0 else null
				return
			if _t < 20.6:
				return
			_log("at_ship", world.near_ship(me.position))
			_log("anchor_used", me.inventory.count("ancre_retour") == 0)
			_log("energy_paid", snappedf(_e0 - world.field.energy, 0.1) >= 5.0)
			me.request_hold("take", "bois")
			_log("took_bois", me.inventory.count("bois"))
			_log("hold_bois_left", world.ship_hold.count("bois"))
			world.save_world()
			_log("saved_hold_fibre", int(SaveGame.read(world.world_name)["hold"].get("fibre", 0)))
			_step = 3
