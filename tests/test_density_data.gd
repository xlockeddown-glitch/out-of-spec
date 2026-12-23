extends RefCounted
## Slice 71 density schema, shipped values, and read-only row integration.

const BIOME_GRADES: Dictionary = {
	&"farm": 3, &"lab_quarter": 2, &"badlands": 4, &"basalt_ridge": 5,
	&"frost_flats": 1, &"landing_field": 2,
}
const ZONE_GRADES: Dictionary = {
	&"lava_tubes": 3, &"flooded_aquifer": 2, &"colony_mine": 5, &"ice_caves": 2,
	&"phobos": 3, &"deimos": 2, &"valles_marineris": 1, &"olympus_caves": 2,
	&"polar_caps": 2, &"asteroid_belt": 0, &"outer_moons": 0, &"own_moon": 0,
	&"hullabaloo": 0,
}


func test_shipped_blocks_and_grades() -> String:
	var issues: Array[String] = BiomeData.problems(BiomeData.raw_rows())
	issues.append_array(ZoneData.problems(ZoneData.rows()))
	if not issues.is_empty():
		return str(issues)
	if BiomeData.ids().size() != BIOME_GRADES.size() or ZoneData.ids().size() != ZONE_GRADES.size():
		return "Unexpected number of biome or zone rows"
	for id: StringName in BIOME_GRADES:
		var block: Dictionary = BiomeData.density(id)
		if block.is_empty() or DensityData.grade(block) != int(BIOME_GRADES[id]):
			return "%s is missing its expected biome grade" % id
	for id: StringName in ZONE_GRADES:
		var expected: int = ZONE_GRADES[id]
		if ZoneData.density_grade(id) != expected or ZoneData.density(id).is_empty() != (expected == 0):
			return "%s has the wrong density block or grade" % id
	if DensityData.deeper(ZoneData.density(&"ice_caves")) != -1 or DensityData.deeper(ZoneData.density(&"colony_mine")) != 1:
		return "Wrong depth direction in a zone"
	return ""


func test_surface_lookup_and_rover_lane() -> String:
	var cases: Array[Array] = [
		[&"badlands", Vector2(63, 8), 2], [&"badlands", Vector2(100, 30), 4],
		[&"basalt_ridge", Vector2(24, -18), 3], [&"basalt_ridge", Vector2(52, -38), 1],
		[&"basalt_ridge", Vector2(63, -30), 5],
		[&"frost_flats", Vector2(12, -110), 4], [&"frost_flats", Vector2(0, -95), 1],
	]
	for item: Array in cases:
		var block: Dictionary = BiomeData.density(item[0])
		if DensityData.grade_at(block, item[1]) != int(item[2]):
			return "Wrong surface grade for %s at %s" % [item[0], item[1]]
	if BiomeData.density_grade_at(BiomeData.centre(&"farm")) != 3:
		return "The farm centre must be grade 3"
	if BiomeData.density_grade_at(Vector2(500, 500)) != 0:
		return "Points outside the map must have grade 0"
	var routed: Array[Array] = [
		[Vector2(24, -18), 3], [Vector2(52, -38), 1], [Vector2(12, -110), 4], [Vector2(18, 112), 4],
	]
	for item: Array in routed:
		if BiomeData.density_grade_at(item[0]) != int(item[1]):
			return "Wrong routed grade at %s" % item[0]
	var edge: float = float(Terrain.HALF_M)
	for side: float in [1.0, -1.0]:
		if BiomeData.density_grade_at(Vector2(edge * side, 0)) <= 0 or BiomeData.density_grade_at(Vector2(0, edge * side)) <= 0:
			return "Points on the map edge must have a grade"
		if BiomeData.density_grade_at(Vector2((edge + 0.1) * side, 0)) != 0 or BiomeData.density_grade_at(Vector2(0, (edge + 0.1) * side)) != 0:
			return "Points just outside the map must have grade 0"
	var basalt: Dictionary = BiomeData.density(&"basalt_ridge")
	if not DensityData.on_lane(basalt, Vector2(35, -23)) or DensityData.on_lane(basalt, Vector2(40, -15)):
		return "The rover lane did not cover its strip"
	return ""


func test_surface_override_precedence() -> String:
	var block: Dictionary = {
		"grade": 3,
		"areas": [{"id": "strip", "points": [[-5, 0], [5, 0]], "half_m": 2, "grade": 2}],
		"pockets": [{"id": "pocket", "at": [0, 0], "radius_m": 3, "grade": 5}],
		"clearings": [{"id": "clearing", "at": [0, 0], "radius_m": 1, "grade": 1}],
	}
	var positions: Array[Vector2] = [Vector2.ZERO, Vector2(2, 0), Vector2(4, 2), Vector2(4, 3)]
	var expected: Array[int] = [1, 5, 2, 3]
	for i: int in positions.size():
		if DensityData.grade_at(block, positions[i]) != expected[i]:
			return "Wrong override grade at %s" % positions[i]
	return ""


