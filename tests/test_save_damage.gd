extends RefCounted
## A damaged save is refused whole, or repaired into a value of the right type that loads again.
## One good save is built once. Each damage is a deep copy of that save with one name changed.
## The live GameClock is put back when the test ends.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEED: int = 424242
## Values the other tests build, one for each name a few mornings leave empty.
const FILL_FILE: String = "res://tests/fixtures/well_filled_save.txt"
## Names whose container is still empty in the good save, so nothing inside it is damaged.
## The list may only shrink.
const EMPTY_CAP: int = 6
const KNOWN_EMPTY: Array[String] = ["at_oirm", "built_rides", "cold_since", "marmalade_secret", "marmalade_state", "rover_grades"]
## Names the second farm cannot yet be given another value for, so a skip of one would not show.
## Only shrinks.
const SAME_CAP: int = 16
const KNOWN_SAME: Array[String] = ["_ore_at_entry", "breakfast_stage", "dome_species_id", "house_state", "layout_version", "master_audit_passed",
		"maybe_ending", "molt_stage", "pairing_state", "quests_known", "rover_lent", "rover_lent_from",
		"skill_curve", "survey_state", "trip_on_foot",
		"world_seed"]
## Bad numbers that load and stay bad. Each line is a saved name and a damage kind.
## The list may only shrink: a new one fails, and a listed one that is repaired fails too.
const LOOSE_CAP: int = 364
const KNOWN_LOOSE: Array[String] = [
	"_best_band below_zero", "_best_band far_day",
	"_best_band huge", "_best_band negative",
	"_board_band below_zero", "_board_band far_day",
	"_board_band huge", "_board_band negative",
	"_board_day below_zero", "_board_day far_day",
	"_board_day huge", "_board_day negative",
	"_built_paid far_day", "_built_paid huge",
	"_cal_index_at_last_audit below_zero", "_cal_index_at_last_audit far_day",
	"_cal_index_at_last_audit huge", "_cal_index_at_last_audit negative",
	"_drop_pod_departure_at below_zero", "_drop_pod_departure_at far_day",
	"_drop_pod_departure_at huge", "_drop_pod_departure_at negative",
	"_fuel_kind_day far_day", "_fuel_kind_day huge",
	"_next_certificate_number below_zero", "_next_certificate_number far_day",
	"_next_certificate_number huge", "_next_certificate_number negative",
	"_next_job_number below_zero", "_next_job_number far_day",
	"_next_job_number huge", "_next_job_number negative",
	"_storm_dawn_day below_zero", "_storm_dawn_day far_day",
	"_storm_dawn_day huge", "_storm_dawn_day negative",
	"_storm_forecast_day below_zero", "_storm_forecast_day far_day",
	"_storm_forecast_day huge", "_storm_forecast_day negative",
	"_talked_on far_day", "_talked_on huge",
	"_travel_m_left far_day", "_travel_m_left huge",
	"active_jobs below_zero", "active_jobs far_day",
	"active_jobs huge", "active_jobs inf",
	"active_jobs negative", "animal_weighed_day below_zero",
	"animal_weighed_day far_day", "animal_weighed_day huge",
	"audit_held_day below_zero", "audit_held_day far_day",
	"audit_held_day huge", "audit_held_day negative",
	"audit_log below_zero", "audit_log far_day",
	"audit_log huge", "audit_log inf",
	"audit_log negative", "barrel_secret negative",
	"belt_spider_day far_day", "belt_weigh_day below_zero",
	"belt_weigh_day far_day", "boasts far_day",
	"boasts huge", "bottle_post far_day",
	"cal_log below_zero", "cal_log far_day",
	"cal_log huge", "cal_log inf",
	"cal_log negative", "carts below_zero vector depth 4",
	"carts negative vector depth 4", "certificate_log below_zero",
	"certificate_log far_day", "certificate_log huge",
	"certificate_log inf", "certificate_log negative",
	"chet_state far_day depth 1", "chimes far_day",
	"claim_state far_day", "claim_state huge",
	"clean_audit_streak below_zero", "clean_audit_streak far_day",
	"clean_audit_streak huge", "clean_audit_streak negative",
	"coffee_book far_day depth 1", "coffee_truck far_day",
	"contract_run below_zero", "contract_run far_day",
	"contract_run huge", "contract_run negative",
	"credential_secret below_zero", "credential_secret negative",
	"credential_state below_zero depth 2", "credential_state far_day depth 1",
	"credential_state far_day depth 2", "credibility below_zero",
	"credibility far_day", "credibility huge",
	"credibility negative", "credits below_zero",
	"credits far_day", "credits huge",
	"credits negative", "crockery far_day depth 2",
	"crops_sold_in_spec far_day", "crops_sold_in_spec huge",
	"crystal_ore below_zero", "crystal_ore far_day",
	"crystal_ore huge", "crystal_ore negative",
	"decor_found far_day", "decor_found huge",
	"dishes_held far_day", "door_state far_day depth 1",
	"door_state huge depth 1", "downstream_state far_day",
	"downstream_state huge", "echo_charts far_day",
	"echo_total far_day", "elevator_state far_day depth 2",
	"enclosures far_day", "enclosures huge",
	"exposure_calm_mornings far_day", "exposure_calm_mornings huge",
	"exposure_tier far_day", "exposure_tier huge",
	"exuvia_until_day below_zero", "exuvia_until_day far_day",
	"exuvia_until_day huge", "exuvia_until_day negative",
	"false_weights far_day", "farm_fuel_proving far_day",
	"farm_fuel_proving huge", "farm_skill_xp below_zero",
	"farm_skill_xp far_day", "farm_skill_xp huge",
	"farm_skill_xp negative", "feed_bin below_zero",
	"feed_bin far_day", "feed_bin huge",
	"feed_bin inf", "feed_bin negative",
	"fish_market far_day", "fish_next_id far_day",
	"fish_tired far_day", "gem_state far_day",
	"gnat_books far_day", "gnat_total far_day",
	"groundfall_state far_day depth 1", "groundfall_state far_day depth 2",
	"harvest_bin far_day", "harvest_bin huge",
	"hydro_trays far_day", "hygro_secret below_zero depth 1",
	"hygro_secret below_zero depth 2", "hygro_secret negative depth 1",
	"hygro_secret negative depth 2", "hygro_state below_zero depth 2",
	"hygro_state negative depth 2", "job_board below_zero",
	"job_board far_day", "job_board huge",
	"job_board inf", "job_board negative",
	"job_log below_zero", "job_log far_day",
	"job_log huge", "job_log inf",
	"job_log negative", "kite_books far_day",
	"lab_areas below_zero", "lab_areas far_day",
	"lab_areas huge", "lab_areas inf",
	"lab_areas negative", "lab_areas_paid below_zero",
	"lab_areas_paid far_day", "lab_areas_paid huge",
	"lab_areas_paid inf", "lab_areas_paid negative",
	"lab_build below_zero", "lab_build far_day",
	"lab_build huge", "lab_build inf",
	"lab_build negative", "lab_sitter far_day",
	"lab_sitter huge", "lab_size below_zero",
	"lab_size far_day", "lab_size huge",
	"lab_size negative", "lab_xp far_day",
	"lamp_strings far_day", "last_interlock_override_day far_day",
	"last_interlock_override_day huge", "last_molts below_zero",
	"last_molts far_day", "last_molts huge",
	"last_molts negative", "letters below_zero",
	"letters far_day", "letters huge",
	"letters negative", "line_secret below_zero depth 1",
	"line_secret far_day depth 1", "line_secret huge depth 1",
	"line_secret negative depth 1", "master_audit far_day",
	"master_audit huge", "mined_fissures below_zero",
	"mined_fissures far_day", "mined_fissures huge",
	"mined_fissures inf", "mined_fissures negative",
	"new_pockets below_zero vector depth 2", "new_pockets negative vector depth 2",
	"next_player_number far_day", "next_player_number huge",
	"npc_rounds far_day", "offence_counts below_zero",
	"offence_counts far_day", "offence_counts huge",
	"offence_counts inf", "offence_counts negative",
	"oirm_trips below_zero", "oirm_trips far_day",
	"oirm_trips huge", "oirm_trips inf",
	"oirm_trips negative", "old_std_secret below_zero",
	"old_std_secret far_day", "old_std_secret negative",
	"old_std_state far_day", "optical_silk_spools far_day",
	"optical_silk_spools huge", "owned_standards below_zero",
	"owned_standards far_day", "owned_standards huge",
	"owned_standards inf", "owned_standards negative",
	"pairing_state far_day", "pairing_state huge",
	"parts far_day", "phone_count below_zero",
	"phone_count far_day", "phone_count huge",
	"phone_count negative", "pit_seep below_zero",
	"pit_seep far_day", "pit_seep huge",
	"pit_seep negative", "planting_offset_steps below_zero",
	"planting_offset_steps far_day", "planting_offset_steps huge",
	"planting_offset_steps negative", "plantings far_day",
	"plantings huge", "player_skill_xp below_zero",
	"player_skill_xp far_day", "player_skill_xp huge",
	"player_skill_xp negative", "pocket_pending far_day",
	"pocket_pending huge", "prospect_log far_day",
	"pucker_state far_day", "quest_points far_day",
	"quest_points huge", "quest_state far_day",
	"quest_state huge", "quiet_state far_day depth 1",
	"recal_state far_day", "recipes_known far_day",
	"rejection_paid below_zero", "rejection_paid far_day",
	"rejection_paid huge", "rejection_paid inf",
	"rejection_paid negative", "river_secret below_zero depth 1",
	"river_secret below_zero depth 2", "river_secret far_day depth 1",
	"river_secret far_day depth 2", "river_secret huge depth 1",
	"river_secret huge depth 2", "river_secret negative depth 1",
	"river_secret negative depth 2", "river_state below_zero depth 1",
	"river_state far_day depth 1", "river_state far_day depth 2",
	"river_state huge depth 1", "river_state huge depth 2",
	"river_state negative depth 1", "robot_proposals below_zero",
	"robot_proposals far_day", "robot_proposals huge",
	"robot_proposals negative", "robots below_zero",
	"robots far_day", "robots huge",
	"robots negative", "rover_epoch far_day",
	"rover_epoch huge", "rover_repairs far_day",
	"rover_repairs huge", "rover_transforms below_zero basis vector depth 4",
	"rover_transforms below_zero vector depth 3", "rover_transforms far_day basis vector depth 4",
	"rover_transforms far_day vector depth 3", "rover_transforms huge basis vector depth 4",
	"rover_transforms huge vector depth 3", "rover_transforms inf basis vector depth 4",
	"rover_transforms inf vector depth 3", "rover_transforms nan basis vector depth 4",
	"rover_transforms negative basis vector depth 4", "rover_transforms negative vector depth 3",
	"show_tarantulas far_day", "show_tarantulas huge",
	"showpieces far_day", "showpieces huge",
	"shuttle_trips far_day", "shuttle_trips huge",
	"slab_climbs far_day", "slab_total far_day",
	"slotted_spool_fade_pct below_zero", "slotted_spool_fade_pct far_day",
	"slotted_spool_fade_pct huge", "slotted_spool_fade_pct negative",
	"snow_play far_day", "spider_care far_day depth 1",
	"spider_care far_day depth 2", "station_gifts far_day",
	"station_gifts huge", "sticks_state far_day depth 1",
	"sticks_state huge depth 1", "stone far_day",
	"stray_cases far_day", "structures far_day",
	"substrate_stock far_day", "substrate_stock huge",
	"suits_mended far_day", "survey_state far_day",
	"survey_state huge", "survey_total far_day",
	"survey_weighings far_day", "survey_weighings huge",
	"suspect_units below_zero", "suspect_units far_day",
	"suspect_units huge", "suspect_units inf",
	"suspect_units negative", "tools far_day",
	"trade_day far_day", "trade_log far_day",
	"transfer_state far_day", "vent_spider_lost_day far_day",
	"walk_collectibles far_day", "wheel_meters far_day",
	"wheel_meters huge", "xp_certificates far_day",
	"xp_certificates_given far_day", "xp_certificates_given huge",
]
## A crash is named here and is not fixed in the loader. One plain line each.
const KNOWN_CRASH: Array[String] = []
const NUMBER_KINDS: Array[String] = ["negative", "nan", "inf", "huge", "far_day", "below_zero"]


