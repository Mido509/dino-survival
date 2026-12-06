extends SceneTree
## Headless test runner:  godot --headless --script res://tests/run_tests.gd
## Exit code 0 = all tests passed.

var _failures := 0
var _count := 0


func _init() -> void:
	_test_species_load()
	_test_health()
	_test_capture_chance()
	_test_capture_flow()
	_test_record_roundtrip()
	_test_access_rules()
	_test_inventory()
	_test_weapons()
	_test_biomes()
	_test_boss()
	_test_stations()
	_test_force_field()
	_test_save_migration()
	_test_enclosure()
	_test_work()
	_test_bridges()
	_test_villages()
	_test_clock()
	_test_atlas()
	_test_big_map()
	_test_balance()
	_test_map_bytes()
	_test_exploration()
	_test_stamina()
	_test_food()
	_test_data_links()
	_test_tiers()
	_test_fauna()
	_test_settings()
	_test_lang()
	print("\n%d checks, %d failures" % [_count, _failures])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, label: String) -> void:
	_count += 1
	if cond:
		print("  ok   ", label)
	else:
		_failures += 1
		print("  FAIL ", label)


func _test_species_load() -> void:
	print("species")
	for id in ["coelophysis", "plateosaurus", "herrerasaurus", "eoraptor", "desmatosuchus"]:
		var s: SpeciesData = load("res://data/species/%s.tres" % id)
		check(s != null and s.id == StringName(id), "%s loads with its id" % id)
	var c: SpeciesData = load("res://data/species/coelophysis.tres")
	check(c.brew_id() == &"breuvage_carnivore", "carnivore uses the carnivore brew")
	var pl: SpeciesData = load("res://data/species/plateosaurus.tres")
	check(pl.brew_id() == &"breuvage_herbivore" and pl.peaceful_taming(), "herbivore: herb brew, peaceful taming")
	var special := SpeciesData.new()
	special.diet = SpeciesData.Diet.HERBIVORE
	special.special_brew = &"breuvage_rare"
	check(special.brew_id() == &"breuvage_rare", "special recipe overrides the diet recipe")
	check(c.roles.has(SpeciesData.Role.COMBAT), "coelophysis has the combat role")


func _test_health() -> void:
	print("health")
	var h := HealthComponent.new()
	h.max_health = 50
	h._ready()
	check(is_equal_approx(h.ratio(), 1.0), "starts full")
	var dealt := h.apply_damage(20)
	check(is_equal_approx(dealt, 20.0) and is_equal_approx(h.current_health, 30.0), "takes 20 damage")
	var downs := [0]
	h.knocked_out.connect(func(_s): downs[0] += 1)
	h.apply_damage(100)
	check(h.is_down() and is_equal_approx(h.current_health, 0.0), "clamped at 0 and down")
	check(downs[0] == 1, "knocked_out emitted once")
	check(is_equal_approx(h.apply_damage(5), 0.0), "no damage when already down")
	h.free()


func _test_capture_chance() -> void:
	print("capture chance")
	check(CaptureComponent.compute_chance(0.7, 1.0, 1.0) == 0.0, "full health: impossible")
	var half := CaptureComponent.compute_chance(0.7, 0.5, 1.0)
	var low := CaptureComponent.compute_chance(0.7, 0.1, 1.0)
	check(half > 0.0 and low > half, "lower health gives a better chance")
	check(CaptureComponent.compute_chance(0.7, 0.1, 2.0) > low, "better tool gives a better chance")
	check(CaptureComponent.compute_chance(1.0, 0.0, 5.0) <= CaptureComponent.MAX_CHANCE, "never above the cap")


func _test_capture_flow() -> void:
	print("taming flow")
	var hp := HealthComponent.new()
	hp.max_health = 90
	hp._ready()
	var herb := CaptureComponent.new()
	herb.species = load("res://data/species/plateosaurus.tres")
	herb.health = hp
	check(herb.chance_with(&"breuvage_herbivore") >= 0.9, "herbivore: tamed at full health with its brew")
	check(herb.chance_with(&"breuvage_carnivore") == 0.0, "herbivore: wrong brew does nothing")
	herb.free()
	hp.free()
	var h := HealthComponent.new()
	h.max_health = 40
	h._ready()
	var c := CaptureComponent.new()
	c.species = load("res://data/species/coelophysis.tres")
	c.health = h
	check(c.chance_with(&"breuvage_carnivore") == 0.0, "carnivore: no chance at full health")
	h.apply_damage(36)
	check(c.chance_with(&"breuvage_herbivore") == 0.0, "carnivore: wrong brew does nothing")
	check(c.chance_with(&"breuvage_carnivore") > 0.3, "carnivore: weakened, its brew works")
	var rec := c.try_capture(&"breuvage_carnivore", "steam:76561190000000001", 0.0)
	check(rec != null, "capture succeeds with a low roll")
	check(rec.species_id == &"coelophysis" and rec.owner_stable_id == "steam:76561190000000001", "record has species and stable owner")
	check(rec.uid.length() == 32, "record has a 128-bit unique id")
	var fail := c.try_capture(&"breuvage_carnivore", "steam:1", 0.99)
	check(fail == null, "capture fails with a high roll")
	c.free()
	h.free()


func _test_record_roundtrip() -> void:
	print("record save/load")
	var r := DinoRecord.create(&"plateosaurus", "steam:42")
	r.nickname = "Gros Pierre"
	r.level = 3
	r.traits = [&"robuste"]
	r.access = DinoRecord.Access.PRIVATE
	r.stasis = "owner_away"
	var json := JSON.stringify(r.to_dict())
	var back := DinoRecord.from_dict(JSON.parse_string(json))
	check(back.uid == r.uid, "uid survives")
	check(back.species_id == &"plateosaurus" and back.level == 3, "species and level survive")
	check(back.traits == r.traits and back.nickname == "Gros Pierre", "traits and nickname survive")
	check(back.access == DinoRecord.Access.PRIVATE, "access survives")
	check(back.stasis == "owner_away", "stasis reason survives")


