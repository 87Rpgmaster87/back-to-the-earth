extends Node
## Crew life in the wreck: relationships, real-time conversations, talking to crew,
## robot remarks. Safety (barricades, daylight, aliens) decides how talks go.
## Time never stops: lines run on timers while the world keeps moving.

const Crew := preload("res://scripts/crew.gd")
const CrewmateScript := preload("res://scripts/crewmate.gd")
const Story := preload("res://scripts/story.gd")
const SPOTS := [Vector2(975, 632), Vector2(1045, 640), Vector2(1010, 676), Vector2(1145, 646), Vector2(890, 652)]

const CALM := [
	["Weißt du noch, die Kantine auf Deck 3?", "Der Kaffee. Gott, der Kaffee.", "Schlechter als hier war er auch nicht."],
	["Was machst du, wenn wir zurück sind?", "Schlafen. Eine Woche.", "Klingt nach Plan."],
	["Die Barrikade hält.", "Hält. Ich hör nichts.", "Dann hören wir eben auf, auf was zu hören."],
	["Danke übrigens. Für vorhin.", "Hätte jeder gemacht.", "Nein. Hätte nicht jeder."],
	["Wie viele Sterne man hier sieht.", "Einer davon ist die Erde. Irgendwo.", "Dann winken wir mal."],
]
const TENSE := [
	["Hört ihr das?", "Sei still!", "ICH bin still. DU atmest wie ein Blasebalg!"],
	["Das ist deine Schuld.", "Meine? Wer hat die Luke offen gelassen?"],
	["Wir sterben hier.", "Halt den Mund. Bitte."],
	["Mach das Licht aus!", "Dann seh ich nichts!", "Genau darum geht's!"],
	["Ich schlaf heute nicht.", "Keiner schläft heute."],
]
## crew idx -> [calm talk, tense talk] (first line by that person, then the other)
const QUIRK := {
	0: [["Ich geh nachher noch raus.", "Nein. Tust du nicht."], ["Ich hol uns was. Allein bin ich leiser.", "Allein bist du tot."]],
	1: [["Die hier heißt jetzt Gerda. Sie ist sehr ruhig.", "Sie ist ein Farn.", "Ein sehr ruhiger Farn."], ["Die Pflanzen draußen leuchten heller. Die wissen was.", "Hör auf damit."]],
	2: [["Wachen in Schichten. Zwei Stunden.", "Ja, Feldwebel.", "Das war kein Witz."], ["Wer jetzt rausgeht, den lass ich nicht mehr rein.", "Du hast hier nicht das Kommando!"]],
	3: [["Von der großen Palme sieht man bis zum Meer. Glaub ich.", "Wir haben ein Meer?"], ["Ich klettere raus und schau, wo es ist.", "Bist du irre?"]],
	4: [["Hab ich euch von dem Hecht erzählt?", "Dreimal.", "Dann jetzt die lange Version."], ["Damals auf dem See war's auch so still. Kurz bevor...", "Bertil. Nicht jetzt."]],
	5: [["Wenn ich den Generator hinkriege, haben wir Licht.", "Und der Roboter?", "Der kriegt kein Licht."], ["Der Blechkopf hat schon wieder recht gehabt. Ich hasse das.", "Er hört dich."]],
	6: [["Nicht pfeifen im Wrack. Bringt Unglück.", "Schlimmer als abstürzen?"], ["Wer hat gepfiffen? WER HAT GEPFIFFEN?", "Keiner, Pio. Keiner."]],
	7: [["Morgen regnet's. Ich riech das.", "Gut. Wasser."], ["Die Wände kommen näher. Ich muss hier raus.", "Atmen, Selin. Bleib."]],
	8: [["Habt ihr gesehen, wie es sich bewegt? Wunderschön.", "Nein. Habe ich nicht. Will ich nicht."], ["Wenn wir eins fangen könnten...", "Wenn es dich fängt, meinst du."]],
	9: [["Wer hat eigentlich den Notruf abgesetzt?", "Ich dachte, du.", "Hm."], ["Einer von euch lügt. Ich weiß nur noch nicht, wer.", "Paranoia steht dir."]],
	10: [["Zeig mal die Hand. Ja, das wird wieder.", "Danke, Hanne."], ["Keiner blutet mir heute Nacht, verstanden?", "Verstanden."]],
	11: [["Mit drei Gewürzen mach ich aus allem was.", "Wir haben null Gewürze.", "Dann mit Liebe."], ["Wenn ich Hunger hab, werd ich gemein.", "Du bist immer gemein."]],
	12: [["Wir sind noch da. Das ist schon was.", "Amen. Oder so."], ["Wir müssen zusammenhalten. Jetzt erst recht.", "Spar dir die Predigt."]],
	13: [["Atmen. Vier rein, vier raus.", "Funktioniert sogar."], ["Schluss jetzt, ihr beiden! Streitet morgen.", "...Okay."]],
	14: [["(summt leise eine Melodie)", "Schön. Weiter."], ["(summt nervös)", "Lasse! Leise!"]],
	15: [["Ich hab nichts genommen.", "Hat keiner gefragt."], ["Wo ist die Notration hin, Kalk?", "Warum schaut ihr alle mich an?"]],
	16: [["Der Absturz war ein technisches Versagen.", "Sagt die vom Konzern."], ["Ich hab das Recht auf den ersten Platz in der Kapsel.", "Du hast das Recht, still zu sein."]],
	17: [["Ist das Alien auch allein?", "Vielleicht.", "Dann ist es bestimmt traurig."], ["Ich will nach Hause.", "Ich weiß. Ich auch."]],
	18: [["Auf Kepler-9 war's schlimmer. Glaub ich.", "Und?", "Wir haben's überlebt. Die meisten."], ["Ich hab das schon mal gesehen. Es endet nicht gut.", "Danke, Ros. Sehr hilfreich."]],
	19: [["Ich hätte die Landung schaffen müssen.", "Du hast uns runtergebracht. Lebend."], ["Es ist meine Schuld. Alles.", "Hör auf. Wir brauchen dich noch."]],
}
const ROBOT_IDLE := [
	"Reparaturfortschritt: null Prozent. Weiter so.",
	"Ich habe 4.112 Wege berechnet, hier zu sterben. Wir sind auf einem guten.",
	"Meine Schuppen sind poliert. Falls das jemanden interessiert. Tut es nicht.",
	"Statistik: Menschen, die mit Pflanzen reden, überleben nicht länger. Nur netter.",
]

