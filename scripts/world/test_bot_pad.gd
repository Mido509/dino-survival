extends Node
## Gamepad scenario (--bot=pad, with --give=palissade:3). Sends real gamepad events:
## left stick moves, right stick aims, D-pad left opens the craft window with a focused button
## and the stick no longer moves the player, B closes it, LB opens the actions window and A on
## "Palissade" places one, a key goes back to keyboard (no focus), Start opens the pause menu.

var report_tag := "PAD"
var real_input := true   # Player reads Input instead of wanted_dir
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _p0 := Vector2.ZERO
var _walls := 0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _axis(axis: JoyAxis, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = v
	Input.parse_input_event(ev)


func _button(b: JoyButton) -> void:
	for pressed in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame


func _focus_in(panel: Control) -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and panel.is_ancestor_of(f)


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 0.8:
		return
	_t = 0.0
	var hud: Hud = world.hud
	match _step:
		0:
			# open ground away from the ship
			for i in 400:
				var c: Vector2 = world.ship_position() + Vector2(randf_range(300, 600), randf_range(-300, 300))
				if world.can_place_at(c) and world.can_place_at(c + Vector2(0, 20)) and world.can_place_at(c + Vector2(40, 0)):
					me.position = c
					break
			_p0 = me.position
			_axis(JOY_AXIS_LEFT_X, 1.0)
		1:
			_log("pad_active", Controls.pad_active)
			_log("stick_moves", me.position.x > _p0.x + 20.0)
			_axis(JOY_AXIS_LEFT_X, 0.0)
			_axis(JOY_AXIS_RIGHT_Y, -1.0)
		2:
			_log("right_stick_aims", me.aim.y < -0.9)
			_axis(JOY_AXIS_RIGHT_Y, 0.0)
			_button(JOY_BUTTON_DPAD_LEFT)
		3:
			_log("dpad_opens_craft", hud.craft_panel.visible)
			_log("craft_focus", _focus_in(hud.craft_panel))
			_p0 = me.position
			_axis(JOY_AXIS_LEFT_X, 1.0)
		4:
			_log("still_in_window", me.position.distance_to(_p0) < 2.0)
			_axis(JOY_AXIS_LEFT_X, 0.0)
			_button(JOY_BUTTON_B)
		5:
			_log("b_closes", not hud.any_panel_open())
			_walls = world.structures_root.get_child_count()
			me.aim = Vector2.DOWN
			_button(JOY_BUTTON_LEFT_SHOULDER)
		6:
			_log("lb_actions", hud.actions_panel.visible)
			var f := get_viewport().gui_get_focus_owner() as Button
			_log("first_is_wall", f != null and f.text == "Palissade")
			_button(JOY_BUTTON_A)
		7:
			_log("a_places_wall", world.structures_root.get_child_count() == _walls + 1)
			_log("actions_closed", not hud.actions_panel.visible)
			_button(JOY_BUTTON_START)
		8:
			_log("start_pauses", hud.pause_panel.visible)
			_log("pause_focus", _focus_in(hud.pause_panel))
			var ev := InputEventKey.new()
			ev.physical_keycode = KEY_K
			ev.pressed = true
			Input.parse_input_event(ev)
		9:
			_log("keyboard_back", not Controls.pad_active)
			_log("focus_released", get_viewport().gui_get_focus_owner() == null)
			print("PAD ", " ".join(log_lines))
			get_tree().quit()
	_step += 1
