extends Node2D
## Diegetic oxygen gauge: thin vertical bar next to the survivor's head.
## Empties top -> bottom like an hourglass. Pure blue; pulses when low,
## flickers when critical. Fades out once full inside the hull, refills visibly.
##
## States (hysteresis HYST on the thresholds so it doesn't chatter):
##   HIDDEN    inside, full                  -> alpha 0
##   REFILL    inside, not full              -> visible, rising shimmer
##   DRAIN     outside, o2 > LOW             -> steady blue, falling "sand"
##   LOW       outside, CRIT < o2 <= LOW     -> slow pulse, breathing, slower walk
##   CRITICAL  outside, o2 <= CRIT           -> fast flicker, stumbling, loud breath
## (o2 == 0 is handled by Game: damage every 3 s.)

enum State { HIDDEN, REFILL, DRAIN, LOW, CRITICAL }

const LOW := 30.0
const CRIT := 12.0
const HYST := 2.0
const BAR_H := 13.0
const BAR_W := 1.6
const MAX_A := 0.8         # slightly see-through
const BASE_ZOOM := 2.0

const BLUE := Color(0.32, 0.68, 1.0)
const BLUE_DIM := Color(0.10, 0.22, 0.42)
const FRAME := Color(0.04, 0.06, 0.09, 0.9)

var state: int = State.HIDDEN
var alpha := 0.0
var shown := 0.0          # smoothed fill 0..1 (what we draw)
var t := 0.0
var flicker := 1.0
var drops: Array = []     # falling "sand" particles: y offset inside empty part
var drop_t := 0.0
var glow: Node2D          # additive copy so it reads at night
var player: Node2D


func _ready() -> void:
	z_index = 20
	light_mask = 0
	glow = Node2D.new()
	glow.light_mask = 0
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = mat
	glow.draw.connect(_draw_glow)
	add_child(glow)
	shown = Game.oxygen / 100.0


static func next_state(cur: int, o2: float, inside: bool) -> int:
	if inside:
		return State.HIDDEN if o2 >= 99.5 else State.REFILL
	var low_line := LOW + (HYST if cur == State.LOW or cur == State.CRITICAL else 0.0)
	var crit_line := CRIT + (HYST if cur == State.CRITICAL else 0.0)
	if o2 <= crit_line:
		return State.CRITICAL
	if o2 <= low_line:
		return State.LOW
	return State.DRAIN


## Jump straight to the target look (screenshots, loading a save).
func snap() -> void:
	state = next_state(state, Game.oxygen, Game.in_hull)
	alpha = 0.0 if state == State.HIDDEN else MAX_A
	shown = Game.oxygen / 100.0
	_place()
	queue_redraw()
	glow.queue_redraw()


func _process(delta: float) -> void:
	t += delta
	state = next_state(state, Game.oxygen, Game.in_hull)
	var target_a := 0.0 if state == State.HIDDEN else MAX_A
	if player and player.is_hidden and player.hide_mode != "tree":
		target_a *= 0.35
	alpha = move_toward(alpha, target_a, delta * (0.8 if target_a < alpha else 3.0))
	shown = lerpf(shown, Game.oxygen / 100.0, clampf(delta * 6.0, 0.0, 1.0))
	match state:
		State.LOW:
			flicker = 0.75 + 0.25 * sin(t * TAU * 1.2)
		State.CRITICAL:
			flicker = 0.55 + 0.45 * sin(t * TAU * 3.2)
			if randf() < 0.08:
				flicker = randf_range(0.1, 0.4)
		_:
			flicker = 1.0
	# falling sand while draining
	if state >= State.DRAIN:
		drop_t -= delta
		if drop_t <= 0.0:
			drop_t = 0.35 if state == State.DRAIN else 0.18
			drops.append(0.0)
	for i in range(drops.size() - 1, -1, -1):
		drops[i] += delta * 22.0
		if drops[i] >= BAR_H * (1.0 - shown):
			drops.remove_at(i)
	_place()
	queue_redraw()
	glow.queue_redraw()


## Sits beside the head; keeps the same on-screen size at any zoom.
func _place() -> void:
	var cam := get_viewport().get_camera_2d()
	var z := cam.zoom.x if cam else BASE_ZOOM
	var k := clampf(BASE_ZOOM / z, 0.75, 1.4)
	scale = Vector2(k, k)
	var head_y := -30.0
	if player and player.hide_mode == "tree" and player.is_hidden:
		head_y = -48.0
	position = Vector2(7.0, head_y)


func _fill_rect() -> Rect2:
	var h := BAR_H * clampf(shown, 0.0, 1.0)
	return Rect2(0.0, BAR_H - h, BAR_W, h)


func _draw() -> void:
	if alpha <= 0.01:
		return
	var a := alpha
	# rounded dark capsule behind the tube
	draw_line(Vector2(BAR_W * 0.5, -0.3), Vector2(BAR_W * 0.5, BAR_H + 0.3), Color(FRAME, 0.5 * a), BAR_W + 1.4, true)
	draw_rect(Rect2(0.0, 0.0, BAR_W, BAR_H), _comp(Color(BLUE_DIM, 0.5 * a)))
	var r := _fill_rect()
	if r.size.y > 0.0:
		draw_rect(r, _comp(Color(BLUE * (0.55 + 0.45 * flicker), a)))
		# meniscus: bright 1px top edge
		draw_rect(Rect2(r.position.x, r.position.y, BAR_W, 0.6), _comp(Color(0.8, 0.93, 1.0, a * flicker)))
	# tick marks at LOW / CRIT
	for lvl: float in [LOW, CRIT]:
		var y := BAR_H * (1.0 - lvl / 100.0)
		draw_line(Vector2(BAR_W + 0.3, y), Vector2(BAR_W + 1.3, y), _comp(Color(0.75, 0.85, 1.0, 0.5 * a)), 0.5, true)
	if state == State.REFILL:
		var sy := BAR_H - fmod(t * 14.0, BAR_H)
		if sy > r.position.y:
			draw_rect(Rect2(0.0, sy, BAR_W, 0.6), _comp(Color(0.9, 0.97, 1.0, 0.7 * a)))
	for d in drops:
		draw_circle(Vector2(BAR_W * 0.5, d + 0.4), 0.4, _comp(Color(0.6, 0.82, 1.0, 0.7 * a)), true, -1.0, true)


func _draw_glow() -> void:
	if alpha <= 0.01:
		return
	var night := 1.0 - _ambient_brightness()
	var s := alpha * night * flicker * 0.9
	if s <= 0.02:
		return
	var r := _fill_rect()
	glow.draw_rect(r, Color(BLUE * 0.7, 1.0) * s)
	glow.draw_rect(r.grow_individual(1.0, 0.0, 1.0, 0.0), Color(BLUE * 0.18, 1.0) * s)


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