func test_bad_blocks_report_the_schema_problem() -> String:
	var circle: Dictionary = {"id": "spot", "at": [0, 0], "radius_m": 1, "grade": 3}
	var strip: Dictionary = {"id": "strip", "points": [[0, 0], [1, 1]], "half_m": 1}
	var cases: Array[Array] = [
		[{"grade": 0}, true, "grade must be a whole number from 1 to 5"],
		[{"grade": 6}, true, "grade must be a whole number from 1 to 5"],
		[{"grade": "3"}, true, "grade must be a whole number from 1 to 5"],
		[{"grade": 2.5}, true, "grade must be a whole number from 1 to 5"],
		[{"grade": 3, "other": true}, true, "unknown key other"],
		[{"grade": 3, "areas": [_with(circle, {"points": [[0, 0], [1, 1]], "half_m": 1})]}, true, "either a circle or a strip"],
		[{"grade": 3, "areas": [_with(strip, {"grade": 2, "points": [[0, 0]]})]}, true, "at least 2 waypoints"],
		[{"grade": 3, "areas": [_with(circle, {"radius_m": 0})]}, true, "radius_m must be a number above 0"],
		[{"grade": 3, "areas": [circle, circle]}, true, "duplicate id spot"],
		[{"grade": 3, "pockets": [circle]}, true, "pocket grade must be above the core grade"],
		[{"grade": 3, "clearings": [circle]}, true, "clearing grade must be below the core grade"],
		[{"grade": 3, "lanes": [strip]}, false, "lanes is surface only"],
		[{"grade": 3, "areas": [{"id": "spot", "grade": 2, "where": "ceiling"}]}, false, "unknown where ceiling"],
		[{"grade": 3, "areas": [_with(circle, {"where": "hub"})]}, true, "unknown key where"],
		[{"grade": 3, "deeper": 2}, false, "deeper must be −1, 0 or 1"],
		[{"grade": 3, "deeper": 1}, true, "deeper is zone only"],
		[{"grade": 3, "clutter": [{"kind": "crate", "weight": 0}]}, true, "weight must be a number above 0"],
		[{"grade": 3, "clutter": [{"kind": "crate", "weight": 2}, {"kind": "crate", "weight": 3}]}, true, "duplicate kind crate"],
		[[1, 2], true, "must be an object"],
		[{"grade": 3, "hand_placed": "yes"}, true, "hand_placed must be a bool"],
		[{"grade": 3, "areas": [{"grade": 2, "at": [0, 0], "radius_m": 1}]}, true, "id must be a non-empty string"],
		[{"grade": 3, "areas": [_with(circle, {"id": ""})]}, true, "id must be a non-empty string"],
		[{"grade": 3, "areas": [_with(circle, {"id": "   "})]}, true, "id must be a non-empty string"],
		[{"grade": 3, "clutter": [{"kind": "", "weight": 1}]}, true, "kind must be a non-empty string"],
		[{"grade": 3, "pockets": [{"id": "p", "where": "hub", "grade": 4}]}, false, "pockets is surface only"],
		[{"grade": 3, "clearings": [{"id": "c", "where": "hub", "grade": 1}]}, false, "clearings is surface only"],
		[{"grade": 3, "lanes": [_with(strip, {"half_m": 0})]}, true, "half_m must be a number above 0"],
		[{"grade": 3, "areas": [_with(circle, {"at": [NAN, 0]})]}, true, "at must be [x, z]"],
		[{"grade": 3, "areas": [_with(circle, {"at": [0, INF]})]}, true, "at must be [x, z]"],
		[{"grade": 3, "areas": [_with(circle, {"radius_m": INF})]}, true, "radius_m must be a number above 0"],
		[{"grade": 3, "lanes": [_with(strip, {"points": [[0, 0], [NAN, 1]]})]}, true, "waypoint 1 must be [x, z]"],
	]
	for item: Array in cases:
		var issues: Array[String] = DensityData.problems("trial density", item[0], item[1])
		if issues.size() != 1 or not issues[0].begins_with("trial density:") or not (str(item[2]) in issues[0]):
			return "Expected '%s' for %s, got %s" % [item[2], item[0], issues]
	return ""


func _with(entry: Dictionary, fields: Dictionary) -> Dictionary:
	var copy: Dictionary = entry.duplicate()
	copy.merge(fields, true)
	return copy


