extends RefCounted
## ZoneScatter (slice 93): small clutter with no collision in the zone hubs and the depths
## from 2 down of the Lava Tubes, the Flooded Aquifer, the Colony Mine and the Ice Caves.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const SEEDS: Array[int] = [7, 99, 424242]
const DAYS: Array[int] = [0, 5]
const ZONES: Array[String] = ["lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves"]
const DEEPEST: int = 6
const PROTOCOL: int = ProtocolPin.EXPECTED
const SCENES: Array[String] = [
	"res://scripts/basalt_tunnels.gd", "res://scripts/world/flooded_aquifer.gd",
	"res://scripts/world/colony_mine.gd", "res://scripts/world/ice_caves.gd",
]

var _lists: Dictionary = {}
var _layouts: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		ZoneScatter.reset()


## The plain layout of a depth ({} at the hub, or where the zone has no such depth).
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


## The hub and every depth from 2 down that the zone has.
func _depths(zone: String) -> Array[int]:
	var out: Array[int] = [0]
	for depth: int in range(2, mini(DEEPEST, ZoneDepth.max_depth_of(zone)) + 1):
		out.append(depth)
	return out


## The days a place is checked on: a hub is the same every day.
func _days(depth: int) -> Array[int]:
	var out: Array[int] = [0]
	return DAYS if depth > 0 else out


func _grid(zone: String, depth: int, seed_value: int, day: int) -> PackedStringArray:
	if depth <= 0:
		return ZoneDepth.grid_for(0, seed_value, 0, zone)
	return _layout(zone, depth, seed_value, day)["grid"]


func test_same_on_every_build() -> String:
	for zone: String in ZONES:
		for depth: int in [0, 2]:
			var first: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, 424242, 3)
			ZoneScatter.reset()
			var again: Array[Dictionary] = ZoneScatter.zone_props(zone, depth, 424242, 3)
			if first != again or ZoneScatter.signature(first) != ZoneScatter.signature(again):
				return "%s depth %d built two different lists" % [zone, depth]
	if ZoneScatter.zone_props("lava_tubes", 0, 7, 0) != ZoneScatter.zone_props("lava_tubes", 0, 7, 9):
		return "The hub's scatter changed with the day"
	if ZoneScatter.signature(_list("lava_tubes", 2, 7, 0)) == ZoneScatter.signature(_list("lava_tubes", 2, 99, 0)):
		return "Two seeds gave the same Lava depth 2 scatter"
	# Each cell rolls on its own: one cell asked alone gives what the whole list has there.
	var mine: String = "colony_mine"
	var data: Dictionary = _layout(mine, 4, 99, 0)
	var grid: PackedStringArray = data["grid"]
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(mine, 4, data, 99, 0)
	var grades: Dictionary[Vector2i, int] = ZoneScatter.area_grades(mine, 4, grid, data["rooms"])
	var place: int = ZoneScatter.stream_seed(99, mine, 4, 0)
	var cells: Array[Vector2i] = ZoneScatter.floor_cells(grid)
	var whole: Array[Dictionary] = ZoneScatter.props(mine, 4, cells, keep, place, grades)
	if whole != _list(mine, 4, 99, 0):
		return "The generic roll and zone_props disagree"
	for i: int in range(0, cells.size(), 3):
		var one: Array[Vector2i] = [cells[i]]
		var alone: Array[Dictionary] = ZoneScatter.props(mine, 4, one, keep, place, grades)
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
				var data: Dictionary = _layout(zone, 1, seed_value, day)
				if not ZoneScatter.zone_props(zone, 1, seed_value, day, data).is_empty():
					return "%s depth 1 has scatter from its own layout" % zone
				var cells: Array[Vector2i] = ZoneScatter.floor_cells(data["grid"])
				if not ZoneScatter.props(zone, 1, cells, nothing_kept, seed_value).is_empty():
					return "The generic roll put scatter on %s depth 1" % zone
	return ""


func test_present_at_hubs_and_deep_depths() -> String:
	for zone: String in ZONES:
		for depth: int in range(0, DEEPEST + 1):
			if depth == 1:
				continue
			if depth > 0 and _layout(zone, depth, SEEDS[0], 0).is_empty():
				if depth <= ZoneDepth.max_depth_of(zone):
					return "%s has no layout at depth %d" % [zone, depth]
				continue
			var total: int = 0
			for seed_value: int in SEEDS:
				for day: int in _days(depth):
					total += _list(zone, depth, seed_value, day).size()
			if total == 0:
				return "%s depth %d never gets scatter" % [zone, depth]
	return ""


