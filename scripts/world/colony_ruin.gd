class_name ColonyRuin
extends RefCounted
## Slice 324: the collapsed first-colony habitat, two floors of WalkArea joined by a stairwell.
## Reached by rover: a sunken airlock in a Badlands outcrop on the farm map. The lower floor
## (airlock, hab, lab, storeroom) is dark; the upper floor (greenhouse, command) is lit. Three
## puzzles: a breaker per room (command needs the rest), a keypad whose code is in the crew
## logs, and a jammed bulkhead before the storeroom. Lore text lives in LOGS_FILE.
## Every number, cell, name, colour and reward here is a [PLACEHOLDER].

const ID: String = "colony_ruin"
const UPPER_ID: String = "colony_ruin_upper"
const LOGS_FILE: String = "res://data/colony_ruin_logs.json"

# --- The surface entrance (farm map, metres) [PLACEHOLDER spot: a clear, flat Badlands
# outcrop away from roads, the farm and the dig clearing; found by a scan of open cells]. ---
const ENTRANCE_AT := Vector2(94.0, 10.0)
## Where the rover parks: west of the airlock door.
const PARK_AT := Vector2(88.0, 10.0)
## A rover this close to PARK_AT, and stopped, may let its driver walk in. The host checks
## the place only: its word of the rover's speed can lag a stop (CoopWalkers._may_enter_area).
const PARK_REACH_M: float = 5.5
const PARK_STOPPED_MPS: float = 0.5
## The parking pad's trigger box. Its corners (3.5 m out) plus the rover body's own overlap
## stay inside PARK_REACH_M, so a rover that trips the pad is always close enough.
const PARK_PAD_SIZE := Vector3(5.0, 3.0, 5.0)
## What scatter and roads keep clear: the outcrop and the whole parking circle
## (x 82.5-93.5; the outcrop reaches x 98).
const FOOTPRINT_AT := Vector2(91.0, 10.0)
const FOOTPRINT_HALF := Vector2(9.0, 6.0)
## The outcrop's solid blocks as [size, offset from ENTRANCE_AT, m]: drawn and collided from these.
const OUTCROP_BLOCKS: Array = [
	[Vector3(5.0, 2.6, 7.0), Vector3(1.5, 1.3, 0.0)], [Vector3(2.2, 3.4, 2.4), Vector3(2.4, 1.7, -2.6)],
	[Vector3(2.0, 1.8, 2.6), Vector3(0.6, 0.9, 3.0)], [Vector3(1.4, 1.0, 1.4), Vector3(-1.4, 0.5, -3.4)],
]
## The world's solid props are on layer 1 (BigScatter.WORLD_LAYER); the rover collides with it.
const OUTCROP_LAYER: int = 1
const DIG_REFUSAL: String = "Old colony ground: nothing can be dug or built here."
const ENTRANCE_HINT: String = "Collapsed habitat"
const ENTRANCE_LABEL: String = "OLD COLONY HAB"
const OUTCROP_COLOR := Color(0.48, 0.30, 0.22)
const DRIFT_COLOR := Color(0.70, 0.50, 0.36)
const AIRLOCK_COLOR := Color(0.62, 0.62, 0.58)
const LABEL_COLOR := Color(0.95, 0.80, 0.35)

# --- Puzzles. ---
## The command keypad's code; the crew logs give it away (LOGS_FILE, log "lab_terminal").
const KEYPAD_CODE: String = "4071"
## Heaves on the jammed storeroom bulkhead before it gives.
const BULKHEAD_PRESSES: int = 5
## Read every log on both floors: a one-time thank-you [PLACEHOLDER].
const ALL_LOGS_REWARD: Dictionary = { "credits": 60 }

# --- Loot [PLACEHOLDER items; ids are in data/items.json]. ---
## House decor pieces since slice 331 (data/decor.json, source "ruin").
const DECOR_ITEMS: Array[String] = ["decor_bunk_lamp", "decor_crew_photo", "decor_seed_tray", "decor_mission_plaque"]
## Worn calibration standards ('old standards').
const OLD_STANDARDS: Array[String] = ["old_standard_mass", "old_standard_gauge_block", "old_standard_thermometer"]
## Slice 330: GameState._grant_walk_reward teaches this card (recipe "colony_stew") when the cache opens.
const RECIPE_CARD: String = "recipe_card_colony_stew"

