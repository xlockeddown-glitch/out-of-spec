extends RefCounted
## ZoneScatter 2 (slice 96): small clutter with no collision in the Phobos, Deimos,
## Valles Marineris and Olympus Mons hubs, plus Valles depths from 2 down.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const SEEDS: Array[int] = [7, 99, 424242]
const DAYS: Array[int] = [0, 5]
const ZONES: Array[String] = ["phobos", "deimos", "valles_marineris", "olympus_caves"]
const FAR_ZONES: Array[String] = ["valles_marineris", "olympus_caves"]
const MOON_ZONES: Array[String] = ["phobos", "deimos"]
const PROTOCOL: int = ProtocolPin.EXPECTED
const SCENES: Array[String] = [
	"res://scripts/world/phobos_hub.gd",
	"res://scripts/world/deimos_hub.gd",
	"res://scripts/world/valles_hub.gd",
	"res://scripts/world/olympus_hub.gd",
]
const DEPTH_ONE_SCENES: Array[String] = [
	"res://scripts/world/phobos_deep.gd",
	"res://scripts/world/deimos_deep.gd",
]

var _lists: Dictionary = {}
var _layouts: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ZoneScatter.reset()


func _layout(zone: String, depth: int, seed_value: int, day: int) -> Dictionary:
	if depth <= 0:
		return {}
	var key: String = "%s|%d|%d|%d" % [zone, depth, seed_value, day]
	if not _layouts.has(key):
		_layouts[key] = ZoneScatter._plain_layout(zone, depth, seed_value, day)
	return _layouts[key]


func _list(zone: String, depth: int, seed_value: int, day: int) -> Array[Dictionary]:
	var on_day: int = day if depth > 0 else 0
	var key: String = "%s|%d|%d|%d" % [zone, depth, seed_value, on_day]
	if not _lists.has(key):
		_lists[key] = ZoneScatter.zone_props(zone, depth, seed_value, on_day, _layout(zone, depth, seed_value, on_day))
	return _lists[key]


func _depths(zone: String) -> Array[int]:
	var out: Array[int] = [0]
	if zone in MOON_ZONES or zone == OlympusDepth.ZONE:
		return out
	for depth: int in range(2, ZoneDepth.max_depth_of(zone) + 1):
		out.append(depth)
	return out


func _days(depth: int) -> Array[int]:
	var out: Array[int] = [0]
	return DAYS if depth > 0 else out


func test_same_on_every_build() -> String:
	for zone: String in ZONES:
		for depth: int in _depths(zone):
			var first: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, 424242, 3)
			ZoneScatter.reset()
			var again: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, 424242, 3)
			if first != again or ZoneScatter.signature(first) != ZoneScatter.signature(again):
				return "%s depth %d built two different lists" % [zone, depth]
		if ZoneScatter.zone_props(zone, 0, 7, 0) != ZoneScatter.zone_props(zone, 0, 7, 9):
			return "%s hub scatter changed with the day" % zone
	if ZoneScatter.signature(_list("phobos", 0, 7, 0)) == ZoneScatter.signature(_list("phobos", 0, 99, 0)):
		return "Two seeds gave the same Phobos hub scatter"
	if ZoneScatter.signature(_list("valles_marineris", 2, 7, 0)) == ZoneScatter.signature(_list("valles_marineris", 2, 99, 0)):
		return "Two seeds gave the same Valles depth 2 scatter"
	# Cell independence on Valles depth 2.
	var data: Dictionary = _layout("valles_marineris", 2, 99, 0)
	var grid: PackedStringArray = data["grid"]
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear("valles_marineris", 2, data, 99, 0)
	var grades: Dictionary[Vector2i, int] = ZoneScatter.area_grades("valles_marineris", 2, grid, data["rooms"])
	var place: int = ZoneScatter.stream_seed(99, "valles_marineris", 2, 0)
	var cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
	var whole: Array[Dictionary] = ZoneScatter.props("valles_marineris", 2, cells, keep, place, grades)
	if whole != _list("valles_marineris", 2, 99, 0):
		return "The generic roll and zone_props disagree for Valles depth 2"
	for i: int in range(0, cells.size(), 5):
		var alone: Array[Dictionary] = ZoneScatter.props("valles_marineris", 2, [cells[i]], keep, place, grades)
		var there: Array[Dictionary] = []
		for prop: Dictionary in whole:
			if prop["cell"] == cells[i]:
				there.append(prop)
		if alone != there:
			return "Cell %s alone disagrees with the whole list" % cells[i]
	return ""


func test_none_at_depth_one() -> String:
	var nothing_kept: Dictionary[Vector2i, bool] = {}
	for zone: String in ZONES:
		for seed_value: int in SEEDS:
			for day: int in DAYS:
				if not ZoneScatter.zone_props(zone, 1, seed_value, day).is_empty():
					return "%s depth 1 has scatter (seed %d, day %d)" % [zone, seed_value, day]
				var cells: Array[Vector2i] = ZoneScatter.moon_cells() if zone in MOON_ZONES else ZoneScatter.floor_cells(_layout(zone, 1, seed_value, day)["grid"])
				if not ZoneScatter.props(zone, 1, cells, nothing_kept, seed_value).is_empty():
					return "The generic roll put scatter on %s depth 1" % zone
	for path: String in DEPTH_ONE_SCENES:
		var script: GDScript = load(path) as GDScript
		if script == null or script.source_code.contains("ZoneScatter"):
			return "%s (depth 1) must not use ZoneScatter" % path
	return ""


