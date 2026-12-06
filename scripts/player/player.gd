class_name Player
extends CharacterBody2D
## Player avatar. Simulated on the host only; clients send their input.

const SPEED := 90.0
## Sprint (Shift): faster for a few seconds, the stamina bar refills when the player stops running.
const SPRINT_SPEED := 140.0
const STAMINA_MAX := 100.0
const STAMINA_DRAIN := 20.0      # per second of sprint: 5 s from full
const STAMINA_REGEN := 12.0      # per second, after a short pause
const STAMINA_PAUSE := 1.0
const STAMINA_RESTART := STAMINA_MAX / 3.0   # once empty, sprint comes back at a third
## Riding a tamed big herbivore (role MONTURE).
const MOUNT_SPEED := 150.0
const MOUNT_RANGE := 30.0
const UNSEAT_DAMAGE := 12.0      # a hit this strong throws the rider off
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
## Host-side inventory; inv_view is the copy the owning client displays.
var inventory := Inventory.new()
var inv_view := {}
## Equipped weapon item id ("poing" = unarmed). Synced to everyone for display.
var equipped := "poing"
## Aim direction (mouse for humans). Sent with the input, used for attacks.
var aim := Vector2.DOWN
var _shot_counter := 0
var ally_order: Dino.Order = Dino.Order.FOLLOW
var _recall_t := 0.0          # host: seconds left before a teleport (anchor or passage stone)
var _recall_from := Vector2.ZERO
var _recall_dest := Vector2.ZERO
var _recall_label := ""
var _recall_cost := 0.0
var _recall_item := ""         # item used up when the teleport happens ("" = none)
var stamina := STAMINA_MAX     # host-side, synced for the HUD
var sprinting := false         # input: Shift held
var _stamina_pause := 0.0
var _exhausted := false
## Name of the dino this player rides ("" = on foot). Synced: every peer draws the rider on top.
var mount_name := ""
var _last_hp := 0.0
## Hunger (host-side, synced for the HUD): drains over time, food fills it. At 0 health drains.
var hunger := 100.0
## Seconds left of a long meal: no hunger drain meanwhile.
var sated_t := 0.0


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
	_last_hp = health.max_health   # else the first hit compares with 0 and never unseats
	health.health_changed.connect(func(c, _m):
		queue_redraw()
		if c < _last_hp and _recall_t > 0.0 and multiplayer.is_server():
			_cancel_recall("Téléportation interrompue : tu as été touché")
		if _last_hp - c >= UNSEAT_DAMAGE and mount_name != "" and multiplayer.is_server():
			_dismount("Désarçonné par le choc !")
		_last_hp = c)
	health.knocked_out.connect(_on_down)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	add_child(shape)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	hunger = float(GameData.survival().get("hunger_start", 100))
	for p in [".:position", ".:facing", "Health:current_health", ".:equipped", ".:stamina", ".:mount_name", ".:hunger"]:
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
	_dismount("")
	get_tree().get_first_node_in_group("world").notify.rpc("J%d est à terre, retour au vaisseau", [peer_id])


func is_local() -> bool:
	return multiplayer.has_multiplayer_peer() and peer_id == multiplayer.get_unique_id()


