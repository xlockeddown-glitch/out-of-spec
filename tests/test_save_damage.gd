extends RefCounted
## A damaged save is refused whole, or repaired into a value of the right type that loads again.
## One good save is built once. Each damage is a deep copy of that save with one name changed.
## The live GameClock is put back when the test ends.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Runner: GDScript = preload("res://tests/run_tests.gd")
const SEED: int = 424242
## Bad numbers that load and stay bad. Each line is a saved name and a damage kind.
## The list may only shrink: a new one fails, and a listed one that is repaired fails too.
const LOOSE_CAP: int = 200
const KNOWN_LOOSE: Array[String] = [
	"_best_band below_zero", "_best_band far_day",
	"_best_band huge", "_best_band negative",
	"_board_band below_zero", "_board_band far_day",
	"_board_band huge", "_board_band negative",
	"_board_day below_zero", "_board_day far_day",
	"_board_day huge", "_board_day negative",
	"_cal_index_at_last_audit below_zero", "_cal_index_at_last_audit far_day",
	"_cal_index_at_last_audit huge", "_cal_index_at_last_audit negative",
	"_drop_pod_departure_at below_zero", "_drop_pod_departure_at far_day",
	"_drop_pod_departure_at huge", "_drop_pod_departure_at negative",
	"_next_certificate_number below_zero", "_next_certificate_number far_day",
	"_next_certificate_number huge", "_next_certificate_number negative",
	"_next_job_number below_zero", "_next_job_number far_day",
	"_next_job_number huge", "_next_job_number negative",
	"_storm_dawn_day below_zero", "_storm_dawn_day far_day",
	"_storm_dawn_day huge", "_storm_dawn_day negative",
	"_storm_forecast_day below_zero", "_storm_forecast_day far_day",
	"_storm_forecast_day huge", "_storm_forecast_day negative",
	"active_jobs below_zero", "active_jobs far_day",
	"active_jobs huge", "active_jobs inf",
	"active_jobs negative", "animal_weighed_day far_day",
	"animal_weighed_day huge", "audit_held_day below_zero",
	"audit_held_day far_day", "audit_held_day huge",
	"audit_held_day negative", "audit_log below_zero",
	"audit_log far_day", "audit_log huge",
	"audit_log inf", "audit_log negative",
	"belt_spider_day far_day", "belt_weigh_day far_day",
	"cal_log below_zero", "cal_log far_day",
	"cal_log huge", "cal_log inf",
	"cal_log negative", "certificate_log below_zero",
	"certificate_log far_day", "certificate_log huge",
	"certificate_log inf", "certificate_log negative",
	"claim_state far_day", "claim_state huge",
	"clean_audit_streak below_zero", "clean_audit_streak far_day",
	"clean_audit_streak huge", "clean_audit_streak negative",
	"contract_run below_zero", "contract_run far_day",
	"contract_run huge", "contract_run negative",
	"credibility below_zero", "credibility far_day",
	"credibility huge", "credibility negative",
	"credits below_zero", "credits far_day",
	"credits huge", "credits negative",
	"crystal_ore below_zero", "crystal_ore far_day",
	"crystal_ore huge", "crystal_ore negative",
	"downstream_state far_day", "downstream_state huge",
	"echo_total far_day", "elevator_state far_day depth 2",
	"enclosures far_day", "enclosures huge",
	"exposure_calm_mornings far_day", "exposure_calm_mornings huge",
	"exposure_tier far_day", "exposure_tier huge",
	"exuvia_until_day below_zero", "exuvia_until_day far_day",
	"exuvia_until_day huge", "exuvia_until_day negative",
	"fish_next_id far_day", "fish_tired far_day",
	"gem_state far_day", "gnat_total far_day",
	"lab_areas below_zero", "lab_areas far_day",
	"lab_areas huge", "lab_areas inf",
	"lab_areas negative", "lab_areas_paid below_zero",
	"lab_areas_paid far_day", "lab_areas_paid huge",
	"lab_areas_paid inf", "lab_areas_paid negative",
	"lab_size below_zero", "lab_size far_day",
	"lab_size huge", "lab_size negative",
	"lab_xp far_day", "last_interlock_override_day far_day",
	"last_interlock_override_day huge", "last_molts below_zero",
	"last_molts far_day", "last_molts huge",
	"last_molts negative", "letters below_zero",
	"letters far_day", "letters huge",
	"letters negative", "mined_fissures below_zero",
	"mined_fissures far_day", "mined_fissures huge",
	"mined_fissures inf", "mined_fissures negative",
	"next_player_number far_day", "next_player_number huge",
	"optical_silk_spools far_day", "optical_silk_spools huge",
	"owned_standards below_zero", "owned_standards far_day",
	"owned_standards huge", "owned_standards inf",
	"owned_standards negative", "pairing_state far_day",
	"pairing_state huge", "phone_count below_zero",
	"phone_count far_day", "phone_count huge",
	"phone_count negative", "planting_offset_steps below_zero",
	"planting_offset_steps far_day", "planting_offset_steps huge",
	"planting_offset_steps negative", "plantings far_day",
	"plantings huge", "player_skill_xp below_zero",
	"player_skill_xp far_day", "player_skill_xp huge",
	"player_skill_xp negative", "pucker_state far_day",
	"quest_points far_day", "quest_points huge",
	"quest_state far_day", "quest_state huge",
	"river_secret below_zero depth 1", "river_secret below_zero depth 2",
	"river_secret far_day depth 1", "river_secret far_day depth 2",
	"river_secret huge depth 1", "river_secret huge depth 2",
	"river_secret negative depth 1", "river_secret negative depth 2",
	"river_state below_zero depth 1", "river_state far_day depth 1",
	"river_state far_day depth 2", "river_state huge depth 1",
	"river_state huge depth 2", "river_state negative depth 1",
	"rover_epoch far_day", "rover_epoch huge",
	"slab_total far_day", "slotted_spool_fade_pct below_zero",
	"slotted_spool_fade_pct far_day", "slotted_spool_fade_pct huge",
	"slotted_spool_fade_pct negative", "spider_care far_day depth 1",
	"spider_care far_day depth 2", "stone far_day",
	"substrate_stock far_day", "substrate_stock huge",
	"suits_mended far_day", "survey_state far_day",
	"survey_state huge", "survey_total far_day",
	"trade_day far_day", "vent_spider_lost_day far_day",
	"wheel_meters far_day", "wheel_meters huge",
	"xp_certificates_given far_day", "xp_certificates_given huge",
]
## A crash is named here and is not fixed in the loader. One plain line each.
const KNOWN_CRASH: Array[String] = []
const NUMBER_KINDS: Array[String] = ["negative", "nan", "inf", "huge", "far_day", "below_zero"]


