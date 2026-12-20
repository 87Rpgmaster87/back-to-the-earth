extends CharacterBody2D
const MapData := preload("res://scripts/map_data.gd")
## Dornläufer: hunts by sight, light, blood and noise. Mostly active at dusk/night.
## States: roam -> investigate (noise/blood/last seen) -> hunt (sees player) -> siege (barricade) -> leave.

## sprite sheets from the 3D model (tools/alien3d): rows down, up, right, left; 320 px cells
const ANIMS := {"walk": [8, 9.0, true], "run": [8, 15.0, true], "idle": [8, 5.0, true], "sniff": [8, 7.0, true],
	"attack": [8, 14.0, false], "scratch": [8, 10.0, true], "roar": [8, 10.0, false], "hit": [4, 10.0, false], "death": [8, 8.0, false]}
const ROWS := ["down", "up", "right", "left"]
const CELL := 320
const ENTRANCES := {
	"hatch": {"out": Vector2(992, 738), "in": Vector2(992, 686), "label": "Luke", "hp": 14},
	"breach": {"out": Vector2(980, 538), "in": Vector2(980, 592), "label": "Riss", "hp": 22},
}
const SPEED := {"roam": 30.0, "investigate": 52.0, "hunt": 70.0, "siege": 0.0, "leave": 45.0}

var main: Node
var player: CharacterBody2D
var actions: Node
var state := "roam"
var target := Vector2.ZERO
var waypoints: Array = []
var last_seen := Vector2.ZERO
var lost_t := 0.0
var search_t := 0.0
var bite_cd := 0.0
var siege_id := ""
var siege_t := 0.0
var bang_t := 0.0
var stuck_t := 0.0
var detour := Vector2.ZERO
var detour_t := 0.0
var last_pos := Vector2.ZERO
var think_t := 0.0
var saw_player := false
var sprite: AnimatedSprite2D
var glow: AnimatedSprite2D
var facing := "right"
var oneshot := ""
var hold_t := 0.0
var anim_t := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	add_to_group("aliens")
	var cs := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 7.0
	shape.height = 26.0
	cs.shape = shape
	cs.rotation = PI / 2.0
	cs.position = Vector2(0, -5)
	add_child(cs)
	collision_layer = 0   # walks through crew/robot, blocked by walls/trees/barricades
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = _frames("")
	sprite.scale = Vector2(0.3, 0.3)
	sprite.offset = Vector2(0, -36)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.light_mask = 2
	add_child(sprite)
	sprite.animation_finished.connect(func() -> void: oneshot = "")
	# night: violet spikes + teal accents glow like the plants
	glow = AnimatedSprite2D.new()
	glow.sprite_frames = _frames("_glow")
	glow.offset = sprite.offset
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glow.material = main.glow_mat
	sprite.add_child(glow)
	_play("idle")
	Game.noise.connect(_on_noise)
	_pick_roam()
	last_pos = global_position


func _physics_process(delta: float) -> void:
	if Game.dead:
		state = "leave"
	bite_cd -= delta
	think_t -= delta
	if think_t <= 0.0:
		think_t = 0.15
		_think()
	if hold_t > 0.0:
		hold_t -= delta
		velocity = Vector2.ZERO
	else:
		match state:
			"siege":
				_siege(delta)
			_:
				_move(delta)
	_animate(delta)


# ------------------------------------------------------------------ perception
func _think() -> void:
	if state == "leave":
		return
	if main.inside_hull(global_position) and bite_cd <= 0.0:
		for m in get_tree().get_nodes_in_group("crewmates"):
			if (m as Node2D).global_position.distance_to(global_position) < 18.0:
				bite_cd = 2.0
				m.bitten()
				Game.noise.emit(global_position, 120.0)
				break
	var d := global_position.distance_to(player.global_position)
	var sees := _can_see_player(d)
	if sees:
		last_seen = player.global_position
		lost_t = 0.0
		if state != "hunt":
			if not saw_player:
				Game.set_fast(false)
				Game.say("Er hat dich gesehen. Lauf.")
				_face(player.global_position - global_position)
				play_once("roar", 0.45)
				Game.moral = maxi(Game.moral - 6, 0)
				Game.stats_changed.emit()
			saw_player = true
			_go("hunt", last_seen)
		else:
			_route_to(last_seen)
		if d < 20.0 and bite_cd <= 0.0:
			_bite()
		return
	if state == "hunt":
		lost_t += 0.15
		if player.is_hidden and d < 70.0 and lost_t < 0.3:
			# watched you hide – remembers this spot
			_learn()
		if lost_t > 2.5:
			_go("investigate", last_seen)
			search_t = 6.0
		else:
			_route_to(last_seen)
		return
	# hidden player: remembered spots are checked
	if player.is_hidden and d < 34.0 and _remembered():
		Game.say("Er kennt das Versteck. Er hat es sich gemerkt.")
		actions.unhide()
		saw_player = true
		_go("hunt", player.global_position)
		return
	# blood smell
	if Game.bleeding and Game.scent_mask <= 0.0 and d < 230.0 and state != "siege":
		if not player.is_hidden or d < 60.0:
			_go("investigate", player.global_position + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20)))
			search_t = 5.0