func _physics_process(delta: float) -> void:
	if is_local():
		var bot := get_tree().get_first_node_in_group("bot")
		if bot and bot.get("real_input"):
			bot = null   # the gamepad test sends real input events
		var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var want_aim := aim
		var run := Input.is_action_pressed("sprint")
		var world_node := get_tree().get_first_node_in_group("world")
		# a window open with the gamepad: the gamepad drives the window, not the player
		var pad_ui: bool = Controls.pad_active and world_node != null \
			and (world_node.hud.any_panel_open() or world_node.hud.just_closed())
		if pad_ui:
			_send_input(Vector2.ZERO, aim, false)
		elif bot:
			dir = bot.wanted_dir
			run = bool(bot.get("wanted_sprint")) if "wanted_sprint" in bot else false
			if dir != Vector2.ZERO:
				want_aim = dir.normalized()
		elif Controls.pad_active:
			var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
			if stick.length() > 0.3:
				want_aim = stick.normalized()
			elif dir != Vector2.ZERO:
				want_aim = dir.normalized()
		elif DisplayServer.get_name() != "headless":
			var to_mouse := get_global_mouse_position() - global_position
			if to_mouse.length() > 2.0:
				want_aim = to_mouse.normalized()
		elif dir != Vector2.ZERO:
			want_aim = dir.normalized()
		if not pad_ui:
			_send_input(dir, want_aim, run)
			if Input.is_action_just_pressed("weapon_next"):
				request_next_weapon()
			if Input.is_action_just_pressed("build_wall"):
				request_place("palissade")
			if Input.is_action_just_pressed("build_gate"):
				request_place("portail")
			if Input.is_action_just_pressed("dismantle"):
				request_dismantle()
			if Input.is_action_just_pressed("send_home"):
				request_send_home()
			if Input.is_action_just_pressed("recall"):
				request_recall()
			if Input.is_action_just_pressed("use_item"):
				var world := get_tree().get_first_node_in_group("world")
				if mount_name != "":
					request_mount()   # get off first
				elif world.near_ship(global_position):
					world.hud.toggle_ship()
				elif world.post_near(global_position):
					world.hud.toggle_post()
				elif world.villager_near(global_position):
					world.hud.open_dialogue(world.villager_near(global_position))
				elif world.outpost_near(global_position):
					world.hud.open_outpost(world.outpost_near(global_position))
				elif world.waystone_near(global_position):
					world.hud.open_travel(world.waystone_near(global_position))
				elif mount_near() != null:
					request_mount()
				else:
					request_use()
			if Input.is_action_just_pressed("attack"):
				request_attack()
			if Input.is_action_just_pressed("capture"):
				request_capture()
			if Input.is_action_just_pressed("order"):
				request_next_order()
			if Input.is_action_just_pressed("eat"):
				request_eat("")
			for k in range(1, 6):
				if Input.is_action_just_pressed("equip_%d" % k):
					request_equip(Hud.WEAPONS[k - 1])
	if multiplayer.is_server():
		if _down_t > 0.0:
			_down_t -= delta
			if _down_t <= 0.0:
				position = get_tree().get_first_node_in_group("world").ship_position()
				health.current_health = health.max_health
				hunger = maxf(hunger, float(GameData.survival().get("respawn_hunger", 30)))
			return
		_tick_hunger(delta)
		_attack_cd = maxf(0.0, _attack_cd - delta)
		_tick_recall(delta)
		_stun_t = maxf(0.0, _stun_t - delta)
		velocity = (Vector2.ZERO if _stun_t > 0.0 else input_dir * _tick_speed(delta)) + _push_v
		_push_v = _push_v.move_toward(Vector2.ZERO, 700.0 * delta)
		facing = aim
		move_and_slide()
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _send_input(dir: Vector2, want_aim: Vector2, run := false) -> void:
	if multiplayer.is_server():
		input_dir = dir
		aim = want_aim
		sprinting = run
	else:
		aim = want_aim
		_server_input.rpc_id(1, dir, want_aim, run)


## Host. Walking, sprinting (uses stamina) or riding speed for this frame.
func _tick_speed(delta: float) -> float:
	if mount_name != "":
		var m := _mount()
		if m == null:
			mount_name = ""
		else:
			return MOUNT_SPEED * m.mount_speed_mult()
	var moving := input_dir.length() > 0.1
	if sprinting and moving and not _exhausted and stamina > 0.0:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		_stamina_pause = STAMINA_PAUSE
		if stamina <= 0.0:
			_exhausted = true
		return SPRINT_SPEED
	_stamina_pause -= delta
	if _stamina_pause <= 0.0:
		var regen := STAMINA_REGEN * (0.5 if is_hungry() else 1.0)
		stamina = minf(STAMINA_MAX, stamina + regen * delta)
	if _exhausted and stamina >= STAMINA_RESTART:
		_exhausted = false
	return SPEED


# --- Hunger ------------------------------------------------------------------------------

func hunger_max() -> float:
	return float(GameData.survival().get("hunger_max", 100))


## Below the low threshold: stamina comes back at half speed.
func is_hungry() -> bool:
	return hunger < float(GameData.survival().get("low_hunger", 25))


## Host. Hunger drains (unless a long meal still holds); empty, health drains.
func _tick_hunger(delta: float) -> void:
	var s := GameData.survival()
	if sated_t > 0.0:
		sated_t = maxf(0.0, sated_t - delta)
	else:
		hunger = maxf(0.0, hunger - float(s.get("hunger_per_minute", 2.5)) / 60.0 * delta)
	if hunger <= 0.0 and not is_down():
		health.apply_damage(float(s.get("starving_hp_per_second", 0.25)) * delta, 0, true)


## Food to eat when none is named: the best cooked food carried, raw meat last.
static func best_food(inv: Dictionary) -> String:
	var best := ""
	var best_v := -INF
	for id in inv:
		var f := GameData.food(String(id))
		if f.is_empty() or int(inv[id]) <= 0:
			continue
		var v := float(f.get("hunger", 0)) + float(f.get("hp", 0)) * 2.0
		if v > best_v:
			best = String(id)
			best_v = v
	return best