func _test_access_rules() -> void:
	print("access rules")
	var r := DinoRecord.create(&"coelophysis", "steam:owner")
	check(r.can_use("steam:other"), "team dino usable by everyone")
	r.access = DinoRecord.Access.PRIVATE
	check(r.can_use("steam:owner") and not r.can_use("steam:other"), "private dino: owner only")


func _test_inventory() -> void:
	print("inventory and crafting")
	var inv := Inventory.new()
	check(not inv.can_craft("hache"), "cannot craft an axe with nothing")
	inv.add("bois", 3); inv.add("pierre", 2); inv.add("fibre", 1)
	check(not inv.can_craft("hache"), "missing one fibre")
	inv.add("fibre", 1)
	check(inv.craft("hache") and inv.count("hache") == 1, "axe crafted")
	check(inv.count("bois") == 0 and inv.count("pierre") == 0, "inputs consumed")
	check(inv.has_tool("hache"), "axe counts as the hache tool")
	inv.add("fougere", 2); inv.add("prele", 1)
	check(inv.craft("breuvage_herbivore") and inv.count("fougere") == 0, "herb brew crafted")
	check(GameData.recipe_for_key(3) == "breuvage_carnivore", "key 3 crafts the meat brew")


func _test_weapons() -> void:
	print("weapons")
	for id in ["poing", "gourdin", "lance", "epee", "arc"]:
		check(GameData.is_weapon(id), "%s is a weapon" % id)
	for id in ["gourdin", "lance", "epee", "arc", "fleche"]:
		check(GameData.recipes().has(id), "%s can be crafted" % id)
	var lance := GameData.weapon("lance")
	var gourdin := GameData.weapon("gourdin")
	var o := Vector2.ZERO
	check(Combat.in_melee_arc(o, Vector2.RIGHT, Vector2(30, 0), 4, lance), "spear reaches 30 px ahead")
	check(not Combat.in_melee_arc(o, Vector2.RIGHT, Vector2(20, 14), 4, lance), "spear thrust is narrow")
	check(Combat.in_melee_arc(o, Vector2.RIGHT, Vector2(12, 12), 4, gourdin), "club sweeps wide")
	check(not Combat.in_melee_arc(o, Vector2.RIGHT, Vector2(-15, 0), 4, gourdin), "nothing hit behind")
	check(not Combat.in_melee_arc(o, Vector2.RIGHT, Vector2(30, 0), 4, gourdin), "club is short")
	check(is_equal_approx(Combat.damage_for(gourdin, 5.0), 4.0), "club leaves the target at 1 HP")
	check(is_equal_approx(Combat.damage_for(gourdin, 1.0), 0.0), "club cannot kill")
	check(is_equal_approx(Combat.damage_for(lance, 5.0), 11.0), "spear is lethal")


func _test_biomes() -> void:
	print("biomes")
	BiomeMap.size_override = Vector2i(9600, 7200)   # same rules, smaller map: quick
	var a := BiomeMap.new("trias", 1234)
	var b := BiomeMap.new("trias", 1234)
	var c := BiomeMap.new("trias", 99)
	var same := true
	var differs := false
	var seen := {}
	for i in 400:
		var p := Vector2((i * 937) % 9600, (i * 653) % 7200)
		if a.biome_at(p) != b.biome_at(p):
			same = false
		if a.biome_at(p) != c.biome_at(p):
			differs = true
		seen[a.biome_at(p)] = seen.get(a.biome_at(p), 0) + 1
	check(same, "same seed gives the same map (host and clients agree)")
	check(differs, "another seed gives another map")
	check(seen.size() == a.biome_ids().size(), "every Trias biome appears (%s)" % str(seen))
	BiomeMap.size_override = Vector2i.ZERO
	for id in a.biome_ids():
		var bi := a.biome(id)
		for sp in bi.get("species", {}):
			check(ResourceLoader.exists("res://data/species/%s.tres" % sp), "%s: species %s exists" % [id, sp])
		for r in bi["resources"]:
			check(GameData.resource_nodes().has(r), "%s: resource %s exists" % [id, r])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var counts := {}
	for i in 1000:
		var k := BiomeMap.weighted_pick({"x": 3, "y": 1}, rng)
		counts[k] = counts.get(k, 0) + 1
	check(counts["x"] > counts["y"] * 2, "weighted pick follows the weights")


func _test_boss() -> void:
	print("boss")
	var post: SpeciesData = load("res://data/species/postosuchus.tres")
	check(post != null and post.aggressive, "postosuchus data loads")
	check(is_equal_approx(Boss.scaled_health(400, 1), 400.0), "solo: base health")
	check(Boss.scaled_health(400, 4) > Boss.scaled_health(400, 2), "more players, more health")
	check(Boss.scaled_health(400, 8) > Boss.scaled_health(400, 4), "scales past 4 players (no hard-coded cap)")
	check(GameData.items()["offrande_postosuchus"]["summons"] == "postosuchus", "offering summons the boss")
	check(GameData.recipe_for_key(9) == "offrande_postosuchus", "key 9 crafts the offering")


func _test_stations() -> void:
	print("crafting stations")
	for id in ["breuvage_herbivore", "breuvage_carnivore", "offrande_postosuchus"]:
		check(GameData.recipe_station(id) == "alchimie", "%s needs the alchemy table" % id)
	for id in ["hache", "gourdin", "lance", "epee", "arc", "fleche"]:
		check(GameData.recipe_station(id) == "etabli", "%s needs the workbench" % id)
	for id in ["etabli", "table_alchimie"]:
		check(GameData.recipe_station(id) == "", "%s is crafted by hand" % id)
		var kind: String = GameData.items()[id]["placeable"]
		check(GameData.structures().has(kind), "%s places a known structure" % id)
	var keys := {}
	for id in GameData.recipes():
		keys[int(GameData.recipes()[id]["key"])] = true
	check(keys.size() == GameData.recipes().size(), "recipe keys are unique")


