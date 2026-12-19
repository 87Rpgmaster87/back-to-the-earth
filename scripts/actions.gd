extends Node
## Context actions: search containers for scrap, hide (locker / dense bushes),
## barricade the hatch and the hull breach. One button ("Aktion" / E) does all.

signal prompt_changed(text: String, enabled: bool)
signal progress_changed(value: float)   # 0..1, < 0 = hidden
signal fell_prompt_changed(text: String, enabled: bool)

const MASK_SOLID := 2
const MASK_SHIP := 4
const REACH := 20.0
const HIDE_FLORA := ["bush", "fern", "elephant", "leafy", "x_busch"]
## climbable trees -> chance to slip on the way up
const CLIMB := {"tree": 0.2, "fig": 0.15, "stilt": 0.25, "palm": 0.4, "x_titan": 0.22}
## felling: seconds per tree type and tool (missing = impossible with that tool)
const FELL_TIME := {
	"bamboo": {"Messer": 8.0, "Notaxt": 4.0, "Plasmaschneider": 3.0},
	"treefern": {"Messer": 12.0, "Notaxt": 5.0, "Plasmaschneider": 4.0},
	"palm": {"Notaxt": 7.0, "Plasmaschneider": 5.0},
	"stilt": {"Notaxt": 9.0, "Plasmaschneider": 6.0},
	"tree": {}, "fig": {}, "x_titan": {},
}
## tool -> noise radius (px), chance the tree falls the wrong way
const TOOL_STATS := {
	"Messer": [60.0, 0.05], "Notaxt": [230.0, 0.2], "Plasmaschneider": [120.0, 0.35],
}
const STUMP := preload("res://art/flora_stump.png")
const TREE_NAMES := {"bamboo": "Bambus", "treefern": "Baumfarn", "x_titan": "Titanen-Urbaum", "tree": "Baum", "fig": "Würgefeige", "stilt": "Stelzenbaum", "palm": "Palme"}

var main: Node2D
var player: CharacterBody2D
var world: Node2D
var spots: Array[Dictionary] = []
var current: Dictionary = {}
var busy: Dictionary = {}      # running timed action
var busy_t := 0.0
var busy_from := Vector2.ZERO
var hidden_in: Dictionary = {}
## flora that bears something edible (once per day)
const FORAGE := {"pods": "Schoten", "x_kapsel": "Kapselfrucht", "x_knolle": "Knolle"}
var barricades := {}           # id -> StaticBody2D
var last_prompt := "?"
var scan_t := 0.0
var rng := RandomNumberGenerator.new()
var fell_target: Dictionary = {}
var last_fell_prompt := "?"


