class_name IceTapeTrialQuest
extends SideRules

const ID := "delphines_tape_trial"
const STAGES: Array[String] = ["listen", "compare", "boots", "kept"]
const TAPE_COUNT := 3
const SHEET := 100
const BOOTS := 200
const CONCLUSION := 500

static func line(key: String, facts: Dictionary = {}) -> String:
	return TunnelBench.line(ID, key).format(facts)

static func tune() -> Dictionary:
	return TunnelBench.tune(ID)

## Each sheet stores attempts and correct picks as two decimal digits, one sheet per player.
static func sheet(row: Dictionary, slot: int) -> int:
	var digits := int(row.value)
	@warning_ignore("integer_division")
	return digits % SHEET if slot == 0 else digits / SHEET

@warning_ignore("integer_division")
static func attempts(row: Dictionary, slot: int) -> int:
	return sheet(row, slot) / 10

static func slot_for(row: Dictionary, who: String) -> int:
	return int(who != row.by)

static func answer_for(slot: int, round_index: int, tape: int, boots: bool) -> int:
	return (BOOTS if boots else 0) + slot * SHEET + round_index * TAPE_COUNT + tape

## The two microphones record the same source. The blind test models no audible difference.
## The boot trial uses a distinct sound in the odd clip so the player can validate the test.
static func tapes(farm: Node, day: int, round_index: int, boots: bool) -> Dictionary:
	var rng := SideCase.seeded(farm, ID, day * CONCLUSION + round_index + (BOOTS if boots else 0))
	var sources: Array = tune().sources
	var ordinary: int = posmod(day + round_index, sources.size())
	var odd := rng.randi_range(0, TAPE_COUNT - 1)
	var clips: Array[int] = [ordinary, ordinary, ordinary]
	if boots:
		clips[odd] = sources.size()
	return {"clips": clips, "odd": odd, "day": day, "round": round_index}

func stages() -> Array[String]:
	return STAGES

func mended(row: Dictionary) -> void:
	row.value = float(clampi(int(row.value), 0, SHEET * SHEET - 1))

func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not TunnelBench.in_reach(farm, who, ID):
		return line("near")
	var row: Dictionary = farm.side_state[ID]
	var slot := slot_for(row, who)
	if act == "step":
		if stage == "" and arg == "talk":
			return ""
		if arg == "open" and stage == "listen" and attempts(row, slot) == int(tune().rounds):
			return ""
		return no
	if act != "answer":
		return no
	if stage == "compare":
		if arg not in [float(CONCLUSION), float(CONCLUSION + 1), float(CONCLUSION + 2)]:
			return no
		return line("wrong") if int(row.found) & (1 << (int(arg) - CONCLUSION)) else ""
	if stage not in ["listen", "boots"]:
		return no
	var boots: bool = stage == "boots"
	var round_index := attempts(row, slot)
	var first := answer_for(slot, round_index, 0, boots)
	if arg in [float(first), float(first + 1), float(first + 2)] \
			and round_index < int(tune().boot_rounds if boots else tune().rounds):
		return ""
	return no

func step(_farm: Node, row: Dictionary, _task: String) -> Dictionary:
	if row.stage == "listen":
		row.stage = "compare"
		return {"row": row, "by": row.by, "line": ""}
	row.stage = "listen"
	row.wait_until = float(GameClock.get_day_index())
	return {"row": row, "line": line("listen")}

func costs(value: float) -> bool:
	return value >= CONCLUSION

