extends Node
## Context actions: search containers for scrap, hide (locker / dense bushes),
## barricade the hatch and the hull breach. One button ("Aktion" / E) does all.

signal prompt_changed(text: String, enabled: bool)
signal progress_changed(value: float)   # 0..1, < 0 = hidden

const MASK_SOLID := 2
const MASK_SHIP := 4
const REACH := 20.0
const HIDE_FLORA := ["bush", "fern", "elephant", "leafy"]
## climbable trees -> chance to slip on the way up
const CLIMB := {"tree": 0.2, "fig": 0.15, "stilt": 0.25, "palm": 0.4}
const TREE_NAMES := {"tree": "Baum", "fig": "Würgefeige", "stilt": "Stelzenbaum", "palm": "Palme"}

var main: Node2D
var player: CharacterBody2D
var world: Node2D
var spots: Array[Dictionary] = []
var current: Dictionary = {}
var busy: Dictionary = {}      # running timed action
var busy_t := 0.0
var busy_from := Vector2.ZERO
var hidden_in: Dictionary = {}
var barricades := {}           # id -> StaticBody2D
var last_prompt := "?"
var scan_t := 0.0
var rng := RandomNumberGenerator.new()


func setup(main_node: Node2D, p: CharacterBody2D, w: Node2D, objects: Array) -> void:
	main = main_node
	player = p
	world = w
	# --- containers inside the wreck (stand-in-front positions)
	_add("search", "Kiste", Vector2(946, 628), {"scrap": 2,
		"line": "Zwei Bleche und eine Notration von 2187. Die Bleche nehm ich."})
	_add("search", "Kiste", Vector2(1038, 617), {"scrap": 1,
		"line": "Ein Blech. Und ein Zettel: „Nicht öffnen“. Zu spät."})
	_add("search", "Generator", Vector2(1072, 626), {"scrap": 2,
		"line": "Generator ausgeschlachtet. Er hat nicht protestiert."})
	_add("search", "Konsole", Vector2(1133, 613), {"scrap": 1,
		"line": "Eine Abdeckplatte. Die Konsole sieht jetzt nackt aus."})
	_add("search", "Kiste", Vector2(947, 655), {"scrap": 2,
		"line": "Schrott. Das Einzige, wovon wir genug haben."})
	_add("search", "Maschine", Vector2(1069, 659), {"scrap": 1,
		"line": "Eine Platte. Die Maschine piept beleidigt."})
	_add("search", "Maschine", Vector2(876, 636), {"scrap": 1,
		"line": "Ein Blech. Der Rest ist festgerostet. Wie meine Laune."})
	_add("search", "Schrank", Vector2(918, 687), {"scrap": 0,
		"line": "Leer. Jemand war schneller. Oder ordentlicher."})
	_add("hide", "Spind", Vector2(905, 618), {"mode": "full"})
	# --- outside: wreck debris = scrap, dense plants = hiding spots
	for o in objects:
		var pos := Vector2(o[2], o[3])
		if o[0] == "debris":
			_add("search", "Wrackteil", pos + Vector2(0, 6), {"scrap": 2,
				"line": "Ein Stück Schiff. Es war mal wichtig. Jetzt ist es Barrikade."})
		elif o[0] in HIDE_FLORA:
			_add("hide", "Dickicht", pos + Vector2(0, -2), {"mode": "plants"})
		elif CLIMB.has(o[0]):
			_add("climb", TREE_NAMES[o[0]], pos + Vector2(0, 8), {"slip": CLIMB[o[0]], "base": pos})
	# --- openings
	_add("barricade", "Luke", Vector2(992, 699), {"id": "hatch", "cost": 3,
		"rect": Rect2(976, 704, 32, 14), "tex": "res://art/barricade_hatch.png",
		"tex_pos": Vector2(974, 702), "inside": Vector2(992, 688)})
	_add("barricade", "Riss", Vector2(980, 587), {"id": "breach", "cost": 5,
		"rect": Rect2(946, 562, 68, 14), "tex": "res://art/barricade_breach.png",
		"tex_pos": Vector2(946, 560), "inside": Vector2(980, 590)})


