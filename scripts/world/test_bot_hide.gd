extends Node
## Bone and leather scenario (--bot=hide, with
## --give=sechoir:1,feu_camp:1,fibre:10,bois:4,viande:2,fougere:1,prele:1,lingot_cuivre:2). Host only.
## A Coelophysis gives leather and bone, an Eoraptor does not; the drying rack makes a leather
## armor (worn at once) and a saddle; the studded armor stays unknown; a stew holds the hunger.

var report_tag := "HIDE"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _hunger := 0.0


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
			me.position = ship + Vector2(70, 50)
			var small: Dino = world.spawn_wild(&"eoraptor", me.position + Vector2(40, 0))
			small.take_hit(10000.0, me)
		1:
			_log("small_leather", me.inventory.count("cuir"))
			var big: Dino = world.spawn_wild(&"coelophysis", me.position + Vector2(40, 0))
			big.take_hit(10000.0, me)
		2:
			_log("leather", me.inventory.count("cuir"))
			_log("bone", me.inventory.count("os"))
			me.inventory.add("cuir", 12)
			me.inventory.add("os", 2)
			me.aim = Vector2.DOWN
			me.request_place("sechoir")
		3:
			me.position += Vector2(25, 0)
			me.request_place("feu_camp")
		4:
			me.position -= Vector2(12, 0)
			_log("near_rack", world.near_station(me.position, "sechoir"))
			me.request_craft(int(GameData.recipes()["armure_cuir"]["key"]))
			me.request_craft(int(GameData.recipes()["armure_cuir_cloute"]["key"]))
			me.request_craft(int(GameData.recipes()["selle"]["key"]))
			me.request_craft(int(GameData.recipes()["ragout"]["key"]))
		5:
			_log("armor", me.inventory.count("armure_cuir"))
			_log("damage_factor", snappedf(me.health.damage_factor, 0.01))
			_log("studded_unknown", me.inventory.count("armure_cuir_cloute") == 0 and not world.recipe_unlocked("armure_cuir_cloute"))
			_log("saddle", me.inventory.count("selle"))
			_log("stew", me.inventory.count("ragout"))
			me.hunger = 30.0
			me.request_eat("ragout")
		6:
			_hunger = me.hunger
			_log("sated", me.sated_t > 200.0)
		7, 8:
			pass
		9:
			_log("hunger_held", me.hunger >= _hunger)
	_step += 1
