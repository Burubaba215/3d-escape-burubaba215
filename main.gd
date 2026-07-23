extends Node3D

const TARGET_RALLIES := 10
const NAVY := Color("#111827")
const CYAN := Color("#22D3EE")
const PINK := Color("#FB7185")
const CREAM := Color("#FFF7E8")

var ball: MeshInstance3D
var player_paddle: Node3D
var opponent_paddle: Node3D
var rally_label: Label
var instruction_label: Label
var status_label: Label
var progress_bar: ProgressBar
var start_layer: Control
var result_layer: Control
var result_title: Label
var result_body: Label
var japanese_font: Font

var game_started := false
var game_finished := false
var waiting_to_serve := true
var ball_from_player := true
var flight := 0.0
var flight_duration := 0.86
var rallies := 0
var can_hit := false
var paddle_anim := 0.0
var opponent_anim := 0.0
var miss_anim := 0.0
var bounce_announced := false


func _ready() -> void:
	japanese_font = load("res://assets/NotoSansCJKjp-Regular.otf") as Font
	build_world()
	build_ui()
	get_viewport().size_changed.connect(update_safe_layout)
	update_safe_layout()


func material(color: Color, roughness := 0.7, metallic := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func add_box(parent: Node, position_: Vector3, size_: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size_
	mesh_instance.mesh = mesh
	mesh_instance.position = position_
	mesh_instance.material_override = material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func add_cylinder(parent: Node, position_: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = position_
	mesh_instance.material_override = material(color)
	parent.add_child(mesh_instance)
	return mesh_instance


func build_world() -> void:
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0B1020")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#C7D2FE")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment_node.environment = environment
	add_child(environment_node)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-48, -28, 0)
	key_light.light_color = Color("#FFF3D6")
	key_light.light_energy = 1.45
	key_light.shadow_enabled = true
	add_child(key_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(0, 4.8, -2.5)
	rim_light.light_color = CYAN
	rim_light.light_energy = 7.0
	rim_light.omni_range = 9.0
	add_child(rim_light)

	# Stylized late-night sports floor and neon back wall.
	add_box(self, Vector3(0, -0.12, 0), Vector3(12, 0.24, 15), Color("#171D2E"))
	add_box(self, Vector3(0, 3.1, -6.4), Vector3(12, 6.2, 0.25), Color("#20263A"))
	for x in [-4.5, -1.5, 1.5, 4.5]:
		var strip := add_box(self, Vector3(x, 3.0, -6.22), Vector3(0.07, 4.8, 0.08), CYAN)
		strip.material_override = material(CYAN, 0.25)

	# Table and markings.
	add_box(self, Vector3(0, 1.02, -0.45), Vector3(4.3, 0.16, 7.0), Color("#087F8C"))
	add_box(self, Vector3(0, 1.115, -0.45), Vector3(0.035, 0.02, 6.85), CREAM)
	for x in [-2.07, 2.07]:
		add_box(self, Vector3(x, 1.115, -0.45), Vector3(0.035, 0.02, 6.85), CREAM)
	for z in [-3.82, 2.92]:
		add_box(self, Vector3(0, 1.115, z), Vector3(4.15, 0.02, 0.035), CREAM)
	for x in [-1.75, 1.75]:
		for z in [-2.9, 2.0]:
			add_box(self, Vector3(x, 0.48, z), Vector3(0.16, 1.0, 0.16), Color("#273043"))

	# Net.
	add_box(self, Vector3(0, 1.43, -0.45), Vector3(4.65, 0.6, 0.045), Color("#DDE7F2"))
	for x in [-2.3, 2.3]:
		add_cylinder(self, Vector3(x, 1.45, -0.45), 0.045, 0.78, Color("#E5E7EB"))

	player_paddle = make_paddle(Vector3(0.9, 1.44, 3.18), PINK, 18.0)
	opponent_paddle = make_paddle(Vector3(-0.8, 1.6, -4.12), CYAN, -18.0)
	build_opponent()

	ball = MeshInstance3D.new()
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = 0.105
	ball_mesh.height = 0.21
	ball.mesh = ball_mesh
	ball.material_override = material(Color.WHITE, 0.25)
	add_child(ball)
	ball.position = Vector3(0.75, 1.45, 2.72)

	var camera := Camera3D.new()
	camera.position = Vector3(0, 4.35, 7.8)
	camera.rotation_degrees = Vector3(-17.5, 0, 0)
	camera.fov = 50.0
	camera.current = true
	add_child(camera)


func make_paddle(position_: Vector3, color: Color, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.position = position_
	root.rotation_degrees.y = yaw
	add_child(root)
	var face := add_cylinder(root, Vector3(0, 0.18, 0), 0.35, 0.08, color)
	face.rotation_degrees.x = 90
	var handle := add_box(root, Vector3(0, -0.28, 0), Vector3(0.16, 0.55, 0.12), Color("#C08457"))
	handle.rotation_degrees.z = 4
	return root


func build_opponent() -> void:
	var person := Node3D.new()
	person.position = Vector3(0, 0, -4.95)
	add_child(person)
	add_cylinder(person, Vector3(0, 1.85, 0), 0.42, 1.45, Color("#394867"))
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.31
	sphere.height = 0.62
	head.mesh = sphere
	head.position = Vector3(0, 2.85, 0)
	head.material_override = material(Color("#F2C7A5"))
	person.add_child(head)
	add_box(person, Vector3(-0.24, 0.72, 0), Vector3(0.28, 1.25, 0.34), Color("#1F2937"))
	add_box(person, Vector3(0.24, 0.72, 0), Vector3(0.28, 1.25, 0.34), Color("#1F2937"))


func ui_label(text_: String, size_: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text_
	label.add_theme_font_override("font", japanese_font)
	label.add_theme_font_size_override("font_size", size_)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label


func style_button(button: Button) -> void:
	button.add_theme_font_override("font", japanese_font)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", NAVY)
	button.add_theme_color_override("font_hover_color", NAVY)
	button.custom_minimum_size = Vector2(280, 64)
	button.focus_mode = Control.FOCUS_NONE
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#FDE68A")
	normal.set_corner_radius_all(22)
	normal.content_margin_left = 28
	normal.content_margin_right = 28
	button.add_theme_stylebox_override("normal", normal)
	var pressed := normal.duplicate()
	pressed.bg_color = Color("#FBBF24")
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover", pressed)


func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(root)

	var top_shade := ColorRect.new()
	top_shade.color = Color(0.02, 0.04, 0.09, 0.72)
	top_shade.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_shade.size.y = 128
	top_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_shade)

	var eyebrow := ui_label("AFTER HOURS TABLE TENNIS", 15, CYAN)
	eyebrow.position = Vector2(24, 17)
	top_shade.add_child(eyebrow)
	rally_label = ui_label("ラリー  0 / 10", 32, CREAM)
	rally_label.position = Vector2(24, 43)
	top_shade.add_child(rally_label)
	progress_bar = ProgressBar.new()
	progress_bar.position = Vector2(24, 92)
	progress_bar.size = Vector2(360, 12)
	progress_bar.max_value = TARGET_RALLIES
	progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(1, 1, 1, 0.16)
	bar_bg.set_corner_radius_all(6)
	progress_bar.add_theme_stylebox_override("background", bar_bg)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = PINK
	bar_fill.set_corner_radius_all(6)
	progress_bar.add_theme_stylebox_override("fill", bar_fill)
	top_shade.add_child(progress_bar)

	status_label = ui_label("", 22, Color.WHITE)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.set_anchors_preset(Control.PRESET_CENTER)
	status_label.position = Vector2(-300, -205)
	status_label.size = Vector2(600, 50)
	root.add_child(status_label)

	instruction_label = ui_label("画面をタップしてサーブ", 24, CREAM)
	instruction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instruction_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	instruction_label.position = Vector2(-320, -84)
	instruction_label.size = Vector2(640, 50)
	root.add_child(instruction_label)

	var tap_ring := Panel.new()
	tap_ring.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tap_ring.position = Vector2(-34, -145)
	tap_ring.size = Vector2(68, 68)
	tap_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(1, 1, 1, 0.08)
	ring_style.border_color = Color(1, 1, 1, 0.65)
	ring_style.set_border_width_all(2)
	ring_style.set_corner_radius_all(34)
	tap_ring.add_theme_stylebox_override("panel", ring_style)
	root.add_child(tap_ring)
	var tap_text := ui_label("TAP", 15, Color.WHITE)
	tap_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tap_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap_ring.add_child(tap_text)

	start_layer = make_modal(root, "接待卓球", "夜のアフターは、つまんない接待卓球ぐらいにしとけ。\n\n飛んできたボールをタップで返そう。\n10本ラリーが続けばクリア！", "卓球をはじめる")
	start_layer.get_node("Card/Content/Button").pressed.connect(start_game)
	result_layer = make_modal(root, "", "", "もう一度")
	result_layer.visible = false
	result_title = result_layer.get_node("Card/Content/Title")
	result_body = result_layer.get_node("Card/Content/Body")
	result_layer.get_node("Card/Content/Button").pressed.connect(reset_game)


func make_modal(parent: Control, title_text: String, body_text: String, button_text: String) -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(layer)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.035, 0.08, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(dim)
	var card := PanelContainer.new()
	card.name = "Card"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.position = Vector2(-270, -235)
	card.size = Vector2(540, 470)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color("#171E31")
	card_style.border_color = Color(CYAN, 0.7)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(28)
	card_style.set_content_margin_all(32)
	card.add_theme_stylebox_override("panel", card_style)
	layer.add_child(card)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 22)
	card.add_child(content)
	var kicker := ui_label("NIGHT SPORTS CLUB", 14, CYAN)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(kicker)
	var title := ui_label(title_text, 44, CREAM)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	var line := HSeparator.new()
	line.modulate = Color(CYAN, 0.5)
	content.add_child(line)
	var body := ui_label(body_text, 21, Color("#E5E7EB"))
	body.name = "Body"
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(430, 150)
	content.add_child(body)
	var button := Button.new()
	button.name = "Button"
	button.text = button_text
	style_button(button)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(button)
	return layer


func update_safe_layout() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor: float = clamp(min(viewport_size.x / 720.0, viewport_size.y / 900.0), 0.72, 1.15)
	for layer in [start_layer, result_layer]:
		if layer:
			var card: Control = layer.get_node("Card")
			card.scale = Vector2.ONE * scale_factor
			card.pivot_offset = card.size * 0.5


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		handle_tap()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		handle_tap()


func start_game() -> void:
	start_layer.visible = false
	game_started = true
	waiting_to_serve = true
	instruction_label.text = "画面をタップしてサーブ"
	status_label.text = "10本続けよう"


func reset_game() -> void:
	result_layer.visible = false
	game_finished = false
	game_started = true
	waiting_to_serve = true
	rallies = 0
	flight = 0.0
	progress_bar.value = 0
	rally_label.text = "ラリー  0 / 10"
	status_label.text = "10本続けよう"
	instruction_label.text = "画面をタップしてサーブ"
	ball.visible = true
	ball.position = Vector3(0.75, 1.45, 2.72)


func handle_tap() -> void:
	if not game_started or game_finished:
		return
	if waiting_to_serve:
		waiting_to_serve = false
		ball_from_player = true
		flight = 0.0
		bounce_announced = false
		paddle_anim = 1.0
		status_label.text = "サーブ！"
		instruction_label.text = "ボールが手前に来たらタップ"
		return
	if not ball_from_player and can_hit:
		rallies += 1
		progress_bar.value = rallies
		rally_label.text = "ラリー  %d / %d" % [rallies, TARGET_RALLIES]
		paddle_anim = 1.0
		if rallies >= TARGET_RALLIES:
			complete_game()
		else:
			ball_from_player = true
			flight = 0.0
			bounce_announced = false
			can_hit = false
			status_label.text = ["ナイス！", "いい返球！", "その調子！"][rallies % 3]
	elif not ball_from_player:
		status_label.text = "まだ早い！"


func _process(delta: float) -> void:
	if paddle_anim > 0.0:
		paddle_anim = maxf(0.0, paddle_anim - delta * 4.8)
		player_paddle.rotation_degrees.z = -55.0 * sin(paddle_anim * PI)
	else:
		player_paddle.rotation_degrees.z = 0
	if opponent_anim > 0.0:
		opponent_anim = maxf(0.0, opponent_anim - delta * 4.8)
		opponent_paddle.rotation_degrees.z = 50.0 * sin(opponent_anim * PI)
	else:
		opponent_paddle.rotation_degrees.z = 0
	if not game_started or game_finished or waiting_to_serve:
		return

	flight += delta / flight_duration
	var start: Vector3
	var bounce: Vector3
	var finish: Vector3
	if ball_from_player:
		start = Vector3(0.82, 1.42, 2.75)
		bounce = Vector3(-0.42, 1.22, -2.25)
		finish = Vector3(-0.72, 1.55, -3.85)
	else:
		start = Vector3(-0.72, 1.55, -3.85)
		bounce = Vector3(0.38, 1.22, 1.65)
		finish = Vector3(0.82, 1.42, 2.75)
	var t := clampf(flight, 0.0, 1.0)
	# A legal return lands once on the receiver's side before reaching the paddle.
	const BOUNCE_TIME := 0.72
	if t < BOUNCE_TIME:
		var approach_t := t / BOUNCE_TIME
		ball.position = start.lerp(bounce, approach_t)
		ball.position.y += sin(approach_t * PI) * 1.35
	else:
		var rebound_t := (t - BOUNCE_TIME) / (1.0 - BOUNCE_TIME)
		ball.position = bounce.lerp(finish, rebound_t)
		ball.position.y += sin(rebound_t * PI) * 0.48
		if not bounce_announced:
			bounce_announced = true
			status_label.text = "ワンバウンド！"
	ball.rotation.x += delta * 12.0
	ball.rotation.z += delta * 8.0

	if not ball_from_player:
		can_hit = t >= BOUNCE_TIME
		if can_hit:
			instruction_label.text = "いま！ タップ！"
			status_label.text = "●"
	if flight >= 1.0:
		if ball_from_player:
			ball_from_player = false
			flight = 0.0
			bounce_announced = false
			opponent_anim = 1.0
			status_label.text = "相手が返した！"
		else:
			fail_game()


func complete_game() -> void:
	game_finished = true
	can_hit = false
	ball.visible = false
	status_label.text = ""
	instruction_label.text = ""
	result_title.text = "10本ラリー成立！"
	result_body.text = "接待卓球、これにて終了。\n\n夜のアフターは、つまんない卓球ぐらいが\nちょうどいい。ちゃんと帰ろう。"
	result_layer.get_node("Card/Content/Button").text = "もう一度"
	result_layer.visible = true


func fail_game() -> void:
	game_finished = true
	can_hit = false
	ball.visible = false
	status_label.text = ""
	instruction_label.text = ""
	result_title.text = "%d本で終了" % rallies
	result_body.text = "ボールが手前まで来てからタップしよう。\n\nあと少し。10本ラリーを目指して再挑戦！"
	result_layer.get_node("Card/Content/Button").text = "再挑戦する"
	result_layer.visible = true
