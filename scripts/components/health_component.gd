class_name HealthComponent
extends Node
## Health shared by players and creatures. Only the host (multiplayer authority)
## should call apply_damage; clients receive the value through synchronization.

signal health_changed(current: float, maximum: float)
signal knocked_out(source_id: int)

@export var max_health: float = 50.0
@export var current_health: float = -1.0:
	set(value):
		current_health = clampf(value, 0.0, max_health)
		health_changed.emit(current_health, max_health)

## Creatures can be knocked out instead of killed (captured dinos never die).
@export var knock_out_instead_of_death: bool = false


func _ready() -> void:
	if current_health < 0.0:
		current_health = max_health


func ratio() -> float:
	return 0.0 if max_health <= 0.0 else current_health / max_health


func is_down() -> bool:
	return current_health <= 0.0


## Share of the damage taken (armor): 1 = full damage, 0.75 = a quarter is stopped.
var damage_factor := 1.0


## pierce: ignores the armor (hunger, raw food).
func apply_damage(amount: float, source_id: int = 0, pierce := false) -> float:
	if not pierce:
		amount *= damage_factor
	if amount <= 0.0 or is_down():
		return 0.0
	var before := current_health
	current_health = current_health - amount
	if is_down():
		knocked_out.emit(source_id)
	return before - current_health


func heal(amount: float) -> void:
	if amount > 0.0:
		current_health = current_health + amount