var main: Node
var actions: Node
var mates: Array = []
var talk_cd := 25.0
var robot_cd := 50.0
var convo: Array = []          # [[node, text], ...] queued lines
var line_t := 0.0
var convo_kind := ""
var was_siege := false
var talked := {}               # idx -> time of last chat
var rng := RandomNumberGenerator.new()
var dialog: Node
var mood_check_t := 10.0


func setup(m: Node, a: Node, world: Node2D) -> void:
	main = m
	actions = a
	rng.randomize()
	_init_relations()
	var lead := Game.leader()
	var n := 0
	for c in Game.crew:
		if not c["alive"] or (not lead.is_empty() and c["idx"] == lead["idx"]):
			continue
		var mate := CrewmateScript.new()
		mate.data = c
		mate.spots = SPOTS
		mate.main = m
		mate.position = SPOTS[n % SPOTS.size()]
		world.add_child(mate)
		mates.append(mate)
		n += 1


func _init_relations() -> void:
	if not Game.rel.is_empty():
		return
	for a in Game.crew:
		a["moral"] = int(a.get("moral", 65))
		for b in Game.crew:
			if a["idx"] < b["idx"]:
				Game.rel[Game.rel_key(a["idx"], b["idx"])] = _base_rel(a["idx"], b["idx"])


