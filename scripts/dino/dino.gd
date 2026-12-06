class_name Dino
extends CharacterBody2D
## A creature in the world. Wild or tamed. Simulated on the host only.
## Wild: dies at 0 health (design decision 2026-12-02). Tamed: knocked out, sent back to the ship.

const FOLLOW_DISTANCE := 20.0
const AGGRO_RANGE := 55.0
## Allies below this health ratio stop fighting and fall back to their owner.
const ALLY_RETREAT := 0.25
## Health regained per second by tamed dinos inside the ship's safe zone.
const SAFE_REGEN := 4.0
const HIT_RANGE := 14.0
const ATTACK_COOLDOWN := 1.0
const DEFEND_RANGE := 70.0
## Allies stop hitting a wild dino below this health ratio, so the player can capture it.
const ALLY_RESTRAINT := 0.3

enum Order { FOLLOW, ATTACK, STAY, WORK }

## Number of hits dealt by allies (debug / tests).
static var ally_hits := 0

var species_id: StringName
var species: SpeciesData
var health: HealthComponent
var capture: CaptureComponent

## 0 = wild. Session peer id of the owner, only for runtime following.
var owner_peer := 0
## Peer riding this dino (0 = nobody). Host-side: while ridden, the dino just carries its rider.
var rider_peer := 0:
	set(v):
		rider_peer = v
		collision_layer = 0 if v != 0 else 2   # the rider's body does the colliding
## Persistent data once tamed (stable owner id, uid, access...).
var record: DinoRecord
var order: Order = Order.FOLLOW
var _stay_pos := Vector2.ZERO
## WORK order (host): the post this dino works at. owner_peer is -1 while the owner is offline.
var work_post: Structure = null
var _work_t := 0.0

var _target: Node2D
var _wander_dir := Vector2.ZERO
var _wander_t := 0.0
var _attack_cd := 0.0
var _hurt_flash := 0.0
## Herbivores flee for a limited time, then stop (out of breath).
const FLEE_TIME := 3.0
var _flee_t := 0.0
var _gfx: Sprite2D           # species sprite (faces right in the file)
var _last_pos := Vector2.ZERO
var _anim_t := 0.0
var _moving := false
const FLY_HEIGHT := 26.0


## Elite attribute ("" = ordinary), set at spawn (spawn data, so every peer knows it). See data/fauna.json.
var elite := ""
var _elite_def := {}
var _base_tint := Color.WHITE
var _called_pack := false


static func elite_defs() -> Dictionary:
	return GameData.fauna().get("elites", {}).get("attributes", {})


## Pure rule: does a wild creature spawning at this distance from the ship become an elite, and which?
## roll_chance and roll_pick in [0, 1). Land species only, never hidden ones.
static func roll_elite(sp: SpeciesData, ship_dist: float, night: bool, roll_chance: float, roll_pick: float) -> String:
	var cfg: Dictionary = GameData.fauna().get("elites", {})
	if sp == null or sp.habitat != SpeciesData.Habitat.LAND or sp.hidden != "":
		return ""
	if ship_dist < float(cfg.get("min_ship_distance", 2500)) or roll_chance >= float(cfg.get("chance", 0.05)):
		return ""
	var ok: Array[String] = []
	var defs: Dictionary = cfg.get("attributes", {})
	for k in defs:
		var a: Dictionary = defs[k]
		if ship_dist < float(a.get("min_ship_distance", 0)) or (bool(a.get("night_only", false)) and not night):
			continue
		ok.append(k)
	if ok.is_empty():
		return ""
	return ok[mini(int(roll_pick * ok.size()), ok.size() - 1)]


func _elite_mult(key: String) -> float:
	return float(_elite_def.get(key, 1.0))


## Name shown to the players: "Coelophysis enragé" for an elite.
func shown_name() -> String:
	return species.display_name + (" " + Lang.t(String(_elite_def.get("name", elite))) if elite != "" else "")


## Herbivores flee when hit, unless armoured (retaliates), enraged, or called in by an alpha.
func fights_back() -> bool:
	return species.aggressive or species.retaliates or bool(_elite_def.get("no_flee", false)) or _rallied


## Called in by an alpha elite: fights its attacker even if its species usually flees.
var _rallied := false


