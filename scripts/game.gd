extends Node
## Global state + signals (autoload "Game").

signal message(text: String)
signal lamp_changed(on: bool)
signal scrap_changed(amount: int)
signal health_changed(hp: int)
signal died(reason: String)
signal tools_changed
signal inventory_changed
signal stats_changed
## one stat pulled another (ring shows a spark from -> to)
signal synergy(from: String, to: String)
## Noise event (pos, radius in px): aliens will react in M2.
signal noise(pos: Vector2, radius: float)

## Virtual-stick direction, written by the HUD, read by the player.
var stick_vector := Vector2.ZERO
## 0..1 over a full day; set by Main.
var time_of_day := 0.0
var day := 1
## Building material from the wreck.
var scrap := 0
## True while hiding (read by alien AI in M2).
var player_hidden := false
var health := 100
## Fresh wound: blood attracts aliens (M2).
var bleeding := false
var dead := false
var tools: Array = ["Messer"]
var expert_mode := false
## item key -> count (scrap lives in `scrap`)
var inv := {}
## injuries: [{"part": String, "kind": String, "bleeding": bool}]
var injuries: Array = []
var moral := 70
## survival 0..100 (100 = fine)
var hunger := 80.0
var thirst := 80.0
var oxygen := 100.0
var water_sips := 3
## seconds left that animal blood masks your scent
var scent_mask := 0.0
var _starve_t := 0.0
var _syn_t := 0.0
## set by Main every frame: survivor stands inside the hull
var in_hull := true
var _warned := {}
const INV_SLOTS := 12
const PARTS := ["Kopf", "Rumpf", "Linker Arm", "Rechter Arm", "Linkes Bein", "Rechtes Bein"]
## chosen crew: [{"idx": int, "alive": bool, "injury": String}] – first alive = player
var crew: Array = []
## relationships between crew (key "a|b", a<b roster idx) -100..100
var rel := {}
signal crew_changed
signal fast_changed(on: bool)
## time-lapse (like the old building games): whole world x4
var fast := false
var zoom := 2.0
const SAVE_PATH := "user://run.json"
## set by load_run(): world bits Main must restore (barricades, searched spots, position)
var resumed := false
var loaded_world := {}
## what the aliens learned this run: hide-spot key -> times seen there
var alien_memory := {}
## barricade id -> remaining hits
var barricade_hp := {}


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("toggle_lamp", [KEY_F, KEY_SPACE])
	_add_action("toggle_cycle", [KEY_N])
	_add_action("interact", [KEY_E, KEY_ENTER])
	_add_action("fell", [KEY_R])
	_add_action("inventory", [KEY_I, KEY_TAB])


func _add_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func say(text: String) -> void:
	message.emit(text)


func clock_text() -> String:
	var hours := fmod(6.0 + time_of_day * 24.0, 24.0)
	var h := int(hours)
	var m := int((hours - h) * 60.0)
	return "Tag %d · %02d:%02d" % [day, h, m]


func add_scrap(n: int) -> void:
	scrap = maxi(scrap + n, 0)
	scrap_changed.emit(scrap)


func hurt(n: int, reason: String, part := "", kind := "") -> void:
	if dead:
		return
	set_fast(false, "Zeitraffer aus.")
	health = maxi(health - n, 0)
	if part != "":
		add_injury(part, kind)
	else:
		bleeding = true
	moral = maxi(moral - 4, 0)
	health_changed.emit(health)
	stats_changed.emit()
	if health == 0:
		dead = true
		died.emit(reason)


func reset_run() -> void:
	set_fast(false)
	scrap = 0
	inv = {"messer": 1, "taschenlampe": 1, "verband": 1, "notration": 1, "wasserflasche": 1}
	injuries = []
	alien_memory = {}
	rel = {}
	hunger = 80.0
	thirst = 80.0
	oxygen = 100.0
	water_sips = 3
	scent_mask = 0.0
	_warned = {}
	_syn_t = 0.0
	barricade_hp = {}
	moral = 70
	health = 100
	bleeding = false
	dead = false
	tools = ["Messer"]
	player_hidden = false
	day = 1


