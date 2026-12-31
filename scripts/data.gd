class_name Data
## Stammdaten für Neon-Crash: Fahrzeug-Roster, Quick-Hacks, Strecken, Spielmodi und Cyber-Bots.

const MODES := {
	"circuit": "City-Circuit",
	"blackout": "Blackout-Elimination",
	"arena": "Scrap-Arena",
}

const MODE_TEXT := {
	"circuit": "3 Runden durch Megacity-Straßen und Docks – wer zuerst über die Linie fliegt, gewinnt.",
	"blackout": "Alle 20 Sekunden wird der Letzte ausgeloggt, bis nur noch ein Fahrer übrig ist.",
	"arena": "Offene Neon-Arena: Rammen und Quick-Hacks bringen Punkte bis das Zeitlimit abläuft.",
}

## Gemeinsamer Tempofaktor für Höchstgeschwindigkeit, Beschleunigung, Boost und die
## davon abhängigen Schwellen. Die Fahrzeugwerte bleiben untereinander gleich.
const TEMPO := 0.55
## Beschleunigung eigens gedämpft, damit die Autos Gewicht haben.
const ANZUG := 0.38
## Boost schiebt weniger stark als das Grundtempo sinkt.
const BOOST := 0.35

const LAPS := [2, 3, 5]
const ARENA_MINUTES := [2, 3, 5]

const BOT_NAMES := [
	"N3ON_01",
	"V-BOT",
	"KAIRO-9",
	"SYNTH-X",
	"HEX-04",
	"VOLT-77",
	"ZERO-K",
	"PROXY-8",
]

## Fahrerbilder (assets/ui/portraits). Die ersten acht gehören den Bots in der Reihenfolge von BOT_NAMES.
const FACES := 12

static var _faces := {}


static func face(i: int) -> Texture2D:
	i = posmod(i, FACES)
	if not _faces.has(i):
		_faces[i] = load("res://assets/ui/portraits/face_%02d.png" % i)
	return _faces[i]


const DRIFT_TIERS := [
	{"time": 0.55, "color": Color("00f0ff"), "boost": 21.0, "dur": 0.95, "name": "CYAN"},
	{"time": 1.30, "color": Color("ff8c1a"), "boost": 30.0, "dur": 1.35, "name": "ORANGE"},
	{"time": 2.15, "color": Color("ff2a85"), "boost": 40.0, "dur": 1.85, "name": "MAGENTA"},
]