func _can_see_player(d: float) -> bool:
	if player.is_hidden:
		var mode: String = player.hide_mode
		if mode == "plants" or mode == "leaves":
			return d < 14.0 and Game.bleeding
		return false
	var night: bool = Game.time_of_day >= 0.5 and Game.time_of_day < 0.92
	var radius := 90.0 if night else 150.0
	if player.lamp_on:
		radius = 240.0 if night else 170.0
	if d > radius:
		return false
	var space := get_world_2d().direct_space_state
	var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, -8), player.global_position + Vector2(0, -8))
	q.exclude = [get_rid(), player.get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty()


func _on_noise(pos: Vector2, radius: float) -> void:
	if state == "hunt" or state == "leave":
		return
	if global_position.distance_to(pos) < radius * 1.6:
		_go("investigate", pos + Vector2(rng.randf_range(-24, 24), rng.randf_range(-24, 24)))
		search_t = 7.0


func _spot_key() -> String:
	var h: Dictionary = actions.hidden_in
	if h.is_empty():
		return ""
	return "%s@%d,%d" % [h["label"], int((h["pos"] as Vector2).x / 16), int((h["pos"] as Vector2).y / 16)]


func _learn() -> void:
	var k := _spot_key()
	if k != "":
		Game.alien_memory[k] = int(Game.alien_memory.get(k, 0)) + 1


func _remembered() -> bool:
	var k := _spot_key()
	return k != "" and int(Game.alien_memory.get(k, 0)) >= 2


func _bite() -> void:
	bite_cd = 1.6
	_face(player.global_position - global_position)
	play_once("attack", 0.35)
	var part: String = Game.PARTS[rng.randi() % Game.PARTS.size()]
	var dmg := rng.randi_range(18, 30)
	Game.hurt(dmg, "Vom Dornläufer zerrissen.", part, "Biss")
	if not Game.dead:
		Game.say("Biss am %s! -%d Gesundheit." % [part, dmg])
	Game.noise.emit(global_position, 120.0)


# ------------------------------------------------------------------ movement
func _go(new_state: String, pos: Vector2) -> void:
	state = new_state
	_route_to(pos)


## Builds waypoints; going in or out of the hull uses the hatch or the breach.
func _route_to(pos: Vector2) -> void:
	target = pos
	waypoints = []
	var me_in: bool = main.inside_hull(global_position)
	var it_in: bool = main.inside_hull(pos)
	if me_in == it_in:
		waypoints = [pos]
		return
	var best := ""
	for id in ENTRANCES:
		if best == "" or global_position.distance_to(ENTRANCES[id]["out" if not me_in else "in"]) < global_position.distance_to(ENTRANCES[best]["out" if not me_in else "in"]):
			best = id
	var e: Dictionary = ENTRANCES[best]
	if me_in:
		waypoints = [e["in"], e["out"], pos]
	else:
		waypoints = [e["out"], e["in"], pos]


func _move(delta: float) -> void:
	if waypoints.is_empty():
		_arrived()
		return
	var wp: Vector2 = waypoints[0]
	# outside a barricaded entrance -> siege
	if not main.inside_hull(global_position) and waypoints.size() >= 2:
		for id in ENTRANCES:
			if wp == ENTRANCES[id]["out"] and actions.barricades.has(id) and global_position.distance_to(wp) < 12.0:
				_start_siege(id)
				return
	var to := wp - global_position
	if to.length() < 6.0:
		waypoints.pop_front()
		return
	var dir := to.normalized()
	if detour_t > 0.0:
		detour_t -= delta
		dir = (dir + detour * 1.4).normalized()
	velocity = dir * SPEED[state]
	move_and_slide()
	# stuck on a trunk -> sidestep
	if global_position.distance_to(last_pos) < SPEED[state] * delta * 0.25:
		stuck_t += delta
		if stuck_t > 0.5:
			detour = dir.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
			detour_t = 0.9
			stuck_t = 0.0
	else:
		stuck_t = 0.0
	last_pos = global_position


func _arrived() -> void:
	velocity = Vector2.ZERO
	match state:
		"investigate":
			search_t -= 0.15
			if search_t <= 0.0:
				_pick_roam()
			else:
				_route_to(target + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)))
		"leave":
			queue_free()
		"hunt":
			_go("investigate", last_seen)
			search_t = 5.0
		_:
			_pick_roam()


