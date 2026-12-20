extends Node2D
## Diegetic ground ring at the survivor's feet: Leben, Hunger, Durst, Moral.
## Flat ellipse (top-down/iso look), 4 equal segments on the diagonals so every
## segment gets one tight curve and one long flank -> same visual weight.
##   front-left  Leben  (red)     front-right Durst (teal)
##   back-left   Hunger (amber)   back-right  Moral (violet)
## Segments shrink toward their centre as the value drops. < 25 pulses,
## < 10 frays (broken, jittering dashes). Dark outline + soft shadow disc so it
## reads on metal, rubble or moss. Drawn under the survivor's sprite; markers of
## objects and aliens sit above (y-sort), so nothing overlaps the ring.

const RX := 11.0
const RY := 4.6
const W := 1.4             # smooth, thin line (antialiased, sub-pixel)
const MAX_A := 0.8         # slightly see-through
const SPAN := 70.0          # degrees per segment, 20° gaps (front/back gaps keep the feet clear)
const STEPS := 36
const LOW := 25.0
const CRIT := 10.0
# key, centre angle (deg; 0 = right, 90 = towards camera), colour
const SEGS := [
	["health", 135.0, Color(0.86, 0.3, 0.26)],
	["thirst", 45.0, Color(0.3, 0.78, 0.74)],
	["hunger", 225.0, Color(0.9, 0.68, 0.28)],
	["moral", 315.0, Color(0.66, 0.5, 0.9)],
]

var t := 0.0
var alpha := 0.0
var shown := {}            # key -> smoothed 0..1
var last := {}             # key -> last value (detect drops)
var hot := 0.0             # seconds the ring stays fully visible after a change
var flash := {}            # key -> seconds of white flash
var sparks: Array = []     # [{from_a, to_a, col, t}]
var fray_seed := 0
var fray_t := 0.0
var glow: Node2D
var player: Node2D


func _ready() -> void:
	light_mask = 0
	z_index = 1       # above undergrowth, so ferns never swallow it
	position = Vector2(0, 1)
	glow = Node2D.new()
	glow.light_mask = 0
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = mat
	glow.draw.connect(_draw_glow)
	add_child(glow)
	for s in SEGS:
		var v := value(s[0])
		shown[s[0]] = v
		last[s[0]] = v
	Game.synergy.connect(_on_synergy)


static func value(key: String) -> float:
	match key:
		"health":
			return clampf(Game.health / 100.0, 0.0, 1.0)
		"hunger":
			return clampf(Game.hunger / 100.0, 0.0, 1.0)
		"thirst":
			return clampf(Game.thirst / 100.0, 0.0, 1.0)
		_:
			return clampf(Game.moral / 100.0, 0.0, 1.0)


func _seg_angle(key: String) -> float:
	for s in SEGS:
		if s[0] == key:
			return s[1]
	return 0.0


func _on_synergy(from: String, to: String) -> void:
	var a0 := _seg_angle(from)
	var a1 := _seg_angle(to)
	var d := wrapf(a1 - a0, -180.0, 180.0)
	var col := Color.WHITE
	for s in SEGS:
		if s[0] == from:
			col = s[2]
	sparks.append({"a0": a0, "d": d, "col": col, "t": 0.0})
	hot = 4.0


func snap() -> void:
	for s in SEGS:
		shown[s[0]] = value(s[0])
	alpha = _target_alpha()
	queue_redraw()
	glow.queue_redraw()


func _target_alpha() -> float:
	if player and player.is_hidden:
		return 0.0 if player.hide_mode in ["full", "leaves", "tree"] else 0.3
	var worst := 1.0
	for s in SEGS:
		worst = minf(worst, value(s[0]))
	if hot > 0.0 or worst < 0.5:
		return MAX_A
	return 0.45      # calm: present but quiet


func _process(delta: float) -> void:
	t += delta
	hot = maxf(hot - delta, 0.0)
	for s in SEGS:
		var k: String = s[0]
		var v := value(k)
		if v < float(last[k]) - 0.025:
			hot = 4.0
			if k == "health":
				flash[k] = 0.25
		last[k] = v
		shown[k] = lerpf(float(shown[k]), v, clampf(delta * 5.0, 0.0, 1.0))
		if flash.has(k):
			flash[k] = float(flash[k]) - delta
			if float(flash[k]) <= 0.0:
				flash.erase(k)
	alpha = move_toward(alpha, _target_alpha(), delta * 2.0)
	fray_t -= delta
	if fray_t <= 0.0:
		fray_t = 0.12
		fray_seed += 1
	for i in range(sparks.size() - 1, -1, -1):
		sparks[i]["t"] = float(sparks[i]["t"]) + delta / 1.1
		if float(sparks[i]["t"]) >= 1.0:
			sparks.remove_at(i)
	queue_redraw()
	glow.queue_redraw()


