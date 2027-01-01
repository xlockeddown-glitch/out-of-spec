class_name SilverBowlQuest
extends SideRules

const ID := "the_soup_is_never_hot"
const STAGES: Array[String] = ["asked", "pointed", "taped", "dipped", "why", "off", "served"]
const PICKS: Array[String] = ["sorry", "more", "note"]
const WALL := 3
# More things from the same warming shelf. The first two shine like the bowl, and the last two are dull.
const SPOON := 5
const TEAPOT := 6
const CROCK := 7
const CUP := 8
const HAND := 9
const THINGS: Dictionary[int, String] = {0: "bowl", SPOON: "spoon", TEAPOT: "teapot", CROCK: "crock", CUP: "cup"}
const HINT := 1 << 4
# Keep late multiple-choice answers out of the temperature question.
const COLD := -1.0
const REFLECT := -2.0
const FAULT := -3.0
const ZERO_C_K := 273.15

static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "silver_bowl")

static func pointed(emissivity: float) -> int:
	var data := tune()
	var room := pow(data.room_c + ZERO_C_K, 4)
	var bowl := pow(data.soup_c + ZERO_C_K, 4)
	return roundi(pow(lerpf(room, bowl, emissivity), 0.25) - ZERO_C_K)

static func gap() -> int:
	return roundi(tune().soup_c) - pointed(tune().silver)

static func shiny(thing: int) -> bool:
	return thing not in [CROCK, CUP]

static func tried_all(found: int) -> bool:
	return THINGS.keys().all(func(thing: int) -> bool: return found & (1 << thing))

static func friend_here(farm: Node, who: String) -> bool:
	return farm.players_present().any(func(other: String) -> bool: return other != who and by_philippa(farm, other))

static func by_philippa(farm: Node, who: String) -> bool:
	var pose: Array = farm._walkers().area_poses(QuietHouse.ID).get(who, [])
	var chair := WalkArea.get_area(QuietHouse.ID).cell_to_world(QuietHouse.CELLS.philippa)
	return not pose.is_empty() and CoopWalkers.spot(pose).distance_to(chair) <= WalkArea.REACH_M + 0.5

static func line(key: String) -> String:
	var words: String = DataManager.get_value(&"side_quests", "quests/" + ID + "/" + key)
	if not words.contains("{"):
		return words
	var data := tune()
	return words.format({"silver": SP811.integer(pointed(data.silver)), "tape": SP811.integer(pointed(data.tape)),
		"dull": SP811.integer(pointed(data.tape)), "soup": SP811.number(data.soup_c, 0), "room": SP811.number(data.room_c, 0), "gap": SP811.integer(gap())})

func stages() -> Array[String]:
	return STAGES

func picks(stage: String) -> Array[String]:
	return PICKS if stage in ["off", "served"] else []

static func offered(farm: Node) -> bool:
	return farm.quest_state.has(ID) and not QuestEngine.is_done(farm, ID) and QuestEngine.is_done(farm, WatchesQuest.ID) \
		and farm.quiet_state.get("fed", false) and not BedsCase.is_night(farm.quiet_state) and not WatchesQuest.philippa_in_garden(farm)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if WatchesQuest.philippa_in_garden(farm):
		return WatchesQuest.line("away")
	if not offered(farm) or farm.is_camping(who) or farm._in_transit.has(who) or QuietCase.inside_problem(farm, who) != "":
		return no
	if not by_philippa(farm, who):
		return no
	match stage:
		"": return "" if act == "step" and arg == "talk" else no
		"asked", "pointed", "taped":
			if act != "read":
				return no
			var felt: bool = farm.side_state[ID].found & (1 << HAND)
			if (arg == WALL and stage != "taped") or (arg in THINGS and stage == "asked") or (arg == HAND and stage == "pointed") \
					or (arg == 1 and stage == "pointed" and felt) or (arg == 2 and stage == "taped"):
				return ""
		"dipped", "why":
			if act == "answer" and (arg in [COLD, REFLECT, FAULT]) == (stage == "dipped"):
				var row: Dictionary = farm.side_state[ID]
				return hint(stage, arg) if row.found & HINT and row.value == arg else ""
			if act == "answer" and stage == "why":
				return hint(stage, arg)  # A typed -1, -2 or -3 looks like one of the earlier choices.
		"off": return "" if act == "choose" and arg in PICKS else no
	return no

