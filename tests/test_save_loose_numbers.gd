extends RefCounted
## Inf and nan inside these saved fields are refused whole, the way other damaged saves are.
## A finite value in the same place still loads, and a refusal leaves the farm as it was.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const SEED: int = 424242
const FIELDS: Array[String] = ["feed_bin", "job_board", "job_log", "lab_build", "offence_counts", "oirm_trips", "rejection_paid", "suspect_units", "rover_transforms"]


func test_inf_and_nan_inside_these_fields_are_refused() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	var problem: String = _check(gs)
	gs.free()
	GameClock.elapsed_days = elapsed
	return problem


## A loose number hidden as a dictionary key is the same damage as one hidden in a value.
func test_a_loose_number_used_as_a_key_is_refused() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	var problem: String = _keys(gs)
	gs.free()
	GameClock.elapsed_days = elapsed
	return problem


func _keys(gs: GameStateScript) -> String:
	var original: Dictionary = gs.farm_to_dict()
	var names: Array[String] = []
	names.append_array(gs.SAVED_FIELDS)
	names.append_array(gs.SAVED_LATER)
	var live: Dictionary = _live(gs, names)
	var problems: PackedStringArray = []
	for row: Array in [["feed_bin", {INF: 2}], ["feed_bin", {NAN: 2}], ["feed_bin", {Vector2(INF, 1.0): 4}]]:
		var said: String = _expect_key(gs, original, live, row[0], row[1])
		if said != "":
			problems.append(said)
	var job: Dictionary = (_sample("job_board") as Array)[0]
	job[INF] = 1.0
	var nested: String = _expect_key(gs, original, live, "job_board", [job])
	if nested != "":
		problems.append(nested)
	return "\n".join(problems)


func _expect_key(gs: GameStateScript, original: Dictionary, live: Dictionary, field: String, spoiled: Variant) -> String:
	var bad: Dictionary = original.duplicate(true)
	bad[field] = spoiled
	var why: String = gs.farm_from_dict(bad)
	var problems: PackedStringArray = []
	if why == "":
		problems.append("%s with a loose key loaded." % field)
	elif not ("'%s'" % field) in why:
		problems.append("%s was refused without naming it: %s" % [field, why])
	var moved: String = _moved(gs, live)
	if moved != "":
		problems.append("%s key changed %s." % [field, moved])
		gs.farm_from_dict(original)
	return "\n".join(problems)


func _check(gs: GameStateScript) -> String:
	var original: Dictionary = gs.farm_to_dict()
	if gs.farm_from_dict(original) != "":
		return "The plain save was refused: %s" % gs.farm_dict_problem(original)
	var problems: PackedStringArray = []
	for field: String in FIELDS:
		if not original.has(field):
			problems.append("%s is not in the save." % field)
			continue
		var finite: Dictionary = original.duplicate(true)
		if _spoil(finite[field], "inf", "any") == null:
			finite[field] = _sample(field)
		var why: String = gs.farm_from_dict(finite)
		if why != "":
			problems.append("A finite %s was refused: %s" % [field, why])
			gs.farm_from_dict(original)
			continue
		var settled: Dictionary = gs.farm_to_dict()
		var names: Array[String] = []
		names.append_array(gs.SAVED_FIELDS)
		names.append_array(gs.SAVED_LATER)
		var live: Dictionary = _live(gs, names)
		var spots: Array[String] = ["any"]
		if field == "rover_transforms":
			spots.append("basis")
		for kind: String in ["inf", "nan"]:
			for spot: String in spots:
				var bad: Dictionary = settled.duplicate(true)
				var spoiled: Variant = _spoil(bad[field], kind, spot)
				if spoiled == null:
					problems.append("%s has no %s number (%s)." % [field, kind, spot])
					continue
				bad[field] = spoiled
				why = gs.farm_from_dict(bad)
				if why == "":
					problems.append("%s %s (%s) loaded." % [field, kind, spot])
				elif not ("'%s'" % field) in why:
					problems.append("%s %s (%s) was refused without naming it: %s" % [field, kind, spot, why])
				else:
					var moved: String = _moved(gs, live)
					if moved != "":
						problems.append("%s %s (%s) changed %s." % [field, kind, spot, moved])
						gs.farm_from_dict(settled)
						live = _live(gs, names)
		gs.farm_from_dict(original)
	return "\n".join(problems)


