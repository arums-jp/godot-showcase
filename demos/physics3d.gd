extends Node3D
## 3D physics playground: sky, shadows, glow, PBR materials, a custom
## spatial shader on the floor, and lots of rigid bodies.

const MAX_BODIES := 400

const FLOOR_SHADER := """
shader_type spatial;
uniform vec3 base_color : source_color = vec3(0.26, 0.30, 0.36);

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 cell = floor(wp.xz / 2.0);
	float checker = mod(cell.x + cell.y, 2.0);
	vec2 f = abs(fract(wp.xz / 2.0) - 0.5);
	float line = step(0.485, max(f.x, f.y));
	ALBEDO = base_color * (0.8 + 0.2 * checker) + vec3(0.35, 0.6, 0.9) * line * 0.5;
	ROUGHNESS = 0.8;
}
"""

var cam: Camera3D
var yaw := 0.7
var pitch := -0.42
var dist := 24.0
var dragging := false
var auto_orbit := true
var bodies: Array = []
var spawn_cd := 0.0
var torus: MeshInstance3D
var info: Label


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_decor()
	_build_ui()
	cam = Camera3D.new()
	cam.fov = 55.0
	add_child(cam)
	cam.make_current()
	for i in 40:
		_spawn_body(Vector3(randf_range(-4, 4), 6.0 + i * 0.6, randf_range(-4, 4)))


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("2a5d9f")
	sky_mat.sky_horizon_color = Color("e8a87c")
	sky_mat.ground_horizon_color = Color("e8a87c")
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-50, -35, 0)
	add_child(sun)


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.position = Vector3(0, -0.5, 0)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(32, 1, 32)
	cs.shape = box
	ground.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	var sh := Shader.new()
	sh.code = FLOOR_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	bm.material = sm
	mi.mesh = bm
	ground.add_child(mi)
	add_child(ground)

	# A ramp so things roll around.
	var ramp := StaticBody3D.new()
	ramp.position = Vector3(7, 1.2, 2)
	ramp.rotation_degrees = Vector3(0, 0, 18)
	var rcs := CollisionShape3D.new()
	var rbox := BoxShape3D.new()
	rbox.size = Vector3(9, 0.4, 5)
	rcs.shape = rbox
	ramp.add_child(rcs)
	var rmi := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = rbox.size
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color("c8d6e5")
	rmat.metallic = 0.3
	rmat.roughness = 0.4
	rbm.material = rmat
	rmi.mesh = rbm
	ramp.add_child(rmi)
	add_child(ramp)


func _build_decor() -> void:
	torus = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.6
	tm.outer_radius = 2.4
	tm.rings = 48
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("d4af37")
	gold.metallic = 1.0
	gold.roughness = 0.15
	tm.material = gold
	torus.mesh = tm
	torus.position = Vector3(0, 7, -11)
	add_child(torus)

	# Ring of glowing pillars (emission + glow post-process).
	for i in 10:
		var a := TAU * i / 10.0
		var col := Color.from_hsv(i / 10.0, 0.8, 1.0)
		var pillar := StaticBody3D.new()
		pillar.position = Vector3(cos(a) * 13.5, 1.5, sin(a) * 13.5)
		var cs := CollisionShape3D.new()
		var shp := CylinderShape3D.new()
		shp.radius = 0.5
		shp.height = 3.0
		cs.shape = shp
		pillar.add_child(cs)
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.5
		cm.bottom_radius = 0.5
		cm.height = 3.0
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 3.0
		cm.material = m
		mi.mesh = cm
		pillar.add_child(mi)
		add_child(pillar)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info = Label.new()
	info.position = Vector2(20, 14)
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 5)
	layer.add_child(info)
	var help := Label.new()
	help.text = "Space (hold): drop objects    B: drop a big batch    E: explosion    C: clear\nMouse drag: orbit camera    Wheel: zoom    Esc: menu"
	help.position = Vector2(20, 660)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 4)
	layer.add_child(help)


func _spawn_body(pos: Vector3) -> void:
	var rb := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var mi := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(randf(), 0.65, 0.95)
	mat.metallic = randf() * 0.7
	mat.roughness = randf_range(0.1, 0.8)
	var kind := randi() % 3
	if kind == 0:
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		var ss := SphereShape3D.new()
		ss.radius = 0.5
		mi.mesh = sm
		cs.shape = ss
	elif kind == 1:
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		var bs := BoxShape3D.new()
		bs.size = Vector3.ONE
		mi.mesh = bm
		cs.shape = bs
	else:
		var cm := CapsuleMesh.new()
		cm.radius = 0.35
		cm.height = 1.4
		var cps := CapsuleShape3D.new()
		cps.radius = 0.35
		cps.height = 1.4
		mi.mesh = cm
		cs.shape = cps
	mi.material_override = mat
	rb.add_child(cs)
	rb.add_child(mi)
	rb.position = pos
	rb.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	add_child(rb)
	bodies.append(rb)
	if bodies.size() > MAX_BODIES:
		var oldest: RigidBody3D = bodies.pop_front()
		oldest.queue_free()


func _explode() -> void:
	for b in bodies:
		var rb: RigidBody3D = b
		var d := rb.global_position - Vector3(0, -1, 0)
		var strength := 30.0 / maxf(1.0, d.length() * 0.4)
		rb.sleeping = false
		rb.apply_central_impulse((d.normalized() + Vector3.UP * 0.8) * strength)


func _process(delta: float) -> void:
	if auto_orbit and not dragging:
		yaw += delta * 0.12
	var target := Vector3(0, 1.5, 0)
	cam.position = target + Vector3(0, 0, dist).rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	cam.look_at(target)

	torus.rotate_y(delta * 0.8)
	torus.rotate_object_local(Vector3.RIGHT, delta * 0.5)

	spawn_cd -= delta
	if Input.is_physical_key_pressed(KEY_SPACE) and spawn_cd <= 0.0:
		spawn_cd = 0.05
		_spawn_body(Vector3(randf_range(-3, 3), 14.0, randf_range(-3, 3)))

	for i in range(bodies.size() - 1, -1, -1):
		var b: RigidBody3D = bodies[i]
		if b.global_position.y < -30.0:
			b.queue_free()
			bodies.remove_at(i)

	info.text = "Bodies: %d    FPS: %d    Renderer: %s" % [
		bodies.size(), Engine.get_frames_per_second(),
		RenderingServer.get_current_rendering_method()]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging = mb.pressed
			auto_orbit = false
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist = maxf(6.0, dist - 1.5)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist = minf(60.0, dist + 1.5)
	elif event is InputEventMouseMotion and dragging:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * 0.008
		pitch = clampf(pitch - mm.relative.y * 0.008, -1.45, -0.05)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_E:
			_explode()
		elif k.keycode == KEY_B:
			for i in 80:
				_spawn_body(Vector3(randf_range(-2.5, 2.5), 10.0 + i * 0.4, randf_range(-2.5, 2.5)))
		elif k.keycode == KEY_C:
			for b in bodies:
				(b as Node).queue_free()
			bodies.clear()
