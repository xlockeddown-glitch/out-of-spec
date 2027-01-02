extends SideRules

const Lots := preload("res://scripts/world/empty_lots.gd")
const HINT := "Two pegs match the check. Pick the one that doesn't."
const CHANGED := "Someone already answered. Check the mailbox again."
const DOOR_HINT := "Lift the low side by exactly the gap. Match the two numbers."
const LAMP_HINT := "Find the gap between each bulb and the target. A gap of 2 lm or less works."
const BAND := 2
## The south lot has a ditch to cross. What is done there: a friend holds the end of the tape, somebody reads it,
## or one player hooks it on a peg and reads it alone. Then the long plank and the short one.
const SOUTH := "south_lot"
const HELD := 4
const READ := 5
const PEG := 6
const LONG := 7
const SHORT := 8
const MEASURED := 1 << READ | 1 << PEG
const DITCH := 1 << HELD | MEASURED | 1 << LONG | 1 << SHORT
var id: String

func stages() -> Array[String]:
	return ["picked", "pegs", "level", "carrying", "waiting", "home"]

func picks(_stage: String) -> Array[String]:
	var names: Array[String] = []
	names.assign(Lots.ROWS[id].people.keys())
	return names

func valid(row: Dictionary) -> bool:
	if id == SOUTH:  # A save from before the ditch keeps its pegs. Both may stand in one row.
		if row.stage == "picked" and row.found: return false
		row = row.merged({"found": int(row.found) & ~DITCH}, true)
	if row.pick == "" or int(row.found) & ~14 or row.found == 14:
		return false
	if row.wait_until < 1 or row.wait_until != floorf(row.wait_until):
		return false
	if row.stage == "picked":
		return row.found == 0 and row.value == 0
	if row.stage == "pegs":
		if row.found == 0: return row.value == 0
		return row.value in [1.0, 2.0, 3.0] and (int(row.found) & (1 << int(row.value))) != 0
	if Lots.ROWS[id].has("job"):
		return row.value in [1.0, 2.0, 3.0] and (int(row.found) & (1 << int(row.value))) == 0
	return true

func line(key: String) -> String:
	return DataManager.get_value(&"side_quests", "quests/" + id + "/" + key)

# The same seed gives different bad pegs on the two lots.
func readings(farm: Node) -> Array[int]:
	var lot: Dictionary = Lots.ROWS[id]
	if lot.has("job"):
		var rng := SideCase.seeded(farm, id, 0)
		var door := id == "east_lot"
		var aim := rng.randi_range(4, 12) if door else rng.randi_range(40, 70)
		var room := 0 if door else BAND
		var thin := aim - room - rng.randi_range(1, 3)
		var thick := aim + room + rng.randi_range(1, 3)
		var options: Array[int] = [thin, thick]
		if rng.randi() % 2: options.reverse()
		options.insert(rng.randi_range(0, 2), aim + rng.randi_range(-room, room))
		options.append(aim)
		return options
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
	if id == "far_south_lot":
		return {"open" if first else "play": "Build the " + Lots.ROWS[id].people[pick].name.to_lower(),
			"talk" if first else "serve": "Switch to the " + Lots.ROWS[id].people[other].name.to_lower()}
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
	if id == SOUTH:
		return "" if act == "read" and stage == "pegs" and _ready_for(farm, row, who, arg) else no
	if act == "answer" and stage == "pegs" and arg in [1.0, 2.0, 3.0]:
		return hint() if row.found & (1 << int(arg)) else ""
	return no

## Whoever holds the far end of the tape can't read it. A friend who walks off never stops the work.
func _ready_for(farm: Node, row: Dictionary, who: String, thing: int) -> bool:
	match thing:
		HELD: return not row.found & MEASURED
		READ: return row.found & 1 << HELD and row.by != who
		PEG: return farm.players_present().size() < 2 or (row.found & 1 << HELD and row.by == who)
		LONG: return row.found & MEASURED
		SHORT: return row.found & 1 << LONG
	return false

