extends CanvasLayer
## Dialogue window: big portraits, lines that advance by themselves (time keeps running),
## and choices that change moral and relationships. If you hesitate too long, that is a
## choice too.
##
## A scene is a Dictionary:
##   {"lines": [[who, text], ...], "choices": [{"text": String, "fx": {...}, "reply": [[who, text], ...]}, ...]}
## who: "P" player, "R" robot, "A"/"B" crewmates picked for the scene, or a roster index.
## fx: {"moral": int, "rel_a": int, "rel_b": int, "rel_all": int, "mood_a": int, "mood_all": int}

const Crew := preload("res://scripts/crew.gd")
const SHEET := preload("res://art/player.png")
const ROBOT := preload("res://art/robot.png")
const TEXT_COL := Color("e3d9bf")
const DIM_COL := Color("8c8370")
const WARN_COL := Color("c79a52")
const PANEL := Color(0.07, 0.06, 0.05, 0.93)
const LINE_TIME := 3.4
const DECIDE_TIME := 14.0

signal finished(scene_id: String)

var main: Node
var root: Control
var box: Panel
var portrait_l: TextureRect
var portrait_r: TextureRect
var name_l: Label
var name_r: Label
var text: Label
var choice_box: VBoxContainer
var timer_bar: ColorRect
var queue: Array = []
var scene: Dictionary = {}
var scene_id := ""
var cast := {}
var line_t := 0.0
var decide_t := 0.0
var choosing := false
var played := {}


func _ready() -> void:
	layer = 15
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	box = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PANEL
	st.border_color = Color("5a5446")
	st.set_border_width_all(1)
	box.add_theme_stylebox_override("panel", st)
	root.add_child(box)
	portrait_l = _portrait_rect()
	portrait_r = _portrait_rect()
	portrait_r.flip_h = true
	name_l = _label(12, WARN_COL)
	name_r = _label(12, WARN_COL)
	name_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text = _label(13, TEXT_COL)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 4)
	box.add_child(choice_box)
	timer_bar = ColorRect.new()
	timer_bar.color = WARN_COL
	box.add_child(timer_bar)
	visible = false
	get_viewport().size_changed.connect(_layout)
	_layout()


func _portrait_rect() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(t)
	return t


func _label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return l


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := 118.0
	# keep clear of the stick (left) and the action/lamp buttons (right column)
	var left := 140.0
	var right := vp.x - 150.0
	var w := minf(right - left, 460.0)
	box.position = Vector2(left + (right - left - w) * 0.5, vp.y - h - 8)
	box.size = Vector2(w, h)
	# portraits sit on top of the box corners, like busts leaning in
	portrait_l.size = Vector2(76, 76)
	portrait_l.position = Vector2(box.position.x - 6, box.position.y - 72)
	portrait_r.size = Vector2(76, 76)
	portrait_r.position = Vector2(box.position.x + box.size.x - 70, box.position.y - 72)
	name_l.position = Vector2(12, 6)
	name_r.position = Vector2(box.size.x - 212, 6)
	name_r.size = Vector2(200, 16)
	text.position = Vector2(12, 24)
	text.size = Vector2(box.size.x - 24, 40)
	choice_box.position = Vector2(12, 50)
	choice_box.size = Vector2(box.size.x - 24, 60)
	timer_bar.position = Vector2(0, box.size.y - 3)


# ------------------------------------------------------------------ portraits
static func portrait(who) -> Texture2D:
	if typeof(who) == TYPE_STRING and who == "R":
		var ra := AtlasTexture.new()
		ra.atlas = ROBOT
		ra.region = Rect2(0, 0, 48, 48)
		return ra
	var at := AtlasTexture.new()
	at.atlas = SHEET
	at.region = Rect2(24, 4, 80, 80)   # head + shoulders of the front frame
	return at


func _who_idx(who) -> int:
	if typeof(who) == TYPE_INT:
		return who
	if who == "P":
		var l := Game.leader()
		return int(l["idx"]) if not l.is_empty() else 0
	if cast.has(who):
		return int(cast[who])
	return -1


func _who_name(who) -> String:
	if typeof(who) == TYPE_STRING and who == "R":
		return "Roboter"
	var i := _who_idx(who)
	if i < 0:
		return "?"
	var n: String = Crew.ROSTER[i][0]
	return n + (" (du)" if typeof(who) == TYPE_STRING and who == "P" else "")


func _set_speaker(who) -> void:
	var left: bool = typeof(who) == TYPE_STRING and (who == "P")
	var rect := portrait_l if left else portrait_r
	var other := portrait_r if left else portrait_l
	rect.texture = portrait(who)
	var i := _who_idx(who)
	var tint := Color.WHITE
	if i >= 0 and not (typeof(who) == TYPE_STRING and who == "R"):
		tint = Crew.ROSTER[i][5]
	var kid := i == 17
	rect.modulate = tint
	rect.scale = Vector2(0.8, 0.8) if kid else Vector2.ONE
	rect.pivot_offset = Vector2(56, 112)
	rect.visible = true
	other.modulate = other.modulate.darkened(0.0)
	other.self_modulate = Color(0.45, 0.45, 0.45, 1)
	rect.self_modulate = Color.WHITE
	(name_l if left else name_r).text = _who_name(who)
	(name_r if left else name_l).text = ""


