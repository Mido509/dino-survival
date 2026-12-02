extends Node
## Scripted player used by the headless network test (--bot).
## Walks to the nearest wild dino, weakens it, tries to capture it.

var wanted_dir := Vector2.ZERO
var _target: Dino
var _cool := 0.0


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_cool -= delta
	if _target == null or not is_instance_valid(_target) or _target.is_tamed():
		_target = _pick(me)
		if _target == null:
			wanted_dir = Vector2.ZERO
			return
	var to := _target.global_position - me.global_position
	if to.length() > 16.0:
		wanted_dir = to.normalized()
		return
	wanted_dir = to.normalized() * 0.01   # face it, stay in place
	if _cool > 0.0:
		return
	_cool = 0.45
	if _target.health.ratio() > 0.35:
		me.request_attack()
	else:
		me.request_capture()


func _pick(me: Player) -> Dino:
	var best: Dino = null
	var best_d := INF
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed() or dino.species.aggressive:
			continue
		var dist := dino.global_position.distance_to(me.global_position)
		if dist < best_d:
			best = dino
			best_d = dist
	return best
