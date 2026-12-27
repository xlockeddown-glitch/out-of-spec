extends SideRules

const Lots := preload("res://scripts/world/empty_lots.gd")
const HINT := "Two pegs match the check. Pick the one that doesn't."
const CHANGED := "Someone already answered. Check the mailbox again."
var id: String

func stages() -> Array[String]:
	return ["picked", "pegs", "level", "carrying", "waiting", "home"]

func picks(_stage: String) -> Array[String]:
	var names: Array[String] = []
	names.assign(Lots.ROWS[id].people.keys())
	return names

func valid(row: Dictionary) -> bool:
	if row.pick == "" or int(row.found) & ~14 or row.found == 14:
		return false
	if row.wait_until < 1 or row.wait_until != floorf(row.wait_until):
		return false
	if row.stage == "picked":
		return row.found == 0 and row.value == 0
	if row.stage == "pegs":
		if row.found == 0: return row.value == 0
		return row.value in [1.0, 2.0, 3.0] and (int(row.found) & (1 << int(row.value))) != 0
	return true

func line(key: String) -> String:
	return DataManager.get_value(&"side_quests", "quests/" + id + "/" + key)

# The same seed gives different bad pegs on the two lots.
func readings(farm: Node) -> Array[int]:
	var lot: Dictionary = Lots.ROWS[id]
	var check: int = lot.check + SideCase.seeded(farm, id, 0).randi_range(0, 5)
	var marks: Array[int] = [check, check, check, check]
	marks[posmod(farm.world_seed + lot.offset, 3)] += lot.error
	return marks

func near(farm: Node, who: String, at: Vector2, reach: float) -> bool:
	var walkers: Node = farm._walkers()
	return walkers.is_out_on_farm(who) and not walkers.is_in_area(who) and not walkers.is_riding(who) \
		and farm.place_of(who) == ZonePresence.FARM and ClaimCase.foot_of(farm, who).distance_to(at) <= reach

# Name the choice the player saw. A stale press cannot confirm a friend's replacement.
func actions(pick: String) -> Dictionary:
	var names := picks("picked")
	var first: bool = names.front() == pick
	var other: String = names.back() if first else names.front()
	return {"open" if first else "play": "Start work for " + Lots.ROWS[id].people[pick].name,
		"talk" if first else "serve": "Switch to " + Lots.ROWS[id].people[other].name}

## Whether the quest's own gates (data/quests.json) hold now.
func open_by_gates(farm: Node) -> bool:
	var quest: Dictionary = DataManager.get_record(QuestEngine.TABLE, id, QuestEngine.SECTION)
	return QuestEngine.gates_hold(farm, quest.get("gates", {}), farm.players_present())

## Whether this lot's quest is open: offered, not finished and past its gates.
func open_now(farm: Node) -> bool:
	return farm.quest_state.has(id) and not QuestEngine.is_done(farm, id) and open_by_gates(farm)

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not open_now(farm):
		return no
	var row: Dictionary = farm.side_state[id]
	var at: Vector2 = Lots.ROWS[id].errand if stage == "level" else Lots.mailbox(id)
	if not near(farm, who, at, HillQuests.TALK_M): return no
	if act == "choose":
		return "" if stage == "" else CHANGED
	if act == "step":
		if stage == "picked": return "" if actions(row.pick).has(arg) else CHANGED
		if (stage == "level" and arg == "talk") or (stage == "carrying" and arg == "serve"): return ""
	if act == "answer" and stage == "pegs" and arg in [1.0, 2.0, 3.0]:
		return HINT if row.found & (1 << int(arg)) else ""
	return no

func choose(_farm: Node, row: Dictionary, _pick: String) -> Dictionary:
	row.stage = "picked"
	return {"row": row, "line": ""}

func step(_farm: Node, row: Dictionary, job: String) -> Dictionary:
	match row.stage:
		"picked":
			if job in ["open", "play"]:
				row.stage = "pegs"
			else:
				var names := picks(row.stage)
				names.erase(row.pick)
				row.pick = names.front()
		"level":
			row.stage = "carrying"
		"carrying":
			row.stage = "waiting"
			row.wait_until = float(GameClock.get_day_index())
	return {"row": row, "line": ""}

func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	var marks := readings(farm)
	return {"right": marks[int(value) - 1] != marks.back(), "line": "", "hint": HINT,
		"stage": "level", "hint_bit": 1 << int(value)}

func card(row: Dictionary, away: bool) -> Dictionary:
	var lot: Dictionary = Lots.ROWS[id]
	var lines: Array[String] = []
	var page := {"title": line("title"), "lines": lines, "again": "Read again", "action": &"side_step"}
	if not away and row.stage != "home":
		page.notice = Lots.obstruction(GameState, id)
		if page.notice == "": page.notice = Lots.parked(GameState, id)
	if row.stage == "":
		page.action = &"side_choose"
		page.choices = {"later": "Decide later"}
		for key: String in lot.people:
			lines.append(lot.people[key].letter)
			page.choices[key] = lot.people[key].name
		lines.append("You can switch until you start work.")
		return page
	var person: Dictionary = lot.people[row.pick]
	page.title = person.name
	match row.stage:
		"picked":
			lines.append(person.letter)
			lines.append("Ready to level the ground?")
			page.choices = actions(row.pick)
		"pegs":
			var marks := readings(GameState)
			lines.append("A   %d cm     B   %d cm     C   %d cm     Check   %d cm" % marks)
			lines.append("Which peg is off? A mistake takes 60 min.")
			if row.found: lines.append(HINT)
			page.action = &"side_answer"
			page.choices = {}
			for n: int in range(1, 4):
				if not (row.found & (1 << n)):
					page.choices[float(n)] = "Peg " + "ABC"[n - 1]
		"level":
			lines.append(person.ask)
			if away: page.choices = {"talk": person.take}
		"carrying":
			lines.append(line("return"))
			if not away: page.choices = {"serve": "Leave it in the mailbox"}
		"waiting":
			lines.append("Sleep and the builders will come." if GameClock.get_day_index() <= row.wait_until else "Step outside the string for the builders.")
		"home":
			lines.append("Your neighbor is here.")
	return page