const VEHICLES := [
	{
		"id": "kusanagi",
		"exhaust": [Vector3(-0.333, 0.26, 1.73), Vector3(0.333, 0.26, 1.73)],
		"name": "Kusanagi-X",
		"klass": "Widebody Drift Racer",
		"tag": "LIGHT / DRIFT",
		"desc": "Leichter Widebody-Racer mit direkter Lenkung und starkem Drift.",
		"color": Color("e02438"),
		"accent": Color("00f0ff"),
		"speed": 45.0,
		"accel": 34.0,
		"handling": 3.45,
		"drift": 1.25,
		"weight": 0.65,
		"boost": 1.15,
		"radius": 1.05,
		"bars": {"speed": 0.82, "handling": 0.94, "weight": 0.30, "boost": 0.78},
	},
	{
		"id": "hazard",
		"exhaust": [Vector3(-0.206, 0.361, 1.71), Vector3(0.206, 0.361, 1.71)],
		"name": "Hazard-99",
		"klass": "GT Race Car",
		"tag": "ALL-ROUND",
		"desc": "Ausgewogener GT-Renner mit stabilem Drift und solidem Boost.",
		"color": Color("f5be18"),
		"accent": Color("00f0ff"),
		"speed": 43.5,
		"accel": 31.0,
		"handling": 2.95,
		"drift": 1.08,
		"weight": 1.12,
		"boost": 1.18,
		"radius": 1.45,
		"bars": {"speed": 0.78, "handling": 0.76, "weight": 0.66, "boost": 0.80},
	},
	{
		"id": "rambot",
		"exhaust": [Vector3(-0.30, 0.461, 1.75), Vector3(0.30, 0.461, 1.75)],
		"name": "Ram-Bot",
		"klass": "Rally Raid Racer",
		"tag": "TANK / RAM",
		"desc": "Schwerer Tank; langsamer im Antritt, schiebt Gegner problemlos an die Bande.",
		"color": Color("e89c14"),
		"accent": Color("ffb833"),
		"speed": 40.5,
		"accel": 25.0,
		"handling": 2.45,
		"drift": 0.92,
		"weight": 2.15,
		"boost": 1.05,
		"radius": 1.65,
		"bars": {"speed": 0.64, "handling": 0.56, "weight": 1.00, "boost": 0.68},
	},
	{
		"id": "prowler",
		"exhaust": [Vector3(-0.442, 0.322, 1.78), Vector3(0.442, 0.322, 1.78)],
		"name": "Night-Prowler",
		"klass": "80er Turbo-Coupé",
		"tag": "SPEED / AGGRESSIVE",
		"desc": "Flacher Keil-Turbo aus den Achtzigern mit hohem Tempo.",
		"color": Color("32394a"),
		"accent": Color("ff2a85"),
		"speed": 48.0,
		"accel": 28.5,
		"handling": 2.70,
		"drift": 1.18,
		"weight": 1.02,
		"boost": 1.24,
		"radius": 1.20,
		"bars": {"speed": 0.98, "handling": 0.68, "weight": 0.58, "boost": 0.88},
	},
	{
		"id": "express",
		"exhaust": [Vector3(-0.333, 0.183, 1.70)],
		"name": "Express-44",
		"klass": "Turbo Sport Compact",
		"tag": "ACCEL / AGILE",
		"desc": "Brutale Beschleunigung und Agilität, aber empfindlich bei Seitenkollisionen.",
		"color": Color("1cb09a"),
		"accent": Color("ff8c1a"),
		"speed": 43.0,
		"accel": 40.5,
		"handling": 3.30,
		"drift": 1.12,
		"weight": 0.75,
		"boost": 1.26,
		"radius": 1.25,
		"bars": {"speed": 0.76, "handling": 0.88, "weight": 0.38, "boost": 0.92},
	},
	{
		"id": "rebel",
		"exhaust": [Vector3(-0.29, 0.278, 1.755), Vector3(0.29, 0.278, 1.755)],
		"name": "Neon-Rebel",
		"klass": "Muscle Car",
		"tag": "DRIFT / BOOST",
		"desc": "Wuchtiger Muscle-Car mit kräftigem Antritt und breitem Heck.",
		"color": Color("2a223b"),
		"accent": Color("ff2a85"),
		"speed": 44.0,
		"accel": 35.5,
		"handling": 3.60,
		"drift": 1.38,
		"weight": 0.82,
		"boost": 1.32,
		"radius": 1.18,
		"bars": {"speed": 0.80, "handling": 0.98, "weight": 0.44, "boost": 0.98},
	},
]