func test_present_at_hubs_and_deep_depths() -> String:
	for zone: String in ZONES:
		for depth: int in _depths(zone):
			var total: int = 0
			for seed_value: int in SEEDS:
				for day: int in _days(depth):
					total += _list(zone, depth, seed_value, day).size()
			if total == 0:
				return "%s depth %d never gets scatter" % [zone, depth]
	return ""


func _held_far(zone: String, depth: int, seed_value: int, day: int) -> Array[Vector2i]:
	var held: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneScatter.BEACON_CELL]
	if depth == 0:
		held.append(ZoneDepth.hub_hatch_cell_for(zone, seed_value))
		if zone == VallesDepth.ZONE:
			held.append(VallesDepth.plan_for(seed_value)["sign"])
		elif zone == OlympusDepth.ZONE:
			held.append(OlympusDepth.plan_for(seed_value)["sign"])
			held.append(OlympusDepth.plan_for(seed_value)["skylight"])
			for entry: Array in OlympusDepth.plan_for(seed_value)["blocks"]:
				held.append(entry[0])
		return held
	var data: Dictionary = _layout(zone, depth, seed_value, day)
	for find: Dictionary in data["finds"]:
		held.append(find["cell"])
	if zone == OlympusDepth.ZONE and data.get("skylight") is Vector2i:
		held.append(data["skylight"])
	return held


func test_keep_clear() -> String:
	for zone: String in MOON_ZONES:
		var held_spots: Array[Vector3] = [PhobosHub.ARRIVE_AT]
		if zone == Shuttle.PHOBOS:
			held_spots.append_array(PhobosHub.SPOTS.values())
			held_spots.append(PhobosHub.SPOTS["Hatch"] + PhobosHub.HATCH_ARRIVE_OFFSET)
		else:
			held_spots.append_array(DeimosHub.DEIMOS_SPOTS.values())
			held_spots.append(DeimosHub.DEEP_HATCH_AT)
			held_spots.append(DeimosHub.DEEP_HATCH_AT + DeimosHub.DEEP_HATCH_ARRIVE_OFFSET)
			held_spots.append(Camp.position(Shuttle.DEIMOS))
		for seed_value: int in SEEDS:
			var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, 0, {}, seed_value, 0)
			for prop: Dictionary in _list(zone, 0, seed_value, 0):
				var cell: Vector2i = prop["cell"]
				var offset: Vector2i = prop["offset"]
				var label: String = "%s seed %d cell %s" % [zone, seed_value, cell]
				if cell.x < 0 or cell.x >= ZoneScatter.MOON_GRID_SIZE.x or cell.y < 0 or cell.y >= ZoneScatter.MOON_GRID_SIZE.y:
					return "Moon scatter outside deck grid: " + label
				if keep.has(cell):
					return "Moon scatter on keep-clear cell: " + label
				for spot: Vector3 in held_spots:
					var spot_cell: Vector2i = ZoneScatter.moon_cell_of(spot)
					if absi(spot_cell.x - cell.x) <= 1 and absi(spot_cell.y - cell.y) <= 1:
						return "Moon scatter within a cell of %s: %s" % [spot_cell, label]
				var pos: Vector3 = ZoneScatter.world_position(prop, ZoneScatter.MOON_GRID_SIZE, ZoneScatter.CELL_M)
				if Vector2(pos.x + 14.0, pos.z - 1.0).length() < 8.5:
					return "Moon scatter on landing apron: " + label
				var reach: int = absi(offset.x) + ZoneScatter.half_ticks(prop["kind"], int(prop["scale_parts"]))
				var reach_z: int = absi(offset.y) + ZoneScatter.half_ticks(prop["kind"], int(prop["scale_parts"]))
				if maxi(reach, reach_z) > (ZoneScatter.CELL_TICKS >> 1):
					return "A moon prop leaves its cell: " + label
	for zone: String in FAR_ZONES:
		for depth: int in _depths(zone):
			for seed_value: int in SEEDS:
				for day: int in _days(depth):
					var data: Dictionary = _layout(zone, depth, seed_value, day)
					var grid: PackedStringArray = ZoneDepth.grid_for(depth, seed_value, day, zone) if depth == 0 else data["grid"]
					var held: Array[Vector2i] = _held_far(zone, depth, seed_value, day)
					var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, depth, data, seed_value, day)
					for prop: Dictionary in _list(zone, depth, seed_value, day):
						var cell: Vector2i = prop["cell"]
						var offset: Vector2i = prop["offset"]
						var label: String = "%s depth %d seed %d day %d cell %s" % [zone, depth, seed_value, day, cell]
						if grid[cell.y][cell.x] != ".":
							return "Scatter off the floor: " + label
						if keep.has(cell):
							return "Scatter on a keep-clear cell: " + label
						for fixture: Vector2i in held:
							if absi(fixture.x - cell.x) <= 1 and absi(fixture.y - cell.y) <= 1:
								return "Scatter within a cell of %s: %s" % [fixture, label]
						var reach: int = absi(offset.x) + ZoneScatter.half_ticks(prop["kind"], int(prop["scale_parts"]))
						var reach_z: int = absi(offset.y) + ZoneScatter.half_ticks(prop["kind"], int(prop["scale_parts"]))
						if maxi(reach, reach_z) > (ZoneScatter.CELL_TICKS >> 1):
							return "A prop leaves its cell: " + label
	return ""