func _test_force_field() -> void:
	print("force field")
	var f := ForceField.new()
	check(f.is_up() and f.radius() > 0.0, "starts up at level 1")
	f.set_level(3)
	var r3 := f.radius()
	f.set_level(1)
	check(r3 > f.radius(), "higher level, bigger radius")
	var e := f.energy
	f.tick(60.0)
	check(is_equal_approx(f.energy, e - 1.0), "level 1 drains 1 energy per minute")
	f.set_level(3)
	e = f.energy
	f.tick(60.0)
	check(is_equal_approx(f.energy, e - 4.0), "level 3 drains 4 energy per minute")
	check(f.max_level() == 3, "level 4 locked without the extended-field module")
	f.set_level(4)
	check(f.level == 3, "cannot choose a locked level")
	f.installed["champ_etendu"] = true
	f.set_level(4)
	check(f.level == 4 and f.radius() == 600.0, "extended-field module opens level 4 (600 px)")
	f.mode = ForceField.STANDBY
	e = f.energy
	f.tick(60.0)
	check(f.effective_level() == 1 and is_equal_approx(f.energy, e - 1.0) and f.radius() == 150.0, "standby: level 1 only")
	f.mode = ForceField.REST
	e = f.energy
	f.tick(600.0)
	check(is_equal_approx(f.energy, e) and f.radius() == 0.0 and not f.is_up(), "rest: no drain, no field")
	f.mode = ForceField.ACTIVE
	check(f.level == 4 and f.radius() == 600.0, "back to the chosen level when someone returns")
	f.installed.clear()
	f.set_level(3)
	check(is_equal_approx(f.max_energy(), 100.0) and f.generated_per_minute() == 0.0, "no module: 100 max, no generation")
	check(f.module_refusal("generateur_2") != "" and f.module_refusal("generateur_1") == "", "generator 2 needs generator 1")
	f.installed["reservoir"] = true
	f.installed["generateur_1"] = true
	check(is_equal_approx(f.max_energy(), 250.0), "tank module: 250 max")
	f.mode = ForceField.REST
	f.energy = 10.0
	f.tick(600.0)
	check(is_equal_approx(f.energy, 20.0), "generator 1: +1 per minute, even at rest")
	f.installed["generateur_2"] = true
	f.tick(60.0)
	check(is_equal_approx(f.energy, 22.0), "generator 2: 2 per minute in total")
	f.energy = 249.5
	f.tick(600.0)
	check(is_equal_approx(f.energy, 250.0), "generation stops at the reserve size")
	check(f.module_refusal("reservoir") != "", "a module installs once")
	f.mode = ForceField.ACTIVE
	f.installed.clear()
	f.set_level(0)
	e = f.energy
	f.tick(600.0)
	check(is_equal_approx(f.energy, e) and f.radius() == 0.0, "level 0: off, no drain")
	f.set_level(1)
	f.energy = 95.0
	check(f.deposit("charbon", 3) == 0 and is_equal_approx(f.energy, 95.0), "reserve capped: no room for a full charcoal")
	f.energy = 50.0
	check(f.deposit("charbon", 3) == 3 and is_equal_approx(f.energy, 80.0), "3 charcoal = +30 energy")
	check(f.deposit("bois", 5) == 0, "wood is not fuel")
	f.energy = 1.0
	check(f.repel(18.0) and not f.is_up() and f.radius() == 0.0, "a strong attacker can break a weak field")
	f.energy = 50.0
	f.repel(6.0)
	check(is_equal_approx(f.energy, 48.8), "repel cost scales with attack damage")


func _test_save_migration() -> void:
	print("save format")
	var v1 := {"version": 1, "era": "trias", "seed": 42, "counters": {"dino": 3, "node": 9},
		"nodes": [{"name": "N1", "kind": "arbre", "pos": [10, 10], "depleted": false, "hits_left": 4, "respawn_t": 0.0}],
		"wild": [{"name": "D1", "species": "eoraptor", "pos": [50, 50], "hp": 30.0}],
		"structures": [{"kind": "etabli", "pos": [100, 100]}],
		"ship": [], "tamed": [], "players": {"local:x": {"pos": [1, 2]}}, "bosses_defeated": []}
	var v2 := SaveGame.migrate(v1)
	check(v2["version"] == 2 and v2["current_era"] == "trias", "v1 save migrated to v2")
	check(v2["eras"]["trias"]["seed"] == 42 and v2["eras"]["trias"]["structures"].size() == 1, "era part keeps seed and structures")
	check(v2["eras"]["trias"]["wild"][0]["species"] == "eoraptor", "era part keeps wildlife")
	check(v2["players"].has("local:x"), "common part keeps players")
	var idx := GameData.eras_index()
	check(idx["order"][0] == "trias" and idx["unlock"]["jurassique"] == "postosuchus", "Jurassic unlocked by the Postosuchus")
	var j := BiomeMap.new("jurassique", 3)
	check(j.biome_ids().size() == 3, "Jurassic has 3 biomes")
	for id in j.biome_ids():
		for sp in j.biome(id).get("species", {}):
			check(ResourceLoader.exists("res://data/species/%s.tres" % sp), "jurassique/%s: %s exists" % [id, sp])


