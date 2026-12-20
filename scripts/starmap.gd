extends CanvasLayer
## Star map (preview): one sector of the open universe. Systems are generated per seed;
## the ship can jump to anything inside its jump range (costs fuel). Unvisited systems
## only show what the sensors guess. Other races appear as signals.

signal closed

const STARS_TEX := preload("res://art/space/stars.png")
const BG := Color(0.03, 0.035, 0.05, 0.97)
const TXT := Color("e8dfc6")
const DIM := Color("8f8a7c")
const ACC := Color("6fd6c8")
const WARN := Color("d9774a")
const JUMP_RANGE := 110.0

## kind -> [label, colour, radius]
const KINDS := {
	"jungle": ["Dschungelwelt", Color("4f7a46"), 6.0],
	"ice": ["Eiswelt", Color("a9c6cf"), 5.5],
	"desert": ["Wüstenwelt", Color("b8925a"), 5.5],
	"gas": ["Gasriese", Color("8e7896"), 8.5],
	"rock": ["Ödnis", Color("7d7772"), 4.5],
	"station": ["Station", Color("c9cfd2"), 4.0],
	"anomaly": ["Anomalie", Color("9a6fd0"), 4.0],
	"race": ["Fremdes Schiff", Color("d9774a"), 4.0],
}
## [name, kind, x, y, known, info rows, robot line]
const SYSTEMS := [
	["Lumen", "ship", 0, 0, true, [], ""],
	["Arven Prime", "rock", 70, 200, true, [["Status", "besucht"], ["Rohstoffe", "Erz, wenig"]], "Hier waren wir. Es war genauso langweilig, wie es aussieht."],
	["Kessra IV", "jungle", 190, 150, true,
		[["Atmosphäre", "dünn – O2 nötig"], ["Gefahr", "●●●○  hoch"], ["Rohstoffe", "Holz, Wasser, Fasern"], ["Leben", "groß, viele"], ["Sprung", "2 Treibstoff"]],
		"Dschungel. Feucht, laut und hungrig. Also wie ihr."],
	["Tyrr", "ice", 150, 62, true,
		[["Atmosphäre", "giftig – Anzug"], ["Gefahr", "●●○○  mittel"], ["Rohstoffe", "Eis = Wasser, Kristalle"], ["Kälte", "extrem nachts"], ["Sprung", "2 Treibstoff"]],
		"Minus neunzig Grad. Endlich ein Ort, an dem ich nicht schwitze."],
	["Mahr-Dünen", "desert", 120, 268, false,
		[["Atmosphäre", "?"], ["Gefahr", "?"], ["Sensoren", "Sandstürme, Ruinen?"], ["Sprung", "2 Treibstoff"]],
		"Ruinen. Oder Felsen, die sich wichtig nehmen."],
	["Ollo-Ringe", "gas", 262, 230, true,
		[["Landung", "unmöglich"], ["Treibstoff", "abschöpfen (riskant)"], ["Gefahr", "●○○○  gering"], ["Sprung", "1 Treibstoff"]],
		"Gas abschöpfen. Wie tanken, nur mit mehr Explosionen."],
	["Hafen Senn", "station", 290, 110, false,
		[["Besitzer", "Vael (Händler)"], ["Handel", "Treibstoff, Teile"], ["Haltung", "neutral"], ["Sprung", "3 Treibstoff"]],
		"Vael. Sie verkaufen dir dein eigenes Schiff zurück, mit Aufpreis."],
	["Signal: Khar", "race", 236, 40, true,
		[["Schiff", "Khar-Kreuzer"], ["Haltung", "feindlich?"], ["Stärke", "●●●●  überlegen"], ["Optionen", "Fliehen, Tarnen, Funk"], ["Sprung", "2 Treibstoff"]],
		"Khar. Die reden nicht, die entern. Ich schlage vor: nicht hinfliegen."],
	["Unbekannt", "anomaly", 330, 196, false,
		[["Sensoren", "Gravitations-Echo"], ["Gefahr", "?"], ["Sprung", "außer Reichweite"]],
		"Das Ding sendet. Rückwärts. Ich mag es nicht."],
	["Seren-Nebel", "anomaly", 338, 60, false,
		[["Sensoren", "Sensoren blind"], ["Gerücht", "Seren verstecken sich hier"], ["Sprung", "außer Reichweite"]],
		"Nebel. Perfekt zum Verstecken. Oder zum Verstecktwerden."],
	["Bracca", "rock", 40, 80, true, [["Status", "besucht"], ["Rohstoffe", "nichts mehr"]], "Abgegrast. Wie das Buffet nach dem Kapitän."],
	["Vael-Händler", "race", 60, 296, false,
		[["Schiff", "Vael-Frachter"], ["Haltung", "freundlich"], ["Handel", "Nahrung gegen Teile"], ["Sprung", "3 Treibstoff"]],
		"Ein Händler. Lächeln, nicken, nichts unterschreiben."],
]
const SHIP_AT := Vector2(130, 180)

