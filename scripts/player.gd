extends CharacterBody2D
## Survivor: movement (keyboard + virtual stick), animation, flashlight.

const SPEED := 74.0
const SHEET := preload("res://art/player.png")
const CONE := preload("res://art/light_cone.png")
const RADIAL := preload("res://art/light_radial.png")
const LEAVES := preload("res://art/leaf_pile.png")
const BREATH := preload("res://audio/breath.wav")
const RingScript := preload("res://scripts/stat_ring.gd")
const GaugeScript := preload("res://scripts/o2_gauge.gd")
const DIRS := ["down", "up", "side"]
const FRAME := 128

var facing := Vector2.DOWN
var lamp_on := false
var hide_mode := ""
var sprite: AnimatedSprite2D
var lamp: PointLight2D
var glow: PointLight2D
var camera: Camera2D
var is_hidden := false
var leaf_pile: Sprite2D
var ring: Node2D
var o2_gauge: Node2D
var breath: AudioStreamPlayer
var stumble_t := 0.0      # > 0: stumbling (critical O2)
var stumble_cd := 2.0
var limp_t := 0.0


func _ready() -> void:
	var cs := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	cs.shape = circle
	cs.position = Vector2(0, -3)
	add_child(cs)

	var frames := SpriteFrames.new()
	for row in DIRS.size():
		var dir: String = DIRS[row]
		frames.add_animation("idle_" + dir)
		frames.set_animation_loop("idle_" + dir, true)
		frames.add_frame("idle_" + dir, _frame(row, 0))
		frames.add_animation("walk_" + dir)
		frames.set_animation_speed("walk_" + dir, 8.0)
		frames.set_animation_loop("walk_" + dir, true)
		for f in range(1, 5):
			frames.add_frame("walk_" + dir, _frame(row, f))
	ring = RingScript.new()
	ring.player = self
	add_child(ring)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = Vector2(-64, -120)   # 128px HD frames, feet at y=120
	sprite.scale = Vector2(0.25, 0.25)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.light_mask = 2 | 4
	add_child(sprite)
	sprite.play("idle_down")
	o2_gauge = GaugeScript.new()
	o2_gauge.player = self
	add_child(o2_gauge)
	breath = AudioStreamPlayer.new()
	var st := BREATH.duplicate() as AudioStreamWAV
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(st.get_length() * st.mix_rate)
	breath.stream = st
	breath.volume_db = -40.0
	add_child(breath)

	# Tiny personal glow: at night this is all you see. On purpose.
	glow = PointLight2D.new()
	glow.texture = RADIAL
	glow.texture_scale = 0.3
	glow.color = Color(0.75, 0.72, 0.62)
	glow.energy = 0.0
	glow.position = Vector2(0, -12)
	glow.range_item_cull_mask = 7
	add_child(glow)

	# Flashlight cone (texture origin = left centre).
	lamp = PointLight2D.new()
	lamp.texture = CONE
	lamp.offset = Vector2(CONE.get_width() / 2.0, 0)
	lamp.color = Color(1.0, 0.92, 0.76)
	lamp.energy = 1.25
	lamp.shadow_enabled = true
	lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	lamp.shadow_filter_smooth = 1.5
	lamp.position = Vector2(0, -14)
	lamp.range_item_cull_mask = 7
	lamp.shadow_item_cull_mask = 1
	lamp.enabled = false
	add_child(lamp)

	camera = Camera2D.new()
	camera.position = Vector2(0, -14)
	camera.zoom = Vector2(2.0, 2.0)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	add_child(camera)


func set_camera_limits(size: Vector2) -> void:
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size.x)
	camera.limit_bottom = int(size.y)