## Counts everything the engine reports as an error, not only script errors: a failed typed
## assign keeps the old value and says so with a plain engine error.
class ErrorLog extends Logger:
	var _mutex: Mutex = Mutex.new()
	var _messages: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_mutex.lock()
		_messages.append("%s (%s:%d in %s)" % [rationale if not rationale.is_empty() else code, file, line, function])
		_mutex.unlock()

	func count() -> int:
		_mutex.lock()
		var n: int = _messages.size()
		_mutex.unlock()
		return n

	func message_from(snapshot: int) -> String:
		_mutex.lock()
		var text: String = _messages[snapshot] if snapshot < _messages.size() else ""
		_mutex.unlock()
		return text


func test_a_damaged_save_is_refused_or_repaired() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var errors: ErrorLog = ErrorLog.new()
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
	var order: Dictionary = GemOrders.board(gs.world_seed, GameClock.get_day_index())[0]
	gs.gem_orders_filled = {order.id: "player_1"}
	return gs


## The worn farm's save with the stored values laid over it.
func _filled() -> Dictionary:
	var source: GameStateScript = _worn()
	var made: Dictionary = source.farm_to_dict()
	source.free()
	made.merge(str_to_var(FileAccess.get_file_as_string(FILL_FILE)) as Dictionary, true)
	return made


