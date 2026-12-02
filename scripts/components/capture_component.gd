class_name CaptureComponent
extends Node
## Capture rules for a wild creature. Runs on the host only.
## Rule from the design doc: weaken without killing, then use a crafted tool.
## Chance rises as health drops; a knocked-out creature is easiest to catch.

signal captured(record: DinoRecord)
signal capture_failed(chance: float)

@export var species: SpeciesData
@export var health: HealthComponent

const MAX_CHANCE := 0.95


## Pure function, kept static so it can be unit-tested and tuned.
static func compute_chance(base: float, health_ratio: float, tool_power: float) -> float:
	if health_ratio >= 1.0:
		return 0.0
	var weakness := pow(1.0 - clampf(health_ratio, 0.0, 1.0), 2.0)
	return clampf(base * tool_power * weakness, 0.0, MAX_CHANCE)


func chance_with(tool_id: StringName, tool_power: float) -> float:
	if species == null or health == null:
		return 0.0
	if not species.accepted_tools.has(tool_id):
		return 0.0
	return compute_chance(species.capture_base, health.ratio(), tool_power)


## roll: inject a value in [0,1) for deterministic tests; -1 = random.
func try_capture(tool_id: StringName, tool_power: float, owner_stable_id: String, roll: float = -1.0) -> DinoRecord:
	var chance := chance_with(tool_id, tool_power)
	var r := randf() if roll < 0.0 else roll
	if r < chance:
		var record := DinoRecord.create(species.id, owner_stable_id)
		record.health = maxf(health.current_health, 1.0)
		captured.emit(record)
		return record
	capture_failed.emit(chance)
	return null
