extends Node
## Copper tier scenario (--bot=copper, with --give=etabli:1,fonderie:1,charbon:4,bois:10,fibre:10,lance:1,fleche:2).
## Host only. A copper vein resists bare hands, gives ore to a flint pickaxe; the foundry makes
## ingots, the workbench a copper spear that the lance key picks over the stone one;
## copper arrows are shot before plain ones.

var report_tag := "COPPER"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _hits := 0
var _vein := Vector2.ZERO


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
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			if _t < 1.5:
				return
			var best := INF
			for n in world.biomes.gen.nodes:
				if n["kind"] == "filon_cuivre" and n["pos"].distance_to(ship) < best:
					best = n["pos"].distance_to(ship)
					_vein = n["pos"]
			_log("vein_far", best > 2400.0 and best < INF)
			me.position = _vein - Vector2(0, 10)
			_next()
		1:   # bare hands: nothing
			me.aim = Vector2.DOWN
			if _t < 0.5:
				return
			if _hits < 8:
				if me._attack_cd <= 0.0:
					me.request_attack()
					_hits += 1
				return
			_log("ore_bare_hands", me.inventory.count("minerai_cuivre"))
			me.inventory.add("pioche_silex", 1)
			_hits = 0
			_next()
		2:   # flint pickaxe: ore
			me.aim = Vector2.DOWN
			if me.inventory.count("minerai_cuivre") > 0 or _hits > 20:
				_log("ore_pickaxe", me.inventory.count("minerai_cuivre"))
				me.inventory.add("minerai_cuivre", 6 - me.inventory.count("minerai_cuivre"))
				me.position = ship + Vector2(60, 40)
				me.aim = Vector2.DOWN
				_next()
				return
			if me._attack_cd <= 0.0:
				me.request_attack()
				_hits += 1
		3:
			if _t < 1.0:
				return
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
			_log("near_foundry", world.near_station(me.position, "fonderie"))
			for i in 3:
				me.request_craft(int(GameData.recipes()["lingot_cuivre"]["key"]))
			_next()
		6:
			if _t < 1.0:
				return
			_log("ingots", me.inventory.count("lingot_cuivre"))
			me.request_craft(int(GameData.recipes()["lance_cuivre"]["key"]))
			_next()
		7:
			if _t < 1.0:
				return
			_log("copper_spear", me.inventory.count("lance_cuivre"))
			me.request_equip("lance")
			_next()
		8:
			if _t < 0.5:
				return
			_log("equipped", me.equipped)
			me.inventory.add("fleche_cuivre", 2)
			me.inventory.add("arc", 1)
			me.request_equip("arc")
			_next()
		9:
			if _t < 0.5:
				return
			me.aim = Vector2.UP
			me.request_attack()
			_next()
		10:
			if _t < 0.5:
				return
			_log("copper_arrows_left", me.inventory.count("fleche_cuivre"))
			_log("plain_arrows_left", me.inventory.count("fleche"))
			_next()


func _next() -> void:
	_step += 1
	_t = 0.0
