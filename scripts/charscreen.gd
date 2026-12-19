extends CanvasLayer
## Character screen: condition (injuries per body part, values) + backpack (12 slots).
## The game keeps running while it is open – time never stops.

const Items := preload("res://scripts/items.gd")
const Crew := preload("res://scripts/crew.gd")
const SHEET := preload("res://art/player.png")
const TEXT_COL := Color("c9bd9f")
const DIM_COL := Color("8c8370")
const WARN_COL := Color("c79a52")
const RED_COL := Color("b5584a")
const PANEL_COL := Color(0.086, 0.075, 0.063, 0.94)
const LINE_COL := Color("5a5446")
## marker positions on the 128px front frame (viewer's left = figure's right)
const PART_POS := {
	"Kopf": Vector2(64, 24), "Rumpf": Vector2(64, 58),
	"Rechter Arm": Vector2(38, 62), "Linker Arm": Vector2(90, 62),
	"Rechtes Bein": Vector2(54, 98), "Linkes Bein": Vector2(74, 98),
}
const BODY_SCALE := 1.45

var root: Control
var body_box: Control
var markers: Control
var inj_label: Label
var bars := {}
var slots: Array[Button] = []
var slot_keys: Array = []
var selected := ""
var det_name: Label
var det_text: Label
var btn_use: Button
var btn_drop: Button
var tint := Color.WHITE
var tab_entries: Array = []
var tabs: Array = []
var crew_panel: Panel
var crew_text: Label
var cur_tab := 0


