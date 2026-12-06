class_name MainMenu
extends CanvasLayer
## Title screen: continue a saved world, start a new one, or join a friend.

signal continue_world(world_name: String)
signal new_world(world_name: String)
signal join(address: String)

const FONT := 8

var world_field: LineEdit
var continue_btn: Button
var new_btn: Button
var ip_field: LineEdit
var status: Label
var options: OptionsPanel


func _ready() -> void:
	layer = 10
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.08, 0.06)
	bg.size = Vector2(640, 360)
	add_child(bg)
	var frame := PanelContainer.new()   # styled by UiTheme
	frame.position = Vector2(206, 58)
	frame.custom_minimum_size = Vector2(228, 0)
	add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(200, 0)
	box.add_theme_constant_override("separation", 4)
	frame.add_child(box)
	var title := _label("DINO SURVIVAL", 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color(1, 0.8, 0.4)
	box.add_child(title)
	var sub := _label("prototype - titre provisoire")
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.5)
	box.add_child(sub)
	box.add_child(_spacer(8))
	box.add_child(_label("Monde"))
	world_field = _field("monde")
	world_field.text_changed.connect(func(_t): _refresh())
	box.add_child(world_field)
	continue_btn = _button("Continuer", func(): continue_world.emit(_world()))
	box.add_child(continue_btn)
	new_btn = _button("Nouvelle partie", func(): new_world.emit(_free_name(_world())))
	box.add_child(new_btn)
	box.add_child(_spacer(8))
	box.add_child(_label("Rejoindre un ami (adresse IP)"))
	ip_field = _field("127.0.0.1")
	box.add_child(ip_field)
	box.add_child(_button("Rejoindre", func():
		status.text = "Connexion..."
		join.emit(ip_field.text.strip_edges())))
	box.add_child(_spacer(4))
	box.add_child(_button("Options", func(): options.open()))
	status = _label("")
	status.modulate = Color(1, 0.6, 0.5)
	box.add_child(status)
	options = OptionsPanel.new()
	add_child(options)
	_refresh()


## Gamepad (#208): something always has the focus, so the D-pad and [A] work on the title screen.
func _process(_delta: float) -> void:
	if not Controls.pad_active or not visible:
		return
	var owner := get_viewport().gui_get_focus_owner()
	if options.visible:
		if owner == null or not options.is_ancestor_of(owner):
			for c in options.find_children("*", "", true, false):
				if c is Slider or c is BaseButton:
					(c as Control).focus_mode = Control.FOCUS_ALL
			var first := options.find_children("*", "Slider", true, false)
			if not first.is_empty():
				(first[0] as Control).grab_focus()
	elif owner == null or not owner.is_visible_in_tree():
		(continue_btn if not continue_btn.disabled else new_btn).grab_focus()


func show_error(text: String) -> void:
	status.text = text


func _world() -> String:
	var n := world_field.text.strip_edges()
	return n if n != "" else "monde"


## A new game never overwrites a save: "monde" becomes "monde-2" if needed.
static func _free_name(base: String) -> String:
	if not SaveGame.exists(base):
		return base
	var i := 2
	while SaveGame.exists("%s-%d" % [base, i]):
		i += 1
	return "%s-%d" % [base, i]


func _refresh() -> void:
	var exists := SaveGame.exists(_world())
	continue_btn.disabled = not exists
	continue_btn.text = Lang.t("Continuer « %s »") % _world() if exists else Lang.t("Continuer (aucune sauvegarde)")


func _label(text: String, size: int = FONT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l


func _field(text: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = text
	f.add_theme_font_size_override("font_size", FONT)
	return f


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", FONT)
	b.pressed.connect(cb)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
