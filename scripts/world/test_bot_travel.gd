extends Node
## Getting around the big map (--bot=travel, host, structured map, with --give=charbon:10):
## sprint and stamina, passage stones (switch on, travel, saved), riding a tamed big herbivore.

var wanted_dir := Vector2.ZERO
var wanted_sprint := false
var log_lines: Array[String] = []
var _travel_run := true
var _t := 0.0
var _step := 0
var _p0 := Vector2.ZERO
var _e0 := 0.0
var _stone: Waystone
var _mount: Dino


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _next() -> void:
	_step += 1
	_t = 0.0


## Axis with the longest clear walk from the player (rays against walls, trees, huts), up to 300 px.
func _open_dir(me: Player) -> Vector2:
	var space := me.get_world_2d().direct_space_state
	var best := Vector2.RIGHT
	var best_d := -1.0
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var free := 300.0
		for side in [-5.0, 0.0, 5.0]:   # the player's width
			var off: Vector2 = d.orthogonal() * side
			var q := PhysicsRayQueryParameters2D.create(me.position + off, me.position + off + d * 300.0, 1, [me.get_rid()])
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				free = minf(free, (hit["position"] - (me.position + off)).length())
		if free > best_d:
			best_d = free
			best = d
	return best


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null or world.biomes.gen == null:
		return
	_t += delta
	match _step:
		0:   # walk one second, then sprint one second from the same spot
			if _t < 1.0:
				return
			_p0 = me.position
			wanted_dir = Vector2.LEFT
			_next()
		1:
			if _t < 1.0:
				return
			var walked := me.position.distance_to(_p0)
			me.position = _p0
			wanted_sprint = true
			_log("walk_px", int(walked))
			_next()
		2:
			if _t < 1.0:
				return
			var ran := me.position.distance_to(_p0)
			_log("sprint_faster", ran > 120.0)
			_log("stamina_used", me.stamina < Player.STAMINA_MAX - 10.0)
			wanted_dir = Vector2.ZERO
			wanted_sprint = false
			_next()
		3:   # passage stones: 4 of them, all asleep, one switches on when you walk up to it
			var stones: Array = world._waystones.get_children()
			_log("stones", stones.size())
			_log("asleep", world.waystones_on.is_empty())
			_stone = null
			for s in stones:
				if (s as Waystone).id != "arene":
					_stone = s
			me.position = _stone.position + Vector2(0, 20)
			_next()
		4:
			if _t < 1.2:
				return
			_log("switched_on", _stone.active and world.waystones_on.has(_stone.id))
			_e0 = world.field.energy
			me.request_travel("vaisseau")
			_next()
		5:
			if _t < 3.6:
				return
			_log("at_ship", world.near_ship(me.position))
			_log("energy_paid", snappedf(_e0 - world.field.energy, 0.1) >= 4.0)
			me.request_travel(_stone.id)   # from the ship console, back to the stone
			_next()
		6:
			if _t < 3.6:
				return
			_log("back_at_stone", me.position.distance_to(_stone.position) < 40.0)
			me.request_travel("arene")     # asleep: refused
			_log("asleep_refused", me._recall_t == 0.0)
			world.save_world()
			var era: Dictionary = SaveGame.read(world.world_name)["eras"][world.era_id]
			_log("saved_stone", Array(era.get("waystones_on", [])).has(_stone.id))
			# riding: a tamed Plateosaurus can be ridden, a tamed Coelophysis cannot
			var coel: Dino = world._spawn_tamed(DinoRecord.create(&"coelophysis", me.stable_id), me.position + Vector2(12, 0), Dino.Order.STAY, 80.0, me.peer_id)
			_log("coelophysis_no_saddle", not coel.can_carry(me.peer_id))
			coel.queue_free()
			_mount = world._spawn_tamed(DinoRecord.create(&"plateosaurus", me.stable_id), me.position + Vector2(10, 0), Dino.Order.FOLLOW, 200.0, me.peer_id)
			_next()
		7:
			if _t < 0.3:
				return
			me.request_mount()
			_log("needs_saddle", me.mount_name == "")   # no saddle carried: refused
			me.inventory.add("selle", 1)
			me.request_mount()
			_log("riding", me.mount_name == String(_mount.name))
			_p0 = me.position
			wanted_dir = _open_dir(me)
			_next()
		8:
			if _t < 1.0:
				return
			_log("ride_px", int(me.position.distance_to(_p0)))
			_log("ride_faster", me.position.distance_to(_p0) > 125.0)
			_log("mount_carries", _mount.position.distance_to(me.position) < 2.0)
			wanted_dir = Vector2.ZERO
			me.health.apply_damage(15.0, 0)
			_log("thrown_off", me.mount_name == "" and _mount.rider_peer == 0)
			me.request_mount()
			_log("back_in_saddle", me.mount_name != "")
			me.request_mount()
			_log("got_off", me.mount_name == "")
			_next()
