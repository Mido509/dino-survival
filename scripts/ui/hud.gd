class_name Hud
extends CanvasLayer
## In-game interface, built in code (no art yet). Viewport is 640x360, scaled up.
## Top: health + biome (left), boss bar (center), allies (right).
## Bottom: weapon/brew hotbar (center), messages (left), hints (right).
## Panels: crafting [C], inventory [I], journal [J], pause menu [Esc].

signal craft_requested(recipe_key: int)
signal place_requested(item_id: String)
signal eat_requested(item_id: String)
signal ship_deposit_requested
signal ship_level_requested(level: int)
signal hold_requested(action: String, item_id: String)
signal post_requested(action: String)
signal jump_requested(era: String)
signal lab_requested(action: String, item_id: String)
signal quest_requested(action: String, qid: String)
signal vote_cast(yes: bool)
signal travel_requested(dest_id: String)
signal resume_requested
signal save_requested
signal quit_requested

const FONT := 8
const WEAPONS := ["poing", "gourdin", "lance", "epee", "arc"]
const BREWS := ["breuvage_herbivore", "breuvage_carnivore"]
const MESSAGE_LIFE := 6.0
const KEY_HINTS := "[F] utiliser   [C] fabriquer   [I] inventaire   [J] journal   [M] carte   [Échap] menu et touches"
const OK := Color(0.55, 0.95, 0.5)
const MISSING := Color(1.0, 0.45, 0.4)

var health_bar: ProgressBar
var health_text: Label
var stamina_bar: ProgressBar
var hunger_bar: ProgressBar
var biome_label: Label
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: ProgressBar
var allies_label: Label
var clock_label: Label
var hotbar: HBoxContainer
var _slots := {}
var log_box: VBoxContainer
var _msgs: Array = []   # [Label, time_left]
var craft_panel: PanelContainer
var craft_list: VBoxContainer
var inv_panel: PanelContainer
var inv_grid: GridContainer
var pause_panel: PanelContainer
var ship_panel: PanelContainer
var ship_info: Label
var ship_bar: ProgressBar
var field_label: Label
var era_row: HBoxContainer
var _era_hash := -1
var vote_panel: PanelContainer
var vote_label: Label
var _vote_t := 0.0
var _vote_name := ""
var _last_inv_hash := -1
## Which stations are in range right now ("" = by hand).
var _near := {"": true}


var hints: Label
var options_panel: OptionsPanel
var _loading: ColorRect
var _loading_label: Label


## Full-screen loading curtain while a map is generated or received ("" hides it).
func show_loading(text: String) -> void:
	if _loading == null:
		_loading = ColorRect.new()
		_loading.color = Color(0.06, 0.07, 0.06)
		_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
		_loading.mouse_filter = Control.MOUSE_FILTER_STOP
		_loading_label = _label("")
		_loading_label.set_anchors_preset(Control.PRESET_CENTER)
		_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_loading_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_loading_label.grow_vertical = Control.GROW_DIRECTION_BOTH
		_loading.add_child(_loading_label)
		add_child(_loading)
	_loading.visible = text != ""
	_loading_label.text = text


func _ready() -> void:
	layer = 5
	var top_left := VBoxContainer.new()
	top_left.position = Vector2(6, 5)
	add_child(top_left)
	var hb := HBoxContainer.new()
	top_left.add_child(hb)
	health_bar = _bar(Vector2(80, 7), Color(0.85, 0.2, 0.2))
	hb.add_child(health_bar)
	health_text = _label("")
	hb.add_child(health_text)
	stamina_bar = _bar(Vector2(80, 3), Color(0.95, 0.8, 0.3))
	stamina_bar.max_value = Player.STAMINA_MAX
	top_left.add_child(stamina_bar)
	hunger_bar = _bar(Vector2(80, 3), Color(0.9, 0.55, 0.2))
	hunger_bar.tooltip_text = "Faim"
	top_left.add_child(hunger_bar)
	biome_label = _label("")
	biome_label.modulate = Color(1, 1, 0.8)
	top_left.add_child(biome_label)

	boss_box = VBoxContainer.new()
	boss_box.position = Vector2(220, 4)
	boss_box.custom_minimum_size = Vector2(200, 0)
	boss_box.hide()
	add_child(boss_box)
	boss_name = _label("")
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(boss_name)
	boss_bar = _bar(Vector2(200, 6), Color(0.75, 0.15, 0.1))
	boss_box.add_child(boss_bar)

	allies_label = _label("")
	allies_label.position = Vector2(300, 5)
	allies_label.custom_minimum_size = Vector2(334, 0)
	allies_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(allies_label)

	hotbar = HBoxContainer.new()
	hotbar.add_theme_constant_override("separation", 2)
	add_child(hotbar)
	var i := 1
	for id in WEAPONS:
		_slots[id] = _slot(Controls.top_row_label(i), GameData.item_name(StringName(id)))
		i += 1
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(6, 0)
	hotbar.add_child(sep)
	for id in BREWS:
		_slots[id] = _slot("E", GameData.item_name(StringName(id)))

	log_box = VBoxContainer.new()
	log_box.position = Vector2(6, 250)
	log_box.add_theme_constant_override("separation", 0)
	add_child(log_box)

	clock_label = _label("")
	clock_label.position = Vector2(300, 27)
	clock_label.custom_minimum_size = Vector2(334, 0)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(clock_label)
	field_label = _label("")
	field_label.position = Vector2(300, 16)
	field_label.custom_minimum_size = Vector2(334, 0)
	field_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(field_label)

	hints = _label(KEY_HINTS)
	hints.modulate = Color(1, 1, 1, 0.6)
	hints.position = Vector2(6, 348)
	add_child(hints)

	_build_craft_panel()
	_build_inventory_panel()
	_build_pause_panel()
	_build_ship_panel()
	_build_post_panel()
	_build_codex_panel()
	_build_talk_panel()
	_build_travel_panel()
	_build_outpost_panel()
	map_view = MapView.new()
	map_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_view.hide()
	add_child(map_view)
	_build_keys_panel()
	options_panel = OptionsPanel.new()
	add_child(options_panel)
	_build_actions_panel()
	_build_vote_panel()


# ---------------------------------------------------------------- per-frame update

var _world: Node


