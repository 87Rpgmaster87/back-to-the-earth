extends Node
## Ship combat (preview): tactical, real time with pause. Reactor power goes to shields,
## engines, weapons and cloak; crew members man the stations. Fleeing, cloaking and
## hailing are usually better than fighting. Khar prefer boarding: then it's the wreck
## game again – barricade, hide, survive.

const KHAR_SHIP := preload("res://art/space/khar_ship.png")
const KHAR_SOLDIER := preload("res://art/space/khar_soldier.png")
const TXT := Color("e8dfc6")
const DIM := Color("8f8a7c")
const ACC := Color("6fd6c8")
const WARN := Color("d9774a")
const RED := Color("e0463a")

const SHIP_C := Vector2(1028, 640)
const ENEMY_C := Vector2(1430, 610)

var main: Node2D
var enemy: Sprite2D
var fx: Node2D
var cam: Camera2D
var hud: CanvasLayer
var paint: Control
var paused := true
var boarding := false
var t := 0.0
## [system, power, max, crew]
var systems := [["Schilde", 3, 4, "Tamsin"], ["Antrieb", 2, 4, "Selin"], ["Waffen", 2, 3, "Rask"], ["Tarnung", 0, 2, "—"]]
const REACTOR := 8
var boarders: Array[Sprite2D] = []
var alarm: Array[PointLight2D] = []


func setup(m: Node2D) -> void:
	main = m
	enemy = Sprite2D.new()
	enemy.texture = KHAR_SHIP
	enemy.position = ENEMY_C
	enemy.rotation = -0.08
	main.add_child(enemy)
	fx = Node2D.new()
	fx.z_index = 5
	fx.draw.connect(_draw_fx)
	main.add_child(fx)
	cam = Camera2D.new()
	cam.position = Vector2(1215, 640)
	cam.zoom = Vector2(0.78, 0.78)
	main.add_child(cam)
	hud = CanvasLayer.new()
	hud.layer = 12
	main.add_child(hud)
	paint = Control.new()
	paint.set_anchors_preset(Control.PRESET_FULL_RECT)
	paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(_draw_hud)
	hud.add_child(paint)
	for p in [Vector2(940, 600), Vector2(1000, 690), Vector2(1140, 640)]:
		var l := PointLight2D.new()
		l.texture = preload("res://art/light_radial.png")
		l.color = Color(1.0, 0.15, 0.1)
		l.energy = 0.0
		l.texture_scale = 0.9
		l.position = p
		main.add_child(l)
		alarm.append(l)
	set_active(false)


func set_active(on: bool) -> void:
	enemy.visible = on
	fx.visible = on and not boarding
	hud.visible = on
	if on and not boarding:
		cam.make_current()


func start_boarding() -> void:
	boarding = true
	for p in [Vector2(986, 700), Vector2(1004, 704)]:
		var s := Sprite2D.new()
		s.texture = KHAR_SOLDIER
		s.scale = Vector2(0.4, 0.4)
		s.offset = Vector2(0, -34)
		s.position = p
		main.world.add_child(s)
		boarders.append(s)
	for l in alarm:
		l.energy = 1.1
	fx.visible = false
	main.player.camera.make_current()


func _process(delta: float) -> void:
	if not hud.visible:
		return
	t += delta
	for i in alarm.size():
		if boarding:
			alarm[i].energy = 0.7 + 0.5 * sin(t * 5.0 + i * 2.0)
	fx.queue_redraw()
	paint.queue_redraw()