func setup(main_node: Node2D, p: CharacterBody2D, w: Node2D, objects: Array, nodes: Array) -> void:
	main = main_node
	player = p
	world = w
	# --- containers inside the wreck (stand-in-front positions)
	_add("search", "Kiste", Vector2(946, 628), {"scrap": 2, "item": "medikit",
		"line": "Zwei Bleche und eine Notration von 2187. Die Bleche nehm ich."})
	_add("search", "Kiste", Vector2(1038, 617), {"scrap": 1, "item": "schmerzmittel",
		"line": "Ein Blech. Und ein Zettel: „Nicht öffnen“. Zu spät."})
	_add("search", "Generator", Vector2(1072, 626), {"scrap": 2, "item": "energiezelle",
		"line": "Generator ausgeschlachtet. Er hat nicht protestiert."})
	_add("search", "Konsole", Vector2(1133, 613), {"scrap": 1, "tool": "Notaxt",
		"line": "Notaxt hinter der Konsole. „Nur im Notfall“. Passt."})
	_add("search", "Kiste", Vector2(947, 655), {"scrap": 2, "item": "verband",
		"line": "Schrott. Das Einzige, wovon wir genug haben."})
	_add("search", "Maschine", Vector2(1069, 659), {"scrap": 1, "item": "kabel",
		"line": "Eine Platte. Die Maschine piept beleidigt."})
	_add("search", "Maschine", Vector2(876, 636), {"scrap": 1, "tool": "Plasmaschneider",
		"line": "Plasmaschneider. Halb geladen, halb kaputt. Wie wir alle."})
	_add("search", "Schrank", Vector2(918, 687), {"scrap": 0, "item": "schiene",
		"line": "Fast leer. Nur eine Schiene. Jemand war ordentlich."})
	_add("hide", "Spind", Vector2(905, 618), {"mode": "full"})
	_add("water", "Leck. Leitung", Vector2(1012, 668), {})
	# --- outside: wreck debris = scrap, dense plants = hiding spots
	for i in objects.size():
		var o: Array = objects[i]
		var pos := Vector2(o[2], o[3])
		if FELL_TIME.has(o[0]) and nodes[i] != null:
			_add("fell", TREE_NAMES[o[0]], pos + Vector2(0, 14), {"species": o[0], "node": nodes[i], "base": pos})
		if o[0] in FORAGE:
			_add("forage", FORAGE[o[0]], pos + Vector2(0, 4), {"day": 0})
		if o[0] == "debris":
			_add("search", "Wrackteil", pos + Vector2(0, 6), {"scrap": 2,
				"line": "Ein Stück Schiff. Es war mal wichtig. Jetzt ist es Barrikade."})
		elif o[0] in HIDE_FLORA:
			_add("hide", "Dickicht", pos + Vector2(0, -2), {"mode": "plants"})
		elif CLIMB.has(o[0]):
			_add("climb", TREE_NAMES[o[0]], pos + Vector2(0, 14), {"slip": CLIMB[o[0]], "base": pos, "node": nodes[i]})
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
		if player.velocity.length() > 5.0:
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
		fell_target = {}
		_update_fell_prompt()
		return
	var best: Dictionary = {}
	var best_d := REACH
	var p := player.global_position
	var fbest: Dictionary = {}
	var fbest_d := REACH
	for s in spots:
		var d := p.distance_to(s["pos"])
		if s["kind"] == "fell":
			if d < fbest_d:
				fbest_d = d
				fbest = s
		elif d < best_d:
			best_d = d
			best = s
	for m in get_tree().get_nodes_in_group("crewmates"):
		var d := p.distance_to((m as Node2D).global_position)
		if d < best_d:
			best_d = d
			best = {"kind": "talk", "label": m.first_name(), "pos": (m as Node2D).global_position, "node": m, "done": false}
	fell_target = fbest
	_update_fell_prompt()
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
		"water":
			txt = "Flasche füllen (%d/3)" % Game.water_sips
			ok = Game.inv.has("wasserflasche") and Game.water_sips < 3
		"forage":
			ok = int(best["day"]) != Game.day
			txt = ("Ernten: %s" % best["label"]) if ok else ("%s (abgeerntet)" % best["label"])
		"leaves":
			txt = "Mit Laub bedecken"
		"log":
			txt = "Stamm bewegen (zu zweit)" if main.social.living().is_empty() else "Stamm bewegen (mit Crew)"
		"talk":
			txt = "Ansprechen: %s" % best["label"]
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
	elif event.is_action_pressed("fell"):
		activate_fell()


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
		"water":
			if not Game.inv.has("wasserflasche"):
				Game.say("Keine Flasche. Mit den Händen geht's, aber nicht weit.")
				Game.thirst = mini(Game.thirst + 15, 100)
			elif Game.water_sips >= 3:
				Game.say("Flasche ist voll.")
			else:
				_start(s, 3.0)
		"forage":
			if int(s["day"]) == Game.day:
				Game.say("Abgeerntet. Morgen wieder.")
			else:
				_start(s, 1.8)
		"leaves":
			_start(s, 2.5)
		"climb":
			_start(s, 2.0)
		"talk":
			if is_instance_valid(s["node"]):
				main.social.talk(s["node"])
		"log":
			Game.say("Allein bewegt der sich keinen Zentimeter. Die Crew traut sich nachts nicht raus. Tagsüber holen (kommt noch).")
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
			if s.has("tool"):
				Game.give_tool(s["tool"])
			if s.has("item"):
				Game.give(s["item"])
			Game.say(s["line"])
		"fell":
			fell(s)
		"water":
			Game.water_sips = 3
			Game.thirst = mini(Game.thirst + 10, 100)
			Game.stats_changed.emit()
			Game.say("Flasche voll. Schmeckt nach Kühlmittel. Leicht.")
		"forage":
			s["day"] = Game.day
			if Game.give("alienfrucht"):
				Game.say("Eine %s. Essbar? Finden wir's raus." % s["label"])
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
	var part: String = ["Linkes Bein", "Rechtes Bein", "Linker Arm", "Rechter Arm"][rng.randi() % 4]
	var kind: String = ["Schnitt", "Schnitt", "Prellung", "Bruch"][rng.randi() % 4]
	Game.hurt(dmg, "Vom %s gestürzt." % s["label"], part, kind)
	if not Game.dead:
		Game.say("Abgerutscht. %s: %s. -%d Gesundheit.%s" % [part, kind, dmg, " Du blutest." if kind == "Schnitt" else ""])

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
		Game.hurt(dmg, "Beim Runterklettern gestürzt.", ["Linkes Bein", "Rechtes Bein"][rng.randi() % 2], "Prellung")
		if not Game.dead:
			Game.say("Die letzten Meter gesprungen. Unfreiwillig. -%d Gesundheit." % dmg)


# ------------------------------------------------------------------ barricades
func build_barricade(s: Dictionary) -> void:
	Game.add_scrap(-int(s["cost"]))
	Game.barricade_hp.erase(s["id"])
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


## Torn down by an alien: no scrap back.
func break_barricade(id: String) -> void:
	if not barricades.has(id):
		return
	var body: Node = barricades[id]
	barricades.erase(id)
	body.queue_free()
	_noise_ring((body as Node2D).position, 160.0)
	Game.noise.emit((body as Node2D).position, 160.0)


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