func refresh(me: Player, world: Node) -> void:
	_world = world
	hints.visible = bool(Settings.get_value("aide_touches"))
	hints.text = Controls.PAD_HINTS if Controls.pad_active else KEY_HINTS
	if me == null:
		return
	health_bar.max_value = me.health.max_health
	health_bar.value = me.health.current_health
	health_text.text = " %d/%d" % [me.health.current_health, me.health.max_health]
	stamina_bar.value = me.stamina
	stamina_bar.visible = me.stamina < Player.STAMINA_MAX - 0.5
	hunger_bar.max_value = me.hunger_max()
	hunger_bar.value = me.hunger
	hunger_bar.modulate = Color(1, 0.35, 0.3) if me.hunger <= 0.0 else (Color(1, 0.75, 0.5) if me.is_hungry() else Color.WHITE)
	if world.biomes:
		biome_label.text = Lang.t(world.biomes.biome(world.biomes.biome_at(me.position))["name"])
	if codex_panel and codex_panel.visible:
		_refresh_codex(me, world)
	if talk_panel and talk_panel.visible and is_instance_valid(_talk_v):
		if me.position.distance_to(_talk_v.position) > 90.0:
			talk_panel.hide()
		else:
			_refresh_talk_quests(me, world)
	# boss
	var bosses := world.get_tree().get_nodes_in_group("bosses")
	for m in world.get_tree().get_nodes_in_group("minibosses"):   # a mini-boss close by gets the bar too
		if not (m as Dino).is_tamed() and (m as Node2D).position.distance_to(me.position) < 400.0:
			bosses.append(m)
	boss_box.visible = not bosses.is_empty()
	if not bosses.is_empty():
		var b := bosses[0] as Dino
		boss_name.text = b.shown_name() if b.is_mini() else b.species.display_name
		boss_bar.max_value = b.health.max_health
		boss_bar.value = b.health.current_health
	# allies
	var tamed := 0
	for d in world.dinos_root.get_children():
		if (d as Dino).owner_peer == me.peer_id:
			tamed += 1
	var orders := ["suivre", "attaquer", "rester"]
	allies_label.text = Lang.t("Dinos : %d   Ordre : %s") % [tamed, Lang.t(orders[me.ally_order])] if tamed else Lang.t("Aucun dino apprivoisé")
	if me.mount_name != "":
		allies_label.text += "   (à dos de dino)"
	var ck: Clock = world.clock
	clock_label.text = Lang.t("Jour %d, %s, %s %s%s") % [ck.day_index(), Lang.t(ck.season()["name"]).to_lower(), ck.phase_name(), ck.hour_text(), Lang.t(", pluie") if ck.raining else ""]
	clock_label.modulate = Color(0.75, 0.8, 1.0) if ck.is_night() else Color(1, 0.95, 0.8)
	# force field
	var f: ForceField = world.field
	if f.mode == ForceField.REST and f.energy > 0.0:
		field_label.text = Lang.t("Champ au repos (personne au vaisseau)   énergie %d/%d") % [f.energy, f.max_energy()]
		field_label.modulate = Color(0.7, 0.8, 0.9)
	elif f.is_up():
		var mins := f.minutes_left()
		field_label.text = Lang.t("Champ niv. %d" if f.mode == ForceField.ACTIVE else "Champ en veille, niv. %d") % f.effective_level() + Lang.t("   énergie %d/%d   (%s)") % [f.energy, f.max_energy(), Lang.t("%d min") % mins if mins < 999 else Lang.t("stable")]
		field_label.modulate = Color(0.7, 0.9, 1.0) if f.energy > 15 else Color(1, 0.6, 0.4)
	else:
		field_label.text = Lang.t("Champ de force ÉTEINT   énergie %d/%d") % [f.energy, f.max_energy()]
		field_label.modulate = Color(1, 0.45, 0.4)
	if post_panel.visible:
		_refresh_post(world, me)
	if outpost_panel.visible:
		_refresh_outpost(world, me)
	if travel_panel.visible:
		if not is_instance_valid(_travel_from) or me.position.distance_to(_travel_from.position) > Waystone.USE_RANGE * 2.0:
			travel_panel.hide()
		else:
			_refresh_travel_row(_travel_list, world, _travel_from.id)
	if ship_panel.visible:
		if not world.near_ship(me.position):
			ship_panel.hide()
		else:
			ship_bar.max_value = f.max_energy()
			ship_bar.value = f.energy
			_refresh_eras(world)
			_refresh_hold(world)
			_refresh_modules(world, me)
			_refresh_travel_row(ship_travel_row, world, "vaisseau")
			ship_info.text = Lang.t("Niveau %d / %d   rayon %d px   %s\nCharbon porté : %d") % [f.level, f.max_level(), f.radius(),
				Lang.t("consommation %d/min") % int(f.per_minute()) if f.level > 0 else Lang.t("éteint"), int(me.inv_view.get("charbon", 0))]
	# hotbar
	var inv: Dictionary = me.inv_view
	for id in WEAPONS:
		# a slot is a weapon family: it shows the best one carried (copper lance before stone lance)
		var best := _best_of_family(inv, id)
		var owned: bool = id == "poing" or best != ""
		var slot: PanelContainer = _slots[id]
		slot.modulate = Color(1, 1, 1, 1.0 if owned else 0.3)
		_set_slot_selected(slot, GameData.family(me.equipped) == id)
		(slot.get_meta("name") as Label).text = GameData.item_name(StringName(best if best != "" else id)).replace(" en silex", "")
		var count: Label = slot.get_meta("count")
		var arrows := 0
		for a in inv:
			if GameData.items().get(a, {}).get("ammo_of", "") == "fleche":
				arrows += int(inv[a])
		count.text = Lang.t("%d fl.") % arrows if id == "arc" and owned else ""
	for id in BREWS:
		var slot: PanelContainer = _slots[id]
		var n := int(inv.get(id, 0))
		slot.modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.3)
		(slot.get_meta("count") as Label).text = "x%d" % n if n > 0 else ""
	hotbar.position = Vector2((640 - hotbar.size.x) / 2.0, 316)
	# panels depend on the inventory and on nearby stations: rebuild only when that changed
	var near := {"": true}
	for st in GameData.structures():
		near[st] = world.near_station(me.position, st)
	_near = near
	var h := [inv, near].hash()
	if h != _last_inv_hash:
		_last_inv_hash = h
		if craft_panel.visible:
			_fill_craft_list(inv)
		if inv_panel.visible:
			_fill_inventory(inv)
		return
		if inv_panel.visible:
			_fill_inventory(inv)


func _process(delta: float) -> void:
	_pad_focus()
	if vote_panel and vote_panel.visible:
		_vote_t -= delta
		(vote_panel.get_meta("body") as VBoxContainer).get_child(0).text = Lang.t("Vote de saut vers le %s  (%d s)") % [_vote_name, maxf(0.0, _vote_t)]
	for m in _msgs.duplicate():
		m[1] -= delta
		var lbl: Label = m[0]
		lbl.modulate.a = clampf(m[1], 0.0, 1.0)
		if m[1] <= 0.0:
			lbl.queue_free()
			_msgs.erase(m)


func message(text: String) -> void:
	var lbl := _label(text)
	log_box.add_child(lbl)
	_msgs.append([lbl, MESSAGE_LIFE])
	while _msgs.size() > 6:
		(_msgs[0][0] as Label).queue_free()
		_msgs.pop_front()


# ---------------------------------------------------------------- panels

func toggle_craft(inv: Dictionary) -> void:
	inv_panel.hide()
	craft_panel.visible = not craft_panel.visible
	if craft_panel.visible:
		_fill_craft_list(inv)


func toggle_inventory(inv: Dictionary) -> void:
	craft_panel.hide()
	inv_panel.visible = not inv_panel.visible
	if inv_panel.visible:
		_fill_inventory(inv)