# ------------------------------------------------------------------ world fx
func _draw_fx() -> void:
	# our shield: layered ellipse, strength = shield power
	var layers: int = systems[0][1]
	for k in layers:
		var r := Vector2(206 + k * 6, 102 + k * 5)
		_ellipse(fx, SHIP_C, r, Color(0.43, 0.84, 0.78, 0.22 - k * 0.04), 2.0)
	# enemy shield (2 layers)
	for k in 2:
		_ellipse(fx, ENEMY_C, Vector2(170 + k * 6, 100 + k * 5), Color(0.88, 0.27, 0.23, 0.18 - k * 0.05), 2.0)
	# frozen shots: enemy bolts + our missile
	for b in [[Vector2(1268, 600), 0.0], [Vector2(1300, 618), 0.1], [Vector2(1236, 650), -0.05]]:
		var p: Vector2 = b[0]
		fx.draw_line(p, p + Vector2(-14, 0).rotated(b[1]), RED, 3.0)
		fx.draw_line(p, p + Vector2(-6, 0).rotated(b[1]), Color(1, 0.8, 0.7), 1.5)
	var m := Vector2(1310, 660)
	fx.draw_line(m, m + Vector2(-10, 2), ACC, 2.0)
	fx.draw_circle(m + Vector2(2, 0), 2.0, Color(0.85, 1, 0.95))
	# shield impact flash on our bubble
	fx.draw_circle(Vector2(1226, 612), 9.0, Color(0.43, 0.84, 0.78, 0.35))
	# target reticle on enemy weapons
	var tgt := ENEMY_C + Vector2(-40, -28)
	var rr := 12.0 + sin(t * 4.0)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var cp: Vector2 = tgt + c * rr
		fx.draw_line(cp, cp - Vector2(c.x * 6, 0), RED, 1.5)
		fx.draw_line(cp, cp - Vector2(0, c.y * 6), RED, 1.5)
	# aim line
	var a := SHIP_C + Vector2(40, -10)
	var dir := (tgt - a).normalized()
	var len := a.distance_to(tgt)
	var d := 30.0
	while d < len - 16:
		fx.draw_line(a + dir * d, a + dir * minf(d + 6, len), Color(RED, 0.45), 1.0)
		d += 12


