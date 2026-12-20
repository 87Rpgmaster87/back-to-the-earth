extends CharacterBody2D
## A crew member inside the wreck. Same sprite as the player, tinted by roster colour
## (the child is smaller). Idles, potters between a few spots, talks in speech bubbles.

const SHEET := preload("res://art/player.png")
const Crew := preload("res://scripts/crew.gd")
const DIRS := ["down", "up", "side"]
const FRAME := 128
const SPEED := 26.0

var data: Dictionary
var main: Node            # entry of Game.crew
var idx := 0
var spots: Array = []
var target := Vector2.ZERO
var wait_t := 0.0
var sprite: AnimatedSprite2D
var bubble: Label
var bubble_t := 0.0
var bubble_layer: CanvasLayer
var facing := Vector2.DOWN
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	add_to_group("crewmates")
	idx = data["idx"]
	var cs := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 4.0
	cs.shape = shape
	add_child(cs)
	collision_layer = 0
	var frames := SpriteFrames.new()
	for row in DIRS.size():
		var dir: String = DIRS[row]
		frames.add_animation("idle_" + dir)
		frames.add_frame("idle_" + dir, _frame(row, 0))
		frames.add_animation("walk_" + dir)
		frames.set_animation_speed("walk_" + dir, 7.0)
		for f in range(1, 5):
			frames.add_frame("walk_" + dir, _frame(row, f))
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = Vector2(-64, -120)
	var sc := 0.25 if idx != 17 else 0.19   # Tobi (11) is a kid
	sprite.scale = Vector2(sc, sc)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.light_mask = 2 | 4
	sprite.self_modulate = Crew.ROSTER[idx][5]
	add_child(sprite)
	sprite.play("idle_down")
	bubble = Label.new()
	bubble.add_theme_font_size_override("font_size", 7)
	bubble.add_theme_color_override("font_color", Color("e8dfc6"))
	bubble.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	bubble.add_theme_constant_override("outline_size", 3)
	bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	bubble.size = Vector2(120, 30)
	bubble.visible = false
	# screen-space layer: speech stays readable at night (CanvasModulate doesn't touch it)
	bubble_layer = CanvasLayer.new()
	bubble_layer.layer = 5
	add_child(bubble_layer)
	bubble_layer.add_child(bubble)
	target = global_position
	wait_t = rng.randf_range(1.0, 6.0)


func first_name() -> String:
	var n: String = Crew.ROSTER[idx][0]
	if "„" in n:
		return n.get_slice("„", 1).get_slice("“", 0)
	return n.replace("Dr. ", "").replace("Bruder ", "").split(" ")[0]


func say(text: String, time := 3.6) -> void:
	bubble.text = text
	bubble.visible = true
	bubble_t = time


func _physics_process(delta: float) -> void:
	if bubble_t > 0.0 and main:
		var p: Vector2 = main.player.global_position
		bubble.visible = main.inside_hull(p) or p.distance_to(global_position) < 140.0
	if bubble.visible:
		var head := Vector2(0, -36 if idx != 17 else -30)
		var sp := get_global_transform_with_canvas() * head
		bubble.position = sp - Vector2(60, 30)
	if bubble_t > 0.0:
		bubble_t -= delta
		if bubble_t <= 0.0:
			bubble.visible = false
	var to := target - global_position
	var moving := to.length() > 3.0
	if moving:
		velocity = to.normalized() * SPEED * (0.6 if "Bein" in String(data.get("injury", "")) else 1.0)
		facing = velocity.normalized()
		var before := global_position
		move_and_slide()
		if global_position.distance_to(before) < 0.05:
			target = global_position   # blocked by furniture: stay
	else:
		velocity = Vector2.ZERO
		wait_t -= delta
		if wait_t <= 0.0 and spots.size() > 0 and bubble_t <= 0.0:
			wait_t = rng.randf_range(6.0, 16.0)
			target = spots[rng.randi() % spots.size()] + Vector2(rng.randf_range(-8, 8), rng.randf_range(-6, 6))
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


func face(p: Vector2) -> void:
	facing = (p - global_position).normalized()


## Bitten by an alien that got inside.
func bitten() -> void:
	if data["injury"] == "" or data["injury"] == "Biss":
		if data["injury"] == "Biss":
			data["alive"] = false
			data["injury"] = "vom Dornläufer getötet"
			Game.crew_died(data)
			queue_free()
			return
		data["injury"] = "Biss"
		say("AAH! Mein Arm!", 2.5)
	else:
		data["alive"] = false
		data["injury"] = "vom Dornläufer getötet"
		Game.crew_died(data)
		queue_free()


func _frame(row: int, col: int) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = SHEET
	t.region = Rect2(col * FRAME, row * FRAME, FRAME, FRAME)
	return t