func toggle_pause(can_save: bool) -> void:
	pause_panel.visible = not pause_panel.visible
	(pause_panel.get_meta("save") as Button).visible = can_save


func any_panel_open() -> bool:
	return craft_panel.visible or inv_panel.visible or pause_panel.visible or ship_panel.visible or post_panel.visible \
		or codex_panel.visible or talk_panel.visible or travel_panel.visible or map_view.visible or keys_panel.visible \
		or outpost_panel.visible or options_panel.visible or actions_panel.visible


func close_panels() -> void:
	map_view.hide()
	keys_panel.hide()
	_rebinding = ""
	craft_panel.hide()
	inv_panel.hide()
	pause_panel.hide()
	ship_panel.hide()
	post_panel.hide()
	codex_panel.hide()
	talk_panel.hide()
	travel_panel.hide()
	outpost_panel.hide()
	options_panel.hide()
	actions_panel.hide()
	_closed_frame = Engine.get_process_frames()


var post_panel: PanelContainer
var post_info: Label


func toggle_post() -> void:
	craft_panel.hide()
	inv_panel.hide()
	ship_panel.hide()
	post_panel.visible = not post_panel.visible


func _build_post_panel() -> void:
	post_panel = _panel(Vector2(240, 110), "Poste de travail  [F]")
	var body: VBoxContainer = post_panel.get_meta("body")
	post_info = _label("")
	body.add_child(post_info)
	for spec in [["Mettre au travail mes dinos qui me suivent", "assign"], ["Rappeler mes dinos", "release"], ["Prendre la production", "take"]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var action: String = spec[1]
		b.pressed.connect(func(): post_requested.emit(action))
		body.add_child(b)


func _refresh_post(world: Node, me: Node2D) -> void:
	var post: Structure = world.post_near(me.position)
	if post == null:
		post_panel.hide()
		return
	var parts: Array[String] = []
	for k in post.stock:
		parts.append("%s x%d" % [GameData.item_name(StringName(k)), int(post.stock[k])])
	post_info.text = Lang.t("Ouvriers : %d / %d\nProduction : %s  (max %d)") % [post.workers, int(WorkRules.data()["workers_per_post"]),
		", ".join(parts) if not parts.is_empty() else Lang.t("rien pour l'instant"), int(WorkRules.data()["stock_cap"])]


func toggle_ship() -> void:
	craft_panel.hide()
	inv_panel.hide()
	ship_panel.visible = not ship_panel.visible


func _build_ship_panel() -> void:
	ship_panel = _panel(Vector2(260, 190), "Vaisseau  [F]")
	var body: VBoxContainer = ship_panel.get_meta("body")
	ship_bar = _bar(Vector2(200, 7), Color(0.4, 0.75, 1.0))
	body.add_child(ship_bar)
	ship_info = _label("")
	body.add_child(ship_info)
	var row := HBoxContainer.new()
	body.add_child(row)
	var dep := Button.new()
	dep.text = "Déposer le charbon"
	dep.add_theme_font_size_override("font_size", FONT)
	dep.focus_mode = Control.FOCUS_NONE
	dep.pressed.connect(func(): ship_deposit_requested.emit())
	row.add_child(dep)
	for spec in [["Niveau -", -1], ["Niveau +", 1]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var delta: int = spec[1]
		b.pressed.connect(func(): ship_level_requested.emit(delta))
		row.add_child(b)
	var ht := _label("Soute (commune)")
	ht.modulate = Color(1, 0.85, 0.4)
	body.add_child(ht)
	var put := Button.new()
	put.text = "Tout déposer"
	put.add_theme_font_size_override("font_size", FONT)
	put.focus_mode = Control.FOCUS_NONE
	put.pressed.connect(func(): hold_requested.emit("deposit", ""))
	body.add_child(put)
	hold_grid = GridContainer.new()
	hold_grid.columns = 3
	body.add_child(hold_grid)
	modules_button = Button.new()
	modules_button.text = "Modules"
	modules_button.add_theme_font_size_override("font_size", FONT)
	modules_button.focus_mode = Control.FOCUS_NONE
	modules_button.modulate = Color(1, 0.85, 0.4)
	modules_button.pressed.connect(func(): modules_box.visible = not modules_box.visible)
	body.add_child(modules_button)
	modules_box = VBoxContainer.new()
	modules_box.visible = false   # folded: the ship panel is already tall
	body.add_child(modules_box)
	var t := _label(Lang.t("Voyager (saut : %d énergie, vote du groupe)") % 20)
	t.modulate = Color(1, 0.85, 0.4)
	body.add_child(t)
	ship_panel.set_meta("jump_title", t)
	era_row = HBoxContainer.new()
	body.add_child(era_row)
	var tt := _label(Lang.t("Pierres de passage (%d énergie)") % 4)
	tt.modulate = Color(1, 0.85, 0.4)
	body.add_child(tt)
	ship_panel.set_meta("travel_title", tt)
	ship_travel_row = HFlowContainer.new()
	body.add_child(ship_travel_row)


var ship_travel_row: HFlowContainer
var travel_panel: PanelContainer
var _travel_list: HFlowContainer
var _travel_from: Waystone
var _travel_hashes := {}


func _build_travel_panel() -> void:
	travel_panel = _panel(Vector2(240, 70), "Pierre de passage  [F]")
	var body: VBoxContainer = travel_panel.get_meta("body")
	var info := _label("")
	body.add_child(info)
	travel_panel.set_meta("info", info)
	_travel_list = HFlowContainer.new()
	body.add_child(_travel_list)


## F next to a passage stone: where it can take you (or why not yet).
func open_travel(ws: Waystone) -> void:
	close_panels()
	_travel_from = ws
	(travel_panel.get_meta("body") as VBoxContainer).get_child(0).text = Lang.t("Pierre de passage : ") + Lang.t(ws.label)
	travel_panel.show()


## Buttons for every destination switched on, except where you are. Rebuilt only when that changes.
func _refresh_travel_row(row: Container, world: Node, here: String) -> void:
	var cost := int(world.field.data["waystone_cost"])
	var dests: Array = world.travel_destinations()
	var active: bool = here == "vaisseau" or world.waystones_on.has(here) or world.outpost_by_name(here) != null
	var h := [dests, here, active, world.field.energy >= cost].hash()
	if _travel_hashes.get(row, 0) == h:
		return
	_travel_hashes[row] = h
	if row == outpost_travel_row:
		pass
	elif row == _travel_list:
		(travel_panel.get_meta("info") as Label).text = (Lang.t("Voyager vers (%d énergie du vaisseau, 3 s sans bouger) :") % cost) if active \
			else "Cette pierre dort encore."
	else:
		(ship_panel.get_meta("travel_title") as Label).text = Lang.t("Pierres de passage (%d énergie)") % cost
	for c in row.get_children():
		c.queue_free()
	if not active:
		return
	var any := false
	for d in dests:
		if d[0] == here:
			continue
		any = true
		var b := Button.new()
		b.text = Lang.t(d[1]) if d[1] is String else d[1]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = world.field.energy < cost
		var id: String = d[0]
		b.pressed.connect(func():
			travel_requested.emit(id)
			close_panels())
		row.add_child(b)
	if not any:
		row.add_child(_label("Aucune pierre activée : va les toucher sur la carte."))


# --- Outpost [F] ------------------------------------------------------------------------------

signal outpost_requested(action: String, item_id: String)

var outpost_panel: PanelContainer
var outpost_info: Label
var outpost_grid: GridContainer
var outpost_travel_row: HFlowContainer
var _outpost: Structure
var _outpost_hash := 0


func _build_outpost_panel() -> void:
	outpost_panel = _panel(Vector2(260, 150), "Avant-poste  [F]")
	var body: VBoxContainer = outpost_panel.get_meta("body")
	outpost_info = _label("")
	body.add_child(outpost_info)
	var row := HBoxContainer.new()
	body.add_child(row)
	for spec in [["Déposer le charbon", "fuel"], ["Tout déposer au coffre", "store"]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var action: String = spec[1]
		b.pressed.connect(func(): outpost_requested.emit(action, ""))
		row.add_child(b)
	var ct := _label("Coffre")
	ct.modulate = Color(1, 0.85, 0.4)
	body.add_child(ct)
	outpost_grid = GridContainer.new()
	outpost_grid.columns = 3
	body.add_child(outpost_grid)
	var tt := _label("Pierre de passage (énergie du vaisseau)")
	tt.modulate = Color(1, 0.85, 0.4)
	body.add_child(tt)
	outpost_travel_row = HFlowContainer.new()
	body.add_child(outpost_travel_row)


func open_outpost(st: Structure) -> void:
	close_panels()
	_outpost = st
	_outpost_hash = 0
	outpost_panel.show()


func _refresh_outpost(world: Node, me: Player) -> void:
	if not is_instance_valid(_outpost) or me.position.distance_to(_outpost.position) > 60.0:
		outpost_panel.hide()
		return
	var cfg := Structure.ocfg()
	var state := Lang.t("repos (personne autour)") if _outpost.field_mode == ForceField.REST else Lang.t("actif" if _outpost.field_mode == ForceField.ACTIVE else "veille")
	outpost_info.text = Lang.t("Champ %d px : %s%s\nÉnergie %d / %d (1 charbon = %d)   Charbon porté : %d") % [int(cfg.get("field_radius", 150)), state,
		"" if _outpost.energy > 0.0 else Lang.t(", ÉTEINT"), _outpost.energy, int(cfg.get("max_energy", 50)),
		int(world.field.data["energy_per_fuel"].get("charbon", 10)), int(me.inv_view.get("charbon", 0))]
	_refresh_travel_row(outpost_travel_row, world, String(_outpost.name))
	var h := _outpost.stock.hash()
	if h == _outpost_hash:
		return
	_outpost_hash = h
	for c in outpost_grid.get_children():
		c.queue_free()
	if _outpost.stock.is_empty():
		outpost_grid.add_child(_label("vide"))
	for id in _outpost.stock:
		var b := Button.new()
		b.text = "%s x%d" % [GameData.item_name(StringName(id)), int(_outpost.stock[id])]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var item_id: String = id
		b.pressed.connect(func(): outpost_requested.emit("take", item_id))
		outpost_grid.add_child(b)


var modules_box: VBoxContainer
var modules_button: Button
var _modules_hash := 0


## Ship modules: installed ones, and an install button when the player carries one that fits.
func _refresh_modules(world: Node, me: Player) -> void:
	var f: ForceField = world.field
	var mods: Dictionary = f.data.get("modules", {})
	var h := [f.installed.keys(), me.inv_view].hash()
	if h == _modules_hash:
		return
	_modules_hash = h
	var n_ready := mods.keys().filter(func(m): return not f.installed.has(m) and f.module_refusal(m) == "" \
		and int(me.inv_view.get(String(mods[m].get("item", "")), 0)) > 0).size()
	modules_button.text = Lang.t("Modules (%d / %d installés)%s") % [f.installed.size(), mods.size(), Lang.t(", %d à installer") % n_ready if n_ready > 0 else ""]
	for c in modules_box.get_children():
		c.queue_free()
	for id in mods:
		var def: Dictionary = mods[id]
		var row := HBoxContainer.new()
		modules_box.add_child(row)
		var item := String(def.get("item", ""))
		var status := ""
		var can := false
		if f.installed.has(id):
			status = "installé"
		else:
			var why := f.module_refusal(id)
			if why != "":
				status = why.to_lower()
			elif int(me.inv_view.get(item, 0)) > 0:
				can = true
			elif GameData.items().has(item):
				status = Lang.t("il faut : ") + GameData.item_name(StringName(item))
			else:
				status = "recette à venir"
		var l := _label(Lang.t("%s (palier %d) : %s%s") % [Lang.t(def["name"]), int(def.get("tier", 0)), Lang.t(def.get("text", "")), "" if status == "" else "   [%s]" % Lang.t(status)])
		l.modulate = Color(0.6, 1.0, 0.6) if f.installed.has(id) else Color.WHITE
		row.add_child(l)
		if can:
			var b := Button.new()
			b.text = "Installer"
			b.add_theme_font_size_override("font_size", FONT)
			b.focus_mode = Control.FOCUS_NONE
			var mid: String = id
			b.pressed.connect(func(): lab_requested.emit("module", mid))
			row.add_child(b)


var hold_grid: GridContainer
var _hold_hash := 0


## Ship hold: one button per stored item; a click takes all of it.
func _refresh_hold(world: Node) -> void:
	var items: Dictionary = world.ship_hold.items
	var h := items.hash()
	if h == _hold_hash:
		return
	_hold_hash = h
	for c in hold_grid.get_children():
		c.queue_free()
	if items.is_empty():
		hold_grid.add_child(_label("vide"))
		return
	var keys := items.keys()
	keys.sort()
	for id in keys:
		var b := Button.new()
		b.text = "%s x%d" % [GameData.item_name(StringName(id)), int(items[id])]
		b.tooltip_text = "Prendre tout"
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var item_id: String = id
		b.pressed.connect(func(): hold_requested.emit("take", item_id))
		hold_grid.add_child(b)


func _refresh_eras(world: Node) -> void:
	var cost := int(world.field.data["jump_cost"])
	(ship_panel.get_meta("jump_title") as Label).text = Lang.t("Voyager (saut : %d énergie, vote du groupe)") % cost
	var avail: Array = world.available_eras()
	var h := [avail, world.era_id, world.field.energy >= cost].hash()
	if h == _era_hash:
		return
	_era_hash = h
	for c in era_row.get_children():
		c.queue_free()
	for e in GameData.eras_index()["order"]:
		var b := Button.new()
		var locked: bool = not avail.has(e)
		b.text = GameData.era_name(e) + (Lang.t(" (ici)") if e == world.era_id else (Lang.t(" (verrouillé)") if locked else ""))
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = locked or e == world.era_id or world.field.energy < cost
		var era: String = e
		b.pressed.connect(func(): jump_requested.emit(era))
		era_row.add_child(b)


func _build_vote_panel() -> void:
	vote_panel = _panel(Vector2(220, 60), "Vote de saut")
	vote_panel.position = Vector2(210, 40)
	var body: VBoxContainer = vote_panel.get_meta("body")
	vote_label = _label("")
	body.add_child(vote_label)
	var row := HBoxContainer.new()
	body.add_child(row)
	for spec in [["Oui", true], ["Non", false]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var yes: bool = spec[1]
		b.pressed.connect(func():
			vote_cast.emit(yes)
			vote_label.text = Lang.t("Vote envoyé, en attente des autres..."))
		row.add_child(b)


func open_vote(_target: String, name: String, initiator: int, seconds: float) -> void:
	_vote_name = name
	_vote_t = seconds
	vote_label.text = Lang.t("J%d propose de partir vers le %s.") % [initiator, name]
	vote_panel.show()


func close_vote() -> void:
	vote_panel.hide()


func _build_craft_panel() -> void:
	craft_panel = _panel(Vector2(380, 250), "Fabrication  [C]")
	craft_list = VBoxContainer.new()
	craft_list.add_theme_constant_override("separation", 1)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true   # gamepad: the focused row stays in view
	scroll.custom_minimum_size = Vector2(370, 225)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(craft_list)
	(craft_panel.get_meta("body") as VBoxContainer).add_child(scroll)


func _fill_craft_list(inv: Dictionary) -> void:
	for c in craft_list.get_children():
		c.queue_free()
	var recipes := GameData.recipes()
	var ids := recipes.keys()
	ids.sort_custom(func(a, b): return int(recipes[a]["key"]) < int(recipes[b]["key"]))
	var stations := [""]
	stations.append_array(GameData.structures().keys())
	for station in stations:
		var near: bool = _near.get(station, false)
		var header := _label(GameData.station_name(station) + ("" if near else Lang.t("  (à proximité seulement)")))
		header.modulate = Color(1, 0.85, 0.4) if near else Color(0.7, 0.7, 0.7)
		craft_list.add_child(header)
		for id in ids:
			if GameData.recipe_station(id) != station:
				continue
			var row := _recipe_row(id, recipes[id], inv, near)
			if _world and not _world.recipe_unlocked(id):
				(row.get_child(0) as Button).disabled = true
				(row.get_child(1) as RichTextLabel).text = Lang.t("recette à découvrir")
			craft_list.add_child(row)


func _recipe_row(id: String, r: Dictionary, inv: Dictionary, near: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var can := near
	var parts := []
	for input in r["inputs"]:
		var need := int(r["inputs"][input])
		var have := int(inv.get(input, 0))
		if have < need:
			can = false
		parts.append("[color=%s]%s %d/%d[/color]" % [OK.to_html(false) if have >= need else MISSING.to_html(false),
			GameData.item_name(StringName(input)), have, need])
	var btn := Button.new()
	var count := int(r.get("count", 1))
	btn.text = GameData.item_name(StringName(id)) + (" x%d" % count if count > 1 else "")
	btn.custom_minimum_size = Vector2(120, 0)
	btn.add_theme_font_size_override("font_size", FONT)
	btn.disabled = not can
	btn.focus_mode = Control.FOCUS_NONE
	var key := int(r["key"])
	btn.pressed.connect(func(): craft_requested.emit(key))
	row.add_child(btn)
	var ing := RichTextLabel.new()
	ing.bbcode_enabled = true
	ing.fit_content = true
	ing.scroll_active = false
	ing.custom_minimum_size = Vector2(240, 0)
	ing.add_theme_font_size_override("normal_font_size", FONT)
	ing.text = "  ".join(parts)
	row.add_child(ing)
	return row


func _build_inventory_panel() -> void:
	inv_panel = _panel(Vector2(300, 170), "Inventaire  [I]")
	inv_grid = GridContainer.new()
	inv_grid.columns = 3
	inv_grid.add_theme_constant_override("h_separation", 10)
	(inv_panel.get_meta("body") as VBoxContainer).add_child(inv_grid)


func _fill_inventory(inv: Dictionary) -> void:
	for c in inv_grid.get_children():
		c.queue_free()
	if inv.is_empty():
		inv_grid.add_child(_label("Vide"))
		return
	var ids := inv.keys()
	ids.sort()
	for id in ids:
		if not GameData.food(String(id)).is_empty():
			var fb := Button.new()
			fb.text = Lang.t("Manger : %s x%d") % [GameData.item_name(StringName(id)), int(inv[id])]
			fb.add_theme_font_size_override("font_size", FONT)
			fb.focus_mode = Control.FOCUS_NONE
			var food_id: String = id
			fb.pressed.connect(func(): eat_requested.emit(food_id))
			inv_grid.add_child(fb)
		elif GameData.items().get(id, {}).has("placeable"):
			var b := Button.new()
			b.text = Lang.t("Poser : %s x%d") % [GameData.item_name(StringName(id)), int(inv[id])]
			b.add_theme_font_size_override("font_size", FONT)
			b.focus_mode = Control.FOCUS_NONE
			var item_id: String = id
			b.pressed.connect(func(): place_requested.emit(item_id))
			inv_grid.add_child(b)
		else:
			inv_grid.add_child(_label("%s  x%d" % [GameData.item_name(StringName(id)), int(inv[id])]))


# --- Map [M] and keys ------------------------------------------------------------------------

var map_view: MapView
var keys_panel: PanelContainer
var _keys_list: GridContainer
var _rebinding := ""   # action waiting for its new key


func toggle_map(world: Node) -> void:
	var open := not map_view.visible
	close_panels()
	if open:
		map_view.world = world
		map_view.show()


func fog_changed() -> void:
	if map_view:
		map_view.fog_changed()


func _build_keys_panel() -> void:
	keys_panel = _panel(Vector2(400, 250), "Touches (clique puis appuie sur la nouvelle touche) et manette")
	var body: VBoxContainer = keys_panel.get_meta("body")
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true   # gamepad: the focused row stays in view
	scroll.custom_minimum_size = Vector2(390, 220)
	body.add_child(scroll)
	_keys_list = GridContainer.new()
	_keys_list.columns = 3
	scroll.add_child(_keys_list)


func open_keys() -> void:
	close_panels()
	_refresh_keys()
	keys_panel.show()


func _refresh_keys() -> void:
	for c in _keys_list.get_children():
		c.queue_free()
	for action in Controls.NAMES:
		_keys_list.add_child(_label(Controls.NAMES[action]))
		var b := Button.new()
		b.text = "…" if action == _rebinding else Controls.key_name(action)
		b.custom_minimum_size = Vector2(90, 0)
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			_rebinding = action
			_refresh_keys())
		_keys_list.add_child(b)
		var pad := _label(Controls.pad_name(action))
		pad.modulate = Color(0.75, 0.75, 0.75)
		_keys_list.add_child(pad)


## Captures the next key while an action is being rebound (Échap cancels).
func _input(event: InputEvent) -> void:
	if Controls.track_device(event):
		_on_device_changed()
	if _rebinding == "" or not (event is InputEventKey) or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	var code := (event as InputEventKey).physical_keycode
	if code != KEY_ESCAPE:
		var other := Controls.used_by(code, _rebinding)
		Controls.rebind(_rebinding, code)
		if other != "":
			message(Lang.t("Attention : %s est aussi la touche de « %s »") % [OS.get_keycode_string(code), Lang.t(Controls.NAMES[other])])
	_rebinding = ""
	_refresh_keys()


# --- Gamepad (#208) ---------------------------------------------------------------------------

var actions_panel: PanelContainer
var _closed_frame := -10
var _pad_controls: Array[Control] = []   # controls given focus for the gamepad, put back on keyboard


## Less used actions, reached with [LB] on the gamepad (the keyboard has a key for each).
func _build_actions_panel() -> void:
	actions_panel = _panel(Vector2(150, 0), "Actions  [LB]")
	var body: VBoxContainer = actions_panel.get_meta("body")
	for spec in [["Palissade", "build_wall"], ["Portail", "build_gate"], ["Démonter", "dismantle"],
			["Ancre de retour", "recall"], ["Envoyer le dino au vaisseau", "send_home"], ["Sauvegarder", "save"]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var action: String = spec[1]
		b.pressed.connect(func(): _do_action(action))
		body.add_child(b)
		if action == "save":
			actions_panel.set_meta("save", b)


func open_actions() -> void:
	close_panels()
	(actions_panel.get_meta("save") as Button).visible = multiplayer.has_multiplayer_peer() and multiplayer.is_server()
	actions_panel.show()


func _do_action(action: String) -> void:
	close_panels()
	var me: Player = _world.local_player() if _world else null
	if me == null:
		return
	match action:
		"build_wall": me.request_place("palissade")
		"build_gate": me.request_place("portail")
		"dismantle": me.request_dismantle()
		"recall": me.request_recall()
		"send_home": me.request_send_home()
		"save": save_requested.emit()


## A window was closed during this frame or the one before (the button that closed it must not
## also act in the game).
func just_closed() -> bool:
	return Engine.get_process_frames() - _closed_frame <= 1


## Window on top, the one the gamepad drives.
func _top_panel() -> Control:
	for p in [options_panel, keys_panel, actions_panel, pause_panel, craft_panel, inv_panel, ship_panel, post_panel,
			codex_panel, talk_panel, travel_panel, outpost_panel]:
		if p and (p as Control).visible:
			return p
	return null


## With the gamepad, the open window's buttons, boxes and sliders take the focus (amber ring),
## the D-pad or the left stick moves it and [A] presses. Back to keyboard and mouse: no focus.
func _pad_focus() -> void:
	if not Controls.pad_active:
		return
	var top := _top_panel()
	if top == null:
		return
	var first: Control = null
	var any: Control = null   # all greyed: the first one, so the list can still be scrolled
	for c in _focusables(top):
		if c.focus_mode != Control.FOCUS_ALL:
			c.focus_mode = Control.FOCUS_ALL
			_pad_controls.append(c)
		if first == null and not (c is BaseButton and (c as BaseButton).disabled):
			first = c   # the first button that works gets the focus
		if any == null:
			any = c
	if first == null:
		first = any
	var owner := get_viewport().gui_get_focus_owner()
	if first and (owner == null or not top.is_ancestor_of(owner) or not owner.is_visible_in_tree()):
		first.grab_focus()


func _focusables(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in root.get_children():
		if not (c is Control) or not (c as Control).visible:
			continue
		if c is BaseButton or c is Slider:   # greyed buttons too: the list can still be read
			out.append(c)
		out.append_array(_focusables(c))
	return out


func _on_device_changed() -> void:
	if Controls.pad_active:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var owner := get_viewport().gui_get_focus_owner()
	if owner:
		owner.release_focus()
	for c in _pad_controls:
		if is_instance_valid(c):
			c.focus_mode = Control.FOCUS_NONE
	_pad_controls.clear()


func open_options() -> void:
	close_panels()
	options_panel.open()


func _build_pause_panel() -> void:
	pause_panel = _panel(Vector2(140, 124), "Pause")
	var body: VBoxContainer = pause_panel.get_meta("body")
	var keys_btn := Button.new()
	keys_btn.text = "Touches"
	keys_btn.add_theme_font_size_override("font_size", FONT)
	keys_btn.focus_mode = Control.FOCUS_NONE
	keys_btn.pressed.connect(open_keys)
	var opt_btn := Button.new()
	opt_btn.text = "Options"
	opt_btn.add_theme_font_size_override("font_size", FONT)
	opt_btn.focus_mode = Control.FOCUS_NONE
	opt_btn.pressed.connect(open_options)
	for spec in [["Reprendre", resume_requested], ["Sauvegarder", save_requested], ["Quitter", quit_requested]]:
		var b := Button.new()
		b.text = spec[0]
		b.add_theme_font_size_override("font_size", FONT)
		b.focus_mode = Control.FOCUS_NONE
		var sig: Signal = spec[1]
		b.pressed.connect(func(): sig.emit())
		body.add_child(b)
		if spec[0] == "Sauvegarder":
			pause_panel.set_meta("save", b)
			body.add_child(keys_btn)
			body.add_child(opt_btn)


# ---------------------------------------------------------------- widgets

func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	return l


func _bar(size: Vector2, col: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = size
	b.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.6)
	bg.border_color = Color(0, 0, 0)
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fill)
	return b


func _slot(key: String, name: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(52, 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.55)
	sb.border_color = Color(0.4, 0.4, 0.4)
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	p.set_meta("style", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	p.add_child(v)
	var top := HBoxContainer.new()
	var k := _label(key)
	k.modulate = Color(1, 0.85, 0.4)
	top.add_child(k)
	var count := _label("")
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(count)
	v.add_child(top)
	var n := _label(name.replace("Breuvage", "Br.").replace(" en silex", ""))
	n.clip_text = true
	n.custom_minimum_size = Vector2(48, 0)
	v.add_child(n)
	p.set_meta("count", count)
	p.set_meta("name", n)
	hotbar.add_child(p)
	return p


static func _best_of_family(inv: Dictionary, family: String) -> String:
	var i := Inventory.new()
	i.items = inv
	return i.best_of_family(family)


func _set_slot_selected(slot: PanelContainer, selected: bool) -> void:
	var sb: StyleBoxFlat = slot.get_meta("style")
	sb.border_color = Color(1, 0.85, 0.4) if selected else Color(0.4, 0.4, 0.4)
	sb.set_border_width_all(2 if selected else 1)


func _panel(size: Vector2, title: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = size
	p.position = (Vector2(640, 360) - size) / 2.0
	var body := VBoxContainer.new()
	p.add_child(body)
	var t := _label(title)
	t.modulate = Color(1, 0.85, 0.4)
	body.add_child(t)
	p.set_meta("body", body)
	p.hide()
	add_child(p)
	return p



# --- Journal [J] -------------------------------------------------------------------------------

const DIETS := ["herbivore", "carnivore", "piscivore"]
const ROLES := ["monture", "récolte", "combat", "exploration", "base"]
var codex_panel: PanelContainer
var _codex_list: VBoxContainer
var _codex_lab: VBoxContainer
var _codex_title: Label
var _codex_hash := 0


func toggle_codex() -> void:
	craft_panel.hide()
	inv_panel.hide()
	ship_panel.hide()
	post_panel.hide()
	codex_panel.visible = not codex_panel.visible
	_codex_hash = 0


func _build_codex_panel() -> void:
	codex_panel = _panel(Vector2(330, 250), "Journal de l'expédition  [J]")
	var body: VBoxContainer = codex_panel.get_meta("body")
	_codex_title = _label("")
	body.add_child(_codex_title)
	_codex_lab = VBoxContainer.new()
	body.add_child(_codex_lab)
	var scroll := ScrollContainer.new()
	scroll.follow_focus = true   # gamepad: the focused row stays in view
	scroll.custom_minimum_size = Vector2(318, 160)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_codex_list = VBoxContainer.new()
	_codex_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_codex_list)


func _refresh_codex(me: Player, world: Node) -> void:
	var codex: Codex = world.codex
	var near: bool = world.near_ship(me.position)
	var fauna: Array[String] = world.era_species()
	var flora: Array[String] = world.era_flora()
	var h := [codex.to_dict(), near, me.inv_view, world.field.energy >= codex.cost_of(false), world.field.energy >= codex.cost_of(true), snappedf(codex.progress(), 0.02), world.quests.to_dict()].hash()
	if h == _codex_hash:
		return
	_codex_hash = h
	_codex_title.text = Lang.t("%s : faune %d/%d complète, flore %d/%d") % [GameData.era_name(world.era_id),
		codex.count(fauna, Codex.COMPLETE), fauna.size(), codex.count(flora.map(func(k): return Codex.flora_id(k)), Codex.COMPLETE), flora.size()]
	# lab
	for c in _codex_lab.get_children():
		c.queue_free()
	var status := Lang.t("libre")
	if codex.busy():
		var left := int(ceil(float(codex.lab["left"])))
		status = Lang.t("analyse de %s, %d %% (reste %d:%02d)") % [GameData.item_name(StringName(codex.lab["sample"])).replace(Lang.t("Échantillon : "), ""),
			int(codex.progress() * 100.0), left / 60, left % 60]
	var lab_l := _label(Lang.t("Labo (niveau %d) : %s") % [codex.lab_level, Lang.t(status)])
	lab_l.modulate = Color(0.6, 0.85, 1.0)
	_codex_lab.add_child(lab_l)
	if not near:
		_codex_lab.add_child(_label("Rapproche-toi du vaisseau pour utiliser le labo."))
	else:
		var row := HFlowContainer.new()
		_codex_lab.add_child(row)
		for id in me.inv_view:
			var sid := Codex.species_of_sample(id)
			if sid == "":
				continue
			var boss: bool = world.is_boss_species(sid)
			var b := Button.new()
			b.text = Lang.t("Analyser %s (%d én.)") % [GameData.item_name(StringName(id)).replace(Lang.t("Échantillon : "), ""), int(codex.cost_of(boss))]
			b.add_theme_font_size_override("font_size", FONT)
			b.focus_mode = Control.FOCUS_NONE
			var why := codex.refusal(id, boss, world.field.energy)
			b.disabled = why != ""
			b.tooltip_text = why
			var item_id: String = id
			b.pressed.connect(func(): lab_requested.emit("analyse", item_id))
			row.add_child(b)
		var module: String = Codex.data()["lab"]["module"]
		if codex.lab_level < int(Codex.data()["lab"]["boss_level"]) and int(me.inv_view.get(module, 0)) > 0:
			var up := Button.new()
			up.text = Lang.t("Installer : ") + GameData.item_name(StringName(module))
			up.add_theme_font_size_override("font_size", FONT)
			up.focus_mode = Control.FOCUS_NONE
			up.pressed.connect(func(): lab_requested.emit("install", module))
			row.add_child(up)
		if row.get_child_count() == 0:
			row.add_child(_label("Aucun échantillon : tue un spécimen pour en prélever un."))
	# entries
	for c in _codex_list.get_children():
		c.queue_free()
	var qs: Quests = world.quests
	var reps: Array[String] = []
	for pid in world.peoples():
		reps.append("%s %d (%s)" % [Lang.t(world.peoples()[pid]["name"]), qs.rep(pid), Quests.rep_label(qs.rep(pid))])
	var rl := _label(Lang.t("Réputation : ") + ", ".join(reps))
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rl.custom_minimum_size = Vector2(310, 0)
	_codex_list.add_child(rl)
	var active: Array[String] = []
	for qid in qs.state:
		if qs.status(qid) == "active":
			active.append("%s (%s)" % [Lang.t(Quests.def(qid)["title"]), qs.progress_text(qid, me.inv_view, codex)])
	if not active.is_empty():
		var al := _label(Lang.t("Quêtes en cours : ") + " ; ".join(active))
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		al.custom_minimum_size = Vector2(310, 0)
		al.modulate = Color(1, 0.85, 0.4)
		_codex_list.add_child(al)
	if not qs.hints.is_empty():
		var hh := _label("Indices sur des espèces cachées")
		hh.modulate = Color(0.8, 0.6, 1.0)
		_codex_list.add_child(hh)
		for hid in qs.hints:
			var hl := _label("  " + Lang.t(Quests.data()["hints"][hid]["text"]))
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.custom_minimum_size = Vector2(310, 0)
			_codex_list.add_child(hl)
	var head := _label("Faune")
	head.modulate = Color(1, 0.85, 0.4)
	_codex_list.add_child(head)
	for sid in fauna:
		_codex_list.add_child(_fauna_entry(sid, codex.level(sid), world))
	var head2 := _label("Flore")
	head2.modulate = Color(1, 0.85, 0.4)
	_codex_list.add_child(head2)
	for kind in flora:
		var lv := codex.level(Codex.flora_id(kind))
		var l := _label((Lang.t("  %s : documentée") % Lang.t(Codex.data()["flora"][kind])) if lv >= Codex.COMPLETE else Lang.t("  ??? (à récolter)"))
		l.modulate = Color(1, 1, 1, 1.0 if lv >= Codex.COMPLETE else 0.5)
		_codex_list.add_child(l)


func _fauna_entry(sid: String, lv: int, world: Node) -> Label:
	var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
	var l := _label("")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(310, 0)
	if sp == null:
		return l
	var boss: bool = world.is_boss_species(sid)
	var num := ("%02d. " % sp.atlas_no) if sp.atlas_no > 0 else ""
	if lv == 0:
		l.text = "  %s???%s" % [num, Lang.t("  (gardien de l'ère)") if boss else (Lang.t("  (espèce cachée)") if sp.hidden != "" else "")]
		l.modulate = Color(1, 1, 1, 0.45)
		return l
	var habitat: Array[String] = []
	for b in world.biomes.era["biomes"].values():
		if b.get("species", {}).has(sid):
			habitat.append(Lang.t(b["name"]))
	if world.biomes.era.get("water_species", {}).has(sid) or sp.habitat == SpeciesData.Habitat.WATER:
		habitat.append(Lang.t("rivières et étangs"))
	if sp.habitat == SpeciesData.Habitat.OCEAN:
		habitat.append(Lang.t("océan"))
	if sp.habitat == SpeciesData.Habitat.AIR:
		habitat.append(Lang.t("dans les airs"))
	var where := ", ".join(habitat) if not habitat.is_empty() else Lang.t("arène du gardien" if boss else "lieu secret")
	if lv == Codex.OBSERVED:
		l.text = Lang.t("  %s%s : observé. %s, Trias %s. Environnement : %s. (Apprivoiser ou analyser un échantillon pour compléter)") % [
			num, sp.display_name, Lang.t(sp.size_text), Lang.t(sp.period).to_lower(), where]
		l.modulate = Color(0.85, 0.85, 0.85)
		return l
	var roles: Array[String] = []
	for r in sp.roles:
		roles.append(Lang.t(ROLES[r]))
	var tame := (Lang.t("apprivoisable (%s)") % GameData.item_name(sp.brew_id())) if sp.tameable else Lang.t("ne s'apprivoise pas")
	l.text = Lang.t("  %s%s : COMPLET. %s Taille %s. Régime : %s. Fossiles : %s. Trias %s.%s En jeu : %d PV, attaque %d, %s, %s%s. Environnement : %s.") % [
		num, sp.display_name, Lang.t(sp.description), Lang.t(sp.size_text), Lang.t(sp.diet_text).to_lower(), Lang.t(sp.fossils), Lang.t(sp.period).to_lower(),
		Lang.t(" (Connu par des fragments : apparence supposée.)") if sp.fragmentary else "",
		int(sp.max_health), int(sp.attack_damage), tame, Lang.t("rôles : ") + ", ".join(roles) if not roles.is_empty() else Lang.t("aucun rôle"),
		Lang.t({0: "", 1: ", actif le jour", 2: ", nocturne"}[sp.activity]), where]
	l.modulate = Color(0.75, 1.0, 0.7)
	return l



# --- Dialogue with a villager [F] ---------------------------------------------------------------

var talk_panel: PanelContainer
var _talk_who: Label
var _talk_text: Label
var _talk_next: Button
var _talk_lines: Array = []
var _talk_i := 0
var _talk_v: Villager
var _talk_quests: VBoxContainer
var _talk_hash := 0


func _build_talk_panel() -> void:
	talk_panel = _panel(Vector2(300, 90), "")
	talk_panel.position = Vector2(170, 200)
	var body: VBoxContainer = talk_panel.get_meta("body")
	_talk_who = body.get_child(0)
	_talk_text = _label("")
	_talk_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_talk_text.custom_minimum_size = Vector2(288, 36)
	body.add_child(_talk_text)
	_talk_quests = VBoxContainer.new()
	body.add_child(_talk_quests)
	var row := HBoxContainer.new()
	body.add_child(row)
	_talk_next = Button.new()
	_talk_next.text = "Suite"
	_talk_next.add_theme_font_size_override("font_size", FONT)
	_talk_next.focus_mode = Control.FOCUS_NONE
	_talk_next.pressed.connect(func():
		_talk_i += 1
		_show_line())
	row.add_child(_talk_next)
	var bye := Button.new()
	bye.text = "Au revoir"
	bye.add_theme_font_size_override("font_size", FONT)
	bye.focus_mode = Control.FOCUS_NONE
	bye.pressed.connect(func(): talk_panel.hide())
	row.add_child(bye)


func open_dialogue(v: Villager) -> void:
	if talk_panel.visible:
		talk_panel.hide()
		return
	craft_panel.hide()
	inv_panel.hide()
	codex_panel.hide()
	var pdata: Dictionary = v.get_tree().get_first_node_in_group("world").peoples()[v.people]
	var role := String(v.info.get("role", ""))
	_talk_who.text = "%s%s, %s" % [v.info["name"], "" if role == "" else " (%s)" % Lang.t(role), Lang.t(pdata["name"])]
	_talk_lines = v.info["lines"]
	_talk_i = 0
	_talk_v = v
	_talk_hash = 0
	_show_line()
	talk_panel.show()


func _show_line() -> void:
	if _talk_i >= _talk_lines.size():
		_talk_i = _talk_lines.size() - 1
		return
	_talk_text.text = Lang.t(_talk_lines[_talk_i])
	_talk_next.visible = _talk_i < _talk_lines.size() - 1



## Quest rows under the dialogue: offer, progress, hand-in, for the villager being spoken to.
func _refresh_talk_quests(me: Player, world: Node) -> void:
	var qs: Quests = world.quests
	var h := [qs.to_dict(), me.inv_view, world.codex.to_dict()].hash()
	if h == _talk_hash:
		return
	_talk_hash = h
	for c in _talk_quests.get_children():
		c.queue_free()
	for qid in Quests.of_giver(_talk_v.people, _talk_v.info["name"]):
		var q := Quests.def(qid)
		var st := qs.status(qid)
		if st == "done":
			var l := _label(Lang.t("Quête terminée : %s") % Lang.t(q["title"]))
			l.modulate = Color(0.6, 0.6, 0.6)
			_talk_quests.add_child(l)
		elif st == "active":
			var l := _label("%s : %s" % [Lang.t(q["title"]), qs.progress_text(qid, me.inv_view, world.codex)])
			l.modulate = Color(1, 0.85, 0.4)
			_talk_quests.add_child(l)
			if qs.met(qid, me.inv_view, world.codex):
				_talk_quests.add_child(_quest_button("Rendre : " + q["title"], "turn_in", qid, q["done"]))
		elif qs.can_accept(qid):
			var b := _quest_button("Quête : " + q["title"], "", qid, q["intro"])
			_talk_quests.add_child(b)
		else:
			var l := _label(Lang.t("(%s : il faut être %s avec %s)") % [Lang.t(q["title"]), _rep_needed(int(q.get("requires", 0))), Lang.t(world.peoples()[q["people"]]["name"])])
			l.modulate = Color(1, 1, 1, 0.5)
			_talk_quests.add_child(l)
	talk_panel.reset_size()


func _rep_needed(v: int) -> String:
	return Quests.rep_label(v)


## A quest button. Without action it shows the intro and turns into "Accepter".
func _quest_button(text: String, action: String, qid: String, say: String) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		_talk_text.text = Lang.t(say)
		_talk_next.visible = false
		if action == "":
			b.text = Lang.t("Accepter : ") + Lang.t(Quests.def(qid)["title"])
			for c in b.pressed.get_connections():
				b.pressed.disconnect(c["callable"])
			b.pressed.connect(func(): quest_requested.emit("accept", qid))
		else:
			quest_requested.emit(action, qid))
	return b
