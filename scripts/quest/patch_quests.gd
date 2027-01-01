class_name PatchQuests
extends SideRules

const ID: String = "the_well_that_wandered"
const STAGES: Array[String] = ["asked", "summed", "unsure", "open", "measured", "told", "settled"]
const HATCH_AT := Vector2(-83.5, 83.0)
const LINE_M: float = 8.0
const LENGTH: float = 10.0
const ANGLES: Array[int] = [0, 10, 20, 30]
const START: float = 0.30
const END: float = 8.40
const TOL: float = 0.02
# Zero and three can be guesses as well as values left from before the question.
const HINT_BIT: int = 1 << 6
const TOGETHER_MS: int = 1000
static var _last_farm: int
static var _last_ms: int = -TOGETHER_MS

static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))

static func middle(i: int) -> float:
	return (ANGLES[i] + ANGLES[i + 1]) * 0.5

static func offset() -> Vector2:
	var total := Vector2.ZERO
	for i: int in ANGLES.size() - 1:
		var tilt: float = deg_to_rad(middle(i))
		total += LENGTH * Vector2(sin(tilt), cos(tilt))
	return total.snapped(Vector2.ONE * 0.1)

static func error_m() -> float:
	return snappedf(offset().y * deg_to_rad(1.0), 0.1)

static func paint() -> String:
	return "%.1f" % (END - START - sin(deg_to_rad(middle(ANGLES.size() - 2))))

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	if stage in ["told", "settled"]:
		return ["share", "back"]
	return []

static func offered(farm: Node) -> bool:
	return farm.well_state.has("site") and farm.quest_state.has(ID) and QuestEngine.is_done(farm, "door_grease") and not QuestEngine.is_done(farm, ID)

static func stake_at(farm: Node) -> Vector2:
	var site: Vector2 = ClaimCase._v(farm.well_state.site)
	var kept := KeptSpots.lasting(farm, KeptSpots.STAKE)
	if kept.is_finite() and absf(kept.distance_to(site) - LINE_M) < 0.1:
		return kept  # the same patch as when the stake went in
	var key: Array = [site, farm.world_seed, farm.structures.hash(), farm.stone_pieces.hash(), farm.dug.hash()]
	var cached: Array = farm.get_meta(&"patch_stake", [])
	if cached and cached[0] == key:
		return cached[1]
	var first := Vector2.INF
	var away: Vector2 = (site - ClaimCase.CENTER).normalized()
	for i: int in 16:
		var at: Vector2 = site + LINE_M * away.rotated(i * TAU / 16)
		var cell: Vector2i = Terrain.cell_at(at)
		if maxf(absf(at.x), absf(at.y)) >= ClaimCase.MAP_EDGE or Terrain.is_near_water(cell):
			continue
		if not first.is_finite():
			first = at
		if farm.stone_pieces.has(cell) or farm.dug.has(cell):
			continue
		if not ClaimCase.in_footprint(at, 1.0) and not Structures.covers_cell(cell, farm.structures) and not Structures.rock_at(cell, farm.dug, farm.stone_pieces, farm.world_seed):
			first = at
			break
	farm.set_meta(&"patch_stake", [key, first])
	return first

static func gauge_at(farm: Node) -> Vector2:
	return ClaimCase._v(farm.well_state.site) + Vector2(0, 2.8)

static func place_for(stage: String, act: String, arg: Variant) -> String:
	match [stage, act]:
		["", "step"], ["measured", "step"]: return "stake" if arg == "talk" else ""
		["asked", "read"]: return "gauge" if arg in [0, 1, 2, 3] else ""
		["asked", "answer"]: return "gauge"
		["summed", "answer"]: return "gauge" if arg in [1.0, 2.0, 3.0] else ""
		["unsure", "step"]: return "hatch" if arg == "open" else ""
		["open", "read"]: return {4: "mark", 5: "tip"}.get(arg, "")
		["open", "answer"]: return "tip"
		["told", "choose"]: return "stake"
	return ""

