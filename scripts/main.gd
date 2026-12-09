extends Node3D

const ARENA_X := 16.0
const ARENA_Z := 11.0
const KITE_COUNT := 6
const PLAYER_Y := 6.0

var camera: Camera3D
var world_env: WorldEnvironment
var player: Node3D
var kites: Array[Dictionary] = []
var line_meshes: Array[ImmediateMesh] = []
var kite_meshes: Array[ImmediateMesh] = []
var kite_nodes: Array[MeshInstance3D] = []
var slash_mesh: ImmediateMesh
var slash_instance: MeshInstance3D
var ui_layer: CanvasLayer
var hud: Label
var banner: Label
var attack_button: Button
var start_panel: Panel
var started := false
var paused := false
var finished := false
var elapsed := 0.0
var score := 0
var wind := Vector3(0.8, 0.0, -0.25)
var wind_strength := 0.72
var attack_cooldown := 0.0
var combo := 0
var toast_time := 0.0
var drag_target := Vector3(0.0, PLAYER_Y, 0.0)
var pointer_down := false
var rng := RandomNumberGenerator.new()

var colors := [Color("#ff6b55"), Color("#40d9ff"), Color("#ffd166"), Color("#c77dff"), Color("#7df2a7"), Color("#ff8fc8")]
var styles := ["CHILEANA", "INDONÉSIA", "CEROL", "CHILEANA", "INDONÉSIA", "CEROL"]

func _ready() -> void:
	rng.seed = 84021
	_build_world()
	_build_ui()
	slash_mesh = ImmediateMesh.new()
	slash_instance = MeshInstance3D.new()
	slash_instance.name = "SlashEffect"
	slash_instance.mesh = slash_mesh
	slash_instance.visible = false
	add_child(slash_instance)
	_reset_match()
	set_process(true)

func _build_world() -> void:
	world_env = WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#102c62")
	sky_material.sky_horizon_color = Color("#76c8e8")
	sky_material.ground_bottom_color = Color("#061a35")
	sky_material.ground_horizon_color = Color("#1c6387")
	sky_material.sun_angle_max = 12.0
	sky_material.sun_curve = 0.08
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#8cc9ff")
	environment.ambient_light_energy = 0.78
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sun.light_color = Color("#ffe7b3")
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 15.5, 18.5)
	camera.fov = 54.0
	camera.current = true
	add_child(camera)
	camera.look_at(Vector3(0.0, 4.0, 0.0), Vector3.UP)
	_create_water()
	_create_islands()
	_create_wind_ribbons()
	_create_rings()

func _create_water() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(52.0, 42.0)
	water.mesh = plane
	water.position.y = -0.8
	water.material_override = _mat(Color("#123e68"), 0.82, 0.05)
	add_child(water)
	for i in range(9):
		var wave := MeshInstance3D.new()
		var wave_mesh := ImmediateMesh.new()
		wave_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(0.35, 0.82, 1.0, 0.22), 0.0, 0.0))
		for x in range(-18, 19, 2):
			var p := Vector3(float(x), -0.72 + sin(float(x) * 0.35 + i) * 0.025, -10.5 + i * 2.5)
			wave_mesh.surface_add_vertex(p)
			wave_mesh.surface_add_vertex(p + Vector3(1.0, 0.0, 0.0))
		wave_mesh.surface_end()
		wave.mesh = wave_mesh
		add_child(wave)

func _create_islands() -> void:
	for side in [-1, 1]:
		for i in range(5):
			var rock := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(3.0 + i * 0.45, 1.6 + i * 0.18, 2.8)
			prism.subdivide_width = 1
			rock.mesh = prism
			rock.position = Vector3(side * (17.0 + i * 0.9), -0.05 + i * 0.28, -8.0 + i * 4.0)
			rock.rotation_degrees.y = side * (15.0 + i * 9.0)
			rock.material_override = _mat(Color("#163d3b"), 0.0, 0.0)
			add_child(rock)
			var beacon_node := MeshInstance3D.new()
			var beacon := CylinderMesh.new()
			beacon.top_radius = 0.08
			beacon.bottom_radius = 0.14
			beacon.height = 1.5
			beacon_node.mesh = beacon
			beacon_node.position = rock.position + Vector3(0, 1.15 + i * 0.1, 0)
			beacon_node.material_override = _mat(Color("#ffb86b"), 0.0, 0.0, true)
			add_child(beacon_node)

