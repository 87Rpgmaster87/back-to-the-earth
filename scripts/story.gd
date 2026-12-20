extends RefCounted
## Story and crew dialogues. Speakers: "P" player, "R" robot, "A"/"B" crewmates.

const Crew := preload("res://scripts/crew.gd")


static func intro() -> Dictionary:
	return {"lines": [
		["R", "Statusbericht: Schiff kaputt. Funk kaputt. Ihr: überwiegend nicht kaputt."],
		["A", "Und jetzt, {P}? Du hast uns hier rausgezogen. Was machen wir?"],
	], "choices": [
		{"text": "Wir halten zusammen. Keiner bleibt zurück.", "fx": {"moral": 4, "rel_all": 4, "mood_all": 3},
			"reply": [["A", "Gut. Genau das wollte ich hören."]]},
		{"text": "Erst Barrikaden. Reden können wir später.", "fx": {"moral": 1, "mood_all": -1},
			"reply": [["B", "Pragmatisch. Okay."], ["R", "Endlich jemand mit Prioritäten."]]},
		{"text": "Jeder passt auf sich selbst auf.", "fx": {"moral": -3, "rel_all": -5, "mood_all": -4},
			"reply": [["A", "...Verstanden."], ["B", "Na toll. Wirklich toll."]]},
	]}


static func first_night() -> Dictionary:
	return {"lines": [
		["A", "Hörst du das? Da draußen bewegt sich was."],
	], "choices": [
		{"text": "Ich bin da. Wir schaffen die Nacht.", "fx": {"rel_a": 5, "mood_a": 6},
			"reply": [["A", "...Danke. Bleib in der Nähe, ja?"]]},
		{"text": "Leise. Sonst hört es uns.", "fx": {"moral": 1, "mood_a": -1},
			"reply": [["A", "*flüstert* Okay."]]},
		{"text": "Ist bestimmt nur der Wind.", "fx": {"rel_a": -2},
			"reply": [["R", "Wind mit Krallen. Seltene Wetterlage."]]},
	]}


static func siege(label: String) -> Dictionary:
	return {"lines": [
		["B", "Es ist an der %s! Es will rein!" % label],
	], "choices": [
		{"text": "Ruhig. Die Barrikade hält.", "fx": {"moral": 2, "mood_all": 2},
			"reply": [["R", "Hält: 73 Prozent. Gerundet. Nach oben."]]},
		{"text": "Alle weg von der %s, nach hinten!" % label, "fx": {"mood_all": 1, "rel_b": 2},
			"reply": [["B", "Los, los, nach hinten!"]]},
		{"text": "Licht aus. Keiner atmet.", "fx": {"moral": 1},
			"reply": [["B", "*flüstert* ...Okay."]]},
	]}


static func crew_death() -> Dictionary:
	return {"lines": [
		["A", "{B} ist tot. Einfach so. Eben hat {B} noch geredet."],
	], "choices": [
		{"text": "Wir ehren {B}, indem wir überleben.", "fx": {"mood_all": 4, "moral": 3},
			"reply": [["A", "...Ja. Für {B}."]]},
		{"text": "Ich hätte es verhindern müssen.", "fx": {"moral": -2, "rel_a": 4},
			"reply": [["A", "Nein. Hättest du nicht. Hör auf damit."]]},
		{"text": "Keine Zeit für Trauer.", "fx": {"mood_all": -5, "rel_all": -3},
			"reply": [["A", "Wow. Okay. Merk ich mir."]]},
	]}


static func morning() -> Dictionary:
	return {"lines": [
		["R", "Nacht überlebt. Ich hatte gewettet. Gegen euch."],
		["A", "Was ist der Plan für heute, {P}?"],
	], "choices": [
		{"text": "Wasser und Früchte sammeln.", "fx": {"mood_all": 1},
			"reply": [["A", "Die Leitung tropft noch. Und draußen hängen Schoten."]]},
		{"text": "Schrott suchen. Die Barrikaden müssen dicker werden.", "fx": {"moral": 1},
			"reply": [["B", "Ich helf beim Schleppen."]]},
		{"text": "Erst mal ein paar Stunden schlafen.", "fx": {"mood_all": 5, "moral": 3},
			"reply": [["A", "Endlich mal ein guter Plan."]]},
	]}


static func low_moral() -> Dictionary:
	return {"lines": [
		["A", "Ich kann nicht mehr. Wir kommen hier nie wieder weg."],
	], "choices": [
		{"text": "Doch. Ich bring uns hier raus.", "fx": {"rel_a": 4, "mood_a": 10},
			"reply": [["A", "...Versprochen?"]]},
		{"text": "Setz dich. Erzähl mir von zu Hause.", "fx": {"rel_a": 6, "mood_a": 7},
			"reply": [["A", "Da war ein See. Im Winter ist er zugefroren..."]]},
		{"text": "Reiß dich zusammen.", "fx": {"rel_a": -6, "mood_a": -5},
			"reply": [["A", "...Wie du meinst."]]},
	]}


## Talking to a crewmate with the action button.
static func chat(idx: int, mate_moral: int, injury: String, rel: int, safe: bool) -> Dictionary:
	var r: Array = Crew.ROSTER[idx]
	var open := "Alles okay. Den Umständen entsprechend."
	if injury != "" and injury != "beim Absturz gestorben":
		open = "%s. Tut weh. Geht aber." % injury.capitalize()
	elif mate_moral < 30:
		open = "Ich weiß nicht, wie lange ich das noch durchhalte."
	elif rel < -20:
		open = "Was willst du?"
	elif not safe:
		open = "Leise. Nicht jetzt. Bitte."
	elif mate_moral > 70:
		open = "Wir schaffen das. Ich glaub's wirklich."
	return {"lines": [["A", open]], "choices": [
		{"text": "Wie geht's dir wirklich?", "fx": {"rel_a": 3, "mood_a": 4},
			"reply": [["A", _honest(idx, mate_moral)]]},
		{"text": "Erzähl mir was über dich.", "fx": {"rel_a": 4},
			"reply": [["A", "Ich bin %s. %s." % [r[1], r[2]]], ["A", "Und ja: %s. Ich weiß." % r[4].to_lower()]]},
		{"text": "Ich brauch dich heute Nacht wach.", "fx": {"rel_a": 1, "mood_a": -1},
			"reply": [["A", "Verlass dich drauf."]]},
	]}


static func _honest(idx: int, mo: int) -> String:
	if mo < 40:
		return "Ehrlich? Schlecht. Ich schlaf kaum. Jedes Geräusch ist es."
	match idx:
		7: return "Das Wrack ist so eng. Ich krieg hier drin kaum Luft."
		17: return "Ich hab Angst. Aber nicht so viel, wenn du da bist."
		19: return "Ich hab uns hier runtergebracht. Das geht nicht weg."
		15: return "Alle gucken mich an, als hätte ich was geklaut. Hab ich nicht. Diesmal."
		5: return "Gut, solange der Blechkopf die Klappe hält."
	return "Geht so. Besser, seit wir reden."
