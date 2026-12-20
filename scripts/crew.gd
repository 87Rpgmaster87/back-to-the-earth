extends RefCounted
## The 20 selectable crew types. Names are fixed; adults share one sprite and differ
## by colour only (the child gets its own sprite later).

## [name, role, strength, weakness, quirk, tint]
const ROSTER := [
	["Rask Vellinger", "Jäger", "Liest Spuren, baut Fallen", "Schlechter Teamplayer", "Geht nachts allein raus", Color(1.0, 1.0, 1.0)],
	["Mira Holm", "Botanikerin", "Erkennt essbare + giftige Pflanzen", "Körperlich schwach", "Redet mit Pflanzen, beruhigt andere", Color(0.82, 0.95, 0.78)],
	["Dorn Kessler", "Ex-Soldat", "Barrikaden halten länger", "Panik bei Feuer", "Befehlston, eckt an", Color(0.78, 0.84, 0.70)],
	["Juna Aveline", "Kletterin", "Fast kein Absturzrisiko", "Wird in der Höhe leichtsinnig", "Sucht Nervenkitzel", Color(1.0, 0.86, 0.74)],
	["Bertil Ohm", "Fischer", "Wasser + Nahrung aus Tümpeln", "Langsam", "Erzählt endlose Geschichten", Color(0.78, 0.86, 0.96)],
	["Tamsin Kroll", "Bordingenieurin", "Repariert doppelt so schnell", "Schlechte Nerven nachts", "Streitet mit dem Roboter", Color(1.0, 0.9, 0.62)],
	["Pio Varga", "Elektriker", "Energie hält länger, leise Werkzeuge", "Verletzungsanfällig", "Abergläubisch", Color(0.95, 0.95, 0.70)],
	["Selin Ardak", "Navigatorin", "Orientierung, sagt Wetter voraus", "Klaustrophobisch im Wrack", "Will ständig weg", Color(0.80, 0.90, 1.0)],
	["Dr. Ilias Brenner", "Xenobiologe", "Lernt Alien-Verhalten schneller", "Neugierig bis leichtsinnig", "Will Aliens fangen statt fliehen", Color(0.86, 0.80, 0.96)],
	["Nina „Nix“ Okafor", "Hackerin", "Hackt Türen + Robotermodule", "Ungeschickt mit Werkzeug", "Misstraut allen", Color(0.74, 0.74, 0.82)],
	["Hanne Lund", "Sanitäterin", "Behandlung doppelt so wirksam", "Erträgt Blut der eigenen Leute nicht", "Vertrauensperson aller", Color(1.0, 0.92, 0.92)],
	["Gus Marenko", "Koch", "Mehr Nahrung aus weniger", "Schnarcht (lockt nachts)", "Hebt die Moral beim Essen", Color(1.0, 0.82, 0.66)],
	["Bruder Amadou", "Seelsorger", "Stabilisiert Moral/Psyche", "Kein Kämpfer", "Konflikte mit Zynikern", Color(0.88, 0.80, 0.70)],
	["Edda Wirt", "Lehrerin", "Andere lernen schneller", "Zögert in Gefahr", "Schlichtet Streit", Color(0.92, 0.86, 0.96)],
	["Lasse Fink", "Musiker", "Starker Moralschub, wenn sicher", "Laut (lockt)", "Kann nicht still sein", Color(0.96, 0.80, 0.80)],
	["Nr. 4471 „Kalk“", "Häftling", "Schleppt Stämme fast allein", "Niemand vertraut ihm", "Kann Vorräte stehlen", Color(0.96, 0.72, 0.52)],
	["Vivian Cross", "Konzernvertreterin", "Kennt Geheimcodes des Schiffs", "Egoistisch", "Lügt über den Absturz", Color(0.70, 0.70, 0.70)],
	["Tobi (11)", "Kind", "Passt durch enge Stellen, leise", "Schwach, braucht Schutz", "Gibt der Gruppe einen Grund", Color(0.90, 1.0, 0.90)],
	["Rosalind „Ros“ Teague", "Veteranin", "Erfahren: weniger Fehler", "Wenig Ausdauer", "Erinnert sich an frühere Welten", Color(0.86, 0.86, 0.80)],
	["Ruben Sato", "Pilot", "Kann das Schiff am Ende fliegen", "Rippen gebrochen (startet verletzt)", "Schuldgefühle, Moral schwankt", Color(0.80, 0.92, 0.88)],
]
