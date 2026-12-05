extends Node
## Work posts (--bot=work, host, classic map). Two runs on the same world:
## run 1 (fresh): place a post, put a gatherer and a hunter to work, collect, release, reassign, save.
## run 2 (loaded, --offline-skew): the workers are back at the post and produced during the absence.

var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _t := 0.0
var _step := 0
var _post: Structure


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_t += delta
	if _step == 0 and _t > 1.5:
		_step = -1
		if world.posts().is_empty():
			_run1_start(world, me)
		else:
			_run2(world)
	elif _step == 1 and _t > 4.0:
		_step = 2
		_run1_end(world, me)
		me.position = world.ship_position() + Vector2(world.build_radius() + 200.0, 0)
		_t = 0.0
	elif _step == 2 and _t > 1.5:
		_step = -1
		_log("field_mode", world.field.mode_name())   # workers at the post, nobody at the ship


func _run1_start(world: Node, me: Player) -> void:
	for f in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1).normalized(), Vector2(-1, 1).normalized()]:
		if world.posts().is_empty():
			me.facing = f
			me.request_place("poste_travail")
	if world.posts().is_empty():
		_log("placed", false)
		return
	_post = world.posts()[0]
	for sp in [&"plateosaurus", &"coelophysis", &"plateosaurus", &"eoraptor"]:
		var d: Dino = world.spawn_wild(sp, me.position + Vector2(-20, 10))
		d.become_tamed(me.peer_id, DinoRecord.create(sp, me.stable_id))
		d.set_order(Dino.Order.FOLLOW)
	me.request_post("assign")
	_log("workers", world.workers_of(_post).size())   # 3 max
	_step = 1
	_t = 0.0


func _run1_end(world: Node, me: Player) -> void:
	_log("stock_live", WorkRules.stock_total(_post.stock) > 0)
	var before := me.inventory.items.duplicate()
	me.request_post("take")
	var gained := 0
	for k in me.inventory.items:
		gained += me.inventory.count(k) - int(before.get(k, 0))
	_log("collected", gained > 0)
	_log("stock_after_take", WorkRules.stock_total(_post.stock))
	me.request_post("release")
	_log("workers_after_release", world.workers_of(_post).size())
	me.request_post("assign")
	_log("workers_again", world.workers_of(_post).size())
	world.save_world()


func _run2(world: Node) -> void:
	_post = world.posts()[0]
	_log("workers_back", world.workers_of(_post).size())
	_log("stock_offline", WorkRules.stock_total(_post.stock))
	_log("report", "guarded" if world._away_report.any(func(l): return l.contains("gardé")) else "none")