static func ditch_cm(farm: Node) -> int:
	var range_cm: Array = DataManager.get_value(&"side_quests", "south_lot/ditch_cm")
	return SideCase.seeded(farm, SOUTH, 0).randi_range(range_cm[0], range_cm[1])

func read(_farm: Node, row: Dictionary, thing: int) -> Dictionary:
	if thing == SHORT: row.stage = "level"
	return {"row": row, "line": line("done") if thing == SHORT else ""}

func _ditch(page: Dictionary, row: Dictionary) -> void:
	var tune: Dictionary = DataManager.get_value(&"side_quests", SOUTH)
	page.action = &"side_read"
	page.choices = {}
	if row.found & MEASURED:
		var second: bool = row.found & 1 << LONG
		var cm: float = tune.planks_cm[1 if second else 0]
		var wide := ditch_cm(GameState)
		page.lines.append(line("width").format({"cm": wide, "rest": int(tune.rest_cm)}))
		page.lines.append(line("short" if second else "long").format({"cm": int(cm)}))
		page.bench = {"id": "plank%d" % cm, "kind": "hold", "art": HandPictures.plank.bind(cm), "key": line("push"), "off_key": line("push_off"),
			"low": line("low"), "high": line("high"), "from": wide + tune.rest_cm, "to": cm - tune.rest_cm, "top": cm,
			"rate": tune.cm_per_s / cm, "read": SHORT if second else LONG}
	elif not row.found & 1 << HELD:
		page.lines.append(line("ditch"))
		if GameState.players_present().size() < 2: page.choices[PEG] = line("peg")
		else: page.choices[HELD] = line("hold")
	elif row.by == GameState.local_player_id:
		page.lines.append(line("holding"))
		page.choices[PEG] = line("peg_self")
	else:
		page.lines.append(line("held"))
		page.choices[READ] = line("read")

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

func hint() -> String:
	match id:
		"east_lot": return DOOR_HINT
		"far_south_lot": return LAMP_HINT
	return HINT

func judge(farm: Node, _row: Dictionary, value: float) -> Dictionary:
	var marks := readings(farm)
	var gap := absi(marks[int(value) - 1] - marks.back())
	var right := gap != 0
	if id == "east_lot": right = gap == 0
	if id == "far_south_lot": right = gap <= BAND
	return {"right": right, "line": "", "hint": hint(),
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
			lines.append(lot.job + "?" if lot.has("job") else line("start") if id == SOUTH else "Ready to level the ground?")
			page.choices = actions(row.pick)
		"pegs":
			if id == SOUTH:
				_ditch(page, row)
				return page
			var marks := readings(GameState)
			if lot.has("job"):
				page.title = lot.job
				if id == "east_lot":
					lines.append("The left side is %d mm low. Pick a wedge." % marks.back())
					page.gauge = {"lean": marks.back()}
				else:
					lines.append("Pick a bulb within %d lm of %d lm." % [BAND, marks.back()])
					page.gauge = {"target": marks.back(), "band": BAND}
			else:
				lines.append("A   %d cm     B   %d cm     C   %d cm     Check   %d cm" % marks)
				lines.append("Which peg is off?")
			if row.found: lines.append(hint())
			page.action = &"side_answer"
			page.choices = {}
			for n: int in range(1, 4):
				if not (row.found & (1 << n)):
					var label := "Peg " + "ABC"[n - 1]
					if id == "east_lot": label = "Wedge %s   %d mm" % ["ABC"[n - 1], marks[n - 1]]
					if id == "far_south_lot": label = "Bulb %s   %d lm" % ["ABC"[n - 1], marks[n - 1]]
					page.choices[float(n)] = label
		"level":
			if id == "east_lot" and not away: page.gauge = {"lean": 0}
			lines.append(person.ask)
			if away: page.choices = {"talk": person.take}
		"carrying":
			lines.append(line("return"))
			if not away: page.choices = {"serve": "Leave it in the mailbox"}
		"waiting":
			lines.append("Sleep and the builders will come." if GameClock.get_day_index() <= row.wait_until else "Step off the lot so the builders can start.")
		"home":
			lines.append("The builders are here." if id == "far_south_lot" else "Your neighbor is here.")
	return page
