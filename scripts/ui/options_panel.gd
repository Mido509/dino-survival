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
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	add_child(body)
	var title := _label("Options")
	title.modulate = Color(1, 0.85, 0.4)
	body.add_child(title)
	body.add_child(_section("Son"))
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
		s.focus_mode = Control.FOCUS_NONE   # the gamepad gives it the focus (Hud._pad_focus)
		var val := _label("%d %%" % int(s.value))
		val.custom_minimum_size = Vector2(30, 0)
		_value_labels[key] = val
		s.value_changed.connect(func(v: float):
			Settings.set_value(key, int(v))
			val.text = "%d %%" % int(v))
		grid.add_child(s)
		grid.add_child(val)
	body.add_child(_section("Langue"))
	var lang := OptionButton.new()
	lang.name = "langue"
	lang.focus_mode = Control.FOCUS_NONE
	lang.add_theme_font_size_override("font_size", FONT)
	for code in Lang.LANGUAGES:
		lang.add_item(Lang.LANGUAGES[code])
		lang.set_item_metadata(lang.item_count - 1, code)
		lang.set_item_auto_translate_mode(lang.item_count - 1, Node.AUTO_TRANSLATE_MODE_DISABLED)
	lang.item_selected.connect(func(i: int): Settings.set_value("langue", String(lang.get_item_metadata(i))))
	body.add_child(lang)
	body.add_child(_section("Affichage"))
	for spec in TOGGLES:
		var key: String = spec[0]
		var c := CheckBox.new()
		c.text = spec[1]
		c.name = key
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_font_size_override("font_size", FONT)
		c.button_pressed = bool(Settings.get_value(key))
		c.toggled.connect(func(on: bool): Settings.set_value(key, on))
		body.add_child(c)
	var close := Button.new()
	close.text = "Fermer"
	close.focus_mode = Control.FOCUS_NONE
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
	var lang := find_child("langue", true, false) as OptionButton
	for i in lang.item_count:
		if String(lang.get_item_metadata(i)) == Lang.code():
			lang.select(i)
	for spec in TOGGLES:
		var c := find_child(spec[0], true, false) as CheckBox
		if c:
			c.set_pressed_no_signal(bool(Settings.get_value(spec[0])))
	show()
	reset_size()
	position = ((Vector2(640, 360) - size) / 2.0).round()
	_center.call_deferred()   # once the language list has its real width


func _center() -> void:
	reset_size()
	position = ((Vector2(640, 360) - size) / 2.0).round()


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", FONT)
	return l


func _section(text: String) -> Label:
	var l := _label(text)
	l.modulate = Color(0.85, 0.75, 0.55)
	return l