func _base_rel(a: int, b: int) -> int:
	var v := 10
	for p in [[a, b], [b, a]]:
		match p[0]:
			15: v -= 25      # Kalk: nobody trusts him
			10: v += 15      # Hanne: everyone's confidant
			17: v += 12      # Tobi: a reason to keep going
			16: v -= 10      # Vivian
			2: v -= 8        # Dorn: grates on people
			9: v -= 6        # Nix trusts no one
	if (a == 12 and b in [9, 16]) or (b == 12 and a in [9, 16]):
		v -= 15
	return clampi(v, -100, 100)


func living() -> Array:
	return mates.filter(func(m: Node) -> bool: return is_instance_valid(m))


# ------------------------------------------------------------------ safety
## 2.5+ = calm, 1+ = normal, below = tense
func safety() -> float:
	var s: float = actions.barricades.size() * 1.5
	var t := Game.time_of_day
	if t < 0.45 or t >= 0.92:
		s += 1.0
	for a in get_tree().get_nodes_in_group("aliens"):
		if a.state == "siege":
			s -= 3.0
		elif (a as Node2D).global_position.distance_to(Vector2(1030, 640)) < 260.0:
			s -= 1.0
	return s


func sieged() -> bool:
	for a in get_tree().get_nodes_in_group("aliens"):
		if a.state == "siege":
			return true
	return false


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	if Game.dead:
		return
	var alive := living()
	var siege := sieged()
	if siege and not was_siege and alive.size() > 0:
		convo = []
		(alive[rng.randi() % alive.size()] as Node).say("Psst! Draußen!", 2.5)
	was_siege = siege
	if convo.size() > 0:
		line_t -= delta
		if line_t <= 0.0:
			var l: Array = convo.pop_front()
			if is_instance_valid(l[0]):
				l[0].say(l[1])
			line_t = 3.6
			if convo.is_empty():
				_conclude()
		return
	if main.freeze_time:
		return
	mood_check_t -= delta
	if mood_check_t <= 0.0:
		mood_check_t = 10.0
		for m in alive:
			if int(m.data.get("moral", 65)) < 25 and main.inside_hull(main.player.global_position):
				story("low_%d_%d" % [m.idx, Game.day], Story.low_moral(), pick_cast(-1, m.idx))
				break
	if dialog and dialog.is_busy():
		return
	talk_cd -= delta
	robot_cd -= delta
	if talk_cd <= 0.0 and alive.size() >= 2 and not siege:
		talk_cd = rng.randf_range(22.0, 38.0)
		start_conversation()
	if robot_cd <= 0.0:
		robot_cd = rng.randf_range(70.0, 110.0)
		robot_remark()


var _pair: Array = []


func start_conversation(kind := "") -> void:
	var alive := living()
	if alive.size() < 2:
		return
	alive.shuffle()
	var a: Node = alive[0]
	var b: Node = alive[1]
	var s := safety()
	var r := Game.get_rel(a.idx, b.idx)
	if kind == "":
		kind = "calm" if s >= 2.5 else ("normal" if s >= 1.0 else "tense")
		if r < -20 and rng.randf() < 0.5:
			kind = "tense"
	convo_kind = kind
	_pair = [a, b]
	var lines: Array
	var tense := kind == "tense"
	if QUIRK.has(a.idx) and rng.randf() < 0.6:
		lines = QUIRK[a.idx][1 if tense else 0]
	else:
		lines = (TENSE if tense else CALM)[rng.randi() % (TENSE if tense else CALM).size()]
	convo = []
	for i in lines.size():
		convo.append([a if i % 2 == 0 else b, lines[i]])
	a.face(b.global_position)
	b.face(a.global_position)
	line_t = 0.0


func _conclude() -> void:
	if _pair.size() < 2 or not is_instance_valid(_pair[0]) or not is_instance_valid(_pair[1]):
		return
	var a: Node = _pair[0]
	var b: Node = _pair[1]
	var d: int = {"calm": 4, "normal": 1, "tense": -5}[convo_kind]
	Game.change_rel(a.idx, b.idx, d)
	var m: int = {"calm": 3, "normal": 0, "tense": -3}[convo_kind]
	for n in [a, b]:
		n.data["moral"] = clampi(int(n.data.get("moral", 65)) + m, 0, 100)
	if main.inside_hull(main.player.global_position):
		Game.moral = clampi(Game.moral + {"calm": 2, "normal": 0, "tense": -2}[convo_kind], 0, 100)
	Game.stats_changed.emit()