func _test_enclosure() -> void:
	print("walls and enclosures")
	# wall slots are perpendicular to the aim and on grid edges
	var h := Structure.wall_slot(Vector2(100, 100), Vector2.DOWN)
	check(h[1] == 0 and is_equal_approx(fmod(h[0].y, 16.0), 0.0), "aiming down: horizontal wall on a grid edge")
	var v := Structure.wall_slot(Vector2(100, 100), Vector2.RIGHT)
	check(v[1] == 1 and is_equal_approx(fmod(v[0].x, 16.0), 0.0), "aiming right: vertical wall on a grid edge")
	# a closed 2x2 cell square around cells (10..11, 10..11)
	var walls := {}
	for x in [10, 11]:
		walls[Vector3i(x, 10, 0)] = true   # top
		walls[Vector3i(x, 12, 0)] = true   # bottom
	for y in [10, 11]:
		walls[Vector3i(10, y, 1)] = true   # left
		walls[Vector3i(12, y, 1)] = true   # right
	var map := Vector2i(100, 75)
	var r := Enclosure.check(walls, Vector2i(10, 10), map)
	check(r["enclosed"] and r["cells"] == 4, "closed square: enclosed, 4 cells (%s)" % str(r))
	walls.erase(Vector3i(12, 11, 1))
	check(not Enclosure.check(walls, Vector2i(10, 10), map)["enclosed"], "one missing segment: open")
	check(not Enclosure.check({}, Vector2i(1, 1), map)["enclosed"], "map border never counts as a wall")
	check(GameData.structures()["portail"]["gate"] and GameData.structures()["palissade"]["wall"], "gate and palisade data")
	for k in GameData.structures():
		check(GameData.items().has(GameData.structures()[k].get("item", "")), "%s gives back an item when dismantled" % k)


func _test_work() -> void:
	print("work posts")
	var plat := WorkRules.species(&"plateosaurus")
	var coelo := WorkRules.species(&"coelophysis")
	var eo := WorkRules.species(&"eoraptor")
	var r := WorkRules.rates(plat, "foret_fougeres")
	check(r.has("fougere") and r.has("fibre"), "herbivore gatherer: ferns + fibre in the forest (%s)" % str(r))
	check(WorkRules.rates(plat, "berges").has("prele"), "herbivore gatherer: horsetail on the banks")
	check(is_equal_approx(r.values().reduce(func(a, b): return a + b), 4.0), "gatherer makes 4 items per minute")
	check(WorkRules.rates(coelo, "plaine_aride").keys() == ["viande"] and WorkRules.is_guard(coelo), "carnivore hunts meat and guards")
	check(WorkRules.rates(eo, "foret_fougeres").has("pierre"), "explorer brings stone and fibre")
	# production with fractions and cap
	var stock := {}
	var prog := {}
	WorkRules.produce(stock, prog, {"viande": 2.0}, 0.25)
	check(stock.is_empty() and is_equal_approx(prog["viande"], 0.5), "half an item waits in progress")
	WorkRules.produce(stock, prog, {"viande": 2.0}, 0.25)
	check(int(stock.get("viande", 0)) == 1, "then makes one")
	WorkRules.produce(stock, prog, {"viande": 2.0}, 1000.0)
	check(WorkRules.stock_total(stock) == int(WorkRules.data()["stock_cap"]), "stock never exceeds the cap")
	# protection
	var d := WorkRules.danger({"species": {"coelophysis": 3, "desmatosuchus": 2}})
	check(is_equal_approx(d, 0.6), "arid plain danger = 3/5 predators")
	check(is_equal_approx(WorkRules.kept_share(d, true, false), 1.0), "enclosed post keeps everything")
	check(is_equal_approx(WorkRules.kept_share(d, false, true), 0.7), "guarded post loses half the danger")
	check(is_equal_approx(WorkRules.kept_share(d, false, false), 0.4), "open post loses the full danger")
	check(is_equal_approx(WorkRules.offline_minutes(48 * 3600.0), 8 * 60.0), "absence capped at 8 hours")


func _test_bridges() -> void:
	print("bridges")
	var g := MapGen.new(7)
	check(g.bridges.size() > 0, "seed 7 has bridges on its main crossings")
	var ok_deck := true
	var ok_sides := true
	var ok_banks := true
	for b in g.bridges:
		var fx: int = b["x"]
		for y in range(int(b["y0"]), int(b["y1"]) + 1):
			ok_deck = ok_deck and g.walkable(Vector2i(fx, y)) and g.river[g.idx(Vector2i(fx, y))] == 3
			for side in [fx - 1, fx + 1]:
				var c := Vector2i(side, y)
				ok_sides = ok_sides and g.river[g.idx(c)] != 2 and (g.river[g.idx(c)] == 0 or not g.walkable(c))
		ok_banks = ok_banks and g.walkable(Vector2i(fx, int(b["y0"]) - 1)) and g.walkable(Vector2i(fx, int(b["y1"]) + 1))
	check(ok_deck, "the deck can be crossed")
	check(ok_sides, "no ford left beside the deck, its water is blocked")
	check(ok_banks, "both ends of a bridge land on walkable ground")
	var b: Dictionary = g.bridges[0]
	var bx := float(b["x"]) * MapGen.CELL + MapGen.CELL / 2.0
	var above := Vector2(bx + 120, float(b["y0"]) * MapGen.CELL - 60)
	var below := Vector2(bx - 90, float(b["y1"] + 1) * MapGen.CELL + 70)
	var wp := g.bridge_waypoint(above, below)
	check(is_equal_approx(wp.x, bx) and wp.y < float(b["y0"]) * MapGen.CELL, "a follower heads to the near end of the bridge")
	var on := Vector2(bx, float(b["y0"]) * MapGen.CELL + 10)
	check(g.bridge_waypoint(on, below).y > float(b["y1"] + 1) * MapGen.CELL, "then walks the deck to the far end")
	check(g.bridge_waypoint(above, above + Vector2(30, 0)) == above + Vector2(30, 0), "no detour on the same bank")


func _test_villages() -> void:
	print("villages")
	var g := MapGen.new(7)
	var peoples := g.settlements.map(func(st): return st["people"])
	check(peoples.has("egares") and peoples.has("sauriens") and peoples.has("resonants"), "the three peoples have a village")
	check(g.settlements.all(func(st): return g.path[g.idx(st["cell"])] == 1), "every village is on the path network")
	var biomes_ok := true
	for st in g.settlements:
		var want: int = {"egares": MapGen.BANKS, "sauriens": MapGen.FOREST, "resonants": MapGen.ARID}[st["people"]]
		biomes_ok = biomes_ok and g.biome[g.idx(st["cell"])] == want
	check(biomes_ok, "each people lives in its own land")
	var clear := true
	for n in g.nodes:
		var c := Vector2i(n["pos"]) / MapGen.CELL
		clear = clear and g.village[g.idx(c)] == 0
	check(clear, "no resource node inside a village")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/peoples.json"))
	var lines_ok := true
	for pid in data:
		for npc in data[pid]["npcs"]:
			lines_ok = lines_ok and String(npc["name"]) != "" and (npc["lines"] as Array).size() > 0
		for spr in data[pid]["huts"] + data[pid]["sprites"]:
			lines_ok = lines_ok and ResourceLoader.exists("res://assets/peuples/%s.png" % spr)
	check(lines_ok, "every villager has a name and lines, every sprite exists")