# --- Room floors and props. ---
const ROOM_COLORS: Dictionary = {
	"airlock": Color(0.50, 0.50, 0.48),
	"corridor": Color(0.42, 0.38, 0.34),
	"hab": Color(0.52, 0.42, 0.30),
	"lab": Color(0.62, 0.64, 0.66),
	"stairwell": Color(0.40, 0.40, 0.44),
	"storeroom": Color(0.45, 0.36, 0.26),
	"landing": Color(0.40, 0.40, 0.44),
	"greenhouse": Color(0.34, 0.46, 0.28),
	"command": Color(0.30, 0.34, 0.46),
	"upper_corridor": Color(0.42, 0.38, 0.34),
}

## The habitat that is drawn on the surface. Without its file the outcrop of boxes stands there. Tests change it.
static var hab_path: String = "res://assets/voxels_cute/colony_hab.glb"
static var _logs_data: Dictionary = {}


## Lower floor, the way in. Columns: airlock 1-4, hab 6-13, lab 15-20, stairwell 22-24;
## the corridor (rows 5-6) is choked by rubble at 9-10, so the way east is through the hab;
## the storeroom (rows 8-10) sits behind the jammed bulkhead at (17, 7).
static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = "COLLAPSED HABITAT - LOWER DECK"
	area.rows = PackedStringArray([
		"##########################",
		"#....#...x....#......#...#",
		"#....#...x....#......#...#",
		"#....#........#......#...#",
		"##.####.####.####.#####.##",
		"#........xx..............#",
		"#........xx..............#",
		"#################.########",
		"###############......#####",
		"###############......#####",
		"###############......#####",
		"##########################",
	])
	area.spawn_cell = Vector2i(2, 3)
	area.hatch_cell = Vector2i(2, 1)
	area.hazards = { "air": false, "cold": false, "dark": true, "falls": false }
	area.pets_allowed = true
	area.exit_scene = SceneSwitcher.FARM_SCENE
	area.exit_text = "Out through the airlock"
	area.rooms = [
		{ "id": "airlock", "rect": Rect2i(1, 1, 4, 3), "floor": ROOM_COLORS["airlock"], "breaker": "" },
		{ "id": "hab", "rect": Rect2i(6, 1, 8, 3), "floor": ROOM_COLORS["hab"], "breaker": "hab" },
		{ "id": "lab", "rect": Rect2i(15, 1, 6, 3), "floor": ROOM_COLORS["lab"], "breaker": "lab" },
		{ "id": "stairwell", "rect": Rect2i(22, 1, 3, 3), "floor": ROOM_COLORS["stairwell"], "breaker": "" },
		{ "id": "corridor", "rect": Rect2i(1, 4, 24, 3), "floor": ROOM_COLORS["corridor"], "breaker": "" },
		{ "id": "storeroom", "rect": Rect2i(15, 7, 6, 4), "floor": ROOM_COLORS["storeroom"], "breaker": "" },
	]
	area.breakers = [
		{ "id": "hab", "cell": Vector2i(4, 5), "needs": [] },
		{ "id": "lab", "cell": Vector2i(15, 5), "needs": ["hab"] },
	]
	area.doors = [
		{ "id": "d_lab", "cell": Vector2i(17, 4), "breaker": "lab" },
		{ "id": "d_store", "cell": Vector2i(17, 7) },
	]
	area.bulkheads = [{ "id": "bh_store", "cell": Vector2i(18, 6), "door": "d_store", "presses": BULKHEAD_PRESSES }]
	area.logs = [
		{ "id": "airlock_board", "cell": Vector2i(4, 1) },
		{ "id": "hab_rationing", "cell": Vector2i(7, 1) },
		{ "id": "hab_bunk_note", "cell": Vector2i(13, 2) },
		{ "id": "lab_terminal", "cell": Vector2i(19, 2), "breaker": "lab" },
		{ "id": "store_ledger", "cell": Vector2i(15, 10) },
	]
	area.caches = [
		{ "id": "c_lab", "cell": Vector2i(16, 1), "reward": { "credits": 30, "items": { OLD_STANDARDS[0]: 1, OLD_STANDARDS[1]: 1 } } },
		{ "id": "c_store", "cell": Vector2i(19, 9), "reward": { "items": { RECIPE_CARD: 1 }, "decor": [DECOR_ITEMS[0], DECOR_ITEMS[1]] } },
	]
	area.stairs = [{ "id": "up", "cell": Vector2i(23, 1), "to_area": UPPER_ID, "to_cell": Vector2i(2, 2) }]
	area.log_set = ID
	area.log_reward = ALL_LOGS_REWARD
	area.scenery = [
		{ "kind": "bunk", "cell": Vector2i(6, 1) }, { "kind": "bunk", "cell": Vector2i(11, 1) },
		{ "kind": "bunk", "cell": Vector2i(12, 1) }, { "kind": "bench", "cell": Vector2i(15, 3) },
		{ "kind": "bench", "cell": Vector2i(20, 3) }, { "kind": "bench", "cell": Vector2i(20, 1) },
		{ "kind": "rubble", "cell": Vector2i(8, 6) }, { "kind": "rubble", "cell": Vector2i(11, 5) },
		{ "kind": "crate", "cell": Vector2i(16, 8) }, { "kind": "crate", "cell": Vector2i(20, 10) },
	]
	return area