## H, or "Manger" in the inventory: eats one food item ("" = the best one carried).
func request_eat(item_id: String) -> void:
	if multiplayer.is_server():
		_do_eat(item_id)
	else:
		_server_eat.rpc_id(1, item_id)


@rpc("any_peer", "reliable")
func _server_eat(item_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_eat(item_id)


func _do_eat(item_id: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if is_down():
		return
	if item_id == "":
		item_id = best_food(inventory.items)
	var f := GameData.food(item_id)
	if item_id == "" or f.is_empty() or inventory.count(item_id) <= 0:
		world.notify.rpc_id(peer_id, "Rien à manger", [])
		return
	if hunger >= hunger_max() - 1.0 and float(f.get("hp", 0)) <= 0.0:
		world.notify.rpc_id(peer_id, "Tu n'as pas faim", [])
		return
	inventory.remove(item_id)
	_push_inventory()
	hunger = minf(hunger_max(), hunger + float(f.get("hunger", 0)))
	sated_t = maxf(sated_t, float(f.get("sated_s", 0)))
	var hp := float(f.get("hp", 0))
	if hp > 0.0:
		health.heal(hp)
	elif hp < 0.0:
		health.apply_damage(minf(-hp, health.current_health - 1.0), 0, true)   # raw meat hurts, never kills
	var msg := Lang.t("Mangé : %s") % GameData.item_name(StringName(item_id))
	if hp < 0.0:
		msg += Lang.t(" (cru : -%d PV)") % int(-hp)
	world.notify.rpc_id(peer_id, msg, [])


# --- Riding ------------------------------------------------------------------------------

## Own tamed dino close enough to ride (big herbivores only), or null.
func mount_near() -> Dino:
	var best: Dino = null
	var best_d := MOUNT_RANGE
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.can_carry(peer_id) and dino.position.distance_to(position) < best_d:
			best = dino
			best_d = dino.position.distance_to(position)
	return best


var _push_v := Vector2.ZERO
var _stun_t := 0.0


## Host. Thrown back (and down for `stun` seconds) by a heavy blow; a rider is unseated.
func push(v: Vector2, stun := 0.0) -> void:
	_push_v += v
	_stun_t = maxf(_stun_t, stun)
	if mount_name != "" and stun > 0.0:
		_dismount("Renversé !")


func _mount() -> Dino:
	if mount_name == "":
		return null
	var world := get_tree().get_first_node_in_group("world")
	var d := world.dinos_root.get_node_or_null(mount_name) as Dino if world else null
	return d if d and not d.is_queued_for_deletion() else null


## F next to a big tamed herbivore: get on. F again: get off.
func request_mount() -> void:
	if multiplayer.is_server():
		_do_mount()
	else:
		_server_mount.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_mount() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_mount()


func _do_mount() -> void:
	if mount_name != "":
		_dismount("Tu descends de ta monture")
		return
	if is_down():
		return
	var d := mount_near()
	if d == null:
		return
	var saddle := String(GameData.survival().get("mount_item", ""))
	if saddle != "" and inventory.count(saddle) == 0:
		get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "Il te faut une selle pour monter (séchoir à peaux)", [])
		return
	mount_name = d.name
	d.rider_peer = peer_id
	position = d.position
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "En selle sur %s (F pour descendre)", [d.species.display_name])


## Host. Gets off (if riding); the dino stands where the player is and follows again.
func _dismount(why: String) -> void:
	var d := _mount()
	mount_name = ""
	if d:
		d.rider_peer = 0
		d.position = position + Vector2(10, 4)
	if why != "":
		get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, why, [])


func _exit_tree() -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_dismount("")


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
		if (d as Dino).owner_peer == peer_id and (d as Dino).order != Dino.Order.WORK:   # workers stay at their post
			(d as Dino).set_order(ally_order)
	var names := ["suivre", "attaquer ma cible", "rester ici"]
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "Ordre : %s", [names[ally_order]])
	_sync_order.rpc(ally_order)


@rpc("authority", "call_local", "reliable")
func _sync_order(o: int) -> void:
	ally_order = o as Dino.Order


