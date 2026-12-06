extends Node2D
## Top-down arena shooter. No physics nodes, no sprites: plain data arrays,
## circle collision, and immediate-mode drawing in _draw().

const ARENA := Vector2(1280, 720)
const PLAYER_SPEED := 360.0
const BULLET_SPEED := 900.0
const FIRE_INTERVAL := 0.09

var player := ARENA / 2
var aim := Vector2.RIGHT
var bullets: Array = []    # {pos, vel, life}
var enemies: Array = []    # {pos, r, speed, hp, max_hp, col, flash, scored}
var sparks: Array = []     # {pos, vel, life, max_life, col}
var stars := PackedVector2Array()
var score := 0
var best := 0
var lives := 3
var elapsed := 0.0
var spawn_timer := 1.0
var fire_timer := 0.0
var invuln := 0.0
var shake := 0.0
var over := false
var over_time := 0.0
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	for i in 140:
		stars.append(Vector2(randf() * ARENA.x, randf() * ARENA.y))


func _reset() -> void:
	player = ARENA / 2
	bullets.clear()
	enemies.clear()
	sparks.clear()
	score = 0
	lives = 3
	elapsed = 0.0
	spawn_timer = 1.0
	invuln = 1.0
	over = false


func _process(delta: float) -> void:
	shake = maxf(0.0, shake - 40.0 * delta)
	_update_sparks(delta)
	if over:
		over_time += delta
		queue_redraw()
		return

	elapsed += delta
	invuln = maxf(0.0, invuln - delta)

	# Player movement and aiming.
	var move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	player += move * PLAYER_SPEED * delta
	player = player.clamp(Vector2(16, 16), ARENA - Vector2(16, 16))
	var to_mouse := get_local_mouse_position() - player
	if to_mouse.length() > 1.0:
		aim = to_mouse.normalized()

	# Shooting.
	fire_timer -= delta
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and fire_timer <= 0.0:
		fire_timer = FIRE_INTERVAL
		var dir := aim.rotated(randf_range(-0.05, 0.05))
		bullets.append({"pos": player + aim * 20.0, "vel": dir * BULLET_SPEED, "life": 1.2})

	for b in bullets:
		b.pos += b.vel * delta
		b.life -= delta

	# Enemy spawning gets faster over time.
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = maxf(0.18, 0.9 - elapsed * 0.012)
		_spawn_enemy()

	# Enemies chase the player; check bullet hits and player hits.
	for e in enemies:
		var to_player: Vector2 = player - e.pos
		e.pos += to_player.normalized() * e.speed * delta
		e.flash = maxf(0.0, e.flash - delta)
		for b in bullets:
			if b.life > 0.0 and (b.pos as Vector2).distance_to(e.pos) < e.r + 4.0:
				b.life = 0.0
				e.hp -= 1
				e.flash = 0.06
				e.pos += (b.vel as Vector2).normalized() * 6.0
				if e.hp <= 0:
					break
		if e.hp > 0 and invuln <= 0.0 and player.distance_to(e.pos) < e.r + 12.0:
			e.hp = 0
			e.scored = false
			lives -= 1
			invuln = 1.5
			shake = 16.0
			_explode(player, Color("7df9ff"), 40)
			if lives <= 0:
				over = true
				over_time = 0.0
				best = maxi(best, score)

	for e in enemies:
		if e.hp <= 0:
			if e.scored:
				score += 10 * e.max_hp
			_explode(e.pos, e.col, 12 + 6 * e.max_hp)
			shake = maxf(shake, 3.0 + e.max_hp)

	enemies = enemies.filter(func(e): return e.hp > 0)
	var bounds := Rect2(Vector2(-20, -20), ARENA + Vector2(40, 40))
	bullets = bullets.filter(func(b): return b.life > 0.0 and bounds.has_point(b.pos))
	queue_redraw()


func _spawn_enemy() -> void:
	var p := Vector2.ZERO
	match randi() % 4:
		0:
			p = Vector2(randf() * ARENA.x, -30)
		1:
			p = Vector2(randf() * ARENA.x, ARENA.y + 30)
		2:
			p = Vector2(-30, randf() * ARENA.y)
		_:
			p = Vector2(ARENA.x + 30, randf() * ARENA.y)
	if randf() < 0.15 + minf(elapsed * 0.004, 0.3):
		enemies.append({"pos": p, "r": 24.0, "speed": 85.0, "hp": 6, "max_hp": 6,
				"col": Color("ff9f43"), "flash": 0.0, "scored": true})
	else:
		enemies.append({"pos": p, "r": 11.0, "speed": randf_range(150.0, 215.0), "hp": 1, "max_hp": 1,
				"col": Color("ff5e8a"), "flash": 0.0, "scored": true})


