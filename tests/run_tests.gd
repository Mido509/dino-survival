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
	for id in ["coelophysis", "plateosaurus", "herrerasaurus"]:
		var s: SpeciesData = load("res://data/species/%s.tres" % id)
		check(s != null and s.id == StringName(id), "%s loads with its id" % id)
	var c: SpeciesData = load("res://data/species/coelophysis.tres")
	check(c.accepted_tools.has(&"lasso"), "coelophysis accepts the lasso")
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
	print("capture flow")
	var h := HealthComponent.new()
	h.max_health = 40
	h._ready()
	var c := CaptureComponent.new()
	c.species = load("res://data/species/coelophysis.tres")
	c.health = h
	check(c.chance_with(&"lasso", 1.0) == 0.0, "no chance at full health")
	h.apply_damage(36)
	check(c.chance_with(&"harpon", 1.0) == 0.0, "wrong tool: no chance")
	var rec := c.try_capture(&"lasso", 1.0, "steam:76561190000000001", 0.0)
	check(rec != null, "capture succeeds with a low roll")
	check(rec.species_id == &"coelophysis" and rec.owner_stable_id == "steam:76561190000000001", "record has species and stable owner")
	check(rec.uid.length() == 32, "record has a 128-bit unique id")
	var fail := c.try_capture(&"lasso", 1.0, "steam:1", 0.99)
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
	var json := JSON.stringify(r.to_dict())
	var back := DinoRecord.from_dict(JSON.parse_string(json))
	check(back.uid == r.uid, "uid survives")
	check(back.species_id == &"plateosaurus" and back.level == 3, "species and level survive")
	check(back.traits == r.traits and back.nickname == "Gros Pierre", "traits and nickname survive")
	check(back.access == DinoRecord.Access.PRIVATE, "access survives")


func _test_access_rules() -> void:
	print("access rules")
	var r := DinoRecord.create(&"coelophysis", "steam:owner")
	check(r.can_use("steam:other"), "team dino usable by everyone")
	r.access = DinoRecord.Access.PRIVATE
	check(r.can_use("steam:owner") and not r.can_use("steam:other"), "private dino: owner only")