func _test_clock() -> void:
	print("clock")
	var c := Clock.new()
	var day := float(Clock.data()["day_seconds"])
	check(c.phase() == "jour" and c.day_index() == 1 and c.season()["id"] == "seche", "starts in the morning of day 1, dry season")
	c.t = day * 0.5
	check(c.darkness() == 0.0 and not c.is_night(), "noon is bright")
	c.t = day * 0.68
	check(c.phase() == "crepuscule" and c.darkness() > 0.0 and c.darkness() < 1.0, "dusk darkens little by little")
	c.t = day * 0.85
	check(c.is_night() and c.darkness() == 1.0, "night is dark")
	check(c.hour_text() >= "20:00" or c.hour_text() < "06:00", "night hours are shown between 20:00 and 06:00")
	c.t = day * 1.0
	check(c.day_index() == 2 and c.phase() == "aube", "a new day starts at dawn")
	c.t = day * 3.2
	check(c.season()["id"] == "humide", "after 3 days the wet season comes")
	c.t = day * 6.2
	check(c.season()["id"] == "seche", "then the dry season again")
	var night_secs := 0.0
	for i in 1200:
		c.t = float(i)
		if c.is_night():
			night_secs += 1.0
	check(absf(night_secs - 360.0) < 2.0, "6 minutes of night in a 20 minute day")
	var d := Clock.new()
	d.load_dict(c.to_dict())
	check(is_equal_approx(d.t, c.t), "clock saved and restored")


func _test_atlas() -> void:
	print("atlas trias")
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/atlas/trias.json"))
	var ok_load := true
	var ok_tex := true
	var ok_text := true
	var hidden := []
	for e in atlas["species"]:
		var sp: SpeciesData = load("res://data/species/%s.tres" % e["id"])
		ok_load = ok_load and sp != null and sp.atlas_no == int(e["n"])
		if sp == null:
			continue
		ok_tex = ok_tex and sp.texture() != null
		ok_text = ok_text and sp.description != "" and sp.size_text != "" and sp.fossils != ""
		if sp.hidden != "":
			hidden.append(String(sp.id))
	check(atlas["species"].size() == 50 and ok_load, "the 50 atlas animals exist as species")
	check(ok_tex, "every species has its sprite")
	check(ok_text, "every journal entry has the atlas text")
	hidden.sort()
	check(hidden == ["lystrosaurus", "mastodonsaurus", "morganucodon", "proganochelys", "tanystropheus"], "the 5 hidden species match the quest hints")
	var era: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/trias.json"))
	var placed := {}
	for b in era["biomes"].values():
		for sid in b["species"]:
			placed[sid] = true
	for key in ["water_species", "ocean_species", "air_species", "hidden"]:
		for sid in era[key]:
			placed[sid] = true
	placed["postosuchus"] = true   # the era boss
	check(placed.size() == 50, "every atlas animal can be met in the Trias")
	var tany: SpeciesData = load("res://data/species/tanystropheus.tres")
	var ptero: SpeciesData = load("res://data/species/eudimorphodon.tres")
	var shoni: SpeciesData = load("res://data/species/shonisaurus.tres")
	check(tany.habitat == SpeciesData.Habitat.WATER and not tany.tameable and ptero.habitat == SpeciesData.Habitat.AIR
		and shoni.habitat == SpeciesData.Habitat.OCEAN, "swimmers, sea creatures and fliers have their habitat and are not tamed")


func _test_big_map() -> void:
	print("big map with a sea")
	var era: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/eras/trias.json"))
	var g := MapGen.new(7, Vector2i(int(era["size"][0]), int(era["size"][1])))
	check(g.cells.x * g.cells.y >= 12 * 67500 * 0.95, "the Trias map is about 12 times the old one")
	var sea := 0
	var deep := 0
	var beach := 0
	for i in g.river.size():
		if g.river[i] >= 4:
			sea += 1
		if g.river[i] == 5:
			deep += 1
		if g.biome[i] == MapGen.BEACH:
			beach += 1
	check(sea > 0 and deep > 0 and beach > 0, "there is a sea with deep water and a beach")
	var east := true
	for y in range(0, g.cells.y, 37):
		east = east and g.river[g.idx(Vector2i(g.cells.x - 1, y))] == 5
	check(east, "the sea lies along the east edge")
	check(g.river[g.idx(Vector2i(3, g.cells.y - 4))] == 5 and g.river[g.idx(Vector2i(3, 3))] < 4
		and g.river[g.idx(Vector2i(g.cells.x / 2, g.cells.y - 4))] < 4, "a round bay fills the bottom-left corner only")
	check(g.walkable(g.ship_cell) and g.ship_cell.x < g.coast[g.ship_cell.y] - 20, "the ship stands on land, away from the sea")
	check(g.settlements.size() == 3 and g.pois.size() > 100, "villages and many more points of interest")
	check(not g.walkable(Vector2i(g.cells.x - 3, g.cells.y / 2)), "nobody walks on the sea")
	# ore veins: copper at the foot of cliffs beyond 2500 px, iron on the plateau beyond 7000 px
	var ship := g.world_of(g.ship_cell)
	var cu := g.nodes.filter(func(n): return n["kind"] == "filon_cuivre")
	var fe := g.nodes.filter(func(n): return n["kind"] == "filon_fer")
	print("    filons : %d cuivre, %d fer" % [cu.size(), fe.size()])
	check(cu.size() > 100 and cu.all(func(n): return n["pos"].distance_to(ship) > MapGen.COPPER_MIN_PX - 20.0), "copper veins, never near the ship")
	check(fe.size() > 60 and fe.all(func(n): return n["pos"].distance_to(ship) > MapGen.IRON_MIN_PX - 20.0), "iron veins, far out on the plateau")
	check(g.nodes[g.nodes.size() - 1]["kind"].begins_with("filon_"), "veins come after the other resources (old uids unchanged)")
	# passage stones: one per village and one by the arena, all on free land
	var spots := []
	for st in g.settlements:
		spots.append(g.free_spot(g.world_of(st["cell"]) + Vector2(46, 38), 0, 4))
	for poi in g.pois:
		if poi["kind"] == "arene_boss":
			spots.append(g.free_spot(g.world_of(poi["cell"]), 7, 14))
	var free := spots.size() == 4
	for sp in spots:
		var c := Vector2i(sp / MapGen.CELL)
		free = free and g.walkable(c) and g.river[g.idx(c)] == 0 and g.cliff[g.idx(c)] == 0
	check(free, "4 passage stones (3 villages + arena), all on walkable land")