## A farm that differs from the good save in every name, so a name a load skips shows.
func _other_farm(good: Dictionary, names: Array[String]) -> Dictionary:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	var other: Dictionary = gs.farm_to_dict()
	for field: String in names:
		# The same world: loading over another one rebuilds it, about half a second each time.
		if other[field] != good[field] or field == "world_seed":
			continue
		# A change the loader takes: some names only go with others.
		for value: Variant in _others_of(other[field]):
			var trial: Dictionary = other.duplicate(true)
			trial[field] = value
			if gs.farm_from_dict(trial) != "":
				continue
			var after: Dictionary = gs.farm_to_dict()
			if after[field] != good[field]:
				other = after
				break
	gs.free()
	return other


func _others_of(value: Variant) -> Array:
	if value is bool:
		return [not value]
	if value is int:
		return [value + 1, value - 1]
	if value is float:
		return [value + 1.0, value - 1.0, value * 0.5]
	if value is String or value is StringName:
		return ["other"]
	return []


func _empty(value: Variant) -> bool:
	return (value is Array or value is Dictionary or _sequence(value)) and value.is_empty()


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


func _parts(node: Variant) -> int:
	if node is Vector2 or node is Vector2i:
		return 2
	if node is Vector3 or node is Vector3i or node is Basis:
		return 3
	if node is Vector4 or node is Vector4i or node is Color:
		return 4
	return 0


