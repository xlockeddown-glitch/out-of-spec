class_name PolarCrawl
extends RefCounted
## The Polar Caps' drill hut (feat/drill-hut): a hut the snow has covered, down a hatch at the hub's
## landing. The last crew was called home and left it tidy. On foot and cold on the suit, in this order:
##   the bunk room has the HEATER; the generator room's door is frozen, so carry the heater to it;
##   the generator's BREAKER unlocks the core store and wakes the keypad; a LADDER goes down the well.
## The puzzle is a real measurement. A string of thermometers (READINGS) hangs in the borehole. Below
## the seasons' reach the ice warms smoothly with depth, so the sensor that does not fit its neighbors
## is the suspect one, and its depth tag is the locker's code. That shows which sensor to doubt, not
## how far off it is. Every door stays open once opened, so nobody can be shut in.
## The notes' text is in ColonyRuin.LOGS_FILE (WalkAreaScene looks every note up there); `log_set`
## stays empty, so they do not count toward the ruin's reward. Every number, name and look here is a
## [PLACEHOLDER].

const ID: String = "polar_crawl"
## The hub cell of the hatch: the landing's south-east corner, floor in every outline
## (PolarDepth.LANDING) and already kept clear of scatter by the camp's ring.
const HUB_HATCH_CELL := Vector2i(14, 18)
## [depth in m, reading in °C], top to bottom, as the note "hut_string_log" gives them [PLACEHOLDER].
const READINGS: Array = [
	[60, -52.4], [100, -52.0], [140, -51.6], [180, -51.3], [220, -50.8], [260, -51.2], [300, -50.0], [340, -49.7],
]
## The tag of the sensor that does not fit the rest (tests/test_polar_crawl.gd works it out again).
const KEYPAD_CODE: String = "0260"
const LABEL_COLOR := Color(0.80, 0.92, 1.0)
const SNOW_LIGHT := Color(0.60, 0.80, 1.0)
const BULB_LIGHT := Color(1.0, 0.90, 0.75)

const ROWS: Array[String] = [
	# Bunk room x 1-5, generator room x 7-12, core store x 14-20.
	"######################",
	"#.....#......#.......#",
	"#.....#......#.......#",
	"#.....#......#.......#",
	"###.#####.#######.####",
	# The passage under the snow: the hatch is at its west end.
	"#....................#",
	"#....................#",
	"######################",
	# Down the ladder: the sample locker x 1-6, the drill well x 8-20.
	"#......#.............#",
	"#......#.............#",
	"#....................#",
	"#......#.............#",
	"######################",
]