# ------------------------------------------------------------------ felling
func best_tool(species: String) -> String:
	var times: Dictionary = FELL_TIME[species]
	var best := ""
	for t in Game.tools:
		if times.has(t) and (best == "" or float(times[t]) < float(times[best])):
			best = t
	return best


func _update_fell_prompt() -> void:
	var txt := ""
	var ok := false
	if not fell_target.is_empty() and busy.is_empty():
		var sp: String = fell_target["species"]
		var tool := best_tool(sp)
		if (FELL_TIME[sp] as Dictionary).is_empty():
			txt = "%s: zu dick zum Fällen" % fell_target["label"]
		elif tool == "":
			txt = "Fällen: %s (Messer reicht nicht)" % fell_target["label"]
		else:
			txt = "Fällen: %s (%s, %ds)" % [fell_target["label"], tool, int(FELL_TIME[sp][tool])]
			ok = true
	var key := "%s|%s" % [txt, ok]
	if key != last_fell_prompt:
		last_fell_prompt = key
		fell_prompt_changed.emit(txt, ok)


func activate_fell() -> void:
	if Game.dead or not hidden_in.is_empty() or not busy.is_empty() or fell_target.is_empty():
		return
	var s := fell_target
	var tool := best_tool(s["species"])
	if (FELL_TIME[s["species"]] as Dictionary).is_empty():
		Game.say("Der ist zu dick. Mit dem Werkzeug hier: nächste Woche.")
		return
	if tool == "":
		Game.say("Mit dem Messer? Da bin ich alt, bevor der fällt. Such eine Axt.")
		return
	s["tool"] = tool
	_start(s, float(FELL_TIME[s["species"]][tool]))
	Game.say("%s… das hört man weit." % ("Hack, hack" if tool == "Notaxt" else ("Zzzzt" if tool == "Plasmaschneider" else "Säg, säg")))


## Fell a tree: noise, falls away from the player – or the wrong way.
func fell(s: Dictionary, force_away := false) -> void:
	var tool: String = s.get("tool", "Notaxt")
	var stats: Array = TOOL_STATS[tool]
	var holder: Node2D = s["node"]
	var base: Vector2 = s["base"]
	var away := signf(base.x - player.global_position.x)
	if away == 0.0:
		away = 1.0
	var wrong := not force_away and rng.randf() < float(stats[1])
	var dir := -away if wrong else away
	# remove the tree's spots (fell + climb) and its collision/shadow
	var keep: Array[Dictionary] = []
	for x in spots:
		if x.get("node") != holder:
			keep.append(x)
	spots = keep
	for c in holder.get_children():
		if not c is Sprite2D:
			c.queue_free()
	var spr: Sprite2D
	for c in holder.get_children():
		if c is Sprite2D:
			spr = c
	var length := 40.0
	if spr:
		length = spr.texture.get_height() * 0.8
	# noise
	Game.noise.emit(base, float(stats[0]))
	_noise_ring(base, float(stats[0]))
	var tw := create_tween()
	tw.tween_property(holder, "rotation", dir * PI * 0.47, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(holder, "modulate", Color(0.82, 0.8, 0.74), 0.2)
	# stump
	var stump := Sprite2D.new()
	stump.texture = STUMP
	stump.hframes = 3
	stump.centered = false
	stump.scale = Vector2(0.6, 0.6)
	stump.offset = Vector2(-22, -36)
	stump.position = base + Vector2(0, 1)
	stump.light_mask = MASK_SOLID
	world.add_child(stump)
	_add("log", "Stamm", base + Vector2(dir * length * 0.5, 4), {"node": null})
	if wrong:
		var dx := player.global_position.x - base.x
		var hit := signf(dx) == dir and absf(dx) < length and absf(player.global_position.y - base.y) < 18.0
		await tw.finished
		if hit:
			if rng.randf() < 0.1:
				Game.hurt(999, "Vom eigenen Baum erschlagen.")
			else:
				var dmg := rng.randi_range(20, 50)
				Game.hurt(dmg, "Vom eigenen Baum erschlagen.", ["Rumpf", "Kopf", "Linker Arm", "Rechter Arm"][rng.randi() % 4], ["Prellung", "Bruch"][rng.randi() % 2])
				Game.say("Falsche Richtung! Der Baum hat dich erwischt. -%d Gesundheit." % dmg)
		else:
			Game.say("Falsche Richtung. Knapp. Sehr knapp.")
	else:
		Game.say("Baum fällt. Und der ganze Dschungel weiß jetzt, wo du bist.")


func _noise_ring(pos: Vector2, radius: float) -> void:
	var ring := Line2D.new()
	ring.width = 1.5
	ring.default_color = Color(0.85, 0.7, 0.45, 0.7)
	ring.position = pos
	ring.z_index = 50
	main.add_child(ring)
	var set_r := func(r: float) -> void:
		var pts := PackedVector2Array()
		for i in 49:
			pts.append(Vector2.from_angle(i * TAU / 48.0) * r)
		ring.points = pts
	set_r.call(8.0)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_method(set_r, 8.0, radius, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 1.4)
	tw.chain().tween_callback(ring.queue_free)
