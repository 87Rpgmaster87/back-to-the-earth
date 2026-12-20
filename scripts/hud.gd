extends CanvasLayer
## Touch HUD: floating virtual stick (left half), lamp + cycle buttons (right),
## clock, lamp status, message line.

signal lamp_pressed
signal cycle_pressed
signal action_pressed
signal fell_pressed

const STICK_RADIUS := 40.0
const TEXT_COL := Color("c9bd9f")
const WARN_COL := Color("c79a52")

var root: Control
var stick_base: TextureRect
var stick_knob: TextureRect
var btn_lamp: TextureButton
var btn_cycle: TextureButton
var btn_full: Button
var btn_action: TextureButton
var prompt_label: Label
var scrap_label: Label
var health_label: Label
var tools_label: Label
var btn_bag: Button
var surv_label: Label
var bars := {}
var bleed_label: Label
const BAR_DEFS := [["health", "Leben", Color(0.72, 0.3, 0.26)], ["hunger", "Hunger", Color(0.66, 0.56, 0.3)], ["thirst", "Durst", Color(0.33, 0.52, 0.66)], ["oxygen", "O2", Color(0.38, 0.62, 0.58)], ["moral", "Moral", Color(0.55, 0.47, 0.7)]]
signal inventory_pressed
var camera: Camera2D
var touches := {}
var touch_moved := {}
var pinching := false
var pinch_d0 := 0.0
var pinch_z0 := 2.0
var btn_fast: Button
var rotate_hint: ColorRect
var btn_fell: TextureButton
var fell_label: Label
var death_panel: ColorRect
var hurt_vignette: TextureRect
var hurt_tween: Tween
var last_hp := 100
var death_label: Label
var bar_bg: ColorRect
var bar_fill: ColorRect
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
	btn_action = _button(preload("res://art/ui_btn_action.png"))
	btn_action.pressed.connect(func() -> void: action_pressed.emit())
	btn_action.scale = Vector2(0.9, 0.9)
	btn_fell = _button(preload("res://art/ui_btn_axe.png"))
	btn_fell.pressed.connect(func() -> void: fell_pressed.emit())
	btn_fell.scale = Vector2(0.75, 0.75)
	btn_fell.visible = false

	btn_full = Button.new()
	btn_full.text = "Vollbild"
	btn_full.focus_mode = Control.FOCUS_NONE
	btn_full.add_theme_font_size_override("font_size", 9)
	btn_full.modulate = Color(1, 1, 1, 0.7)
	btn_full.visible = OS.has_feature("web")
	btn_full.pressed.connect(_toggle_fullscreen)
	root.add_child(btn_full)

	clock_label = _label(12, TEXT_COL)
	lamp_label = _label(11, WARN_COL)
	lamp_label.text = ""
	msg_label = _label(12, TEXT_COL)
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.modulate.a = 0.0
	prompt_label = _label(11, TEXT_COL)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	scrap_label = _label(11, TEXT_COL)
	scrap_label.text = "Schrott: 0"
	bar_bg = ColorRect.new()
	bar_bg.color = Color(0.08, 0.07, 0.06, 0.8)
	bar_bg.size = Vector2(60, 4)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar_bg)
	bar_fill = ColorRect.new()
	bar_fill.color = Color("c79a52")
	bar_fill.size = Vector2(0, 4)
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(bar_fill)
	bar_bg.visible = false
	set_prompt("", false)
	Game.scrap_changed.connect(func(n: int) -> void: scrap_label.text = "Schrott: %d" % n)
	hurt_vignette = TextureRect.new()
	hurt_vignette.texture = preload("res://art/ui_hurt_vignette.png")
	hurt_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hurt_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	hurt_vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hurt_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_vignette.modulate.a = 0.0
	root.add_child(hurt_vignette)
	root.move_child(hurt_vignette, 0)
	last_hp = Game.health
	health_label = _label(11, TEXT_COL)
	tools_label = _label(11, TEXT_COL)
	tools_label.modulate.a = 0.8
	_on_tools()
	Game.tools_changed.connect(_on_tools)
	fell_label = _label(11, TEXT_COL)
	btn_bag = Button.new()
	btn_bag.text = "Rucksack"
	btn_bag.focus_mode = Control.FOCUS_NONE
	btn_bag.add_theme_font_size_override("font_size", 11)
	btn_bag.add_theme_color_override("font_color", TEXT_COL)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.09, 0.08, 0.07, 0.8)
	bs.border_color = Color("5a5446")
	bs.set_border_width_all(1)
	bs.set_content_margin_all(3)
	for st in ["normal", "hover", "pressed"]:
		btn_bag.add_theme_stylebox_override(st, bs)
	btn_bag.pressed.connect(func() -> void: inventory_pressed.emit())
	root.add_child(btn_bag)
	btn_fast = Button.new()
	btn_fast.focus_mode = Control.FOCUS_NONE
	btn_fast.add_theme_font_size_override("font_size", 11)
	btn_fast.add_theme_color_override("font_color", TEXT_COL)
	for st in ["normal", "hover", "pressed"]:
		btn_fast.add_theme_stylebox_override(st, bs)
	btn_fast.pressed.connect(func() -> void: Game.set_fast(not Game.fast))
	root.add_child(btn_fast)
	_on_fast(Game.fast)
	Game.fast_changed.connect(_on_fast)
	fell_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_on_health(Game.health)
	Game.health_changed.connect(_on_health)
	surv_label = _label(11, TEXT_COL)
	surv_label.visible = false
	health_label.visible = false
	for d in BAR_DEFS:
		var l := _label(9, TEXT_COL)
		l.text = d[1]
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.55)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bg)
		var fill := ColorRect.new()
		fill.color = d[2]
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.add_child(fill)
		bars[d[0]] = [l, bg, fill]
	bleed_label = _label(9, Color("d0503e"))
	bleed_label.text = "blutet"
	_on_stats()
	Game.stats_changed.connect(_on_stats)
	death_panel = ColorRect.new()
	death_panel.color = Color(0.03, 0.02, 0.02, 0.0)
	death_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_panel.visible = false
	root.add_child(death_panel)
	death_label = _label(14, Color("b5584a"))
	death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	death_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	death_label.visible = false

	rotate_hint = ColorRect.new()
	rotate_hint.color = Color(0.05, 0.045, 0.04, 0.97)
	root.add_child(rotate_hint)
	var rl := _label(16, TEXT_COL)
	rl.text = "Bitte das Handy quer drehen."
	rl.reparent(rotate_hint)
	rl.set_anchors_preset(Control.PRESET_FULL_RECT)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	btn_action.position = Vector2(vp.x - 136, vp.y - 66)
	prompt_label.position = Vector2(vp.x - 334, vp.y - 88)
	prompt_label.size = Vector2(240, 16)
	bar_bg.position = Vector2(vp.x - 150, vp.y - 70)
	var by := 42.0
	for d in BAR_DEFS:
		if bars.has(d[0]):
			var b: Array = bars[d[0]]
			(b[0] as Label).position = Vector2(10, by - 2)
			(b[1] as ColorRect).position = Vector2(48, by + 3)
			(b[1] as ColorRect).size = Vector2(72, 7)
		by += 13.0
	if bleed_label:
		bleed_label.position = Vector2(124, 40)
	scrap_label.position = Vector2(10, 42 + 13 * 5 + 2)
	health_label.position = Vector2(10, 59)
	if hurt_vignette:
		hurt_vignette.position = Vector2.ZERO
		hurt_vignette.size = vp
	tools_label.position = Vector2(10, 42 + 13 * 5 + 18)
	if surv_label:
		surv_label.position = Vector2(10, 93)
	if btn_fast:
		btn_fast.position = Vector2(vp.x - 150, 8)
		btn_fast.size = Vector2(80, 22)
	if rotate_hint:
		rotate_hint.size = vp
		rotate_hint.visible = vp.y > vp.x
	if btn_bag:
		btn_bag.position = Vector2(10, 42 + 13 * 5 + 38)
		btn_bag.size = Vector2(76, 22)
	btn_fell.position = Vector2(vp.x - 128, vp.y - 128)
	fell_label.position = Vector2(vp.x - 380, vp.y - 116)
	fell_label.size = Vector2(240, 16)
	if death_panel:
		death_panel.position = Vector2.ZERO
		death_panel.size = vp
		death_label.position = Vector2(vp.x * 0.15, vp.y * 0.3)
		death_label.size = Vector2(vp.x * 0.7, vp.y * 0.4)
	clock_label.position = Vector2(10, 8)
	lamp_label.position = Vector2(10, 25)
	msg_label.position = Vector2(vp.x * 0.15, vp.y - 60)
	msg_label.size = Vector2(vp.x * 0.7, 46)