## Player talks to a crewmate (action button).
## {"A": idx, "B": idx} from living crewmates (B optional), excluding `skip`.
func pick_cast(skip := -1, first := -1) -> Dictionary:
	var alive := living().filter(func(m: Node) -> bool: return m.idx != skip)
	alive.shuffle()
	var c := {}
	if first >= 0:
		c["A"] = first
		alive = alive.filter(func(m: Node) -> bool: return m.idx != first)
	for m in alive:
		if not c.has("A"):
			c["A"] = m.idx
		elif not c.has("B"):
			c["B"] = m.idx
	if c.has("A") and not c.has("B"):
		c["B"] = c["A"]
	return c


func story(id: String, sc: Dictionary, cast := {}) -> void:
	if dialog == null:
		return
	if cast.is_empty():
		cast = pick_cast()
	if not cast.has("A"):
		return
	convo = []
	dialog.play(id, sc, cast)


func talk(mate: Node) -> void:
	if dialog and not dialog.is_busy():
		var lead0 := Game.leader()
		var r0 := Game.get_rel(lead0["idx"], mate.idx) if not lead0.is_empty() else 0
		mate.face(main.player.global_position)
		dialog.play("chat", Story.chat(mate.idx, int(mate.data.get("moral", 65)), String(mate.data.get("injury", "")), r0, safety() >= 1.0), {"A": mate.idx, "B": mate.idx}, false)
		return
	var now := Time.get_ticks_msec() / 1000.0
	mate.face(main.player.global_position)
	var lead := Game.leader()
	var r := Game.get_rel(lead["idx"], mate.idx) if not lead.is_empty() else 0
	var mo := int(mate.data.get("moral", 65))
	var inj: String = mate.data.get("injury", "")
	var line := ""
	if inj != "" and inj != "beim Absturz gestorben":
		line = "%s. Geht schon. Irgendwie." % inj.capitalize()
	elif mo < 30:
		line = "Ich kann nicht mehr. Ehrlich nicht."
	elif r < -20:
		line = "Was willst du?"
	elif safety() < 1.0:
		line = "Leise. Bitte. Nicht jetzt."
	elif mo > 70:
		line = "Wir schaffen das. Ich glaub's wirklich."
	else:
		line = "Alles okay. Den Umständen entsprechend."
	mate.say(line)
	if now - float(talked.get(mate.idx, -999.0)) > 40.0:
		talked[mate.idx] = now
		if not lead.is_empty():
			Game.change_rel(lead["idx"], mate.idx, 3)
		mate.data["moral"] = clampi(mo + 2, 0, 100)
		Game.moral = mini(Game.moral + 1, 100)
		Game.stats_changed.emit()


func robot_remark() -> void:
	var p: Node2D = main.player
	var line := ""
	var night: bool = Game.time_of_day >= 0.5 and Game.time_of_day < 0.92
	if Game.bleeding:
		line = "Du tropfst. Die Einheimischen lieben das."
	elif Game.oxygen < 35.0:
		line = "Sauerstoff %d %%. Ich atme nicht. Nur so als Info." % int(Game.oxygen)
	elif night and p.lamp_on and not main.inside_hull(p.global_position):
		line = "Lampe an, nachts, im Dschungel. Ich notiere: mutig."
	elif p.is_hidden:
		line = "Ich schwebe hier sichtbar herum. Kein Problem. Wirklich."
	else:
		line = ROBOT_IDLE[rng.randi() % ROBOT_IDLE.size()]
	Game.say("Roboter: " + line)
	for m in living():
		if m.idx == 5 and rng.randf() < 0.6:   # Tamsin argues with the robot
			await get_tree().create_timer(2.0).timeout
			if is_instance_valid(m):
				m.say("Halt die Klappe, Blechkopf.")
			break