func _frame(row: int, col: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = SHEET
	t.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	return t


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if Game.stick_vector.length() > 0.15:
		input = Game.stick_vector.limit_length(1.0)
	if is_hidden or Game.dead:
		input = Vector2.ZERO
	velocity = input * SPEED * _speed_mult(delta)
	move_and_slide()
	_update_breath(delta)

	var moving := input.length() > 0.15
	if moving:
		facing = input.normalized()
	_update_anim(moving)
	lamp.rotation = lerp_angle(lamp.rotation, facing.angle(), clampf(14.0 * delta, 0.0, 1.0))


## Body state -> gait: hungry/thirsty/low morale = sluggish, hurt = limp,
## critical O2 = stumbling. Animation slows with it.
func _speed_mult(delta: float) -> float:
	var f: float = Game.move_factor()
	if Game.health < 30:
		limp_t += delta
		f *= 0.8 + 0.2 * absf(sin(limp_t * 5.0))
	var crit: bool = o2_gauge.state == GaugeScript.State.CRITICAL
	if crit:
		stumble_cd -= delta
		if stumble_cd <= 0.0:
			stumble_cd = randf_range(1.4, 2.8)
			stumble_t = 0.35
	if stumble_t > 0.0:
		stumble_t -= delta
		f *= 0.2
	sprite.speed_scale = clampf(f, 0.5, 1.0)
	return f


## Heavy breathing below 30 % O2 outside: louder and faster the lower it gets.
func _update_breath(delta: float) -> void:
	var o2: float = Game.oxygen
	var want := not Game.in_hull and o2 < 30.0 and not Game.dead
	if want:
		var k := 1.0 - o2 / 30.0
		breath.pitch_scale = lerpf(1.0, 1.4, k)
		breath.volume_db = move_toward(breath.volume_db, lerpf(-16.0, -3.0, k), delta * 20.0)
		if not breath.playing:
			breath.volume_db = -30.0
			breath.play()
	elif breath.playing:
		breath.volume_db = move_toward(breath.volume_db, -40.0, delta * 15.0)
		if breath.volume_db <= -39.0:
			breath.stop()


func _update_anim(moving: bool) -> void:
	var dir := "down"
	if absf(facing.x) > absf(facing.y) * 1.1:
		dir = "side"
		sprite.flip_h = facing.x < 0.0
	else:
		sprite.flip_h = false
		dir = "up" if facing.y < 0.0 else "down"
	var anim := ("walk_" if moving else "idle_") + dir
	if sprite.animation != anim:
		sprite.play(anim)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_lamp"):
		toggle_lamp()


func toggle_lamp() -> void:
	if is_hidden:
		Game.say("Lampe im Versteck? Mutig. Und dumm.")
		return
	set_lamp(not lamp_on)


## mode: "full" (locker, invisible), "plants" (crouched, barely visible),
## "leaves" (under a leaf pile), "tree" (up in the canopy).
func set_hidden(on: bool, mode: String, at: Vector2) -> void:
	is_hidden = on
	hide_mode = mode if on else ""
	if leaf_pile == null:
		leaf_pile = Sprite2D.new()
		leaf_pile.texture = LEAVES
		leaf_pile.offset = Vector2(0, -8)
		leaf_pile.light_mask = 2
		add_child(leaf_pile)
	leaf_pile.visible = on and mode == "leaves"
	sprite.offset = Vector2(-64, -120)
	if on:
		global_position = at
		glow.energy = 0.0
		match mode:
			"full", "leaves":
				sprite.modulate = Color(0, 0, 0, 0)
			"tree":
				sprite.offset = Vector2(-64, -190)
				sprite.modulate = Color(0.55, 0.6, 0.5, 0.8)
			_:
				sprite.modulate = Color(0.45, 0.5, 0.42, 0.45)
	else:
		sprite.modulate = Color.WHITE
		if at != Vector2.ZERO:
			global_position = at


func set_lamp(on: bool) -> void:
	lamp_on = on
	lamp.enabled = on
	Game.lamp_changed.emit(on)


## 0 = day, 1 = full night. Personal glow only matters in the dark.
func set_darkness(d: float) -> void:
	glow.energy = 0.0 if is_hidden else lerpf(0.0, 0.55, d)


func snap_facing(dir: Vector2) -> void:
	facing = dir.normalized()
	lamp.rotation = facing.angle()
	_update_anim(false)
