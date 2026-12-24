class_name HillQuests
extends SideRules
## The Hill Breathes (slice 607): a crack, five gaps, and the size of a cave from the wind in one of them.
## Nobody sees the big cave and nobody moves in. Words are in data/side_quests.json.

const ID: String = "the_hill_breathes"
const STAGES: Array[String] = ["asked", "open", "found", "measured", "told"]
const LUNG: int = 3  # The gap that breathes, from the left.
const GAPS: int = 5
const WIND_READ: int = 5
const NOON_READ: int = 6
const EVENING_READ: int = 7
const ALL_READ: int = 1 << WIND_READ | 1 << NOON_READ | 1 << EVENING_READ
const START_PA: float = 620.0
const END_PA: float = 589.0
const GAP_M2: float = 0.080
const WIND_MS: float = 5.0
const HOURS: float = 5.0
const ROUGH: float = 0.1  # How good the wind and the pressure drop each are.
const PEOPLE: int = 240
const TALK_M: float = 2.8
const OFFER_M: float = 1.6  # Further off than this, E is the camp's own again.
const LAG_M: float = 0.5  # A guest's last pose is a little old.

# Two friends can answer before either has read the other's hint: only the first one pays.
const TOGETHER_MS: int = 1000
static var _last_farm: int = 0
static var _last_ms: int = -TOGETHER_MS


static func line(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key))


## What blew through the gap in the five hours, m³.
static func breath() -> float:
	return GAP_M2 * WIND_MS * HOURS * 3600.0


## All the room behind the wall, m³: the breath was this part of all the air.
static func room() -> float:
	return snappedf(breath() * START_PA / (START_PA - END_PA), 1.0)


static func give() -> float:
	return snappedf(room() * ROUGH * sqrt(2.0), 1000.0)


func stages() -> Array[String]:
	return STAGES


# --- Where and when ------------------------------------------------------------------

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID)


static func spot_of(place: String) -> Vector2:
	match place:
		"crack": return CupboardCrack.MOUTH
		"barometer": return CampBarometer.AT
	return GroundfallCamp.stand_at(place)


## Where this deed is done, or "" when it is not the time for it.
static func place_for(row: Dictionary, act: String, arg: Variant) -> String:
	match [row.stage, act]:
		["", "step"]:
			return "ferro" if arg == "talk" else ""
		["asked", "step"]:
			return "crack" if arg == "open" else ""
		["measured", "step"]:
			return "dov" if arg == "talk" else ""
		["open", "read"]:
			return "room" if arg < GAPS else ""
		["found", "read"]:
			if arg in [NOON_READ, EVENING_READ]:
				return "barometer"
			# A friend may tap a gap just after the right one was found: say its line again.
			return "room" if arg == WIND_READ or (arg < GAPS and row.found & (1 << arg)) else ""
		["found", "answer"]:
			return "room"
	return ""


## Only what the host knows of where `who` is.
static func is_at(farm: Node, who: String, place: String) -> bool:
	var walkers: Node = farm._walkers()
	if place == "room":
		if not walkers.is_in_area(who, AiringCupboard.ID):
			return false
		var pose: Array = walkers.area_poses(AiringCupboard.ID).get(who, [])
		var gap: Vector3 = WalkArea.get_area(AiringCupboard.ID).cell_to_world(AiringCupboard.CELLS.breathing_gap)
		return not pose.is_empty() and Vector2(pose[0], pose[2]).distance_to(Vector2(gap.x, gap.z)) <= WalkArea.REACH_M + LAG_M
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if not foot.is_finite() or farm.place_of(who) != ZonePresence.FARM or walkers.is_in_area(who) or walkers.is_riding(who):
		return false
	return foot.distance_to(spot_of(place)) <= (AiringCupboard.REACH if place == "crack" else TALK_M)


func place_problem(farm: Node, who: String, _stage: String, act: String, arg: Variant) -> String:
	var row: Dictionary = farm.side_state[ID]
	var place: String = place_for(row, act, arg) if offered(farm) else ""
	if place == "" or not is_at(farm, who, place):
		return SideCase.words("refused")
	if act == "answer":
		if (row.found & ALL_READ) != ALL_READ:
			return missing(row.found)
		if _last_farm == farm.get_instance_id() and Time.get_ticks_msec() - _last_ms < TOGETHER_MS and row.by != who:
			return line("together")
	return ""


