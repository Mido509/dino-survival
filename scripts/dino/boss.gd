class_name Boss
extends Dino
## Era boss. Host-simulated state machine with telegraphed attacks (shown on every peer).
## Postosuchus: charge (line) and bite (cone); phase 2 under 50 %: calls its pack, faster windups.

enum State { APPROACH, CHARGE_WINDUP, CHARGING, BITE_WINDUP, RECOVER }

const CHARGE_SPEED := 260.0
const CHARGE_TIME := 0.6
const CHARGE_LENGTH := 150.0
const CHARGE_WIDTH := 16.0
const BITE_RANGE := 36.0
const BITE_ARC := 100.0
const LEASH_RANGE := 500.0
const LEAVE_AFTER := 15.0
## Health multiplier per extra player (design: no player count hard-coded).
const HEALTH_PER_EXTRA_PLAYER := 0.6

## Hits landed on players (debug / tests).
static var hits_landed := {"charge": 0, "bite": 0}
var state: State = State.APPROACH
var phase := 1
var _t := 0.0
var _charge_dir := Vector2.ZERO
var _charge_hit := {}
var _lonely_t := 0.0
## Telegraph currently drawn (every peer): kind "line" or "cone", end of display time.
var _tele_kind := ""
var _tele_dir := Vector2.ZERO
var _tele_len := 0.0
var _tele_t := 0.0


static func scaled_health(base: float, player_count: int) -> float:
	return base * (1.0 + HEALTH_PER_EXTRA_PLAYER * maxf(0, player_count - 1))


## Solo health for the group's best weapon tier (data/boss.json); species value if not set.
static func health_for_tier(boss_id: String, tier: int, fallback: float) -> float:
	var table: Dictionary = GameData.boss(boss_id).get("health_by_tier", {})
	var best_t := -1
	var hp := fallback
	for k in table:   # exact tier, else the highest one below it
		var t := int(k)
		if t <= tier and t > best_t:
			best_t = t
			hp = float(table[k])
	return hp


func _ready() -> void:
	super._ready()
	add_to_group("bosses")
	if multiplayer.is_server():
		var players := get_tree().get_nodes_in_group("players")
		var tier := 1
		for p in players:
			tier = maxi(tier, (p as Player).inventory.best_weapon_tier())
		var base := health_for_tier(String(species.id), tier, species.max_health)
		health.max_health = scaled_health(base, players.size())
		health.current_health = health.max_health


func is_boss() -> bool:
	return true


func _windup_scale() -> float:
	return 0.75 if phase == 2 else 1.0


func _physics_process(delta: float) -> void:
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	_tele_t = maxf(0.0, _tele_t - delta)
	queue_redraw()
	if not multiplayer.is_server():
		return
	if phase == 1 and health.ratio() < 0.5:
		_enter_phase_2()
	var target := _nearest_player(LEASH_RANGE)
	if target == null:
		_lonely_t += delta
		if _lonely_t >= LEAVE_AFTER:
			get_tree().get_first_node_in_group("world").notify.rpc("%s retourne dans les plaines...", [species.display_name])
			queue_free()
		velocity = Vector2.ZERO
		move_and_slide()
		return
	_lonely_t = 0.0
	_t -= delta
	var to := target.global_position - global_position
	var dir := Vector2.ZERO
	var speed := species.move_speed
	match state:
		State.APPROACH:
			dir = to.normalized()
			if _t <= 0.0:
				if to.length() <= BITE_RANGE:
					_start(State.BITE_WINDUP, 0.55 * _windup_scale())
					_tele_dir = to.normalized()
					_show_telegraph.rpc("cone", _tele_dir, BITE_RANGE, _t)
				elif to.length() <= CHARGE_LENGTH + 40.0:
					_start(State.CHARGE_WINDUP, 0.8 * _windup_scale())
					_charge_dir = to.normalized()
					_show_telegraph.rpc("line", _charge_dir, CHARGE_LENGTH, _t)
		State.CHARGE_WINDUP:
			if _t <= 0.0:
				_start(State.CHARGING, CHARGE_TIME)
				_charge_hit.clear()
		State.CHARGING:
			dir = _charge_dir
			speed = CHARGE_SPEED
			for p in get_tree().get_nodes_in_group("players"):
				var pl := p as Player
				if not pl.is_down() and not _charge_hit.has(pl) and pl.global_position.distance_to(global_position) < CHARGE_WIDTH + 6.0:
					_charge_hit[pl] = true
					pl.health.apply_damage(species.attack_damage * 1.3, 0)
					hits_landed["charge"] += 1
			if _t <= 0.0:
				_start(State.RECOVER, 0.9)
		State.BITE_WINDUP:
			if _t <= 0.0:
				var bite := {"range": BITE_RANGE, "arc": BITE_ARC}
				for p in get_tree().get_nodes_in_group("players"):
					var pl := p as Player
					if not pl.is_down() and Combat.in_melee_arc(global_position, _tele_dir, pl.global_position, 5.0, bite):
						pl.health.apply_damage(species.attack_damage, 0)
						hits_landed["bite"] += 1
				for d in get_tree().get_nodes_in_group("dinos"):
					var ally := d as Dino
					if ally.is_tamed() and Combat.in_melee_arc(global_position, _tele_dir, ally.global_position, 6.0, bite):
						ally.health.apply_damage(species.attack_damage, 0)
				_start(State.RECOVER, 0.6)
		State.RECOVER:
			if _t <= 0.0:
				_start(State.APPROACH, 0.3)
	velocity = dir * speed + _knock
	_knock = _knock.move_toward(Vector2.ZERO, 400.0 * delta)
	move_and_slide()


func _start(s: State, duration: float) -> void:
	state = s
	_t = duration


func _enter_phase_2() -> void:
	phase = 2
	var world := get_tree().get_first_node_in_group("world")
	world.notify.rpc("%s rugit et appelle sa meute !", [species.display_name])
	for i in 2:
		world.spawn_wild(&"coelophysis", global_position + Vector2.from_angle(randf() * TAU) * 50.0)


## Bosses are knocked back less and never flee.
func take_hit(amount: float, from: Node2D, knockback: Vector2 = Vector2.ZERO, piercing := false) -> void:
	super.take_hit(amount, from, knockback * 0.15, piercing)
	_target = null


func _on_down(source: int) -> void:
	if not multiplayer.is_server():
		return
	var world := get_tree().get_first_node_in_group("world")
	world.on_boss_defeated(String(species_id))
	var killer := _find_player(source)
	if killer == null and world.players_root.get_child_count() > 0:
		killer = world.players_root.get_child(0)
	world.codex_sample_drop(String(species_id), killer)
	queue_free()


@rpc("authority", "call_local", "reliable")
func _show_telegraph(kind: String, d: Vector2, length: float, duration: float) -> void:
	_tele_kind = kind
	_tele_dir = d
	_tele_len = length
	_tele_t = duration


func _draw() -> void:
	if _tele_t > 0.0:
		var col := Color(1, 0.15, 0.1, 0.35)
		if _tele_kind == "line":
			var side := _tele_dir.orthogonal() * CHARGE_WIDTH / 2.0
			var tip := _tele_dir * _tele_len
			draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), col)
		elif _tele_kind == "cone":
			var pts := PackedVector2Array([Vector2.ZERO])
			var half := deg_to_rad(BITE_ARC / 2.0)
			for i in 9:
				pts.append(Vector2.from_angle(_tele_dir.angle() - half + i * half / 4.0) * _tele_len)
			draw_colored_polygon(pts, col)
	super._draw()