const HACKS := {
	"oil": {
		"id": "oil",
		"name": "ÖLPFÜTZE",
		"short": "ÖL",
		"color": Color("b06cff"),
		"desc": "Öl hinter dir: Wer durchfährt, verliert den Grip und dreht sich.",
	},
	"spikes": {
		"id": "spikes",
		"name": "NAGELBAND",
		"short": "SPIKES",
		"color": Color("c8d2e0"),
		"desc": "Nagelband quer hinter dir: Schaden und platte Reifen.",
	},
	"rocket": {
		"id": "rocket",
		"name": "RAKETEN",
		"short": "RAKETE",
		"color": Color("ff8c1a"),
		"desc": "Drei Raketen mit leichter Zielsuche nach vorn.",
	},
	"minigun": {
		"id": "minigun",
		"name": "MINIGUN",
		"short": "MG",
		"color": Color("ffd23f"),
		"desc": "Zwei Sekunden Dauerfeuer auf dem Dach.",
	},
	"laser": {
		"id": "laser",
		"name": "PLASMA-LASER",
		"short": "LASER",
		"color": Color("ff2a6a"),
		"desc": "Lädt kurz auf und brennt dann durch alles, was voraus ist.",
	},
	"mine": {
		"id": "mine",
		"name": "HAFTMINE",
		"short": "MINE",
		"color": Color("ff4040"),
		"desc": "Liegt hinter dir und geht hoch, wenn jemand darüberfährt.",
	},
	"emp": {
		"id": "emp",
		"name": "EMP-IMPULS",
		"short": "EMP",
		"color": Color("00f0ff"),
		"desc": "Schockwelle im Umkreis – Gegner stottern und verlieren Antrieb.",
	},
	"firewall": {
		"id": "firewall",
		"name": "FIREWALL-SCHILD",
		"short": "SHIELD",
		"color": Color("33ff99"),
		"desc": "Blockiert 1 Treffer, Angriff oder harten Bandenprall.",
	},
}

const HACK_KEYS := ["rocket", "minigun", "laser", "mine", "oil", "spikes", "emp", "firewall"]
## So lange dreht das Glücksrad, bevor ein Item benutzt werden kann.
const ROLL_TIME := 1.6

