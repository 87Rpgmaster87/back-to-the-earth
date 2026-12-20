extends RefCounted
## Item catalogue. Icons: art/items.png (5x5 atlas, 48 px), index = position in ORDER.

const ORDER := ["messer", "notaxt", "plasmaschneider", "brechstange", "schweissgeraet",
	"multitool", "taschenlampe", "leuchtstab", "signalfackel", "verband",
	"medikit", "schmerzmittel", "schiene", "notration", "wasserflasche",
	"wasserfilter", "alienfrucht", "tierfleisch", "schrott", "metallplatte",
	"kabel", "lianenseil", "energiezelle", "sauerstoff", "tierblut"]

## key -> [name, description]
const INFO := {
	"messer": ["Messer", "Leise. Fällt Bambus und Baumfarn – langsam."],
	"notaxt": ["Notaxt", "Fällt kleine Bäume schnell. Laut."],
	"plasmaschneider": ["Plasmaschneider", "Schnell, mittel laut. Bäume fallen öfter falsch."],
	"brechstange": ["Brechstange", "Öffnet verklemmte Luken. (kommt noch)"],
	"schweissgeraet": ["Schweißgerät", "Repariert Module. (kommt noch)"],
	"multitool": ["Multitool", "Für fast alles ein bisschen. (kommt noch)"],
	"taschenlampe": ["Taschenlampe", "Deine Lampe. Hilft beim Sehen und beim Gesehenwerden."],
	"leuchtstab": ["Leuchtstab", "Licht ohne Lampe. (kommt noch)"],
	"signalfackel": ["Signalfackel", "Hell, laut, lockt alles an. (kommt noch)"],
	"verband": ["Verband", "Stoppt eine Blutung."],
	"medikit": ["Medikit", "+35 Gesundheit, versorgt eine Verletzung."],
	"schmerzmittel": ["Schmerzmittel", "+10 Moral. Der Schmerz bleibt, ist aber egal."],
	"schiene": ["Schiene", "Stabilisiert einen Bruch."],
	"notration": ["Notration", "Satt für einen Tag. Schmeckt nach Pappe."],
	"wasserflasche": ["Wasserflasche", "3 Schlucke. Im Wrack nachfüllen."],
	"wasserfilter": ["Wasserfilter", "Macht Tümpelwasser trinkbar. (kommt noch)"],
	"alienfrucht": ["Alien-Frucht", "Essbar? Die Botanikerin wüsste es."],
	"tierfleisch": ["Tierfleisch", "Roh. Riecht. Lockt."],
	"schrott": ["Schrott", "Für Barrikaden."],
	"metallplatte": ["Metallplatte", "Stabiles Baumaterial. (kommt noch)"],
	"kabel": ["Kabelbündel", "Für Reparaturen. (kommt noch)"],
	"lianenseil": ["Lianenseil", "Zum Ziehen von Stämmen. (kommt noch)"],
	"energiezelle": ["Energiezelle", "Strom für Plasmaschneider und Lampe. (kommt noch)"],
	"sauerstoff": ["Sauerstoffpatrone", "+60 Sauerstoff. Draußen ist die Luft dünn."],
	"tierblut": ["Tierblut-Phiole", "Tarnt 2 Min. lang deinen Blutgeruch vor Aliens."],
}

const TOOL_KEYS := {"Messer": "messer", "Notaxt": "notaxt", "Plasmaschneider": "plasmaschneider"}


static func icon(key: String) -> AtlasTexture:
	var i: int = ORDER.find(key)
	var t := AtlasTexture.new()
	t.atlas = preload("res://art/items.png")
	t.region = Rect2((i % 5) * 48, (i / 5) * 48, 48, 48)
	return t
