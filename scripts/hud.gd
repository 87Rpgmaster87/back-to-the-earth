extends CanvasLayer
## Touch HUD: floating virtual stick (left half), lamp + cycle buttons (right),
## clock, lamp status, message line.

signal lamp_pressed
signal cycle_pressed

const STICK_RADIUS := 40.0
const TEXT_COL := Color("c9bd9f")
const WARN_COL := Color("c79a52")

var root: Control
var stick_base: TextureRect
var stick_knob: TextureRect
var btn_lamp: TextureButton
var btn_cycle: TextureButton
var btn_full: Button
var clock_label: Label
var lamp_label: Label
var msg_label: Label
var msg_tween: Tween

var stick_index := -1
var stick_center := Vector2.ZERO
var stick_home := Vector2.ZERO


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	stick_base = _tex_rect(preload("res://art/ui_stick_base.png"))
	stick_knob = _tex_rect(preload("res://art/ui_stick_knob.png"))
	stick_base.modulate.a = 0.55
	stick_knob.modulate.a = 0.55

	btn_lamp = _button(preload("res://art/ui_btn_lamp.png"))
	btn_lamp.pressed.connect(func() -> void: lamp_pressed.emit())
	btn_cycle = _button(preload("res://art/ui_btn_cycle.png"))
	btn_cycle.pressed.connect(func() -> void: cycle_pressed.emit())
	btn_cycle.scale = Vector2(0.75, 0.75)

	btn_full = Button.new()
	btn_full.text = "Vollbild"
	btn_full.focus_mode = Control.FOCUS_NONE
	btn_full.add_theme_font_size_override("font_size", 9)
	btn_full.modulate = Color(1, 1, 1, 0.7)
	btn_full.visible = OS.has_feature("web")
	btn_full.pressed.connect(_toggle_fullscreen)
	root.add_child(btn_full)

	clock_label = _label(10, TEXT_COL)
	lamp_label = _label(9, WARN_COL)
	lamp_label.text = ""
	msg_label = _label(10, TEXT_COL)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.modulate.a = 0.0

	Game.message.connect(show_message)
	Game.lamp_changed.connect(_on_lamp)
	get_viewport().size_changed.connect(_layout)
	_layout()


func _tex_rect(tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.size = tex.get_size()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _button(tex: Texture2D) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex
	b.focus_mode = Control.FOCUS_NONE
	b.modulate = Color(1, 1, 1, 0.8)
	root.add_child(b)
	return b


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	stick_home = Vector2(72, vp.y - 72)
	if stick_index == -1:
		_place_stick(stick_home, Vector2.ZERO)
	btn_lamp.position = Vector2(vp.x - 76, vp.y - 80)
	btn_cycle.position = Vector2(vp.x - 60, vp.y - 136)
	btn_full.position = Vector2(vp.x - 64, 8)
	clock_label.position = Vector2(10, 8)
	lamp_label.position = Vector2(10, 22)
	msg_label.position = Vector2(vp.x * 0.2, vp.y - 54)
	msg_label.size = Vector2(vp.x * 0.6, 40)


func _place_stick(center: Vector2, knob_off: Vector2) -> void:
	stick_base.position = center - stick_base.size / 2.0
	stick_knob.position = center + knob_off - stick_knob.size / 2.0


func _process(_delta: float) -> void:
	clock_label.text = Game.clock_text()


func _input(event: InputEvent) -> void:
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and stick_index == -1 and t.position.x < vp.x * 0.45:
			stick_index = t.index
			stick_center = t.position
			stick_base.modulate.a = 0.85
			stick_knob.modulate.a = 0.95
			_place_stick(stick_center, Vector2.ZERO)
		elif not t.pressed and t.index == stick_index:
			_release_stick()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == stick_index:
			var off := (d.position - stick_center).limit_length(STICK_RADIUS)
			Game.stick_vector = off / STICK_RADIUS
			_place_stick(stick_center, off)


func _release_stick() -> void:
	stick_index = -1
	Game.stick_vector = Vector2.ZERO
	stick_base.modulate.a = 0.55
	stick_knob.modulate.a = 0.55
	_place_stick(stick_home, Vector2.ZERO)


func _on_lamp(on: bool) -> void:
	lamp_label.text = "LAMPE AN – du bist sichtbar" if on else ""
	btn_lamp.modulate = Color(1.0, 0.9, 0.7, 1.0) if on else Color(1, 1, 1, 0.8)


func show_message(text: String) -> void:
	msg_label.text = text
	if msg_tween:
		msg_tween.kill()
	msg_tween = create_tween()
	msg_tween.tween_property(msg_label, "modulate:a", 1.0, 0.4)
	msg_tween.tween_interval(4.5)
	msg_tween.tween_property(msg_label, "modulate:a", 0.0, 1.2)


func _toggle_fullscreen() -> void:
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