## One number in the first vector or transform found, two steps down at most.
func _vector_paths(node: Variant, depth: int, path: Array) -> Array:
	if node is Transform3D:
		return [path + ["origin", 0], path + ["basis", 0, 0]]
	if node is Basis:
		return [path + [0, 0]]
	if _parts(node) > 0:
		return [path + [0]]
	if depth == 0:
		return []
	var keys: Array = []
	if node is Dictionary:
		keys = node.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
	elif _length(node) >= 0:
		keys = range(_length(node))
	for key: Variant in keys:
		var found: Array = _vector_paths(node[key], depth - 1, path + [key])
		if not found.is_empty():
			return found
	return []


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
	for path: Array in _vector_paths(value, 2, []):
		var part: String = "%s " % path[-3] if path.size() > 2 and str(path[-3]) == "basis" else ""
		for kind: String in NUMBER_KINDS:
			var name: String = "%s %svector depth %d" % [kind, part, path.size()]
			out.append({"kind": kind, "path": path, "numeric": true, "name": name})
	if value is Array or _sequence(value):
		out.append({"kind": "entry_null"})
		out.append({"kind": "entry_wrong"})
	if value is Dictionary and not (value as Dictionary).is_empty():
		out.append({"kind": "value_null"})
		out.append({"kind": "value_wrong"})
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
		elif cursor is Transform3D and key is String:
			cursor = cursor[key]
		elif key is int and key >= 0 and key < _parts(cursor):
			cursor = cursor[key]
		elif _length(cursor) >= 0 and key is int and key >= 0 and key < _length(cursor):
			cursor = cursor[key]
		else:
			return {"ok": false}
	return {"ok": true, "value": cursor}


## `node` with `next` at `path`. Vectors are values, so each step is written back.
func _written(node: Variant, path: Array, next: Variant) -> Variant:
	if path.is_empty():
		return next
	# A whole-number vector cannot hold NAN or INF: it becomes the plain kind first.
	if path.size() == 1 and next is float and not is_finite(next):
		if node is Vector2i:
			node = Vector2(node)
		elif node is Vector3i:
			node = Vector3(node)
		elif node is Vector4i:
			node = Vector4(node)
	node[path[0]] = _written(node[path[0]], path.slice(1), next)
	return node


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
	if kind == "entry_null" or kind == "entry_wrong":
		var items: Array = _plain_value(data[field])
		var entry: Variant = null
		if kind == "entry_wrong":
			entry = 1 if not items.is_empty() and (items[0] is String or items[0] is StringName) else "bad"
		if items.is_empty():
			items.append(entry)
		else:
			items[0] = entry
		data[field] = items
		return
	if kind == "value_null" or kind == "value_wrong":
		data[field] = _plain_value(data[field])
		var held: Dictionary = data[field]
		var held_keys: Array = held.keys()
		held_keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var first: Variant = held[held_keys[0]]
		var wrong: Variant = null
		if kind == "value_wrong":
			wrong = 1 if first is String or first is StringName else "bad"
		held[held_keys[0]] = wrong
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
		if _parts(parent) == 0 and (_sequence(parent) or (next is float and spot["value"] is int)):
			data[field] = _plain_value(data[field])
	data[field] = _written(data[field], path, next)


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


