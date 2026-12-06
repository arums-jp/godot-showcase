extends Node2D
## GPU particles + canvas_item shaders: plasma background, wavy rainbow title,
## mouse trail, ambient snow, and fireworks.

const BG_SHADER := """
shader_type canvas_item;

void fragment() {
	vec2 uv = UV * vec2(16.0 / 9.0, 1.0) * 3.0;
	float t = TIME * 0.35;
	float v = sin(uv.x * 2.0 + t);
	v += sin(uv.y * 3.0 - t * 1.3);
	v += sin((uv.x + uv.y) * 1.7 + t * 0.7);
	v += sin(length(uv - vec2(2.6, 1.5)) * 4.0 - t * 2.0);
	vec3 col = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + v * 1.1 + t);
	COLOR = vec4(col * 0.28, 1.0);
}
"""

const WAVE_SHADER := """
shader_type canvas_item;

void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.025 + TIME * 3.0) * 10.0;
}

void fragment() {
	vec3 rainbow = 0.6 + 0.4 * cos(vec3(0.0, 2.1, 4.2) + FRAGCOORD.x * 0.01 - TIME * 2.0);
	COLOR = vec4(rainbow, COLOR.a);
}
"""

var dot: Texture2D
var add_mat: CanvasItemMaterial
var trail: GPUParticles2D
var auto_timer := 0.5


func _ready() -> void:
	dot = _make_dot()
	add_mat = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Background (behind everything).
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.material = _shader_mat(BG_SHADER)
	bg_layer.add_child(bg)

	_build_snow()
	_build_trail()
	_build_ui()


func _build_snow() -> void:
	var snow := GPUParticles2D.new()
	snow.amount = 220
	snow.lifetime = 9.0
	snow.preprocess = 9.0
	snow.texture = dot
	snow.material = add_mat
	snow.position = Vector2(640, -20)
	snow.visibility_rect = Rect2(-800, -100, 1600, 1000)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(700, 4, 1)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 40.0
	pm.initial_velocity_max = 90.0
	pm.gravity = Vector3(0, 8, 0)
	pm.scale_min = 0.08
	pm.scale_max = 0.25
	pm.color = Color(0.8, 0.9, 1.0, 0.5)
	snow.process_material = pm
	add_child(snow)


func _build_trail() -> void:
	trail = GPUParticles2D.new()
	trail.amount = 400
	trail.lifetime = 1.4
	trail.texture = dot
	trail.material = add_mat
	trail.local_coords = false
	trail.visibility_rect = Rect2(-3000, -3000, 6000, 6000)
	var pm := ParticleProcessMaterial.new()
	pm.spread = 180.0
	pm.initial_velocity_min = 10.0
	pm.initial_velocity_max = 70.0
	pm.gravity = Vector3(0, -40, 0)
	pm.scale_min = 0.25
	pm.scale_max = 0.55
	pm.color_ramp = _ramp([Color(0.4, 1, 1, 1), Color(1, 0.3, 0.9, 0.8), Color(0.3, 0.2, 1, 0)])
	trail.process_material = pm
	add_child(trail)


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)
	var title := Label.new()
	title.text = "Particles & Shaders"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 60)
	title.size = Vector2(1280, 100)
	title.add_theme_font_size_override("font_size", 72)
	title.material = _shader_mat(WAVE_SHADER)
	ui.add_child(title)
	var help := Label.new()
	help.text = "Move the mouse: trail    Click: firework    Space: firework show    Esc: menu"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.position = Vector2(0, 680)
	help.size = Vector2(1280, 30)
	help.modulate = Color(1, 1, 1, 0.7)
	ui.add_child(help)


func _burst(pos: Vector2) -> void:
	var p := GPUParticles2D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 160
	p.lifetime = 1.8
	p.texture = dot
	p.material = add_mat
	p.position = pos
	p.visibility_rect = Rect2(-600, -600, 1200, 1200)
	var pm := ParticleProcessMaterial.new()
	pm.spread = 180.0
	pm.initial_velocity_min = 120.0
	pm.initial_velocity_max = 420.0
	pm.gravity = Vector3(0, 220, 0)
	pm.damping_min = 90.0
	pm.damping_max = 140.0
	pm.scale_min = 0.15
	pm.scale_max = 0.35
	var hue := randf()
	pm.color_ramp = _ramp([
		Color.WHITE,
		Color.from_hsv(hue, 0.7, 1.0),
		Color.from_hsv(fmod(hue + 0.12, 1.0), 0.9, 1.0, 0.0)])
	p.process_material = pm
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _process(delta: float) -> void:
	trail.position = get_global_mouse_position()
	auto_timer -= delta
	if auto_timer <= 0.0:
		auto_timer = randf_range(0.6, 1.4)
		_burst(Vector2(randf_range(150, 1130), randf_range(180, 450)))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_burst(get_global_mouse_position())
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		for i in 8:
			_burst(Vector2(randf_range(120, 1160), randf_range(140, 520)))


# ---------------------------------------------------------------- helpers

func _shader_mat(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _make_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 64
	t.height = 64
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	return t


func _ramp(colors: Array) -> GradientTexture1D:
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / (colors.size() - 1))
		cols.append(colors[i])
	var g := Gradient.new()
	g.offsets = offsets
	g.colors = cols
	var t := GradientTexture1D.new()
	t.gradient = g
	return t