func _test_balance() -> void:
	print("balance")
	var atlas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/atlas/trias.json"))
	var boss: SpeciesData = load("res://data/species/postosuchus.tres")
	var night_k: float = Clock.data()["night"]["speed_mult"]
	var max_wild := 0.0
	var apex_slow := true
	var mounts := []
	var by_size := []
	for e in atlas["species"]:
		var sp: SpeciesData = load("res://data/species/%s.tres" % e["id"])
		if sp.id == boss.id:
			continue
		max_wild = maxf(max_wild, sp.max_health)
		if sp.habitat == SpeciesData.Habitat.LAND and sp.aggressive and float(e["m"]) >= 3.0:
			apex_slow = apex_slow and sp.move_speed * night_k < Player.SPEED
		if sp.roles.has(SpeciesData.Role.MONTURE) and sp.tameable:
			mounts.append(String(sp.id))
		if sp.habitat == SpeciesData.Habitat.LAND and sp.diet == SpeciesData.Diet.CARNIVORE:
			by_size.append([float(e["m"]), sp.max_health])
	check(boss.max_health > max_wild, "the boss is tougher than any wild animal")
	check(apex_slow, "big land predators are slower than a walking player, even at night")
	by_size.sort()
	var grows := true
	for i in range(1, by_size.size()):
		grows = grows and by_size[i][1] >= by_size[i - 1][1]
	check(grows, "one formula: bigger carnivores have more health")
	mounts.sort()
	check(mounts.has("plateosaurus") and mounts.has("desmatosuchus") and mounts.has("placerias"), "big herbivores can be ridden")
	var prog: SpeciesData = load("res://data/species/proganochelys.tres")
	check(prog.diet == SpeciesData.Diet.HERBIVORE, "Proganochelys is not a carnivore")
	var fas: SpeciesData = load("res://data/species/fasolasuchus.tres")
	var coe: SpeciesData = load("res://data/species/coelophysis.tres")
	check(fas.is_apex() and not coe.is_apex(), "Fasolasuchus is a big predator, Coelophysis is not")


func _test_stamina() -> void:
	print("stamina")
	var p := Player.new()
	p.input_dir = Vector2.RIGHT
	p.sprinting = true
	var s1 := p._tick_speed(1.0)
	var t := 0.0
	while not p._exhausted and t < 20.0:
		p._tick_speed(0.1)
		t += 0.1
	check(s1 == Player.SPRINT_SPEED and t > 4.0 and t < 6.0, "sprint lasts about 5 s from full")
	check(p._tick_speed(0.1) == Player.SPEED, "out of breath: back to walking")
	p.sprinting = false
	for i in 40:
		p._tick_speed(0.1)
	check(p.stamina >= Player.STAMINA_RESTART and not p._exhausted, "stamina comes back after a rest")
	p.free()


func _test_food() -> void:
	print("food")
	check(Player.best_food({"viande": 2, "viande_grillee": 1}) == "viande_grillee", "cooked meat before raw meat")
	check(Player.best_food({"viande_grillee": 1, "brochette_prele": 1}) == "brochette_prele", "the most filling meal first")
	check(Player.best_food({"bois": 3}) == "", "nothing to eat")
	check(float(GameData.food("viande").get("hp", 0)) < 0.0, "raw meat has a malus")
	check(GameData.recipe_station("viande_grillee") == "feu_camp", "meals are cooked at the camp fire")
	check(not bool(GameData.structures()["feu_camp"].get("zoned", false)), "camp fire goes anywhere")


## Every recipe input, output, station and placeable points to something that exists.
func _test_data_links() -> void:
	print("data links")
	var items := GameData.items()
	var bad: Array[String] = []
	var keys := {}
	for id in GameData.recipes():
		var r: Dictionary = GameData.recipes()[id]
		if not items.has(id):
			bad.append("recette sans objet : " + id)
		for input in r["inputs"]:
			if not items.has(input):
				bad.append("%s : ingrédient inconnu %s" % [id, input])
		var st := String(r.get("station", ""))
		if st != "" and not GameData.structures().has(st):
			bad.append("%s : poste inconnu %s" % [id, st])
		var k := int(r["key"])
		if keys.has(k):
			bad.append("%s : clé %d déjà prise par %s" % [id, k, keys[k]])
		keys[k] = id
	for id in items:
		var pl := String(items[id].get("placeable", ""))
		if pl != "" and not GameData.structures().has(pl):
			bad.append("%s : structure inconnue %s" % [id, pl])
	for b in bad:
		print("    ", b)
	check(bad.is_empty(), "recipes, stations and placeables are consistent")