func _create_wind_ribbons() -> void:
	for i in range(8):
		var ribbon := MeshInstance3D.new()
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(0.44, 0.82, 1.0, 0.3), 0.0, 0.0))
		var z := -9.0 + i * 2.5
		for x in range(-17, 17, 2):
			var p := Vector3(float(x), 1.7 + sin(float(x) * 0.4 + i) * 0.25, z + cos(float(x) * 0.3 + i) * 0.3)
			mesh.surface_add_vertex(p)
			mesh.surface_add_vertex(p + Vector3(1.0, 0.12, 0.0))
			mesh.surface_add_vertex(p + Vector3(1.0, 0.12, 0.0))
			mesh.surface_add_vertex(p + Vector3(1.55, 0.0, 0.0))
		mesh.surface_end()
		ribbon.mesh = mesh
		add_child(ribbon)

func _create_rings() -> void:
	for r in [5.0, 9.0, 13.0]:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.025
		torus.outer_radius = r + 0.025
		torus.rings = 96
		torus.ring_segments = 4
		ring.mesh = torus
		ring.position.y = 0.15
		ring.rotation_degrees.x = 90.0
		ring.material_override = _mat(Color(0.25, 0.7, 1.0, 0.15), 0.0, 0.0, true)
		add_child(ring)

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	hud = Label.new()
	hud.position = Vector2(28, 42)
	hud.z_index = 20
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_color", Color("#e7f6ff"))
	hud.text = "PIPA VENTO 3D     PREPARANDO A ARENA"
	ui_layer.add_child(hud)
	banner = Label.new()
	banner.position = Vector2(28, 78)
	banner.z_index = 20
	banner.add_theme_font_size_override("font_size", 16)
	banner.add_theme_color_override("font_color", Color("#ffd166"))
	ui_layer.add_child(banner)
	attack_button = Button.new()
	attack_button.text = "CORTAR LINHA"
	attack_button.position = Vector2(28, 650)
	attack_button.size = Vector2(210, 58)
	attack_button.add_theme_font_size_override("font_size", 17)
	attack_button.pressed.connect(_attack)
	ui_layer.add_child(attack_button)
	_build_start_panel()

func _build_start_panel() -> void:
	start_panel = Panel.new()
	start_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := ColorRect.new()
	box.color = Color(0.015, 0.055, 0.12, 0.88)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	start_panel.add_child(box)
	var title := Label.new()
	title.text = "PIPA VENTO 3D"
	title.position = Vector2(0, 170)
	title.size = Vector2(900, 70)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("#f7fbff"))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "LINHAS CHILENAS  ·  INDONÉSIAS  ·  CEROL"
	sub.position = Vector2(0, 248)
	sub.size = Vector2(900, 35)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	sub.add_theme_color_override("font_color", Color("#62d7ff"))
	box.add_child(sub)
	var help := Label.new()
	help.text = "Pilote no vento. Acerte a linha rival e corte antes que cortem você.\nWASD / setas / arraste · Espaço ou botão para cortar"
	help.position = Vector2(0, 305)
	help.size = Vector2(900, 60)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 17)
	help.add_theme_color_override("font_color", Color("#b9d8e8"))
	box.add_child(help)
	var start := Button.new()
	start.text = "ENTRAR NA ARENA"
	start.position = Vector2(305, 405)
	start.size = Vector2(290, 62)
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_start_game)
	box.add_child(start)
	ui_layer.add_child(start_panel)

