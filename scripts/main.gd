extends Node2D
## Builds the M1 world: wreck + jungle, lights, day/night cycle, HUD.

const MapData := preload("res://scripts/map_data.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const CharScreenScript := preload("res://scripts/charscreen.gd")
const AlienScript := preload("res://scripts/alien.gd")
const SocialScript := preload("res://scripts/social.gd")
const DialogScript := preload("res://scripts/dialog.gd")
const Story := preload("res://scripts/story.gd")
const ActionsScript := preload("res://scripts/actions.gd")
const RobotScript := preload("res://scripts/robot.gd")
const Crew := preload("res://scripts/crew.gd")

const GROUND := preload("res://art/ground.png")
const RADIAL := preload("res://art/light_radial.png")
const ROOF_TEX := preload("res://art/ship_roof.png")
const INTERIOR_TEX := preload("res://art/ship_interior.png")
const ROOF_POS := Vector2(832, 536)
const INTERIOR_POS := Vector2(840, 556)
const HD_SCALE := 0.25
## night bioluminescence (M87 neon references): shared material, one parameter per frame
var glow_mat := ShaderMaterial.new()
var glow_tex := {}
var glow_t := 0.0
## Light masks: 1 = floor (receives shadows), 2 = walls/props/characters (lit, never shadowed)
const MASK_FLOOR := 1
const MASK_SOLID := 2
## 4 = ship walls/interior: only these (plus floor) get the ship's emergency lamps
const MASK_SHIP := 4

## type -> [texture, hframes, base_pad, collider(Vector2 size or radius float), occluder size]
var PROPS := {
	"debris": [preload("res://art/debris.png"), 3, 4, Vector2(26, 10), Vector2(22, 6)],
}
var roof: Sprite2D
var roof_alpha := 1.0

const DAY_LENGTH := 600.0  # seconds for a full day in the prototype
## [t, ambient colour]
const AMBIENT_KEYS := [
	[0.00, Color(0.80, 0.78, 0.71)],
	[0.40, Color(0.80, 0.78, 0.71)],
	[0.46, Color(0.47, 0.36, 0.33)],
	[0.52, Color(0.035, 0.04, 0.05)],
	[0.90, Color(0.035, 0.04, 0.05)],
	[0.95, Color(0.42, 0.37, 0.38)],
	[1.00, Color(0.80, 0.78, 0.71)],
]

var player: CharacterBody2D
var hud: CanvasLayer
var charscreen: CanvasLayer
var alien_spawn_cd := 25.0
var social: Node
var dialog: Node
var actions: Node
var prop_nodes: Array = []
var ambient: CanvasModulate
var world: Node2D
var lamps: Array[PointLight2D] = []
var freeze_time := false
var was_night := false
var seen_areas := {}
var was_inside := true
var area_timer := 0.0

const AREA_LINES := {
	"Hauptraum": "Hauptraum. Platz für vier. Wenn sich alle mögen.",
	"Cockpit": "Cockpit. Navigation tot. Der Kaffee auch.",
	"Lager": "Lager. Mehr Rost als Vorräte.",
}


func _ready() -> void:
	if not Game.resumed:
		Game.time_of_day = 0.36
	glow_mat.shader = preload("res://shaders/glow.gdshader")
	if Game.crew.is_empty():
		Game.start_run([0, 5, 10, 17])

	var ground := Sprite2D.new()
	ground.texture = GROUND
	ground.centered = false
	add_child(ground)

	# ship interior (M87's paint-over, 4x resolution)
	var interior := Sprite2D.new()
	interior.texture = INTERIOR_TEX
	interior.centered = false
	interior.position = INTERIOR_POS
	interior.scale = Vector2(HD_SCALE, HD_SCALE)
	interior.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	interior.light_mask = MASK_FLOOR | MASK_SHIP
	add_child(interior)

	var decals := Node2D.new()
	add_child(decals)

	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)

	_build_walls()
	_build_bounds()
	for o in MapData.OBJECTS:
		prop_nodes.append(_spawn_prop(o[0], o[1], Vector2(o[2], o[3])))
	# roof: y-sorted at the ship's bottom edge, fades out while the player is inside
	roof = Sprite2D.new()
	roof.texture = ROOF_TEX
	roof.centered = false
	roof.position = Vector2(ROOF_POS.x, 716)
	roof.offset = Vector2(0, ROOF_POS.y - 716)
	roof.light_mask = MASK_SOLID
	world.add_child(roof)
	for l in MapData.LAMPS:
		_spawn_lamp(decals, Vector2(l[0], l[1]), l[2])

	player = PlayerScript.new()
	player.position = MapData.SPAWN
	world.add_child(player)
	player.set_camera_limits(MapData.MAP_SIZE)
	var lead := Game.leader()
	if not lead.is_empty():
		player.sprite.self_modulate = Crew.ROSTER[lead["idx"]][5]
		if lead["injury"] != "" and not Game.resumed:
			Game.health = 65
			var inj: String = lead["injury"]
			if "Bein" in inj:
				Game.add_injury("Linkes Bein", "Bruch")
			elif "Arm" in inj:
				Game.add_injury("Rechter Arm", "Schnitt")
			elif "Rippen" in inj:
				Game.add_injury("Rumpf", "Bruch")
			else:
				Game.add_injury("Kopf", "Gehirnerschütterung")
			Game.health_changed.emit(65)
	var robot := RobotScript.new()
	robot.target = player
	robot.position = MapData.SPAWN + Vector2(12, 2)
	world.add_child(robot)

	ambient = CanvasModulate.new()
	ambient.add_to_group("canvas_modulate")
	add_child(ambient)

	hud = HudScript.new()
	add_child(hud)
	hud.camera = player.camera
	player.camera.zoom = Vector2(Game.zoom, Game.zoom)
	hud.lamp_pressed.connect(player.toggle_lamp)
	hud.cycle_pressed.connect(skip_phase)
	charscreen = CharScreenScript.new()
	add_child(charscreen)
	hud.inventory_pressed.connect(charscreen.toggle)

	actions = ActionsScript.new()
	add_child(actions)
	actions.setup(self, player, world, MapData.OBJECTS, prop_nodes)
	actions.prompt_changed.connect(hud.set_prompt)
	actions.progress_changed.connect(hud.set_progress)
	hud.action_pressed.connect(actions.activate)
	actions.fell_prompt_changed.connect(hud.set_fell_prompt)
	hud.fell_pressed.connect(actions.activate_fell)
	Game.died.connect(_on_died)
	social = SocialScript.new()
	add_child(social)
	social.setup(self, actions, world)
	dialog = DialogScript.new()
	dialog.main = self
	add_child(dialog)
	social.dialog = dialog
	Game.crew_changed.connect(_on_crew_changed)
	if Game.resumed:
		_restore_world(Game.loaded_world)

	_update_cycle(0.0)
	if "--shots" in OS.get_cmdline_user_args():
		_run_shots()
	else:
		if Game.resumed:
			Game.resumed = false
		else:
			_intro()