static func hub_position() -> Vector3:
	return TunnelRock.at_in(PolarDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


## What shows above the snow: a hatch plate, a ridge of roof in a drift, a stovepipe and a label
## (visual only, zero collision) [PLACEHOLDER].
static func build_hub_hatch(decor: Node3D) -> void:
	var at: Vector3 = hub_position()
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.6, 0.08, 1.6)), at + Vector3(-0.3, 0.04, -0.3), TunnelLook.flat_mat(Color(0.45, 0.47, 0.50))))
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.2, 0.10, 1.2)), at + Vector3(-0.3, 0.06, -0.3), TunnelLook.flat_mat(Color(0.20, 0.22, 0.26))))
	PolarLook.add_snow_drift(decor, at + Vector3(0.6, 0.0, -0.9), 1.1)
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.3, 0.45, 0.6)), at + Vector3(0.6, 0.3, -1.0), TunnelLook.flat_mat(Color(0.42, 0.30, 0.22))))
	decor.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.16, 1.0, 0.16)), at + Vector3(1.0, 0.7, -1.0), TunnelLook.flat_mat(Color(0.30, 0.31, 0.34))))
	decor.add_child(TunnelLook.label("DRILL HUT", at + Vector3(-0.3, 1.4, -0.3), LABEL_COLOR))


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "BURIED DRILL HUT"
	area.rows = PackedStringArray(ROWS)
	area.spawn_cell = Vector2i(2, 5)
	area.hatch_cell = Vector2i(1, 5)
	area.hazards = { "air": false, "cold": true, "dark": false, "falls": false }
	area.pets_allowed = false
	area.doors = [
		{ "id": "d_frost", "cell": Vector2i(9, 4), "kind": "frozen" },
		{ "id": "d_core", "cell": Vector2i(17, 4), "breaker": "generator" },
		{ "id": "d_locker", "cell": Vector2i(7, 10) },
	]
	area.breakers = [{ "id": "generator", "cell": Vector2i(11, 1), "needs": [] }]
	area.keypads = [{ "id": "kp_locker", "cell": Vector2i(8, 8), "door": "d_locker", "code": KEYPAD_CODE, "breaker": "generator" }]
	area.ladders = [
		{ "id": "down", "cell": Vector2i(20, 2), "to_cell": Vector2i(20, 9), "text": "Climb down to the drill well" },
		{ "id": "up", "cell": Vector2i(20, 9), "to_cell": Vector2i(20, 2), "text": "Climb up to the core store" },
	]
	area.pieces = [
		{ "id": "heater", "kind": "heater", "cell": Vector2i(4, 1) },
		{ "id": "core_rack", "kind": "note", "cell": Vector2i(17, 1), "label": "CORE RACK", "text": "Rack after rack of ice cores, every one with its depth on it." },
		{ "id": "borehole", "kind": "note", "cell": Vector2i(15, 10), "label": "BOREHOLE", "text": "A cable runs down into the dark. The readings are on the desk." },
	]
	area.logs = [
		{ "id": "hut_bunk_notice", "cell": Vector2i(2, 1) },
		{ "id": "hut_generator_log", "cell": Vector2i(7, 1) },
		{ "id": "hut_core_store", "cell": Vector2i(15, 2) },
		{ "id": "hut_string_log", "cell": Vector2i(12, 9) },
	]
	# One thing in each, so the line on screen names everything a cache paid.
	area.caches = [
		{ "id": "c0", "cell": Vector2i(8, 2), "reward": { "items": { "crisp_crumb": 2, "ice_salt": 1 } } },
		{ "id": "c1", "cell": Vector2i(18, 2), "reward": { "credits": 70 } },
		{ "id": "c2", "cell": Vector2i(2, 9), "reward": { "credits": 90, "decor": ["decor_old_standard"] } },
	]
	# Dim until the generator runs (WalkAreaState.lit_at shortens the torch).
	area.rooms = [
		_room("bunk_room", Rect2i(1, 1, 5, 3), Color(0.50, 0.42, 0.36)),
		_room("generator_room", Rect2i(7, 1, 6, 3), Color(0.42, 0.44, 0.48)),
		_room("core_store", Rect2i(14, 1, 7, 3), Color(0.60, 0.70, 0.78)),
		_room("passage", Rect2i(1, 4, 20, 3), Color(0.70, 0.78, 0.84)),
		_room("locker", Rect2i(1, 8, 7, 4), Color(0.50, 0.42, 0.36)),
		_room("drill_well", Rect2i(8, 8, 13, 4), Color(0.55, 0.68, 0.80)),
	]
	area.scenery = [
		{ "kind": "bunk", "cell": Vector2i(1, 2) }, { "kind": "bunk", "cell": Vector2i(1, 3) },
		{ "kind": "bunk", "cell": Vector2i(5, 3) }, { "kind": "console", "cell": Vector2i(10, 1) },
		{ "kind": "crate", "cell": Vector2i(7, 3) }, { "kind": "crate", "cell": Vector2i(14, 1) },
		{ "kind": "bench", "cell": Vector2i(14, 3) },
		{ "kind": "bench", "cell": Vector2i(12, 8) }, { "kind": "console", "cell": Vector2i(16, 8) },
		{ "kind": "crate", "cell": Vector2i(1, 8) }, { "kind": "crate", "cell": Vector2i(1, 11) },
		{ "kind": "crate", "cell": Vector2i(5, 11) },
	]
	area.look = {
		"floor": Color(0.70, 0.78, 0.84), "wall": Color(0.74, 0.82, 0.90), "bg": Color(0.03, 0.05, 0.08),
		"ambient": Color(0.55, 0.64, 0.76), "ambient_energy": 0.6, "icicles": true,
		"lights": [
			{ "cell": Vector2i(3, 2), "color": BULB_LIGHT }, { "cell": Vector2i(10, 2), "color": BULB_LIGHT },
			{ "cell": Vector2i(17, 2), "color": SNOW_LIGHT }, { "cell": Vector2i(4, 5), "color": SNOW_LIGHT },
			{ "cell": Vector2i(14, 5), "color": SNOW_LIGHT }, { "cell": Vector2i(4, 9), "color": BULB_LIGHT },
			{ "cell": Vector2i(11, 9), "color": SNOW_LIGHT }, { "cell": Vector2i(17, 9), "color": SNOW_LIGHT },
		],
	}
	area.exit_scene = SceneSwitcher.POLAR_SCENE
	area.exit_text = "Back up to the ice"
	area.hub_place = PolarDepth.ZONE
	area.near_hub = near_hub_hatch
	return area


static func _room(room_id: String, rect: Rect2i, color: Color) -> Dictionary:
	return { "id": room_id, "rect": rect, "floor": color, "breaker": "generator", "dark": true }
