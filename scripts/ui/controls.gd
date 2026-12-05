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
