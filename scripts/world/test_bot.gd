extends Node
## Scripted player used by the headless network test (--bot). Plays the whole first loop:
## 0. gather 2 ferns + 1 horsetail, craft the herb brew
## 1. tame a peaceful herbivore with it
## 2. switch allies to the ATTACK order and fight an aggressive dino with them

var wanted_dir := Vector2.ZERO
var phase := 0
var _cool := 0.0
var _ordered := false
## Peaceful: stop after taming (no fight), for tests that must not depend on combat luck.
var peaceful := false


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null:
		return
	_cool -= delta
	var inv: Dictionary = me.inv_view
	match phase:
		0:
			if int(inv.get("breuvage_herbivore", 0)) > 0:
				phase = 1
			elif int(inv.get("fougere", 0)) >= 2 and int(inv.get("prele", 0)) >= 1:
				var to_station := BotUtil.go_to_station(me, world, "alchimie", "table_alchimie")
				if to_station == Vector2.INF:
					wanted_dir = Vector2.ZERO
				elif to_station != Vector2.ZERO:
					wanted_dir = to_station
				else:
					wanted_dir = Vector2.ZERO
					if _cool <= 0.0:
						_cool = 0.5
						me.request_craft(2)
			else:
				var need := "fougere" if int(inv.get("fougere", 0)) < 2 else "prele"
				_go_and_hit(me, _nearest_node(me, need), 10.0)
		1:
			if _count_mine(me) >= 1:
				phase = 2
				return
			if int(inv.get("breuvage_herbivore", 0)) == 0:
				phase = 0   # the brew was spat out (10 %): make another one
				return
			var d := _nearest_dino(me, false)
			if d and d.global_position.distance_to(me.global_position) <= 20.0:
				wanted_dir = Vector2.ZERO
				if _cool <= 0.0:
					_cool = 0.5
					me.request_capture()
			elif d:
				wanted_dir = (d.global_position - me.global_position).normalized()
		2:
			if peaceful:
				# go home and wait in the ship's safe zone
				var home: Vector2 = world.ship_position() - me.global_position
				wanted_dir = home.normalized() if home.length() > 20.0 else Vector2.ZERO
				return
			if not _ordered:
				me.request_next_order()   # FOLLOW -> ATTACK
				_ordered = true
			var e := _nearest_dino(me, true)
			if e and e.health.ratio() > 0.35:
				_go_and_hit(me, e, 16.0)
			else:
				wanted_dir = Vector2.ZERO


func _go_and_hit(me: Player, t: Node2D, reach: float) -> void:
	if t == null:
		wanted_dir = Vector2.ZERO
		return
	var to := t.global_position - me.global_position
	if to.length() > reach:
		wanted_dir = to.normalized()
		return
	wanted_dir = to.normalized() * 0.01   # face it
	if _cool <= 0.0:
		_cool = 0.45
		me.request_attack()


func _nearest_node(me: Player, kind: String) -> ResourceNode:
	var best: ResourceNode = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("resource_nodes"):
		var node := n as ResourceNode
		if node.kind != kind or node.depleted:
			continue
		var d := node.global_position.distance_to(me.global_position)
		if d < best_d:
			best = node
			best_d = d
	return best


func _nearest_dino(me: Player, aggressive: bool) -> Dino:
	var best: Dino = null
	var best_d := INF
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed() or dino.species.aggressive != aggressive:
			continue
		if not aggressive and not (dino.species.peaceful_taming() and dino.species.tameable):
			continue   # the bot carries a herbivore brew
		var dist := dino.global_position.distance_to(me.global_position)
		if dist < best_d:
			best = dino
			best_d = dist
	return best


func _count_mine(me: Player) -> int:
	var n := 0
	for d in get_tree().get_nodes_in_group("dinos"):
		if (d as Dino).owner_peer == me.peer_id:
			n += 1
	return n
