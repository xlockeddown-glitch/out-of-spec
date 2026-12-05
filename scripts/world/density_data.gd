class_name DensityData
extends RefCounted
## Validates density blocks and reads them without changing the source rows.

const GRADE_MIN: int = 1
const GRADE_MAX: int = 5
const GRADE_NAMES: Array[String] = ["Open", "Scattered", "Broken", "Cluttered", "Packed"]
const ZONE_WHERE: Array[String] = ["beside_water", "wall_foot", "junction", "hub"]

const LISTS: Array[String] = ["areas", "lanes", "pockets", "clearings", "clutter"]
const BLOCK_KEYS: Array[String] = ["grade", "hand_placed", "deeper", "areas", "lanes", "pockets", "clearings", "clutter"]
const CIRCLE_KEYS: Array[String] = ["at", "radius_m"]
const STRIP_KEYS: Array[String] = ["points", "half_m"]


static func problems(label: String, block: Variant, surface: bool) -> Array[String]:
	var out: Array[String] = []
	if not block is Dictionary:
		out.append("%s: must be an object" % label)
		return out
	var fields: Dictionary = block
	_check_keys(out, label, fields, BLOCK_KEYS)
	_check_grade(out, label, fields.get("grade"))
	if fields.has("hand_placed") and not fields["hand_placed"] is bool:
		out.append("%s: hand_placed must be a bool" % label)
	if fields.has("deeper"):
		if surface:
			out.append("%s: deeper is zone only" % label)
		if not _whole_between(fields["deeper"], -1, 1):
			out.append("%s: deeper must be −1, 0 or 1" % label)
	for field: String in LISTS:
		if not fields.has(field):
			continue
		if not surface and field in ["lanes", "pockets", "clearings"]:
			out.append("%s: %s is surface only" % [label, field])
			continue
		_check_list(out, label, fields, field, surface)
	return out


static func _check_list(out: Array[String], label: String, block: Dictionary, field: String, surface: bool) -> void:
	if not block[field] is Array:
		out.append("%s: %s must be an array" % [label, field])
		return
	var entries: Array = block[field]
	var seen: Dictionary = {}
	for i: int in entries.size():
		var entry_label: String = "%s: %s entry %d" % [label, field, i]
		if not entries[i] is Dictionary:
			out.append("%s must be an object" % entry_label)
			continue
		var entry: Dictionary = entries[i]
		var name_key: String = "kind" if field == "clutter" else "id"
		var entry_name: Variant = entry.get(name_key)
		if not entry_name is String or (entry_name as String).strip_edges().is_empty():
			out.append("%s %s must be a non-empty string" % [entry_label, name_key])
		elif seen.has(entry_name):
			out.append("%s duplicate %s %s" % [entry_label, name_key, entry_name])
		else:
			seen[entry_name] = true
		_check_entry(out, entry_label, entry, field, surface, block.get("grade"))


static func _check_entry(out: Array[String], label: String, entry: Dictionary, field: String, surface: bool, core: Variant) -> void:
	if field == "clutter":
		_check_keys(out, label, entry, ["kind", "weight"])
		_check_positive(out, label, entry, "weight")
		return
	var keys: Array[String] = ["id"]
	if field != "lanes":
		keys.append("grade")
		_check_grade(out, label, entry.get("grade"))
	if field == "areas" and not surface:
		keys.append("where")
		if not entry.get("where") is String or not ZONE_WHERE.has(entry["where"]):
			out.append("%s: unknown where %s" % [label, entry.get("where")])
	else:
		_check_shape(out, label, keys, entry, field)
	_check_keys(out, label, entry, keys)
	_check_grade_order(out, label, field, entry.get("grade"), core)


static func _check_shape(out: Array[String], label: String, keys: Array[String], entry: Dictionary, field: String) -> void:
	var circle: bool = field in ["pockets", "clearings"]
	var strip: bool = field == "lanes"
	if field == "areas":
		circle = entry.has("at") or entry.has("radius_m")
		strip = entry.has("points") or entry.has("half_m")
		if circle == strip:
			out.append("%s: expected either a circle or a strip" % label)
	if circle:
		keys.append_array(CIRCLE_KEYS)
		if not _point_ok(entry.get("at")):
			out.append("%s: at must be [x, z] with two finite numbers" % label)
		_check_positive(out, label, entry, "radius_m")
	if strip:
		keys.append_array(STRIP_KEYS)
		_check_points(out, label, entry.get("points"))
		_check_positive(out, label, entry, "half_m")


static func _check_points(out: Array[String], label: String, raw: Variant) -> void:
	if not raw is Array:
		out.append("%s: points must be an array" % label)
		return
	var points: Array = raw
	if points.size() < 2:
		out.append("%s: points must have at least 2 waypoints" % label)
	for i: int in points.size():
		if not _point_ok(points[i]):
			out.append("%s: waypoint %d must be [x, z] with two finite numbers" % [label, i])