## Herd or pack (host only): 0 = alone. The leader wanders, the others keep close to it.
var group_id := 0
var _leader: Dino


## Group size range for a species: [min, max], empty when it lives alone. kind: "herd" or "pack".
static func group_size(sid: String) -> Array:
	var g: Dictionary = GameData.fauna().get("groups", {})
	for kind in ["herd", "pack"]:
		if g.get(kind, {}).has(sid):
			return g[kind][sid]
	return []


## Host. Its herd or pack reacts to a threat: a pack attacks it, a herd flees it (or faces it if it fights back).
func alert_group(threat: Node2D) -> void:
	if group_id == 0 or threat == null:
		return
	var r := float(GameData.fauna().get("groups", {}).get("alert_range", 260))
	for d in get_tree().get_nodes_in_group("dinos"):
		var o := d as Dino
		if o == self or o.group_id != group_id or o.is_tamed() or o.global_position.distance_to(global_position) > r:
			continue
		if o._target == threat:
			continue
		o._on_group_threat(threat)


## Host. A member of its group was threatened: face the threat, or flee it.
func _on_group_threat(threat: Node2D) -> void:
	_target = threat
	if not fights_back():
		_flee_t = FLEE_TIME


## Mini-boss (MiniBoss overrides these).
func is_mini() -> bool:
	return false


func can_be_tamed() -> bool:
	return species.tameable


## Riding speed factor (the ancient Plateosaurus is faster).
func mount_speed_mult() -> float:
	return 1.0


func _speed_mult() -> float:
	return _elite_mult("speed")


## Hook after a wild bite landed (the old Fasolasuchus throws the player down).
func _on_bite(_target_node: Node2D) -> void:
	pass


func setup(node_name: String, sid: StringName) -> Dino:
	name = node_name
	species_id = sid
	return self