func _place_stick(center: Vector2, knob_off: Vector2) -> void:
	stick_base.position = center - stick_base.size / 2.0
	stick_knob.position = center + knob_off - stick_knob.size / 2.0


func _process(_delta: float) -> void:
	clock_label.text = Game.clock_text()


func _on_fast(on: bool) -> void:
	btn_fast.text = "»» x4 läuft" if on else "» Zeitraffer"
	btn_fast.add_theme_color_override("font_color", WARN_COL if on else TEXT_COL)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and camera:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(camera.zoom.x * 1.1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(camera.zoom.x / 1.1)


func _set_zoom(z: float) -> void:
	z = clampf(z, 1.4, 3.2)
	camera.zoom = Vector2(z, z)
	Game.zoom = z


## Two-finger pinch zooms. Only counts once both fingers move apart/together,
## so holding the stick while tapping a button never zooms.
func _pinch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			touches[t.index] = t.position
			touch_moved[t.index] = false
			if touches.size() == 2:
				var ps := touches.values()
				pinch_d0 = (ps[0] as Vector2).distance_to(ps[1])
				pinch_z0 = camera.zoom.x if camera else 2.0
		else:
			touches.erase(t.index)
			touch_moved.erase(t.index)
			if touches.size() < 2:
				pinching = false
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if touches.has(d.index):
			touches[d.index] = d.position
			if d.relative.length() > 0.5:
				touch_moved[d.index] = true
		if touches.size() == 2 and camera:
			var ps := touches.values()
			var dist := (ps[0] as Vector2).distance_to(ps[1])
			var both := not touch_moved.values().has(false)
			if not pinching and both and absf(dist - pinch_d0) > 18.0:
				pinching = true
				if touches.has(stick_index):
					_release_stick()
			if pinching and pinch_d0 > 1.0:
				_set_zoom(pinch_z0 * dist / pinch_d0)


func _input(event: InputEvent) -> void:
	var vp := get_viewport().get_visible_rect().size
	_pinch(event)
	if pinching:
		return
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


func _on_stats() -> void:
	_update_bars()
	surv_label.text = "Hunger %d · Durst %d · O2 %d" % [int(Game.hunger), int(Game.thirst), int(Game.oxygen)]
	var low := minf(Game.hunger, minf(Game.thirst, Game.oxygen)) < 25.0
	surv_label.add_theme_color_override("font_color", WARN_COL if low else TEXT_COL)
	surv_label.modulate.a = 1.0 if low else 0.8


func _update_bars() -> void:
	if bars.is_empty():
		return
	var vals := {"health": Game.health, "hunger": Game.hunger, "thirst": Game.thirst, "oxygen": Game.oxygen, "moral": Game.moral}
	for k in vals:
		var v: float = clampf(float(vals[k]) / 100.0, 0.0, 1.0)
		var b: Array = bars[k]
		(b[2] as ColorRect).size = Vector2(72.0 * v, 7)
		(b[0] as Label).add_theme_color_override("font_color", WARN_COL if v < 0.25 else TEXT_COL)
	bleed_label.visible = Game.bleeding


func _on_tools() -> void:
	tools_label.text = "Werkzeug: " + ", ".join(PackedStringArray(Game.tools))


func set_fell_prompt(text: String, enabled: bool) -> void:
	fell_label.text = text
	fell_label.modulate.a = 1.0 if enabled else 0.55
	btn_fell.visible = text != ""
	btn_fell.modulate = Color(1, 1, 1, 0.9) if enabled else Color(1, 1, 1, 0.35)


func _on_health(hp: int) -> void:
	if hp < last_hp and hurt_vignette:
		flash_hurt(clampf((last_hp - hp) / 40.0, 0.5, 1.0))
	last_hp = hp
	_update_bars()
	health_label.text = "Gesundheit: %d" % hp + ("  · blutet" if Game.bleeding else "")
	health_label.add_theme_color_override("font_color", WARN_COL if hp < 40 else TEXT_COL)


## Injury: the screen edge flares a blurred dark red, then fades (stays faint while badly hurt).
func flash_hurt(strength: float) -> void:
	if hurt_tween:
		hurt_tween.kill()
	var rest := 0.35 if Game.health < 40 else (0.18 if Game.bleeding else 0.0)
	hurt_tween = create_tween()
	hurt_tween.tween_property(hurt_vignette, "modulate:a", strength, 0.12)
	hurt_tween.tween_property(hurt_vignette, "modulate:a", maxf(rest, strength * 0.5), 0.5)
	hurt_tween.tween_property(hurt_vignette, "modulate:a", rest, 1.4).set_trans(Tween.TRANS_SINE)


func show_death(reason: String) -> void:
	death_panel.visible = true
	death_label.visible = true
	death_label.text = "%s\n\nTot ist tot. Neuer Versuch, neues Glück." % reason
	var tw := create_tween()
	tw.tween_property(death_panel, "color:a", 0.85, 1.5)


func set_prompt(text: String, enabled: bool) -> void:
	prompt_label.text = text
	prompt_label.modulate.a = 1.0 if enabled else 0.55
	btn_action.modulate = Color(1, 1, 1, 0.9) if text != "" and enabled else Color(1, 1, 1, 0.3)


func set_progress(v: float) -> void:
	bar_bg.visible = v >= 0.0
	bar_fill.size.x = bar_bg.size.x * clampf(v, 0.0, 1.0)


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