static func pt(deg: float, grow := 0.0) -> Vector2:
	var a := deg_to_rad(deg)
	return Vector2(cos(a) * (RX + grow), sin(a) * (RY + grow * 0.45))


func _arc(c: CanvasItem, a0: float, a1: float, col: Color, width: float, grow := 0.0) -> void:
	if a1 - a0 < 1.0:
		return
	var pts := PackedVector2Array()
	var n := maxi(2, int(STEPS * (a1 - a0) / SPAN) + 1)
	for i in n + 1:
		pts.append(pt(lerpf(a0, a1, float(i) / n), grow))
	c.draw_polyline(pts, col, width, true)


## Visible part of a segment: shrinks symmetrically toward its centre.
func _range(s: Array) -> Vector2:
	var c: float = s[1]
	var half := SPAN * 0.5 * clampf(float(shown[s[0]]), 0.0, 1.0)
	return Vector2(c - half, c + half)


func _level(k: String) -> float:
	var v := value(k)
	if v * 100.0 < CRIT:
		return 0.55 + 0.45 * sin(t * TAU * 3.0)
	if v * 100.0 < LOW:
		return 0.7 + 0.3 * sin(t * TAU * 1.3)
	return 1.0


func _draw() -> void:
	if alpha <= 0.01:
		return
	var a := alpha
	# soft shadow disc + outline track: contrast on any floor
	var disc := PackedVector2Array()
	for i in 32:
		disc.append(pt(i * 360.0 / 32.0, 2.0))
	draw_colored_polygon(disc, Color(0, 0, 0, 0.16 * a))   # soft shadow: no compensation
	for s in SEGS:
		var c: float = s[1]
		_arc(self, c - SPAN * 0.5, c + SPAN * 0.5, Color(0.02, 0.03, 0.03, 0.55 * a), W + 1.6)
		_arc(self, c - SPAN * 0.5, c + SPAN * 0.5, _comp(Color(Color(s[2]).darkened(0.6), 0.45 * a)), W)
	for s in SEGS:
		var k: String = s[0]
		var r := _range(s)
		var col: Color = Color(s[2]) * _level(k)
		col.a = a
		if flash.has(k):
			col = col.lerp(Color(1, 1, 1, a), 0.7)
		col = _comp(col)
		if value(k) * 100.0 < CRIT:
			_frayed(r, col)
		else:
			_arc(self, r.x, r.y, col, W)
	for sp in sparks:
		var p := pt(float(sp["a0"]) + float(sp["d"]) * float(sp["t"]))
		draw_circle(p, 1.1, _comp(Color(Color(sp["col"]).lightened(0.4), a)), true, -1.0, true)


## Critical: broken dashes whose gaps jump around -> the value is "falling apart".
func _frayed(r: Vector2, col: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = fray_seed
	var a := r.x
	while a < r.y:
		var seg_len := rng.randf_range(4.0, 9.0)
		var off := rng.randf_range(-0.6, 0.6)
		_arc(self, a, minf(a + seg_len, r.y), col, W, off)
		a += seg_len + rng.randf_range(3.0, 7.0)


func _draw_glow() -> void:
	var night := 1.0 - _ambient_brightness()
	var s := alpha * night * 0.7
	if s <= 0.02:
		return
	for seg in SEGS:
		var r := _range(seg)
		var col: Color = Color(seg[2]) * (0.6 * _level(seg[0]) * s)
		col.a = 1.0
		_arc(glow, r.x, r.y, col, W)


## CanvasModulate darkens the world at night; divide it out so the display
## keeps its own colour (it is a light source on the suit, not a prop).
func _comp(c: Color) -> Color:
	for n in get_tree().get_nodes_in_group("canvas_modulate"):
		var m: Color = n.color
		return Color(c.r / maxf(m.r, 0.03), c.g / maxf(m.g, 0.03), c.b / maxf(m.b, 0.03), c.a)
	return c


func _ambient_brightness() -> float:
	for n in get_tree().get_nodes_in_group("canvas_modulate"):
		var c: Color = n.color
		return clampf((c.r + c.g + c.b) / 3.0, 0.0, 1.0)
	return 1.0
