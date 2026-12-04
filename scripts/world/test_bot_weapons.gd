extends Node
## Weapons scenario for headless tests (--bot=weapons, use with --give=...).
## 1. club an aggressive carnivore down to low health (never kills it)
## 2. craft the meat brew and tame it
## 3. let the new ally heal in the ship's safe zone (it was tamed almost K.O.)
## 4. switch to the bow and shoot another wild dino

var wanted_dir := Vector2.ZERO
var phase := 0
var _cool := 0.0
var _victim: Dino
var arrows_fired := 0
var club_kills := 0


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var me: Player = get_tree().get_first_node_in_group("world").local_player()
	if me == null:
		return
	_cool -= delta
	match phase:
		0:   # equip the club
			if me.equipped != "gourdin":
				if _cool <= 0.0:
					_cool = 0.2
					me.request_next_weapon()
			else:
				phase = 1
		1:   # club a carnivore down
			if _victim == null or not is_instance_valid(_victim):
				if _victim != null:
					club_kills += 1   # it died: the club failed its promise
				_victim = _nearest(me, true)
			if _victim == null:
				return
			if _victim.health.ratio() <= 0.25:
				phase = 2
				return
			_go_and(me, _victim, 14.0, func(): me.request_attack())
		2:   # brew + tame
			if not is_instance_valid(_victim):
				phase = 1
				_victim = null
				return
			if _victim.is_tamed():
				phase = 4
				return
			if int(me.inv_view.get("breuvage_carnivore", 0)) == 0:
				var world := get_tree().get_first_node_in_group("world")
				var to_station := BotUtil.go_to_station(me, world, "alchimie", "table_alchimie")
				if to_station != Vector2.ZERO and to_station != Vector2.INF:
					wanted_dir = to_station
				elif to_station == Vector2.ZERO and _cool <= 0.0:
					wanted_dir = Vector2.ZERO
					_cool = 0.3
					me.request_craft(3)
				return
			_go_and(me, _victim, 14.0, func(): me.request_capture())
		4:   # heal the ally in the safe zone first: a hurt ally holds back from fights
			var world := get_tree().get_first_node_in_group("world")
			if not is_instance_valid(_victim) or _victim.health.ratio() >= 0.6:
				phase = 3
				return
			var to_ship: Vector2 = world.ship_position() + Vector2(0, 30) - me.global_position
			wanted_dir = to_ship.normalized() if to_ship.length() > 12.0 else Vector2.ZERO
		3:   # bow
			if me.equipped != "arc":
				if _cool <= 0.0:
					_cool = 0.2
					me.request_next_weapon()
				return
			# leave the ship's field first: wild dinos stop at its edge, so nobody would fight
			var world := get_tree().get_first_node_in_group("world")
			var from_ship: Vector2 = me.global_position - world.ship_position()
			if from_ship.length() < world.field.radius() + 80.0:
				wanted_dir = from_ship.normalized() if from_ship.length() > 1.0 else Vector2.RIGHT
				return
			# an aggressive dino: it charges the player, so the tamed ally defends
			var t := _nearest(me, true)
			if t == null:
				t = _nearest(me, false)
			if t == null:
				return
			var to := t.global_position - me.global_position
			# close enough for an aggressive one to notice the player and charge
			if to.length() > (45.0 if t.species.aggressive else 90.0):
				wanted_dir = to.normalized()
			else:
				wanted_dir = to.normalized() * 0.01
				# wait for the ally to be at our side before starting a fight with a predator
				var ally_close := is_instance_valid(_victim) and _victim.global_position.distance_to(me.global_position) < 40.0
				if _cool <= 0.0 and (ally_close or not t.species.aggressive):
					_cool = 0.7
					arrows_fired += 1
					me.request_attack()


func _go_and(me: Player, t: Node2D, reach: float, action: Callable) -> void:
	var to := t.global_position - me.global_position
	if to.length() > reach:
		wanted_dir = to.normalized()
		return
	wanted_dir = to.normalized() * 0.01
	if _cool <= 0.0:
		_cool = 0.75
		action.call()


func _nearest(me: Player, aggressive: bool) -> Dino:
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
