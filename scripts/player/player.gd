class_name Player
extends CharacterBody2D
## Player avatar. Simulated on the host only; clients send their input.

const SPEED := 90.0
const ATTACK_RANGE := 22.0
const ATTACK_DAMAGE := 8.0
const ATTACK_COOLDOWN := 0.4
const CAPTURE_RANGE := 26.0
const PEER_COLORS := [Color(0.3, 0.6, 1.0), Color(1.0, 0.5, 0.2), Color(0.7, 0.4, 1.0), Color(1.0, 0.9, 0.3)]

var peer_id := 1
var stable_id := ""
var facing := Vector2.DOWN
var input_dir := Vector2.ZERO
var health: HealthComponent
var _attack_cd := 0.0
var _flash := 0.0
## Last wild dino hit by this player: allies with the ATTACK order go for it.
var assist_target: Node2D
var ally_order: Dino.Order = Dino.Order.FOLLOW


func setup(pid: int, sid: String) -> Player:
	peer_id = pid
	stable_id = sid
	name = "P%d" % pid
	return self


func _ready() -> void:
	add_to_group("players")
	collision_layer = 1
	collision_mask = 1
	health = HealthComponent.new()
	health.name = "Health"
	health.max_health = 100.0
	add_child(health)
	health.health_changed.connect(func(_c, _m): queue_redraw())
	health.knocked_out.connect(_on_down)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for p in [".:position", ".:facing", "Health:current_health"]:
		cfg.add_property(NodePath(p))
		cfg.property_set_replication_mode(NodePath(p), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	add_child(sync)


const RESPAWN_DELAY := 3.0
var _down_t := 0.0


func _on_down(_source: int) -> void:
	if not multiplayer.is_server():
		return
	_down_t = RESPAWN_DELAY
	input_dir = Vector2.ZERO
	get_tree().get_first_node_in_group("world").notify.rpc("J%d est à terre, retour au vaisseau" % peer_id)


func is_local() -> bool:
	return multiplayer.has_multiplayer_peer() and peer_id == multiplayer.get_unique_id()


func _physics_process(delta: float) -> void:
	if is_local():
		var bot := get_tree().get_first_node_in_group("bot")
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if bot:
			dir = bot.wanted_dir
		_send_input(dir)
		if Input.is_action_just_pressed("attack"):
			request_attack()
		if Input.is_action_just_pressed("capture"):
			request_capture()
		if Input.is_action_just_pressed("order"):
			request_next_order()
	if multiplayer.is_server():
		if _down_t > 0.0:
			_down_t -= delta
			if _down_t <= 0.0:
				position = get_tree().get_first_node_in_group("world").ship_position()
				health.current_health = health.max_health
			return
		_attack_cd = maxf(0.0, _attack_cd - delta)
		velocity = input_dir * SPEED
		if input_dir != Vector2.ZERO:
			facing = input_dir.normalized()
		move_and_slide()
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _send_input(dir: Vector2) -> void:
	if multiplayer.is_server():
		input_dir = dir
	else:
		_server_input.rpc_id(1, dir)


func request_attack() -> void:
	if multiplayer.is_server():
		_do_attack()
	else:
		_server_attack.rpc_id(1)


func request_capture() -> void:
	if multiplayer.is_server():
		_do_capture()
	else:
		_server_capture.rpc_id(1)


func request_next_order() -> void:
	if multiplayer.is_server():
		_do_next_order()
	else:
		_server_order.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_order() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_next_order()


func _do_next_order() -> void:
	ally_order = ((ally_order + 1) % 3) as Dino.Order
	for d in get_tree().get_nodes_in_group("dinos"):
		if (d as Dino).owner_peer == peer_id:
			(d as Dino).set_order(ally_order)
	var names := ["suivre", "attaquer ma cible", "rester ici"]
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "Ordre : " + names[ally_order])
	_sync_order.rpc(ally_order)


@rpc("authority", "call_local", "reliable")
func _sync_order(o: int) -> void:
	ally_order = o as Dino.Order


@rpc("any_peer", "unreliable_ordered")
func _server_input(dir: Vector2) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		input_dir = dir.limit_length(1.0)


@rpc("any_peer", "reliable")
func _server_attack() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_attack()


@rpc("any_peer", "reliable")
func _server_capture() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_capture()


func is_down() -> bool:
	return health != null and health.is_down()


func _do_attack() -> void:
	if _attack_cd > 0.0 or is_down():
		return
	_attack_cd = ATTACK_COOLDOWN
	_show_attack.rpc()
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed():
			continue
		var to := dino.global_position - global_position
		if to.length() <= ATTACK_RANGE and (to.length() < 6.0 or facing.dot(to.normalized()) > 0.3):
			dino.take_hit(ATTACK_DAMAGE, self)
			assist_target = dino


func _do_capture() -> void:
	if is_down():
		return
	# target the dino in range with the best capture chance (ties: the nearest)
	var best: Dino = null
	var best_score := -1.0
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		var dist := dino.global_position.distance_to(global_position)
		if dino.is_tamed() or dist > CAPTURE_RANGE:
			continue
		var score := dino.capture.chance_with(&"lasso", 1.0) * 1000.0 - dist
		if score > best_score:
			best = dino
			best_score = score
	var world := get_tree().get_first_node_in_group("world")
	if best == null:
		world.notify.rpc_id(peer_id, "Aucun dino à portée")
		return
	var chance := best.capture.chance_with(&"lasso", 1.0)
	var record := best.capture.try_capture(&"lasso", 1.0, stable_id)
	if record:
		best.become_tamed(peer_id, record)
		world.notify.rpc("%s capturé par J%d !" % [best.species.display_name, peer_id])
	else:
		world.notify.rpc_id(peer_id, "Raté (%d %%). Affaiblis-le encore." % roundi(chance * 100.0))


@rpc("authority", "call_local", "reliable")
func _show_attack() -> void:
	_flash = 0.15


func _draw() -> void:
	var col: Color = PEER_COLORS[0] if peer_id == 1 else PEER_COLORS[1 + peer_id % 3]
	draw_rect(Rect2(-5, -8, 10, 14), col)
	draw_rect(Rect2(-5, -8, 10, 14), Color.BLACK, false, 1.0)
	draw_line(Vector2.ZERO, facing * 9.0, Color.WHITE, 1.0)
	if _flash > 0.0:
		draw_arc(Vector2.ZERO, ATTACK_RANGE, facing.angle() - 0.9, facing.angle() + 0.9, 8, Color(1, 1, 1, 0.8), 1.0)
	if health:
		draw_rect(Rect2(-8, -13, 16, 2), Color(0.2, 0, 0))
		draw_rect(Rect2(-8, -13, 16 * health.ratio(), 2), Color(0.3, 1, 0.3))
