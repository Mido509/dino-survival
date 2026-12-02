extends Node
## Boss scenario for headless tests (--bot=boss, with --godmode and --give=offrande_postosuchus:1,lance:1).
## Walks into the arid plain, places the offering, fights the boss with the spear.

var wanted_dir := Vector2.ZERO
var phase := 0
var _cool := 0.0
var _spot := Vector2.INF


func _ready() -> void:
	add_to_group("bot")


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player()
	if me == null or world.biomes == null:
		return
	_cool -= delta
	match phase:
		0:   # equip the spear
			if me.equipped != "lance":
				if _cool <= 0.0:
					_cool = 0.2
					me.request_next_weapon()
			else:
				phase = 1
		1:   # go to the nearest arid plain, place the offering
			if _spot == Vector2.INF:
				_spot = _nearest_biome(world, me.position, "plaine_aride")
			var to := _spot - me.position
			if world.biomes.biome_at(me.position) == "plaine_aride" and to.length() < 40.0:
				wanted_dir = Vector2.ZERO
				if _cool <= 0.0:
					_cool = 0.5
					me.request_use()
					if not get_tree().get_nodes_in_group("bosses").is_empty():
						phase = 2
			else:
				wanted_dir = to.normalized()
		2:   # fight
			var bosses := get_tree().get_nodes_in_group("bosses")
			if bosses.is_empty():
				wanted_dir = Vector2.ZERO
				phase = 3
				return
			var b := bosses[0] as Node2D
			var to := b.global_position - me.global_position
			if to.length() > 28.0:
				wanted_dir = to.normalized()
			else:
				wanted_dir = to.normalized() * 0.01
				if _cool <= 0.0:
					_cool = 0.6
					me.request_attack()


func _nearest_biome(world: Node, from: Vector2, id: String) -> Vector2:
	var best := from
	var best_d := INF
	for y in range(40, int(world.world_size.y) - 40, 40):
		for x in range(40, int(world.world_size.x) - 40, 40):
			var p := Vector2(x, y)
			if world.biomes.biome_at(p) == id and not world.in_safe_zone(p):
				var d := p.distance_to(from)
				if d < best_d:
					best = p
					best_d = d
	return best