func test_a_damaged_save_is_refused_or_repaired() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var errors: Runner.ScriptErrorLog = Runner.ScriptErrorLog.new()
	OS.add_logger(errors)
	var result: String = _check(errors)
	OS.remove_logger(errors)
	GameClock.elapsed_days = elapsed
	return result


func _make_state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.credits = 100000
	gs.crystal_ore = 50
	gs.tier1_unlocked = true
	gs.reset_credibility()
	gs.credibility = 60
	return gs


## Plays mornings so the save holds logs, crops and counts, not only defaults.
func _play(gs: GameStateScript, from_day: int, days: int) -> void:
	for day: int in range(from_day, from_day + days):
		GameClock.elapsed_days = float(day)
		gs._on_time_advanced(1.0)
		gs._on_day_started(GameClock.get_day_index())
		gs._on_day_started_regrow()
		gs._tick_molt(0.001)
		gs.calibrate(gs.unit_ids()[day % gs.unit_ids().size()])
		gs.add_tire_usage(1000.0 / 3.0)
		var cell: Vector3i = Vector3i(day % 12 - 6, 0, 0 if day < 12 else 1)
		if gs.till(cell):
			gs.plant_crop(cell)
		if not gs.job_board.is_empty():
			gs.accept_job(0)


func _worn() -> GameStateScript:
	var gs: GameStateScript = _make_state()
	Fishing._set_landed(gs, "player_1", "west_river_lake", GameClock.get_day_index(), 6)
	gs.buy_standard("reference_gauge")
	gs.park_rover("rover_1", Transform3D(Basis(Vector3.UP, 0.1 + 0.2), Vector3(1.1, 2.2, 3.3)))
	gs.wheel_meters = 12.0
	gs.gem_state = {"player_1": {"missed": 2, "stones": [
		{"gem": "ruby", "carat_tenths": 24, "clarity": 500, "place": "mine_crawl", "day": 0},
	]}}
	gs.mined_fissures[&"FissureA"] = 2
	gs.dig(Vector3i(20, 0, 20))
	gs.hit_boulder(&"RockA")
	gs._spool_species.append(&"curlyhair")
	gs._spool_damaged.append(true)
	gs.slotted_spool_damaged = true
	gs.optical_silk_spools = 1
	gs.substrate_stock = {"frontier_moss": 2}
	gs.tank_substrates = {"main": "rust_sand"}
	NpcMoods.bond(gs, "bram", "player_1", true).merge({"waved": 0, "joked": 1, "heard": {"horn": 0}, "groan": 1})
	NpcMoods.bond(gs, "bram", "player_1", true)["shown"] = {"tarantulas:curlyhair": 0}
	_play(gs, 1, 6)
	return gs


