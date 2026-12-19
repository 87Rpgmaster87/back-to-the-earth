extends Control
## Start menu: title screen (new game, expert mode, fullscreen) -> crew selection (4 of 20).

const Crew := preload("res://scripts/crew.gd")
const SHEET := preload("res://art/player.png")
const ROBOT := preload("res://art/robot.png")
const GROUND := preload("res://art/ground.png")
const ROOF := preload("res://art/ship_roof.png")
const TEXT_COL := Color("c9bd9f")
const DIM_COL := Color("8c8370")
const WARN_COL := Color("c79a52")
const RED_COL := Color("b5584a")
const PANEL_COL := Color(0.086, 0.075, 0.063, 0.92)
const PICK := 4

var title_box: Control
var crew_box: Control
var expert_btn: Button
var cards: Array[Button] = []
var chosen: Array[int] = []
var detail_name: Label
var detail_text: Label
var count_label: Label
var go_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop()
	title_box = Control.new()
	title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(title_box)
	crew_box = Control.new()
	crew_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	crew_box.visible = false
	add_child(crew_box)
	_build_title()
	_build_crew()
	if "--shots" in OS.get_cmdline_user_args():
		_run_shots()


# ------------------------------------------------------------------ helpers
func _label(parent: Control, text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	parent.add_child(l)
	return l


func _style(bg: Color, border: Color, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_content_margin_all(4)
	return s


func _button(parent: Control, text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT_COL)
	b.add_theme_color_override("font_hover_color", Color("e0d6bc"))
	b.add_theme_color_override("font_pressed_color", WARN_COL)
	b.add_theme_stylebox_override("normal", _style(PANEL_COL, Color("5a5446")))
	b.add_theme_stylebox_override("hover", _style(Color(0.15, 0.13, 0.1, 0.95), WARN_COL))
	b.add_theme_stylebox_override("pressed", _style(Color(0.2, 0.16, 0.11, 0.95), WARN_COL))
	parent.add_child(b)
	return b


func _backdrop() -> void:
	var g := TextureRect.new()
	var at := AtlasTexture.new()
	at.atlas = GROUND
	at.region = Rect2(704, 440, 640, 360)
	g.texture = at
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	g.modulate = Color(0.32, 0.3, 0.28)
	add_child(g)
	var roof := TextureRect.new()
	roof.texture = ROOF
	roof.position = Vector2(128, 70)
	roof.modulate = Color(0.45, 0.42, 0.4)
	add_child(roof)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.02, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)


# ------------------------------------------------------------------ title
func _build_title() -> void:
	var t := _label(title_box, "BACK TO THE EARTH", 30, TEXT_COL)
	t.position = Vector2(0, 54)
	t.size = Vector2(640, 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(title_box, "Abgestürzt. Dschungel. Nacht kommt. Viel Glück.", 10, DIM_COL)
	sub.position = Vector2(0, 96)
	sub.size = Vector2(640, 16)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var b_new := _button(title_box, "Neues Spiel", 14)
	b_new.position = Vector2(230, 150)
	b_new.size = Vector2(180, 32)
	b_new.pressed.connect(func() -> void:
		title_box.visible = false
		crew_box.visible = true)

	expert_btn = _button(title_box, "", 11)
	expert_btn.position = Vector2(230, 192)
	expert_btn.size = Vector2(180, 26)
	expert_btn.pressed.connect(func() -> void:
		Game.expert_mode = not Game.expert_mode
		_update_expert())
	_update_expert()
	var hint := _label(title_box, "Experten-Modus: Beim Absturz kann es schon\nVerletzte oder Tote in der Crew geben.", 8, DIM_COL)
	hint.position = Vector2(0, 222)
	hint.size = Vector2(640, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var b_full := _button(title_box, "Vollbild", 10)
	b_full.position = Vector2(270, 262)
	b_full.size = Vector2(100, 22)
	b_full.visible = OS.has_feature("web")
	b_full.pressed.connect(func() -> void:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN))
	var ver := _label(title_box, "Prototyp · Tot ist tot.", 8, DIM_COL)
	ver.position = Vector2(8, 344)


func _update_expert() -> void:
	expert_btn.text = "Experten-Modus: %s" % ("AN" if Game.expert_mode else "AUS")
	expert_btn.add_theme_color_override("font_color", RED_COL if Game.expert_mode else TEXT_COL)


# ------------------------------------------------------------------ crew selection
func _portrait(tint: Color, small: bool) -> TextureRect:
	var at := AtlasTexture.new()
	at.atlas = SHEET
	at.region = Rect2(0, 0, 128, 128)
	var r := TextureRect.new()
	r.texture = at
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.size = Vector2(36, 36) * (0.75 if small else 1.0)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _build_crew() -> void:
	var head := _label(crew_box, "Wähle deine Crew (4 von 20) · der Roboter kommt sowieso mit", 11, TEXT_COL)
	head.position = Vector2(10, 6)
	var cw := 120.0
	var ch := 50.0
	for i in Crew.ROSTER.size():
		var c: Array = Crew.ROSTER[i]
		var b := _button(crew_box, "", 8)
		b.position = Vector2(10 + (i % 5) * (cw + 4), 26 + (i / 5) * (ch + 4))
		b.size = Vector2(cw, ch)
		var kid: bool = c[1] == "Kind"
		var p := _portrait(c[5], kid)
		p.position = Vector2(2, 7) + (Vector2(4, 8) if kid else Vector2.ZERO)
		b.add_child(p)
		var n := _label(b, c[0], 8, TEXT_COL)
		n.position = Vector2(38, 8)
		n.size = Vector2(cw - 40, 12)
		n.clip_text = true
		var r := _label(b, c[1], 8, DIM_COL)
		r.position = Vector2(38, 24)
		b.pressed.connect(_toggle.bind(i))
		b.mouse_entered.connect(_show_detail.bind(i))
		cards.append(b)

	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(PANEL_COL, Color("5a5446")))
	panel.position = Vector2(10, 244)
	panel.size = Vector2(496, 70)
	crew_box.add_child(panel)
	detail_name = _label(panel, "", 11, WARN_COL)
	detail_name.position = Vector2(8, 4)
	detail_text = _label(panel, "Tippe auf eine Karte, um sie zu wählen.", 9, TEXT_COL)
	detail_text.position = Vector2(8, 22)

	var robo := TextureRect.new()
	var ra := AtlasTexture.new()
	ra.atlas = ROBOT
	ra.region = Rect2(0, 0, 48, 48)
	robo.texture = ra
	robo.position = Vector2(536, 246)
	robo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	crew_box.add_child(robo)
	var rl := _label(crew_box, "Roboter\n(immer dabei)", 8, DIM_COL)
	rl.position = Vector2(518, 292)
	rl.size = Vector2(84, 24)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var back := _button(crew_box, "Zurück", 10)
	back.position = Vector2(10, 322)
	back.size = Vector2(90, 28)
	back.pressed.connect(func() -> void:
		crew_box.visible = false
		title_box.visible = true)
	count_label = _label(crew_box, "", 10, TEXT_COL)
	count_label.position = Vector2(220, 328)
	go_btn = _button(crew_box, "Absturz überleben ›", 11)
	go_btn.position = Vector2(470, 322)
	go_btn.size = Vector2(160, 28)
	go_btn.pressed.connect(_start_game)
	_refresh()


func _show_detail(i: int) -> void:
	var c: Array = Crew.ROSTER[i]
	detail_name.text = "%s · %s" % [c[0], c[1]]
	detail_text.text = "Stärke: %s\nSchwäche: %s\nEigenart: %s" % [c[2], c[3], c[4]]


func _toggle(i: int) -> void:
	_show_detail(i)
	if i in chosen:
		chosen.erase(i)
	elif chosen.size() < PICK:
		chosen.append(i)
	_refresh()


func _refresh() -> void:
	for i in cards.size():
		var sel := i in chosen
		var b := cards[i]
		var border := WARN_COL if sel else Color("5a5446")
		b.add_theme_stylebox_override("normal", _style(Color(0.2, 0.16, 0.11, 0.95) if sel else PANEL_COL, border, 2 if sel else 1))
	count_label.text = "Gewählt: %d / %d" % [chosen.size(), PICK]
	go_btn.disabled = chosen.size() != PICK
	go_btn.modulate.a = 1.0 if chosen.size() == PICK else 0.4


func _start_game() -> void:
	if chosen.size() != PICK:
		return
	Game.start_run(chosen)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


# ------------------------------------------------------------------ CI screenshots
func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("shot saved: ", name)


func _run_shots() -> void:
	Game.expert_mode = true
	_update_expert()
	await _shot("0a_menue_titel")
	title_box.visible = false
	crew_box.visible = true
	for i in [0, 5, 10, 17]:
		_toggle(i)
	_show_detail(17)
	await _shot("0b_menue_crew")
	_start_game()
