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
var scroll: ScrollContainer
var slot_labels: Array[Label] = []
var count_label: Label
var go_btn: Button
var drag_y := 0.0
var dragging := false
var drag_index := -1
var swallow_click := false
var rotate_hint: Control
var asked_full := false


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
	_build_rotate_hint()
	if OS.has_feature("web"):
		# once fullscreen, keep the phone in landscape
		JavaScriptBridge.eval("document.addEventListener('fullscreenchange',function(){if(document.fullscreenElement&&screen.orientation&&screen.orientation.lock){screen.orientation.lock('landscape').catch(function(){});}});", true)
	get_viewport().size_changed.connect(_check_portrait)
	_check_portrait()
	if "--shots" in OS.get_cmdline_user_args():
		_run_shots()


# ------------------------------------------------------------------ phone handling
func _build_rotate_hint() -> void:
	rotate_hint = ColorRect.new()
	(rotate_hint as ColorRect).color = Color(0.05, 0.045, 0.04, 0.97)
	rotate_hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rotate_hint)
	var l := _label(rotate_hint, "Bitte das Handy quer drehen.\n\nTippen startet Vollbild.", 16, TEXT_COL)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _check_portrait() -> void:
	var vp := get_viewport().get_visible_rect().size
	rotate_hint.visible = vp.y > vp.x


func _input(event: InputEvent) -> void:
	# first tap on the phone: fullscreen (the browser only allows it on a tap)
	if OS.has_feature("web") and not asked_full and event is InputEventScreenTouch and event.pressed:
		asked_full = true
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# finger-drag scrolling of the crew list (buttons would eat the drag otherwise)
	if not crew_box.visible:
		return
	var rect := Rect2(scroll.global_position, scroll.size)
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and rect.has_point(t.position) and drag_index == -1:
			drag_index = t.index
			drag_y = 0.0
			dragging = false
			swallow_click = false
		elif not t.pressed and t.index == drag_index:
			drag_index = -1
			swallow_click = dragging
			dragging = false
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == drag_index:
			drag_y += d.relative.y
			if absf(drag_y) > 8.0:
				dragging = true
			if dragging:
				scroll.scroll_vertical = int(scroll.scroll_vertical - d.relative.y)
				get_viewport().set_input_as_handled()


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

	if Game.has_save():
		var b_cont := _button(title_box, "Weiterspielen · Tag %d" % Game.save_day(), 12)
		b_cont.position = Vector2(230, 118)
		b_cont.size = Vector2(180, 26)
		b_cont.pressed.connect(func() -> void:
			if Game.load_run():
				get_tree().change_scene_to_file("res://scenes/main.tscn"))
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
	var head := _label(crew_box, "Wähle deine Crew (4 von 20)", 12, TEXT_COL)
	head.position = Vector2(12, 6)

	scroll = ScrollContainer.new()
	scroll.position = Vector2(10, 28)
	scroll.size = Vector2(452, 326)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	crew_box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.custom_minimum_size = Vector2(440, 0)
	scroll.add_child(list)
	for i in Crew.ROSTER.size():
		var c: Array = Crew.ROSTER[i]
		var b := _button(list, "", 8)
		b.custom_minimum_size = Vector2(440, 74)
		var kid: bool = c[1] == "Kind"
		var p := _portrait(c[5], kid)
		p.size = Vector2(56, 56) * (0.75 if kid else 1.0)
		p.position = Vector2(4, 9) + (Vector2(7, 14) if kid else Vector2.ZERO)
		b.add_child(p)
		var n := _label(b, "%s · %s" % [c[0], c[1]], 11, TEXT_COL)
		n.position = Vector2(66, 4)
		var al := _label(b, "Eigenart: %s" % c[4], 9, WARN_COL)
		al.position = Vector2(66, 21)
		var t := _label(b, "Stärke: %s\nSchwäche: %s" % [c[2], c[3]], 8, DIM_COL)
		t.position = Vector2(66, 37)
		t.size = Vector2(368, 34)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_toggle.bind(i))
		cards.append(b)

	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", _style(PANEL_COL, Color("5a5446")))
	panel.position = Vector2(472, 28)
	panel.size = Vector2(158, 254)
	crew_box.add_child(panel)
	var ph := _label(panel, "Deine Crew", 11, WARN_COL)
	ph.position = Vector2(8, 4)
	for k in PICK:
		var sl := _label(panel, "", 9, TEXT_COL)
		sl.position = Vector2(8, 26 + k * 34)
		sl.size = Vector2(144, 30)
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slot_labels.append(sl)
	var robo := TextureRect.new()
	var ra := AtlasTexture.new()
	ra.atlas = ROBOT
	ra.region = Rect2(0, 0, 48, 48)
	robo.texture = ra
	robo.position = Vector2(8, 170)
	robo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	panel.add_child(robo)
	var rl := _label(panel, "+ Roboter", 9, DIM_COL)
	rl.position = Vector2(60, 186)
	count_label = _label(panel, "", 9, DIM_COL)
	count_label.position = Vector2(8, 228)

	go_btn = _button(crew_box, "Absturz überleben ›", 10)
	go_btn.position = Vector2(472, 290)
	go_btn.size = Vector2(158, 30)
	go_btn.pressed.connect(_start_game)
	var back := _button(crew_box, "Zurück", 9)
	back.position = Vector2(472, 326)
	back.size = Vector2(158, 24)
	back.pressed.connect(func() -> void:
		crew_box.visible = false
		title_box.visible = true)
	_refresh()


func _toggle(i: int) -> void:
	if swallow_click:
		swallow_click = false
		return
	if i in chosen:
		chosen.erase(i)
	elif chosen.size() < PICK:
		chosen.append(i)
	_refresh()


func _refresh() -> void:
	for i in cards.size():
		var sel := i in chosen
		var border := WARN_COL if sel else Color("5a5446")
		cards[i].add_theme_stylebox_override("normal", _style(Color(0.2, 0.16, 0.11, 0.95) if sel else PANEL_COL, border, 2 if sel else 1))
	for k in PICK:
		if k < chosen.size():
			var c: Array = Crew.ROSTER[chosen[k]]
			slot_labels[k].text = "%d. %s\n    %s%s" % [k + 1, c[0], c[1], "  (Spielfigur)" if k == 0 else ""]
			slot_labels[k].add_theme_color_override("font_color", TEXT_COL)
		else:
			slot_labels[k].text = "%d. –" % (k + 1)
			slot_labels[k].add_theme_color_override("font_color", DIM_COL)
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
	await _shot("0b_menue_crew")
	scroll.scroll_vertical = 700
	await _shot("0c_menue_crew_gescrollt")
	_start_game()
