extends Control

const ARENA_BG: Texture2D = preload("res://assets/pipavento/arena-sky.png")
const ICON_ART: Texture2D = preload("res://assets/share/pipavento-icon.png")

const DESIGN_SIZE := Vector2(1280.0, 720.0)
const TOP_HUD := 86.0
const BOTTOM_SAFE := 86.0
const PLAYER_ANCHOR_RATIO := 0.48

var _font: Font
var _screen := "menu"
var _selected_kite := 0
var _pointer_down := false
var _pointer_pos := Vector2.ZERO
var _target_pos := Vector2.ZERO
var _paused := false
var _elapsed := 0.0
var _round_time := 0.0
var _wind_angle := -0.22
var _wind_strength := 0.64
var _wind_timer := 0.0
var _player_tension := 0.28
var _best_cut := 0
var _result_message := ""
var _status_message := "Escolha uma pipa e corte as linhas rivais."

var _player := {"pos": Vector2.ZERO, "vel": Vector2.ZERO, "alive": true, "rotation": 0.0}
var _enemies: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _trail: Array[Dictionary] = []

var _kites := [
	{"name": "Aurora", "subtitle": "Equilibrada", "primary": "f06f61", "secondary": "1e3156", "accent": "ffd37e", "speed": 1.0, "control": 1.0, "shape": 0},
	{"name": "Raio", "subtitle": "Corte agressivo", "primary": "f6b84c", "secondary": "162c4b", "accent": "73e2d0", "speed": 1.18, "control": 0.82, "shape": 1},
	{"name": "Maré", "subtitle": "Controle preciso", "primary": "3cc6bd", "secondary": "1b3860", "accent": "f3f0dc", "speed": 0.88, "control": 1.18, "shape": 2},
]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)
	_target_pos = size * Vector2(0.56, 0.5)
	queue_redraw()

func _on_resized() -> void:
	if _screen == "game" and _player.pos == Vector2.ZERO:
		_reset_round()
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

func _process(delta: float) -> void:
	if _screen == "game" and not _paused:
		_update_round(delta)
	_update_effects(delta)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
			if _screen == "game":
				_paused = not _paused
				_status_message = "Partida pausada." if _paused else "O vento mudou. Continue o duelo."
				get_viewport().set_input_as_handled()
				return
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			if _screen == "menu":
				_screen = "select"
				get_viewport().set_input_as_handled()
			elif _screen == "result":
				_start_round()
				get_viewport().set_input_as_handled()
		if _screen == "game" and not _paused:
			var key_dir := Vector2.ZERO
			if event.keycode in [KEY_W, KEY_UP]: key_dir.y -= 1.0
			if event.keycode in [KEY_S, KEY_DOWN]: key_dir.y += 1.0
			if event.keycode in [KEY_A, KEY_LEFT]: key_dir.x -= 1.0
			if event.keycode in [KEY_D, KEY_RIGHT]: key_dir.x += 1.0
			if key_dir.length() > 0.0:
				_target_pos = _player.pos + key_dir.normalized() * 130.0
				_pointer_down = true
				queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pointer_down = true
			_pointer_pos = event.position
			_handle_pointer_press(event.position)
		else:
			_pointer_down = false
	elif event is InputEventMouseMotion:
		_pointer_pos = event.position
		if _pointer_down and _screen == "game" and not _paused:
			_target_pos = event.position
	elif event is InputEventScreenTouch:
		_pointer_pos = event.position
		if event.pressed:
			_pointer_down = true
			_handle_pointer_press(event.position)
		else:
			_pointer_down = false
	elif event is InputEventScreenDrag:
		_pointer_pos = event.position
		if _screen == "game" and not _paused:
			_pointer_down = true
			_target_pos = event.position

func _handle_pointer_press(point: Vector2) -> void:
	if _screen == "menu":
		if _rect_start_button().has_point(point):
			_screen = "select"
			_status_message = "Selecione seu estilo de voo."
		elif _screen == "select":
			for i in _kites.size():
				if _kite_card_rect(i).has_point(point):
					_selected_kite = i
			if _rect_flight_button().has_point(point):
				_start_round()
	elif _screen == "game":
		if _rect_pause_button().has_point(point):
			_paused = not _paused
		elif _paused and _rect_resume_button().has_point(point):
			_paused = false
		elif _paused and _rect_restart_button().has_point(point):
			_start_round()
		elif not _paused:
			_target_pos = point
	elif _screen == "result":
		if _rect_flight_button().has_point(point):
			_start_round()
		elif _rect_menu_button().has_point(point):
			_screen = "menu"