# ------------------------------------------------------------------ flow
func is_busy() -> bool:
	return visible


## Plays a scene. cast: {"A": roster idx, "B": roster idx}. once: only the first time.
func play(id: String, sc: Dictionary, c: Dictionary = {}, once := true) -> bool:
	if visible or (once and played.has(id)) or Game.dead:
		return false
	played[id] = true
	scene_id = id
	scene = sc
	cast = c
	queue = (sc.get("lines", []) as Array).duplicate()
	portrait_l.visible = false
	portrait_r.visible = false
	portrait_l.texture = null
	portrait_r.texture = null
	for ch in choice_box.get_children():
		ch.queue_free()
	choosing = false
	visible = true
	line_t = 0.0
	return true


func _process(delta: float) -> void:
	if not visible:
		return
	if choosing:
		decide_t -= delta
		timer_bar.size = Vector2(box.size.x * clampf(decide_t / DECIDE_TIME, 0, 1), 3)
		if decide_t <= 0.0:
			_choose(-1)
		return
	line_t -= delta
	if line_t > 0.0:
		return
	if queue.size() > 0:
		var l: Array = queue.pop_front()
		_set_speaker(l[0])
		text.text = _fill(l[1])
		line_t = LINE_TIME + l[1].length() * 0.02
		return
	if scene.has("choices") and not (scene["choices"] as Array).is_empty():
		_show_choices()
		scene = {}
		return
	visible = false
	finished.emit(scene_id)


func _fill(s: String) -> String:
	var out := s
	var lead := Game.leader()
	if not lead.is_empty():
		out = out.replace("{P}", String(Crew.ROSTER[int(lead["idx"])][0]).replace("Dr. ", "").replace("Bruder ", "").split(" ")[0])
	for k in ["A", "B"]:
		if cast.has(k):
			out = out.replace("{%s}" % k, String(Crew.ROSTER[int(cast[k])][0]).replace("Dr. ", "").replace("Bruder ", "").split(" ")[0])
	return out


var _choices: Array = []


func _show_choices() -> void:
	_choices = scene["choices"]
	_set_speaker("P")
	text.text = ""
	for i in _choices.size():
		var b := Button.new()
		b.text = "› " + _fill(_choices[i]["text"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_color_override("font_color", TEXT_COL)
		b.add_theme_color_override("font_hover_color", WARN_COL)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.12, 0.1, 0.95)
		sb.border_color = Color("5a5446")
		sb.set_border_width_all(1)
		sb.set_content_margin_all(3)
		for k in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(k, sb)
		b.custom_minimum_size = Vector2(0, 18)
		b.pressed.connect(_choose.bind(i))
		choice_box.add_child(b)
	text.position = Vector2(12, 24)
	choice_box.position = Vector2(12, 24)
	choosing = true
	decide_t = DECIDE_TIME


## i = -1: hesitated too long.
func _choose(i: int) -> void:
	choosing = false
	timer_bar.size = Vector2.ZERO
	for ch in choice_box.get_children():
		ch.queue_free()
	choice_box.position = Vector2(12, 50)
	if i < 0:
		apply_fx({"moral": -2, "rel_all": -1})
		queue = [["A" if cast.has("A") else "R", "...Na gut. Keine Antwort ist auch eine Antwort."]]
	else:
		var c: Dictionary = _choices[i]
		apply_fx(c.get("fx", {}))
		queue = (c.get("reply", []) as Array).duplicate()
	line_t = 0.0


func apply_fx(fx: Dictionary) -> void:
	var lead := Game.leader()
	var li: int = int(lead["idx"]) if not lead.is_empty() else -1
	Game.moral = clampi(Game.moral + int(fx.get("moral", 0)), 0, 100)
	for k in ["A", "B"]:
		var key: String = "rel_" + String(k).to_lower()
		if fx.has(key) and cast.has(k) and li >= 0:
			Game.change_rel(li, int(cast[k]), int(fx[key]))
		var mk: String = "mood_" + String(k).to_lower()
		if fx.has(mk) and cast.has(k):
			for c in Game.crew:
				if int(c["idx"]) == int(cast[k]):
					c["moral"] = clampi(int(c.get("moral", 65)) + int(fx[mk]), 0, 100)
	for c in Game.crew:
		if not c["alive"] or int(c["idx"]) == li:
			continue
		if fx.has("rel_all") and li >= 0:
			Game.change_rel(li, int(c["idx"]), int(fx["rel_all"]))
		if fx.has("mood_all"):
			c["moral"] = clampi(int(c.get("moral", 65)) + int(fx["mood_all"]), 0, 100)
	Game.stats_changed.emit()