func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var arg := int(value)
	if arg >= CONCLUSION:
		if arg == CONCLUSION:
			return {"right": true, "stage": "boots", "value": 0.0, "by": row.by, "found": 0, "line": line("boots")}
		return {"right": false, "value": row.value, "by": row.by, "hint_bit": 1 << (arg - CONCLUSION),
			"line": "", "hint": line("wrong")}
	var boots: bool = row.stage == "boots"
	var slot := int(arg - (BOOTS if boots else 0) >= SHEET)
	var round_index := attempts(row, slot)
	var deck := tapes(farm, int(row.wait_until), round_index, boots)
	var right := arg - answer_for(slot, round_index, 0, boots) == int(deck.odd)
	var score := sheet(row, slot) % 10 + int(right)
	var total := int(row.value) + (10 + int(right)) * (SHEET if slot == 1 else 1)
	var done: bool = boots and round_index + 1 == int(tune().boot_rounds)
	if done and score < int(tune().boot_min):
		total -= (sheet(row, slot) + 10 + int(right)) * (SHEET if slot == 1 else 1)
		return {"right": true, "stage": row.stage, "value": float(total), "by": row.by, "line": line("boot_retry")}
	return {"right": true, "stage": "kept" if done else row.stage, "value": float(total), "by": row.by,
		"line": line("thanks", boot_score(score)) if done else ""}

static func boot_score(score: int) -> Dictionary:
	return {"score": SP811.integer(score), "rounds": SP811.integer(tune().boot_rounds)}

static func card(row: Dictionary) -> Dictionary:
	var stage: String = row.stage
	var page := {"title": line("title"), "lines": [], "choices": {}, "in_person": true, "columns": 3, "extra": {}}
	var d := tune()
	if stage == "":
		page.lines = [line("intro"), line("ask")]
		page.action = &"side_step"
		page.choices["talk"] = line("start")
		return page
	var slot := slot_for(row, GameState.local_player_id)
	var round_index := attempts(row, slot)
	var boots: bool = stage == "boots"
	if stage == "compare" or stage == "listen" and round_index == int(d.rounds):
		page.lines = [line("chance", {"expected": SP811.integer(d.rounds / float(TAPE_COUNT)), "rounds": SP811.integer(d.rounds)})]
		for player_slot: int in 2:
			if attempts(row, player_slot) == int(d.rounds):
				var key := "yours" if player_slot == slot else "theirs"
				# There are two sheets. With three or four players, everyone but the one who started shares the second.
				if player_slot == 1 and GameState.players_present().size() > 2:
					key = "shared"
				page.lines.append(line(key, {"score": SP811.integer(sheet(row, player_slot) % 10)}))
		if stage == "listen":
			if GameState.players_present().size() > 1 and attempts(row, 1 - slot) < int(d.rounds):
				page.lines.append(line("compare"))
			page.action = &"side_step"
			page.choices["open"] = line("conclude")
		else:
			page.columns = 1
			page.lines.append(line("question"))
			page.action = &"side_answer"
			for i: int in TAPE_COUNT:
				if (int(row.found) & (1 << i)) == 0:
					page.choices[float(CONCLUSION + i)] = line(["unclear", "new_wins", "old_wins"][i])
		return page
	var day := GameClock.get_day_index() if stage == "kept" else int(row.wait_until)
	var deck := tapes(GameState, day, 0 if stage == "kept" else round_index, boots or stage == "kept")
	page.station = deck
	if stage == "kept":
		page.lines = [line("daily")]
		for i: int in TAPE_COUNT:
			page.extra[line("guess", {"n": SP811.integer(i + 1)})] = _daily_guess.bind(i)
		return page
	page.lines = [line("boots" if boots else "listen"),
		line("round", {"n": SP811.integer(round_index + 1), "rounds": SP811.integer(d.boot_rounds if boots else d.rounds)})]
	page.action = &"side_answer"
	page.cost = false
	for i: int in TAPE_COUNT:
		page.choices[float(answer_for(slot, round_index, i, boots))] = line("guess", {"n": SP811.integer(i + 1)})
	return page

static func _daily_guess(ui: SideCardUI, pick: int) -> void:
	var deck := tapes(GameState, GameClock.get_day_index(), 0, true)
	ui._shell.note.text = line("daily_right" if pick == int(deck.odd) else "daily_try")
