class_name UiTheme
extends RefCounted
## Pixel-art look of every window, button, box and slider (#209). The pieces are small
## 9-slice images in assets/ui/, drawn by tools/build_ui_theme.py. apply() writes them into
## Godot's default theme at start-up, so every Control of the game uses them, under any
## CanvasLayer, without a theme to pass around. Code that sets its own style keeps it.

const DIR := "res://assets/ui/"
## Pixel font of the whole game (assets/fonts/LICENCE.md). Sharp at 8 px and its multiples.
## To try another one, change this path (and FONT_SIZE if it is drawn on another grid).
const FONT_FILE := "res://assets/fonts/PixelOperator8.ttf"
const TEXT := Color(0.93, 0.88, 0.78)
const TEXT_HOVER := Color(1.0, 0.86, 0.5)
const TEXT_OFF := Color(0.6, 0.57, 0.52)
const ACCENT := Color(1.0, 0.82, 0.39)
const FONT_SIZE := 8

static var _done := false


static func apply() -> void:
	if _done:
		return
	_done = true
	var t := ThemeDB.get_default_theme()
	t.default_font_size = FONT_SIZE
	var font := load(FONT_FILE) as FontFile
	if font:
		font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		font.hinting = TextServer.HINTING_NONE
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		t.default_font = font
	# windows
	var panel := _box("panel.png", 3, Vector4(6, 5, 6, 5))
	for type in ["PanelContainer", "Panel"]:
		t.set_stylebox("panel", type, panel)
	t.set_stylebox("panel", "TooltipPanel", _box("panel_small.png", 2, Vector4(4, 2, 4, 2)))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", FONT_SIZE)
	# buttons
	var content := Vector4(6, 2, 6, 3)
	t.set_stylebox("normal", "Button", _box("button.png", 2, content))
	t.set_stylebox("hover", "Button", _box("button_hover.png", 2, content))
	t.set_stylebox("pressed", "Button", _box("button_pressed.png", 2, content + Vector4(0, 1, 0, -1)))
	t.set_stylebox("hover_pressed", "Button", _box("button_pressed.png", 2, content + Vector4(0, 1, 0, -1)))
	t.set_stylebox("disabled", "Button", _box("button_disabled.png", 2, content))
	t.set_stylebox("focus", "Button", _box("focus.png", 2, Vector4.ZERO))
	for c in ["font_color", "font_focus_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT_HOVER)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_hover_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", TEXT_OFF)
	# check boxes: no box around the text, a small sunk square with an amber tick
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 2
	empty.content_margin_right = 2
	empty.content_margin_top = 1
	empty.content_margin_bottom = 1
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(s, "CheckBox", empty)
	t.set_stylebox("focus", "CheckBox", _box("focus.png", 2, Vector4.ZERO))
	t.set_icon("unchecked", "CheckBox", _tex("check_off.png"))
	t.set_icon("checked", "CheckBox", _tex("check_on.png"))
	t.set_icon("unchecked_disabled", "CheckBox", _tex("check_off.png"))
	t.set_icon("checked_disabled", "CheckBox", _tex("check_on.png"))
	t.set_constant("h_separation", "CheckBox", 4)
	for c in ["font_color", "font_focus_color", "font_pressed_color"]:
		t.set_color(c, "CheckBox", TEXT)
	t.set_color("font_hover_color", "CheckBox", TEXT_HOVER)
	t.set_color("font_hover_pressed_color", "CheckBox", TEXT_HOVER)
	# sliders
	var track := _box("field.png", 2, Vector4(0, 2, 0, 2))
	t.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.55, 0.4, 0.22)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	t.set_stylebox("grabber_area", "HSlider", fill)
	var fill_hi := fill.duplicate() as StyleBoxFlat
	fill_hi.bg_color = Color(0.75, 0.57, 0.3)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_icon("grabber", "HSlider", _tex("grabber.png"))
	t.set_icon("grabber_highlight", "HSlider", _tex("grabber_hover.png"))
	t.set_icon("grabber_disabled", "HSlider", _tex("grabber.png"))
	t.set_stylebox("focus", "HSlider", _box("focus.png", 2, Vector4.ZERO))
	# text fields
	t.set_stylebox("normal", "LineEdit", _box("field.png", 2, Vector4(4, 2, 4, 2)))
	t.set_stylebox("read_only", "LineEdit", _box("field.png", 2, Vector4(4, 2, 4, 2)))
	t.set_stylebox("focus", "LineEdit", _box("focus.png", 2, Vector4.ZERO))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(0.6, 0.45, 0.2, 0.6))
	# scroll bars: thin, bronze
	for type in ["VScrollBar", "HScrollBar"]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = Color(0.08, 0.06, 0.04, 0.8)
		bar.content_margin_left = 2
		bar.content_margin_right = 2
		bar.content_margin_top = 2
		bar.content_margin_bottom = 2
		t.set_stylebox("scroll", type, bar)
		t.set_stylebox("scroll_focus", type, bar)
		for s in ["grabber", "grabber_highlight", "grabber_pressed"]:
			t.set_stylebox(s, type, _box("scroll_grabber_hover.png" if s != "grabber" else "scroll_grabber.png", 1, Vector4.ZERO))
	# labels
	t.set_color("font_color", "Label", TEXT)


## 9-slice style from an image of assets/ui: `edge` pixels on each side stay sharp.
## `content` = left, top, right, bottom room around what is inside.
static func _box(file: String, edge: int, content: Vector4) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(file)
	sb.texture_margin_left = edge
	sb.texture_margin_top = edge
	sb.texture_margin_right = edge
	sb.texture_margin_bottom = edge
	sb.content_margin_left = content.x
	sb.content_margin_top = content.y
	sb.content_margin_right = content.z
	sb.content_margin_bottom = content.w
	return sb


static func _tex(file: String) -> Texture2D:
	return load(DIR + file) as Texture2D
