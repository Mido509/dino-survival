class_name Villager
extends Node2D
## A villager of one of the three peoples. Purely local: it potters around its spot, shows its name
## when the local player comes close, and talks when spoken to ([F]). Nothing goes over the network.

const TALK_RANGE := 36.0

var people := ""
var info := {}          # {name, role, lines} from data/peoples.json
var home := Vector2.ZERO
var _target := Vector2.ZERO
var _wait := 0.0
var _label: Label
var _check_t := 0.0


func setup(p_people: String, p_info: Dictionary, sprite: String, at: Vector2) -> Villager:
	people = p_people
	info = p_info
	home = at
	position = at
	_target = at
	name = "PNJ_%s" % String(p_info["name"]).validate_node_name()
	var tex: Texture2D = load("res://assets/peuples/%s.png" % sprite)
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.offset = Vector2(-floorf(tex.get_width() / 2.0), -tex.get_height())
	add_child(s)
	_label = Label.new()
	_label.text = info["name"] + ("" if String(info.get("role", "")) == "" else " (%s)" % info["role"])
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("outline_size", 3)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_label.position = Vector2(-60, -tex.get_height() - 12)
	_label.size = Vector2(120, 10)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.visible = false
	add_child(_label)
	_wait = randf_range(1.0, 4.0)
	return self


func _draw() -> void:
	draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 6.0, Color(0, 0, 0, 0.22))


func _process(delta: float) -> void:
	# pottering: short walks around home, pauses in between
	if _wait > 0.0:
		_wait -= delta
	else:
		position = position.move_toward(_target, 10.0 * delta)
		if position.distance_to(_target) < 0.5:
			_wait = randf_range(2.0, 6.0)
			_target = home + Vector2(randf_range(-22, 22), randf_range(-14, 14))
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.25
		var world := get_tree().get_first_node_in_group("world")
		var me: Node2D = world.local_player() if world else null
		_label.visible = me != null and world.villager_near(me.position) == self