## Upper floor, lit: landing 1-3, greenhouse 5-12, command 14-18 behind its keypad door at
## (16, 5); the corridor (rows 6-7) has a fall of rubble at 10-11. No hatch: the stairs go down.
static func build_upper() -> WalkArea:
	var area := WalkArea.new()
	area.id = UPPER_ID
	area.nodes = [
		_green("lettuce", "Stubborn lettuce", Vector2i(7, 2), "hydro_greens", 2, Color("#c2eb50")),
		_green("mint", "Wandering mint", Vector2i(9, 2), "hydro_herb", 2, Color("#39e4ae")),
		_green("radish", "Volunteer radish", Vector2i(11, 3), "hydro_greens", 3, Color("#86cb47")),
		_green("thyme", "Old colony thyme", Vector2i(7, 4), "hydro_herb", 3, Color("#80adc9")),
	]
	area.title = "COLLAPSED HABITAT - UPPER DECK"
	area.rows = PackedStringArray([
		"####################",
		"#...#.x......#.....#",
		"#...#........#.....#",
		"#...#........#.....#",
		"#...#........#.....#",
		"##.#####.#######.###",
		"#..................#",
		"#.........xx.......#",
		"####################",
	])
	area.spawn_cell = Vector2i(2, 2)
	area.hatch_cell = Vector2i(2, 2)
	area.hazards = { "air": false, "cold": false, "dark": false, "falls": false }
	area.pets_allowed = true
	area.exit_scene = ""
	area.rooms = [
		{ "id": "landing", "rect": Rect2i(1, 1, 3, 4), "floor": ROOM_COLORS["landing"], "breaker": "" },
		{ "id": "greenhouse", "rect": Rect2i(5, 1, 8, 4), "floor": ROOM_COLORS["greenhouse"], "breaker": "greenhouse" },
		{ "id": "command", "rect": Rect2i(14, 1, 5, 4), "floor": ROOM_COLORS["command"], "breaker": "command", "dark": true },
		{ "id": "upper_corridor", "rect": Rect2i(1, 5, 18, 3), "floor": ROOM_COLORS["upper_corridor"], "breaker": "" },
	]
	area.breakers = [
		{ "id": "greenhouse", "cell": Vector2i(5, 4), "needs": [ID + ":lab"] },
		{ "id": "command", "cell": Vector2i(14, 6), "needs": [ID + ":hab", ID + ":lab", "greenhouse"] },
	]
	area.doors = [{ "id": "d_command", "cell": Vector2i(16, 5) }]
	area.keypads = [{ "id": "kp_command", "cell": Vector2i(17, 6), "door": "d_command", "code": KEYPAD_CODE, "breaker": "command" }]
	area.logs = [
		{ "id": "landing_notice", "cell": Vector2i(1, 4) },
		{ "id": "greenhouse_blight", "cell": Vector2i(11, 1) },
		{ "id": "greenhouse_terminal", "cell": Vector2i(12, 4), "breaker": "greenhouse" },
		{ "id": "command_last", "cell": Vector2i(15, 1) },
	]
	area.caches = [
		{ "id": "c_command", "cell": Vector2i(18, 2), "reward": { "credits": 50, "items": { OLD_STANDARDS[2]: 1 }, "decor": [DECOR_ITEMS[3]] } },
		{ "id": "c_greenhouse", "cell": Vector2i(8, 1), "reward": { "decor": [DECOR_ITEMS[2]] } },
	]
	area.stairs = [{ "id": "down", "cell": Vector2i(2, 1), "to_area": ID, "to_cell": Vector2i(23, 2) }]
	area.log_set = ID
	area.log_reward = ALL_LOGS_REWARD
	area.scenery = [
		{ "kind": "planter", "cell": Vector2i(7, 2) }, { "kind": "planter", "cell": Vector2i(9, 2) },
		{ "kind": "planter", "cell": Vector2i(11, 3) }, { "kind": "planter", "cell": Vector2i(7, 4) },
		{ "kind": "console", "cell": Vector2i(14, 1) }, { "kind": "console", "cell": Vector2i(17, 4) },
		{ "kind": "rubble", "cell": Vector2i(9, 7) }, { "kind": "rubble", "cell": Vector2i(12, 7) },
	]
	return area


