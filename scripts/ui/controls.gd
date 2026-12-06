class_name Controls
extends RefCounted
## Player key bindings: user://controls.cfg, section [keys], one line per action changed,
## e.g. ui_map="Tab". Only the first key of an action is replaced (arrows and the AZERTY
## alternatives stay). Changed in game from the pause menu, "Touches".

const FILE := "user://controls.cfg"
## Top row of a French AZERTY keyboard, unshifted: & é " ' ( - è _ ç à (keys 1 to 0).
const AZERTY_TOP := [KEY_AMPERSAND, 0xE9, KEY_QUOTEDBL, KEY_APOSTROPHE, KEY_PARENLEFT,
	KEY_MINUS, 0xE8, KEY_UNDERSCORE, 0xE7, 0xE0]
## Actions shown in the key menu, with their French names.
const NAMES := {
	"ui_map": "Carte", "ui_codex": "Journal", "ui_craft": "Fabrication", "ui_inventory": "Inventaire",
	"use_item": "Utiliser / monter", "attack": "Attaquer", "capture": "Apprivoiser", "order": "Ordre aux dinos",
	"sprint": "Courir", "eat": "Manger", "recall": "Ancre de retour", "send_home": "Envoyer au vaisseau",
	"build_wall": "Palissade", "build_gate": "Portail", "dismantle": "Démonter", "weapon_next": "Arme suivante",
	"save": "Sauvegarder",
	"move_up": "Haut", "move_down": "Bas", "move_left": "Gauche", "move_right": "Droite",
}


## Gamepad (#208), Xbox layout (Steam Deck the same). Not changeable in game: Steam Input does it.
## Buttons and D-pad; the sticks and triggers are in PAD_AXES.
const PAD_BUTTONS := {
	"use_item": [JOY_BUTTON_A], "eat": [JOY_BUTTON_B], "order": [JOY_BUTTON_X], "capture": [JOY_BUTTON_Y],
	"weapon_next": [JOY_BUTTON_RIGHT_SHOULDER], "ui_actions": [JOY_BUTTON_LEFT_SHOULDER],
	"sprint": [JOY_BUTTON_LEFT_STICK], "ui_pause": [JOY_BUTTON_START], "ui_map": [JOY_BUTTON_BACK, JOY_BUTTON_DPAD_RIGHT],
	"ui_codex": [JOY_BUTTON_DPAD_UP], "ui_inventory": [JOY_BUTTON_DPAD_DOWN], "ui_craft": [JOY_BUTTON_DPAD_LEFT],
	"pad_back": [JOY_BUTTON_B],
	# moving between buttons in a window, pressing, going back
	"ui_accept": [JOY_BUTTON_A], "ui_cancel": [JOY_BUTTON_B],
	"ui_up": [JOY_BUTTON_DPAD_UP], "ui_down": [JOY_BUTTON_DPAD_DOWN],
	"ui_left": [JOY_BUTTON_DPAD_LEFT], "ui_right": [JOY_BUTTON_DPAD_RIGHT],
}
## action -> [axis, direction]. Left stick moves, right stick aims, triggers attack and run.
const PAD_AXES := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"aim_left": [JOY_AXIS_RIGHT_X, -1.0], "aim_right": [JOY_AXIS_RIGHT_X, 1.0],
	"aim_up": [JOY_AXIS_RIGHT_Y, -1.0], "aim_down": [JOY_AXIS_RIGHT_Y, 1.0],
	"attack": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "sprint": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	"ui_left": [JOY_AXIS_LEFT_X, -1.0], "ui_right": [JOY_AXIS_LEFT_X, 1.0],
	"ui_up": [JOY_AXIS_LEFT_Y, -1.0], "ui_down": [JOY_AXIS_LEFT_Y, 1.0],
}
## Help line at the bottom of the screen when the gamepad is in use.
const PAD_HINTS := "[A] utiliser   [LB] actions   [croix] fenêtres   [Start] menu   (tous les boutons : Pause > Touches)"

## True while the player uses a gamepad (last input came from it), false with keyboard and mouse.
static var pad_active := false