func _intro() -> void:
	await get_tree().create_timer(1.0).timeout
	Game.say("Notsystem: Absturz überlebt. Glückwunsch. Das war der leichte Teil.")
	await get_tree().create_timer(5.0).timeout
	for c in Game.crew:
		if c["injury"] != "":
			var r: Array = Crew.ROSTER[c["idx"]]
			Game.say("Crew-Bericht: %s (%s) – %s." % [r[0], r[1], c["injury"]])
			await get_tree().create_timer(5.0).timeout
	Game.say("Es wird dunkel. Die Lampe hilft beim Sehen. Und beim Gesehenwerden.")
	await get_tree().create_timer(4.0).timeout
	social.story("intro", Story.intro())


# ------------------------------------------------------------------ world
func _occluder(size: Vector2, centre: Vector2) -> LightOccluder2D:
	var occ := LightOccluder2D.new()
	var poly := OccluderPolygon2D.new()
	var h := size / 2.0
	poly.polygon = PackedVector2Array([
		centre + Vector2(-h.x, -h.y), centre + Vector2(h.x, -h.y),
		centre + Vector2(h.x, h.y), centre + Vector2(-h.x, h.y)])
	occ.occluder = poly
	return occ


func _build_walls() -> void:
	for r: Rect2 in MapData.WALLS + MapData.FURNITURE:
		var body := StaticBody2D.new()
		body.position = r.position
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		cs.shape = shape
		cs.position = r.size / 2.0
		body.add_child(cs)
		if r in MapData.WALLS:
			body.add_child(_occluder(r.size, r.size / 2.0))
		add_child(body)


