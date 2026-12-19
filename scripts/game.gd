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
const INV_SLOTS := 12
const PARTS := ["Kopf", "Rumpf", "Linker Arm", "Rechter Arm", "Linkes Bein", "Rechtes Bein"]
## chosen crew: [{"idx": int, "alive": bool, "injury": String}] – first alive = player
var crew: Array = []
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
	scrap = 0
	inv = {"messer": 1, "taschenlampe": 1, "verband": 1, "notration": 1, "wasserflasche": 1}
	injuries = []
	alien_memory = {}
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
		"notration", "alienfrucht", "tierfleisch":
			take(key)
			health = mini(health + 5, 100)
			health_changed.emit(health)
			return "Gegessen. Hunger kommt mit M3, +5 Gesundheit gibt's trotzdem."
		_:
			return "Wird automatisch benutzt, wenn es gebraucht wird."


func start_run(indices: Array) -> void:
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


func leader() -> Dictionary:
	for c in crew:
		if c["alive"]:
			return c
	return {}