## Gamepad events on every action (called once at start-up, after the keys).
static func add_pad_bindings() -> void:
	for action in PAD_BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for b in PAD_BUTTONS[action]:
			var ev := InputEventJoypadButton.new()
			ev.button_index = b
			ev.device = -1   # any gamepad
			InputMap.action_add_event(action, ev)
	for action in PAD_AXES:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		var ev := InputEventJoypadMotion.new()
		ev.axis = PAD_AXES[action][0]
		ev.axis_value = PAD_AXES[action][1]
		ev.device = -1
		InputMap.action_add_event(action, ev)


## Follows the device in use: any gamepad button or a stick pushed far enough switches to the
## gamepad; a key, a click or a real mouse move switches back. Returns true if it changed.
static func track_device(event: InputEvent) -> bool:
	var pad := pad_active
	if event is InputEventJoypadButton and event.pressed:
		pad = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5:
		pad = true
	elif (event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed):
		pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 3.0:
		pad = false
	if pad == pad_active:
		return false
	pad_active = pad
	return true


static func load_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	for action in cfg.get_section_keys("keys") if cfg.has_section("keys") else []:
		var code := OS.find_keycode_from_string(String(cfg.get_value("keys", action, "")))
		if code != KEY_NONE and InputMap.has_action(action):
			_set_first_key(action, code)


## Binds `code` as the main key of `action` and saves it.
static func rebind(action: String, code: Key) -> void:
	_set_first_key(action, code)
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("keys", action, OS.get_keycode_string(code))
	cfg.save(FILE)


const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_START: "Start", JOY_BUTTON_BACK: "Back", JOY_BUTTON_DPAD_UP: "croix haut",
	JOY_BUTTON_DPAD_DOWN: "croix bas", JOY_BUTTON_DPAD_LEFT: "croix gauche", JOY_BUTTON_DPAD_RIGHT: "croix droite",
}
const PAD_AXIS_NAMES := {"move": "stick gauche", "attack": "RT", "sprint": "LT"}


## Gamepad button(s) of an action, for the key menu ("" if none).
static func pad_name(action: String) -> String:
	if action.begins_with("move_"):
		return Lang.t(PAD_AXIS_NAMES["move"])
	var out: Array[String] = []
	if PAD_AXIS_NAMES.has(action):
		out.append(Lang.t(PAD_AXIS_NAMES[action]))
	for b in PAD_BUTTONS.get(action, []):
		out.append(Lang.t(PAD_NAMES.get(b, str(b))))
	if action in ["build_wall", "build_gate", "dismantle", "recall", "send_home", "save"]:
		out.append(Lang.t("LB, menu"))
	return ", ".join(out)


static func key_name(action: String) -> String:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return "?"


## Action already using this key (other than `except`), or "".
static func used_by(code: Key, except: String) -> String:
	for action in NAMES:
		if action == except:
			continue
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey and (ev as InputEventKey).physical_keycode == code:
				return action
	return ""


static func _set_first_key(action: String, code: Key) -> void:
	var events := InputMap.action_get_events(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	if not events.is_empty() and events[0] is InputEventKey:
		InputMap.action_erase_event(action, events[0])
	InputMap.action_add_event(action, ev)
	# the new key goes first so it is the one shown in menus
	var rest := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev)
	for e in rest:
		if e != ev:
			InputMap.action_add_event(action, e)


## Character printed on the key at the "1".."0" position of the player's keyboard
## (& é " ' ( on AZERTY, 1 2 3 4 5 on QWERTY). Falls back to the digit.
static func top_row_label(n: int) -> String:
	var phys: Key = (KEY_0 + n % 10) as Key
	if DisplayServer.get_name() == "headless":
		return str(n % 10)
	var code := int(DisplayServer.keyboard_get_keycode_from_physical(phys))
	if code > 32 and code < 0x250:
		return String.chr(code)
	return str(n % 10)


## Weapon slots 1 to 5: besides the physical key, also the characters themselves
## (digits, and & é " ' ( on AZERTY) and the keypad, whatever the layout or the OS.
static func add_weapon_keys() -> void:
	for k in range(1, 6):
		var action := "equip_%d" % k
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for c in [KEY_0 + k, AZERTY_TOP[k - 1]]:
			var ev := InputEventKey.new()
			ev.keycode = c
			InputMap.action_add_event(action, ev)
		var kp := InputEventKey.new()
		kp.physical_keycode = (KEY_KP_0 + k) as Key
		InputMap.action_add_event(action, kp)