@rpc("any_peer", "unreliable_ordered")
func _server_input(dir: Vector2, want_aim: Vector2, run: bool) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		input_dir = dir.limit_length(1.0)
		sprinting = run
		if want_aim.length() > 0.1:
			aim = want_aim.normalized()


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
	var upgrade := inventory.best_of_family(GameData.family(equipped))
	if upgrade != "":
		equipped = upgrade   # a better weapon of the same family was crafted: use it
	var w := GameData.weapon(equipped)
	if w.is_empty():
		equipped = "poing"
		w = GameData.weapon("poing")
	_attack_cd = float(w.get("cooldown", 0.4))
	if w.has("projectile_speed"):
		_shoot(w)
		return
	_show_attack.rpc(float(w["range"]), float(w.get("arc", 90)))
	var hit_any := false
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		if dino.is_tamed():
			continue
		if Combat.in_melee_arc(global_position, facing, dino.global_position, dino.species.placeholder_size.x * 0.4, w):
			var dmg := Combat.damage_for(w, dino.health.current_health)
			var kb := (dino.global_position - global_position).normalized() * float(w.get("knockback", 0))
			dino.take_hit(dmg, self, kb, GameData.family(equipped) == "lance")
			if not hit_any:
				assist_target = dino
			hit_any = true
	if not hit_any:
		_harvest_in_front()


func _shoot(w: Dictionary) -> void:
	var kind: String = w.get("ammo", "")
	var ammo := inventory.best_ammo(kind) if kind != "" else ""
	if kind != "" and (ammo == "" or not inventory.remove(ammo)):
		get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "Plus de munitions : %s", [GameData.item_name(StringName(kind))])
		return
	var bonus := float(GameData.items().get(ammo, {}).get("damage_bonus", 0))
	_push_inventory()
	_shot_counter += 1
	var world := get_tree().get_first_node_in_group("world")
	world.projectile_spawner.spawn(["A%d_%d" % [peer_id, _shot_counter], global_position + facing * 6.0, facing,
		float(w["projectile_speed"]), float(w["range"]), float(w["damage"]) + bonus, peer_id])


func request_use() -> void:
	if multiplayer.is_server():
		_do_use()
	else:
		_server_use.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_use() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_use()


## Uses a summoning item from the inventory, if any.
func _do_use() -> void:
	if is_down():
		return
	var world := get_tree().get_first_node_in_group("world")
	for id in inventory.items.keys():
		var def: Dictionary = GameData.items().get(id, {})
		if not def.has("summons"):
			continue
		var biome_needed: String = def.get("biome", "")
		if biome_needed != "" and world.biomes.biome_at(global_position) != biome_needed:
			world.notify.rpc_id(peer_id, "Il faut poser l'offrande en %s", [world.biomes.biome(biome_needed)["name"].to_lower()])
			return
		if not get_tree().get_nodes_in_group("bosses").is_empty():
			world.notify.rpc_id(peer_id, "Un boss est déjà là", [])
			return
		inventory.remove(id)
		_push_inventory()
		world.summon_boss(StringName(def["summons"]), global_position + facing * 110.0)
		return
	world.notify.rpc_id(peer_id, "Rien à utiliser", [])


func request_place(item_id: String) -> void:
	if multiplayer.is_server():
		_do_place(item_id)
	else:
		_server_place.rpc_id(1, item_id)