## The fixtures a prop must keep a cell away from, listed here without ZoneScatter's help.
func _held(zone: String, depth: int, seed_value: int, day: int) -> Array[Vector2i]:
	var held: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, Vector2i(10, 19)]
	if depth == 0:
		held.append(Vector2i(8, 16))
		held.append(ZoneDepth.HUB_LIFT_CELL)
		if Camp.CELLS.has(zone):
			held.append(Camp.CELLS[zone])
		var fixed: Array = []
		if zone == ZoneDepth.ZONE:
			fixed = [LavaHub.RACK_CELL, LavaHub.BOARD_CELL, Vector2i(3, 2)]
			fixed.append_array(LavaHub.SPOTS.values())
		elif zone == AquiferDepth.ZONE:
			fixed = [AquiferDepth.CRATE_CELL, AquiferDepth.SIGN_CELL, AquiferDepth.HATCH_CELL]
		elif zone == MineDepth.ZONE:
			fixed = [MineDepth.CRATE_CELL, MineDepth.SIGN_CELL, MineDepth.WINCH_CELL, MineDepth.HATCH_CELL]
		else:
			fixed = [IceDepth.CRATE_CELL, IceDepth.SIGN_CELL, IceDepth.POD_CELL, IceDepth.HATCH_CELL]
		for cell: Vector2i in fixed:
			held.append(cell)
		return held
	var data: Dictionary = _layout(zone, depth, seed_value, day)
	for find: Dictionary in data["finds"]:
		held.append(find["cell"])
	if depth < ZoneDepth.max_depth_of(zone):
		held.append(ZoneDepth.HATCH_CELL)
	if depth % ZoneDepth.LIFT_EVERY == 0:
		held.append(ZoneDepth.LIFT_CELL)
	for key: String in ["rockfalls", "seals"]:
		for entry: Dictionary in data.get(key, []):
			held.append(entry["cell"])
	for pool: Dictionary in data.get("pools", []):
		var rect: Rect2i = pool["rect"]
		for y: int in range(rect.position.y, rect.end.y):
			for x: int in range(rect.position.x, rect.end.x):
				held.append(Vector2i(x, y))
	for vent: Dictionary in ZoneHazards.vents_for(seed_value, zone, depth, day):
		held.append(vent["cell"])
	var fall: Dictionary = data.get("fall", {})
	if fall.has("beside"):
		held.append(fall["beside"])
	return held


func test_keep_clear() -> String:
	for zone: String in ZONES:
		for depth: int in _depths(zone):
			for seed_value: int in SEEDS:
				for day: int in _days(depth):
					var grid: PackedStringArray = _grid(zone, depth, seed_value, day)
					var held: Array[Vector2i] = _held(zone, depth, seed_value, day)
					var keep: Dictionary[Vector2i, bool] = ZoneScatter.zone_keep_clear(zone, depth, _layout(zone, depth, seed_value, day), seed_value, day)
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
	# Today's drained pools do not move the Aquifer's scatter.
	var drained: Array[String] = AquiferDepth.storage_ids(AquiferDepth.POOL_IDS)
	for depth: int in range(2, DEEPEST + 1):
		for seed_value: int in SEEDS:
			var dry: Dictionary = AquiferDepth.layout(seed_value, depth, 0, drained)
			if ZoneScatter.zone_props(AquiferDepth.ZONE, depth, seed_value, 0, dry) != _list(AquiferDepth.ZONE, depth, seed_value, 0):
				return "Draining the pools moved the Aquifer's scatter at depth %d" % depth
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
		for depth: int in [0, mini(DEEPEST, ZoneDepth.max_depth_of(zone))]:
			var list: Array[Dictionary] = _list(zone, depth, 424242, 0)
			var root: Node3D = ZoneScatter.build_scatter(null, list)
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
		for depth: int in [0, 2]:
			for prop: Dictionary in _list(zone, depth, 99, 0):
				if not StringName(prop["kind"]) in allowed:
					return "%s has %s, not in its clutter list" % [zone, prop["kind"]]
	if ZoneScatter.chance_for("colony_mine", 6, 5) <= ZoneScatter.chance_for("colony_mine", 2, 5):
		return "The Mine does not fill up with depth"
	if ZoneScatter.chance_for("ice_caves", 2, 2) >= ZoneScatter.chance_for("ice_caves", 0, 2):
		return "The Ice Caves do not open out with depth"
	if ZoneScatter.chance_for("lava_tubes", 6, 3) != ZoneScatter.chance_for("lava_tubes", 2, 3):
		return "The Lava Tubes changed with depth"
	if ZoneScatter.chance_for("colony_mine", 0, 5) <= ZoneScatter.chance_for("ice_caves", 0, 2):
		return "Packed is no fuller than scattered"
	var banks: Dictionary[Vector2i, int] = ZoneScatter.area_grades(AquiferDepth.ZONE, 0, AquiferDepth.hub_grid())
	if not 4 in banks.values():
		return "The Aquifer hub has no banks beside its water"
	return ""


func test_only_these_zones_and_generic_roll() -> String:
	for zone: String in ["asteroid_belt", "outer_moons"]:
		if not ZoneScatter.zone_props(zone, 0, 7, 0).is_empty():
			return "zone_props put scatter in %s (not wired)" % zone
	# The generic roll works on any cells: a small square of open deck for a moon.
	var cells: Array[Vector2i] = []
	for y: int in 10:
		for x: int in 10:
			cells.append(Vector2i(x - 5, y - 5))
	var middle: Array[Vector2i] = [Vector2i.ZERO]
	var keep: Dictionary[Vector2i, bool] = ZoneScatter.with_margin(middle)
	var list: Array[Dictionary] = ZoneScatter.props("phobos", 0, cells, keep, 12345)
	if list.is_empty():
		return "The generic roll gave nothing on an open deck"
	for prop: Dictionary in list:
		if keep.has(prop["cell"]):
			return "The generic roll ignored keep_clear"
		if not StringName(prop["kind"]) in [&"service_crate", &"cable", &"regolith_pile"] and not ZoneEnvDressing.extra("phobos").has(StringName(prop["kind"])):
			return "The generic roll used %s for Phobos" % prop["kind"]
	return ""


func test_protocol_unchanged() -> String:
	return "" if CoopSession.PROTOCOL == PROTOCOL else "PROTOCOL moved to %d; scatter must not change it" % CoopSession.PROTOCOL