func _pick_roam() -> void:
	state = "roam"
	var p := Vector2.ZERO
	for i in 10:
		p = Vector2(rng.randf_range(80, MapData.MAP_SIZE.x - 80), rng.randf_range(80, MapData.MAP_SIZE.y - 80))
		if not main.inside_hull(p) and p.distance_to(global_position) < 500.0:
			break
	_route_to(p)


func leave() -> void:
	if state == "leave":
		return
	state = "leave"
	var edge := Vector2(-40 if global_position.x < MapData.MAP_SIZE.x / 2 else MapData.MAP_SIZE.x + 40, global_position.y)
	_route_to(edge)
	if siege_id != "":
		Game.say("Das Kratzen hört auf. Es wird hell.")
		siege_id = ""


# ------------------------------------------------------------------ siege
func _start_siege(id: String) -> void:
	state = "siege"
	siege_id = id
	siege_t = 0.0
	bang_t = 0.6
	velocity = Vector2.ZERO
	if not Game.barricade_hp.has(id):
		Game.barricade_hp[id] = ENTRANCES[id]["hp"]
	Game.set_fast(false)
	Game.say("Etwas kratzt an der %s." % ENTRANCES[id]["label"])
	main.on_siege(ENTRANCES[id]["label"])


func _siege(delta: float) -> void:
	siege_t += delta
	bang_t -= delta
	if not actions.barricades.has(siege_id):
		state = "hunt"
		siege_id = ""
		_route_to(last_seen if last_seen != Vector2.ZERO else player.global_position)
		return
	if bang_t <= 0.0:
		bang_t = rng.randf_range(1.0, 1.8)
		Game.barricade_hp[siege_id] = int(Game.barricade_hp[siege_id]) - 1
		Game.noise.emit(global_position, 90.0)
		if main.inside_hull(player.global_position):
			Game.moral = maxi(Game.moral - 1, 0)
			Game.stats_changed.emit()
		if int(Game.barricade_hp[siege_id]) <= 0:
			var label: String = ENTRANCES[siege_id]["label"]
			actions.break_barricade(siege_id)
			Game.barricade_hp.erase(siege_id)
			Game.say("Die %s gibt nach!" % label)
			siege_id = ""
			state = "hunt"
			_route_to(player.global_position)
			return
	# no sign of prey for a while -> gives up
	var calm: bool = player.is_hidden or not player.lamp_on
	if calm and siege_t > 18.0 and rng.randf() < delta * 0.25:
		Game.say("Das Kratzen hört auf. Vorerst.")
		siege_id = ""
		_pick_roam()


# ------------------------------------------------------------------ look
static var _cache := {}


static func _frames(suffix: String) -> SpriteFrames:
	if _cache.has(suffix):
		return _cache[suffix]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for a in ANIMS:
		var tex: Texture2D = load("res://art/alien/%s%s.png" % [a, suffix])
		for r in ROWS.size():
			var n := "%s_%s" % [a, ROWS[r]]
			sf.add_animation(n)
			sf.set_animation_speed(n, ANIMS[a][1])
			sf.set_animation_loop(n, ANIMS[a][2])
			for f in int(ANIMS[a][0]):
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(f * CELL, r * CELL, CELL, CELL)
				sf.add_frame(n, at)
	_cache[suffix] = sf
	return sf


func _play(a: String) -> void:
	var n := "%s_%s" % [a, facing]
	if sprite.animation != n:
		var fr := sprite.frame
		sprite.play(n)
		glow.play(n)
		if a in ["walk", "run"] and sprite.animation.begins_with(a):
			sprite.frame = fr
	glow.frame = sprite.frame


## One-shot animation (attack, roar, hit); movement pauses while it plays.
func play_once(a: String, hold := 0.0) -> void:
	oneshot = a
	hold_t = hold
	var n := "%s_%s" % [a, facing]
	sprite.play(n)
	glow.play(n)
	sprite.frame = 0


func _face(dir: Vector2) -> void:
	if dir.length() < 0.01:
		return
	if absf(dir.x) > absf(dir.y) * 0.8:
		facing = "right" if dir.x > 0.0 else "left"
	else:
		facing = "down" if dir.y > 0.0 else "up"


func _animate(delta: float) -> void:
	var moving := velocity.length() > 4.0
	if moving:
		_face(velocity)
	elif state == "siege" and siege_id != "":
		_face((ENTRANCES[siege_id]["in"] as Vector2) - global_position)
	elif state == "hunt":
		_face(player.global_position - global_position)
	if oneshot != "":
		glow.frame = sprite.frame
		return
	if state == "siege":
		_play("scratch")
	elif moving:
		_play("run" if state == "hunt" else "walk")
		sprite.speed_scale = clampf(velocity.length() / (70.0 if state == "hunt" else 40.0), 0.5, 1.6)
	elif state == "investigate":
		sprite.speed_scale = 1.0
		_play("sniff")
	else:
		sprite.speed_scale = 1.0
		_play("idle")
	glow.speed_scale = sprite.speed_scale
	glow.frame = sprite.frame