func _start_round() -> void:
	_screen = "game"
	_paused = false
	_round_time = 0.0
	_elapsed = 0.0
	_player_tension = 0.24
	_best_cut = 0
	_status_message = "Aproxime a linha azul da linha rival para tensionar."
	_reset_round()

func _reset_round() -> void:
	var arena := _arena_rect()
	_player = {"pos": arena.position + Vector2(arena.size.x * 0.27, arena.size.y * 0.61), "vel": Vector2.ZERO, "alive": true, "rotation": -0.12}
	_target_pos = _player.pos
	_enemies.clear()
	var starts := [
		Vector2(arena.size.x * 0.68, arena.size.y * 0.34),
		Vector2(arena.size.x * 0.79, arena.size.y * 0.58),
		Vector2(arena.size.x * 0.56, arena.size.y * 0.24),
	]
	var palettes := [["ff6b6b", "402542", "ffd28b"], ["8e7dff", "22294e", "ffb86b"], ["f08cc8", "37325a", "98e6da"]]
	for i in starts.size():
		_enemies.append({
			"pos": arena.position + starts[i],
			"vel": Vector2.ZERO,
			"alive": true,
			"rotation": 0.2 + i * 0.25,
			"phase": i * 2.1,
			"tension": 0.12 + i * 0.05,
			"primary": palettes[i][0],
			"secondary": palettes[i][1],
			"accent": palettes[i][2],
			"shape": (i + 1) % 3,
			"anchor": i,
		})
	_particles.clear()
	_ripples.clear()
	_trail.clear()

func _update_round(delta: float) -> void:
	_round_time += delta
	_elapsed += delta
	_wind_timer += delta
	if _wind_timer > 1.3:
		_wind_timer = 0.0
		_wind_angle += randf_range(-0.36, 0.36)
		_wind_strength = clampf(_wind_strength + randf_range(-0.17, 0.17), 0.34, 0.96)
		_status_message = "Rajada de vento! Use o arrasto para recuperar a linha."
	var arena := _arena_rect()
	var data: Dictionary = _kites[_selected_kite]
	var desired := _target_pos
	if not _pointer_down:
		var keyboard_dir := Vector2(
			Input.get_axis("ui_left", "ui_right"),
			Input.get_axis("ui_up", "ui_down")
		)
		if keyboard_dir.length() > 0.05:
			desired = _player.pos + keyboard_dir.normalized() * 150.0
		else:
			desired = _player.pos + Vector2(cos(_round_time * 1.4), sin(_round_time * 1.1)) * 12.0
	var to_target: Vector2 = desired - _player.pos
	var wind: Vector2 = Vector2(cos(_wind_angle), sin(_wind_angle)) * _wind_strength * 28.0
	var accel: Vector2 = to_target.limit_length(260.0) * float(data.control) + wind
	var player_velocity: Vector2 = _player.vel
	player_velocity = player_velocity.lerp(accel, clampf(delta * 3.8, 0.0, 1.0))
	_player.pos += player_velocity * delta
	_player.pos = Vector2(
		clampf(_player.pos.x, arena.position.x + 34.0, arena.end.x - 34.0),
		clampf(_player.pos.y, arena.position.y + 38.0, arena.end.y - 55.0)
	)
	_player.vel = player_velocity
	_player.rotation = lerp_angle(float(_player.rotation), player_velocity.angle() * 0.22, delta * 5.0)
	_trail.append({"pos": _player.pos, "life": 0.52})
	if _trail.size() > 26:
		_trail.pop_front()

	var alive_count := 0
	for i in _enemies.size():
		var enemy: Dictionary = _enemies[i]
		if not bool(enemy.alive):
			continue
		alive_count += 1
		var phase := float(enemy.phase)
		var orbit := Vector2(cos(_round_time * (0.44 + i * 0.08) + phase), sin(_round_time * (0.66 + i * 0.06) + phase))
		var target := arena.position + Vector2(arena.size.x * (0.52 + i * 0.1), arena.size.y * (0.35 + i * 0.1)) + orbit * Vector2(46.0, 36.0)
		var enemy_velocity: Vector2 = enemy.vel
		enemy_velocity = enemy_velocity.lerp((target - enemy.pos).limit_length(120.0) + wind * 0.42, delta * 1.7)
		enemy.pos += enemy_velocity * delta
		enemy.pos = Vector2(clampf(enemy.pos.x, arena.position.x + 28.0, arena.end.x - 30.0), clampf(enemy.pos.y, arena.position.y + 28.0, arena.end.y - 50.0))
		enemy.vel = enemy_velocity
		enemy.rotation = lerp_angle(float(enemy.rotation), enemy_velocity.angle() * 0.18, delta * 3.5)
		var distance: float = _player.pos.distance_to(enemy.pos)
		if distance < 190.0:
			var contact: float = clampf((190.0 - distance) / 190.0, 0.0, 1.0)
			var player_advantage := 0.72 + float(data.speed) * 0.16
			enemy.tension = clampf(float(enemy.tension) + delta * contact * player_advantage * 0.38, 0.0, 1.0)
			_player_tension = clampf(_player_tension + delta * contact * (1.0 - player_advantage * 0.24) * 0.34, 0.0, 1.0)
			if distance < 150.0 and randf() < delta * 5.0:
				_spawn_sparks((_player.pos + enemy.pos) * 0.5, Color("ffd37e"), 5)
			if float(enemy.tension) > 0.985:
				enemy.alive = false
				_best_cut += 1
				_status_message = "Linha cortada! Mantenha o ritmo e busque a próxima."
				_spawn_sparks(enemy.pos, Color(enemy.accent), 24)
				_spawn_ripple(enemy.pos, Color(enemy.primary))
				_player_tension = maxf(0.18, _player_tension - 0.22)
		else:
			enemy.tension = maxf(0.08, float(enemy.tension) - delta * 0.1)
		_enemies[i] = enemy
	if alive_count == 0:
		_finish_round(true)
	elif _player_tension > 0.99:
		_finish_round(false)