func give_tool(t: String) -> void:
	if not t in tools:
		tools.append(t)
		tools_changed.emit()
	var Items = load("res://scripts/items.gd")
	if Items.TOOL_KEYS.has(t) and not inv.has(Items.TOOL_KEYS[t]):
		give(Items.TOOL_KEYS[t], 1)


func give(key: String, n := 1) -> bool:
	if not inv.has(key) and inv.size() >= INV_SLOTS - (1 if scrap > 0 else 0):
		say("Rucksack voll. Irgendwas muss raus.")
		return false
	inv[key] = int(inv.get(key, 0)) + n
	inventory_changed.emit()
	return true


func take(key: String, n := 1) -> void:
	if not inv.has(key):
		return
	inv[key] = int(inv[key]) - n
	if int(inv[key]) <= 0:
		inv.erase(key)
		var Items = load("res://scripts/items.gd")
		for t in Items.TOOL_KEYS:
			if Items.TOOL_KEYS[t] == key:
				tools.erase(t)
				tools_changed.emit()
	inventory_changed.emit()


func add_injury(part: String, kind: String) -> void:
	var bleeds := kind == "Schnitt" or kind == "Biss"
	injuries.append({"part": part, "kind": kind, "bleeding": bleeds})
	_update_bleeding()


func _update_bleeding() -> void:
	bleeding = false
	for i in injuries:
		if i["bleeding"]:
			bleeding = true
	stats_changed.emit()


## Use an item from the inventory. Returns the message to show.
func use_item(key: String) -> String:
	match key:
		"verband":
			for i in injuries:
				if i["bleeding"]:
					i["bleeding"] = false
					take(key)
					_update_bleeding()
					health_changed.emit(health)
					return "Verband am %s. Blutung gestoppt." % i["part"]
			if bleeding:
				bleeding = false
				take(key)
				health_changed.emit(health)
				return "Verband angelegt. Blutung gestoppt."
			return "Nichts blutet. Spar ihn dir."
		"medikit":
			take(key)
			health = mini(health + 35, 100)
			if injuries.size() > 0:
				var inj: Dictionary = injuries.pop_front()
				_update_bleeding()
				health_changed.emit(health)
				return "Medikit: %s (%s) versorgt. +35 Gesundheit." % [inj["part"], inj["kind"]]
			health_changed.emit(health)
			return "Medikit: +35 Gesundheit."
		"schiene":
			for i in injuries:
				if i["kind"] == "Bruch" and not i.get("splinted", false):
					i["splinted"] = true
					take(key)
					stats_changed.emit()
					return "%s geschient. Tut weiter weh, hält aber." % i["part"]
			return "Kein Bruch. Glück gehabt."
		"schmerzmittel":
			take(key)
			moral = mini(moral + 10, 100)
			stats_changed.emit()
			return "Schmerzmittel. Alles etwas egaler. +10 Moral."
		"notration":
			take(key)
			hunger = minf(hunger + 60.0, 100.0)
			stats_changed.emit()
			return "Notration. Pappe mit Vitaminen. Satt."
		"alienfrucht":
			take(key)
			hunger = minf(hunger + 25.0, 100.0)
			if randf() < 0.3:
				thirst = maxf(thirst - 15.0, 0.0)
				moral = maxi(moral - 3, 0)
				stats_changed.emit()
				return "Alien-Frucht. Bauch rebelliert. Durst steigt."
			stats_changed.emit()
			return "Alien-Frucht. Süß, leicht metallisch. Bleibt drin."
		"tierfleisch":
			take(key)
			hunger = minf(hunger + 35.0, 100.0)
			if randf() < 0.25:
				health = maxi(health - 6, 1)
				health_changed.emit(health)
				stats_changed.emit()
				return "Rohes Fleisch. Krämpfe. -6 Gesundheit."
			stats_changed.emit()
			return "Rohes Fleisch. Zäh. Satt."
		"wasserflasche":
			if water_sips <= 0:
				return "Leer. Im Wrack tropft eine Leitung."
			water_sips -= 1
			thirst = minf(thirst + 35.0, 100.0)
			stats_changed.emit()
			return "Getrunken. Noch %d Schlucke." % water_sips
		"sauerstoff":
			take(key)
			oxygen = minf(oxygen + 60.0, 100.0)
			stats_changed.emit()
			return "Patrone angeschlossen. Atmen fühlt sich wieder wie Atmen an."
		"tierblut":
			take(key)
			scent_mask = 120.0
			stats_changed.emit()
			return "Mit Tierblut eingerieben. Eklig. Aber du riechst jetzt nach Beute von jemand anderem."
		_:
			return "Wird automatisch benutzt, wenn es gebraucht wird."


