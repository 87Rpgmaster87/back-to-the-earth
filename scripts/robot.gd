extends Node2D
## Robot companion: hovering scaled sphere, follows the player at shoulder height.
## Personality + scanning come in M3; for now it floats along and judges silently.

const SHEET := preload("res://art/robot.png")
const SHADOW_COL := Color(0, 0, 0, 0.28)
const FRAME := 48

var target: Node2D
var sprite: AnimatedSprite2D
var t := 0.0


func _ready() -> void:
	var frames := SpriteFrames.new()
	frames.add_animation("hover")
	frames.set_animation_speed("hover", 3.0)
	frames.set_animation_loop("hover", true)
	for i in SHEET.get_width() / FRAME:
		var a := AtlasTexture.new()
		a.atlas = SHEET
		a.region = Rect2(i * FRAME, 0, FRAME, FRAME)
		frames.add_frame("hover", a)
	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.scale = Vector2(0.25, 0.25)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.light_mask = 2 | 4
	add_child(sprite)
	sprite.play("hover")


func _draw() -> void:
	draw_set_transform(Vector2(0, 0), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 4.0, SHADOW_COL)


func _process(delta: float) -> void:
	if target == null:
		return
	t += delta
	var side := -1.0 if target.get("facing") != null and (target.get("facing") as Vector2).x > 0.0 else 1.0
	var goal := target.global_position + Vector2(12.0 * side, 2.0)
	if global_position.distance_to(goal) > 60.0:
		global_position = goal
	global_position = global_position.lerp(goal, clampf(3.0 * delta, 0.0, 1.0))
	sprite.position = Vector2(0, -20.0 + sin(t * 2.6) * 1.5)
	sprite.flip_h = side > 0.0
	visible = not Game.dead