## Each tier hits clearly harder than the one before (about +30 %), and the boss needs iron.
func _test_tiers() -> void:
	print("tiers")
	var d := func(id): return float(GameData.weapon(id)["damage"])
	check(d.call("lance_cuivre") >= d.call("lance") * 1.2 and d.call("lance_fer") >= d.call("lance_cuivre") * 1.2, "spears: stone < copper < iron")
	check(d.call("epee_cuivre") > d.call("epee") and d.call("epee_fer") > d.call("epee_cuivre"), "swords: stone < copper < iron")
	check(d.call("arc_composite") > d.call("arc"), "composite bow beats the plain bow")
	# Chantier 07 (#200): the spear trades damage per second for reach, it must keep a real role.
	var dps := func(id): return float(GameData.weapon(id)["damage"]) / float(GameData.weapon(id)["cooldown"])
	for t in [["lance", "epee"], ["lance_cuivre", "epee_cuivre"], ["lance_fer", "epee_fer"]]:
		check(dps.call(t[1]) <= dps.call(t[0]) * 1.35, "%s keeps at least 3/4 of the %s DPS" % [t[0], t[1]])
		check(float(GameData.weapon(t[0])["range"]) > Boss.BITE_RANGE, "%s reaches further than the boss bite" % t[0])
	var inv := Inventory.new()
	inv.items = {"lance": 1, "lance_cuivre": 1, "lance_fer": 1}
	check(inv.best_of_family("lance") == "lance_fer", "the best spear carried is picked")
	inv.items = {"pioche_silex": 1}
	check(inv.tool_tier("pioche") == 1 and int(GameData.resource_nodes()["filon_fer"]["tier"]) == 2, "a flint pickaxe cannot break iron")
	var boss: SpeciesData = load("res://data/species/postosuchus.tres")
	check(boss.max_health == 800.0, "boss at 800 HP solo")
	# 2026-12-06: the boss health follows the group's best weapon (600 / 700 / 800 solo: a better weapon still shortens the fight).
	check(Boss.health_for_tier("postosuchus", 1, 800.0) == 600.0, "boss: 600 HP against stone weapons")
	check(Boss.health_for_tier("postosuchus", 2, 800.0) == 700.0, "boss: 700 HP against copper weapons")
	check(Boss.health_for_tier("postosuchus", 3, 800.0) == 800.0, "boss: 800 HP against iron weapons")
	check(Boss.health_for_tier("postosuchus", 5, 800.0) == 800.0, "boss: a tier past the table uses its top value")
	check(Boss.health_for_tier("inconnu", 3, 800.0) == 800.0, "boss without a table keeps its species health")
	var winv := Inventory.new()
	winv.items = {"gourdin": 1}
	check(winv.best_weapon_tier() == 1, "a club alone counts as stone")
	winv.items = {"lance": 1, "epee_cuivre": 1}
	check(winv.best_weapon_tier() == 2, "a copper sword makes the group copper")
	winv.items = {"arc_composite": 1}
	check(winv.best_weapon_tier() == 3, "the composite bow (iron) counts as iron")
	check(GameData.recipes()["poste_travail"]["inputs"].has("lingot_cuivre"), "work post belongs to tier 2: it needs copper")
	check(GameData.recipe_station("module_labo") == "fonderie" and GameData.recipes()["module_labo"]["inputs"].has("lingot_fer"), "lab module made of iron at the foundry")
	var armors := [Player.best_armor({"armure_cuir": 1, "armure_fer": 1}), Player.best_armor({"armure_cuir": 1})]
	check(armors == ["armure_fer", "armure_cuir"], "the best armor carried is worn")


func _test_map_bytes() -> void:
	print("map bytes")
	var g := MapGen.new(42, Vector2i(9600, 7200))
	var data := g.to_bytes()
	var h := MapGen.from_bytes(data, 42)
	var same := h != null and h.cells == g.cells and h.ship_cell == g.ship_cell
	for k in ["biome", "river", "path", "clearing", "dense", "level", "cliff", "village"]:
		same = same and h.get(k) == g.get(k)
	same = same and h.nodes.size() == g.nodes.size() and h.pois.size() == g.pois.size() and h.bridges == g.bridges
	var nodes_same := true
	for i in range(0, g.nodes.size(), 97):
		nodes_same = nodes_same and h.nodes[i]["kind"] == g.nodes[i]["kind"] and h.nodes[i]["pos"] == g.nodes[i]["pos"]
	check(same and nodes_same, "a saved map reads back identical (layers, resources, places)")
	check(MapGen.from_bytes(PackedByteArray([1, 2, 3]), 42) == null, "unreadable map data is refused")
	var bm := BiomeMap.new("trias", 42, h)
	check(bm.gen == h and bm.size == Vector2(9600, 7200), "a ready map is used as is, with its own size")


