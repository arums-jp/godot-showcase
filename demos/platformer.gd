extends Node2D
## 2D platformer demo. Everything is built from primitive shapes in code.

const SPEED := 340.0
const ACCEL := 2600.0
const JUMP_VELOCITY := -640.0
const GRAVITY := 1600.0
const SPAWN := Vector2(80, 540)

var player: CharacterBody2D
var player_vis: Node2D
var player_face: Node2D
var squash_tween: Tween
var jumps_left := 2
var coyote := 0.0
var was_on_floor := false
var coins := 0
var coins_total := 0
var cleared := false
var hud: Label
var banner: Label


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("8fd3ff"))
	_build_background()
	_build_level()
	_build_player()
	_build_hud()
	_update_hud()


# ---------------------------------------------------------------- building

func _build_background() -> void:
	var sky := Parallax2D.new()
	sky.scroll_scale = Vector2(0.1, 1.0)
	sky.repeat_size = Vector2(1600, 0)
	sky.repeat_times = 3
	sky.autoscroll = Vector2(-20, 0)
	add_child(sky)
	for i in 6:
		var cloud := Node2D.new()
		cloud.position = Vector2(140 + i * 260, 80 + (i % 3) * 50)
		for c in [Vector3(0, 0, 34), Vector3(36, 8, 28), Vector3(-34, 10, 24), Vector3(10, -18, 26)]:
			var puff := Polygon2D.new()
			puff.polygon = _circle(c.z)
			puff.position = Vector2(c.x, c.y)
			puff.color = Color(1, 1, 1, 0.9)
			cloud.add_child(puff)
		sky.add_child(cloud)

	var far := Parallax2D.new()
	far.scroll_scale = Vector2(0.2, 1.0)
	far.repeat_size = Vector2(1600, 0)
	far.repeat_times = 3
	add_child(far)
	far.add_child(_hills(1600.0, 470.0, 140.0, 3, Color("a3c9e2")))

	var near := Parallax2D.new()
	near.scroll_scale = Vector2(0.5, 1.0)
	near.repeat_size = Vector2(1600, 0)
	near.repeat_times = 3
	add_child(near)
	near.add_child(_hills(1600.0, 560.0, 90.0, 5, Color("7fb77e")))


