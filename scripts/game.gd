extends Node
## Global state + signals (autoload "Game").

signal message(text: String)
signal lamp_changed(on: bool)
signal scrap_changed(amount: int)
signal health_changed(hp: int)
signal died(reason: String)
signal tools_changed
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
## chosen crew: [{"idx": int, "alive": bool, "injury": String}] – first alive = player
var crew: Array = []


func _ready() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN])
	_add_action("toggle_lamp", [KEY_F, KEY_SPACE])
	_add_action("toggle_cycle", [KEY_N])
	_add_action("interact", [KEY_E, KEY_ENTER])
	_add_action("fell", [KEY_R])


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


func hurt(n: int, reason: String) -> void:
	if dead:
		return
	health = maxi(health - n, 0)
	bleeding = true
	health_changed.emit(health)
	if health == 0:
		dead = true
		died.emit(reason)


func reset_run() -> void:
	scrap = 0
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