static func on_patch(farm: Node, who: String) -> bool:
	return farm.place_of(who) == ZonePresence.FARM and not farm._walkers().is_in_area(who) and not farm._walkers().is_riding(who) and ClaimCase.foot_of(farm, who).is_finite()

static func is_at(farm: Node, who: String, place: String) -> bool:
	if place in ["mark", "tip"]:
		var w: Node = farm._walkers()
		if not w.is_in_area(who, NumberNought.ID):
			return false
		var pose: Array = w.area_poses(NumberNought.ID).get(who, [])
		var at: Vector3 = WalkArea.get_area(NumberNought.ID).cell_to_world(NumberNought.CELLS[place])
		return not pose.is_empty() and Vector2(pose[0], pose[2]).distance_to(Vector2(at.x, at.z)) <= WalkArea.REACH_M + 0.5
	var spot: Vector2 = HATCH_AT if place == "hatch" else (stake_at(farm) if place == "stake" else gauge_at(farm))
	return on_patch(farm, who) and ClaimCase.foot_of(farm, who).distance_to(spot) <= 2.8

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var place: String = place_for(stage, act, arg) if offered(farm) else ""
	if place == "" or not is_at(farm, who, place):
		return SideCase.words("refused")
	if act == "answer":
		var found: int = farm.side_state[ID].found
		for i: int in (range(4, 6) if stage == "open" else range(4)):
			if not found & (1 << i):
				return line("missing") % (i * LENGTH) if i < 4 else take(i)
		if _last_farm == farm.get_instance_id() and farm.side_state[ID].by != who and Time.get_ticks_msec() - _last_ms < TOGETHER_MS:
			return line("together")
	return ""

func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	row.found &= ~HINT_BIT
	row.stage = {"": "asked", "unsure": "open", "measured": "told"}[row.stage]
	return {"row": row, "line": line("asked") % LINE_M if row.stage == "asked" else line(row.stage)}

static func take(i: int) -> String:
	return line("lower") % (i * LENGTH) if i < 4 else line("take_mark" if i == 4 else "take_tip")

static func reading(i: int) -> String:
	if i < 4:
		return line("depth") % [i * LENGTH, ANGLES[i]]
	return line("mark") % START if i == 4 else line("tip") % END

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	return {"row": row, "line": reading(thing)}

static func result(stage: String) -> String:
	match stage:
		"summed": return line("summed") % [offset().x, LINE_M]
		"measured": return line("measured") % [END - START, TOL, LINE_M, roundi((END - START - LINE_M) * 100)]
	return line(stage)

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	var right: bool = false
	match row.stage:
		"asked": right = absf(value - roundf(offset().x * 10) / 10.0) <= 0.1 + 1e-12
		"summed": right = value == 3.0
		"open": right = absf(value - (END - START)) <= TOL + 1e-12
	if not right:
		return {"right": false, "line": line("wrong"), "hint": hint(row.stage, value), "hint_bit": HINT_BIT}
	var next: String = STAGES[STAGES.find(row.stage) + 1]
	return {"right": true, "stage": next, "line": result(next)}

static func hint(stage: String, v: float) -> String:
	if stage == "summed":
		return line("range") % [offset().x - error_m(), offset().x + error_m(), LINE_M]
	if stage == "open":
		if is_equal_approx(v, END): return line("zero")
		if is_equal_approx(v, END + START): return line("add")
		return line("compare") % [START, END]
	var last: float = LENGTH * sin(deg_to_rad(ANGLES.back()))
	var upper: float = 0.0
	for i: int in ANGLES.size() - 1: upper += LENGTH * sin(deg_to_rad(ANGLES[i]))
	if absf(v - last * (ANGLES.size() - 1)) <= 0.1 + 1e-12: return line("end")
	if absf(v - snappedf(upper, 0.1)) <= 0.1 + 1e-12 or (v >= floorf((upper + last) * 10) / 10 and v <= ceilf((upper + last) * 10) / 10): return line("ends")
	if absf(v - snappedf(offset().y, 0.1)) <= 0.1 + 1e-12: return line("down")
	return line("middle") % [ANGLES[0], ANGLES[1], middle(0)]

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "settled"
	return {"row": row, "line": line("shared" if pick == "share" else "plugged")}