func _build_level() -> void:
	var ground_col := Color("5b8c3a")
	var plat_col := Color("8b5a2b")
	for r in [Rect2(-300, 600, 1700, 160), Rect2(1550, 600, 600, 160), Rect2(2700, 600, 1300, 160)]:
		_add_block(r, ground_col)
	_add_block(Rect2(-360, -400, 60, 1160), plat_col)
	for r in [Rect2(380, 480, 180, 24), Rect2(660, 390, 180, 24), Rect2(940, 300, 180, 24),
			Rect2(1200, 210, 160, 24), Rect2(1700, 470, 160, 24), Rect2(1900, 380, 160, 24),
			Rect2(3000, 480, 200, 24), Rect2(3300, 380, 200, 24)]:
		_add_block(r, plat_col)

	# Moving platform across the gap (x 2150 .. 2700).
	var mover := AnimatableBody2D.new()
	mover.position = Vector2(2250, 520)
	_dress_body(mover, Vector2(180, 24), Color("c0392b"))
	add_child(mover)
	var tw := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_property(mover, "position:x", 2600.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(mover, "position:x", 2250.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	for p in [Vector2(200, 560), Vector2(260, 560), Vector2(320, 560),
			Vector2(470, 440), Vector2(750, 350), Vector2(1030, 260), Vector2(1280, 170),
			Vector2(1780, 430), Vector2(1980, 340), Vector2(2425, 440),
			Vector2(3100, 440), Vector2(3400, 340)]:
		_add_coin(p)

	# Goal flag.
	var goal := Area2D.new()
	goal.position = Vector2(3800, 560)
	var gcs := CollisionShape2D.new()
	var grect := RectangleShape2D.new()
	grect.size = Vector2(40, 80)
	gcs.shape = grect
	goal.add_child(gcs)
	var pole := ColorRect.new()
	pole.color = Color("eeeeee")
	pole.size = Vector2(6, 180)
	pole.position = Vector2(-3, -140)
	goal.add_child(pole)
	var flag := Polygon2D.new()
	flag.polygon = PackedVector2Array([Vector2(3, -140), Vector2(70, -118), Vector2(3, -96)])
	flag.color = Color("ff3e6c")
	goal.add_child(flag)
	add_child(goal)
	goal.body_entered.connect(_on_goal_body_entered)


func _build_player() -> void:
	player = CharacterBody2D.new()
	player.position = SPAWN
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(30, 44)
	cs.shape = rs
	player.add_child(cs)

	# player_vis has its origin at the feet so squash/stretch looks right.
	player_vis = Node2D.new()
	player_vis.position = Vector2(0, 22)
	player.add_child(player_vis)
	player_face = Node2D.new()
	player_vis.add_child(player_face)
	var body := ColorRect.new()
	body.color = Color("ff6b6b")
	body.size = Vector2(30, 44)
	body.position = Vector2(-15, -44)
	player_face.add_child(body)
	for ex in [0.0, 8.0]:
		var eye := ColorRect.new()
		eye.color = Color.WHITE
		eye.size = Vector2(6, 9)
		eye.position = Vector2(ex, -36)
		player_face.add_child(eye)
		var pupil := ColorRect.new()
		pupil.color = Color("222222")
		pupil.size = Vector2(3, 5)
		pupil.position = Vector2(ex + 3, -33)
		player_face.add_child(pupil)

	var cam := Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	cam.limit_left = -300
	cam.limit_right = 4000
	cam.limit_bottom = 720
	player.add_child(cam)
	add_child(player)
	cam.make_current()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(20, 14)
	hud.add_theme_font_size_override("font_size", 26)
	hud.add_theme_color_override("font_color", Color.WHITE)
	hud.add_theme_color_override("font_outline_color", Color("1d2330"))
	hud.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud)

	var help := Label.new()
	help.text = "Move: A/D or Arrows    Jump: Space (double jump)    R: restart    Esc: menu"
	help.position = Vector2(20, 684)
	help.add_theme_color_override("font_color", Color.WHITE)
	help.add_theme_color_override("font_outline_color", Color("1d2330"))
	help.add_theme_constant_override("outline_size", 4)
	layer.add_child(help)

	banner = Label.new()
	banner.position = Vector2(0, 260)
	banner.size = Vector2(1280, 120)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size", 56)
	banner.add_theme_color_override("font_color", Color("fff3b0"))
	banner.add_theme_color_override("font_outline_color", Color("1d2330"))
	banner.add_theme_constant_override("outline_size", 10)
	banner.visible = false
	layer.add_child(banner)


# ---------------------------------------------------------------- helpers

func _dress_body(body: CollisionObject2D, size: Vector2, col: Color) -> void:
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = size
	cs.shape = rect
	body.add_child(cs)
	var vis := ColorRect.new()
	vis.color = col
	vis.size = size
	vis.position = -size / 2
	body.add_child(vis)
	var top := ColorRect.new()
	top.color = col.lightened(0.25)
	top.size = Vector2(size.x, 6)
	top.position = -size / 2
	body.add_child(top)


func _add_block(r: Rect2, col: Color) -> void:
	var body := StaticBody2D.new()
	body.position = r.get_center()
	_dress_body(body, r.size, col)
	add_child(body)


func _add_coin(p: Vector2) -> void:
	var coin := Area2D.new()
	coin.position = p
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 14.0
	cs.shape = shape
	coin.add_child(cs)
	var vis := Polygon2D.new()
	vis.polygon = _circle(12.0)
	vis.color = Color("ffd23f")
	coin.add_child(vis)
	var shine := Polygon2D.new()
	shine.polygon = _circle(4.0)
	shine.position = Vector2(-4, -4)
	shine.color = Color("fff8d0")
	vis.add_child(shine)
	add_child(coin)
	coins_total += 1
	coin.body_entered.connect(_on_coin_body_entered.bind(coin))
	# Fake "spinning" by flipping the x scale back and forth.
	var tw := vis.create_tween().set_loops()
	tw.tween_property(vis, "scale:x", 0.1, 0.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(vis, "scale:x", 1.0, 0.5).set_trans(Tween.TRANS_SINE)


func _circle(r: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _hills(width: float, base_y: float, amp: float, waves: int, col: Color) -> Polygon2D:
	var pts := PackedVector2Array()
	var steps := 64
	for i in steps + 1:
		var x := width * i / steps
		var y := base_y - amp * (0.5 + 0.5 * sin(TAU * waves * i / steps))
		pts.append(Vector2(x, y))
	pts.append(Vector2(width, 900))
	pts.append(Vector2(0, 900))
	var poly := Polygon2D.new()
	poly.polygon = pts
	poly.color = col
	return poly


func _popup_text(text: String, at: Vector2) -> void:
	var l := Label.new()
	l.text = text
	l.position = at + Vector2(-20, -30)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("333333"))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 50.0, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(l.queue_free)


func _squash(s: Vector2) -> void:
	if squash_tween:
		squash_tween.kill()
	player_vis.scale = s
	squash_tween = player_vis.create_tween()
	squash_tween.tween_property(player_vis, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _update_hud() -> void:
	hud.text = "Coins  %d / %d" % [coins, coins_total]


# ---------------------------------------------------------------- gameplay

func _physics_process(delta: float) -> void:
	if cleared:
		return
	var v := player.velocity
	if player.is_on_floor():
		jumps_left = 2
		coyote = 0.1
	else:
		coyote -= delta
		if coyote <= 0.0 and jumps_left == 2:
			jumps_left = 1  # walked off a ledge: only the air jump remains

	v.y = minf(v.y + GRAVITY * delta, 1200.0)
	var dir := Input.get_axis("move_left", "move_right")
	v.x = move_toward(v.x, dir * SPEED, ACCEL * delta)
	if dir != 0.0:
		player_face.scale.x = signf(dir)

	if Input.is_action_just_pressed("jump") and jumps_left > 0:
		v.y = JUMP_VELOCITY
		jumps_left -= 1
		coyote = 0.0
		_squash(Vector2(0.7, 1.3))
	elif Input.is_action_just_released("jump") and v.y < 0.0:
		v.y *= 0.5  # short hop when the button is released early

	player.velocity = v
	player.move_and_slide()

	var on_floor := player.is_on_floor()
	if on_floor and not was_on_floor:
		_squash(Vector2(1.3, 0.75))
	was_on_floor = on_floor

	if player.position.y > 900.0:
		player.position = SPAWN
		player.velocity = Vector2.ZERO
		_popup_text("Oops!", SPAWN + Vector2(0, -40))


func _on_coin_body_entered(body: Node2D, coin: Area2D) -> void:
	if body != player or coin.is_queued_for_deletion():
		return
	coins += 1
	_update_hud()
	_popup_text("+1", coin.position)
	coin.queue_free()
	if coins == coins_total:
		_popup_text("All coins!", player.position + Vector2(0, -60))


func _on_goal_body_entered(body: Node2D) -> void:
	if body != player or cleared:
		return
	cleared = true
	banner.text = "STAGE CLEAR!\nCoins %d / %d   -   press R to play again" % [coins, coins_total]
	banner.visible = true
	_squash(Vector2(0.6, 1.4))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_tree().reload_current_scene()
