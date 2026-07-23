extends Node3D

const RED := Color("#e74b4b")
const BLUE := Color("#4387f4")
const YELLOW := Color("#f1c84b")
const GREEN := Color("#4dbd72")

var camera: Camera3D
var player: CharacterBody3D
var japanese_font: Font
var message: Label
var prompt: Label
var objective: Label
var inventory: HBoxContainer
var overlay: Control
var lock_panel: PanelContainer
var ending: ColorRect
var digits := [0, 0, 0, 0]
var digit_labels: Array[Label] = []
var red_found := false
var cup_taken := false
var blue_found := false
var cup_placed := false
var yellow_found := false
var sheet_taken := false
var green_found := false
var lock_open := false
var message_timer := 0.0
var head_bob := 0.0
var touch_directions := {"left": false, "right": false, "up": false, "down": false}
var touch_look := {"left": false, "right": false, "up": false, "down": false}
var look_touch_id := -1
var mobile_controls: Control

func _ready() -> void:
	japanese_font = load("res://assets/NotoSansCJKjp-Regular.otf") as Font
	build_world()
	build_ui()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_message("部屋に閉じ込められた。4色の謎を解いて、扉を開けよう。", 4.5)

func mat(color: Color, roughness := 0.75, emission := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if emission != Color.BLACK:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 1.4
	return m

func box(name_: String, pos: Vector3, size: Vector3, color: Color, parent: Node = self, action := "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name_
	body.position = pos
	var mesh := MeshInstance3D.new()
	var shape_mesh := BoxMesh.new()
	shape_mesh.size = size
	mesh.mesh = shape_mesh
	mesh.material_override = mat(color)
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	if action != "": body.set_meta("action", action)
	parent.add_child(body)
	return body

func cylinder(name_: String, pos: Vector3, radius: float, height: float, color: Color, action := "", rotation := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name_
	body.position = pos
	body.rotation = rotation
	var mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	mesh.mesh = cm
	mesh.material_override = mat(color)
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)
	if action != "": body.set_meta("action", action)
	add_child(body)
	return body

func label_3d(text_: String, pos: Vector3, color: Color, size := 64, parent: Node = self) -> Label3D:
	var l := Label3D.new()
	l.text = text_
	l.position = pos
	l.font_size = size
	l.font = japanese_font
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color(0.03, 0.03, 0.04, 0.9)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(l)
	return l

func build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#171b24")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#b8c7dd")
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	# Room: 10 x 8 metres, door on north wall.
	box("Floor", Vector3(0, -0.15, 0), Vector3(10, 0.3, 8), Color("#6d5d50"))
	box("Ceiling", Vector3(0, 3.8, 0), Vector3(10, 0.2, 8), Color("#d7d1c3"))
	box("WestWall", Vector3(-5, 1.85, 0), Vector3(0.2, 4, 8), Color("#b9b09f"))
	box("EastWall", Vector3(5, 1.85, 0), Vector3(0.2, 4, 8), Color("#b9b09f"))
	box("SouthWall", Vector3(0, 1.85, 4), Vector3(10, 4, 0.2), Color("#c5bcaa"))
	box("NorthWall", Vector3(0, 1.85, -4), Vector3(10, 4, 0.2), Color("#c5bcaa"))
	# Door and lock.
	box("Door", Vector3(0, 1.5, -3.83), Vector3(2.2, 3, 0.18), Color("#453329"), self, "door")
	box("Lock", Vector3(0.72, 1.45, -3.66), Vector3(0.34, 0.55, 0.22), Color("#292d34"), self, "lock")
	for i in 4:
		box("LockColor%d" % i, Vector3(0.63 + i * 0.06, 1.48, -3.53), Vector3(0.045, 0.28, 0.04), [RED, BLUE, YELLOW, GREEN][i])
	# Green film peeking under door.
	box("GreenSheet", Vector3(-0.45, 0.025, -3.55), Vector3(0.72, 0.025, 0.5), Color(0.15, 0.9, 0.35, 0.65), self, "sheet")
	# Clock on west wall, facing into room.
	cylinder("Clock", Vector3(-4.82, 2.45, -1.35), 0.58, 0.12, RED, "clock", Vector3(0, 0, PI / 2))
	var clock_face := label_3d("●\n8:00", Vector3(-4.69, 2.45, -1.35), Color.WHITE, 48)
	clock_face.rotation_degrees = Vector3(0, 90, 0)
	# Table and clue objects.
	box("TableTop", Vector3(2.1, 1.05, 0.45), Vector3(3.2, 0.18, 1.65), Color("#765039"))
	for x in [0.75, 3.45]:
		for z in [-0.15, 1.05]: box("TableLeg", Vector3(x, 0.5, z), Vector3(0.16, 1, 0.16), Color("#4e3427"))
	cylinder("Cup", Vector3(1.25, 1.34, 0.55), 0.18, 0.48, Color("#8ccae0"), "cup")
	cylinder("YellowMark", Vector3(2.4, 1.16, 0.35), 0.35, 0.025, YELLOW, "yellow_mark")
	var memo := box("Memo", Vector3(3.2, 1.18, 0.35), Vector3(0.75, 0.025, 0.65), Color("#eee5ce"), self, "memo")
	memo.rotation.y = -0.1
	var memo_text := label_3d("7月 ■ 日\n海開きの日", Vector3(3.2, 1.21, 0.35), Color("#263238"), 23)
	memo_text.rotation_degrees = Vector3(-90, 0, 0)
	box("LampBase", Vector3(2.35, 1.3, 1.0), Vector3(0.55, 0.1, 0.35), Color("#272a30"))
	box("LampStem", Vector3(2.35, 1.75, 1.0), Vector3(0.08, 0.9, 0.08), Color("#272a30"))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(2.35, 2.25, 0.75)
	lamp.light_color = Color("#ffe3a3")
	lamp.light_energy = 2.8
	lamp.omni_range = 4.5
	lamp.shadow_enabled = true
	add_child(lamp)
	# Wallpaper patch for pouring water.
	box("Wallpaper", Vector3(4.83, 1.8, -1.6), Vector3(0.08, 1.45, 1.55), Color("#9eadad"), self, "wallpaper")
	var water_hint := label_3d("〰", Vector3(4.73, 1.8, -1.6), BLUE, 90)
	water_hint.rotation_degrees = Vector3(0, -90, 0)
	# Player.
	player = CharacterBody3D.new()
	player.position = Vector3(0, 0.05, 2.1)
	var player_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.7
	player_shape.shape = capsule
	player_shape.position.y = 0.85
	player.add_child(player_shape)
	camera = Camera3D.new()
	camera.position.y = 1.55
	camera.current = true
	player.add_child(camera)
	add_child(player)

func ui_label(text_: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text_
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

func build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var japanese_theme := Theme.new()
	japanese_theme.default_font = japanese_font
	ui.theme = japanese_theme
	canvas.add_child(ui)
	objective = ui_label("目的：4色の数字を集めて脱出する", 20, Color("#f6e9c8"))
	objective.position = Vector2(24, 20)
	ui.add_child(objective)
	inventory = HBoxContainer.new()
	inventory.position = Vector2(24, 55)
	inventory.add_theme_constant_override("separation", 8)
	ui.add_child(inventory)
	refresh_inventory()
	var cross := ui_label("＋", 25, Color(1, 1, 1, 0.72))
	cross.set_anchors_preset(Control.PRESET_CENTER)
	cross.position = Vector2(-11, -16)
	ui.add_child(cross)
	prompt = ui_label("", 20, Color("#ffffff"))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.position = Vector2(-300, -95)
	prompt.size = Vector2(600, 40)
	ui.add_child(prompt)
	message = ui_label("", 22, Color("#ffe9b5"))
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	message.position = Vector2(-440, -175)
	message.size = Vector2(880, 65)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ui.add_child(message)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.visible = false
	ui.add_child(overlay)
	build_lock_panel()
	build_ending(ui)
	build_mobile_controls(ui)

func mobile_button(text_: String, position_: Vector2, size_: Vector2) -> Button:
	var button := Button.new()
	button.text = text_
	button.position = position_
	button.size = size_
	button.add_theme_font_size_override("font_size", 28)
	button.modulate = Color(1, 1, 1, 0.72)
	button.focus_mode = Control.FOCUS_NONE
	return button

func build_mobile_controls(ui: Control) -> void:
	mobile_controls = Control.new()
	mobile_controls.name = "MobileControls"
	mobile_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mobile_controls.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(mobile_controls)
	# Left-side directional pad. Anchoring keeps it in place on phones and tablets.
	var pad := Control.new()
	pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pad.position = Vector2(22, -230)
	pad.size = Vector2(210, 210)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mobile_controls.add_child(pad)
	var move_title := ui_label("移動", 16, Color(1, 1, 1, 0.8))
	move_title.position = Vector2(85, -25)
	pad.add_child(move_title)
	var specs := [
		["▲", Vector2(70, 0), "up"],
		["◀", Vector2(0, 70), "left"],
		["▶", Vector2(140, 70), "right"],
		["▼", Vector2(70, 140), "down"]
	]
	for spec in specs:
		var button := mobile_button(spec[0], spec[1], Vector2(68, 68))
		button.button_down.connect(set_touch_direction.bind(spec[2], true))
		button.button_up.connect(set_touch_direction.bind(spec[2], false))
		pad.add_child(button)
	# Right-side view pad. These buttons complement swipe/drag camera control.
	var view_pad := Control.new()
	view_pad.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	view_pad.position = Vector2(-232, -230)
	view_pad.size = Vector2(210, 210)
	view_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mobile_controls.add_child(view_pad)
	var view_title := ui_label("視点", 16, Color(1, 1, 1, 0.8))
	view_title.position = Vector2(85, -25)
	view_pad.add_child(view_title)
	for spec in specs:
		var view_button := mobile_button(spec[0], spec[1], Vector2(68, 68))
		view_button.button_down.connect(set_touch_look.bind(spec[2], true))
		view_button.button_up.connect(set_touch_look.bind(spec[2], false))
		view_pad.add_child(view_button)
	var action := mobile_button("調べる", Vector2.ZERO, Vector2(150, 70))
	action.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action.position = Vector2(-75, -92)
	action.add_theme_font_size_override("font_size", 22)
	action.button_down.connect(touch_interact)
	mobile_controls.add_child(action)
	# Keep the controls visible on desktop too, so the mobile layout can be tested
	# with a mouse before exporting to a phone.
	mobile_controls.visible = true

func set_touch_direction(direction: String, active: bool) -> void:
	touch_directions[direction] = active

func set_touch_look(direction: String, active: bool) -> void:
	touch_look[direction] = active

func touch_interact() -> void:
	if not overlay.visible and not ending.visible:
		interact()

func refresh_inventory() -> void:
	for c in inventory.get_children(): c.queue_free()
	var clues := [["赤 %s" % ("8" if red_found else "?"), RED, red_found], ["青 %s" % ("3" if blue_found else "?"), BLUE, blue_found], ["黄 %s" % ("9" if yellow_found else "?"), YELLOW, yellow_found], ["緑 %s" % ("4" if green_found else "?"), GREEN, green_found]]
	for clue in clues:
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(clue[1], 0.26 if clue[2] else 0.12)
		sb.border_color = clue[1]
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", sb)
		panel.add_child(ui_label(clue[0], 18, clue[1]))
		inventory.add_child(panel)
	if cup_taken and not cup_placed:
		inventory.add_child(ui_label("　所持：水入りコップ", 17, Color("#aeeaff")))
	if sheet_taken and not green_found:
		inventory.add_child(ui_label("　所持：緑の透明シート", 17, Color("#9dffb5")))

func build_lock_panel() -> void:
	lock_panel = PanelContainer.new()
	lock_panel.set_anchors_preset(Control.PRESET_CENTER)
	lock_panel.position = Vector2(-285, -235)
	lock_panel.size = Vector2(570, 470)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#20242c")
	style.border_color = Color("#727985")
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(28)
	lock_panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(lock_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	lock_panel.add_child(v)
	var title := ui_label("4色の南京錠", 30, Color("#fff2cc"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var hint := ui_label("赤・青・黄・緑の数字を合わせる", 17, Color("#bac1cc"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for i in 4:
		var col := VBoxContainer.new()
		var up := Button.new()
		up.text = "▲"
		up.custom_minimum_size = Vector2(85, 42)
		up.pressed.connect(change_digit.bind(i, 1))
		col.add_child(up)
		var d := ui_label("0", 52, [RED, BLUE, YELLOW, GREEN][i])
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.custom_minimum_size = Vector2(85, 70)
		digit_labels.append(d)
		col.add_child(d)
		var down := Button.new()
		down.text = "▼"
		down.custom_minimum_size = Vector2(85, 42)
		down.pressed.connect(change_digit.bind(i, -1))
		col.add_child(down)
		row.add_child(col)
	var open_btn := Button.new()
	open_btn.text = "南京錠を開ける"
	open_btn.custom_minimum_size.y = 52
	open_btn.pressed.connect(try_unlock)
	v.add_child(open_btn)
	var close_btn := Button.new()
	close_btn.text = "戻る"
	close_btn.pressed.connect(close_overlay)
	v.add_child(close_btn)

func build_ending(ui: Control) -> void:
	ending = ColorRect.new()
	ending.color = Color("#101820")
	ending.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending.visible = false
	ending.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.add_child(ending)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.position = Vector2(-360, -180)
	v.size = Vector2(720, 360)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	ending.add_child(v)
	var title := ui_label("脱 出 成 功！", 58, Color("#ffe08a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var body := ui_label("南京錠が開いた。\n扉の向こうから、まぶしい光が差し込んでいる。", 24, Color.WHITE)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(body)
	var code := ui_label("RED 8　BLUE 3　YELLOW 9　GREEN 4", 19, Color("#cbd5df"))
	code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(code)
	var again := Button.new()
	again.text = "もう一度遊ぶ"
	again.custom_minimum_size = Vector2(250, 52)
	again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	again.pressed.connect(func(): get_tree().reload_current_scene())
	v.add_child(again)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not overlay.visible and not ending.visible:
		interact()
	if event is InputEventScreenTouch and not overlay.visible and not ending.visible:
		if event.pressed and event.position.x > get_viewport().get_visible_rect().size.x * 0.42:
			look_touch_id = event.index
		elif not event.pressed and event.index == look_touch_id:
			look_touch_id = -1
	if event is InputEventScreenDrag and event.index == look_touch_id and not overlay.visible and not ending.visible:
		player.rotate_y(-event.relative.x * 0.005)
		camera.rotation.x = clamp(camera.rotation.x - event.relative.y * 0.005, -1.25, 1.25)

func _physics_process(delta: float) -> void:
	if message_timer > 0:
		message_timer -= delta
		if message_timer <= 0: message.text = ""
	if overlay.visible or ending.visible:
		player.velocity = Vector3.ZERO
		return
	var look_x := (1.0 if touch_look["right"] else 0.0) - (1.0 if touch_look["left"] else 0.0)
	var look_y := (1.0 if touch_look["down"] else 0.0) - (1.0 if touch_look["up"] else 0.0)
	if look_x != 0.0:
		player.rotate_y(-look_x * 1.65 * delta)
	if look_y != 0.0:
		camera.rotation.x = clamp(camera.rotation.x - look_y * 1.35 * delta, -1.25, 1.25)
	var touch_input := Vector2(
		(1.0 if touch_directions["right"] else 0.0) - (1.0 if touch_directions["left"] else 0.0),
		(1.0 if touch_directions["down"] else 0.0) - (1.0 if touch_directions["up"] else 0.0)
	).normalized()
	var input := touch_input
	var direction := (player.transform.basis * Vector3(input.x, 0, input.y)).normalized()
	player.velocity.x = direction.x * 3.2
	player.velocity.z = direction.z * 3.2
	if not player.is_on_floor(): player.velocity.y -= 16.0 * delta
	else: player.velocity.y = 0
	player.move_and_slide()
	if direction.length() > 0.1:
		head_bob += delta * 9.0
		camera.position.y = 1.55 + sin(head_bob) * 0.025
	update_prompt()

func ray_target() -> Object:
	var from := camera.global_position
	var to := from + -camera.global_transform.basis.z * 3.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") if not hit.is_empty() else null

func update_prompt() -> void:
	var target := ray_target()
	if target and target.has_meta("action"):
		var names := {"clock":"赤い時計を調べる", "cup":"水入りコップを取る", "wallpaper":"壁紙を調べる", "yellow_mark":"黄色い印を調べる", "sheet":"扉の下を調べる", "memo":"メモを読む", "lock":"南京錠を操作する", "door":"扉を調べる"}
		prompt.text = "[ E ]  " + names.get(target.get_meta("action"), "調べる")
	else: prompt.text = ""

func interact() -> void:
	var target := ray_target()
	if not target or not target.has_meta("action"): return
	match str(target.get_meta("action")):
		"clock":
			if not red_found:
				red_found = true
				refresh_inventory()
			show_message("赤い縁の時計は8時で止まっている。　赤 ＝ 8", 4)
		"cup":
			if not cup_taken:
				cup_taken = true
				target.call_deferred("queue_free")
				show_message("水の入ったコップを手に入れた。どこかに使えそうだ。", 3.5)
				refresh_inventory()
		"wallpaper":
			if not cup_taken: show_message("少し変色した壁紙だ。水のような跡がある。", 3)
			elif not blue_found:
				blue_found = true
				var n := label_3d("3", Vector3(4.7, 1.82, -1.6), BLUE, 130)
				n.rotation_degrees = Vector3(0, -90, 0)
				show_message("水をかけると数字が浮かび上がった！　青 ＝ 3", 4)
				refresh_inventory()
			else: show_message("水で浮かんだ青い数字は「3」だ。", 2.5)
		"yellow_mark":
			if not cup_taken: show_message("黄色い丸印。何かをここに置くようだ。", 3)
			elif not cup_placed:
				cup_placed = true
				cylinder("PlacedCup", Vector3(2.4, 1.43, 0.35), 0.18, 0.48, Color("#8ccae0"))
				show_message("コップを印の上に置いた。光に当てながら、もう一度調べよう。", 4)
				refresh_inventory()
			elif not yellow_found:
				yellow_found = true
				var n := label_3d("9", Vector3(2.4, 1.19, -0.35), YELLOW, 120)
				n.rotation_degrees = Vector3(-90, 0, 0)
				show_message("コップを回す。6に見えた影は、正しい角度では9だ！　黄 ＝ 9", 4.5)
				refresh_inventory()
			else: show_message("正しい角度から見た影は「9」だ。", 2.5)
		"sheet":
			if not sheet_taken:
				sheet_taken = true
				target.call_deferred("queue_free")
				show_message("扉の下から、緑色の透明シートを引き抜いた。", 3.5)
				refresh_inventory()
		"memo":
			if not sheet_taken: show_message("『7月 ■ 日。海開きの日だ。』緑の四角だけ読めない。", 4)
			elif not green_found:
				green_found = true
				show_message("緑のシートを重ねると隠された数字が現れた！　緑 ＝ 4", 4)
				refresh_inventory()
			else: show_message("『7月4日。海開きの日だ。』　緑 ＝ 4", 3)
		"lock": open_lock()
		"door":
			if lock_open: finish_game()
			else: show_message("扉には4桁の南京錠。色の順は、赤・青・黄・緑。", 3.5)

func show_message(text_: String, duration := 3.0) -> void:
	message.text = text_
	message_timer = duration

func open_lock() -> void:
	overlay.visible = true
	if mobile_controls: mobile_controls.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_overlay() -> void:
	overlay.visible = false
	if mobile_controls: mobile_controls.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func change_digit(index: int, amount: int) -> void:
	digits[index] = posmod(digits[index] + amount, 10)
	digit_labels[index].text = str(digits[index])

func try_unlock() -> void:
	if digits == [8, 3, 9, 4]:
		lock_open = true
		close_overlay()
		show_message("カチッ！ 南京錠が開いた。扉を調べよう。", 4)
		objective.text = "目的：開いた扉から脱出する"
	else:
		var hint := "まだ開かない。部屋の4つの謎を確認しよう。"
		if blue_found and yellow_found and green_found: hint = "番号が違うようだ。色の順を確かめよう。"
		show_message(hint, 3)

func finish_game() -> void:
	ending.visible = true
	if mobile_controls: mobile_controls.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