var panel: Control
var selected := 2
var rects: Array = []        # screen rects for tapping
var t := 0.0


func _ready() -> void:
	layer = 20
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw_map)
	panel.gui_input.connect(_on_input)
	add_child(panel)
	var close_btn := Button.new()
	close_btn.text = "Zurück"
	close_btn.add_theme_font_size_override("font_size", 10)
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.offset_left = -76
	close_btn.offset_right = -10
	close_btn.offset_top = 8
	close_btn.offset_bottom = 30
	close_btn.pressed.connect(close)
	add_child(close_btn)


func close() -> void:
	visible = false
	closed.emit()


func select_by_name(n: String) -> void:
	for i in SYSTEMS.size():
		if SYSTEMS[i][0] == n:
			selected = i
	panel.queue_redraw()


func _process(delta: float) -> void:
	if visible:
		t += delta
		panel.queue_redraw()


func _map_origin() -> Vector2:
	return Vector2(24, 44)


func _pos(i: int) -> Vector2:
	if SYSTEMS[i][1] == "ship":
		return _map_origin() + Vector2(SHIP_AT.x * 1.12, SHIP_AT.y * 0.88 - 4)
	return _map_origin() + Vector2(SYSTEMS[i][2] * 1.12, SYSTEMS[i][3] * 0.88 - 4)


func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		for i in SYSTEMS.size():
			if i > 0 and _pos(i).distance_to(ev.position) < 14.0:
				selected = i
				panel.queue_redraw()
				return