## What E does for this quest where `who` stands: {at, verb, job}, or {}.
static func wanted(farm: Node, who: String) -> Dictionary:
	if not offered(farm):
		return {}
	var place: String = {"": "ferro", "asked": "crack", "found": "barometer", "measured": "barometer"}.get(farm.side_state[ID].stage, "")
	var foot: Vector2 = ClaimCase.foot_of(farm, who)
	if farm.side_state[ID].stage == "measured" and foot.distance_to(spot_of("dov")) <= OFFER_M:
		place = "dov"
	if place == "" or not is_at(farm, who, place):
		return {}
	var at: Vector2 = spot_of(place)
	if place == "crack":
		return {"at": at, "verb": line("verb_crowbar"), "job": "open"}
	if foot.distance_to(at) > OFFER_M:
		return {}
	if place == "barometer":
		return {"at": at, "verb": line("verb_barometer"), "job": "page"}
	if GroundfallCamp.person_near(foot) != place:
		return {}  # Somebody else stands nearer, and the tag names them.
	# The same words and name as the camp's own talk, so the prompt and the tag agree.
	return {"at": at, "verb": GroundfallCase.line("verb_talk") % GroundfallCase.line("people/" + place), "job": "talk"}


# --- The steps -----------------------------------------------------------------------

func step(farm: Node, row: Dictionary, _step: String) -> Dictionary:
	match row.stage:
		"":
			row.stage = "asked"
			return {"row": row, "line": greeting(GameClock.get_hour())}
		"asked":
			row.stage = "open"
			return {"row": row, "line": line("levered")}
	row.stage = "told"
	return {"row": row, "line": "%s\n%s" % [line("dov"), line("quade_" + VoteCase.ending_of(farm))]}


static func greeting(hour: float) -> String:
	return line("ferro_morning" if hour >= 6.0 and hour < 12.0 else "ferro_later")


static func reading(thing: int) -> String:
	match thing:
		WIND_READ: return line("wind") % [GAP_M2, WIND_MS]
		NOON_READ: return line("noon") % START_PA
		EVENING_READ: return line("evening") % END_PA
	return line("pulls" if thing == LUNG else "still")


func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == LUNG:
		row.stage = "found"
	return {"row": row, "line": reading(thing)}


static func missing(found: int) -> String:
	var out: Array[String] = []
	for thing: int in [WIND_READ, NOON_READ, EVENING_READ]:
		if not found & (1 << thing):
			out.append(line("missing_%d" % thing))
	return " ".join(out)


func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	if value >= room() - give() and value <= room() + give():
		return {"right": true, "stage": "measured", "line": right_line()}
	_last_farm = farm.get_instance_id()
	_last_ms = Time.get_ticks_msec()
	return {"right": false, "line": "", "hint": hint(value)}


static func right_line() -> String:
	return line("right") % [roundi(room() / PEOPLE), PEOPLE]


static func hint(value: float) -> String:
	if value >= 6900 and value <= 7500:
		return line("breath")
	if (value >= 22000 and value <= 24500) or (value >= 220 and value <= 245):
		return line("percent") % [START_PA - END_PA, START_PA]
	if value >= 124 and value <= 164:
		return line("zeros")
	return line("compare")


# --- The pages -----------------------------------------------------------------------

static func room_card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = []
	var page: Dictionary = {"title": line("title"), "lines": lines}
	if row.stage == "open":
		lines.append(line("strips"))
		page.action = &"side_read"
		page.choices = {}
		for gap: int in GAPS:
			if row.found & (1 << gap):
				lines.append(line("gap") % [gap + 1, reading(gap)])
			else:
				page.choices[gap] = line("hang") % (gap + 1)
		return page
	if row.stage == "found":
		lines.append(line("gap") % [LUNG + 1, reading(LUNG)])
	for thing: int in [WIND_READ, NOON_READ, EVENING_READ]:
		if row.found & (1 << thing):
			lines.append(reading(thing))
	if row.stage != "found":
		lines.append(right_line())
		lines.append(line("silk"))
		return page
	if not row.found & (1 << WIND_READ):
		page.action = &"side_read"
		page.choices = {WIND_READ: line("take_wind")}
		return page
	lines.append(line("question") if (row.found & ALL_READ) == ALL_READ else missing(row.found))
	# The hint cost an hour, so it is still there when the card is opened again.
	if row.value != 0.0:
		lines.append(hint(row.value))
	page.unit = "m³"
	return page


static func barometer_card(row: Dictionary) -> Dictionary:
	var lines: Array[String] = [line("diary")]
	var page: Dictionary = {"title": line("barometer"), "lines": lines, "action": &"side_read", "choices": {}}
	for thing: int in [NOON_READ, EVENING_READ]:
		if row.found & (1 << thing):
			lines.append(reading(thing))
		elif row.stage == "found":
			page.choices[thing] = line("take_%d" % thing)
	return page