@rpc("any_peer", "reliable")
func _server_place(item_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_place(item_id)


## Places a structure item in front of the player.
func _do_place(item_id: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var kind: String = GameData.items().get(item_id, {}).get("placeable", "")
	if kind == "" or inventory.count(item_id) == 0 or is_down():
		return
	var is_wall := bool(GameData.structures()[kind].get("wall", false))
	var pos := global_position + facing * 20.0
	var rot := 0
	if is_wall:
		var slot := Structure.wall_slot(global_position, facing)
		pos = slot[0]
		rot = slot[1]
	if bool(GameData.structures()[kind].get("outpost", false)):
		var why: String = world.outpost_refusal(pos)
		if why != "":
			world.notify.rpc_id(peer_id, why, [])
			return
	if bool(GameData.structures()[kind].get("zoned", false)) and not world.in_build_zone(pos):
		world.notify.rpc_id(peer_id, "Hors de la zone de construction : pose-le près du vaisseau ou d'un avant-poste", [])
		return
	if not world.can_place_at(pos, is_wall):
		world.notify.rpc_id(peer_id, "Impossible de poser ici", [])
		return
	inventory.remove(item_id)
	_push_inventory()
	world.place_structure(kind, pos, rot)
	if not is_wall:
		world.notify.rpc_id(peer_id, "Posé : %s", [GameData.item_name(StringName(item_id))])


func request_dismantle() -> void:
	if multiplayer.is_server():
		_do_dismantle()
	else:
		_server_dismantle.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_dismantle() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_dismantle()


## Takes back the structure in front of the player (no loss).
func _do_dismantle() -> void:
	var world := get_tree().get_first_node_in_group("world")
	var probe := global_position + facing * 12.0
	var best: Structure = null
	var best_d := 18.0
	for st in world.structures_root.get_children():
		var d := (st as Node2D).position.distance_to(probe)
		if d < best_d and not st.is_queued_for_deletion():
			best = st
			best_d = d
	if best == null:
		world.notify.rpc_id(peer_id, "Rien à démonter", [])
		return
	if best.is_outpost():
		for k in best.stock:   # the chest empties into the bag of whoever takes the outpost down
			inventory.add(k, int(best.stock[k]))
		best.stock.clear()
	var item: String = world.dismantle(best)
	if item != "":
		give(item, 1)


func request_ship_deposit() -> void:
	if multiplayer.is_server():
		_do_ship_deposit()
	else:
		_server_ship_deposit.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_ship_deposit() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_ship_deposit()


## Puts all carried fuel into the ship's reserve (as much as fits).
func _do_ship_deposit() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if not world.near_ship(global_position):
		return
	var total := 0
	for fuel in world.field.data["energy_per_fuel"]:
		var used: int = world.field.deposit(fuel, inventory.count(fuel))
		if used > 0:
			inventory.remove(fuel, used)
			total += used
	_push_inventory()
	if total > 0:
		world.notify.rpc("J%d recharge le vaisseau (+%d charbon) : énergie %d/%d", [peer_id, total, world.field.energy, world.field.max_energy()])
	else:
		world.notify.rpc_id(peer_id, "Rien à déposer (ou réserve pleine)", [])


func request_ship_level(level: int) -> void:
	if multiplayer.is_server():
		_do_ship_level(level)
	else:
		_server_ship_level.rpc_id(1, level)


@rpc("any_peer", "reliable")
func _server_ship_level(level: int) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_ship_level(level)


func _do_ship_level(level: int) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if not world.near_ship(global_position):
		return
	world.field.set_level(level)
	world.push_field()
	world.notify.rpc("J%d règle le champ de force au niveau %d", [peer_id, world.field.level])


func request_jump(target: String) -> void:
	if multiplayer.is_server():
		_do_jump(target)
	else:
		_server_jump.rpc_id(1, target)


@rpc("any_peer", "reliable")
func _server_jump(target: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_jump(target)


func _do_jump(target: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world.near_ship(global_position):
		world.request_jump(target, peer_id)


func request_vote(yes: bool) -> void:
	if multiplayer.is_server():
		get_tree().get_first_node_in_group("world").cast_vote(peer_id, yes)
	else:
		_server_vote.rpc_id(1, yes)


@rpc("any_peer", "reliable")
func _server_vote(yes: bool) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		get_tree().get_first_node_in_group("world").cast_vote(peer_id, yes)


func request_equip(id: String) -> void:
	if multiplayer.is_server():
		_do_equip(id)
	else:
		_server_equip.rpc_id(1, id)


@rpc("any_peer", "reliable")
func _server_equip(id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_equip(id)


## id: an item, or a weapon family (hotbar keys 1 to 5): the best one carried of that family.
func _do_equip(id: String) -> void:
	var best := inventory.best_of_family(id)
	if best != "":
		id = best
	if id == "poing" or (GameData.is_weapon(id) and inventory.count(id) > 0):
		equipped = id


func request_next_weapon() -> void:
	if multiplayer.is_server():
		_do_next_weapon()
	else:
		_server_next_weapon.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_next_weapon() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_next_weapon()


func _do_next_weapon() -> void:
	var owned: Array[String] = ["poing"]
	for fam in ["gourdin", "lance", "epee", "arc"]:
		var best := inventory.best_of_family(fam)
		if best != "":
			owned.append(best)
	var cur := owned.find(inventory.best_of_family(GameData.family(equipped)))
	equipped = owned[(maxi(cur, 0) + 1) % owned.size()] if cur >= 0 or equipped == "poing" else owned[0]
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "En main : %s", [GameData.item_name(StringName(equipped))])


func _harvest_in_front() -> void:
	var best: ResourceNode = null
	var best_d := INF
	for n in get_tree().get_nodes_in_group("resource_nodes"):
		var node := n as ResourceNode
		if node.depleted:
			continue
		var to := node.global_position - global_position
		var d := to.length() - node.radius()
		if d <= ATTACK_RANGE * 0.6 and d < best_d and (to.length() < 8.0 or facing.dot(to.normalized()) > 0.2):
			best = node
			best_d = d
	if best:
		var res := best.harvest(inventory)
		if res.size() > 2:
			get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, res[2], [])
		if res[1] > 0:
			give(res[0], res[1])
			get_tree().get_first_node_in_group("world").codex_harvested(best.kind)


func _do_capture() -> void:
	if is_down():
		return
	var world := get_tree().get_first_node_in_group("world")
	# best wild dino in range for which we carry the right brew
	var best: Dino = null
	var best_score := -INF   # a 0 % chance still counts, so "trop vigoureux" can be said
	var missing_brew := ""
	var wild_one: Dino = null
	for d in get_tree().get_nodes_in_group("dinos"):
		var dino := d as Dino
		var dist := dino.global_position.distance_to(global_position)
		if dino.is_tamed() or dino.is_boss() or dist > CAPTURE_RANGE:
			continue
		if not dino.can_be_tamed():
			wild_one = dino
			continue
		var brew := String(dino.species.brew_id())
		if inventory.count(brew) == 0:
			missing_brew = brew
			continue
		var score := dino.capture.chance_with(StringName(brew)) * 1000.0 - dist
		if score > best_score:
			best = dino
			best_score = score
	if best == null:
		if wild_one and missing_brew == "":
			if wild_one.is_mini() and wild_one.species.tameable:
				world.notify.rpc_id(peer_id, "%s se méfie : on a menacé son troupeau", [wild_one.shown_name()])
			else:
				world.notify.rpc_id(peer_id, "%s ne s'apprivoise pas : prélève un échantillon pour le labo", [wild_one.species.display_name])
		elif missing_brew != "":
			world.notify.rpc_id(peer_id, "Il te faut : %s", [GameData.item_name(StringName(missing_brew))])
		else:
			world.notify.rpc_id(peer_id, "Aucun dino à portée", [])
		return
	var brew_id := best.species.brew_id()
	var chance := best.capture.chance_with(brew_id)
	if chance <= 0.0:
		world.notify.rpc_id(peer_id, "%s est trop vigoureux : affaiblis-le d'abord", [best.species.display_name])
		return
	inventory.remove(String(brew_id))   # consumed on every attempt
	_push_inventory()
	var record := best.capture.try_capture(brew_id, stable_id)
	if record:
		best.become_tamed(peer_id, record)
		world.notify.rpc("%s apprivoisé par J%d !", [best.species.display_name, peer_id])
		world.codex_tamed(String(best.species_id))
	else:
		world.notify.rpc_id(peer_id, "Il recrache le breuvage (%d %%)", [roundi(chance * 100.0)])


func request_craft(key: int) -> void:
	if multiplayer.is_server():
		_do_craft(key)
	else:
		_server_craft.rpc_id(1, key)


@rpc("any_peer", "reliable")
func _server_craft(key: int) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_craft(key)


func _do_craft(key: int) -> void:
	var recipe := GameData.recipe_for_key(key)
	var world := get_tree().get_first_node_in_group("world")
	if recipe == "":
		return
	if not world.recipe_unlocked(recipe):
		world.notify.rpc_id(peer_id, "Recette encore inconnue", [])
		return
	var station := GameData.recipe_station(recipe)
	if not world.near_station(global_position, station):
		world.notify.rpc_id(peer_id, "Il faut être près : %s", [GameData.station_name(station).to_lower()])
		return
	if inventory.craft(recipe):
		world.notify.rpc_id(peer_id, "Fabriqué : %s", [GameData.item_name(StringName(recipe))])
		_push_inventory()
	else:
		var need := []
		for input in GameData.recipes()[recipe]["inputs"]:
			need.append("%d %s" % [GameData.recipes()[recipe]["inputs"][input], GameData.item_name(StringName(input))])
		world.notify.rpc_id(peer_id, "Il manque des ingrédients (%s)", [", ".join(need)])


func give(item: String, n: int) -> void:
	inventory.add(item, n)
	_push_inventory()
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, "+%d %s", [n, GameData.item_name(StringName(item))])


## Best armor carried ("" = none): it is worn automatically.
static func best_armor(inv: Dictionary) -> String:
	var best := ""
	var best_v := 0.0
	for id in inv:
		var v := float(GameData.items().get(id, {}).get("armor", 0))
		if v > best_v and int(inv[id]) > 0:
			best = String(id)
			best_v = v
	return best


func _push_inventory() -> void:
	if health:
		var armor := best_armor(inventory.items)
		health.damage_factor = 1.0 - float(GameData.items().get(armor, {}).get("armor", 0))
	if peer_id == multiplayer.get_unique_id():
		inv_view = inventory.to_dict()
	else:
		_receive_inventory.rpc_id(peer_id, inventory.to_dict())


@rpc("authority", "reliable")
func _receive_inventory(d: Dictionary) -> void:
	inv_view = d


var _swing_range := 18.0
var _swing_arc := 100.0


@rpc("authority", "call_local", "reliable")
func _show_attack(rng: float, arc_deg: float) -> void:
	_flash = 0.15
	_swing_range = rng
	_swing_arc = arc_deg


func _draw() -> void:
	# build preview: where the next palisade would go
	if is_local() and (int(inv_view.get("palissade", 0)) > 0 or int(inv_view.get("portail", 0)) > 0):
		var slot := Structure.wall_slot(global_position, facing)
		var sz := Vector2(4, 16) if slot[1] == 1 else Vector2(16, 4)
		draw_rect(Rect2(slot[0] - global_position - sz / 2.0, sz), Color(1, 1, 1, 0.35), false, 1.0)
	var col: Color = PEER_COLORS[0] if peer_id == 1 else PEER_COLORS[1 + peer_id % 3]
	var lift := 0.0
	var m := _mount()
	if m:
		lift = m.saddle_height()
	else:
		draw_set_transform(Vector2(0, 6), 0.0, Vector2(1.0, 0.4))
		draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.25))
	draw_set_transform(Vector2(0, -lift))
	draw_rect(Rect2(-5, -8, 10, 14), col)
	draw_rect(Rect2(-5, -8, 10, 14), Color.BLACK, false, 1.0)
	draw_line(Vector2.ZERO, facing * 9.0, Color.WHITE, 1.0)
	if _flash > 0.0:
		var half := deg_to_rad(_swing_arc / 2.0)
		draw_arc(Vector2.ZERO, _swing_range, facing.angle() - half, facing.angle() + half, 10, Color(1, 1, 1, 0.8), 1.0)
	if health:
		draw_rect(Rect2(-8, -13, 16, 2), Color(0.2, 0, 0))
		draw_rect(Rect2(-8, -13, 16 * health.ratio(), 2), Color(0.3, 1, 0.3))
	draw_set_transform(Vector2.ZERO)



