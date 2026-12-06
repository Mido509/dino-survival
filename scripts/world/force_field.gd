class_name ForceField
extends RefCounted
## Ship force field: a level (size) chosen by the players, powered by an energy reserve.
## Energy comes from fuel (charcoal) deposited at the ship. Higher levels drain faster.
## Resistance: each carnivore pushed back costs energy (more for stronger creatures).
## At 0 energy the field is down: no safe zone. Tuning lives in data/ship.json.
## Mode (set by the host): ACTIVE = a player is in the build zone, the chosen level runs;
## STANDBY = only working dinos, the field drops to level 1 at most; REST = nobody, no drain, no field.
## A level whose entry names a "module" needs that ship module installed.

enum { ACTIVE, STANDBY, REST }

var data := {}
var level := 1
var energy := 30.0
var mode := ACTIVE
## Ship modules installed (id -> true). Filled by the module system.
var installed := {}


func _init() -> void:
	var f := FileAccess.open("res://data/ship.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	level = int(data["start_level"])
	energy = float(data["start_energy"])


## Highest level the players can choose (levels behind a missing module are locked).
func max_level() -> int:
	var best := 0
	for i in data["levels"].size():
		var m := String(data["levels"][i].get("module", ""))
		if m == "" or installed.has(m):
			best = i
	return best


## Level actually running, given the mode.
func effective_level() -> int:
	match mode:
		STANDBY:
			return mini(level, 1)
		REST:
			return 0
	return level


func mode_name() -> String:
	return ["actif", "veille", "repos"][mode]


## Reserve size: the base value, or more with a tank module.
func max_energy() -> float:
	var best := float(data["max_energy"])
	for m in installed:
		best = maxf(best, float(module_def(m).get("effect", {}).get("max_energy", 0)))
	return best


## Energy made every minute by the generator modules (the best one counts), field on or not.
func generated_per_minute() -> float:
	var best := 0.0
	for m in installed:
		best = maxf(best, float(module_def(m).get("effect", {}).get("energy_per_minute", 0)))
	return best


func module_def(id: String) -> Dictionary:
	return data.get("modules", {}).get(id, {})


## Why a module cannot be installed now ("" = it can). Item checks are the caller's.
func module_refusal(id: String) -> String:
	var def := module_def(id)
	if def.is_empty():
		return "Module inconnu"
	if installed.has(id):
		return "Déjà installé"
	var req := String(def.get("requires", ""))
	if req != "" and not installed.has(req):
		return Lang.t("Il faut d'abord : ") + Lang.t(String(module_def(req).get("name", req)))
	return ""


func is_up() -> bool:
	return effective_level() > 0 and energy > 0.0


## Current protected radius (0 when off or out of energy).
func radius() -> float:
	return float(data["levels"][effective_level()]["radius"]) if is_up() else 0.0


func max_radius() -> float:
	return float(data["levels"][max_level()]["radius"])


func drain_per_second() -> float:
	return per_minute() / 60.0


## Energy used per minute at the running level.
func per_minute() -> float:
	return float(data["levels"][effective_level()]["per_minute"])


func set_level(l: int) -> void:
	level = clampi(l, 0, max_level())


## Returns true if the field just went down.
func tick(delta: float) -> bool:
	var gen := generated_per_minute()
	if gen > 0.0:
		energy = minf(max_energy(), energy + gen / 60.0 * delta)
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
	var per_min := per_minute()
	return INF if per_min <= 0.0 else energy / per_min