func _reset_match() -> void:
	for node in kite_nodes:
		node.queue_free()
	for line_node in get_children():
		if line_node is MeshInstance3D and line_node.name.begins_with("Line"):
			line_node.queue_free()
	kite_nodes.clear()
	kite_meshes.clear()
	line_meshes.clear()
	kites.clear()
	score = 0
	combo = 0
	elapsed = 0.0
	finished = false
	player = Node3D.new()
	player.name = "PipaJogador"
	add_child(player)
	var positions := [Vector3(0, PLAYER_Y, 0), Vector3(-8.0, 7.5, -2.0), Vector3(7.5, 8.1, -3.0), Vector3(-6.5, 5.7, 5.0), Vector3(7.0, 6.7, 5.5), Vector3(0.5, 9.0, -7.0)]
	for i in range(KITE_COUNT):
		var kite := {"pos": positions[i], "vel": Vector3.ZERO, "alive": true, "energy": 1.0, "style": styles[i], "color": colors[i], "phase": rng.randf_range(0.0, 6.28), "tension": 0.0, "name": "VOCÊ" if i == 0 else "RIVAL %02d" % i}
		kites.append(kite)
		_create_kite_visual(i)
	drag_target = positions[0]

func _create_kite_visual(index: int) -> void:
	var node := MeshInstance3D.new()
	node.name = "Kite%02d" % index
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat(colors[index], 0.08, 0.28))
	_draw_kite_geometry(mesh)
	mesh.surface_end()
	node.mesh = mesh
	node.position = kites[index].pos
	node.scale = Vector3.ONE * (1.15 if index == 0 else 0.9)
	add_child(node)
	kite_nodes.append(node)
	kite_meshes.append(mesh)
	var line := ImmediateMesh.new()
	line_meshes.append(line)
	var line_instance := MeshInstance3D.new()
	line_instance.name = "Line%02d" % index
	line_instance.mesh = line
	add_child(line_instance)
	if index == 0:
		player = node

func _draw_kite_geometry(mesh: ImmediateMesh) -> void:
	var top := Vector3(0, 1.45, 0)
	var right := Vector3(1.2, 0, 0)
	var bottom := Vector3(0, -1.32, 0)
	var left := Vector3(-1.2, 0, 0)
	var center := Vector3(0, 0, 0.12)
	mesh.surface_add_vertex(top); mesh.surface_add_vertex(right); mesh.surface_add_vertex(center)
	mesh.surface_add_vertex(top); mesh.surface_add_vertex(center); mesh.surface_add_vertex(left)
	mesh.surface_add_vertex(left); mesh.surface_add_vertex(center); mesh.surface_add_vertex(bottom)
	mesh.surface_add_vertex(center); mesh.surface_add_vertex(right); mesh.surface_add_vertex(bottom)
	mesh.surface_add_vertex(Vector3(-0.035, 1.3, 0.28)); mesh.surface_add_vertex(Vector3(0.035, 1.3, 0.28)); mesh.surface_add_vertex(Vector3(0.035, -1.15, 0.28))
	mesh.surface_add_vertex(Vector3(-0.035, 1.3, 0.28)); mesh.surface_add_vertex(Vector3(0.035, -1.15, 0.28)); mesh.surface_add_vertex(Vector3(-0.035, -1.15, 0.28))

func _start_game() -> void:
	if started:
		return
	started = true
	start_panel.visible = false
	banner.text = "VENTO: leitura boa · aproxime sua linha do rival e pressione CORTAR"
	toast_time = 5.0

func _process(delta: float) -> void:
	if not started or paused or finished:
		return
	elapsed += delta
	attack_cooldown = max(0.0, attack_cooldown - delta)
	toast_time = max(0.0, toast_time - delta)
	wind = Vector3(0.75 + sin(elapsed * 0.42) * 0.5, 0.0, -0.3 + cos(elapsed * 0.31) * 0.45)
	wind_strength = clamp(0.68 + sin(elapsed * 0.8) * 0.2, 0.35, 1.0)
	_update_player(delta)
	_update_rivals(delta)
	_update_visuals()
	_update_hud()
	_check_end()

func _update_player(delta: float) -> void:
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D): input_dir.x += 1.0
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S): input_dir.y += 1.0
	var target := drag_target
	if input_dir.length() > 0.05:
		target = kites[0].pos + Vector3(input_dir.x, 0.0, input_dir.y) * 5.8
	var pos: Vector3 = kites[0].pos
	var force := (target - pos) * 3.7 + wind * wind_strength * 1.45
	kites[0].vel = kites[0].vel.lerp(force, clamp(delta * 4.2, 0.0, 1.0))
	kites[0].pos += kites[0].vel * delta
	kites[0].pos.x = clamp(kites[0].pos.x, -ARENA_X, ARENA_X)
	kites[0].pos.z = clamp(kites[0].pos.z, -ARENA_Z, ARENA_Z)
	kites[0].pos.y = 6.0 + sin(elapsed * 1.5) * 0.35 + abs(kites[0].vel.length()) * 0.05