func _finish_round(won: bool) -> void:
	if _screen != "game":
		return
	_screen = "result"
	_result_message = "VOCÊ DOMINOU O VENTO" if won else "A LINHA CEDEU"
	_status_message = ""
	if won:
		_spawn_sparks(_player.pos, Color("ffd37e"), 44)
		_spawn_ripple(_player.pos, Color("73e2d0"))
	else:
		_spawn_sparks(_player.pos, Color("ff6b6b"), 30)

func _update_effects(delta: float) -> void:
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p.life = float(p.life) - delta
		p.pos += p.vel * delta
		p.vel = p.vel * 0.94
		_particles[i] = p
		if float(p.life) <= 0.0:
			_particles.remove_at(i)
	for i in range(_ripples.size() - 1, -1, -1):
		var ripple: Dictionary = _ripples[i]
		ripple.life = float(ripple.life) - delta
		ripple.radius = float(ripple.radius) + delta * 110.0
		_ripples[i] = ripple
		if float(ripple.life) <= 0.0:
			_ripples.remove_at(i)
	for i in range(_trail.size() - 1, -1, -1):
		var point: Dictionary = _trail[i]
		point.life = float(point.life) - delta
		_trail[i] = point
		if float(point.life) <= 0.0:
			_trail.remove_at(i)

func _spawn_sparks(origin: Vector2, color: Color, amount: int) -> void:
	for j in amount:
		var angle := randf_range(0.0, TAU)
		_particles.append({"pos": origin, "vel": Vector2(cos(angle), sin(angle)) * randf_range(45.0, 145.0), "life": randf_range(0.35, 0.8), "color": color, "size": randf_range(2.0, 5.0)})
	if _particles.size() > 280:
		_particles = _particles.slice(_particles.size() - 280)

func _spawn_ripple(origin: Vector2, color: Color) -> void:
	_ripples.append({"pos": origin, "radius": 12.0, "life": 0.7, "color": color})