func test_budget() -> String:
	var most: int = 0
	for zone: String in ZONES:
		for depth: int in _depths(zone):
			for seed_value: int in SEEDS:
				for day: int in _days(depth):
					var count: int = _list(zone, depth, seed_value, day).size()
					most = maxi(most, count)
					if count > ZoneScatter.BUDGET or count > 300:
						return "%s depth %d seed %d day %d has %d small props" % [zone, depth, seed_value, day, count]
	return "" if most > 0 else "No place had any scatter"


func test_no_collision_and_drawn() -> String:
	for zone: String in ZONES:
		var grid_size: Vector2i = ZoneScatter.MOON_GRID_SIZE if zone in MOON_ZONES else ZoneScatter.GRID_SIZE
		for depth: int in _depths(zone):
			var list: Array[Dictionary] = _list(zone, depth, 424242, 0)
			var root: Node3D = ZoneScatter.build_scatter(null, list, grid_size, ZoneScatter.CELL_M)
			var colliders: int = root.find_children("*", "CollisionObject3D", true, false).size() \
					+ root.find_children("*", "CollisionShape3D", true, false).size()
			var drawn: int = 0
			var wrong: bool = false
			for child: Node in root.get_children():
				var multi := child as MultiMeshInstance3D
				if multi == null:
					wrong = true
				else:
					drawn += multi.multimesh.instance_count
			root.free()
			if colliders > 0:
				return "%s depth %d scatter has collision" % [zone, depth]
			if wrong or drawn != list.size():
				return "%s depth %d drew %d of %d props" % [zone, depth, drawn, list.size()]
	for path: String in SCENES:
		var script: GDScript = load(path) as GDScript
		if script == null or not script.source_code.contains("_add_scatter()"):
			return "%s does not draw the scatter" % path
	return ""


func test_kinds_and_grades_follow_the_data() -> String:
	for zone: String in ZONES:
		var density: Dictionary = ZoneData.density(StringName(zone))
		var problems: Array[String] = DensityData.problems(zone, density, false)
		if not problems.is_empty():
			return problems[0]
		var allowed: Array[StringName] = []
		for entry: Dictionary in DensityData.clutter(density):
			var kind := StringName(str(entry["kind"]))
			if not ZoneScatter.RECIPES.has(kind):
				return "%s clutter kind %s has no recipe" % [zone, kind]
			allowed.append(kind)
		for extra_kind: StringName in ZoneEnvDressing.extra(zone):
			allowed.append(extra_kind)
		for depth: int in _depths(zone):
			for prop: Dictionary in _list(zone, depth, 99, 0):
				if not StringName(prop["kind"]) in allowed:
					return "%s has %s, not in its clutter list" % [zone, prop["kind"]]
	var valles_grades: Dictionary[Vector2i, int] = ZoneScatter.area_grades(VallesDepth.ZONE, 0, VallesDepth.hub_grid())
	if not 4 in valles_grades.values():
		return "Valles hub has no grade 4 wall_foot area"
	return ""


func test_moon_depths_get_none_and_cells_round_trip() -> String:
	for zone: String in MOON_ZONES:
		for depth: int in [2, 3]:
			if not ZoneScatter.zone_props(zone, depth, 7, 0).is_empty():
				return "%s depth %d got the hub's scatter" % [zone, depth]
	for cell: Vector2i in ZoneScatter.moon_cells():
		var at: Vector3 = ZoneScatter.world_position({"at": Vector2(cell.x, cell.y)}, ZoneScatter.MOON_GRID_SIZE, ZoneScatter.CELL_M)
		if ZoneScatter.moon_cell_of(at) != cell:
			return "moon cell %s does not round-trip (%s)" % [cell, at]
	return ""


func test_olympus_breakdown_scatter_is_hub_only() -> String:
	var hub: Array[Dictionary] = ZoneScatter.zone_props(OlympusDepth.ZONE, 0, 424242, 0)
	if not hub.any(func(prop: Dictionary) -> bool: return prop["kind"] == &"breakdown_block"):
		return "Olympus hub lost its breakdown scatter."
	for seed_value: int in SEEDS:
		for day: int in DAYS:
			if not ZoneScatter.zone_props(OlympusDepth.ZONE, 2, seed_value, day).is_empty():
				return "Olympus depth 2 still gets breakdown scatter."
	return ""


func test_protocol_pin() -> String:
	return "" if CoopSession.PROTOCOL == PROTOCOL else "Expected protocol %d, got %d" % [PROTOCOL, CoopSession.PROTOCOL]