func _ready() -> void:
	layer = 20
	visible = false
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)

	# tabs: player first, then the rest of the crew, then the robot
	var lead := Game.leader()
	tab_entries = []
	if not lead.is_empty():
		tab_entries.append(lead)
	for c in Game.crew:
		if lead.is_empty() or c["idx"] != lead["idx"]:
			tab_entries.append(c)
	tab_entries.append({"robot": true})
	for i in tab_entries.size():
		var e: Dictionary = tab_entries[i]
		var nm := "Roboter" if e.has("robot") else String(Crew.ROSTER[e["idx"]][0]).replace("Dr. ", "").replace("Bruder ", "").split(" ")[0]
		var t := _button(nm, 9)
		t.position = Vector2(12 + i * 84, 4)
		t.size = Vector2(80, 18)
		t.pressed.connect(show_tab.bind(i))
		tabs.append(t)
	var close := _button("Schließen", 9)
	close.position = Vector2(540, 4)
	close.size = Vector2(88, 18)
	close.pressed.connect(toggle)

	# --- left: condition
	var lp := _panel(Vector2(12, 26), Vector2(300, 326))
	_label(lp, "Zustand", 11, TEXT_COL).position = Vector2(8, 4)
	var sub := _label(lp, "", 8, DIM_COL)
	sub.position = Vector2(70, 7)
	if not lead.is_empty():
		var r: Array = Crew.ROSTER[lead["idx"]]
		sub.text = "%s · %s" % [r[0], r[1]]
		tint = r[5]
	body_box = Control.new()
	body_box.position = Vector2(0, 22)
	lp.add_child(body_box)
	var at := AtlasTexture.new()
	at.atlas = SHEET
	at.region = Rect2(0, 0, 128, 128)
	var fig := TextureRect.new()
	fig.texture = at
	fig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fig.size = Vector2(128, 128) * BODY_SCALE * 0.75
	fig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fig.modulate = tint
	body_box.add_child(fig)
	markers = Control.new()
	body_box.add_child(markers)
	inj_label = _label(lp, "", 8, TEXT_COL)
	inj_label.position = Vector2(150, 30)
	inj_label.size = Vector2(144, 120)
	inj_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var y := 178
	for b in [["Gesundheit", Color(0.59, 0.46, 0.31)], ["Moral", Color(0.46, 0.42, 0.57)],
			["Hunger", Color(0.5, 0.46, 0.31)], ["Durst", Color(0.33, 0.45, 0.55)],
			["Sauerstoff", Color(0.38, 0.5, 0.49)]]:
		var l := _label(lp, b[0], 8, TEXT_COL)
		l.position = Vector2(10, y)
		var bg := ColorRect.new()
		bg.color = Color(0.16, 0.14, 0.12)
		bg.position = Vector2(80, y + 3)
		bg.size = Vector2(150, 7)
		lp.add_child(bg)
		var fill := ColorRect.new()
		fill.color = b[1]
		fill.size = Vector2(0, 7)
		bg.add_child(fill)
		var v := _label(lp, "", 8, DIM_COL)
		v.position = Vector2(236, y)
		bars[b[0]] = [fill, v]
		y += 18
	var note := _label(lp, "Das Spiel läuft weiter, während das Menü offen ist.", 8, WARN_COL)
	note.position = Vector2(10, 306)

	# --- right: backpack
	var rp := _panel(Vector2(320, 26), Vector2(308, 326))
	var title := _label(rp, "", 11, TEXT_COL)
	title.position = Vector2(8, 4)
	title.name = "Title"
	for i in Game.INV_SLOTS:
		var b := _button("", 8, rp)
		b.position = Vector2(10 + (i % 4) * 73, 26 + (i / 4) * 64)
		b.size = Vector2(68, 60)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = false
		b.pressed.connect(_select.bind(i))
		var cnt := _label(b, "", 8, TEXT_COL)
		cnt.name = "Count"
		cnt.position = Vector2(4, 44)
		cnt.size = Vector2(60, 12)
		cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slots.append(b)
	var det := _panel(Vector2(10, 222), Vector2(288, 96), rp)
	det_name = _label(det, "", 10, WARN_COL)
	det_name.position = Vector2(8, 4)
	det_text = _label(det, "Tippe auf einen Gegenstand.", 8, TEXT_COL)
	det_text.position = Vector2(8, 22)
	det_text.size = Vector2(272, 36)
	det_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn_use = _button("Benutzen", 9, det)
	btn_use.position = Vector2(8, 66)
	btn_use.size = Vector2(84, 22)
	btn_use.pressed.connect(_use)
	var give := _button("Geben", 9, det)
	give.position = Vector2(100, 66)
	give.size = Vector2(84, 22)
	give.disabled = true
	give.modulate.a = 0.45
	btn_drop = _button("Wegwerfen", 9, det)
	btn_drop.position = Vector2(192, 66)
	btn_drop.size = Vector2(88, 22)
	btn_drop.pressed.connect(_drop)

	crew_panel = _panel(Vector2(12, 26), Vector2(616, 326))
	crew_panel.add_theme_stylebox_override("panel", _style(Color(0.086, 0.075, 0.063, 1.0), LINE_COL))
	crew_text = _label(crew_panel, "", 9, TEXT_COL)
	crew_text.position = Vector2(12, 10)
	crew_text.size = Vector2(590, 300)
	crew_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	crew_panel.visible = false

	Game.inventory_changed.connect(refresh)
	Game.stats_changed.connect(refresh)
	Game.health_changed.connect(func(_h: int) -> void: refresh())
	Game.scrap_changed.connect(func(_n: int) -> void: refresh())
	refresh()
	show_tab(0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		toggle()


func show_tab(i: int) -> void:
	cur_tab = i
	for j in tabs.size():
		(tabs[j] as Button).modulate.a = 1.0 if j == i else 0.55
	crew_panel.visible = i != 0
	if i != 0:
		_fill_crew(tab_entries[i])


func _fill_crew(e: Dictionary) -> void:
	if e.has("robot"):
		crew_text.text = "ROBOTER · Begleiteinheit\n\nFliegende, metallgeschuppte Kugel. Etwa Handballgröße.\nZustand: einsatzbereit. Laune: sarkastisch.\n\nScannen, Hacken, Tragen: kommt noch.\nMeinung über die Crew: wird noch berechnet. Fällt nicht gut aus."
		return
	var r: Array = Crew.ROSTER[e["idx"]]
	var lines := []
	lines.append("%s · %s" % [r[0], r[1]])
	lines.append("")
	if not e["alive"]:
		lines.append("TOT – %s." % e["injury"])
	else:
		lines.append("Zustand: %s" % (e["injury"] if e["injury"] != "" else "unverletzt"))
		var mo := int(e.get("moral", 65))
		lines.append("Moral: %d (%s)" % [mo, "gefasst" if mo >= 75 else ("angespannt" if mo >= 50 else ("dünnhäutig" if mo >= 25 else "am Ende"))])
	lines.append("Stärke: %s" % r[2])
	lines.append("Schwäche: %s" % r[3])
	lines.append("Eigenart: %s" % r[4])
	lines.append("")
	lines.append("Beziehungen:")
	for o in Game.crew:
		if o["idx"] == e["idx"]:
			continue
		var v := Game.get_rel(e["idx"], o["idx"])
		var w := "vertraut" if v >= 40 else ("mag" if v >= 15 else ("neutral" if v >= -10 else ("misstraut" if v >= -40 else "hasst")))
		lines.append("  %s: %s (%d)%s" % [Crew.ROSTER[o["idx"]][0], w, v, "" if o["alive"] else " †"])
	crew_text.text = "\n".join(PackedStringArray(lines))


func toggle() -> void:
	visible = not visible
	if visible:
		refresh()
		show_tab(cur_tab)


# ------------------------------------------------------------------ ui helpers
func _style(bg: Color, border: Color, w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_content_margin_all(3)
	return s


func _panel(pos: Vector2, size: Vector2, parent: Control = null) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _style(PANEL_COL, LINE_COL))
	p.position = pos
	p.size = size
	(parent if parent else root).add_child(p)
	return p


func _label(parent: Control, text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _button(text: String, size: int, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", TEXT_COL)
	b.add_theme_color_override("font_disabled_color", DIM_COL)
	b.add_theme_stylebox_override("normal", _style(Color(0.13, 0.12, 0.1), LINE_COL))
	b.add_theme_stylebox_override("hover", _style(Color(0.16, 0.14, 0.11), WARN_COL))
	b.add_theme_stylebox_override("pressed", _style(Color(0.2, 0.16, 0.11), WARN_COL))
	b.add_theme_stylebox_override("disabled", _style(Color(0.1, 0.09, 0.08), LINE_COL))
	(parent if parent else root).add_child(b)
	return b


# ------------------------------------------------------------------ content
func refresh() -> void:
	# injuries
	for c in markers.get_children():
		c.queue_free()
	var lines := []
	var hurt_parts := {}
	for inj in Game.injuries:
		var part: String = inj["part"]
		hurt_parts[part] = inj
		var col := RED_COL if inj["bleeding"] else WARN_COL
		var m := Panel.new()
		var ring := StyleBoxFlat.new()
		ring.bg_color = Color(col, 0.25)
		ring.border_color = col
		ring.set_border_width_all(2)
		ring.set_corner_radius_all(8)
		m.add_theme_stylebox_override("panel", ring)
		m.size = Vector2(16, 16)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p: Vector2 = PART_POS.get(part, Vector2(64, 60)) * BODY_SCALE * 0.75
		m.position = p - Vector2(8, 8)
		markers.add_child(m)
		var eff := _effect(inj)
		lines.append("%s: %s%s\n  %s" % [part, inj["kind"], " (blutet)" if inj["bleeding"] else (" (geschient)" if inj.get("splinted", false) else ""), eff])
	var ok := []
	for part in Game.PARTS:
		if not hurt_parts.has(part):
			ok.append(part)
	if ok.size() > 0:
		lines.append("ok: " + ", ".join(PackedStringArray(ok)))
	inj_label.text = "\n".join(PackedStringArray(lines))
	# bars
	_bar("Gesundheit", Game.health / 100.0, str(Game.health))
	_bar("Moral", Game.moral / 100.0, _moral_word())
	_bar("Hunger", Game.hunger / 100.0, _word(Game.hunger, ["satt", "geht", "hungrig", "verhungert"]))
	_bar("Durst", Game.thirst / 100.0, _word(Game.thirst, ["gut", "durstig", "sehr durstig", "trocken"]))
	_bar("Sauerstoff", Game.oxygen / 100.0, "%d %%" % int(Game.oxygen))
	# backpack
	slot_keys = []
	if Game.scrap > 0:
		slot_keys.append("schrott")
	for k in Items.ORDER:
		if Game.inv.has(k) and k != "schrott":
			slot_keys.append(k)
	var used := slot_keys.size()
	(root.find_child("Title", true, false) as Label).text = "Rucksack · %d / %d Plätze" % [used, Game.INV_SLOTS]
	for i in slots.size():
		var b := slots[i]
		if i < slot_keys.size():
			var k: String = slot_keys[i]
			b.icon = Items.icon(k)
			var n: int = Game.scrap if k == "schrott" else int(Game.inv[k])
			if k == "wasserflasche":
				n = Game.water_sips
			(b.get_node("Count") as Label).text = "×%d" % n if n > 1 or k == "wasserflasche" else ""
			b.tooltip_text = Items.INFO[k][0]
			var sel := k == selected
			b.add_theme_stylebox_override("normal", _style(Color(0.2, 0.16, 0.11) if sel else Color(0.13, 0.12, 0.1), WARN_COL if sel else LINE_COL, 2 if sel else 1))
		else:
			b.icon = null
			(b.get_node("Count") as Label).text = ""
			b.add_theme_stylebox_override("normal", _style(Color(0.11, 0.1, 0.09), LINE_COL))
	if selected != "" and not selected in slot_keys:
		selected = ""
	_show_detail()


func _effect(inj: Dictionary) -> String:
	var part: String = inj["part"]
	if "Bein" in part:
		return "langsamer, Klettern riskanter"
	if "Arm" in part:
		return "Fällen + Barrikaden dauern länger"
	if part == "Kopf":
		return "Sicht verschwimmt"
	return "weniger Ausdauer"


func _word(v: float, w: Array) -> String:
	if v >= 60.0:
		return w[0]
	if v >= 30.0:
		return w[1]
	if v > 0.0:
		return w[2]
	return w[3]


func _moral_word() -> String:
	if Game.moral >= 75:
		return "gefasst"
	if Game.moral >= 50:
		return "angespannt"
	if Game.moral >= 25:
		return "dünnhäutig"
	return "am Ende"


func _bar(name: String, v: float, txt: String) -> void:
	var b: Array = bars[name]
	(b[0] as ColorRect).size.x = 150.0 * clampf(v, 0.0, 1.0)
	(b[1] as Label).text = txt


func _select(i: int) -> void:
	if i >= slot_keys.size():
		return
	selected = slot_keys[i]
	refresh()


func _show_detail() -> void:
	if selected == "":
		det_name.text = ""
		det_text.text = "Tippe auf einen Gegenstand."
		btn_use.disabled = true
		btn_drop.disabled = true
		return
	det_name.text = Items.INFO[selected][0]
	det_text.text = Items.INFO[selected][1]
	btn_use.disabled = selected == "schrott"
	btn_drop.disabled = selected == "taschenlampe"


func _use() -> void:
	if selected != "":
		Game.say(Game.use_item(selected))
		refresh()


func _drop() -> void:
	if selected == "":
		return
	if selected == "schrott":
		Game.add_scrap(-1)
	else:
		Game.take(selected)
	Game.say("%s weggeworfen. Hoffentlich nicht bereut." % Items.INFO[selected][0])
	refresh()


func select_for_shot(key: String) -> void:
	selected = key
	refresh()