func _arena_rect() -> Rect2:
	var portrait := size.y > size.x * 1.08
	var top := 104.0 if portrait else 94.0
	var bottom := 142.0 if portrait else 102.0
	return Rect2(18.0, top, maxf(180.0, size.x - 36.0), maxf(180.0, size.y - top - bottom))

func _rect_start_button() -> Rect2:
	return Rect2(size.x * 0.5 - 170.0, size.y * 0.74, 340.0, 62.0)

func _rect_flight_button() -> Rect2:
	return Rect2(size.x * 0.5 - 170.0, size.y - 84.0, 340.0, 56.0)

func _rect_menu_button() -> Rect2:
	return Rect2(size.x * 0.5 - 170.0, size.y - 148.0, 340.0, 48.0)

func _rect_pause_button() -> Rect2:
	return Rect2(size.x - 118.0, 20.0, 94.0, 46.0)

func _rect_resume_button() -> Rect2:
	return Rect2(size.x * 0.5 - 140.0, size.y * 0.53, 280.0, 54.0)

func _rect_restart_button() -> Rect2:
	return Rect2(size.x * 0.5 - 140.0, size.y * 0.53 + 66.0, 280.0, 54.0)

func _kite_card_rect(index: int) -> Rect2:
	var portrait := size.y > size.x * 1.08
	if portrait:
		return Rect2(24.0, 146.0 + index * 138.0, size.x - 48.0, 120.0)
	var card_w := minf(286.0, (size.x - 96.0) / 3.0)
	var start_x := (size.x - card_w * 3.0 - 28.0 * 2.0) * 0.5
	return Rect2(start_x + index * (card_w + 28.0), size.y * 0.25, card_w, 230.0)

func _draw() -> void:
	if size.x <= 2.0 or size.y <= 2.0:
		return
	_draw_backdrop()
	match _screen:
		"menu": _draw_menu()
		"select": _draw_select()
		"game": _draw_game()
		"result": _draw_result()

func _draw_backdrop() -> void:
	draw_texture_rect(ARENA_BG, Rect2(Vector2.ZERO, size), false, Color(0.84, 0.92, 1.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.08, 0.16, 0.28))
	var portrait := size.y > size.x * 1.08
	if portrait:
		draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(0.03, 0.12, 0.22, 0.24))
	else:
		draw_rect(Rect2(0.0, size.y * 0.7, size.x, size.y * 0.3), Color(0.02, 0.08, 0.17, 0.28))

