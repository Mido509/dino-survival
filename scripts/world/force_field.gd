class_name ForceField
extends RefCounted
## Ship force field: a level (size) chosen by the players, powered by an energy reserve.
## Energy comes from fuel (charcoal) deposited at the ship. Higher levels drain faster.
## Resistance: each carnivore pushed back costs energy (more for stronger creatures).
## At 0 energy the field is down: no safe zone. Tuning lives in data/ship.json.

var data := {}
var level := 1
var energy := 30.0


func _init() -> void:
	var f := FileAccess.open("res://data/ship.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	level = int(data["start_level"])
	energy = float(data["start_energy"])


func max_level() -> int:
	return data["levels"].size() - 1


func max_energy() -> float:
	return float(data["max_energy"])


func is_up() -> bool:
	return level > 0 and energy > 0.0


## Current protected radius (0 when off or out of energy).
func radius() -> float:
	return float(data["levels"][level]["radius"]) if is_up() else 0.0


func max_radius() -> float:
	return float(data["levels"][max_level()]["radius"])


func drain_per_second() -> float:
	return float(data["levels"][level]["per_minute"]) / 60.0


func set_level(l: int) -> void:
	level = clampi(l, 0, max_level())


## Returns true if the field just went down.
func tick(delta: float) -> bool:
	if not is_up():
		return false
	energy = maxf(0.0, energy - drain_per_second() * delta)
	return energy <= 0.0


## Adds fuel; returns how many units were actually used (the reserve is capped).
func deposit(fuel_id: String, amount: int) -> int:
	var per := float(data["energy_per_fuel"].get(fuel_id, 0))
	if per <= 0.0:
		return 0
	var room := int(floor((max_energy() - energy) / per))
	var used := mini(amount, room)
	energy += used * per
	return used


## Returns true if the field just went down.
func repel(attack_damage: float) -> bool:
	if not is_up():
		return false
	energy = maxf(0.0, energy - attack_damage * float(data["repel_cost_per_damage"]))
	return energy <= 0.0


func minutes_left() -> float:
	var per_min := float(data["levels"][level]["per_minute"])
	return INF if per_min <= 0.0 else energy / per_min