# --- Sending resources to the ship, and coming back to it --------------------------------

func request_send_home() -> void:
	if multiplayer.is_server():
		_do_send_home()
	else:
		_server_send_home.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_send_home() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_send_home()


## Uses one beacon: every carried resource goes to the ship's hold.
func _do_send_home() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if is_down():
		return
	if inventory.count("balise_renvoi") <= 0:
		world.notify.rpc_id(peer_id, "Il faut une balise de renvoi (établi)", [])
		return
	var sent := move_resources_to(world.ship_hold)
	if sent == 0:
		world.notify.rpc_id(peer_id, "Aucune ressource à envoyer", [])
		return
	inventory.remove("balise_renvoi")
	_push_inventory()
	world.push_hold()
	world.notify.rpc_id(peer_id, "%d ressources envoyées au vaisseau", [sent])


## Moves every resource item (not tools, weapons, brews or structures) into `hold`. Returns the count.
func move_resources_to(hold: Inventory) -> int:
	var sent := 0
	for id in inventory.items.keys():
		if GameData.items().get(id, {}).get("resource", false):
			var n := inventory.count(id)
			inventory.remove(id, n)
			hold.add(id, n)
			sent += n
	return sent


func request_recall() -> void:
	if multiplayer.is_server():
		_do_recall()
	else:
		_server_recall.rpc_id(1)


