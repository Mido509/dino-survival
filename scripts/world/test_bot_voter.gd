extends Node
## Idle client bot that votes yes to every jump (--bot=voter).
var wanted_dir := Vector2.ZERO
var auto_vote := true


func _ready() -> void:
	add_to_group("bot")
