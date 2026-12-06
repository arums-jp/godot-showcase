extends Control
## Demo picker menu.

const DEMOS := [
	{"title": "2D Platformer", "desc": "CharacterBody2D, camera follow, parallax, coins, moving platform", "scene": "res://demos/platformer.tscn"},
	{"title": "3D Physics Playground", "desc": "PBR materials, shadows, sky, glow, custom shader, rigid bodies", "scene": "res://demos/physics3d.tscn"},
	{"title": "Particles & Shaders", "desc": "GPU particles, fireworks, animated background and text shaders", "scene": "res://demos/particles.tscn"},
	{"title": "Top-down Shooter", "desc": "Custom _draw() rendering, arcade game loop, screen shake", "scene": "res://demos/shooter.tscn"},
	{"title": "UI / Tool App", "desc": "Paint canvas, todo list saved to disk, widgets gallery", "scene": "res://demos/ui_app.tscn"},
]


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1b2030")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "Godot Showcase"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Godot %s   |   Esc: back to this menu   |   F11: fullscreen" % Engine.get_version_info().string
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.6)
	box.add_child(sub)

	box.add_child(HSeparator.new())

	var first: Button = null
	for d in DEMOS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var b := Button.new()
		b.text = d.title
		b.custom_minimum_size = Vector2(280, 52)
		b.add_theme_font_size_override("font_size", 20)
		var path: String = d.scene
		b.pressed.connect(func() -> void: get_tree().change_scene_to_file(path))
		row.add_child(b)
		var desc := Label.new()
		desc.text = d.desc
		desc.custom_minimum_size = Vector2(560, 0)
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.modulate = Color(1, 1, 1, 0.75)
		row.add_child(desc)
		box.add_child(row)
		if first == null:
			first = b

	box.add_child(HSeparator.new())
	var quit := Button.new()
	quit.text = "Quit"
	quit.custom_minimum_size = Vector2(280, 40)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

	first.call_deferred("grab_focus")
