class_name Ambience
extends Node2D
## Life of the map, purely visual and local to each player (nothing goes over the network):
## wind with travelling gusts (plants sway through shaders/sway.gdshader), leaves and dust carried
## by the wind, sparkles and foam on water (ground shader), fish jumping, splashes in fords.

const SWAY := preload("res://shaders/sway.gdshader")
## Lean in pixels per resource or decor kind (0 = does not move).
const AMP := {"arbre": 2.5, "buisson": 1.0, "fougere": 1.5, "prele": 2.0, "cycas": 1.2,
	"herbe1": 1.0, "herbe2": 1.0, "herbe_seche": 1.0, "roseaux": 1.5, "fleurs_jaunes": 1.0, "fleurs_violettes": 1.0}

static var _materials := {}
static var _wind_ready := false

var world: Node
var wind_dir := Vector2(1, 0.25).normalized()
var wind_strength := 0.4
var _target_strength := 0.4
var _change_t := 0.0
var _leaves: CPUParticles2D
var _dust: CPUParticles2D
var _fish_t := 3.0
var _step_t := 0.0
var _modulate: CanvasModulate
var _rain: CPUParticles2D
var _lights_t := 0.0
var _lights: Array[PointLight2D] = []   # [light, base energy] pairs live in metadata

const NIGHT := Color(0.2, 0.24, 0.42)
const DUSK := Color(1.0, 0.72, 0.55)
static var _light_tex: Texture2D


## Soft round light texture shared by every light.
static func light_texture() -> Texture2D:
	if _light_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.55, Color(1, 1, 1, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 128
		t.height = 128
		_light_tex = t
	return _light_tex


## A light that only shows when it is dark (energy follows the night). radius in pixels.
static func make_light(color: Color, radius: float, energy := 1.0, flicker := false) -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = light_texture()
	l.texture_scale = radius * 2.0 / 128.0
	l.color = color
	l.energy = 0.0
	l.set_meta("base", energy)
	l.set_meta("flicker", flicker)
	l.add_to_group("night_lights")
	return l


## Shared sway material for a kind, or null when it does not move.
static func sway_material(kind: String) -> ShaderMaterial:
	var a := float(AMP.get(kind, 0.0))
	if a <= 0.0 or DisplayServer.get_name() == "headless":
		return null
	_ensure_wind()
	if not _materials.has(a):
		var m := ShaderMaterial.new()
		m.shader = SWAY
		m.set_shader_parameter("amp", a)
		m.set_shader_parameter("fade", kind == "arbre")
		_materials[a] = m
	return _materials[a]


static func _ensure_wind() -> void:
	if _wind_ready:
		return
	_wind_ready = true
	if not "wind" in RenderingServer.global_shader_parameter_get_list():
		RenderingServer.global_shader_parameter_add("wind", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0.25, 0.4, 1.3))
	if not "player_pos" in RenderingServer.global_shader_parameter_get_list():
		RenderingServer.global_shader_parameter_add("player_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2(-9999, -9999))


func setup(p_world: Node) -> Ambience:
	world = p_world
	name = "Ambience"
	z_index = 5
	_ensure_wind()
	_modulate = CanvasModulate.new()
	p_world.add_child.call_deferred(_modulate)
	_rain = CPUParticles2D.new()
	_rain.amount = 500
	_rain.lifetime = 0.55
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(360, 230)
	_rain.direction = Vector2(0.15, 1)
	_rain.spread = 3.0
	_rain.gravity = Vector2.ZERO
	_rain.initial_velocity_min = 380.0
	_rain.initial_velocity_max = 460.0
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 1.0
	_rain.color = Color(0.8, 0.88, 1.0, 0.75)
	_rain.emitting = false
	var img := Image.create(1, 7, false, Image.FORMAT_RGBA8)
	for y in 7:
		img.set_pixel(0, y, Color(1, 1, 1, 0.3 + 0.1 * y))
	_rain.texture = ImageTexture.create_from_image(img)
	add_child(_rain)
	_leaves = _particles(Color(0.55, 0.5, 0.2), Color(0.35, 0.5, 0.2), 14)
	_dust = _particles(Color(0.85, 0.72, 0.55, 0.6), Color(0.75, 0.6, 0.45, 0.4), 24)
	return self


func _particles(c1: Color, c2: Color, amount: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = amount
	p.lifetime = 4.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(380, 220)
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 45.0
	p.spread = 15.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, c1)
	g.set_color(1, Color(c2, 0.0))
	p.color_ramp = g
	p.color = c1
	p.emitting = false
	add_child(p)
	return p


func _process(delta: float) -> void:
	var me: Node2D = world.local_player()
	if me == null or world.biomes == null:
		return
	# wind: strength drifts between calm and gusty, direction turns slowly
	_change_t -= delta
	if _change_t <= 0.0:
		_change_t = randf_range(6.0, 14.0)
		_target_strength = randf_range(0.15, 1.0)
		wind_dir = wind_dir.rotated(randf_range(-0.4, 0.4)).normalized()
	wind_strength = move_toward(wind_strength, _target_strength, delta * 0.15)
	RenderingServer.global_shader_parameter_set("player_pos", me.position)
	RenderingServer.global_shader_parameter_set("wind", Vector4(wind_dir.x, wind_dir.y, wind_strength, 1.3))
	# leaves in the forest, dust on the arid plain, carried by the wind around the camera
	var biome: String = world.biomes.biome_at(me.position)
	for p in [_leaves, _dust]:
		p.position = me.position - wind_dir * 120.0
		p.direction = wind_dir
		p.initial_velocity_min = 15.0 + 40.0 * wind_strength
		p.initial_velocity_max = 30.0 + 70.0 * wind_strength
	_leaves.emitting = biome == "foret_fougeres" and wind_strength > 0.3
	_dust.emitting = biome == "plaine_aride" and wind_strength > 0.45
	_tick_fish(delta, me.position)
	_tick_splashes(delta)
	_tick_sky(delta, me.position)


## Light of the hour (dark blue at night, warm at dusk and dawn, tint of the season), rain, lights.
func _tick_sky(delta: float, centre: Vector2) -> void:
	var clock: Clock = world.clock
	var d := clock.darkness()
	var tint: Array = clock.season()["tint"]
	var day := Color(tint[0], tint[1], tint[2])
	var col := day.lerp(NIGHT, d)
	if clock.phase() == "aube" or clock.phase() == "crepuscule":
		col = col * DUSK.lerp(Color.WHITE, absf(d - 0.5) * 2.0)
	if clock.raining:
		col = col * Color(0.8, 0.84, 0.9)
	_modulate.color = col
	_rain.emitting = clock.raining
	_rain.position = centre - Vector2(40, 120)
	# every player carries a lantern; lights only shine when it is dark
	_lights_t -= delta
	if _lights_t <= 0.0:
		_lights_t = 1.0
		for p in world.players_root.get_children():
			if not p.has_meta("lantern"):
				var l := make_light(Color(1.0, 0.85, 0.6), float(Clock.data()["night"]["light_radius"]), 0.7)
				p.add_child(l)
				p.set_meta("lantern", true)
	for l in get_tree().get_nodes_in_group("night_lights"):
		var light := l as PointLight2D
		var e: float = light.get_meta("base") * d
		if light.get_meta("flicker"):
			e *= 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.013 + light.position.x)
		light.energy = e
		light.visible = e > 0.01


