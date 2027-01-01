class_name StationLayout
extends RefCounted
## The station's layout (slice 334): districts, plazas, junction nodes and trunk links, read from
## data/station_layout.json. The sites are not in the file: their positions are read from the
## constants that place them, so nothing is kept twice. docs/design/station_layout.md has the plan.

const PATH: String = "res://data/station_layout.json"
## The layout a farm's saved poses are on. A save from before slice 334 has none (0).
const VERSION: int = 1
## A rover parked this close to the old aquifer pad moves with it (metres).
const MIGRATE_REACH_M: float = 6.0
## Not a constant anywhere else: main_farm.tscn's FieldCalPad node, and Bram's bay in data/farm_stops.json.
const FIELD_CAL_PAD := Vector2(13.5, 15.0)
const BRAM_BAY_STOP: String = "bram_bay"
## Which Way: main_farm.tscn's SoilProbeModel, and dry ground on the near shore to fish from [PLACEHOLDER].
const SOIL_PROBE_AT := Vector2(-7.8, 12.5)
const RIVER_BANK_AT := Vector2(-40.0, 20.0)
const LAKE_SHORE_AT := Vector2(-64.0, 57.0)
const PUCKER_SHORE_AT := Vector2(92.0, -84.0)  # [PLACEHOLDER]
## A plaza row with no radius_m gets this one (metres); every reader goes through plaza_radius().
const DEFAULT_PLAZA_RADIUS_M: float = 6.0

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _lists: Dictionary = {}


static func _table() -> Dictionary:
	if not _loaded:
		_loaded = true
		var text: String = FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(text)
		if parsed is Dictionary:
			_data = parsed
		else:
			push_error("StationLayout: %s is not a JSON object." % PATH)
	return _data


## The rows under `key`, built once. Read-only: callers must not change them.
static func _list(key: String) -> Array[Dictionary]:
	if _lists.has(key):
		return _lists[key]
	var out: Array[Dictionary] = []
	var raw: Variant = _table().get(key, [])
	if raw is Array:
		for row: Variant in raw as Array:
			# A plaza with no valid point is skipped here, so no reader ever sees it.
			if row is Dictionary and (key != "plazas" or point((row as Dictionary).get("at")) != Vector2.INF):
				out.append(row)
	_lists[key] = out
	return out


static func districts() -> Array[Dictionary]:
	return _list("districts")


static func plazas() -> Array[Dictionary]:
	return _list("plazas")


## A plaza's radius in metres (DEFAULT_PLAZA_RADIUS_M if the row has none).
static func plaza_radius(plaza: Dictionary) -> float:
	return float(plaza.get("radius_m", DEFAULT_PLAZA_RADIUS_M))


static func junctions() -> Array[Dictionary]:
	return _list("junctions")


## Each link as [from_id, to_id] (junction or site ids).
static func links() -> Array[Array]:
	var out: Array[Array] = []
	var raw: Variant = _table().get("links", [])
	if raw is Array:
		for row: Variant in raw as Array:
			if row is Array and (row as Array).size() == 2:
				out.append([String(row[0]), String(row[1])])
	return out


## The point [x, z] of a data row, as a Vector2.
static func point(raw: Variant) -> Vector2:
	if raw is Array and (raw as Array).size() >= 2 and (raw[0] is float or raw[0] is int) and (raw[1] is float or raw[1] is int):
		return Vector2(float(raw[0]), float(raw[1]))
	return Vector2.INF


## The ids of every site, in the order the districts list them.
static func site_ids() -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in districts():
		for id: Variant in row.get("sites", []):
			out.append(String(id))
	return out