func _ellipse(n: CanvasItem, c: Vector2, r: Vector2, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 65:
		var a := TAU * i / 64.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	n.draw_polyline(pts, col, w, true)


# ------------------------------------------------------------------ HUD
func _draw_hud() -> void:
	var f := ThemeDB.fallback_font
	var sz := paint.size
	# pause banner
	if paused:
		var on := fmod(t, 1.2) < 0.85
		var br := Rect2(Vector2(sz.x / 2 - 80, 8), Vector2(160, 30))
		paint.draw_rect(br, Color(0, 0, 0, 0.6))
		paint.draw_rect(br, Color(TXT, 0.5), false, 1.0)
		paint.draw_string(f, br.position + Vector2(0, 15), "❚❚  PAUSE" if on else "", HORIZONTAL_ALIGNMENT_CENTER, 160, 12, TXT)
		paint.draw_string(f, br.position + Vector2(0, 26), "Befehle geben · Tippen = weiter", HORIZONTAL_ALIGNMENT_CENTER, 160, 7, DIM)
	if boarding:
		_draw_boarding(f, sz)
		return
	# own ship
	_panel(Rect2(8, 8, 150, 46))
	paint.draw_string(f, Vector2(16, 22), "Lumen", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, TXT)
	_bar(Vector2(16, 28), 92, 0.78, Color("c9cfd2"), "Hülle 78 %", f)
	_pips(Vector2(16, 42), systems[0][1], systems[0][2], ACC)
	paint.draw_string(f, Vector2(62, 48), "Schildschichten", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, DIM)
	# enemy
	var ex := sz.x - 168
	_panel(Rect2(ex, 8, 160, 58))
	paint.draw_string(f, Vector2(ex + 8, 22), "Khar-Kreuzer", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, WARN)
	_bar(Vector2(ex + 8, 28), 100, 0.9, RED, "Hülle 90 %", f)
	_pips(Vector2(ex + 8, 42), 2, 3, RED)
	paint.draw_string(f, Vector2(ex + 54, 48), "Schilde", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, DIM)
	paint.draw_string(f, Vector2(ex + 8, 60), "⚠ Entertrupp macht sich bereit", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, WARN)
	# power panel
	var py := sz.y - 112
	_panel(Rect2(8, py, 210, 104))
	var used := 0
	for s in systems:
		used += int(s[1])
	paint.draw_string(f, Vector2(16, py + 14), "Reaktor", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TXT)
	_pips(Vector2(64, py + 7), REACTOR - used, REACTOR, Color("e0a84a"))
	paint.draw_string(f, Vector2(160, py + 14), "%d frei" % (REACTOR - used), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, DIM)
	for i in systems.size():
		var s: Array = systems[i]
		var y := py + 30 + i * 18
		paint.draw_string(f, Vector2(16, y + 7), s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, TXT if s[1] > 0 else DIM)
		_pips(Vector2(64, y), s[1], s[2], ACC)
		paint.draw_string(f, Vector2(118, y + 7), s[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("cfe8e2") if s[3] != "—" else DIM)
		for j in 2:
			var b := Rect2(Vector2(168 + j * 22, y - 2), Vector2(18, 13))
			paint.draw_rect(b, Color(ACC, 0.15))
			paint.draw_rect(b, Color(ACC, 0.6), false, 1.0)
			paint.draw_string(f, b.position + Vector2(0, 10), "−" if j == 0 else "+", HORIZONTAL_ALIGNMENT_CENTER, 18, 10, TXT)
	# actions
	var ax := sz.x - 176
	var ay := sz.y - 112
	_panel(Rect2(ax, ay, 168, 104))
	_button(Rect2(ax + 8, ay + 8, 152, 24), "Fliehen (Sprung lädt)", true, f)
	paint.draw_rect(Rect2(ax + 8, ay + 30, 152 * 0.4, 2), ACC)
	_button(Rect2(ax + 8, ay + 40, 74, 24), "Tarnen", false, f)
	_button(Rect2(ax + 86, ay + 40, 74, 24), "Funken", true, f)
	_button(Rect2(ax + 8, ay + 72, 152, 24), "Ziel: Waffen", true, f, RED)


func _draw_boarding(f: Font, sz: Vector2) -> void:
	var br := Rect2(Vector2(sz.x / 2 - 150, 46), Vector2(300, 40))
	paint.draw_rect(br, Color(0.25, 0.02, 0.02, 0.75))
	paint.draw_rect(br, Color(RED, 0.8), false, 1.0)
	paint.draw_string(f, br.position + Vector2(0, 17), "ENTERUNG!", HORIZONTAL_ALIGNMENT_CENTER, 300, 13, Color("ffb0a0"))
	paint.draw_string(f, br.position + Vector2(0, 32), "2 Khar an der Luftschleuse · Hauptraum", HORIZONTAL_ALIGNMENT_CENTER, 300, 9, TXT)
	var ax := sz.x - 176
	var ay := sz.y - 112
	_panel(Rect2(ax, ay, 168, 104))
	_button(Rect2(ax + 8, ay + 8, 152, 24), "Schott verbarrikadieren", true, f)
	_button(Rect2(ax + 8, ay + 40, 74, 24), "Verstecken", true, f)
	_button(Rect2(ax + 86, ay + 40, 74, 24), "Kämpfen", true, f, RED)
	_button(Rect2(ax + 8, ay + 72, 152, 24), "Luftschleuse öffnen (!)", true, f, WARN)


func _panel(r: Rect2) -> void:
	paint.draw_rect(r, Color(0.04, 0.05, 0.07, 0.82))
	paint.draw_rect(r, Color(ACC, 0.3), false, 1.0)


func _bar(p: Vector2, w: float, v: float, col: Color, label: String, f: Font) -> void:
	paint.draw_rect(Rect2(p, Vector2(w, 5)), Color(0, 0, 0, 0.6))
	paint.draw_rect(Rect2(p, Vector2(w * v, 5)), col)
	paint.draw_string(f, p + Vector2(w + 6, 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, DIM)


func _pips(p: Vector2, n: int, total: int, col: Color) -> void:
	for i in total:
		var r := Rect2(p + Vector2(i * 11, 0), Vector2(9, 8))
		paint.draw_rect(r, col if i < n else Color(1, 1, 1, 0.08))
		paint.draw_rect(r, Color(0, 0, 0, 0.6), false, 1.0)


func _button(r: Rect2, label: String, enabled: bool, f: Font, col := ACC) -> void:
	paint.draw_rect(r, Color(col, 0.18) if enabled else Color(1, 1, 1, 0.04))
	paint.draw_rect(r, Color(col, 0.75) if enabled else Color(1, 1, 1, 0.15), false, 1.0)
	paint.draw_string(f, r.position + Vector2(0, 16), label, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 9, TXT if enabled else DIM)
