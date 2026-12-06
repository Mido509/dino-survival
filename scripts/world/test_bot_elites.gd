extends Node
## Elites scenario (--bot=elites, host, godmode). Each attribute changes the creature as data/fauna.json says;
## an Ancien drops the ancient heart; a tamed elite keeps its attribute (#222).

var report_tag := "ELITES"
var wanted_dir := Vector2.ZERO
var log_lines: Array[String] = []
var _step := 0
var _t := 0.0
var _armored: Dino
var _alpha: Dino
var _enraged: Dino
var _ancient: Dino
var _tame: Dino
var _hp0 := 0.0


func _ready() -> void:
	add_to_group("bot")


func _log(k: String, v) -> void:
	log_lines.append("%s=%s" % [k, str(v)])


func _count(sid: StringName) -> int:
	var world := get_tree().get_first_node_in_group("world")
	return world.dinos_root.get_children().filter(func(d): return (d as Dino).species_id == sid and not d.is_queued_for_deletion()).size()


func _physics_process(delta: float) -> void:
	var world := get_tree().get_first_node_in_group("world")
	var me: Player = world.local_player() if world else null
	if me == null or world.biomes == null:
		return
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	var base: Vector2 = world.ship_position() + Vector2(300, 0)
	match _step:
		0:
			me.position = base
			_armored = world.spawn_wild(&"coelophysis", base + Vector2(0, 200), "cuirasse")
			_alpha = world.spawn_wild(&"eoraptor", base + Vector2(200, 0), "alpha")
			_enraged = world.spawn_wild(&"hyperodapedon", base + Vector2(-200, 0), "enrage")
			_ancient = world.spawn_wild(&"coelophysis", base + Vector2(0, -200), "ancien")
		1:
			var coelo: SpeciesData = load("res://data/species/coelophysis.tres")
			_log("ancient_hp_x3", is_equal_approx(_ancient.health.max_health, roundf(coelo.max_health * 3.0)))
			_log("shown_name", _armored.shown_name().replace(" ", "_"))
			_armored.health.current_health = 100.0
			_armored.health.max_health = 1000.0
			_armored.health.current_health = 1000.0
			_armored.take_hit(10.0, me)
			_log("armor_halves", is_equal_approx(_armored.health.current_health, 995.0))
			_armored.take_hit(10.0, me, Vector2.ZERO, true)
			_log("spear_pierces", is_equal_approx(_armored.health.current_health, 985.0))
			var before := _count(&"eoraptor")
			_alpha.take_hit(1.0, me)
			_alpha.take_hit(1.0, me)
			var called := _count(&"eoraptor") - before
			_log("alpha_calls", called >= 2 and called <= 3)
			var pack: Array = world.dinos_root.get_children().filter(func(d): return d != _alpha and (d as Dino).species_id == &"eoraptor")
			_log("alpha_pack_fights", pack.size() >= 2 and pack.all(func(d): return d.fights_back() and d._target == me))
			_enraged.take_hit(1.0, me)
			_log("enraged_fights_back", _enraged._target == me and _enraged.fights_back())
			var cu := me.inventory.count("minerai_cuivre")
			_ancient.take_hit(100000.0, me)
			_log("ancient_heart", me.inventory.count("coeur_ancien"))
			_log("trophy", me.inventory.count("trophee_elite"))
			_log("ore_near", me.inventory.count("minerai_cuivre") - cu)
			_armored.health.current_health = 1000.0
			world.projectiles_root.add_child(Projectile.new().setup("elitestest_arrow", _armored.global_position, Vector2.RIGHT, 220.0, 160.0, 10.0, me.peer_id), true)
		2:
			_log("arrow_pierces", is_equal_approx(_armored.health.current_health, 990.0))
			_tame = world.spawn_wild(&"hyperodapedon", base + Vector2(40, 40), "enrage")
		3:
			var rec := DinoRecord.create(&"hyperodapedon", me.stable_id)
			_tame.become_tamed(me.peer_id, rec)
			_log("trait_kept", rec.traits.has(&"elite_enrage"))
			var back: Dino = world._spawn_tamed(rec, base + Vector2(-40, 40), Dino.Order.FOLLOW, -1.0, me.peer_id)
			_hp0 = back.health.max_health
			_log("respawn_elite", back.elite == "enrage")
	_step += 1