## Where site `id` is (x, z), read from the constants that place it; Vector2.INF if unknown.
static func site_at(id: String) -> Vector2:
	if Structures.Lots.ROWS.has(id): return Structures.Lots.mailbox(id)
	for lot: Dictionary in Structures.Lots.ROWS.values():
		if lot.place == id: return lot.errand
	match id:
		"farm":
			# Read raw: the path network ends here, and BiomeData.rows() checks against its roads.
			return BiomeData.raw_centre(&"farm")
		"cal_lab", "house":
			return LandMeasure.AIRLOCK
		"field_cal_pad":
			return FIELD_CAL_PAD
		"notice_board":
			return Vector2(NoticeBoard.FARM_POSITION.x, NoticeBoard.FARM_POSITION.z)
		"bram_bay":
			var bay: Vector3 = RoverAutopilot.stop_position(BRAM_BAY_STOP)
			return Vector2(bay.x, bay.z)
		"rover_start":
			return Vector2(GameState.ROVER_START_ORIGIN.x, GameState.ROVER_START_ORIGIN.z)
		"tunnel_exit":
			return Vector2(GameState.TUNNEL_EXIT.x, GameState.TUNNEL_EXIT.z)
		"lab_quarter":
			return BiomeData.raw_marker(&"lab_quarter")
		"satellite_relay":
			return Terrain.RELAY
		"aquifer_pad":
			return Vector2(GameState.AQUIFER_PAD.x, GameState.AQUIFER_PAD.z)
		"mine_pad":
			return Vector2(GameState.MINE_PAD.x, GameState.MINE_PAD.z)
		"tunnel_pad":
			return Vector2(GameState.TUNNEL_PAD.x, GameState.TUNNEL_PAD.z)
		"basalt_ridge":
			return BiomeData.raw_marker(&"basalt_ridge")
		"landing_field":
			return BiomeData.raw_marker(&"landing_field")
		"landing_slab":
			return LandingDressing.SLAB_AT
		"shuttle_terminal":
			return Shuttle.TERMINAL_AT
		"ice_pad":
			return Vector2(GameState.ICE_PAD.x, GameState.ICE_PAD.z)
		"frost_flats":
			return BiomeData.raw_marker(&"frost_flats")
		"valles_pad":
			return Vector2(GameState.VALLES_PAD.x, GameState.VALLES_PAD.z)
		MaybeShed.ID:
			return MaybeShed.ENTRANCE_AT
		"colony_ruin":
			return ColonyRuin.ENTRANCE_AT
		"olympus_pad":
			return Vector2(GameState.OLYMPUS_PAD.x, GameState.OLYMPUS_PAD.z)
		"polar_pad":
			return Vector2(GameState.POLAR_PAD.x, GameState.POLAR_PAD.z)
		# Which Way: spots only a pinned quest's arrow asks for. No district lists them.
		"soil_probe":
			return SOIL_PROBE_AT
		"roz_claim":
			return ClaimCase.CENTER
		"claim_puddle":
			return ClaimCase.PUDDLE_AT
		"claim_board":
			return ClaimCase.BOARD_AT
		"buying_meter":
			return ShortCase.SPOT
		"laundry_pod":
			return GroundfallCase.HATCH_AT
		"nought_hatch":
			return PatchQuests.HATCH_AT
		"hill_crack":
			return CupboardCrack.MOUTH
		"camp_radio":
			return RingCase.RADIO_AT
		"camp_table":
			return VoteCase.TABLE_AT
		"b_shift_hatch":
			return SticksCase.HATCH_AT
		"circus_tank_door":
			return CircusFront.FRONT
		"tryout_corner":
			return TryoutCorner.NETTIE_AT
		"dust_meter":
			return UmbrellaQuest.METER
		"boot_washer":
			return WasherQuest.FRONT
		"helper_line":
			return ButtonQuest.spot(ButtonQuest.known(GameState)[0])
		"cold_bridge":
			return BridgeCase.spot(GameState)
		"quiet_house_door":
			return QuietCase.HATCH_AT
		"burrow_end_door":
			return BurrowCase.HATCH_AT
		"quill_ship":
			return SecondCase.spot(SecondCase.CLOCK_KEEPER)
		"star_stand":
			return StarCase.SHIP_STAND
		"colony_datum":
			return StarCase.DATUM_STAND
		"ping_case":
			return PingCase.CASE_AT
		"umbra_camp":
			return UmbraCamp.CENTER
		"nana_radio":
			return NanaCase.RADIO_AT
		"nana_next":
			return NanaCase.here(NanaCase.of(GameState.second_state))
		"nana_cave":
			var mouth: Vector2 = EchoCase.mouth(GameState.second_state)
			return mouth if mouth.is_finite() else NanaCase.RADIO_AT  # until she is traced, her set
		"nana_home":
			return EchoCase.NANA_AT
		"on_behalf_next":
			return OnBehalfCase.next_spot(GameState)
		"river_bank":
			return RIVER_BANK_AT
		"river_landing":
			return RiverSpeedQuest.LANDING
		"lake_shore":
			return LAKE_SHORE_AT
		"pucker_shore":
			return PUCKER_SHORE_AT
		"river_pump":
			return RiverPump.PUMP_AT
		"flow_meter":
			return RiverPump.METER_AT
		"plant_panel":
			return WaterPlant.PANEL_AT
		"plant_tank":
			return WaterPlant.TANK_AT
	return Vector2.INF


