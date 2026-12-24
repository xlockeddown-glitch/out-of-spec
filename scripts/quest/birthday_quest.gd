class_name BirthdayQuest
extends SideRules

const D := preload("res://scripts/world/deep_lockers.gd")
const ID: String = D.QUEST
const DAY_S: float = 86400.0
const EXTRA_S: int = 39 * 60 + 35
const BELL: float = (DAY_S + EXTRA_S) / DAY_S
const BELLS: int = int(24 * 365.25)
const DAYS: int = roundi(BELLS * BELL)
const EXTRA: int = DAYS - BELLS
const CALL: int = roundi((365.25 - EXTRA) / BELL)
## Zero is an answer too, so a page without one starts below it: no hint before a miss.
const NO_ANSWER: float = -1.0
static var _last_farm: int = 0
static var _last_ms: int = -1000

func stages() -> Array[String]:
	return ["asked", "aged", "told", "gathered", "party", "rung"]

static func is_below(farm: Node, who: String) -> bool:
	if who not in SticksCase.PEOPLE or not farm.quest_state.has(ID):
		return false
	var row: Dictionary = farm.side_state[ID]
	return row.stage != "rung" and (row.stage != "party" or GameClock.get_day_index() <= row.wait_until - CALL)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no: String = SideCase.words("refused")
	if not farm.quest_state.has(ID) or QuestEngine.is_done(farm, ID):
		return no
	var area: String = D.ID if stage == "told" or (stage == "gathered" and act == "read") else BShift.ID
	var walkers: Node = farm._walkers()
	if not walkers.is_in_area(who, area):
		return no
	var at: Vector3 = walkers.spot(walkers.area_poses(area)[who])
	var row: Dictionary = farm.side_state[ID]
	var spot: String = ""
	if act == "step" and arg == "talk" and stage in ["", "aged"]:
		spot = "wendell" if stage == "" else "book"
	elif act == "step" and arg == "serve" and stage == "gathered":
		spot = "juniper"
	elif act == "read" and stage == "asked" and arg in [0, 1, 2]:
		spot = "cards" if arg < 2 else "book"
	elif act == "answer" and stage == "asked":
		spot = "book"
	elif act == "read" and stage in ["told", "gathered"] and arg == 9:
		spot = "chart"
	elif act == "read" and stage == "told" and arg in range(3, 9) and not (row.found & (1 << arg)):
		spot = str(arg)
	else:
		return no
	var plan: WalkArea = WalkArea.get_area(area)
	var distance: float = at.distance_to(plan.cell_to_world(D.CELLS[spot] if area == D.ID else BShift.CELLS[spot]))
	# His desk and his usual spot overlap once the network margin is added.
	if stage == "aged" and at.distance_to(plan.cell_to_world(BShift.CELLS.wendell)) < minf(distance, WalkArea.REACH_M + 0.5):
		return D.line("private")
	if not is_finite(distance) or distance > WalkArea.REACH_M + 0.5:
		return no
	if act == "answer":
		if (row.found & 7) != 7:
			return missing(row.found)
		if _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < 1000:
			return D.line("together")
	return ""

func step(_farm: Node, row: Dictionary, _step: String) -> Dictionary:
	match row.stage:
		"":
			row.stage = "asked"
			row.value = NO_ANSWER
		"aged": row.stage = "told"
		"gathered":
			row.stage = "party"
			row.wait_until = float(GameClock.get_day_index() + CALL)
	return {"row": row, "line": D.line(row.stage)}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == 9:
		return {"row": row, "line": D.line("chart_note")}
	if thing < 3:
		return {"row": row, "line": D.line(str(thing))}
	var left: int = 0
	for i: int in range(3, 9):
		if not (row.found & (1 << i)):
			left += 1
	if left == 0:
		row.stage = "gathered"
	return {"row": row, "line": D.line("left/" + str(left))}

func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	if absf(value - EXTRA) <= 3:
		return {"right": true, "stage": "aged", "line": D.line("aged") % EXTRA}
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	return {"right": false, "line": D.line("wrong"), "hint": hint(value)}

static func hint(value: float) -> String:
	if (value >= 230 and value <= 237.9) or (value >= 8528 and value <= 8534):
		return D.line("divide")
	if absf(value - DAYS) <= 3:
		return D.line("total")
	return D.line("zero" if value == 0 else "compare")

static func missing(found: int) -> String:
	return D.line("stamps" if (found & 3) != 3 else "log")

static func card(row: Dictionary, spot: String) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": D.line("title"), "lines": lines, "action": &"side_step"}
	if row.stage == "asked" and spot in ["cards", "book"]:
		var reads: Dictionary = {}
		for i: int in 3:
			if row.found & (1 << i):
				lines.append(D.line(str(i)))
			elif (spot == "cards") == (i < 2):
				reads[i] = D.line("read" + str(i))
		if (row.found & 3) == 3:
			lines.append(D.line("interval"))
		if (row.found & 7) == 7 and spot == "book":
			lines.append(D.line("question"))
			if row.value != NO_ANSWER:
				lines.append(hint(row.value))
			page.unit = D.line("unit")
		else:
			lines.append(missing(row.found) if (row.found & 7) != 7 else D.line("log"))
			page.action = &"side_read"
			page.choices = reads
	elif spot == "wendell" and row.stage == "":
		page.choices = {"talk": D.line("talk")}
	elif row.stage == "aged":
		lines.append(D.line("aged") % EXTRA)
		if spot == "book":
			page.choices = {"talk": D.line("tell")}
		elif spot == "wendell":
			lines.append(D.line("private"))
	elif spot == "juniper" and row.stage == "gathered":
		page.choices = {"serve": D.line("serve")}
	elif row.stage in ["asked", "told", "party"]:
		lines.append(D.line(row.stage))
	return page

static func dawn(farm: Node, day: int) -> void:
	var row: Dictionary = farm.side_state[ID]
	if FarmCommands.guest or row.stage != "party" or day < row.wait_until:
		return
	row.stage = "rung"
	farm.side_changed.emit()
	farm.post_phone(D.line("call"))
