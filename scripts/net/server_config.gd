class_name ServerConfig
extends RefCounted
## Settings of a dedicated server: server.cfg in --data-dir if given, else next to the executable
## (or in user:// when the game folder is read-only), created with the default values on first start. Every value can also be
## given on the command line after "--" (it wins over the file), e.g. --port=24680 --password=abc.
##
## [server]
## port = 24680
## world = "serveur"            ; save name
## seed = 0                     ; 0 = random, only used when the world is created
## password = ""                ; "" = no password
## max_players = 4
## pause_when_empty = true      ; the world stops (clock, lab, work posts, wildlife) when nobody is connected
## map_mode = "explored"         ; map screen [M]: "off", "explored" (revealed as the group explores) or "full"
## autosave_minutes = 5

const FILE := "server.cfg"
const DEFAULTS := {
	"port": 24680, "world": "serveur", "seed": 0, "password": "", "max_players": 4,
	"pause_when_empty": true, "autosave_minutes": 5, "map_mode": "explored",
}

var values := DEFAULTS.duplicate()
var path := ""


## Folder of the config and of the saves on a server: next to the executable when exported,
## user:// otherwise (editor, tests).
static func config_path() -> String:
	if OS.has_feature("editor") or not OS.has_feature("template"):
		return "user://" + FILE
	return OS.get_executable_path().get_base_dir().path_join(FILE)


static func load_config(args: PackedStringArray) -> ServerConfig:
	var c := ServerConfig.new()
	c.path = config_path()
	for a in args:
		if a.begins_with("--data-dir="):
			# one folder for everything the server writes: server.cfg, commands, saves
			var dir := a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(dir)
			c.path = dir.path_join(FILE)
			SaveGame.DIR = dir.path_join("saves")
	for a in args:
		if a.begins_with("--config="):
			c.path = a.get_slice("=", 1)
	var f := ConfigFile.new()
	if f.load(c.path) == OK:
		for k in DEFAULTS:
			c.values[k] = f.get_value("server", k, DEFAULTS[k])
	else:
		for k in DEFAULTS:
			f.set_value("server", k, DEFAULTS[k])
		if f.save(c.path) != OK and not c.path.begins_with("user://"):
			c.path = "user://" + FILE   # read-only game folder
			f.save(c.path)
	for a in args:
		var k := a.trim_prefix("--").get_slice("=", 0).replace("-", "_")
		if a.contains("=") and c.values.has(k):
			c.values[k] = _parse(a.get_slice("=", 1), DEFAULTS[k])
	return c


static func _parse(s: String, like: Variant) -> Variant:
	match typeof(like):
		TYPE_INT:
			return int(s)
		TYPE_BOOL:
			return s.to_lower() in ["1", "true", "yes", "oui", "on"]
	return s


func get_value(k: String) -> Variant:
	return values[k]