static func card(row: Dictionary, place: String = "") -> Dictionary:
	if place == "": place = "tip" if row.stage == "open" else "stake"
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines}
	# A friend can lift the hatch while this player still has the gauge open.
	if row.stage == "open" and place not in ["mark", "tip"]:
		lines.append(line("open"))
		return page
	if row.stage in ["asked", "open"]:
		var tilt: bool = row.stage == "asked"
		page.action = &"side_read"
		page.choices = {}
		if tilt:
			var table: Array[String] = [line("table")]
			for angle: int in range(5, 31, 5):
				table.append(line("entry") % [angle, sin(deg_to_rad(angle))])
			lines.append("   ".join(table))
		for i: int in (range(4) if tilt else range(4, 6)):
			if row.found & (1 << i):
				lines.append(reading(i))
			elif tilt or (i == 4) == (place == "mark"):
				page.choices[i] = take(i)
			else:
				lines.append(take(i))
		var readings: int = row.found & ~HINT_BIT
		if (tilt and readings == 15) or (place == "tip" and readings == 63):
			page.erase("choices")
			page.unit = "m"
			lines.append(line("sum" if tilt else "measure"))
			if row.found & HINT_BIT:
				lines.append(hint(row.stage, row.value))
		elif place == "mark" and readings == 63:
			lines.append(line("at_tip"))
	elif row.stage == "summed":
		lines.append(result("summed"))
		lines.append(line("error") % [offset().y, error_m()])
		if row.value in [1.0, 2.0]: lines.append(hint(row.stage, row.value))
		page.action = &"side_answer"
		page.choices = {1.0: line("yes"), 2.0: line("no"), 3.0: line("maybe")}
	elif row.stage == "told" and place == "stake":
		lines.append(line("told"))
		lines.append(line("same"))
		page.choices = {"share": line("share"), "back": line("back") % paint().to_float()}
	elif row.stage == "settled":
		lines.append(line("shared" if row.pick == "share" else "plugged"))
	else:
		lines.append(result(row.stage))
	return page

static func sign(row: Dictionary) -> String:
	return line("welcome" if row.pick == "share" else "sign")

static func wanted(farm: Node, who: String) -> Dictionary:
	if not on_patch(farm, who): return {}
	var me: Vector2 = ClaimCase.foot_of(farm, who)
	var row: Dictionary = farm.side_state[ID]
	var job: String = ""
	var at: Vector2 = HATCH_AT
	if me.distance_to(at) <= WalkArea.REACH_M:
		job = "enter" if NumberNought.is_open(farm) else ("lift" if row.stage == "unsure" and offered(farm) else "look")
	if farm.well_state.has("site") and farm.quest_state.has(ID) and me.distance_to(ClaimCase._v(farm.well_state.site)) <= LINE_M + 2.8:
		var stake: Vector2 = stake_at(farm)
		if me.distance_to(stake) <= 2.8 and (job == "" or me.distance_to(stake) < me.distance_to(at)):
			at = stake
			job = "talk" if row.stage in ["", "measured", "told"] and offered(farm) else "sign"
		# The gauge's 1.6 m reach overlaps the hatch when the well stands close. The nearer spot keeps E.
		var gauge: Vector2 = gauge_at(farm)
		if row.stage in ["asked", "summed"] and me.distance_to(gauge) <= 1.6 and offered(farm) \
				and (job == "" or me.distance_to(gauge) < me.distance_to(at)):
			at = gauge
			job = "gauge"
	return {} if job == "" else {"at": at, "verb": line("read_sign" if job == "sign" else job), "job": job}