func _check(errors: ErrorLog) -> String:
	var started: int = Time.get_ticks_msec()
	var made: Dictionary = _filled()
	var gs: GameStateScript = _make_state()
	var before_setup: int = errors.count()
	var setup: String = gs.farm_from_dict(made)
	if setup != "" or errors.count() > before_setup:
		gs.free()
		return "The good save was refused: %s %s" % [setup, errors.message_from(before_setup)]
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
	var shape: PackedStringArray = []
	for field: String in names:
		if _empty(good[field]) and not KNOWN_EMPTY.has(field):
			shape.append("%s is empty in the good save: give it a value in %s." % [field, FILL_FILE])
	for field: String in KNOWN_EMPTY:
		if not good.has(field) or not _empty(good[field]):
			shape.append("%s was listed as empty and is not." % field)
	if KNOWN_EMPTY.size() > EMPTY_CAP:
		shape.append("The empty list grew.")
	var other: Dictionary = _other_farm(good, names)
	setup = gs.farm_from_dict(other)
	if setup != "":
		gs.free()
		return "The other farm was refused: %s" % setup
	var other_loaded: Dictionary = gs.farm_to_dict()
	for field: String in names:
		if other_loaded[field] == good[field] and not KNOWN_EMPTY.has(field) and not KNOWN_SAME.has(field):
			shape.append("%s is the same in both farms." % field)
		if other_loaded[field] != good[field] and KNOWN_SAME.has(field):
			shape.append("%s differs between the farms now: take it out of KNOWN_SAME." % field)
	if KNOWN_SAME.size() > SAME_CAP:
		shape.append("KNOWN_SAME only shrinks.")
	setup = gs.farm_from_dict(good)
	if setup != "" or not shape.is_empty():
		gs.free()
		return "\n".join(shape) + setup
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
				crashing += 1
				problems.append("%s raised an error. %s" % [label, errors.message_from(before)])
				_restore(gs, good, snap, names)
				continue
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
			# The same damaged save over a farm that differs must give the same farm. Number
			# damages are many and alike, so only every fifth is checked this way, to keep the time.
			# Five shares no factor with the six kinds, so every kind gets its turn.
			var again: Variant = ""
			var kept: PackedStringArray = []
			if not damage.get("numeric", false) or damages % 5 == 0:
				gs.farm_from_dict(other)
				data = good.duplicate(true)
				_apply(data, field, damage)
				again = gs.farm_from_dict(data)
				var over_other: Dictionary = gs.farm_to_dict()
				for name: Variant in loaded:
					if over_other.get(name) != loaded[name] and var_to_str(over_other.get(name)) != var_to_str(loaded[name]):
						kept.append(str(name))
			# A result equal to the good save is already known to load.
			var replay: Variant = "" if loaded == good else gs.farm_from_dict(loaded)
			var restored: bool = _restore(gs, good, snap, names)
			if errors.count() > before or not replay is String:
				crashing += 1
				problems.append("%s raised an error. %s" % [label, errors.message_from(before)])
				continue
			if again != "" or not kept.is_empty():
				problems.append("%s half loads over another farm: %s %s" % [label, again, ", ".join(kept)])
			if not restored:
				gs.free()
				return "%s left the farm changed." % label
			if not sound:
				problems.append("%s came back as the wrong type." % label)
			elif replay != "":
				problems.append("%s will not load again: %s" % [label, replay])
			elif loose:
				loose_found[label] = true
			elif again == "" and kept.is_empty():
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


func _report(name_count: int, damages: int, refused: int, repaired: int, loose: int, crashing: int, started: int) -> void:
	print("names %d damages %d refused %d repaired %d loose %d crashing %d ms %d" % [name_count, damages, refused, repaired, loose, crashing, Time.get_ticks_msec() - started])