func _ready() -> void:
	add_to_group("dinos")
	species = load("res://data/species/%s.tres" % species_id)
	collision_layer = 2
	collision_mask = 1 | 2 | Structure.LAYER_GATE   # wild dinos are stopped by gates
	health = HealthComponent.new()
	health.name = "Health"
	health.max_health = species.max_health
	if elite != "":
		_elite_def = elite_defs().get(elite, {})
		health.max_health = roundf(species.max_health * _elite_mult("health"))
		var t: Array = _elite_def.get("tint", [1, 1, 1])
		_base_tint = Color(t[0], t[1], t[2])
	add_child(health)
	health.knocked_out.connect(_on_down)
	health.health_changed.connect(func(_c, _m): queue_redraw())
	capture = CaptureComponent.new()
	capture.name = "Capture"
	capture.species = species
	capture.health = health
	add_child(capture)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = species.placeholder_size * Vector2(0.8, 0.6)
	shape.shape = rect
	add_child(shape)
	if species.habitat != SpeciesData.Habitat.LAND:
		collision_mask = 0   # swimmers and fliers ignore walls and banks; their behaviour keeps them in place
	var tex := species.texture()
	if tex:
		_gfx = Sprite2D.new()
		_gfx.texture = tex
		_gfx.centered = false
		_gfx.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height() + 2.0)
		_gfx.scale = Vector2.ONE * species.sprite_scale * (1.35 if is_boss() else 1.0) * _elite_mult("scale")
		if species.habitat == SpeciesData.Habitat.AIR:
			_gfx.position.y = -FLY_HEIGHT
		add_child(_gfx)
		_add_outline_if_small(tex)
	_last_pos = position
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for p in [".:position", "Health:max_health", "Health:current_health", ".:owner_peer"]:
		cfg.add_property(NodePath(p))
		cfg.property_set_replication_mode(NodePath(p), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	sync.replication_config = cfg
	add_child(sync)


## Tiny creatures (the 9 px mammaliaforms) are hard to spot: a pale outline drawn behind the
## sprite, not darkened by the night (#184).
static var _outline_cache := {}
var _outline: Sprite2D


func _add_outline_if_small(tex: Texture2D) -> void:
	var cfg: Dictionary = GameData.fauna().get("small", {})
	var max_px := float(cfg.get("max_px", 12))
	if maxf(tex.get_width(), tex.get_height()) * _gfx.scale.x >= max_px:
		return
	if not _outline_cache.has(species_id):
		var c: Array = cfg.get("outline", [1, 1, 1, 0.6])
		_outline_cache[species_id] = ImageTexture.create_from_image(outline_image(tex.get_image(), Color(c[0], c[1], c[2], c[3])))
	_outline = Sprite2D.new()
	_outline.name = "Outline"
	_outline.texture = _outline_cache[species_id]
	_outline.centered = false
	_outline.offset = _gfx.offset - Vector2(1, 1)
	_outline.show_behind_parent = true
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_outline.material = mat
	_gfx.add_child(_outline)


## Image one pixel larger on each side, coloured where a transparent pixel touches the sprite.
static func outline_image(src: Image, col: Color) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var out := Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	for y in h + 2:
		for x in w + 2:
			var sx := x - 1
			var sy := y - 1
			if sx >= 0 and sy >= 0 and sx < w and sy < h and img.get_pixel(sx, sy).a > 0.1:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = sx + o.x
				var ny: int = sy + o.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and img.get_pixel(nx, ny).a > 0.1:
					out.set_pixel(x, y, col)
					break
	return out


func is_tamed() -> bool:
	return owner_peer != 0


## Can `peer` ride it? Their own tamed big herbivore (role MONTURE), not busy at a work post.
func can_carry(peer: int) -> bool:
	return is_tamed() and owner_peer == peer and rider_peer == 0 and order != Order.WORK \
		and species.roles.has(SpeciesData.Role.MONTURE) and species.habitat == SpeciesData.Habitat.LAND


## Height of the rider above the ground, from the sprite.
func saddle_height() -> float:
	if _gfx and _gfx.texture:
		return roundf(_gfx.texture.get_height() * species.sprite_scale * 0.55)
	return roundf(species.placeholder_size.y * 0.8)


func is_boss() -> bool:
	return false


var _knock := Vector2.ZERO
var _repel_cd := 0.0
var _at_field := false   # chasing a prey that stands just inside the safe zone, and touching it
var _at_field_pos := Vector2.ZERO


## piercing: spear thrusts and arrows, which go through an armoured elite's hide.
func take_hit(amount: float, from: Node2D, knockback: Vector2 = Vector2.ZERO, piercing := false) -> void:
	if not multiplayer.is_server():
		return
	if from is Projectile:
		from = null   # arrow with no known shooter
		piercing = true
	if _elite_def.has("armor") and not piercing:
		amount *= float(_elite_def["armor"])
	if _elite_def.has("calls") and not _called_pack and from is Player and not is_tamed():
		_called_pack = true
		_call_pack(from)
	if fights_back():
		if from:
			_target = from
	elif from and (randf() < species.flee_chance or group_id != 0):
		_target = from       # herbivores may flee (see _physics_process); a herd always does
		_flee_t = FLEE_TIME
	if from and not is_tamed():
		alert_group(from)
	var src := 0
	if from is Player:
		src = (from as Player).peer_id
	elif from is Dino:
		src = (from as Dino).owner_peer
	_knock += knockback
	health.apply_damage(amount, src)
	_hit_flash.rpc()


## Alpha elite: 2 or 3 of its kind come running at the first blow.
func _call_pack(attacker: Node2D) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var span: Array = _elite_def["calls"]
	var n := randi_range(int(span[0]), int(span[1]))
	for i in n:
		var d: Dino = world.spawn_wild(species_id, global_position + Vector2.from_angle(randf() * TAU) * randf_range(60, 110))
		d._target = attacker
		d._rallied = true
	world.notify.rpc("%s appelle les siens !", [shown_name()])


func become_tamed(peer: int, rec: DinoRecord) -> void:
	owner_peer = peer
	record = rec
	if elite != "" and not rec.traits.has(StringName("elite_" + elite)):
		rec.traits.append(StringName("elite_" + elite))   # a tamed elite keeps its attribute
	collision_mask = 1 | 2   # tamed dinos walk through gates
	var world := get_tree().get_first_node_in_group("world")
	if world and world._godmode:   # test option: tamed dinos cannot be knocked out either
		health.max_health = 100000.0
		health.current_health = 100000.0
	_target = null
	health.knocked_out.disconnect(_on_down)
	health.knock_out_instead_of_death = true
	health.knocked_out.connect(_on_down)
	# a freshly tamed carnivore was weakened on purpose: it gets enough health back to fight (#185)
	var floor_hp := health.max_health * float(GameData.fauna().get("allies", {}).get("tame_heal_min", 0.6))
	health.current_health = maxf(health.current_health + health.max_health * 0.3, floor_hp)


func _on_down(source: int) -> void:
	if not multiplayer.is_server():
		return
	if not is_tamed():
		# wild dino dies: the killer (or the owner of the ally that killed it) gets meat
		var killer := _find_player(source)
		if killer:
			killer.give("viande", 1 + int(species.max_health / 40.0))
			var surv := GameData.survival()
			if species.max_health >= float(surv.get("hide_min_health", 80)):
				killer.give("cuir", 1 + int(species.max_health / float(surv.get("leather_per_health", 90))))
				killer.give("os", 1 + int(species.max_health / float(surv.get("bone_per_health", 120))))
			if elite != "":
				_give_elite_loot(killer)
			var w := get_tree().get_first_node_in_group("world")
			if w:
				w.codex_sample_drop(String(species_id), killer)
				w.quest_kill(String(species_id))
	if is_tamed():
		# design: tamed dinos never die, they go back to the ship and rest there until they recover
		var world := get_tree().get_first_node_in_group("world")
		if world:
			world.knocked_out_ally(self)
	queue_free()


## Trophy, ore of the next tier (copper near the ship, iron far away), the attribute's own drop.
func _give_elite_loot(killer: Player) -> void:
	var cfg: Dictionary = GameData.fauna().get("elites", {})
	var world := get_tree().get_first_node_in_group("world")
	var far: bool = world != null and global_position.distance_to(world.ship_position()) >= float(cfg.get("iron_distance", 7000))
	var got: Array[String] = []
	for bag in [cfg.get("loot", {}), cfg.get("ore_far" if far else "ore_near", {}), _elite_def.get("drop", {})]:
		for id in bag:
			killer.give(id, int(bag[id]))
			got.append("%d %s" % [int(bag[id]), GameData.item_name(StringName(id))])
	if world:
		world.notify.rpc("%s abattu : %s", [shown_name(), ", ".join(got)])


func _physics_process(delta: float) -> void:
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	queue_redraw()
	if not multiplayer.is_server():
		return
	_attack_cd = maxf(0.0, _attack_cd - delta)
	_repel_cd = maxf(0.0, _repel_cd - delta)
	if rider_peer != 0:
		var rider := _find_player(rider_peer)
		if rider == null or rider.mount_name != name:
			rider_peer = 0
		else:
			position = rider.position   # carries its rider: the player body moves, the mount follows
			return
	var speed := species.move_speed * _speed_mult()
	var dir := Vector2.ZERO
	if is_tamed():
		dir = _tamed_behaviour()
		speed = maxf(speed, Player.SPEED * 1.1)
		var lead := _find_player(owner_peer)
		if lead and order == Order.FOLLOW and lead.position.distance_to(position) > 70.0:
			speed = Player.MOUNT_SPEED * 1.05   # catches up with a sprinting or riding owner
	else:
		var world := get_tree().get_first_node_in_group("world")
		if not is_instance_valid(_target) or _target.is_queued_for_deletion():
			_target = null   # no target, or it was freed (killed, knocked out, left the game)
		var night: bool = world != null and world.clock.is_night()
		var aggro := AGGRO_RANGE * (float(Clock.data()["night"]["aggro_mult"]) if night else 1.0) * _elite_mult("aggro")
		if species.aggressive and night:
			speed *= float(Clock.data()["night"]["speed_mult"])
		if species.aggressive and _target == null:
			_target = _nearest_player(aggro, true)   # never picks a prey already inside the safe zone
			if _target:
				alert_group(_target)   # the pack hunts together
		# a prey that fled into the safe zone: the chase goes on up to the edge, where the field pushes back
		var prey_safe: bool = species.aggressive and world != null and _target != null \
			and is_instance_valid(_target) and world.in_safe_zone(_target.global_position)
		if _target is Player and (_target as Player).is_down():
			_target = null
		if _target and is_instance_valid(_target):
			var to := _target.global_position - global_position
			if to.length() > aggro * 1.6:
				_target = null
			elif fights_back():
				dir = to.normalized() if to.length() > HIT_RANGE * 0.7 or prey_safe else Vector2.ZERO
				_at_field = prey_safe and to.length() <= _reach(_target) + 6.0   # stuck against a prey standing just inside
				if _at_field:
					_at_field_pos = _target.global_position   # inside the zone: tells which field (ship or outpost) pushes back
				if to.length() <= _reach(_target) and _attack_cd <= 0.0 and not prey_safe:
					_attack_cd = ATTACK_COOLDOWN
					var h: HealthComponent = _target.get("health")
					if h:
						h.apply_damage(species.attack_damage * _elite_mult("damage"), 0)
						_on_bite(_target)
						if _target is Dino:
							(_target as Dino)._hit_flash.rpc()
			else:
				_flee_t -= delta
				if _flee_t <= 0.0:
					_target = null       # out of breath
				else:
					dir = -to.normalized()   # herbivore flees
		elif species.peaceful_taming() and _lure_player() != null:
			# attracted by a player carrying the right brew
			var to_lure := _lure_player().global_position - global_position
			dir = to_lure.normalized() if to_lure.length() > 14.0 else Vector2.ZERO
			speed *= 0.6
		else:
			_wander_t -= delta
			if _wander_t <= 0.0:
				_wander_t = randf_range(1.0, 3.0)
				# herbivores mostly rest at night
				var rest := 0.85 if night and not species.aggressive else 0.4
				_wander_dir = Vector2.ZERO if randf() < rest else Vector2.from_angle(randf() * TAU)
				if _leader != null and (not is_instance_valid(_leader) or _leader.is_queued_for_deletion() or _leader.is_tamed()):
					_leader = null   # the leader is gone: this one wanders on its own
				if _leader:
					var to_lead := _leader.global_position - global_position
					if to_lead.length() > float(GameData.fauna().get("groups", {}).get("cohesion", 60)):
						_wander_dir = to_lead.normalized()   # keeps up with the herd
						_wander_t = randf_range(0.6, 1.2)
			dir = _wander_dir
			speed *= 0.4
	if not is_tamed() and species.aggressive:
		var w := get_tree().get_first_node_in_group("world")
		if w and (_at_field or w.in_safe_zone(global_position + dir * 8.0)):
			var inside := _at_field_pos if _at_field else global_position + dir * 8.0
			_at_field = false
			dir = (global_position - w.safe_centre(inside)).normalized()   # turn back at the edge
			_target = null   # gives up the chase
			if _repel_cd <= 0.0:
				_repel_cd = 1.0
				w.field_repelled(species.attack_damage, inside)   # resistance: pushing back costs energy
	if not is_tamed():
		dir = _habitat_steer(dir)
	velocity = dir * speed + _knock
	_knock = _knock.move_toward(Vector2.ZERO, 400.0 * delta)
	move_and_slide()


## Swimmers turn back before leaving the water; fliers stay over the map.
func _habitat_steer(dir: Vector2) -> Vector2:
	if dir == Vector2.ZERO or species.habitat == SpeciesData.Habitat.LAND:
		return dir
	var world := get_tree().get_first_node_in_group("world")
	if world == null or world.biomes == null:
		return dir
	var ahead := global_position + dir * 14.0
	if species.habitat == SpeciesData.Habitat.WATER or species.habitat == SpeciesData.Habitat.OCEAN:
		var sea := species.habitat == SpeciesData.Habitat.OCEAN
		var margin := maxf(14.0, species.placeholder_size.x * 0.6)   # big swimmers keep their whole body in
		ahead = global_position + dir * margin
		var ok: bool = world.biomes.is_ocean(ahead) if sea else world.biomes.is_water(ahead)
		if not ok:
			var back: bool = world.biomes.is_ocean(global_position - dir * margin) if sea else world.biomes.is_water(global_position - dir * margin)
			_wander_dir = -dir if back else Vector2.from_angle(randf() * TAU)
			_wander_t = randf_range(1.0, 2.5)
			_target = null
			return Vector2.ZERO
	elif ahead.x < 40 or ahead.y < 40 or ahead.x > world.world_size.x - 40 or ahead.y > world.world_size.y - 40:
		_wander_dir = -dir
		return -dir
	return dir


func _process(delta: float) -> void:
	# look and animation, on every peer: face the way it moves, bob while walking, flap or bob in water
	if _gfx == null:
		return
	var motion := position - _last_pos
	_last_pos = position
	_moving = motion.length() > 0.02
	if absf(motion.x) > 0.02:
		_gfx.flip_h = motion.x < 0.0
		if _outline:
			_outline.flip_h = _gfx.flip_h
	_anim_t += delta * (9.0 if _moving else 2.0)
	var base_y := -FLY_HEIGHT if species.habitat == SpeciesData.Habitat.AIR else 0.0
	match species.habitat:
		SpeciesData.Habitat.AIR:
			_gfx.position.y = base_y + roundf(sin(_anim_t * 0.6) * 2.0)
			_gfx.scale.y = species.sprite_scale * (0.85 + 0.15 * absf(sin(_anim_t * 0.9)))
		SpeciesData.Habitat.WATER, SpeciesData.Habitat.OCEAN:
			_gfx.position.y = roundf(sin(_anim_t * 0.4) * 1.0)
		_:
			_gfx.position.y = -roundf(absf(sin(_anim_t)) * 1.5) if _moving else 0.0
	_gfx.modulate = Color(3, 3, 3) if _hurt_flash > 0.0 else _base_tint


## Bite range to a target: HIT_RANGE, or a bit more than the contact distance of two big bodies
## (their collision boxes keep their centres apart, so a fixed range could never be reached).
func _reach(target: Node2D) -> float:
	if not target is Dino:
		return HIT_RANGE
	var contact := 0.4 * (species.placeholder_size.x + (target as Dino).species.placeholder_size.x)
	return maxf(HIT_RANGE, contact + 4.0)


func _tamed_behaviour() -> Vector2:
	if order == Order.WORK:
		return _work_behaviour()
	var owner_node := _find_player(owner_peer)
	if owner_node == null:
		return Vector2.ZERO
	var world := get_tree().get_first_node_in_group("world")
	if world and world.in_safe_zone(global_position):
		health.heal(SAFE_REGEN * world.ally_heal_factor() * get_physics_process_delta_time())
	var enemy: Dino = null if health.ratio() < ALLY_RETREAT else _pick_enemy(owner_node)
	if enemy:
		var to := enemy.global_position - global_position
		if to.length() <= _reach(enemy):
			if _attack_cd <= 0.0:
				_attack_cd = ATTACK_COOLDOWN
				enemy.take_hit(species.attack_damage * _elite_mult("damage"), self)
				ally_hits += 1
			return Vector2.ZERO
		if order != Order.STAY:   # "rester ici": hits what comes close, never leaves its spot
			return to.normalized()
	var anchor := _stay_pos if order == Order.STAY else owner_node.global_position
	if world and world.biomes and world.biomes.gen:
		var wp: Vector2 = world.biomes.gen.bridge_waypoint(global_position, anchor)
		if wp != anchor:
			return (wp - global_position).normalized()
	var to_anchor := anchor - global_position
	if to_anchor.length() > (4.0 if order == Order.STAY else FOLLOW_DISTANCE):
		return to_anchor.normalized()
	return Vector2.ZERO


## At the work post: potters around it, comes back if it drifted away.
func _work_behaviour() -> Vector2:
	if not is_instance_valid(work_post) or work_post.is_queued_for_deletion():
		order = Order.STAY
		_stay_pos = global_position
		work_post = null
		return Vector2.ZERO
	var to := work_post.global_position + Vector2(0, 18) - global_position
	if to.length() > 36.0:
		return to.normalized()
	_work_t -= get_physics_process_delta_time()
	if _work_t <= 0.0:
		_work_t = randf_range(1.5, 3.5)
		_wander_dir = Vector2.ZERO if randf() < 0.5 else Vector2.from_angle(randf() * TAU) * 0.4
	return _wander_dir


## Enemy choice for an ally: defend first, then the owner's target when ordered to attack.
func _pick_enemy(owner_node: Player) -> Dino:
	var best: Dino = null
	var best_d := DEFEND_RANGE
	for d in get_tree().get_nodes_in_group("dinos"):
		var w := d as Dino
		if w.is_tamed() or (w.health.ratio() <= ALLY_RESTRAINT and not (w.is_boss() or (w.is_mini() and not w.can_be_tamed()))):
			continue
		var threat: bool = w._target == owner_node or w._target == self
		if threat:
			var dist := w.global_position.distance_to(global_position)
			if dist < best_d:
				best = w
				best_d = dist
	if best:
		return best
	if order == Order.ATTACK and is_instance_valid(owner_node.assist_target):
		var t := owner_node.assist_target as Dino
		if t and not t.is_queued_for_deletion() and not t.is_tamed() and (t.health.ratio() > ALLY_RESTRAINT or t.is_boss() or (t.is_mini() and not t.can_be_tamed())):
			return t
	return null


func set_order(o: Order) -> void:
	order = o
	_stay_pos = global_position


const LURE_RANGE := 90.0


func _lure_player() -> Player:
	var brew := String(species.brew_id())
	for p in get_tree().get_nodes_in_group("players"):
		var pl := p as Player
		if not pl.is_down() and pl.inventory.count(brew) > 0 and pl.global_position.distance_to(global_position) < LURE_RANGE:
			return pl
	return null


func _find_player(peer: int) -> Player:
	for p in get_tree().get_nodes_in_group("players"):
		if (p as Player).peer_id == peer:
			return p
	return null


## skip_safe: ignores players inside the ship's safe zone (a sheltered player must not hide an exposed one).
func _nearest_player(max_dist: float, skip_safe := false) -> Player:
	var best: Player = null
	var best_d := max_dist
	var world := get_tree().get_first_node_in_group("world") if skip_safe else null
	for p in get_tree().get_nodes_in_group("players"):
		if (p as Player).is_down():
			continue
		if world and world.in_safe_zone((p as Node2D).global_position):
			continue
		var d := (p as Node2D).global_position.distance_to(global_position)
		if d < best_d:
			best = p
			best_d = d
	return best


@rpc("authority", "call_local", "unreliable")
func _hit_flash() -> void:
	_hurt_flash = 0.12


func _draw() -> void:
	if species == null:
		return
	if _gfx:
		var w := _gfx.texture.get_width() * _gfx.scale.x
		var h := _gfx.texture.get_height() * _gfx.scale.y
		var water := species.habitat == SpeciesData.Habitat.WATER or species.habitat == SpeciesData.Habitat.OCEAN
		draw_set_transform(Vector2(0, 1), 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, w * (0.3 if species.habitat == SpeciesData.Habitat.AIR else 0.42), Color(0, 0, 0, 0.12 if water else 0.25))
		draw_set_transform(Vector2.ZERO)
		var top := -h - (FLY_HEIGHT if species.habitat == SpeciesData.Habitat.AIR else 0.0) - 4.0
		if is_tamed():
			draw_circle(Vector2(0, top - 3), 2.0, Color(0.3, 1, 0.3))
		if shown_name() != species.display_name and not is_tamed():
			var font := ThemeDB.get_default_theme().default_font   # the game's pixel font (UiTheme)
			var label := shown_name()
			var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, Vector2(-tw / 2.0, top - 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _base_tint.lerp(Color.WHITE, 0.3))
		if health and health.ratio() < 1.0:
			var bw := minf(w, 30.0)
			draw_rect(Rect2(-bw / 2.0, top, bw, 2), Color(0.2, 0, 0))
			draw_rect(Rect2(-bw / 2.0, top, bw * health.ratio(), 2), Color(1, 0.3, 0.2))
		return
	var s := species.placeholder_size
	var col := species.placeholder_color
	if _hurt_flash > 0.0:
		col = Color.WHITE
	draw_set_transform(Vector2(0, s.y / 2.0), 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, s.x * 0.55, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-s / 2.0, s), col)
	draw_rect(Rect2(-s / 2.0, s), Color.BLACK, false, 1.0)
	if is_tamed():
		draw_circle(Vector2(0, -s.y / 2.0 - 4), 2.0, Color(0.3, 1, 0.3))
	if health and health.ratio() < 1.0:
		var w := s.x
		draw_rect(Rect2(-w / 2.0, -s.y / 2.0 - 3, w, 2), Color(0.2, 0, 0))
		draw_rect(Rect2(-w / 2.0, -s.y / 2.0 - 3, w * health.ratio(), 2), Color(1, 0.3, 0.2))