func step(_farm: Node, row: Dictionary, _job: String) -> Dictionary:
	row.stage = "asked"
	return {"row": row, "line": line("book")}

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == WALL:
		return {"row": row, "line": line("room")}
	if thing == HAND:
		return {"row": row, "line": line("warm")}
	if thing in THINGS:
		if tried_all(row.found):
			row.stage = "pointed"
			return {"row": row, "line": line("good")}
		return {"row": row, "line": line("read_" + THINGS[thing])}
	row.stage = STAGES[thing + 1]
	return {"row": row, "line": line("strip" if thing == 1 else "soup")}

static func hint(stage: String, value: float) -> String:
	if stage == "why":
		return line("subtract")
	return line("same" if value == COLD else "works")

func judge(_farm: Node, row: Dictionary, value: float) -> Dictionary:
	var why: bool = row.stage == "dipped"
	var right: bool = value == REFLECT if why else absf(value - gap()) <= tune().tolerance_c
	if not right:
		return {"right": false, "line": "", "hint": hint(row.stage, value), "hint_bit": HINT}
	return {"right": true, "stage": "why" if why else "off", "line": line("rays" if why else "tell"), "found": row.found & ~HINT}

func choose(_farm: Node, row: Dictionary, pick: String) -> Dictionary:
	row.stage = "served"
	return {"row": row, "line": line("end_" + pick)}

static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "again": line("chat"), "again_action": WhichWinterQuest._chat}
	match row.stage:
		"":
			page.lines = [line("intro")]
			page.action = &"side_step"
			page.choices["talk"] = line("ask")
		"asked", "pointed":
			var first: bool = row.stage == "asked"
			page.action = &"side_read"
			if first or tried_all(row.found):  # An older book went on after the bowl alone.
				page.bench = {"id": "table%d" % row.found, "art": HandPictures.supper.bind(row.found), "tall": 104}
			if first:
				page.columns = 3
				page.lines = [line("book" if row.found & ~(1 << WALL) == 0 else "try"), line("cook"), line("aim")]
				for thing: int in THINGS:
					if not row.found & (1 << thing):
						page.choices[thing] = line(THINGS[thing])
			elif row.found & (1 << HAND):
				page.lines = [line("warm")]
				page.choices[1] = line("tape")
			else:
				var me: String = GameState.local_player_id
				var free: bool = row.by != me and friend_here(GameState, me)
				page.lines = [line("good" if tried_all(row.found) else "steam"), line("feel")]
				page.choices[HAND] = line("hand" if free else "ask_hand")
				page.notice = ""  # Look again twice a second, because a friend can walk up or away.
			if row.found & (1 << WALL):
				page.lines.append(line("room"))
			else:
				page.choices[WALL] = line("bare_wall" if first else "wall")
		"taped":
			page.lines = [line("strip")]
			page.action = &"side_read"
			page.choices[2] = line("dip")
		"dipped":
			page.lines = [line("soup"), line("question")]
			page.action = &"side_answer"
			page.choices = {COLD: line("cold"), REFLECT: line("reflect"), FAULT: line("fault")}
		"why":
			page.lines = [line("rays"), line("difference")]
			page.unit = "°C"
		"off":
			page.lines = [line("tell")]
			for pick: String in PICKS:
				page.choices[pick] = line(pick)
		"served":
			page.lines = [line("end_" + row.pick), line("reply_" + row.pick)]
	page.cost = page.has("unit") or page.get("action") == &"side_answer"
	if row.found & HINT:
		page.explanation = hint(row.stage, row.value)
		page.lines.append(page.explanation)
	return page
