class_name OptionsPanel
extends PanelContainer
## Options window (#207): sound volumes, display, help bar. Used by the pause menu and the
## title screen. Every change is applied and saved at once (Settings).

signal closed

const FONT := 8
const VOLUMES := [["volume_general", "Volume général"], ["volume_musique", "Musique"],
	["volume_effets", "Effets sonores"], ["volume_ambiance", "Ambiance (vent, eau, pluie)"]]
const TOGGLES := [["plein_ecran", "Plein écran"], ["vsync", "Synchronisation verticale"],
	["aide_touches", "Aide des touches en bas de l'écran"]]

var _value_labels := {}


func _ready() -> void:
	custom_minimum_size = Vector2(280, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.94)
	sb.border_color = Color(0.7, 0.6, 0.4)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	add_theme_stylebox_override("panel", sb)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	add_child(body)
	var title := _label("Options")
	title.modulate = Color(1, 0.85, 0.4)
	body.add_child(title)
	body.add_child(_label("Son"))
	var grid := GridContainer.new()
	grid.columns = 3
	body.add_child(grid)
	for spec in VOLUMES:
		var key: String = spec[0]
		grid.add_child(_label(spec[1]))
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.custom_minimum_size = Vector2(100, 10)
		s.value = int(Settings.get_value(key))
		s.name = key
		var val := _label("%d %%" % int(s.value))
		val.custom_minimum_size = Vector2(30, 0)
		_value_labels[key] = val
		s.value_changed.connect(func(v: float):
			Settings.set_value(key, int(v))
			val.text = "%d %%" % int(v))
		grid.add_child(s)
		grid.add_child(val)
	body.add_child(_label("Affichage"))
	for spec in TOGGLES:
		var key: String = spec[0]
		var c := CheckBox.new()
		c.text = spec[1]
		c.name = key
		c.add_theme_font_size_override("font_size", FONT)
		c.button_pressed = bool(Settings.get_value(key))
		c.toggled.connect(func(on: bool): Settings.set_value(key, on))
		body.add_child(c)
	var close := Button.new()
	close.text = "Fermer"
	close.add_theme_font_size_override("font_size", FONT)
	close.pressed.connect(func():
		hide()
		closed.emit())
	body.add_child(close)
	hide()


## Shows the window centred, with the values on file.
func open() -> void:
	for spec in VOLUMES:
		var s := find_child(spec[0], true, false) as HSlider
		if s:
			s.set_value_no_signal(int(Settings.get_value(spec[0])))
			_value_labels[spec[0]].text = "%d %%" % int(s.value)
	for spec in TOGGLES:
		var c := find_child(spec[0], true, false) as CheckBox
		if c:
			c.set_pressed_no_signal(bool(Settings.get_value(spec[0])))
	show()
	reset_size()
	position = ((Vector2(640, 360) - size) / 2.0).round()


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT)
	return l