func _draw_map() -> void:
	var sz := panel.size
	var f := ThemeDB.fallback_font
	panel.draw_rect(Rect2(Vector2.ZERO, sz), BG)
	# nebula backdrop of the sector
	var map_r := Rect2(_map_origin() - Vector2(12, 12), Vector2(sz.x - 220, sz.y - 70))
	panel.draw_texture_rect_region(STARS_TEX, map_r, Rect2(Vector2(40, 60), map_r.size), Color(1, 1, 1, 0.55))
	panel.draw_rect(map_r, Color(0.43, 0.84, 0.78, 0.25), false, 1.0)
	# faint grid
	var gx := map_r.position.x
	while gx < map_r.end.x:
		panel.draw_line(Vector2(gx, map_r.position.y), Vector2(gx, map_r.end.y), Color(1, 1, 1, 0.035))
		gx += 32
	var gy := map_r.position.y
	while gy < map_r.end.y:
		panel.draw_line(Vector2(map_r.position.x, gy), Vector2(map_r.end.x, gy), Color(1, 1, 1, 0.035))
		gy += 32
	# header
	panel.draw_string(f, Vector2(14, 22), "STERNENKARTE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TXT)
	panel.draw_string(f, Vector2(130, 22), "Sektor Arven  ·  Tag 3", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, DIM)
	panel.draw_string(f, Vector2(sz.x - 330, 22), "Treibstoff 6   Energie 6/8   Hülle 92 %", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("e0a84a"))

	var ship := _pos(0)
	# jump range
	var segs := 64
	for k in segs:
		if k % 2 == 0:
			var a0 := TAU * k / segs + t * 0.05
			var a1 := TAU * (k + 1) / segs + t * 0.05
			panel.draw_line(ship + Vector2.from_angle(a0) * JUMP_RANGE, ship + Vector2.from_angle(a1) * JUMP_RANGE, Color(ACC, 0.45), 1.0)
	# lanes to reachable systems
	for i in range(1, SYSTEMS.size()):
		var p := _pos(i)
		if p.distance_to(ship) <= JUMP_RANGE:
			panel.draw_line(ship, p, Color(ACC, 0.18), 1.0)
	# route to the selection
	var sp := _pos(selected)
	var in_range := sp.distance_to(ship) <= JUMP_RANGE
	var dash := 0.0
	var dir := (sp - ship).normalized()
	var len := sp.distance_to(ship)
	while dash < len - 8:
		var off := fmod(t * 18.0, 8.0)
		var a := ship + dir * minf(dash + off, len)
		var b := ship + dir * minf(dash + off + 4, len)
		panel.draw_line(a, b, ACC if in_range else WARN, 1.5)
		dash += 8
	# systems
	for i in range(1, SYSTEMS.size()):
		_draw_system(i, f)
	# ship marker
	var tri := PackedVector2Array([ship + Vector2(8, 0), ship + Vector2(-5, -5), ship + Vector2(-2, 0), ship + Vector2(-5, 5)])
	panel.draw_colored_polygon(tri, Color("e8dfc6"))
	panel.draw_string(f, ship + Vector2(-14, 16), "Lumen", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TXT)
	_draw_info(f, sz)


func _draw_system(i: int, f: Font) -> void:
	var s: Array = SYSTEMS[i]
	var p := _pos(i)
	var k: Array = KINDS[s[1]]
	var col: Color = k[1]
	var r: float = k[2]
	var known: bool = s[4]
	if i == selected:
		var br: float = r + 5 + sin(t * 4.0)
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var corner: Vector2 = p + c * br
			panel.draw_line(corner, corner - Vector2(c.x * 4, 0), TXT, 1.0)
			panel.draw_line(corner, corner - Vector2(0, c.y * 4), TXT, 1.0)
	match s[1]:
		"station":
			panel.draw_rect(Rect2(p - Vector2(r, r), Vector2(r, r) * 2), col if known else Color(col, 0.4), false, 1.5)
			panel.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), col)
		"race":
			var d := PackedVector2Array([p + Vector2(0, -r - 1), p + Vector2(r + 1, 0), p + Vector2(0, r + 1), p + Vector2(-r - 1, 0)])
			var pulse := 0.5 + 0.5 * sin(t * 3.0 + i)
			panel.draw_circle(p, r + 3 + pulse * 3, Color(col, 0.15 * (1.0 - pulse) + 0.05))
			panel.draw_colored_polygon(d, col if known else Color(col, 0.45))
		"anomaly":
			panel.draw_circle(p, r + 2, Color(col, 0.18))
			panel.draw_string(f, p + Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
		_:
			var c := col if known else col.darkened(0.55)
			panel.draw_circle(p, r, c)
			panel.draw_circle(p + Vector2(r * 0.35, r * 0.35), r * 0.75, c.darkened(0.35))
			panel.draw_circle(p - Vector2(r * 0.3, r * 0.3), r * 0.35, c.lightened(0.18))
			if s[1] == "gas":
				panel.draw_arc(p, r + 3, 0.2, PI - 0.2, 16, Color(col.lightened(0.2), 0.7), 1.0)
			if not known:
				panel.draw_string(f, p + Vector2(r + 1, -r), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, DIM)
	var name_col := TXT if known else DIM
	panel.draw_string(f, p + Vector2(-45, r + 11), s[0], HORIZONTAL_ALIGNMENT_CENTER, 90, 8, name_col)


func _draw_info(f: Font, sz: Vector2) -> void:
	var s: Array = SYSTEMS[selected]
	var k: Array = KINDS[s[1]]
	var x := sz.x - 196
	var r := Rect2(Vector2(x, 34), Vector2(186, sz.y - 46))
	panel.draw_rect(r, Color(0.06, 0.07, 0.09, 0.95))
	panel.draw_rect(r, Color(0.43, 0.84, 0.78, 0.35), false, 1.0)
	var y := 54.0
	panel.draw_string(f, Vector2(x + 10, y), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TXT)
	y += 14
	panel.draw_string(f, Vector2(x + 10, y), k[0] + ("" if s[4] else "  (vermutet)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, k[1].lightened(0.2))
	y += 8
	panel.draw_line(Vector2(x + 10, y), Vector2(x + 176, y), Color(1, 1, 1, 0.1))
	y += 14
	for row in s[5]:
		panel.draw_string(f, Vector2(x + 10, y), row[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, DIM)
		var val_col := TXT
		if "feindlich" in row[1] or "hoch" in row[1] or "überlegen" in row[1]:
			val_col = WARN
		panel.draw_string(f, Vector2(x + 72, y), row[1], HORIZONTAL_ALIGNMENT_LEFT, 104, 9, val_col)
		y += 14
	# robot comment
	y += 4
	panel.draw_string(f, Vector2(x + 10, y), "Roboter:", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, ACC)
	y += 12
	panel.draw_multiline_string(f, Vector2(x + 10, y), "„" + s[6] + "“", HORIZONTAL_ALIGNMENT_LEFT, 166, 8, -1, Color("cfe8e2"))
	# actions
	var in_range := _pos(selected).distance_to(_pos(0)) <= JUMP_RANGE
	var by := r.end.y - 34
	var labels := ["Springen", "Scannen"] if s[1] != "race" else ["Ausweichen", "Funken"]
	for j in 2:
		var br := Rect2(Vector2(x + 10 + j * 86, by), Vector2(80, 24))
		var enabled: bool = in_range or j == 1 or s[1] == "race"
		panel.draw_rect(br, Color(ACC, 0.18) if enabled else Color(1, 1, 1, 0.04))
		panel.draw_rect(br, Color(ACC, 0.7) if enabled else Color(1, 1, 1, 0.15), false, 1.0)
		panel.draw_string(f, br.position + Vector2(0, 16), labels[j], HORIZONTAL_ALIGNMENT_CENTER, 80, 10, TXT if enabled else DIM)