const TRACKS := [
	{
		"id": "neon_markt",
		"name": "Neon-Markt Sektor 04",
		"arena": false,
		"desc": "Verregnete Megacity-Gassen, Holo-Checkpoints, Transportdrohnen & Stromausfall-Sektor.",
		"road_w": 18.0,
		"sky_top": Color("060914"),
		"sky_horizon": Color("151329"),
		"accent_a": Color("00f0ff"),
		"accent_b": Color("ff2a85"),
		"waypoints": [
			Vector2(-42, 110),
			Vector2(4, 110),
			Vector2(51, 110),
			Vector2(98, 109),
			Vector2(140, 85),
			Vector2(144, 38),
			Vector2(110, 13),
			Vector2(64, 17),
			Vector2(38, -13),
			Vector2(60, -47),
			Vector2(115, -51),
			Vector2(144, -85),
			Vector2(119, -123),
			Vector2(64, -128),
			Vector2(13, -110),
			Vector2(-13, -68),
			Vector2(-51, -51),
			Vector2(-81, -85),
			Vector2(-86, -123),
			Vector2(-119, -136),
			Vector2(-153, -106),
			Vector2(-144, -55),
			Vector2(-102, -26),
			Vector2(-106, 17),
			Vector2(-149, 42),
			Vector2(-144, 92),
			Vector2(-94, 110),
		],
		"shortcut": [Vector2(110, 13), Vector2(83, -19), Vector2(60, -47)],
		"boost_pads": [
			{"wp": 1, "t": 0.5, "drift_only": false},
			{"wp": 4, "t": 0.3, "drift_only": true},
			{"wp": 10, "t": 0.3, "drift_only": false},
			{"wp": 12, "t": 0.3, "drift_only": true},
			{"wp": 20, "t": 0.3, "drift_only": true},
			{"wp": 25, "t": 0.5, "drift_only": false},
		],
		"shutters": [
			{"wp": 13, "t": 0.5, "phase": 0.0, "period": 7.5},
			{"wp": 23, "t": 0.5, "phase": 3.5, "period": 8.0},
		],
		"drones": [
			{"wp": 2, "t": 0.5, "speed": 11.0},
			{"wp": 14, "t": 0.5, "speed": 13.5},
		],
		"blackout_wp": 16,
		"hack_wps": [2, 7, 13, 18, 24],
	},
	{
		"id": "industrie_docks",
		"name": "Industrie-Docks 99",
		"arena": false,
		"desc": "Hochgeschwindigkeits-Hafenpiste mit Werkshallen, Sicherheits-Schotts & Drift-Boost-Ketten.",
		"road_w": 20.0,
		"sky_top": Color("070c12"),
		"sky_horizon": Color("1c1512"),
		"accent_a": Color("ffb833"),
		"accent_b": Color("00f0ff"),
		"waypoints": [
			Vector2(-47, 128),
			Vector2(4, 128),
			Vector2(55, 128),
			Vector2(106, 128),
			Vector2(153, 109),
			Vector2(162, 61),
			Vector2(128, 41),
			Vector2(76, 42),
			Vector2(26, 42),
			Vector2(-17, 30),
			Vector2(-24, -4),
			Vector2(8, -27),
			Vector2(60, -30),
			Vector2(115, -30),
			Vector2(157, -53),
			Vector2(155, -104),
			Vector2(110, -123),
			Vector2(60, -106),
			Vector2(8, -123),
			Vector2(-47, -106),
			Vector2(-98, -128),
			Vector2(-149, -110),
			Vector2(-157, -64),
			Vector2(-119, -38),
			Vector2(-106, 4),
			Vector2(-144, 38),
			Vector2(-153, 89),
			Vector2(-123, 126),
		],
		"shortcut": [Vector2(26, 42), Vector2(42, 5), Vector2(60, -30)],
		"boost_pads": [
			{"wp": 1, "t": 0.5, "drift_only": false},
			{"wp": 4, "t": 0.5, "drift_only": true},
			{"wp": 7, "t": 0.5, "drift_only": false},
			{"wp": 12, "t": 0.6, "drift_only": false},
			{"wp": 14, "t": 0.5, "drift_only": true},
			{"wp": 18, "t": 0.4, "drift_only": true},
			{"wp": 26, "t": 0.3, "drift_only": false},
		],
		"shutters": [
			{"wp": 6, "t": 0.4, "phase": 1.0, "period": 6.5},
			{"wp": 12, "t": 0.2, "phase": 4.0, "period": 7.0},
			{"wp": 21, "t": 0.4, "phase": 2.2, "period": 6.8},
		],
		"drones": [
			{"wp": 7, "t": 0.2, "speed": 14.0},
			{"wp": 19, "t": 0.5, "speed": 12.5},
		],
		"blackout_wp": 11,
		"hack_wps": [2, 6, 13, 17, 23],
	},
	{
		"id": "scrap_arena",
		"name": "Scrap-Arena Null",
		"arena": true,
		"desc": "Offener Neon-Schrottplatz für Ramm-Chaos, Boost-Kreuz und Quick-Hack-Duelle.",
		"road_w": 96.0,
		"arena_radius": 56.0,
		"sky_top": Color("090612"),
		"sky_horizon": Color("240b24"),
		"accent_a": Color("ff2a85"),
		"accent_b": Color("00f0ff"),
		"waypoints": [
			Vector2(0, 34),
			Vector2(34, 0),
			Vector2(0, -34),
			Vector2(-34, 0),
		],
		"shortcut": [],
		"boost_pads": [],
		"shutters": [],
		"drones": [],
		"blackout_wp": -1,
		"hack_wps": [],
	},
]


static func vehicle(idx: int) -> Dictionary:
	return VEHICLES[clampi(idx, 0, VEHICLES.size() - 1)]


static func track(idx: int) -> Dictionary:
	return TRACKS[clampi(idx, 0, TRACKS.size() - 1)]


static func race_tracks() -> Array[int]:
	var out: Array[int] = []
	for i in TRACKS.size():
		if not bool(TRACKS[i].get("arena", false)):
			out.append(i)
	return out


static func arena_track() -> int:
	for i in TRACKS.size():
		if bool(TRACKS[i].get("arena", false)):
			return i
	return TRACKS.size() - 1