func _draw_menu() -> void:
	var portrait := size.y > size.x * 1.08
	var center_x := size.x * 0.5
	_draw_brand(Vector2(28.0, 34.0))
	var hero_pos := Vector2(center_x, size.y * (0.38 if portrait else 0.34))
	_draw_kite(hero_pos, 82.0 if portrait else 98.0, Color("f06f61"), Color("1e3156"), Color("ffd37e"), 0, sin(_elapsed * 1.7) * 0.12)
	for i in 7:
		var p := hero_pos + Vector2(cos(_elapsed * 0.4 + i) * (140.0 + i * 10.0), sin(_elapsed * 0.7 + i * 1.3) * (54.0 + i * 7.0))
		draw_circle(p, 2.2, Color(1.0, 0.95, 0.78, 0.6))
	var panel := Rect2(center_x - minf(470.0, size.x * 0.43), size.y * (0.48 if portrait else 0.49), minf(940.0, size.x * 0.86), 222.0)
	_draw_panel(panel, Color(0.035, 0.09, 0.17, 0.82), Color(0.52, 0.91, 0.86, 0.42))
	_text("PIPA VENTO", Vector2(center_x - panel.size.x * 0.5, panel.position.y + 54.0), 46 if not portrait else 38, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text("COMBATE AÉREO  ·  DOMINE A RAJADA", Vector2(center_x - panel.size.x * 0.5, panel.position.y + 87.0), 13, Color("73e2d0"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text("Corte linhas, leia o vento e sobreviva ao duelo.", Vector2(center_x - panel.size.x * 0.5, panel.position.y + 116.0), 17 if not portrait else 15, Color(0.86, 0.91, 0.95, 0.85), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	var button := _rect_start_button()
	button.position.y = panel.position.y + 142.0
	button.size.x = minf(340.0, panel.size.x - 48.0)
	button.position.x = center_x - button.size.x * 0.5
	_draw_button(button, "COMEÇAR VOO", Color("f06f61"), Color("fff7e8"))
	_text("Arraste para pilotar  ·  WASD / setas  ·  P para pausar", Vector2(0.0, size.y - 28.0), 12, Color(0.91, 0.96, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER, size.x)

func _draw_select() -> void:
	_draw_brand(Vector2(28.0, 34.0))
	_text("ESCOLHA SUA PIPA", Vector2(0.0, 96.0), 30, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	_text("Cada silhueta muda o ritmo do corte.", Vector2(0.0, 121.0), 14, Color("b8d2df"), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	for i in _kites.size():
		var rect := _kite_card_rect(i)
		var data: Dictionary = _kites[i]
		var selected := i == _selected_kite
		_draw_panel(rect, Color(0.035, 0.1, 0.17, 0.88 if selected else 0.72), Color(data.accent) if selected else Color(0.53, 0.76, 0.82, 0.28))
		var kite_center := rect.position + Vector2(72.0, rect.size.y * 0.5)
		if size.y > size.x * 1.08:
			kite_center = rect.position + Vector2(82.0, rect.size.y * 0.5)
		_draw_kite(kite_center, minf(48.0, rect.size.y * 0.37), Color(data.primary), Color(data.secondary), Color(data.accent), int(data.shape), 0.0)
		_text(str(data.name), rect.position + Vector2(140.0, 44.0), 23, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 154.0)
		_text(str(data.subtitle), rect.position + Vector2(140.0, 72.0), 13, Color("73e2d0"), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 154.0)
		_text("VELOCIDADE  " + _meter(float(data.speed), 1.2), rect.position + Vector2(140.0, 96.0), 11, Color(0.78, 0.87, 0.92, 0.82), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 154.0)
	var button := _rect_flight_button()
	_draw_button(button, "LEVANTAR VOO", Color("f06f61"), Color("fff7e8"))

func _draw_game() -> void:
	var arena := _arena_rect()
	draw_texture_rect(ARENA_BG, arena, false, Color(0.82, 0.92, 1.0, 0.88))
	draw_rect(arena, Color(0.025, 0.09, 0.16, 0.2))
	draw_rect(arena, Color(0.55, 0.92, 0.87, 0.36), false, 2.0)
	_draw_arena_grid(arena)
	_draw_hud()
	_draw_wind(arena)
	_draw_rope_system(arena)
	_draw_trail()
	for ripple in _ripples:
		var alpha := clampf(float(ripple.life) / 0.7, 0.0, 1.0)
		draw_arc(ripple.pos, float(ripple.radius), 0.0, TAU, 32, Color(ripple.color, alpha * 0.8), 3.0, true)
	for p in _particles:
		var p_alpha := clampf(float(p.life) / 0.8, 0.0, 1.0)
		draw_circle(p.pos, float(p.size) * (0.65 + p_alpha), Color(p.color, p_alpha))
	for enemy in _enemies:
		if bool(enemy.alive):
			_draw_kite(enemy.pos, 32.0, Color(enemy.primary), Color(enemy.secondary), Color(enemy.accent), int(enemy.shape), float(enemy.rotation))
	_draw_kite(_player.pos, 40.0, Color(_kites[_selected_kite].primary), Color(_kites[_selected_kite].secondary), Color(_kites[_selected_kite].accent), int(_kites[_selected_kite].shape), float(_player.rotation))
	if _pointer_down and not _paused:
		draw_circle(_target_pos, 14.0, Color(0.45, 0.93, 0.86, 0.18))
		draw_arc(_target_pos, 22.0 + sin(_elapsed * 5.0) * 3.0, 0.0, TAU, 24, Color(0.45, 0.93, 0.86, 0.8), 2.0, true)
	if _paused:
		_draw_pause_overlay()

func _draw_result() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.42)
	_draw_kite(center + Vector2(0.0, -120.0), 68.0, Color(_kites[_selected_kite].primary), Color(_kites[_selected_kite].secondary), Color(_kites[_selected_kite].accent), int(_kites[_selected_kite].shape), sin(_elapsed) * 0.15)
	var panel := Rect2(size.x * 0.5 - minf(440.0, size.x * 0.42), size.y * 0.45, minf(880.0, size.x * 0.84), 245.0)
	_draw_panel(panel, Color(0.025, 0.075, 0.14, 0.9), Color("73e2d0"))
	_text(_result_message, Vector2(panel.position.x, panel.position.y + 54.0), 30, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text("PIPA " + str(_kites[_selected_kite].name) + "  ·  " + str(_best_cut) + " linhas cortadas", Vector2(panel.position.x, panel.position.y + 88.0), 15, Color("73e2d0"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text("Tempo de voo  %02d:%02d" % [int(_round_time) / 60, int(_round_time) % 60], Vector2(panel.position.x, panel.position.y + 117.0), 14, Color(0.82, 0.9, 0.95, 0.84), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	var again := _rect_flight_button()
	again.position.y = panel.position.y + 142.0
	_draw_button(again, "VOAR DE NOVO", Color("f06f61"), Color("fff7e8"))
	var menu := _rect_menu_button()
	menu.position.y = panel.position.y + 204.0
	_draw_button(menu, "TROCAR PIPA", Color(0.08, 0.2, 0.3, 0.95), Color("c8e2ec"))

func _draw_hud() -> void:
	var portrait := size.y > size.x * 1.08
	var left := Rect2(18.0, 16.0, minf(420.0, size.x - 150.0), 58.0)
	_draw_panel(left, Color(0.025, 0.08, 0.15, 0.88), Color(0.45, 0.85, 0.83, 0.38))
	_text("LINHAS CORTADAS  %d / 3" % _best_cut, left.position + Vector2(16.0, 24.0), 14, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_LEFT, left.size.x - 32.0)
	_text("TENSÃO", left.position + Vector2(16.0, 45.0), 10, Color("b8d2df"), HORIZONTAL_ALIGNMENT_LEFT, 80.0)
	var meter_rect := Rect2(left.position + Vector2(80.0, 37.0), Vector2(minf(190.0, left.size.x - 120.0), 9.0))
	draw_rect(meter_rect, Color(0.16, 0.27, 0.34, 0.8))
	draw_rect(Rect2(meter_rect.position, Vector2(meter_rect.size.x * _player_tension, meter_rect.size.y)), Color("f06f61" if _player_tension > 0.72 else "73e2d0"))
	_text("VENTO", Vector2(size.x * 0.5 - 45.0, 37.0), 11, Color("b8d2df"), HORIZONTAL_ALIGNMENT_CENTER, 90.0)
	_text("%d%%  %s" % [int(_wind_strength * 100.0), "→" if cos(_wind_angle) > 0.2 else ("←" if cos(_wind_angle) < -0.2 else "↗")], Vector2(size.x * 0.5 - 60.0, 58.0), 15, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
	_draw_button(_rect_pause_button(), "Ⅱ  PAUSA", Color(0.03, 0.12, 0.2, 0.88), Color("c8e2ec"))
	var hint_y := size.y - 38.0
	_text(_status_message, Vector2(18.0, hint_y), 12 if portrait else 13, Color(0.93, 0.97, 1.0, 0.8), HORIZONTAL_ALIGNMENT_LEFT, size.x - 36.0)

func _draw_pause_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.07, 0.54))
	var panel := Rect2(size.x * 0.5 - 170.0, size.y * 0.34, 340.0, 252.0)
	_draw_panel(panel, Color(0.025, 0.09, 0.16, 0.96), Color("73e2d0"))
	_text("PAUSA", Vector2(panel.position.x, panel.position.y + 48.0), 30, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text("O vento espera por você.", Vector2(panel.position.x, panel.position.y + 78.0), 14, Color("b8d2df"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_draw_button(_rect_resume_button(), "RETOMAR", Color("f06f61"), Color("fff7e8"))
	_draw_button(_rect_restart_button(), "REINICIAR", Color(0.08, 0.2, 0.3, 0.95), Color("c8e2ec"))

func _draw_arena_grid(arena: Rect2) -> void:
	for i in range(1, 6):
		var x := lerpf(arena.position.x, arena.end.x, float(i) / 6.0)
		draw_line(Vector2(x, arena.position.y), Vector2(x, arena.end.y), Color(0.76, 0.95, 0.97, 0.08), 1.0)
	for j in range(1, 5):
		var y := lerpf(arena.position.y, arena.end.y, float(j) / 5.0)
		draw_line(Vector2(arena.position.x, y), Vector2(arena.end.x, y), Color(0.76, 0.95, 0.97, 0.08), 1.0)
	for k in 8:
		var cloud_x := arena.position.x + fmod(float(k) * 190.0 + _elapsed * (8.0 + k), arena.size.x + 160.0) - 80.0
		var cloud_y := arena.position.y + 48.0 + (k % 3) * 70.0
		draw_circle(Vector2(cloud_x, cloud_y), 22.0 + (k % 2) * 8.0, Color(0.95, 0.98, 1.0, 0.1))

func _draw_wind(arena: Rect2) -> void:
	var base := arena.position + Vector2(38.0, 34.0)
	for i in 3:
		var start := base + Vector2(0.0, i * 18.0)
		var length := 54.0 + _wind_strength * 42.0 + i * 12.0
		var finish := start + Vector2(cos(_wind_angle), sin(_wind_angle)) * length
		draw_line(start, finish, Color(0.7, 0.96, 0.9, 0.58 - i * 0.11), 2.0)
		draw_line(finish, finish - Vector2(cos(_wind_angle - 0.4), sin(_wind_angle - 0.4)) * 10.0, Color(0.7, 0.96, 0.9, 0.58 - i * 0.11), 2.0)
		draw_line(finish, finish - Vector2(cos(_wind_angle + 0.4), sin(_wind_angle + 0.4)) * 10.0, Color(0.7, 0.96, 0.9, 0.58 - i * 0.11), 2.0)
	_text("RAJADA", base + Vector2(0.0, 68.0), 10, Color(0.7, 0.96, 0.9, 0.72), HORIZONTAL_ALIGNMENT_LEFT, 80.0)

func _draw_rope_system(arena: Rect2) -> void:
	var player_anchor := arena.position + Vector2(arena.size.x * PLAYER_ANCHOR_RATIO, arena.size.y - 8.0)
	_draw_rope(_player.pos, player_anchor, Color("73e2d0"), 3.2, _player_tension, 0.0)
	for enemy in _enemies:
		var idx := int(enemy.anchor)
		var enemy_anchor := arena.position + Vector2(arena.size.x * (0.12 + idx * 0.22), arena.size.y - 10.0)
		var rope_color := Color(enemy.primary, 0.76 if enemy.alive else 0.18)
		_draw_rope(enemy.pos, enemy_anchor, rope_color, 2.4, float(enemy.tension), float(enemy.phase))
		if enemy.alive:
			var contact: Vector2 = (_player.pos + enemy.pos) * 0.5
			if _player.pos.distance_to(enemy.pos) < 200.0:
				draw_circle(contact, 4.0 + sin(_elapsed * 8.0) * 2.0, Color("ffd37e", 0.8))

func _draw_rope(a: Vector2, b: Vector2, color: Color, width: float, tension: float, phase: float) -> void:
	var points := PackedVector2Array()
	for i in 15:
		var t := float(i) / 14.0
		var point := a.lerp(b, t)
		var sag := sin(t * PI) * (10.0 + (1.0 - tension) * 20.0)
		var normal := Vector2(-(b - a).y, (b - a).x).normalized()
		point += normal * sin(_elapsed * 4.5 + phase + t * 8.0) * (1.5 + tension * 2.0) + normal * sag
		points.append(point)
	draw_polyline(points, Color(0.02, 0.08, 0.14, 0.5), width + 3.0, true)
	draw_polyline(points, color, width, true)

func _draw_trail() -> void:
	for i in _trail.size():
		var point: Dictionary = _trail[i]
		var alpha := clampf(float(point.life) / 0.52, 0.0, 1.0) * 0.34
		draw_circle(point.pos, 3.0 + alpha * 6.0, Color("ffd37e", alpha))

func _draw_kite(center: Vector2, radius: float, primary: Color, secondary: Color, accent: Color, shape: int, rotation: float) -> void:
	var points := PackedVector2Array()
	if shape == 0:
		points = PackedVector2Array([Vector2(0.0, -radius), Vector2(radius * 0.78, 0.0), Vector2(0.0, radius), Vector2(-radius * 0.78, 0.0)])
	elif shape == 1:
		points = PackedVector2Array([Vector2(0.0, -radius), Vector2(radius * 0.9, radius * 0.58), Vector2(0.0, radius * 0.76), Vector2(-radius * 0.9, radius * 0.58)])
	else:
		points = PackedVector2Array([Vector2(-radius * 0.78, -radius * 0.2), Vector2(-radius * 0.24, -radius), Vector2(radius * 0.72, -radius * 0.38), Vector2(radius * 0.72, radius * 0.38), Vector2(-radius * 0.24, radius), Vector2(-radius * 0.78, radius * 0.2)])
	for i in points.size():
		points[i] = center + points[i].rotated(rotation)
	draw_colored_polygon(points, primary)
	var center_point := center
	var cross_a := center + Vector2(-radius * 0.72, 0.0).rotated(rotation)
	var cross_b := center + Vector2(radius * 0.72, 0.0).rotated(rotation)
	draw_line(cross_a, cross_b, Color(accent, 0.9), 2.0)
	draw_line(center + Vector2(0.0, -radius * 0.94).rotated(rotation), center + Vector2(0.0, radius * 0.92).rotated(rotation), Color(secondary, 0.9), 3.0)
	var outline := PackedVector2Array(points)
	outline.append(points[0])
	draw_polyline(outline, Color(accent, 0.96), 2.4, true)
	draw_circle(center_point, radius * 0.12, Color(accent))
	var tail_start := center + Vector2(0.0, radius * 0.88).rotated(rotation)
	var tail_points := PackedVector2Array()
	for t in 7:
		var progress := float(t) / 6.0
		var tail := tail_start + Vector2(sin(progress * PI * 2.2 + _elapsed * 4.0) * radius * 0.38, progress * radius * 1.65).rotated(rotation)
		tail_points.append(tail)
	draw_polyline(tail_points, Color(accent, 0.88), maxf(1.4, radius * 0.055), true)
	for ribbon in 2:
		var offset := Vector2((ribbon - 0.5) * radius * 0.18, radius * 0.96).rotated(rotation)
		var ribbon_points := PackedVector2Array([tail_start + offset, tail_start + offset + Vector2(sin(_elapsed * 3.2 + ribbon) * radius * 0.4, radius * 0.9).rotated(rotation)])
		draw_polyline(ribbon_points, Color(primary, 0.8), maxf(1.0, radius * 0.035), true)

func _draw_brand(origin: Vector2) -> void:
	draw_circle(origin + Vector2(16.0, 14.0), 12.0, Color("f06f61"))
	draw_line(origin + Vector2(16.0, 4.0), origin + Vector2(28.0, 16.0), Color("ffd37e"), 2.0)
	_text("PIPA VENTO", origin + Vector2(42.0, 20.0), 18, Color("f3f0dc"), HORIZONTAL_ALIGNMENT_LEFT, 180.0)
	_text("ARENA DE LINHAS", origin + Vector2(42.0, 38.0), 10, Color("73e2d0"), HORIZONTAL_ALIGNMENT_LEFT, 180.0)

func _draw_panel(rect: Rect2, fill: Color, border: Color) -> void:
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.22), true)
	draw_rect(rect, fill, true)
	draw_rect(rect, border, false, 1.5)

func _draw_button(rect: Rect2, label: String, fill: Color, text_color: Color) -> void:
	var hover := rect.has_point(_pointer_pos)
	var color := fill.lightened(0.12) if hover else fill
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.3), true)
	draw_rect(Rect2(rect.position + Vector2(0.0, 2.0), rect.size), color, true)
	draw_rect(rect, Color(1.0, 1.0, 1.0, 0.24), false, 1.0)
	_text(label, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.64), 15, text_color, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)

func _text(value: String, pos: Vector2, font_size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font, pos, value, align, width, font_size, color)

func _meter(value: float, max_value: float) -> String:
	var filled := clampi(int(round(value / max_value * 6.0)), 1, 6)
	return "▰".repeat(filled) + "▱".repeat(6 - filled)