## Now and then a fish jumps somewhere on visible water.
func _tick_fish(delta: float, centre: Vector2) -> void:
	var g: MapGen = world.biomes.gen
	if g == null:
		return
	_fish_t -= delta
	if _fish_t > 0.0:
		return
	_fish_t = randf_range(4.0, 9.0)
	for _try in 12:
		var p := centre + Vector2(randf_range(-300, 300), randf_range(-170, 170))
		var c := Vector2i(p) / MapGen.CELL
		if g.inside(c) and MapGen.is_deep(g.river[g.idx(c)]):
			splash(p, 1.4)
			return


## Players and dinos walking through a ford kick up water.
func _tick_splashes(delta: float) -> void:
	var g: MapGen = world.biomes.gen
	if g == null:
		return
	_step_t -= delta
	if _step_t > 0.0:
		return
	_step_t = 0.22
	for root in [world.players_root, world.dinos_root]:
		for n in root.get_children():
			var b := n as CharacterBody2D
			if b == null or b.velocity.length() < 10.0:
				continue
			var c := Vector2i(b.position) / MapGen.CELL
			if g.inside(c) and g.river[g.idx(c)] == 2:
				splash(b.position + Vector2(randf_range(-3, 3), 4), 0.8)


## A burst of drops and a ring on the water.
func splash(at: Vector2, size := 1.0) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(8 * size)
	p.lifetime = 0.5
	p.direction = Vector2.UP
	p.spread = 70.0
	p.initial_velocity_min = 25.0 * size
	p.initial_velocity_max = 50.0 * size
	p.gravity = Vector2(0, 160)
	p.color = Color(0.82, 0.92, 0.98, 0.9)
	p.position = at
	add_child(p)
	p.emitting = true
	var ring := _Ring.new()
	ring.position = at
	ring.size = size
	add_child(ring)
	get_tree().create_timer(0.9).timeout.connect(func():
		if is_instance_valid(p):
			p.queue_free())


class _Ring:
	extends Node2D
	var size := 1.0
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if t > 0.7:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var r := (2.0 + t * 14.0) * size
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(0.85, 0.95, 1.0, 0.8 * (1.0 - t / 0.7)), 1.0)
