extends Node2D
## Space part (preview): the intact ship drifting through space, crew at their stations,
## star map overlay. Same hull and world coordinates as the wreck (main.gd).

const MapData := preload("res://scripts/map_data.gd")
const PlayerScript := preload("res://scripts/player.gd")
const RobotScript := preload("res://scripts/robot.gd")
const CrewmateScript := preload("res://scripts/crewmate.gd")
const StarmapScript := preload("res://scripts/starmap.gd")
const CombatScript := preload("res://scripts/combat.gd")

const INTERIOR_TEX := preload("res://art/space/ship_interior_intact.png")
const SHELL_TEX := preload("res://art/space/ship_shell.png")
const STARS_TEX := preload("res://art/space/stars.png")
const STARS_FAR_TEX := preload("res://art/space/stars_far.png")
const PLANET_TEX := preload("res://art/space/planet_jungle.png")
const PLUME_TEX := preload("res://art/space/plume.png")
const RADIAL := preload("res://art/light_radial.png")

const INTERIOR_POS := Vector2(840, 556)
const SHELL_POS := Vector2(832, 536)
const NOZZLES := [Vector2(838, 616), Vector2(838, 664)]
const SHIP_NAME := "Lumen"

## crew stations: roster idx -> [position, facing]
const STATIONS := [
	[Vector2(1124, 618), Vector2.UP],      # cockpit, pilot seat
	[Vector2(890, 648), Vector2.LEFT],     # reactor
	[Vector2(1032, 688), Vector2.RIGHT],   # med bay
]

var player: CharacterBody2D
var plumes: Array[Sprite2D] = []
var starmap: CanvasLayer
var hud: CanvasLayer
var robot_line: Label
var t := 0.0
var planet: Sprite2D
var world: Node2D
var combat: Node
var amb: CanvasModulate


func _ready() -> void:
	if Game.crew.is_empty():
		Game.start_run([0, 7, 5, 10])
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.04))
	_build_space()

	var shell := Sprite2D.new()
	shell.texture = SHELL_TEX
	shell.centered = false
	shell.position = SHELL_POS
	add_child(shell)
	for n in NOZZLES:
		var p := Sprite2D.new()
		p.texture = PLUME_TEX
		p.position = n - Vector2(32, 0)
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		p.material = mat
		add_child(p)
		plumes.append(p)

	var interior := Sprite2D.new()
	interior.texture = INTERIOR_TEX
	interior.centered = false
	interior.position = INTERIOR_POS
	interior.scale = Vector2(0.25, 0.25)
	interior.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(interior)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	_build_walls()

	player = PlayerScript.new()
	player.position = Vector2(1000, 660)
	world.add_child(player)
	player.set_camera_limits(Vector2(2048, 1280))
	player.camera.zoom = Vector2(Game.zoom, Game.zoom)
	var robot := RobotScript.new()
	robot.target = player
	robot.position = player.position + Vector2(12, 2)
	world.add_child(robot)

	var n := 0
	for c in Game.crew:
		if c == Game.leader() or not c["alive"]:
			continue
		var mate := CrewmateScript.new()
		mate.data = c
		var st: Array = STATIONS[n % STATIONS.size()]
		mate.position = st[0]
		world.add_child(mate)
		mate.facing = st[1]
		n += 1

	# warm-white ceiling lights + soft glow from screens / reactor
	for l in [[Vector2(900, 612), 0.9, Color(0.85, 0.9, 1.0)], [Vector2(1010, 640), 1.1, Color(0.9, 0.92, 1.0)],
			[Vector2(1140, 626), 0.8, Color(0.8, 0.95, 1.0)], [Vector2(868, 645), 0.45, Color(0.45, 1.0, 0.9)],
			[Vector2(1162, 657), 0.4, Color(0.45, 0.95, 0.9)]]:
		var pl := PointLight2D.new()
		pl.texture = RADIAL
		pl.position = l[0]
		pl.texture_scale = l[1]
		pl.color = l[2]
		pl.energy = 0.55
		add_child(pl)
	amb = CanvasModulate.new()
	amb.color = Color(0.78, 0.8, 0.88)
	add_child(amb)

	_build_hud()
	starmap = StarmapScript.new()
	starmap.visible = false
	add_child(starmap)
	starmap.closed.connect(func() -> void: hud.visible = true)
	combat = CombatScript.new()
	add_child(combat)
	combat.setup(self)

	if "--shots" in OS.get_cmdline_user_args():
		_run_shots()


func _build_space() -> void:
	# far stars drift slowly (we're moving), near layer + nebula a bit faster, planet almost static
	var layers := [[STARS_FAR_TEX, 0.05, Vector2(-2, 0)], [STARS_TEX, 0.15, Vector2(-7, 0)]]
	for l in layers:
		var px := Parallax2D.new()
		px.scroll_scale = Vector2(l[1], l[1])
		px.repeat_size = Vector2(512, 512)
		px.repeat_times = 4
		px.autoscroll = l[2]
		px.z_index = -20
		var s := Sprite2D.new()
		s.texture = l[0]
		s.centered = false
		px.add_child(s)
		add_child(px)
	# planet: far away, so it stays put on screen (follows the camera), behind the ship
	planet = Sprite2D.new()
	planet.texture = PLANET_TEX
	planet.z_index = -18
	add_child(planet)