func _build_bounds() -> void:
	var s: Vector2 = MapData.MAP_SIZE
	var rects := [Rect2(-64, -64, s.x + 128, 64), Rect2(-64, s.y, s.x + 128, 64),
		Rect2(-64, 0, 64, s.y), Rect2(s.x, 0, 64, s.y)]
	for r: Rect2 in rects:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		cs.shape = shape
		cs.position = r.position + r.size / 2.0
		body.add_child(cs)
		add_child(body)


func _spawn_prop(type: String, variant: int, pos: Vector2) -> Node2D:
	var def: Array
	if PROPS.has(type):
		def = PROPS[type]
	elif MapData.FLORA.has(type):
		var f: Array = MapData.FLORA[type]
		var col = f[3]
		var occ = null
		if col is float:
			occ = Vector2(col * 1.2, col * 0.6)
		elif col is Vector2:
			occ = (col as Vector2) * 0.9
		def = [load("res://art/flora_%s.png" % type), 3, f[2], col, occ]
	else:
		return null
	var tex: Texture2D = def[0]
	var hframes: int = def[1]
	var pad: int = def[2]
	var holder: Node2D
	if def[3] == null:
		holder = Node2D.new()
	else:
		var body := StaticBody2D.new()
		var cs := CollisionShape2D.new()
		if def[3] is float:
			var c := CircleShape2D.new()
			c.radius = def[3]
			cs.shape = c
		else:
			var rs := RectangleShape2D.new()
			rs.size = def[3]
			cs.shape = rs
			cs.position = Vector2(0, -rs.size.y / 2.0 + 2.0)
		body.add_child(cs)
		holder = body
	holder.position = pos
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.hframes = hframes
	spr.frame = variant % hframes
	spr.centered = false
	spr.light_mask = MASK_SOLID
	if MapData.SHIP_RECT.has_point(pos):
		spr.light_mask = MASK_SOLID | MASK_SHIP
	var fw := tex.get_width() / float(hframes)
	var fh := tex.get_height()
	spr.offset = Vector2(roundf(-fw / 2.0), -fh + pad)
	holder.add_child(spr)
	if MapData.FLORA.has(type):
		if not glow_tex.has(type):
			var gp := "res://art/flora_%s_glow.png" % type
			glow_tex[type] = load(gp) if ResourceLoader.exists(gp) else null
		if glow_tex[type] != null:
			var g := Sprite2D.new()
			g.texture = glow_tex[type]
			g.hframes = hframes
			g.frame = spr.frame
			g.centered = false
			g.offset = spr.offset
			g.material = glow_mat
			holder.add_child(g)
	if def[4] != null:
		var osz: Vector2 = def[4]
		holder.add_child(_occluder(osz, Vector2(0, -osz.y / 2.0 + 2.0)))
	world.add_child(holder)
	return holder


func _spawn_lamp(parent: Node2D, pos: Vector2, flicker: bool) -> void:
	var light := PointLight2D.new()
	light.texture = RADIAL
	light.texture_scale = 0.85
	light.color = Color(0.86, 0.58, 0.30)
	light.energy = 0.85
	light.shadow_enabled = true
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	light.range_item_cull_mask = MASK_FLOOR | MASK_SHIP
	light.shadow_item_cull_mask = MASK_FLOOR
	light.position = pos
	light.set_meta("flicker", flicker)
	light.set_meta("base", 0.85)
	parent.add_child(light)
	lamps.append(light)


func _on_died(reason: String) -> void:
	Game.delete_save()   # tot ist tot
	player.set_lamp(false)
	hud.show_death(reason)
	if freeze_time:   # screenshot mode: no restart
		return
	await get_tree().create_timer(6.0).timeout
	Game.reset_run()
	Game.crew = []
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


# ------------------------------------------------------------------ story hooks
var mourned := {}


func _on_crew_changed() -> void:
	for c in Game.crew:
		if not c["alive"] and not mourned.has(c["idx"]) and c["injury"] != "beim Absturz gestorben":
			mourned[c["idx"]] = true
			var cast: Dictionary = social.pick_cast(int(c["idx"]))
			if cast.has("A"):
				cast["B"] = int(c["idx"])
				social.story("death_%d" % c["idx"], Story.crew_death(), cast)


func on_siege(label: String) -> void:
	if inside_hull(player.global_position):
		social.story("siege_%d" % Game.day, Story.siege(label))


# ------------------------------------------------------------------ saving
var save_t := 60.0