## Called by Main every frame (not in screenshot mode). Day = 240 s.
func tick_survival(delta: float, inside: bool, day_len := 600.0) -> void:
	if dead:
		return
	hunger = maxf(hunger - delta * 100.0 / (day_len * 1.6), 0.0)
	thirst = maxf(thirst - delta * 100.0 / (day_len * 1.05), 0.0)
	if inside:
		oxygen = minf(oxygen + delta * 6.0, 100.0)   # the scrubber still works. Mostly.
	else:
		oxygen = maxf(oxygen - delta * 100.0 / 160.0, 0.0)
	scent_mask = maxf(scent_mask - delta, 0.0)
	_warn("hunger", hunger < 25.0, "Dein Magen knurrt lauter als die Aliens. Iss was.")
	_warn("thirst", thirst < 25.0, "Lippen rissig. Trink was, bevor du halluzinierst.")
	_warn("oxygen", oxygen < 30.0, "Sauerstoff knapp. Zurück ins Wrack oder Patrone.")
	_tick_synergy(delta)
	_starve_t += delta
	if _starve_t >= 3.0:
		_starve_t = 0.0
		var dmg := 0
		if hunger <= 0.0:
			dmg += 1
		if thirst <= 0.0:
			dmg += 2
		if oxygen <= 0.0:
			dmg += 6
		if dmg > 0:
			health = maxi(health - dmg, 0)
			moral = maxi(moral - 1, 0)
			health_changed.emit(health)
			if health <= 0:
				var why := "Erstickt. Die Luft hier will dich nicht." if oxygen <= 0.0 else ("Verdurstet." if thirst <= 0.0 else "Verhungert.")
				dead = true
				died.emit(why)
		stats_changed.emit()


## Stats feed each other (every 20 s): hunger gnaws at morale, thirst at health,
## and fed + watered + steady nerves slowly heal you.
func _tick_synergy(delta: float) -> void:
	_syn_t += delta
	if _syn_t < 20.0:
		return
	_syn_t = 0.0
	if hunger < 25.0 and moral > 0:
		moral -= 1
		synergy.emit("hunger", "moral")
	if thirst < 25.0 and health > 1:
		health -= 1
		health_changed.emit(health)
		synergy.emit("thirst", "health")
	if hunger > 50.0 and thirst > 50.0 and moral > 50 and health < 100 and not bleeding:
		health += 1
		health_changed.emit(health)
		synergy.emit("moral", "health")


## Walk speed from the body's state (O2 is handled by the head gauge).
func move_factor() -> float:
	var f := 1.0
	if hunger < 25.0:
		f *= 0.9
	if thirst < 25.0:
		f *= 0.9
	if moral < 25:
		f *= 0.92
	if health < 30:
		f *= 0.85
	if not in_hull and oxygen < 30.0:
		f *= lerpf(0.6, 1.0, oxygen / 30.0)
	return f


func _warn(key: String, cond: bool, text: String) -> void:
	if cond and not _warned.get(key, false):
		say(text)
	_warned[key] = cond


