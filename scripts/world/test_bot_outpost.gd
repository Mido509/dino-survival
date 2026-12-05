extends Node
## Outposts scenario (--bot=outpost, with --give=balise_avant_poste:3,charbon:10,bois:5). Host only, godmode.
## Refused near the ship; placed far away; fuelled with charcoal; its field protects and its zone
## allows stations; its chest keeps resources; a second one too close is refused, the third is over
## the limit; travel between outposts; dismantling gives back the beacon and the chest.

var report_tag := "OUTPOST"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _first := ""
var _e := 0.0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


## Moves the player to a free spot around `at` (nothing where the beacon goes).
func _free_spot(world: Node, me: Player, at: Vector2) -> void:
	me.aim = Vector2.DOWN
	for i in 300:
		var c := at + Vector2(randf_range(-150, 150), randf_range(-150, 150))
		if world.can_place_at(c + Vector2(0, 20)) and world.can_place_at(c):
			me.position = c
			return
	me.position = at


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 1.2:
		return
	_t = 0.0
	var ship: Vector2 = world.ship_position()
	match _step:
		0:
			me.position = ship + Vector2(60, 60)
			me.aim = Vector2.DOWN
			me.request_place("balise_avant_poste")
		1:
			_log("near_ship_refused", world.outposts().size() == 0)
			me.position = ship + Vector2(2700, 0)
		2:
			_free_spot(world, me, me.position)
			me.request_place("balise_avant_poste")
		3:
			_log("placed", world.outposts().size())
			if world.outposts().is_empty():
				return
			var op: Structure = world.outposts()[0]
			_first = String(op.name)
			_log("zone_here", world.in_build_zone(op.position + Vector2(250, 0)))
			_log("zone_beyond", world.in_build_zone(op.position + Vector2(340, 0)))
			_log("unfuelled_unsafe", not world.in_safe_zone(op.position + Vector2(60, 0)))
			me.request_outpost("fuel", "")
		4:
			var op: Structure = world.outpost_by_name(_first)
			_log("energy", int(op.energy) >= 49)
			_log("charcoal_left", me.inventory.count("charbon"))
			_log("safe", world.in_safe_zone(op.position + Vector2(100, 0)))
			_log("unsafe_beyond", not world.in_safe_zone(op.position + Vector2(200, 0)))
			me.request_outpost("store", "")
		5:
			var op: Structure = world.outpost_by_name(_first)
			_log("chest_wood", int(op.stock.get("bois", 0)))
			_log("bag_wood", me.inventory.count("bois"))
			me.request_outpost("take", "bois")
		6:
			_log("taken_back", me.inventory.count("bois"))
			me.position = world.outpost_by_name(_first).position + Vector2(1000, 300)
		7:
			_free_spot(world, me, me.position)
			me.request_place("balise_avant_poste")
		8:
			_log("too_close_refused", world.outposts().size() == 1)
			me.position = ship - Vector2(2700, 0)
		9:
			_free_spot(world, me, me.position)
			me.request_place("balise_avant_poste")
		10:
			_log("second", world.outposts().size())
			me.position = ship + Vector2(0, 2600)
		11:
			_free_spot(world, me, me.position)
			me.request_place("balise_avant_poste")
		12:
			_log("third_refused", world.outposts().size() == 2)
			me.position = world.outposts()[1].position + Vector2(0, 20)
			_log("dest_listed", world.travel_destinations().any(func(d): return d[0] == _first))
			me.request_travel(_first)
		13, 14, 15:
			pass
		16:
			_log("travelled", me.position.distance_to(world.outpost_by_name(_first).position) < 60.0)
			me.position = ship + Vector2(40, 40)
			_e = world.outpost_by_name(_first).energy
		17, 18:
			pass
		19:
			var op: Structure = world.outpost_by_name(_first)
			_log("rest_no_drain", is_equal_approx(op.energy, _e) and op.field_mode == ForceField.REST)
			me.position = op.position + Vector2(0, -14)
			me.facing = Vector2.DOWN
			me.aim = Vector2.DOWN
		20:
			var before := me.inventory.count("balise_avant_poste")
			me.request_dismantle()
			_log("beacon_back", me.inventory.count("balise_avant_poste") == before + 1)
			_log("chest_back", me.inventory.count("charbon") >= 5)
	_step += 1
