extends Control
## Godot as an app/tool framework: Control nodes, containers, custom drawing,
## and saving data to disk (user://).

const SAVE_PATH := "user://todos.json"


## A simple paint canvas: custom input handling + custom drawing.
class PaintCanvas extends Control:
	var strokes: Array = []   # {points: PackedVector2Array, color, width}
	var brush_color := Color("2d3436")
	var brush_size := 8.0
	var drawing := false

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			drawing = event.pressed
			if drawing:
				strokes.append({"points": PackedVector2Array([event.position]),
						"color": brush_color, "width": brush_size})
				queue_redraw()
		elif event is InputEventMouseMotion and drawing:
			var s: Dictionary = strokes.back()
			var pts: PackedVector2Array = s.points
			pts.append(event.position)
			s.points = pts
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("fdfdf8"))
		for s in strokes:
			var pts: PackedVector2Array = s.points
			var w: float = s.width
			var c: Color = s.color
			if pts.size() > 1:
				draw_polyline(pts, c, w, true)
			for p in pts:
				draw_circle(p, w * 0.5, c)

	func undo() -> void:
		if not strokes.is_empty():
			strokes.pop_back()
			queue_redraw()

	func clear() -> void:
		strokes.clear()
		queue_redraw()


var todos: Array = []   # {text, done}
var todo_list: ItemList
var todo_input: LineEdit
var status: Label
var progress: ProgressBar
var animate_progress := false
var sample: Label


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("20242f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var header := Label.new()
	header.text = "UI / Tool App   (Esc: menu)"
	header.add_theme_font_size_override("font_size", 28)
	root.add_child(header)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	tabs.add_child(_build_paint_tab())
	tabs.add_child(_build_todo_tab())
	tabs.add_child(_build_widgets_tab())

	_load_todos()


# ---------------------------------------------------------------- Paint tab

func _build_paint_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "Paint"
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	tab.add_child(bar)

	var canvas := PaintCanvas.new()
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var picker := ColorPickerButton.new()
	picker.color = canvas.brush_color
	picker.custom_minimum_size = Vector2(60, 32)
	picker.color_changed.connect(func(c: Color) -> void: canvas.brush_color = c)
	bar.add_child(_label("Color"))
	bar.add_child(picker)

	for hex in ["2d3436", "e74c3c", "f39c12", "27ae60", "2980b9", "8e44ad"]:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(32, 32)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(hex)
		style.set_corner_radius_all(16)
		sw.add_theme_stylebox_override("normal", style)
		sw.add_theme_stylebox_override("hover", style)
		sw.add_theme_stylebox_override("pressed", style)
		var col := Color(hex)
		var pick := func() -> void:
			canvas.brush_color = col
			picker.color = col
		sw.pressed.connect(pick)
		bar.add_child(sw)

	bar.add_child(VSeparator.new())
	bar.add_child(_label("Size"))
	var size_slider := HSlider.new()
	size_slider.min_value = 1
	size_slider.max_value = 48
	size_slider.value = canvas.brush_size
	size_slider.custom_minimum_size = Vector2(180, 32)
	size_slider.value_changed.connect(func(v: float) -> void: canvas.brush_size = v)
	bar.add_child(size_slider)

	bar.add_child(VSeparator.new())
	var undo := Button.new()
	undo.text = "Undo"
	undo.pressed.connect(canvas.undo)
	bar.add_child(undo)
	var clear := Button.new()
	clear.text = "Clear"
	clear.pressed.connect(canvas.clear)
	bar.add_child(clear)

	tab.add_child(canvas)
	return tab


# ---------------------------------------------------------------- Todo tab

func _build_todo_tab() -> Control:
	var tab := VBoxContainer.new()
	tab.name = "Todo"
	tab.add_theme_constant_override("separation", 8)

	var row := HBoxContainer.new()
	tab.add_child(row)
	todo_input = LineEdit.new()
	todo_input.placeholder_text = "What needs to be done?  (Enter to add)"
	todo_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	todo_input.text_submitted.connect(func(_t: String) -> void: _add_todo())
	row.add_child(todo_input)
	var add := Button.new()
	add.text = "Add"
	add.pressed.connect(_add_todo)
	row.add_child(add)

	todo_list = ItemList.new()
	todo_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo_list.add_theme_font_size_override("font_size", 20)
	todo_list.item_activated.connect(_toggle_todo)
	tab.add_child(todo_list)

	var bottom := HBoxContainer.new()
	tab.add_child(bottom)
	var toggle := Button.new()
	toggle.text = "Toggle done"
	toggle.pressed.connect(_toggle_selected)
	bottom.add_child(toggle)
	var del := Button.new()
	del.text = "Delete"
	del.pressed.connect(_delete_selected)
	bottom.add_child(del)
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.modulate = Color(1, 1, 1, 0.6)
	bottom.add_child(status)
	return tab


func _add_todo() -> void:
	var text := todo_input.text.strip_edges()
	if text.is_empty():
		return
	todos.append({"text": text, "done": false})
	todo_input.clear()
	_refresh_todos()
	_save_todos()


func _toggle_todo(index: int) -> void:
	if index < 0 or index >= todos.size():
		return
	todos[index].done = not todos[index].done
	_refresh_todos()
	_save_todos()


func _toggle_selected() -> void:
	for i in todo_list.get_selected_items():
		_toggle_todo(i)


func _delete_selected() -> void:
	var sel := todo_list.get_selected_items()
	var idx := Array(sel)
	idx.sort()
	idx.reverse()
	for i in idx:
		todos.remove_at(i)
	_refresh_todos()
	_save_todos()


func _refresh_todos() -> void:
	todo_list.clear()
	for t in todos:
		var i := todo_list.add_item(("[x]  " if t.done else "[  ]  ") + str(t.text))
		if t.done:
			todo_list.set_item_custom_fg_color(i, Color(1, 1, 1, 0.4))
	var done := todos.filter(func(t): return t.done).size()
	status.text = "%d / %d done    saved to %s" % [done, todos.size(), ProjectSettings.globalize_path(SAVE_PATH)]


func _save_todos() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(todos, "  "))