func _test_exploration() -> void:
	print("exploration")
	var ex := Exploration.new().setup(Vector2(33280, 24960))
	check(ex.grid == Vector2i(260, 195) and ex.count() == 0, "fog grid of 128 px squares, all hidden at first")
	var fresh := ex.reveal(Vector2(5000, 5000))
	check(fresh.size() > 20 and ex.is_explored(Vector2(5000, 5000)) and ex.is_explored(Vector2(5300, 5000)), "walking reveals a circle around the player")
	check(not ex.is_explored(Vector2(6000, 5000)) and ex.reveal(Vector2(5000, 5000)).is_empty(), "only nearby squares, and only once")
	var copy := Exploration.new().setup(Vector2(33280, 24960))
	copy.load_save(ex.to_save())
	check(copy.explored == ex.explored, "the explored map is saved and read back")
	var other := Exploration.new().setup(Vector2(33280, 24960))
	other.apply(fresh)
	check(other.explored == ex.explored, "a client applies the squares the host sends")
	var fog := ex.fog_image()
	check(fog.get_size() == ex.grid and fog.get_pixel(0, 0).a > 0.9, "fog image: opaque where nobody went")
	var g := MapGen.new(42, Vector2i(9600, 7200))
	var edge_ok := g.edge[g.idx(Vector2i(2, g.cells.y / 2))] == 1 and not g.walkable(Vector2i(2, g.cells.y / 2))
	check(edge_ok and g.edge[g.idx(g.ship_cell)] == 0, "the map ends in an impassable forest band, never at the ship")
	var bm := BiomeMap.new("trias", 42, g)
	check(bm.map_image().get_size() == g.cells, "map screen image: one pixel per cell")
	if not InputMap.has_action("ui_map"):
		InputMap.add_action("ui_map")
	Controls.rebind("ui_map", KEY_TAB)
	check(Controls.key_name("ui_map") == "Tab", "the map key can be changed")
	Controls.rebind("ui_map", KEY_M)
	Controls.add_weapon_keys()
	var key_ev := func(code: int, physical: bool) -> InputEventKey:
		var e := InputEventKey.new()
		if physical:
			e.physical_keycode = code
		else:
			e.keycode = code
		e.pressed = true
		return e
	check(InputMap.event_is_action(key_ev.call(KEY_AMPERSAND, false), "equip_1"), "AZERTY & picks weapon 1")
	check(InputMap.event_is_action(key_ev.call(0xE9, false), "equip_2"), "AZERTY é picks weapon 2")
	check(InputMap.event_is_action(key_ev.call(KEY_PARENLEFT, false), "equip_5"), "AZERTY ( picks weapon 5")
	check(InputMap.event_is_action(key_ev.call(KEY_3, false), "equip_3"), "digit 3 picks weapon 3")
	check(InputMap.event_is_action(key_ev.call(KEY_KP_4, true), "equip_4"), "keypad 4 picks weapon 4")


## Chantier 02: small creatures, elites, groups, mini-bosses (pure parts).
func _test_fauna() -> void:
	var src := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	src.set_pixel(1, 1, Color.BLACK)
	var o := Dino.outline_image(src, Color.WHITE)
	check(o.get_size() == Vector2i(5, 5), "outline: one pixel larger on each side")
	check(o.get_pixel(2, 1).a > 0.5 and o.get_pixel(1, 2).a > 0.5 and o.get_pixel(2, 2).a == 0.0 and o.get_pixel(1, 1).a == 0.0,
		"outline: around the sprite, not on it, not in the corners")
	var small := 0
	for sid in ["morganucodon", "brasilodon", "haramiyavia", "kuehneotherium", "adelobasileus"]:
		var sp: SpeciesData = load("res://data/species/%s.tres" % sid)
		var t := sp.texture()
		if t and maxf(t.get_width(), t.get_height()) * sp.sprite_scale < float(GameData.fauna()["small"]["max_px"]):
			small += 1
	check(small == 5, "the 5 mammaliaforms get an outline")
	var eo: SpeciesData = load("res://data/species/eoraptor.tres")
	check(maxf(eo.texture().get_width(), eo.texture().get_height()) >= float(GameData.fauna()["small"]["max_px"]), "an Eoraptor gets none")
	var coelo: SpeciesData = load("res://data/species/coelophysis.tres")
	check(Dino.roll_elite(coelo, 1000.0, false, 0.0, 0.0) == "", "no elite near the ship")
	check(Dino.roll_elite(coelo, 4000.0, false, 0.5, 0.0) == "", "elites are rare (chance roll)")
	check(Dino.roll_elite(coelo, 4000.0, false, 0.0, 0.0) != "", "an elite past 2500 px when the roll says so")
	var near_ok := true
	var night_seen := false
	for i in 50:
		var a := Dino.roll_elite(coelo, 4000.0, false, 0.0, i / 50.0)
		near_ok = near_ok and a != "ancien" and a != "nocturne"
		night_seen = night_seen or Dino.roll_elite(coelo, 8000.0, true, 0.0, i / 50.0) == "nocturne"
	check(near_ok, "no Ancien under 7000 px, no Nocturne by day")
	check(night_seen and Dino.roll_elite(coelo, 8000.0, true, 0.0, 0.999) != "", "far away at night every attribute can show up")
	var meto: SpeciesData = load("res://data/species/metoposaurus.tres")
	check(Dino.roll_elite(meto, 8000.0, false, 0.0, 0.0) == "", "swimmers are never elites")
	check(GameData.items().has("coeur_ancien") and GameData.items().has("trophee_elite"), "elite loot items exist")


func _test_settings() -> void:
	print("settings")
	Settings.file = "user://settings_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.load_settings()
	check(Settings.get_value("volume_general") == 80 and Settings.get_value("aide_touches") == true, "defaults without a file")
	for b in Settings.BUSES:
		check(AudioServer.get_bus_index(b) > 0, "sound bus %s exists" % b)
	Settings.set_value("volume_musique", 50)
	var i := AudioServer.get_bus_index("Musique")
	check(absf(AudioServer.get_bus_volume_db(i) - linear_to_db(0.5)) < 0.01, "music volume applied to its bus")
	Settings.set_value("volume_effets", 0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Effets")), "volume 0 mutes the bus")
	Settings.set_value("volume_general", 140)
	check(Settings.get_value("volume_general") == 100, "volume clamped to 100")
	Settings.set_value("aide_touches", false)
	Settings.values = {}
	Settings.load_settings()
	check(Settings.get_value("volume_musique") == 50 and Settings.get_value("aide_touches") == false and Settings.get_value("volume_general") == 100, "options kept in the file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.file))
	Settings.file = Settings.FILE


func _test_lang() -> void:
	print("languages")
	Lang.set_code("en")
	check(Lang.t("Fabrication") == "Crafting", "English: a plain text")
	check(Lang.t("Inconnu") == "Unknown" and Lang.t("pas une clé") == "pas une clé", "unknown text unchanged")
	check(Lang.fmt("Posé : %s", ["Palissade"]) == "Placed: Palisade", "host message: format and argument translated")
	check(Lang.t("forêt de fougères") == "fern forest", "lower-case name from a sentence")
	check(GameData.item_name(&"bois") == "Wood", "item names translated")
	Lang.set_code("fr")
	check(Lang.t("Fabrication") == "Fabrication" and GameData.item_name(&"bois") == "Bois", "French: source text")
