extends Node
## Scripted player used by the headless network test (--bot).
## Phase 1: weaken then capture a peaceful dino.
## Phase 2: switch allies to the ATTACK order and fight an aggressive dino with them.

var wanted_dir := Vector2.ZERO
var _target: Dino
var _cool := 0.0
var _phase := 1
var _ordered := false


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_cool -= delta
	if _phase == 1 and _count_mine(me) >= 1:
		_phase = 2
		_target = null
	if _phase == 2 and not _ordered:
		me.request_next_order()   # FOLLOW -> ATTACK
		_ordered = true
	if _target == null or not is_instance_valid(_target) or _target.is_tamed():
		_target = _pick(me, _phase == 2)
		if _target == null:
			wanted_dir = Vector2.ZERO
			return
	var to := _target.global_position - me.global_position
	if Engine.get_physics_frames() % 90 == 0:
		print("BOT phase=%d target=%s dist=%.0f hp=%.2f my_hp=%.0f" % [_phase, _target.name, to.length(), _target.health.ratio(), me.health.current_health])
	if _target.health.ratio() <= 0.35 and _phase == 1 and to.length() <= 22.0 and _cool <= 0.0:
		_cool = 0.45
		me.request_capture()
	if to.length() > 16.0:
		wanted_dir = to.normalized()
		return
	wanted_dir = to.normalized() * 0.01   # face it, stay in place
	if _cool > 0.0:
		return
	_cool = 0.45
	if _target.health.ratio() > 0.35:
		me.request_attack()
	elif _phase == 1:
		me.request_capture()


func _count_mine(me: Player) -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("dinos"):
		if (d as Dino).owner_peer == me.peer_id:
			n += 1
	return n


func _pick(me: Player, aggressive: bool) -> Dino:
	var best: Dino = null
	var best_d := INF
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed() or dino.species.aggressive != aggressive:
			continue
		var dist := dino.global_position.distance_to(me.global_position)
		if dist < best_d:
			best = dino
			best_d = dist
	return best