func _update_rivals(delta: float) -> void:
	for i in range(1, KITE_COUNT):
		if not kites[i].alive:
			continue
		var p: Vector3 = kites[i].pos
		var phase: float = kites[i].phase
		var radius := 6.5 + i * 0.55
		var orbit := Vector3(cos(elapsed * (0.34 + i * 0.035) + phase) * radius, 6.8 + sin(elapsed * 0.8 + phase) * 1.5, sin(elapsed * (0.38 + i * 0.025) + phase) * 7.0)
		var chase: Vector3 = (kites[0].pos - p) * (0.12 if i % 2 == 0 else 0.07)
		kites[i].vel = kites[i].vel.lerp((orbit - p) * 0.8 + wind * 0.32 + chase, clamp(delta * 2.2, 0.0, 1.0))
		kites[i].pos += kites[i].vel * delta
		kites[i].pos.x = clamp(kites[i].pos.x, -ARENA_X, ARENA_X)
		kites[i].pos.z = clamp(kites[i].pos.z, -ARENA_Z, ARENA_Z)
		kites[i].pos.y = clamp(kites[i].pos.y, 4.0, 11.0)

func _update_visuals() -> void:
	for i in range(KITE_COUNT):
		var node := kite_nodes[i]
		if i > 0 and not kites[i].alive:
			node.visible = false
			continue
		node.visible = true
		node.position = kites[i].pos
		node.rotation = Vector3(0.0, sin(elapsed * 1.8 + i) * 0.14, -kites[i].vel.x * 0.035)
		_update_line(i)
	if slash_mesh != null:
		_update_slash()

func _update_line(index: int) -> void:
	var mesh := line_meshes[index]
	mesh.clear_surfaces()
	var origin := Vector3(0.0, 0.0, 0.0)
	var end: Vector3 = kites[index].pos
	var tension: float = kites[index].tension
	if index == 0:
		tension = clamp(0.35 + kites[index].vel.length() * 0.04, 0.0, 1.0)
	var line_color: Color = Color("#ffe9a8") if index == 0 else kites[index].color.lightened(0.2)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat(line_color, 0.0, 0.0, true))
	for strand in range(3):
		var offset := Vector3((strand - 1) * 0.055, 0.0, (strand - 1) * 0.035)
		var sag := Vector3(0.0, -1.0 - tension * 0.4, 0.0)
		mesh.surface_add_vertex(origin + offset)
		mesh.surface_add_vertex(origin.lerp(end, 0.5) + sag + offset)
		mesh.surface_add_vertex(origin.lerp(end, 0.5) + sag + offset)
		mesh.surface_add_vertex(end + offset)
	mesh.surface_end()
	if index == 0:
		var enemy := _nearest_enemy(8.5)
		if enemy >= 0:
			mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(1.0, 0.36, 0.28, 0.85), 0.0, 0.0, true))
			mesh.surface_add_vertex(end)
			mesh.surface_add_vertex(kites[enemy].pos)
			mesh.surface_end()

func _update_slash() -> void:
	if attack_cooldown <= 0.0:
		slash_instance.visible = false
		return
	var target := _nearest_enemy(8.5)
	if target < 0:
		slash_instance.visible = false
		return
	slash_instance.visible = true
	slash_mesh.clear_surfaces()
	slash_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(1.0, 0.92, 0.46, 0.95), 0.0, 0.0, true))
	var a: Vector3 = kites[0].pos
	var b: Vector3 = kites[target].pos
	var mid := a.lerp(b, 0.5)
	var side := Vector3(-(b - a).z, 0.0, (b - a).x).normalized()
	slash_mesh.surface_add_vertex(mid - side * 1.2 + Vector3(0, 0.6, 0)); slash_mesh.surface_add_vertex(mid + side * 1.2 + Vector3(0, -0.6, 0))
	slash_mesh.surface_end()