func _build_walls() -> void:
	var body := StaticBody2D.new()
	add_child(body)
	for r in MapData.WALLS:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.position + r.size / 2
		body.add_child(cs)
	for r in [Rect2(856, 630, 30, 40), Rect2(981, 625, 63, 28), Rect2(1110, 590, 62, 20), Rect2(869, 669, 52, 38),
			Rect2(1044, 673, 40, 32), Rect2(1142, 661, 40, 24)]:
		var cs := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		cs.shape = sh
		cs.position = r.position + r.size / 2
		body.add_child(cs)


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	var box := VBoxContainer.new()
	box.position = Vector2(10, 8)
	box.add_theme_constant_override("separation", 2)
	hud.add_child(box)
	box.add_child(_label("%s · Sektor Arven · Tag 3" % SHIP_NAME, 10, Color("e8dfc6")))
	for s in [["Hülle", 0.92, Color("c9cfd2")], ["Energie", 0.75, Color("6fd6c8")], ["Treibstoff", 0.6, Color("e0a84a")],
			["Vorräte", 0.45, Color("a3c46a")]]:
		box.add_child(_bar(s[0], s[1], s[2]))
	var btn := Button.new()
	btn.text = "Sternenkarte"
	btn.add_theme_font_size_override("font_size", 10)
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.offset_left = -96
	btn.offset_right = -10
	btn.offset_top = 8
	btn.offset_bottom = 30
	btn.pressed.connect(open_map)
	hud.add_child(btn)
	robot_line = _label("", 9, Color("cfe8e2"))
	robot_line.anchor_left = 0.0
	robot_line.anchor_right = 1.0
	robot_line.anchor_top = 1.0
	robot_line.anchor_bottom = 1.0
	robot_line.offset_top = -40
	robot_line.offset_bottom = -22
	robot_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var talk := CanvasLayer.new()
	talk.layer = 15
	add_child(talk)
	talk.add_child(robot_line)


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	return l


func _bar(name: String, v: float, col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := _label(name, 8, Color("bdb6a4"))
	l.custom_minimum_size = Vector2(52, 0)
	row.add_child(l)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(70, 5)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.color = Color(0, 0, 0, 0.55)
	var fill := ColorRect.new()
	fill.color = col
	fill.size = Vector2(70 * v, 5)
	bar.add_child(fill)
	row.add_child(bar)
	return row


func open_map() -> void:
	hud.visible = false
	starmap.visible = true


func _process(delta: float) -> void:
	t += delta
	var cam: Camera2D = get_viewport().get_camera_2d()
	if cam == null:
		return
	planet.global_position = cam.get_screen_center_position() + Vector2(255, 150) / cam.zoom
	planet.scale = Vector2(0.6, 0.6) / cam.zoom
	for i in plumes.size():
		var f := 0.85 + 0.15 * sin(t * 23.0 + i * 1.7) * sin(t * 7.0 + i)
		plumes[i].scale = Vector2(f, 0.9 + 0.1 * f)
		plumes[i].modulate.a = 0.75 + 0.25 * f


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_M:
		if starmap.visible:
			starmap.close()
		else:
			open_map()


# ------------------------------------------------------------------ preview screenshots
func _run_shots() -> void:
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var shots := [
		["s0_all_schiff_uebersicht", Vector2(962, 672), Vector2.DOWN, "wide",
			"Antrieb stabil. Crew mittelmäßig. Ich: hervorragend."],
		["s1_all_schiff_hauptraum", Vector2(962, 672), Vector2.DOWN, "map_off",
			"Kurs liegt an. Ich hätte einen besseren, aber mich fragt ja keiner."],
		["s2_all_schiff_cockpit", Vector2(1122, 652), Vector2.RIGHT, "map_off",
			"Sensoren melden: viel Nichts. Mit Sternen drin."],
		["s3_sternenkarte", Vector2(1000, 660), Vector2.DOWN, "map", ""],
		["s4_sternenkarte_fremde", Vector2(1000, 660), Vector2.DOWN, "map_race", ""],
		["s5_kampf_pause", Vector2(1000, 660), Vector2.RIGHT, "combat",
			"Pause. Gut. Panik in Zeitlupe ist effizienter."],
		["s6_entern", Vector2(990, 666), Vector2.DOWN, "board",
			"Besuch. Bewaffnet. Ich hätte aufgeräumt."],
	]
	for s in shots:
		player.global_position = s[1]
		player.snap_facing(s[2])
		robot_line.text = s[4]
		player.camera.zoom = Vector2(0.95, 0.95) if s[3] == "wide" else Vector2(Game.zoom, Game.zoom)
		match s[3]:
			"wide":
				starmap.close()
			"map_off":
				starmap.close()
			"map":
				open_map()
				starmap.select_by_name("Kessra IV")
			"combat":
				starmap.close()
				hud.visible = false
				combat.set_active(true)
			"board":
				combat.start_boarding()
				combat.set_active(true)
				amb.color = Color(0.5, 0.42, 0.44)
			"map_race":
				open_map()
				starmap.select_by_name("Signal: Khar")
		for i in 3:
			await get_tree().process_frame
		player.camera.reset_smoothing()
		for i in 20:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join(s[0] + ".png"))
		print("shot saved: ", s[0])
	get_tree().quit()
