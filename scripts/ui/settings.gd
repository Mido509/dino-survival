class_name Settings
extends RefCounted
## Player options (#207): user://settings.cfg, section [options]. Changed in game from
## Pause > Options or from the title screen. Applied at start-up (World._setup_input).
##
## Sound: three buses under Master, made here if the project has none, so the sounds of
## chantier 09 only have to pick one: "Musique", "Effets" (blows, steps, cries, interface),
## "Ambiance" (wind, water, rain, night).

const FILE := "user://settings.cfg"
const BUSES := ["Musique", "Effets", "Ambiance"]
const DEFAULTS := {
	"volume_general": 80, "volume_musique": 70, "volume_effets": 80, "volume_ambiance": 80,
	"plein_ecran": false, "vsync": true, "aide_touches": true, "langue": "",
}
## Volume key -> bus name.
const VOLUME_BUS := {"volume_general": "Master", "volume_musique": "Musique", "volume_effets": "Effets", "volume_ambiance": "Ambiance"}

static var file := FILE   # tests write elsewhere
static var values := {}


static func load_settings() -> void:
	values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(file) == OK:
		for k in DEFAULTS:
			var v = cfg.get_value("options", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]) or (v is float and DEFAULTS[k] is int):
				values[k] = int(v) if DEFAULTS[k] is int else v
	apply()


static func get_value(key: String):
	if values.is_empty():
		values = DEFAULTS.duplicate()
	return values.get(key, DEFAULTS.get(key))


## Changes one option, applies it at once and saves the file.
static func set_value(key: String, v) -> void:
	if values.is_empty():
		values = DEFAULTS.duplicate()
	if DEFAULTS[key] is int:
		v = clampi(int(v), 0, 100)
	values[key] = v
	_apply_one(key)
	var cfg := ConfigFile.new()
	cfg.load(file)
	cfg.set_value("options", key, v)
	cfg.save(file)


static func apply() -> void:
	ensure_buses()
	for k in DEFAULTS:
		_apply_one(k)


static func ensure_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")


static func _apply_one(key: String) -> void:
	var v = get_value(key)
	if key == "langue":
		Lang.set_code(String(v) if String(v) != "" else Lang.default_code())
	elif VOLUME_BUS.has(key):
		ensure_buses()
		var i := AudioServer.get_bus_index(VOLUME_BUS[key])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(int(v) / 100.0, 0.0001)))
		AudioServer.set_bus_mute(i, int(v) == 0)
	elif DisplayServer.get_name() == "headless":
		return   # no window: tests and the dedicated server
	elif key == "plein_ecran":
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
	elif key == "vsync":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