func world_state() -> Dictionary:
	var done := []
	for sp in actions.spots:
		if sp["kind"] == "search" and sp.get("done", false):
			done.append("%s@%d,%d" % [sp["label"], int(sp["pos"].x), int(sp["pos"].y)])
	return {"px": player.global_position.x, "py": player.global_position.y,
		"barricades": actions.barricades.keys(), "done": done}


func _restore_world(w: Dictionary) -> void:
	if w.is_empty():
		return
	player.global_position = Vector2(float(w.get("px", MapData.SPAWN.x)), float(w.get("py", MapData.SPAWN.y)))
	var keep_scrap := Game.scrap
	var hp := Game.barricade_hp.duplicate()
	for sp in actions.spots:
		if sp["kind"] == "barricade" and sp["id"] in w.get("barricades", []):
			Game.scrap = 99
			actions.build_barricade(sp)
		elif sp["kind"] == "search" and ("%s@%d,%d" % [sp["label"], int(sp["pos"].x), int(sp["pos"].y)]) in w.get("done", []):
			sp["done"] = true
	Game.scrap = keep_scrap
	Game.barricade_hp = hp
	Game.scrap_changed.emit(Game.scrap)
	Game.health_changed.emit(Game.health)
	Game.say("Weiter geht's. Tag %d. Das Wrack hat auf dich gewartet." % Game.day)


func save_now() -> void:
	if not freeze_time and not Game.dead:
		Game.save_run(world_state())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_now()


# ------------------------------------------------------------------ aliens
## Dusk: one Dornläufer, night: two, day: they leave.
func _alien_director(delta: float) -> void:
	var t := Game.time_of_day
	var want := 0
	if t >= 0.42 and t < 0.55:
		want = 1
	elif t >= 0.55 and t < 0.92:
		want = 2
	var list := get_tree().get_nodes_in_group("aliens")
	var active := list.filter(func(a: Node) -> bool: return a.state != "leave")
	if active.size() > want:
		for i in active.size() - want:
			active[i].leave()
		return
	alien_spawn_cd -= delta
	if active.size() < want and alien_spawn_cd <= 0.0 and not Game.dead:
		alien_spawn_cd = randf_range(20.0, 40.0)
		var p := Vector2.ZERO
		for i in 20:
			var side := randi() % 4
			p = [Vector2(30, randf_range(100, 1180)), Vector2(2018, randf_range(100, 1180)),
				Vector2(randf_range(100, 1950), 30), Vector2(randf_range(100, 1950), 1250)][side]
			if p.distance_to(player.global_position) > 420.0:
				break
		spawn_alien(p)
		if active.is_empty():
			Game.say("Irgendwo im Dickicht knackt es. Nicht der Wind.")


func spawn_alien(p: Vector2) -> Node:
	var a := AlienScript.new()
	a.main = self
	a.player = player
	a.actions = actions
	a.position = p
	world.add_child(a)
	return a


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	_update_cycle(delta)
	var target := 0.0 if inside_hull(player.global_position) else 1.0
	roof_alpha = move_toward(roof_alpha, target, delta * 3.0)
	roof.modulate.a = roof_alpha
	for l in lamps:
		if l.get_meta("flicker"):
			var b: float = l.get_meta("base")
			l.energy = b * (0.15 if randf() < 0.06 else randf_range(0.8, 1.0))
	Game.in_hull = inside_hull(player.global_position)
	if not freeze_time:
		save_t -= delta
		if save_t <= 0.0:
			save_t = 60.0
			save_now()
		_alien_director(delta)
		Game.tick_survival(delta, inside_hull(player.global_position), DAY_LENGTH)
	area_timer -= delta
	if area_timer <= 0.0:
		area_timer = 0.25
		_check_areas()


func _update_cycle(delta: float) -> void:
	if not freeze_time:
		var before := Game.time_of_day
		Game.time_of_day = fmod(Game.time_of_day + delta / DAY_LENGTH, 1.0)
		if Game.time_of_day < before:
			Game.day += 1
	var t := Game.time_of_day
	ambient.color = ambient_for(t)
	var darkness := 1.0 - clampf((ambient.color.v - 0.04) / 0.7, 0.0, 1.0)
	player.set_darkness(darkness)
	glow_t += delta
	var night_glow := clampf((darkness - 0.45) / 0.45, 0.0, 1.0)
	glow_mat.set_shader_parameter("strength", night_glow * (0.85 + 0.15 * sin(glow_t * 1.3)))
	var night := t >= 0.5 and t < 0.92
	if night and not was_night:
		Game.say("Die Nacht kommt. Hier nimmt sie ihren Job ernst.")
		Game.set_fast(false)
		if inside_hull(player.global_position) and not freeze_time:
			social.story("first_night", Story.first_night())
	elif was_night and not night:
		Game.say("Morgen. Du lebst noch. Statistisch gesehen überraschend.")
		save_now()
		if not freeze_time:
			social.story("morning_%d" % Game.day, Story.morning())
	was_night = night