static func _live(gs: GameStateScript, names: Array[String]) -> Dictionary:
	var snap: Dictionary = {}
	for field: String in names:
		snap[field] = _copy(gs.get(field))
	snap["rng_state"] = gs.rng.state
	return snap


static func _copy(value: Variant) -> Variant:
	return value.duplicate(true) if value is Array or value is Dictionary else value


static func _moved(gs: GameStateScript, snap: Dictionary) -> String:
	for field: Variant in snap:
		if str(field) == "rng_state":
			if gs.rng.state != snap[field]:
				return "rng_state"
		elif gs.get(field) != snap[field]:
			return str(field)
	return ""


static func _sample(field: String) -> Variant:
	match field:
		"feed_bin":
			return {"turnip_tops": 3}
		"job_board":
			return [{"bench_minutes": 60.0, "customer": "Dome 4 hydroponics", "discipline": "humidity", "due_in_days": 2.0, "id": "dome4_hygrometer", "item": "a grow-room hygrometer", "min_band": "Trusted", "min_tier": 0.0, "pay": 120.0}]
		"job_log":
			return [{"bench_minutes": 60.0, "customer": "Relay crew", "day": 1, "item": "an antenna inclinometer", "job_id": "JOB-0001", "offered": 130, "ok": true, "on_time": true, "pay": 130, "points": 2, "standard_id": "rotary_table", "standard_problem": "", "traceable": true}]
		"lab_build":
			return {"done_day": 2, "kind": "grow", "size": 1}
		"offence_counts":
			return {"dome_pressure": 2}
		"oirm_trips":
			return [{"courier": true, "return_day": 6, "sent_day": 1, "standard_id": "field_meter_dc"}]
		"rejection_paid":
			return {"rover_tire_pressure": 1}
		"suspect_units":
			return {"hygrometer": 3}
		"rover_transforms":
			return {"rover_1": Transform3D(Basis.IDENTITY, Vector3(1.1, 2.2, 3.3))}
	return null


static func _spoil(value: Variant, kind: String, where: String) -> Variant:
	var bad: float = INF if kind == "inf" else NAN
	if value is int or value is float:
		return bad
	if value is Vector2:
		var flat: Vector2 = value
		flat.x = bad
		return flat
	if value is Vector3:
		var point: Vector3 = value
		point.x = bad
		return point
	if value is Vector4:
		var wide: Vector4 = value
		wide.x = bad
		return wide
	if value is Basis:
		return _spoil_basis(value, bad)
	if value is Transform3D:
		var pose: Transform3D = value
		if where == "basis":
			pose.basis = _spoil_basis(pose.basis, bad)
		else:
			var origin: Vector3 = pose.origin
			origin.x = bad
			pose.origin = origin
		return pose
	if value is Array:
		var items: Array = (value as Array).duplicate()
		for index: int in items.size():
			var next: Variant = _spoil_if_held(items[index], kind, where)
			if next != null:
				items[index] = next
				return items
		return null
	if value is Dictionary:
		var copy: Dictionary = (value as Dictionary).duplicate()
		var keys: Array = copy.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		for key: Variant in keys:
			var next: Variant = _spoil_if_held(copy[key], kind, where)
			if next != null:
				copy[key] = next
				return copy
		return null
	return null


static func _spoil_if_held(value: Variant, kind: String, where: String) -> Variant:
	if value is int or value is float or value is Vector2 or value is Vector3 or value is Vector4 or value is Basis or value is Transform3D or value is Array or value is Dictionary:
		return _spoil(value, kind, where)
	return null


static func _spoil_basis(axes: Basis, bad: float) -> Basis:
	var axis: Vector3 = axes.x
	axis.x = bad
	axes.x = axis
	return axes