func _ready() -> void:
	rng.randomize()


func _add(kind: String, label: String, pos: Vector2, data: Dictionary) -> void:
	var d := data.duplicate()
	d["kind"] = kind
	d["label"] = label
	d["pos"] = pos
	d["done"] = false
	spots.append(d)


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	if not busy.is_empty():
		if player.global_position.distance_to(busy_from) > 3.0:
			Game.say("Abgebrochen. Konzentration ist auch eine Ressource.")
			_end_busy()
		else:
			busy_t += delta
			progress_changed.emit(clampf(busy_t / float(busy["time"]), 0.0, 1.0))
			if busy_t >= float(busy["time"]):
				var s: Dictionary = busy["spot"]
				_end_busy()
				_finish(s)
	scan_t -= delta
	if scan_t <= 0.0 or not busy.is_empty():
		scan_t = 0.1
		_update_target()


func _update_target() -> void:
	if not hidden_in.is_empty():
		_set_prompt("Runterklettern" if hidden_in["kind"] == "climb" else "Rauskommen", true)
		return
	var best: Dictionary = {}
	var best_d := REACH
	var p := player.global_position
	for s in spots:
		var d := p.distance_to(s["pos"])
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty() and not main.inside_hull(p) and not Game.dead:
		best = {"kind": "leaves", "label": "Laub", "pos": p, "done": false, "mode": "leaves"}
	current = best
	if best.is_empty():
		_set_prompt("", false)
		return
	var txt := ""
	var ok := true
	match best["kind"]:
		"search":
			txt = ("%s (leer)" % best["label"]) if best["done"] else ("Durchsuchen: %s" % best["label"])
			ok = not best["done"]
		"hide":
			txt = "Verstecken: %s" % best["label"]
		"leaves":
			txt = "Mit Laub bedecken"
		"climb":
			txt = "Klettern: %s (%d %% Absturz)" % [best["label"], int(float(best["slip"]) * 100.0)]
		"barricade":
			if barricades.has(best["id"]):
				txt = "%s öffnen (+%d Schrott)" % [best["label"], int(best["cost"]) - 1]
			else:
				txt = "%s verbarrikadieren (%d/%d Schrott)" % [best["label"], Game.scrap, best["cost"]]
				ok = Game.scrap >= int(best["cost"])
	_set_prompt(txt, ok)


func _set_prompt(text: String, enabled: bool) -> void:
	var key := "%s|%s" % [text, enabled]
	if key == last_prompt:
		return
	last_prompt = key
	prompt_changed.emit(text, enabled)


# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		activate()


func activate() -> void:
	if Game.dead:
		return
	if not hidden_in.is_empty():
		unhide()
		return
	if not busy.is_empty() or current.is_empty():
		return
	var s := current
	match s["kind"]:
		"search":
			if s["done"]:
				Game.say("Da war ich schon. Es wird nicht voller.")
				return
			_start(s, 1.4)
		"hide":
			hide_at(s)
		"leaves":
			_start(s, 2.5)
		"climb":
			_start(s, 2.0)
		"barricade":
			if barricades.has(s["id"]):
				_start(s, 1.5)
			elif Game.scrap < int(s["cost"]):
				Game.say("Zu wenig Schrott. %d fehlen. Durchsuch das Wrack." % (int(s["cost"]) - Game.scrap))
			else:
				_start(s, 2.5)


func _start(s: Dictionary, time: float) -> void:
	busy = {"spot": s, "time": time}
	busy_t = 0.0
	busy_from = player.global_position
	progress_changed.emit(0.0)


func _end_busy() -> void:
	busy = {}
	progress_changed.emit(-1.0)