static func _check_keys(out: Array[String], label: String, entry: Dictionary, keys: Array[String]) -> void:
	for key: Variant in entry:
		if not keys.has(key):
			out.append("%s: unknown key %s" % [label, key])


static func _check_grade_order(out: Array[String], label: String, field: String, value: Variant, core: Variant) -> void:
	if not _is_grade(value) or not _is_grade(core):
		return
	if field == "pockets" and float(value) <= float(core):
		out.append("%s: pocket grade must be above the core grade" % label)
	if field == "clearings" and float(value) >= float(core):
		out.append("%s: clearing grade must be below the core grade" % label)


static func _check_grade(out: Array[String], label: String, value: Variant) -> void:
	if not _is_grade(value):
		out.append("%s: grade must be a whole number from 1 to 5" % label)


static func _check_positive(out: Array[String], label: String, entry: Dictionary, key: String) -> void:
	var value: Variant = entry.get(key)
	if not _number(value) or float(value) <= 0.0:
		out.append("%s: %s must be a number above 0" % [label, key])


static func _is_grade(value: Variant) -> bool:
	return _whole_between(value, GRADE_MIN, GRADE_MAX)


static func _whole_between(value: Variant, low: int, high: int) -> bool:
	if not _number(value):
		return false
	var number: float = float(value)
	return number >= low and number <= high and number == floorf(number)


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _point_ok(raw: Variant) -> bool:
	if not raw is Array:
		return false
	var parts: Array = raw
	return parts.size() == 2 and _number(parts[0]) and _number(parts[1])


static func _point(parts: Array) -> Vector2:
	return Vector2(float(parts[0]), float(parts[1]))


static func grade(block: Dictionary) -> int:
	return int(block.get("grade", 0))


static func areas(block: Dictionary) -> Array[Dictionary]:
	return _entries(block, "areas")


static func lanes(block: Dictionary) -> Array[Dictionary]:
	return _entries(block, "lanes")


static func pockets(block: Dictionary) -> Array[Dictionary]:
	return _entries(block, "pockets")


static func clearings(block: Dictionary) -> Array[Dictionary]:
	return _entries(block, "clearings")


static func clutter(block: Dictionary) -> Array[Dictionary]:
	return _entries(block, "clutter")


static func hand_placed(block: Dictionary) -> bool:
	return bool(block.get("hand_placed", false))


static func deeper(block: Dictionary) -> int:
	return int(block.get("deeper", 0))


## The readers normalise valid blocks into fresh entries and waypoint arrays.
static func _entries(block: Dictionary, field: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Dictionary in block.get(field, []):
		var entry: Dictionary = raw.duplicate()
		if entry.has("at"):
			entry["at"] = _point(entry["at"])
		if entry.has("points"):
			var points: Array[Vector2] = []
			for parts: Array in entry["points"]:
				points.append(_point(parts))
			entry["points"] = points
		if entry.has("grade"):
			entry["grade"] = int(entry["grade"])
		for key: String in ["radius_m", "half_m", "weight"]:
			if entry.has(key):
				entry[key] = float(entry[key])
		out.append(entry)
	return out


## First match in each list wins. Lanes are queried separately. These read the
## validated rows directly, so a point query allocates no entry or waypoint copies.
static func grade_at(block: Dictionary, at: Vector2) -> int:
	for field: String in ["clearings", "pockets", "areas"]:
		for raw: Variant in block.get(field, []):
			var entry: Dictionary = raw
			if _contains(entry, at):
				return int(entry["grade"])
	return grade(block)


static func in_pocket_or_clearing(block: Dictionary, at: Vector2) -> bool:
	for field: String in ["pockets", "clearings"]:
		for entry: Dictionary in block.get(field, []):
			if _contains(entry, at):
				return true
	return false


static func on_lane(block: Dictionary, at: Vector2) -> bool:
	for raw: Variant in block.get("lanes", []):
		var entry: Dictionary = raw
		if _contains(entry, at):
			return true
	return false


static func _contains(entry: Dictionary, at: Vector2) -> bool:
	if entry.has("at"):
		var centre: Array = entry["at"]
		return Vector2(float(centre[0]), float(centre[1])).distance_to(at) <= float(entry["radius_m"])
	if entry.has("points"):
		var points: Array = entry["points"]
		var half: float = float(entry["half_m"])
		for i: int in range(points.size() - 1):
			var a: Array = points[i]
			var b: Array = points[i + 1]
			if BiomeData.segment_gap(at, Vector2(float(a[0]), float(a[1])), Vector2(float(b[0]), float(b[1]))) <= half:
				return true
	return false


static func grade_name(value: int) -> String:
	return GRADE_NAMES[value - GRADE_MIN] if value >= GRADE_MIN and value <= GRADE_MAX else ""


static func total_weight(block: Dictionary) -> float:
	var total: float = 0.0
	for entry: Dictionary in clutter(block):
		total += float(entry["weight"])
	return total
