extends Node
## Iron tier scenario (--bot=iron, with --give=fonderie:1,etabli:1,pioche_silex:1,charbon:30,bois:10,
## cuir:12,os:3,arc:1). Host only. An iron vein resists the flint pickaxe and breaks under a copper one;
## the foundry makes iron ingots, the iron armor and the lab module; the workbench the iron spear
## and the composite bow, which the hotbar keys pick over the older ones.

var report_tag := "IRON"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _hits := 0
var _vein: ResourceNode


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _key(id: String) -> int:
	return int(GameData.recipes()[id]["key"])


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			if _t < 1.5:
				return
			me.position = ship + Vector2(world.build_radius() + 200.0, 0)
			_vein = ResourceNode.new().setup("FerTest", "filon_fer")
			_vein.position = me.position + Vector2(0, 10)
			world.nodes_root.add_child(_vein)
			_next()
		1:   # flint pickaxe: the vein holds
			me.aim = Vector2.DOWN
			if _t < 0.3:
				return
			if _hits < 10:
				if me._attack_cd <= 0.0:
					me.request_attack()
					_hits += 1
				return
			_log("ore_flint", me.inventory.count("minerai_fer"))
			me.inventory.add("pioche_cuivre", 1)
			_hits = 0
			_next()
		2:   # copper pickaxe: ore
			me.aim = Vector2.DOWN
			if me.inventory.count("minerai_fer") > 0 or _hits > 25:
				_log("ore_copper_pick", me.inventory.count("minerai_fer"))
				me.inventory.add("minerai_fer", 22 - me.inventory.count("minerai_fer"))
				me.position = ship + Vector2(60, 40)
				_next()
				return
			if me._attack_cd <= 0.0:
				me.request_attack()
				_hits += 1
		3:
			if _t < 1.0:
				return
			me.aim = Vector2.DOWN
			me.request_place("fonderie")
			me.position += Vector2(30, 0)
			_next()
		4:
			if _t < 1.0:
				return
			me.request_place("etabli")
			me.position -= Vector2(15, 0)
			_next()
		5:
			if _t < 1.0:
				return
			for i in 11:
				me.request_craft(_key("lingot_fer"))
			_next()
		6:
			if _t < 1.0:
				return
			_log("ingots", me.inventory.count("lingot_fer"))
			me.request_craft(_key("lance_fer"))
			me.request_craft(_key("arc_composite"))
			me.request_craft(_key("armure_fer"))
			_next()
		7:
			if _t < 1.0:
				return
			_log("iron_spear", me.inventory.count("lance_fer"))
			_log("composite_bow", me.inventory.count("arc_composite"))
			_log("iron_armor", me.inventory.count("armure_fer"))
			_log("damage_factor", snappedf(me.health.damage_factor, 0.01))
			me.inventory.add("cuir", 4)
			me.inventory.add("lingot_fer", 6 - me.inventory.count("lingot_fer"))
			me.request_craft(_key("module_labo"))
			me.request_equip("arc")
			_next()
		8:
			if _t < 0.5:
				return
			_log("lab_module", me.inventory.count("module_labo"))
			_log("equipped", me.equipped)
			_next()


func _next() -> void:
	_step += 1
	_t = 0.0