func _copy(value: Variant) -> Variant:
	if value is Array or value is Dictionary:
		return value.duplicate(true)
	if _sequence(value):
		return value.duplicate()
	return value


func _sequence(value: Variant) -> bool:
	return value is PackedByteArray or value is PackedInt32Array or value is PackedInt64Array \
			or value is PackedFloat32Array or value is PackedFloat64Array or value is PackedStringArray \
			or value is PackedVector2Array or value is PackedVector3Array or value is PackedColorArray


func _label(field: String, kind: String) -> String:
	return "%s %s" % [field, kind]


func _index(lines: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	for line: String in lines:
		var label: String = line.split(":", true, 1)[0].strip_edges()
		out[label] = line
	return out


## First number at this depth. Keys are visited in text order, array slots from the front.
func _seek(node: Variant, depth: int, path: Array) -> Variant:
	if depth == 0:
		if node is int or node is float:
			return path.duplicate()
		return null
	if node is Dictionary:
		var keys: Array = node.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		for key: Variant in keys:
			var found: Variant = _seek(node[key], depth - 1, path + [key])
			if found != null:
				return found
		return null
	var count: int = _length(node)
	if count < 0:
		return null
	for index: int in count:
		var found: Variant = _seek(node[index], depth - 1, path + [index])
		if found != null:
			return found
	return null


func _length(node: Variant) -> int:
	if node is Array or _sequence(node):
		return node.size()
	return -1


## The value itself when it is a number, then one number one step in and one number two steps in.
func _number_paths(value: Variant) -> Array:
	var paths: Array = []
	if value is int or value is float:
		paths.append([])
	if value is Dictionary or _length(value) >= 0:
		var first: Variant = _seek(value, 1, [])
		if first != null:
			paths.append(first)
		var second: Variant = _seek(value, 2, [])
		if second != null:
			paths.append(second)
	return paths


func _dict_path(value: Variant) -> Variant:
	if value is Dictionary:
		return []
	if value is Array:
		for index: int in value.size():
			if value[index] is Dictionary:
				return [index]
	return null


func _wrong_kinds(value: Variant) -> Array[String]:
	var kinds: Array[String] = []
	if value != null:
		kinds.append("null")
	if not value is String:
		kinds.append("string")
	if not (value is int or value is float):
		kinds.append("number")
	if not value is Array:
		kinds.append("array")
	if not value is Dictionary:
		kinds.append("dictionary")
	return kinds


func _damages(value: Variant) -> Array:
	var out: Array = [{"kind": "missing"}]
	for kind: String in _wrong_kinds(value):
		out.append({"kind": kind})
	var paths: Array = _number_paths(value)
	for path: Array in paths:
		for kind: String in NUMBER_KINDS:
			var name: String = "%s depth %d" % [kind, path.size()] if paths.size() > 1 else kind
			out.append({"kind": kind, "path": path, "numeric": true, "name": name})
	var dict_path: Variant = _dict_path(value)
	if dict_path != null:
		var target: Variant = value if (dict_path as Array).is_empty() else value[dict_path[0]]
		if target is Dictionary and not (target as Dictionary).is_empty():
			out.append({"kind": "inner_missing", "path": dict_path})
		out.append({"kind": "inner_unknown", "path": dict_path})
	return out


func _bad_number(original: Variant, kind: String) -> Variant:
	var whole: bool = original is int
	if kind == "nan":
		return NAN
	if kind == "inf":
		return INF
	if kind == "negative":
		var negative: int = -8 if original == -7 or original == -7.0 else -7
		return negative if whole else float(negative)
	if kind == "below_zero":
		var below: int = -2 if original == -1 or original == -1.0 else -1
		return below if whole else float(below)
	if kind == "far_day":
		var day: int = 100001 if original == 100000 or original == 100000.0 else 100000
		return day if whole else float(day)
	if whole:
		return 1000000000000001 if original == 1000000000000000 else 1000000000000000
	return 1.0e21 if original == 1.0e20 else 1.0e20


func _at(node: Variant, path: Array) -> Dictionary:
	var cursor: Variant = node
	for key: Variant in path:
		if cursor is Dictionary and (cursor as Dictionary).has(key):
			cursor = cursor[key]
		elif _length(cursor) >= 0 and key is int and key >= 0 and key < _length(cursor):
			cursor = cursor[key]
		else:
			return {"ok": false}
	return {"ok": true, "value": cursor}


func _write_at(holder: Variant, path: Array, next: Variant) -> void:
	var cursor: Variant = holder
	for step: int in path.size() - 1:
		cursor = cursor[path[step]]
	cursor[path[path.size() - 1]] = next


## A typed dictionary will not hold a key or a number of the wrong type. A plain copy will.
func _plain_value(value: Variant) -> Variant:
	if value is Dictionary:
		var copied: Dictionary = {}
		for key: Variant in value.keys():
			copied[key] = _plain_value(value[key])
		return copied
	if value is Array or _sequence(value):
		var items: Array = []
		for index: int in value.size():
			items.append(_plain_value(value[index]))
		return items
	return value


func _key_type(target: Dictionary) -> int:
	var kind: int = target.get_typed_key_builtin()
	if kind == TYPE_NIL and not target.is_empty():
		return typeof(target.keys()[0])
	return kind


func _fresh_key(target: Dictionary, kind: int) -> Variant:
	if kind == TYPE_VECTOR2I:
		var cell: Vector2i = Vector2i(999999, 999999)
		while target.has(cell):
			cell.x += 1
		return cell
	if kind == TYPE_VECTOR3I:
		var cube: Vector3i = Vector3i(999999, 999999, 999999)
		while target.has(cube):
			cube.x += 1
		return cube
	if kind == TYPE_VECTOR2:
		return Vector2(999999, 999999)
	if kind == TYPE_VECTOR3:
		return Vector3(999999, 999999, 999999)
	if kind == TYPE_INT:
		var number: int = 999999
		while target.has(number):
			number += 1
		return number
	if kind == TYPE_FLOAT:
		return 999999.0
	if kind == TYPE_STRING_NAME:
		var named: StringName = &"unknown_damage"
		if target.has(named):
			named = &"unknown_damage_2"
		return named
	var text: String = "unknown_damage"
	if target.has(text):
		text = "unknown_damage_2"
	return text


func _fresh_value(target: Dictionary) -> Variant:
	if not target.is_empty():
		return _copy(target.values()[0])
	var kind: int = target.get_typed_value_builtin()
	if kind == TYPE_BOOL:
		return false
	if kind == TYPE_FLOAT:
		return 1.0
	if kind == TYPE_STRING:
		return "bad"
	if kind == TYPE_STRING_NAME:
		return &"bad"
	if kind == TYPE_VECTOR2I:
		return Vector2i(1, 2)
	if kind == TYPE_VECTOR3I:
		return Vector3i(1, 2, 3)
	if kind == TYPE_VECTOR2:
		return Vector2(1, 2)
	if kind == TYPE_VECTOR3:
		return Vector3(1, 2, 3)
	if kind == TYPE_ARRAY:
		return []
	if kind == TYPE_DICTIONARY:
		return {}
	return 1


func _apply(data: Dictionary, field: String, damage: Dictionary) -> void:
	var kind: String = damage["kind"]
	if kind == "missing":
		data.erase(field)
		return
	if kind == "null":
		data[field] = null
		return
	if kind == "string":
		data[field] = "bad"
		return
	if kind == "number":
		data[field] = 1
		return
	if kind == "array":
		data[field] = []
		return
	if kind == "dictionary":
		data[field] = {}
		return
	var path: Array = damage.get("path", [])
	if kind == "inner_missing" or kind == "inner_unknown":
		var target: Dictionary = data[field] if path.is_empty() else data[field][path[0]]
		if kind == "inner_unknown":
			var key_kind: int = _key_type(target)
			var known_key: bool = key_kind in [TYPE_NIL, TYPE_STRING, TYPE_STRING_NAME, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I]
			if not known_key:
				data[field] = _plain_value(data[field])
				target = data[field] if path.is_empty() else data[field][path[0]]
				key_kind = TYPE_STRING
			target[_fresh_key(target, key_kind)] = _fresh_value(target)
		else:
			var keys: Array = target.keys()
			keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			target.erase(keys[0])
		return
	var spot: Dictionary = _at(data[field], path)
	var next: Variant = _bad_number(spot["value"], kind)
	if not path.is_empty():
		var parent: Variant = _at(data[field], path.slice(0, -1))["value"]
		if _sequence(parent) or (next is float and spot["value"] is int):
			data[field] = _plain_value(data[field])
	if path.is_empty():
		data[field] = next
	else:
		_write_at(data[field], path, next)


func _is_bad(number: Variant, kind: String) -> bool:
	if number is float and not is_finite(number):
		return true
	if kind == "nan" or kind == "inf":
		return number is int and absf(float(number)) >= 1000000000000.0
	if not (number is int or (number is float and is_finite(number))):
		return false
	var value: float = float(number)
	if kind == "negative" or kind == "below_zero":
		return value < 0.0
	if kind == "huge":
		return absf(value) >= 1000000000000.0
	if kind == "far_day":
		return value >= 100000.0
	return false


func _stays(loaded: Variant, original: Variant, path: Array, kind: String) -> bool:
	var got: Dictionary = _at(loaded, path)
	var was: Dictionary = _at(original, path)
	if not got.get("ok", false) or not was.get("ok", false):
		return false
	var now: Variant = got["value"]
	if now == was["value"]:
		return false
	return _is_bad(now, kind)


func _snap(gs: GameStateScript, names: Array[String]) -> Dictionary:
	var snap: Dictionary = {}
	for field: String in names:
		snap[field] = _copy(gs.get(field))
	snap["world_seed"] = gs.world_seed
	snap["rng_state"] = gs.rng.state
	snap["sensors"] = gs.sensors_to_dict()
	snap["clock"] = GameClock.elapsed_days
	return snap


func _restore(gs: GameStateScript, good: Dictionary, snap: Dictionary, names: Array[String]) -> bool:
	var back: Variant = gs.farm_from_dict(good)
	return back is String and back == "" and _changed(gs, snap, names) == ""


func _changed(gs: GameStateScript, snap: Dictionary, names: Array[String]) -> String:
	for field: String in names:
		if gs.get(field) != snap[field]:
			return field
	if gs.world_seed != snap["world_seed"]:
		return "world_seed"
	if gs.rng.state != snap["rng_state"]:
		return "rng_state"
	if GameClock.elapsed_days != snap["clock"]:
		return "clock"
	if gs.sensors_to_dict() != snap["sensors"]:
		return "sensors"
	return ""


func _check(errors: Runner.ScriptErrorLog) -> String:
	var started: int = Time.get_ticks_msec()
	var source: GameStateScript = _worn()
	var made: Dictionary = source.farm_to_dict()
	source.free()
	var gs: GameStateScript = _make_state()
	var setup: String = gs.farm_from_dict(made)
	if setup != "":
		gs.free()
		return "The good save was refused: %s" % setup
	var good: Dictionary = gs.farm_to_dict()
	setup = gs.farm_from_dict(good)
	if setup != "":
		gs.free()
		return "The good save will not load again: %s" % setup
	if gs.farm_to_dict() != good:
		gs.free()
		return "The good save is not stable."
	var names: Array[String] = []
	names.append_array(gs.SAVED_FIELDS)
	names.append_array(gs.SAVED_LATER)
	for field: String in names:
		if not good.has(field):
			gs.free()
			return "The good save has no %s." % field
	var snap: Dictionary = _snap(gs, names)
	var loose_known: Dictionary = _index(KNOWN_LOOSE)
	var crash_known: Dictionary = _index(KNOWN_CRASH)
	if loose_known.size() != KNOWN_LOOSE.size() or crash_known.size() != KNOWN_CRASH.size():
		gs.free()
		return "A known damage is listed twice."
	var loose_found: Dictionary = {}
	var planned: Dictionary = {}
	var problems: PackedStringArray = []
	var damages: int = 0
	var refused: int = 0
	var repaired: int = 0
	var crashing: int = 0
	for field: String in names:
		for damage: Dictionary in _damages(good[field]):
			var kind: String = damage["kind"]
			var label: String = _label(field, damage.get("name", kind))
			planned[label] = true
			damages += 1
			if crash_known.has(label):
				crashing += 1
				continue
			var before: int = errors.count()
			var data: Dictionary = good.duplicate(true)
			_apply(data, field, damage)
			var problem: Variant = gs.farm_from_dict(data)
			if errors.count() > before or not problem is String:
				gs.free()
				return _crash(label, errors, before, names.size(), damages, refused, repaired, loose_found.size(), crashing, started)
			if problem != "":
				var where: String = _changed(gs, snap, names)
				if where != "":
					gs.free()
					return "%s changed %s despite being refused." % [label, where]
				refused += 1
				continue
			var loaded: Dictionary = gs.farm_to_dict()
			var sound: bool = loaded.has(field) and typeof(loaded[field]) == typeof(good[field])
			var loose: bool = sound and damage.get("numeric", false) and _stays(loaded[field], good[field], damage["path"], kind)
			var replay: Variant = gs.farm_from_dict(loaded)
			var restored: bool = _restore(gs, good, snap, names)
			if errors.count() > before or not replay is String:
				gs.free()
				return _crash(label, errors, before, names.size(), damages, refused, repaired, loose_found.size(), crashing, started)
			if not restored:
				gs.free()
				return "%s left the farm changed." % label
			if not sound:
				problems.append("%s came back as the wrong type." % label)
			elif replay != "":
				problems.append("%s will not load again: %s" % [label, replay])
			elif loose:
				loose_found[label] = true
			else:
				repaired += 1
	gs.free()
	var missing_loose: PackedStringArray = []
	for found: String in loose_found:
		if not loose_known.has(found):
			missing_loose.append(found)
	missing_loose.sort()
	for found: String in missing_loose:
		problems.append("%s stayed bad and is not listed." % found)
	for line: String in KNOWN_LOOSE:
		var known: String = line.split(":", true, 1)[0].strip_edges()
		if not loose_found.has(known):
			problems.append("%s was listed and is no longer loose." % known)
	if KNOWN_LOOSE.size() > LOOSE_CAP:
		problems.append("The loose list grew.")
	for crash_line: String in KNOWN_CRASH:
		var listed_crash: String = crash_line.split(":", true, 1)[0].strip_edges()
		if not planned.has(listed_crash):
			problems.append("%s is listed as a crash but is not a damage." % listed_crash)
	_report(names.size(), damages, refused, repaired, loose_found.size(), crashing, started)
	return "\n".join(problems)


func _crash(label: String, errors: Runner.ScriptErrorLog, before: int, name_count: int, damages: int, refused: int, repaired: int, loose: int, crashing: int, started: int) -> String:
	var reason: String = errors.message_from(before) if errors.count() > before else "No load result."
	var message: String = "%s crashed. %s" % [label, reason]
	print(message)
	_report(name_count, damages, refused, repaired, loose, crashing + 1, started)
	return message


func _report(name_count: int, damages: int, refused: int, repaired: int, loose: int, crashing: int, started: int) -> void:
	print("names %d damages %d refused %d repaired %d loose %d crashing %d ms %d" % [name_count, damages, refused, repaired, loose, crashing, Time.get_ticks_msec() - started])