func test_biome_validation_rejects_points_outside_reach() -> String:
	var table: Array = BiomeData.raw_rows().duplicate(true)
	for row: Dictionary in table:
		if row["id"] == "farm":
			row["density"] = {
				"grade": 3,
				"areas": [
					{"id": "circle", "at": [90, 0], "radius_m": 1, "grade": 2},
					{"id": "strip", "points": [[0, 0], [90, 0]], "half_m": 1, "grade": 2},
				],
				"lanes": [{"id": "lane", "points": [[0, 0], [90, 0]], "half_m": 1}],
				"pockets": [{"id": "pocket", "at": [91, 0], "radius_m": 1, "grade": 4}],
				"clearings": [{"id": "clearing", "at": [92, 0], "radius_m": 1, "grade": 1}],
			}
	var issues: Array[String] = BiomeData.problems(table)
	if issues.size() != 5:
		return "Expected five reach problems, got %s" % [issues]
	for issue: String in issues:
		if not issue.begins_with("farm density:") or not "outside the biome's reach" in issue:
			return "Unexpected reach problem: %s" % issue
	return ""


func test_readers_normalise_and_default() -> String:
	var empty: Dictionary = {}
	if DensityData.grade(empty) != 0 or DensityData.grade_at(empty, Vector2.ZERO) != 0:
		return "Empty blocks must use grade 0"
	if DensityData.hand_placed(empty) or DensityData.deeper(empty) != 0 or DensityData.on_lane(empty, Vector2.ZERO):
		return "Empty blocks have default placement and depth with no lane"
	for entries: Array[Dictionary] in [DensityData.areas(empty), DensityData.lanes(empty), DensityData.pockets(empty), DensityData.clearings(empty), DensityData.clutter(empty)]:
		if not entries.is_empty():
			return "Empty blocks must have empty lists"
	var basalt: Dictionary = BiomeData.density(&"basalt_ridge")
	var lane: Dictionary = DensityData.lanes(basalt)[0]
	var points: Array = lane["points"]
	if not points.is_typed() or points.get_typed_builtin() != TYPE_VECTOR2 or points[0] != Vector2(35, -23):
		return "Lane waypoints must be a typed Vector2 array"
	var area: Dictionary = DensityData.areas(basalt)[0]
	if area["at"] != Vector2(24, -18) or not area["radius_m"] is float or not area["grade"] is int or not lane["half_m"] is float:
		return "Expected normalised surface geometry and grade"
	var farm: Dictionary = BiomeData.density(&"farm")
	if not DensityData.hand_placed(farm) or not DensityData.clutter(farm)[0]["weight"] is float or DensityData.total_weight(farm) != 8.0 or DensityData.total_weight(empty) != 0.0:
		return "Unexpected hand-placement flag or clutter weights"
	var names: Array[String] = ["Open", "Scattered", "Broken", "Cluttered", "Packed"]
	for value: int in range(1, 6):
		if DensityData.grade_name(value) != names[value - 1]:
			return "Wrong name for grade %d" % value
	if DensityData.grade_name(0) != "" or DensityData.grade_name(6) != "":
		return "Out-of-range grades must have no name"
	return ""


func _read_block(block: Dictionary) -> Array:
	return [
		DensityData.grade(block), DensityData.areas(block), DensityData.lanes(block),
		DensityData.pockets(block), DensityData.clearings(block), DensityData.clutter(block),
		DensityData.hand_placed(block), DensityData.deeper(block), DensityData.total_weight(block),
	]


func test_reading_is_repeatable_and_preserves_frozen_rows() -> String:
	var tables: Array = [BiomeData.rows(), ZoneData.rows()]
	for table: Array in tables:
		var before: Array = table.duplicate(true)
		for row: Dictionary in table:
			if not row.has("density"):
				continue
			var block: Dictionary = row["density"]
			if not block.is_read_only() or _read_block(block) != _read_block(block):
				return "Read-only density block changed between calls"
			var raw_clutter: Array = block["clutter"]
			if not raw_clutter.is_read_only() or not (raw_clutter[0] as Dictionary).is_read_only():
				return "Nested density data must also be frozen"
			var scaled: Dictionary = DensityData.clutter(block)[0]
			scaled["weight"] = 100.0
			var strips: Array[Dictionary] = DensityData.lanes(block)
			if not strips.is_empty():
				var points: Array[Vector2] = strips[0]["points"]
				points[0] = Vector2.ZERO
				if DensityData.lanes(block)[0]["points"][0] == Vector2.ZERO:
					return "Mutating normalised points changed the shipped lane"
		if table != before:
			return "Reading or editing normalised copies changed shipped rows"
	return ""