## The district that lists site `id`, or "" if none does.
static func district_of(site_id: String) -> String:
	for row: Dictionary in districts():
		if (row.get("sites", []) as Array).has(site_id):
			return String(row.get("id", ""))
	return ""


static func district(id: String) -> Dictionary:
	for row: Dictionary in districts():
		if String(row.get("id", "")) == id:
			return row
	return {}


## Where junction or site `id` is (x, z); Vector2.INF if it is neither.
static func node_at(id: String) -> Vector2:
	for row: Dictionary in junctions():
		if String(row.get("id", "")) == id:
			return point(row.get("at"))
	return site_at(id)


## Whether `at` is inside district `id`'s reach (the frontier covers the whole map).
static func in_reach(id: String, at: Vector2) -> bool:
	var row: Dictionary = district(id)
	if row.is_empty():
		return false
	if String(row.get("role", "")) == "outlying":
		return absf(at.x) <= Terrain.HALF_M and absf(at.y) <= Terrain.HALF_M
	return at.distance_to(point(row.get("centre"))) <= float(row.get("radius_m", 0.0))


## Everything as plain data, for tools/layout_dump.gd.
static func to_dict() -> Dictionary:
	var sites: Array = []
	for id: String in site_ids():
		var at: Vector2 = site_at(id)
		sites.append({"id": id, "at": [at.x, at.y], "district": district_of(id)})
	return {"districts": districts(), "plazas": plazas(), "junctions": junctions(), "links": links(), "paths": PathNetwork.paths(), "served_by": PathNetwork.served_by(), "sites": sites}


## Slice 334 moved the flooded aquifer's pad. A farm saved before (from_version 0) has its
## rovers moved by the same offset when they were parked within MIGRATE_REACH_M of the old pad.
## `routes` holds stops by id (no points) today; any "points" list a route has moves the same way.
## The tunnel rover's pose is underground and is left alone. Dug and tilled cells are not touched.
## A moved pose is set back on the ground at the new spot (`dug` is the farm's digging), keeping its
## height above the ground it stood on.
static func migrate_poses(transforms: Dictionary, routes: Dictionary, from_version: int, dug: Dictionary[Vector2i, int] = {}) -> void:
	if from_version >= VERSION:
		return
	var old_pad := Vector2(GameState.AQUIFER_PAD_OLD.x, GameState.AQUIFER_PAD_OLD.z)
	var shift: Vector3 = GameState.AQUIFER_PAD - GameState.AQUIFER_PAD_OLD
	for id: Variant in transforms.keys():
		if id == GameState.TUNNEL_ROVER or not transforms[id] is Transform3D:
			continue
		var pose: Transform3D = transforms[id]
		if Vector2(pose.origin.x, pose.origin.z).distance_to(old_pad) <= MIGRATE_REACH_M:
			var old_at := Vector2(pose.origin.x, pose.origin.z)
			var above: float = pose.origin.y - Terrain.height(old_at, dug)
			pose.origin += Vector3(shift.x, 0.0, shift.z)
			pose.origin.y = Terrain.height(Vector2(pose.origin.x, pose.origin.z), dug) + above
			transforms[id] = pose
	for id: Variant in routes.keys():
		var route: Variant = routes[id]
		if not route is Dictionary or not (route as Dictionary).get("points") is Array:
			continue
		var points: Array = (route as Dictionary)["points"]
		for i: int in points.size():
			if points[i] is Vector3 and Vector2(points[i].x, points[i].z).distance_to(old_pad) <= MIGRATE_REACH_M:
				var above: float = points[i].y - Terrain.height(Vector2(points[i].x, points[i].z), dug)
				points[i] += Vector3(shift.x, 0.0, shift.z)
				points[i].y = Terrain.height(Vector2(points[i].x, points[i].z), dug) + above