static func hull_profile(x: float) -> float:
	if x >= 846.0 and x < 900.0:
		return 76.0 * pow(sin((x - 846.0) / 54.0 * PI / 2.0), 0.6)
	if x >= 900.0 and x < 1080.0:
		return 76.0
	if x >= 1080.0 and x <= 1210.0:
		return 76.0 * pow(maxf(cos((x - 1080.0) / 130.0 * PI / 2.0), 0.0), 0.7)
	return 0.0


static func inside_hull(p: Vector2) -> bool:
	return absf(p.y - 640.0) <= hull_profile(p.x) - 2.0


func ambient_for(t: float) -> Color:
	for i in range(AMBIENT_KEYS.size() - 1):
		var a: Array = AMBIENT_KEYS[i]
		var b: Array = AMBIENT_KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var k: float = (t - a[0]) / maxf(b[0] - a[0], 0.0001)
			return (a[1] as Color).lerp(b[1], k)
	return AMBIENT_KEYS[0][1]


func skip_phase() -> void:
	var t := Game.time_of_day
	if t < 0.40 or t >= 0.95:
		Game.time_of_day = 0.43   # -> dusk
	elif t < 0.52:
		Game.time_of_day = 0.53   # -> night
	else:
		Game.time_of_day = 0.93   # -> dawn
	if Game.time_of_day < t:
		Game.day += 1


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_cycle"):
		skip_phase()


func _check_areas() -> void:
	var p := player.global_position
	var inside := false
	for a in MapData.AREAS:
		var r: Rect2 = a[1]
		if r.has_point(p):
			inside = true
			var area_name: String = a[0]
			if not seen_areas.has(area_name):
				seen_areas[area_name] = true
				Game.say(AREA_LINES.get(area_name, area_name))
	if was_inside and not inside and not seen_areas.has("draussen"):
		if not inside_hull(p):
			seen_areas["draussen"] = true
			Game.say("Draußen. Die Luft ist atembar. Die Geräusche nicht.")
	was_inside = inside