@rpc("any_peer", "reliable")
func _server_recall() -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_recall()


## T: plants a return anchor (item, used up). Stand still while it charges (20 s), then back to the ship.
## Moving or being hit cancels it: it is a way home, not an escape button.
func _do_recall() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if is_down():
		return
	if _recall_t > 0.0:
		_cancel_recall("Téléportation annulée")
		return
	if world.near_ship(global_position):
		world.notify.rpc_id(peer_id, "Tu es déjà au vaisseau", [])
		return
	var item := String(world.field.data.get("recall_item", ""))
	if item != "" and inventory.count(item) <= 0:
		world.notify.rpc_id(peer_id, "Il faut une %s (établi)", [GameData.item_name(StringName(item)).to_lower()])
		return
	start_travel(world.ship_position() + Vector2(0, 26), "le vaisseau", float(world.field.data["recall_seconds"]),
		float(world.field.data["recall_cost"]), item)


## Host. Teleport after standing still `seconds`, paid with ship energy (and an item if given).
func start_travel(dest: Vector2, label: String, seconds: float, cost: float, item: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if is_down():
		return
	if world.field.energy < cost:
		world.notify.rpc_id(peer_id, "Pas assez d'énergie au vaisseau (%d requis)", [int(cost)])
		return
	_recall_t = seconds
	_recall_from = global_position
	_recall_dest = dest
	_recall_label = label
	_recall_cost = cost
	_recall_item = item
	_last_hp = health.current_health
	world.notify.rpc_id(peer_id, "Téléportation vers %s dans %d s : ne bouge pas", [label, int(seconds)])


func _cancel_recall(why: String) -> void:
	_recall_t = 0.0
	get_tree().get_first_node_in_group("world").notify.rpc_id(peer_id, why, [])


func _tick_recall(delta: float) -> void:
	if _recall_t <= 0.0:
		return
	if global_position.distance_to(_recall_from) > 6.0:
		_cancel_recall("Téléportation annulée : tu as bougé")
		return
	_recall_t -= delta
	if _recall_t > 0.0:
		return
	_recall_t = 0.0
	var world := get_tree().get_first_node_in_group("world")
	if world.field.energy < _recall_cost:
		world.notify.rpc_id(peer_id, "Pas assez d'énergie au vaisseau", [])
		return
	if _recall_item != "" and not inventory.remove(_recall_item, 1):
		world.notify.rpc_id(peer_id, "Plus d'ancre de retour", [])
		return
	if _recall_item != "":
		_push_inventory()
	world.field.energy -= _recall_cost
	world.push_field()
	var mount := _mount()
	# allies that follow come along (the mount too)
	for d in world.dinos_root.get_children():
		var dino := d as Dino
		if dino.is_tamed() and dino.owner_peer == peer_id and dino.order == Dino.Order.FOLLOW \
				and dino.position.distance_to(global_position) < 300.0 and dino != mount:
			dino.position = _recall_dest + Vector2(randf_range(-20, 20), randf_range(8, 24))
	position = _recall_dest
	if mount:
		mount.position = _recall_dest
	world.notify.rpc_id(peer_id, "Arrivée : %s (-%d énergie)", [_recall_label, int(_recall_cost)])


## Passage stones and ship console: travel to another stone or to the ship.
func request_travel(dest_id: String) -> void:
	if multiplayer.is_server():
		get_tree().get_first_node_in_group("world").travel_request(self, dest_id)
	else:
		_server_travel.rpc_id(1, dest_id)


@rpc("any_peer", "reliable")
func _server_travel(dest_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		get_tree().get_first_node_in_group("world").travel_request(self, dest_id)


func request_quest(action: String, qid: String) -> void:
	if multiplayer.is_server():
		get_tree().get_first_node_in_group("world").quest_request(self, action, qid)
	else:
		_server_quest.rpc_id(1, action, qid)


@rpc("any_peer", "reliable")
func _server_quest(action: String, qid: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		get_tree().get_first_node_in_group("world").quest_request(self, action, qid)


func request_lab(action: String, item_id: String) -> void:
	if multiplayer.is_server():
		get_tree().get_first_node_in_group("world").lab_request(self, action, item_id)
	else:
		_server_lab.rpc_id(1, action, item_id)


@rpc("any_peer", "reliable")
func _server_lab(action: String, item_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		get_tree().get_first_node_in_group("world").lab_request(self, action, item_id)


func request_hold(action: String, item_id: String) -> void:
	if multiplayer.is_server():
		_do_hold(action, item_id)
	else:
		_server_hold.rpc_id(1, action, item_id)


@rpc("any_peer", "reliable")
func _server_hold(action: String, item_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_hold(action, item_id)


## At the ship console: "deposit" puts every resource in the hold, "take" takes all of one item.
func _do_hold(action: String, item_id: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	if not world.near_ship(global_position):
		return
	if action == "deposit":
		move_resources_to(world.ship_hold)
	elif action == "take":
		var n: int = world.ship_hold.count(item_id)
		if n > 0:
			world.ship_hold.remove(item_id, n)
			inventory.add(item_id, n)
	_push_inventory()
	world.push_hold()



# --- Outposts -------------------------------------------------------------------------------

## At an outpost: "fuel" (charcoal into its reserve), "store" (resources into its chest), "take" an item.
func request_outpost(action: String, item_id: String) -> void:
	if multiplayer.is_server():
		get_tree().get_first_node_in_group("world").outpost_request(self, action, item_id)
	else:
		_server_outpost.rpc_id(1, action, item_id)


@rpc("any_peer", "reliable")
func _server_outpost(action: String, item_id: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		get_tree().get_first_node_in_group("world").outpost_request(self, action, item_id)


# --- Work posts ----------------------------------------------------------------------------

func request_post(action: String) -> void:
	if multiplayer.is_server():
		_do_post(action)
	else:
		_server_post.rpc_id(1, action)


@rpc("any_peer", "reliable")
func _server_post(action: String) -> void:
	if multiplayer.is_server() and multiplayer.get_remote_sender_id() == peer_id:
		_do_post(action)


## "assign": following allies start working; "release": your workers follow you; "take": collect the stock.
func _do_post(action: String) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var post: Structure = world.post_near(global_position)
	if post == null:
		return
	match action:
		"assign":
			world.assign_workers(self, post)
		"release":
			world.release_workers(self, post)
		"take":
			world.take_post_stock(self, post)
