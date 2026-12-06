class_name MiniBoss
extends Dino
## Mini-boss (#223): a stronger form of an existing species, in a fixed lair (data/fauna.json, minibosses).
## - reine: Coelophysis queen. Her pack comes back as long as she lives. Unlocks the studded leather armour.
## - fasolasuchus: old Fasolasuchus by a ford. Dives and comes up elsewhere, its bites throw you down.
## - plateosaurus: ancient Plateosaurus with its herd. Charges if the herd is threatened; spared, it can be tamed
##   (the herbivore brew) and becomes a unique, faster mount.

var kind := ""
var def := {}
var _pack_t := 0.0
var _dive_t := 0.0
var _under_t := 0.0
var _knock_next := false
## Plateosaurus: someone hit it or its herd. It no longer lets itself be tamed.
var provoked := false

## Dives done (debug / tests).
static var dives := 0


static func defs() -> Dictionary:
	return GameData.fauna().get("minibosses", {})


func _ready() -> void:
	def = defs().get(kind, {})
	_elite_def = def   # health / speed / damage / scale / tint multipliers, same as an elite
	super._ready()
	health.max_health = roundf(species.max_health * float(def.get("health", 1.0)))
	health.current_health = health.max_health
	var t: Array = def.get("tint", [1, 1, 1])
	_base_tint = Color(t[0], t[1], t[2])
	add_to_group("minibosses")
	_dive_t = float(def.get("dive_every", 0))


func shown_name() -> String:
	return Lang.t(String(def.get("name", species.display_name)))


func is_mini() -> bool:
	return true


func can_be_tamed() -> bool:
	return kind == "plateosaurus" and not provoked


func fights_back() -> bool:
	return species.aggressive or provoked


func mount_speed_mult() -> float:
	return float(def.get("mount_speed", 1.0))


func take_hit(amount: float, from: Node2D, knockback: Vector2 = Vector2.ZERO, piercing := false) -> void:
	if _under_t > 0.0:
		return   # under water: out of reach
	if kind == "plateosaurus" and not is_tamed():
		provoked = true
	super.take_hit(amount, from, knockback * 0.3, piercing)


func _on_group_threat(threat: Node2D) -> void:
	if kind == "plateosaurus" and not is_tamed():
		provoked = true   # charges when its herd is threatened
	super._on_group_threat(threat)


func become_tamed(peer: int, rec: DinoRecord) -> void:
	var first := not rec.traits.has(StringName("mini_" + kind))   # not when it comes back from the ship
	if first:
		rec.traits.append(StringName("mini_" + kind))
	if rec.nickname == "":
		rec.nickname = shown_name()
	super.become_tamed(peer, rec)
	var world := get_tree().get_first_node_in_group("world")
	if first and world and multiplayer.is_server():
		world.on_miniboss_done(kind, false)


func _physics_process(delta: float) -> void:
	if multiplayer.is_server() and not is_tamed():
		match kind:
			"reine":
				_tick_pack(delta)
			"fasolasuchus":
				if _tick_dive(delta):
					return
			"plateosaurus":
				pass
	super._physics_process(delta)


## Plateosaurus: a provoked one runs at its foe.
func _speed_mult() -> float:
	if kind == "plateosaurus" and provoked and _target != null:
		return float(def.get("charge_speed", 1.0))
	return super._speed_mult()


## Queen: tops her pack up, one at a time.
func _tick_pack(delta: float) -> void:
	_pack_t -= delta
	if _pack_t > 0.0:
		return
	_pack_t = float(def.get("pack_every", 10))
	var world := get_tree().get_first_node_in_group("world")
	var alive := 0
	for d in get_tree().get_nodes_in_group("dinos"):
		if (d as Dino).group_id == group_id and d != self and not d.is_queued_for_deletion() and not (d as Dino).is_tamed():
			alive += 1
	if alive < int(def.get("pack", 4)):
		var m: Dino = world.spawn_wild(species_id, global_position + Vector2.from_angle(randf() * TAU) * randf_range(30, 60))
		m.group_id = group_id
		m._leader = self
		m._target = _target


## Old Fasolasuchus: now and then, while fighting, goes under and comes up near its prey.
## Returns true while it is under water (nothing else to do).
func _tick_dive(delta: float) -> bool:
	if _under_t > 0.0:
		_under_t -= delta
		if _under_t <= 0.0:
			_surface()
		return true
	if _target == null or not is_instance_valid(_target):
		return false
	_dive_t -= delta
	if _dive_t <= 0.0:
		_dive_t = float(def.get("dive_every", 9))
		_under_t = float(def.get("dive_time", 1.5))
		dives += 1
		collision_layer = 0
		_set_under.rpc(true)
		return true
	return false


func _surface() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var aim: Vector2 = _target.global_position if is_instance_valid(_target) else global_position
	var best := aim + Vector2.from_angle(randf() * TAU) * 60.0
	if world and world.biomes:
		for i in 24:   # comes out of the water if there is some nearby, else from the mud of the bank
			var p := aim + Vector2.from_angle(i * TAU / 24.0) * randf_range(50, 90)
			if world.biomes.is_water(p):
				best = p
				break
	global_position = best
	collision_layer = 2
	_knock_next = true
	_attack_cd = 0.0
	_set_under.rpc(false)


@rpc("authority", "call_local", "reliable")
func _set_under(under: bool) -> void:
	visible = not under


## The bite that follows a dive (and every bite of the old Fasolasuchus) throws the player down.
func _on_bite(target: Node2D) -> void:
	if kind == "fasolasuchus" and target is Player:
		var to := (target.global_position - global_position).normalized()
		(target as Player).push(to * float(def.get("knockback", 260)) * (1.5 if _knock_next else 1.0), float(def.get("stun", 0.6)))
		_knock_next = false


func _on_down(source: int) -> void:
	if not multiplayer.is_server():
		return
	if is_tamed():
		super._on_down(source)
		return
	var world := get_tree().get_first_node_in_group("world")
	if world:
		var killer := _find_player(source)
		if killer:
			killer.give("viande", 1 + int(species.max_health / 40.0))
			world.codex_sample_drop(String(species_id), killer)
		world.on_miniboss_done(kind, true)
	queue_free()