# ------------------------------------------------------------------ saving (local only)
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func set_fast(on: bool, why := "") -> void:
	if on == fast:
		return
	fast = on
	Engine.time_scale = 4.0 if on else 1.0
	fast_changed.emit(on)
	if not on and why != "":
		say(why)


func save_day() -> int:
	if not has_save():
		return 0
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	return int(d.get("day", 1)) if d is Dictionary else 0


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


func save_run(world_state: Dictionary) -> void:
	if dead:
		return
	var d := {
		"v": 1, "day": day, "time": time_of_day, "scrap": scrap, "health": health,
		"bleeding": bleeding, "tools": tools, "expert": expert_mode, "inv": inv,
		"injuries": injuries, "moral": moral, "crew": crew, "rel": rel,
		"alien_memory": alien_memory, "barricade_hp": barricade_hp,
		"hunger": hunger, "thirst": thirst, "oxygen": oxygen, "water": water_sips,
		"world": world_state,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))


func load_run() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not d is Dictionary:
		return false
	reset_run()
	day = int(d["day"])
	time_of_day = float(d["time"])
	scrap = int(d["scrap"])
	health = int(d["health"])
	bleeding = bool(d["bleeding"])
	tools = Array(d["tools"])
	expert_mode = bool(d["expert"])
	inv = {}
	for k in d["inv"]:
		inv[k] = int(d["inv"][k])
	injuries = []
	for i in d["injuries"]:
		injuries.append(i)
	moral = int(d["moral"])
	crew = []
	for c in d["crew"]:
		c["idx"] = int(c["idx"])
		if c.has("moral"):
			c["moral"] = int(c["moral"])
		crew.append(c)
	rel = {}
	for k in d["rel"]:
		rel[k] = int(d["rel"][k])
	alien_memory = {}
	for k in d["alien_memory"]:
		alien_memory[k] = int(d["alien_memory"][k])
	barricade_hp = {}
	for k in d["barricade_hp"]:
		barricade_hp[k] = int(d["barricade_hp"][k])
	hunger = float(d["hunger"])
	thirst = float(d["thirst"])
	oxygen = float(d["oxygen"])
	water_sips = int(d["water"])
	loaded_world = d["world"]
	resumed = true
	return true


func start_run(indices: Array) -> void:
	delete_save()
	resumed = false
	loaded_world = {}
	reset_run()
	crew = []
	for i in indices:
		var c := {"idx": i, "alive": true, "injury": ""}
		if i == 19:   # pilot: broken ribs from the crash, always
			c["injury"] = "Rippen gebrochen"
		crew.append(c)
	if expert_mode and crew.size() > 0:
		var v: Dictionary = crew[randi() % crew.size()]
		if randf() < 0.5:
			v["alive"] = false
			v["injury"] = "beim Absturz gestorben"
		else:
			v["injury"] = ["Bein gebrochen", "tiefer Schnitt am Arm", "Gehirnerschütterung"][randi() % 3]


static func rel_key(a: int, b: int) -> String:
	return "%d|%d" % [mini(a, b), maxi(a, b)]


func get_rel(a: int, b: int) -> int:
	return int(rel.get(rel_key(a, b), 10))


func change_rel(a: int, b: int, d: int) -> void:
	if a == b:
		return
	rel[rel_key(a, b)] = clampi(get_rel(a, b) + d, -100, 100)


func crew_died(c: Dictionary) -> void:
	var Crew = load("res://scripts/crew.gd")
	say("%s ist tot." % Crew.ROSTER[c["idx"]][0])
	moral = maxi(moral - 20, 0)
	for o in crew:
		if o["alive"]:
			o["moral"] = maxi(int(o.get("moral", 65)) - 15, 0)
	crew_changed.emit()
	stats_changed.emit()


func leader() -> Dictionary:
	for c in crew:
		if c["alive"]:
			return c
	return {}