func _load_todos() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if data is Array:
			todos = data
	if todos.is_empty():
		todos = [
			{"text": "Try the paint tab", "done": false},
			{"text": "Double-click an item to toggle it", "done": false},
			{"text": "Restart the app: this list is saved", "done": false},
		]
	_refresh_todos()


# ---------------------------------------------------------------- Widgets tab

func _build_widgets_tab() -> Control:
	var tab := HBoxContainer.new()
	tab.name = "Widgets"
	tab.add_theme_constant_override("separation", 24)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	tab.add_child(left)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 12)
	left.add_child(grid)

	progress = ProgressBar.new()
	progress.custom_minimum_size = Vector2(300, 24)
	progress.value = 40
	var slider := HSlider.new()
	slider.value = 40
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(v: float) -> void: progress.value = v)
	grid.add_child(_label("HSlider"))
	grid.add_child(slider)
	grid.add_child(_label("ProgressBar"))
	grid.add_child(progress)

	var anim := CheckButton.new()
	anim.text = "Animate progress"
	anim.toggled.connect(func(on: bool) -> void: animate_progress = on)
	grid.add_child(_label("CheckButton"))
	grid.add_child(anim)

	sample = Label.new()
	sample.text = "Hello, Godot!"
	sample.add_theme_font_size_override("font_size", 32)

	var spin := SpinBox.new()
	spin.min_value = 10
	spin.max_value = 96
	spin.value = 32
	spin.value_changed.connect(func(v: float) -> void: sample.add_theme_font_size_override("font_size", int(v)))
	grid.add_child(_label("SpinBox (font size)"))
	grid.add_child(spin)

	var opt := OptionButton.new()
	for t in ["Hello, Godot!", "Made with GDScript", "Nodes all the way down", "1 + 1 = %d" % (1 + 1)]:
		opt.add_item(t)
	opt.item_selected.connect(func(i: int) -> void: sample.text = opt.get_item_text(i))
	grid.add_child(_label("OptionButton"))
	grid.add_child(opt)

	left.add_child(HSeparator.new())
	left.add_child(sample)
	left.add_child(HSeparator.new())

	var tree := Tree.new()
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.hide_root = true
	var root := tree.create_item()
	for branch in ["Node2D", "Node3D", "Control"]:
		var item := tree.create_item(root)
		item.set_text(0, branch)
		for leaf in _example_children(branch):
			tree.create_item(item).set_text(0, leaf)
	left.add_child(_label("Tree (some Godot node types)"))
	left.add_child(tree)

	var right := VBoxContainer.new()
	tab.add_child(right)
	right.add_child(_label("ColorPicker (tints the sample text)"))
	var cp := ColorPicker.new()
	cp.color = Color.WHITE
	cp.color_changed.connect(func(c: Color) -> void: sample.add_theme_color_override("font_color", c))
	right.add_child(cp)
	return tab


func _example_children(branch: String) -> Array:
	match branch:
		"Node2D":
			return ["Sprite2D", "CharacterBody2D", "TileMapLayer", "GPUParticles2D", "Camera2D"]
		"Node3D":
			return ["MeshInstance3D", "RigidBody3D", "DirectionalLight3D", "Camera3D", "GPUParticles3D"]
		_:
			return ["Button", "Label", "LineEdit", "ItemList", "TabContainer"]


func _process(delta: float) -> void:
	if animate_progress and progress:
		progress.value = fmod(progress.value + delta * 30.0, 100.0)


func _label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l