# Share the deposit clock and the host's reach check without adding seams to the mining curve.
static func _green(id: String, title: String, cell: Vector2i, item: String, days: int, tint: Color) -> Dictionary:
	return {"id": id, "display_name": title, "kind": "green", "cell": cell, "tint": tint,
		"reward": item, "count": 1, "tool": "", "respawn_days": days, "breaker": "greenhouse",
		"skill": "scavenging", "min_level": 1, "source": "forage_" + id}


static func plant(kit: RoundKit, row: Dictionary, sprout: bool) -> void:
	var leaves: int = 2 if sprout else (8 if row.id == "thyme" else 5)
	var tint: Color = row.tint
	var tall: bool = row.id == "mint" and not sprout
	var size := Vector3(0.36, 0.46, 0.23) if sprout else Vector3(0.54, 0.96 if tall else 0.68, 0.36)
	var base: float = 0.11 if sprout else (0.54 if row.id == "radish" else 0.32)
	for i: int in leaves:
		var angle: float = i * TAU / leaves + (2.36 if sprout else 0.6)
		var at := Vector3(sin(angle), 0, cos(angle)) * (0.17 if sprout else 0.29)
		kit.ball(size, tint.lightened(0.18 * (i % 2)), at + Vector3.UP * base, Vector3(25 if tall else 52, rad_to_deg(angle), 0))
	if not sprout:
		kit.ball(Vector3(0.68, 0.65, 0.68), Color("#ff4767") if row.id == "radish" else tint.lightened(0.32),
			Vector3.UP * (0.22 if row.id == "radish" else 0.43))


## The floors that share the ruin's logs.
static func area_ids() -> Array[String]:
	return [ID, UPPER_ID]


static func is_ruin(area_id: String) -> bool:
	return area_id in area_ids()


# --- Lore. ---

static func logs_data() -> Dictionary:
	if _logs_data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOGS_FILE))
		_logs_data = parsed if parsed is Dictionary else { "logs": {} }
	return _logs_data


## A log's title and text: { "title", "text" }, or {} for an unknown id.
static func log_entry(log_id: String) -> Dictionary:
	var logs: Variant = logs_data().get("logs", {})
	return (logs as Dictionary).get(log_id, {}) if logs is Dictionary else {}


# --- The surface entrance. ---

## What scatter and roads keep clear (LandmarkDressing style).
static func landmark_footprints() -> Dictionary[String, Rect2]:
	return { "ColonyRuin": LandmarkDressing.footprint(FOOTPRINT_AT, FOOTPRINT_HALF) }


## True once, and clears the mark, if the farm is being built after a ruin visit (its rover is
## to be put back at ZoneDepth.arrive_at). A pending arrival of any other flow is left alone.
static func take_arrival() -> bool:
	if not ZoneDepth.arrive_pending or not is_ruin(ZoneDepth.arrive_from):
		return false
	ZoneDepth.arrive_pending = false
	ZoneDepth.arrive_from = ""
	return true


