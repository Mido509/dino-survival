extends Node
## Ship modules of tiers 2 and 3 (--bot=modules, with --give=fonderie:1,lingot_cuivre:16,lingot_fer:8,
## pierre:8,cuir:6,charbon:4,bois:4,os:2,piece_epave:1). Host only. The foundry makes the five
## modules; Generator 2 waits for Generator 1; once all are in: tank 250, +2 energy per minute,
## field level 4, allies heal twice as fast.

var report_tag := "MODULES"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
const MODS := {"reservoir": "module_reservoir", "generateur_1": "module_generateur", "infirmerie": "module_infirmerie",
	"generateur_2": "module_generateur_2", "champ_etendu": "module_champ"}


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			me.position = ship + Vector2(60, 40)
			me.aim = Vector2.DOWN
			me.request_place("fonderie")
		1:
			for id in MODS.values():
				me.request_craft(int(GameData.recipes()[id]["key"]))
		2:
			_log("crafted", MODS.values().filter(func(i): return me.inventory.count(i) == 1).size())
			me.position = ship + Vector2(0, 20)
			me.request_lab("module", "generateur_2")
		3:
			_log("gen2_waits", not world.field.installed.has("generateur_2"))
			for m in ["reservoir", "generateur_1", "infirmerie", "generateur_2", "champ_etendu"]:
				me.request_lab("module", m)
		4:
			_log("installed", world.field.installed.size())
			_log("max_energy", int(world.field.max_energy()))
			_log("gen_per_min", int(world.field.generated_per_minute()))
			_log("max_level", world.field.max_level())
			_log("heal_factor", int(world.ally_heal_factor()))
	_step += 1