# ------------------------------------------------------------------ CI screenshots
func _run_shots() -> void:
	freeze_time = true
	var dir := OS.get_environment("SHOT_DIR")
	if dir == "":
		dir = "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	var shots := [
		["1_tag_aussen", 0.20, false, Vector2(1150, 770), Vector2.LEFT],
		["2_tag_innen", 0.20, false, Vector2(1000, 650), Vector2.DOWN],
		["3_daemmerung_dschungel", 0.46, false, Vector2(975, 800), Vector2.DOWN],
		["4_nacht_lampe_innen", 0.70, true, Vector2(1000, 650), Vector2.LEFT],
		["5_nacht_lampe_dschungel", 0.70, true, Vector2(975, 800), Vector2.DOWN],
		["6_aktion_kiste", 0.20, false, Vector2(946, 628), Vector2.UP, "progress"],
		["7_luke_barrikadiert", 0.20, false, Vector2(992, 680), Vector2.DOWN, "hatch"],
		["8_daemmerung_versteckt_dickicht", 0.45, false, Vector2(0, 0), Vector2.DOWN, "hide"],
		["9_riss_barrikadiert_nacht", 0.70, true, Vector2(980, 600), Vector2.UP, "breach"],
		["10_tag_im_baum", 0.20, false, Vector2(1150, 770), Vector2.DOWN, "tree"],
		["11_daemmerung_unter_laub", 0.45, false, Vector2(975, 800), Vector2.DOWN, "leaves"],
		["12_abgerutscht", 0.20, false, Vector2(1150, 770), Vector2.DOWN, "slip"],
		["16_inventar", 0.20, false, Vector2(1150, 770), Vector2.DOWN, "inv"],
		["17_nacht_alien_jagt", 0.70, true, Vector2(975, 800), Vector2.DOWN, "alien_hunt"],
		["18_alien_belagert_luke", 0.70, true, Vector2(992, 662), Vector2.DOWN, "alien_siege"],
		["19_daemmerung_alien_sucht", 0.45, false, Vector2(990, 760), Vector2.DOWN, "alien_search"],
		["20_crew_gespraech_sicher", 0.70, true, Vector2(1000, 652), Vector2.RIGHT, "crew_talk"],
		["21_crew_beziehungen", 0.70, true, Vector2(1000, 652), Vector2.RIGHT, "crew_tab"],
		["23_daemmerung_alien_angriff", 0.45, false, Vector2(975, 800), Vector2.LEFT, "alien_attack"],
		["24_tag_alien_lauert", 0.30, false, Vector2(975, 800), Vector2.RIGHT, "alien_idle"],
		["25_dialog_story", 0.36, false, Vector2(1000, 652), Vector2.RIGHT, "dialog_line"],
		["26_dialog_antworten", 0.36, false, Vector2(1000, 652), Vector2.RIGHT, "dialog_choice"],
		["13b_baum_faellen", 0.20, false, Vector2(0, 0), Vector2.RIGHT, "fell"],
		["13c_baum_gefaellt", 0.20, false, Vector2(0, 0), Vector2.RIGHT, "felled"],
		["14_nacht_neon_dschungel", 0.70, false, Vector2(1150, 790), Vector2.DOWN, ""],
		["15_nacht_neon_lampe", 0.70, true, Vector2(975, 800), Vector2.DOWN, ""],
		["27_o2_ring_draussen", 0.20, false, Vector2(1150, 770), Vector2.DOWN, "o2_out"],
		["28_o2_knapp_daemmerung", 0.45, false, Vector2(975, 800), Vector2.RIGHT, "o2_low"],
		["29_o2_kritisch_nacht", 0.70, true, Vector2(975, 800), Vector2.DOWN, "o2_crit"],
		["30_o2_auffuellen_innen", 0.20, false, Vector2(1000, 650), Vector2.DOWN, "o2_in"],
		["13_tot", 0.20, false, Vector2(1150, 770), Vector2.DOWN, "dead"],
	]
	for s in shots:
		var extra: String = s[5] if s.size() > 5 else ""
		if actions.hidden_in.size() > 0:
			actions.unhide()
		Game.time_of_day = s[1]
		player.global_position = s[3]
		player.snap_facing(s[4])
		player.set_lamp(s[2])
		charscreen.visible = false
		if dialog:
			dialog.visible = false
			dialog.choosing = false
		for a in get_tree().get_nodes_in_group("aliens"):
			a.queue_free()
		match extra:
			"dialog_line", "dialog_choice":
				dialog.visible = false
				dialog.played = {}
				social.story("intro", Story.intro())
				if extra == "dialog_line":
					dialog._process(0.0)
					dialog.line_t = 0.0
					dialog._process(0.0)
					dialog.line_t = 99.0
				else:
					dialog.queue = []
					dialog.line_t = 0.0
					dialog._process(0.0)
			"crew_tab":
				charscreen.visible = true
				charscreen.show_tab(1)
			"crew_talk":
				Game.add_scrap(8)
				for sp in actions.spots:
					if sp["kind"] == "barricade" and not actions.barricades.has(sp["id"]):
						actions.build_barricade(sp)
				player.global_position = s[3]
				social.start_conversation("calm")
				await get_tree().create_timer(0.3).timeout
			"alien_hunt":
				Game.health = 100
				Game.bleeding = false
				Game.injuries = []
				Game.health_changed.emit(100)
				var a := spawn_alien(s[3] + Vector2(62, 34))
				a.bite_cd = 99.0
				a.last_seen = s[3]
				a._go("hunt", s[3])
			"alien_attack":
				var a := spawn_alien(s[3] + Vector2(-46, 4))
				a.bite_cd = 99.0
				a.state = "hunt"
				a.facing = "right"
				a.play_once("attack", 99.0)
			"alien_idle":
				var a := spawn_alien(s[3] + Vector2(56, -6))
				a.bite_cd = 99.0
				a.think_t = 99.0
				a.waypoints = []
				a.state = "roam"
				a.facing = "left"
				a.hold_t = 99.0
			"alien_siege":
				Game.add_scrap(5)
				for sp in actions.spots:
					if sp["kind"] == "barricade" and sp["id"] == "hatch" and not actions.barricades.has("hatch"):
						actions.build_barricade(sp)
				player.global_position = s[3]
				var a := spawn_alien(Vector2(992, 742))
				a._start_siege("hatch")
			"alien_search":
				var best: Dictionary = {}
				for sp in actions.spots:
					if sp["label"] == "Dickicht" and (best.is_empty() or (sp["pos"] as Vector2).distance_to(s[3]) < (best["pos"] as Vector2).distance_to(s[3])):
						best = sp
				actions.hide_at(best)
				var a := spawn_alien((best["pos"] as Vector2) + Vector2(80, 40))
				a._go("investigate", (best["pos"] as Vector2) + Vector2(40, 36))
				a.search_t = 30.0
			"inv":
				Game.give("medikit")
				Game.give("kabel", 2)
				Game.add_scrap(4)
				player.global_position = s[3] + Vector2(0, 20)
				charscreen.visible = true
				charscreen.select_for_shot("verband")
			"progress":
				actions._start(actions.spot_by_label("Kiste"), 99.0)
				actions.busy_t = 60.0
			"hatch", "breach":
				actions._end_busy()
				Game.add_scrap(5)
				for sp in actions.spots:
					if sp["kind"] == "barricade" and sp["id"] == extra:
						actions.build_barricade(sp)
				player.global_position = s[3]
			"tree", "slip":
				var tb: Dictionary = {}
				for sp in actions.spots:
					if sp["kind"] == "climb" and (tb.is_empty() or (sp["pos"] as Vector2).distance_to(s[3]) < (tb["pos"] as Vector2).distance_to(s[3])):
						tb = sp
				if extra == "tree":
					actions.hide_at(tb)
				else:
					player.global_position = tb["pos"]
					Game.hurt(31, "", "Rechtes Bein", "Schnitt")
					Game.add_injury("Linker Arm", "Prellung")
					Game.say("Abgerutscht. Rechtes Bein: Schnitt. -31 Gesundheit. Du blutest.")
			"leaves":
				actions.hide_at({"kind": "leaves", "label": "Laub", "pos": s[3], "mode": "leaves"})
			"fell", "felled":
				Game.health = 100
				Game.bleeding = false
				Game.health_changed.emit(100)
				Game.tools = ["Messer", "Notaxt", "Plasmaschneider"]
				Game.tools_changed.emit()
				var fb: Dictionary = {}
				for sp in actions.spots:
					if sp["kind"] == "fell" and (sp["species"] == "palm") and (fb.is_empty() or (sp["pos"] as Vector2).distance_to(Vector2(1150, 770)) < (fb["pos"] as Vector2).distance_to(Vector2(1150, 770))):
						fb = sp
				player.global_position = fb["pos"]
				if extra == "fell":
					actions._start(fb, 99.0)
					actions.busy_t = 50.0
				else:
					actions.fell(fb, true)
					await get_tree().create_timer(1.6).timeout
			"o2_out", "o2_low", "o2_crit", "o2_in":
				var vals: Dictionary = {"o2_out": [85, 62.0, 48.0, 66, 52.0], "o2_low": [40, 22.0, 30.0, 35, 21.0],
					"o2_crit": [24, 20.0, 8.0, 18, 7.0], "o2_in": [70, 55.0, 60.0, 60, 46.0]}
				var v: Array = vals[extra]
				Game.bleeding = false
				Game.health = v[0]
				Game.hunger = v[1]
				Game.thirst = v[2]
				Game.moral = v[3]
				Game.oxygen = v[4]
				Game.health_changed.emit(Game.health)
				Game.stats_changed.emit()
			"dead":
				Game.hurt(999, "Von der Palme gestürzt.")
			"hide":
				var best: Dictionary = {}
				for sp in actions.spots:
					if sp["label"] == "Dickicht" and (best.is_empty() or (sp["pos"] as Vector2).distance_to(Vector2(990, 760)) < (best["pos"] as Vector2).distance_to(Vector2(990, 760))):
						best = sp
				actions.hide_at(best)
		for i in 3:
			await get_tree().process_frame
		player.camera.reset_smoothing()
		Game.in_hull = inside_hull(player.global_position)
		player.ring.snap()
		player.o2_gauge.snap()
		roof_alpha = 0.0 if inside_hull(player.global_position) else 1.0
		for i in 20:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir.path_join(s[0] + ".png"))
		print("shot saved: ", s[0])
	get_tree().quit()