## True when farm cell `at` lies under the ruin's footprint: nothing is dug or built there.
## The footprint is in metres, so the cell's middle is taken in metres (slice 352: it was
## compared as a cell index, which missed the ruin and refused cells far from it).
static func on_footprint(at: Vector2i) -> bool:
	return LandmarkDressing.footprint(FOOTPRINT_AT, FOOTPRINT_HALF).has_point((Vector2(at) + Vector2(0.5, 0.5)) * Terrain.CELL_M)


## A rover parked for the ruin: within PARK_REACH_M of PARK_AT and stopped.
static func parked_at_entrance(rover_at: Vector3, speed_mps: float) -> bool:
	return Vector2(rover_at.x, rover_at.z).distance_to(PARK_AT) <= PARK_REACH_M and absf(speed_mps) <= PARK_STOPPED_MPS


## The solid outcrop and the label are the same with the habitat's model and with its stand-in.
static func build_entrance() -> Node3D:
	var root := Node3D.new()
	root.name = "ColonyRuinEntrance"
	var ground: float = Terrain.height(ENTRANCE_AT, {}, true)
	root.position = Vector3(ENTRANCE_AT.x, ground, ENTRANCE_AT.y)
	var body := StaticBody3D.new()
	body.name = "OutcropBody"
	body.collision_layer = OUTCROP_LAYER
	body.collision_mask = 0
	root.add_child(body)
	for block: Array in OUTCROP_BLOCKS:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = block[0]
		shape.shape = box
		shape.position = block[1]
		body.add_child(shape)
	var hab: PackedScene = load(hab_path) as PackedScene if ResourceLoader.exists(hab_path) else null
	if hab != null:
		var model := hab.instantiate()
		model.name = "ColonyHab"
		root.add_child(model)
	else:
		_build_outcrop(root)
	root.add_child(TunnelLook.label(ENTRANCE_LABEL, Vector3(-1.0, 3.6, 0.0), LABEL_COLOR))
	return root


## Stands in for the habitat's model when its file is missing.
static func _build_outcrop(root: Node3D) -> void:
	var rock: Material = TunnelLook.flat_mat(OUTCROP_COLOR)
	var drift: Material = TunnelLook.flat_mat(DRIFT_COLOR)
	var steel: Material = TunnelLook.flat_mat(AIRLOCK_COLOR)
	for block: Array in OUTCROP_BLOCKS:
		root.add_child(TunnelLook.part(TunnelLook.box(block[0]), block[1], rock))
	root.add_child(TunnelLook.part(TunnelLook.box(Vector3(3.0, 0.6, 5.0)), Vector3(-0.4, 0.3, -0.2), drift))
	# The airlock: a steel frame sunk into the west face, with a ramp of boxes down to it.
	root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.4, 2.2, 2.6)), Vector3(-1.1, 0.6, 0.0), steel))
	root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.5, 1.6, 1.6)), Vector3(-1.2, 0.3, 0.0), TunnelLook.flat_mat(Color(0.15, 0.15, 0.16))))
	for step: int in 3:
		var at := Vector3(-2.0 - float(step), -0.2 + float(step) * 0.12, 0.0)
		# Each step's top clears the ground under it, so the two do not flicker.
		at.y = maxf(at.y, LandingDressing.highest_under(Vector4(ENTRANCE_AT.x + at.x, ENTRANCE_AT.y, 0.5, 0.9), {}, true) - root.position.y - 0.1 + CuteFloors.CLEAR_M)
		root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.0, 0.2, 1.8)), at, drift))


## The pad the rover parks on (body layer 2, as the other pads).
static func build_pad() -> ParkingPad:
	var pad := ParkingPad.new()
	pad.name = "ColonyRuinPad"
	pad.collision_layer = 0
	pad.collision_mask = 2
	pad.position = Vector3(PARK_AT.x, Terrain.height(PARK_AT, {}, true), PARK_AT.y)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = PARK_PAD_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, 1.5, 0.0)
	pad.add_child(shape)
	return pad