func _explode(at: Vector2, col: Color, count: int) -> void:
	for i in count:
		var life := randf_range(0.3, 0.8)
		sparks.append({"pos": at, "vel": Vector2.RIGHT.rotated(randf() * TAU) * randf_range(60, 380),
				"life": life, "max_life": life, "col": col})


func _update_sparks(delta: float) -> void:
	for s in sparks:
		s.pos += s.vel * delta
		s.vel *= maxf(0.0, 1.0 - 4.0 * delta)
		s.life -= delta
	sparks = sparks.filter(func(s): return s.life > 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not over or over_time < 0.6:
		return
	var retry := false
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		retry = true
	elif event is InputEventMouseButton and event.pressed:
		retry = true
	if retry:
		_reset()


func _draw() -> void:
	var off := Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	draw_set_transform(off)
	draw_rect(Rect2(Vector2(-40, -40), ARENA + Vector2(80, 80)), Color("0d1021"))
	for x in range(0, int(ARENA.x) + 1, 64):
		draw_line(Vector2(x, 0), Vector2(x, ARENA.y), Color(1, 1, 1, 0.04))
	for y in range(0, int(ARENA.y) + 1, 64):
		draw_line(Vector2(0, y), Vector2(ARENA.x, y), Color(1, 1, 1, 0.04))
	for s in stars:
		draw_circle(s, 1.2, Color(1, 1, 1, 0.35))

	for s in sparks:
		var a: float = s.life / s.max_life
		var c: Color = s.col
		c.a = a
		draw_circle(s.pos, 1.5 + 2.5 * a, c)

	for b in bullets:
		var bp: Vector2 = b.pos
		var bv: Vector2 = b.vel
		draw_line(bp - bv.normalized() * 14.0, bp, Color("7df9ff"), 3.0)

	for e in enemies:
		var col: Color = Color.WHITE if e.flash > 0.0 else e.col
		draw_circle(e.pos, e.r, col)
		draw_arc(e.pos, e.r + 3.0, 0.0, TAU, 32, col.lightened(0.3), 2.0)
		if e.max_hp > 1:
			var w: float = e.r * 2.0
			var top: Vector2 = e.pos + Vector2(-e.r, -e.r - 10.0)
			draw_rect(Rect2(top, Vector2(w, 4)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(top, Vector2(w * e.hp / e.max_hp, 4)), Color("5cff8a"))

	if not over and (invuln <= 0.0 or int(elapsed * 20.0) % 2 == 0):
		var pts := PackedVector2Array([
			player + aim * 20.0,
			player + aim.rotated(2.5) * 14.0,
			player + aim.rotated(-2.5) * 14.0])
		draw_colored_polygon(pts, Color("7df9ff"))
		draw_circle(player, 4.0, Color.WHITE)

	# Crosshair.
	var m := get_local_mouse_position()
	draw_arc(m, 10.0, 0.0, TAU, 24, Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(-16, 0), m + Vector2(-6, 0), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(6, 0), m + Vector2(16, 0), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(0, -16), m + Vector2(0, -6), Color(1, 1, 1, 0.7), 1.5)
	draw_line(m + Vector2(0, 6), m + Vector2(0, 16), Color(1, 1, 1, 0.7), 1.5)

	# HUD (no shake).
	draw_set_transform(Vector2.ZERO)
	draw_string(font, Vector2(20, 38), "SCORE %d    BEST %d" % [score, best], HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	for i in lives:
		draw_circle(Vector2(30 + i * 22, 60), 7.0, Color("7df9ff"))
	draw_string(font, Vector2(20, 706), "WASD: move    Mouse: aim    Hold left click: fire    Esc: menu",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.5))

	if over:
		draw_rect(Rect2(Vector2.ZERO, ARENA), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(0, 330), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, ARENA.x, 72)
		draw_string(font, Vector2(0, 390), "Score %d   -   click or press R to retry" % score,
				HORIZONTAL_ALIGNMENT_CENTER, ARENA.x, 28, Color(1, 1, 1, 0.8))