func _attack() -> void:
	if not started or paused or finished or attack_cooldown > 0.0:
		return
	var target := _nearest_enemy(8.5)
	if target < 0:
		banner.text = "CORTEI NO VAZIO · aproxime uma linha rival"
		toast_time = 2.0
		return
	attack_cooldown = 0.55
	var distance: float = kites[0].pos.distance_to(kites[target].pos)
	var chance: float = clampf(1.0 - distance / 8.5, 0.08, 0.92)
	if rng.randf() < chance:
		kites[target].alive = false
		score += 100 + combo * 25
		combo += 1
		banner.text = "LINHA CORTADA · %s · +%d" % [kites[target].style, 100 + (combo - 1) * 25]
		toast_time = 3.0
	else:
		combo = 0
		kites[0].tension = min(1.0, kites[0].tension + 0.14)
		banner.text = "A LINHA ESCAPOU · leia a rajada e tente de novo"
		toast_time = 2.0

func _nearest_enemy(max_distance: float) -> int:
	var best := -1
	var best_distance := max_distance
	for i in range(1, KITE_COUNT):
		if not kites[i].alive:
			continue
		var distance: float = kites[0].pos.distance_to(kites[i].pos)
		if distance < best_distance:
			best_distance = distance
			best = i
	return best

func _check_end() -> void:
	var alive := 0
	for i in range(1, KITE_COUNT):
		if kites[i].alive: alive += 1
	if alive == 0:
		finished = true
		banner.text = "ARENA DOMINADA · %d pontos · pressione R para recomeçar" % score
	if kites[0].tension >= 0.98:
		finished = true
		banner.text = "SUA LINHA ROMPEU · pressione R para tentar outra vez"

func _update_hud() -> void:
	var alive := 0
	for i in range(1, KITE_COUNT):
		if kites[i].alive: alive += 1
	var tension: float = clamp(0.35 + kites[0].vel.length() * 0.04, 0.0, 1.0)
	hud.text = "PIPA VENTO 3D     PONTOS %04d     RIVAIS %d/5     VENTO %d%%     TENSÃO %d%%" % [score, alive, int(wind_strength * 100.0), int(tension * 100.0)]
	if toast_time <= 0.0 and not finished:
		banner.text = "LINHA MAIS PRÓXIMA: %s" % ("CORTE AGORA" if _nearest_enemy(8.5) >= 0 else "mova-se para buscar uma linha")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE:
			_attack()
		elif event.keycode == KEY_P:
			paused = not paused
			banner.text = "PAUSADO · pressione P para voltar" if paused else "VENTO RETOMADO"
		elif event.keycode == KEY_R:
			_reset_match()
			started = true
			start_panel.visible = false
		elif event.keycode == KEY_ESCAPE:
			paused = not paused
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pointer_down = event.pressed
		if event.pressed:
			var hit: Variant = _screen_to_arena(event.position)
			if hit != null: drag_target = hit
	if event is InputEventMouseMotion and pointer_down:
		var hit: Variant = _screen_to_arena(event.position)
		if hit != null: drag_target = hit
	if event is InputEventScreenTouch:
		pointer_down = event.pressed
		if event.pressed:
			var hit: Variant = _screen_to_arena(event.position)
			if hit != null: drag_target = hit
	if event is InputEventScreenDrag:
		var hit: Variant = _screen_to_arena(event.position)
		if hit != null: drag_target = hit

func _screen_to_arena(screen_position: Vector2) -> Variant:
	if camera == null:
		return null
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	var plane := Plane(Vector3.UP, PLAYER_Y)
	var hit: Variant = plane.intersects_ray(origin, direction)
	if hit == null:
		return null
	var point: Vector3 = hit
	point.x = clamp(point.x, -ARENA_X, ARENA_X)
	point.z = clamp(point.z, -ARENA_Z, ARENA_Z)
	point.y = PLAYER_Y
	return point

func _mat(color: Color, roughness: float, metallic: float, emission := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 0.99:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = roughness
	material.metallic = metallic
	if emission:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.6
	return material