func _finish(s: Dictionary) -> void:
	match s["kind"]:
		"search":
			s["done"] = true
			Game.add_scrap(int(s["scrap"]))
			Game.say(s["line"])
		"leaves":
			hide_at(s)
		"climb":
			if rng.randf() < float(s["slip"]):
				slip(s)
			else:
				hide_at(s)
		"barricade":
			if barricades.has(s["id"]):
				open_barricade(s)
			else:
				build_barricade(s)


func slip(s: Dictionary) -> void:
	if rng.randf() < 0.06:
		Game.say("Abgerutscht. Aus großer Höhe. Der Boden war nicht verhandlungsbereit.")
		Game.hurt(999, "Vom %s gestürzt." % s["label"])
		return
	var dmg := rng.randi_range(15, 45)
	Game.hurt(dmg, "Vom %s gestürzt." % s["label"])
	if not Game.dead:
		Game.say("Abgerutscht. -%d Gesundheit. Und du blutest. Das riecht man." % dmg)

# ------------------------------------------------------------------ hiding
func hide_at(s: Dictionary) -> void:
	hidden_in = s
	player.set_lamp(false)
	var mode: String = s["mode"] if s.has("mode") else "plants"
	if s["kind"] == "climb":
		mode = "tree"
	var at: Vector2 = s["pos"]
	if mode == "tree":
		at = (s["base"] as Vector2) + Vector2(0, -1)   # y-sorted behind the canopy
	player.set_hidden(true, mode, at)
	Game.player_hidden = true
	match mode:
		"full":
			Game.say("Versteckt. Nicht atmen. Na gut, leise atmen.")
		"leaves":
			Game.say("Unter Laub. Es krabbelt. Nicht drüber nachdenken.")
		"tree":
			Game.say("Oben. Gute Aussicht. Runter wird spannender.")
		_:
			Game.say("Im Dickicht. Hier riecht es nach nassem Hund. Hoffentlich nur danach.")


func unhide() -> void:
	var s := hidden_in
	hidden_in = {}
	var back: Vector2 = s["pos"] if s["kind"] == "climb" else Vector2.ZERO
	player.set_hidden(false, "", back)
	Game.player_hidden = false
	if s["kind"] == "climb" and rng.randf() < 0.08:
		var dmg := rng.randi_range(8, 20)
		Game.hurt(dmg, "Beim Runterklettern gestürzt.")
		if not Game.dead:
			Game.say("Die letzten Meter gesprungen. Unfreiwillig. -%d Gesundheit." % dmg)


# ------------------------------------------------------------------ barricades
func build_barricade(s: Dictionary) -> void:
	Game.add_scrap(-int(s["cost"]))
	var r: Rect2 = s["rect"]
	if r.grow(6).has_point(player.global_position):
		player.global_position = s["inside"]
	var body := StaticBody2D.new()
	body.position = Vector2(r.position.x, r.end.y)   # y-sort at the bottom edge
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	cs.position = Vector2(r.size.x / 2.0, -r.size.y / 2.0)
	body.add_child(cs)
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(0, -r.size.y), Vector2(r.size.x, -r.size.y),
		Vector2(r.size.x, 0), Vector2(0, 0)])
	occ.occluder = poly
	body.add_child(occ)
	var spr := Sprite2D.new()
	spr.texture = load(s["tex"])
	spr.centered = false
	spr.position = (s["tex_pos"] as Vector2) - body.position
	spr.light_mask = MASK_SOLID | MASK_SHIP
	body.add_child(spr)
	world.add_child(body)
	barricades[s["id"]] = body
	Game.say("%s dicht. Hält bestimmt. Fast sicher. Ziemlich." % s["label"])


func open_barricade(s: Dictionary) -> void:
	var body: Node = barricades[s["id"]]
	barricades.erase(s["id"])
	body.queue_free()
	Game.add_scrap(int(s["cost"]) - 1)
	Game.say("%s wieder offen. Ein Blech ist beim Abreißen verbogen." % s["label"])


func spot_by_label(label: String) -> Dictionary:
	for s in spots:
		if s["label"] == label:
			return s
	return {}
