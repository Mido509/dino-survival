class_name CaptureComponent
extends Node
## Taming rules for a wild creature. Runs on the host only.
## Design (2026-12-02, option 2): taming uses a brew made from gathered ingredients.
## - Herbivores: the right brew tames them without combat (high chance).
## - Carnivores: must be weakened first; the right brew then has a chance that grows as health drops.
## The brew is consumed on every attempt, success or not.

signal captured(record: DinoRecord)
signal capture_failed(chance: float)

@export var species: SpeciesData
@export var health: HealthComponent

const MAX_CHANCE := 0.95
const PEACEFUL_CHANCE := 0.9
const BREW_POWER := 1.5


## Pure function, kept static so it can be unit-tested and tuned.
static func compute_chance(base: float, health_ratio: float, tool_power: float) -> float:
	if health_ratio >= 1.0:
		return 0.0
	var weakness := pow(1.0 - clampf(health_ratio, 0.0, 1.0), 2.0)
	return clampf(base * tool_power * weakness, 0.0, MAX_CHANCE)


func chance_with(brew_id: StringName) -> float:
	if species == null or health == null or brew_id != species.brew_id():
		return 0.0
	if species.peaceful_taming():
		return PEACEFUL_CHANCE
	return compute_chance(species.capture_base, health.ratio(), BREW_POWER)


## roll: inject a value in [0,1) for deterministic tests; -1 = random.
func try_capture(brew_id: StringName, owner_stable_id: String, roll: float = -1.0) -> DinoRecord:
	var chance := chance_with(brew_id)
	var r := randf() if roll < 0.0 else roll
	if r < chance:
		var record := DinoRecord.create(species.id, owner_stable_id)
		record.health = maxf(health.current_health, 1.0)
		captured.emit(record)
		return record
	capture_failed.emit(chance)
	return null
