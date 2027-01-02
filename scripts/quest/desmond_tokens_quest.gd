class_name DesmondTokensQuest
extends SideRules
## The nine pan positions are ternary digits in value. The next digits store both
## results and whether the pans still show the last weighing. Found holds the
## round and, after the quest, the number of the token on the noticeboard.

const ID := "one_of_the_nine_is_light"
const NPC := "desmond"
const STAGES: Array[String] = ["weigh_one", "weigh_two", "guess", "done", "practice_one", "practice_two", "practice_guess"]
const FINISH: Array[String] = ["done", "practice_one", "practice_two", "practice_guess"]
const TOKENS := 9
const PLACES: Array[int] = [1, 3, 9, 27, 81, 243, 729, 2187, 6561]
const LAYOUT_BASE := 19683
const SHOW_TILT := 16
const RETRY := 32
const ROUND_WRAP := 99
const GUESS := 100
const PRACTICE_GUESS := 110
const CLEAR := 200
const WEIGH := 1000


static func line(key: String, more: Dictionary = {}) -> String:
	return NearlyQuest.words_of(ID, key, more)


static func tune() -> Dictionary:
	return DataManager.get_value(&"side_quests", "desmond_tokens")


func stages() -> Array[String]:
	return STAGES


static func near(farm: Node, who: String) -> bool:
	return not ChanceTalk.busy(farm, NPC) and not farm.is_camping(who) and not farm._in_transit.has(who) \
		and UmbraTalk.reach_problem(farm, who, NPC) == ""


static func kept(row: Dictionary) -> int:
	return int(row.found) % 10


static func light(farm: Node, row: Dictionary) -> int:
	@warning_ignore("integer_division")
	var attempt: int = int(row.found) / 10
	var rng := SideCase.seeded(farm, ID, 0)
	var order: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9]
	for i: int in range(TOKENS - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: int = order[i]
		order[i] = order[j]
		order[j] = swap
	return order[attempt % TOKENS]


static func layout(row: Dictionary) -> int:
	return int(row.value) % LAYOUT_BASE


static func pan(positions: int, token: int) -> int:
	@warning_ignore("integer_division")
	return (positions / PLACES[token - 1]) % 3


static func move_arg(positions: int, token: int) -> int:
	return 3 * token + pan(positions, token)


static func lean(positions: int, odd: int) -> int:
	var data := tune()
	var difference: int = 0
	for token: int in range(1, TOKENS + 1):
		var side := pan(positions, token)
		if side != 0:
			var grams: int = int(data.normal_g) - (int(data.lighter_by_g) if token == odd else 0)
			difference += grams if side == 2 else -grams
	return signi(difference)


static func records(row: Dictionary) -> int:
	@warning_ignore("integer_division")
	return int(row.value) / LAYOUT_BASE


static func result_of(row: Dictionary, second: bool) -> int:
	if records(row) >= RETRY:
		return -2
	@warning_ignore("integer_division")
	var code: int = (records(row) / 4) % 4 if second else records(row) % 4
	return code - 2


static func shown_tilt(row: Dictionary) -> int:
	if not (records(row) & SHOW_TILT):
		return 0
	return result_of(row, row.stage in ["guess", "practice_guess"])


static func report(tilt: int) -> String:
	match tilt:
		-1: return line("left_low")
		0: return line("even")
		1: return line("right_low")
	return ""


static func practice(row: Dictionary) -> bool:
	return row.stage in FINISH


func place_problem(farm: Node, who: String, stage: String, act: String, arg: Variant) -> String:
	var no := SideCase.words("refused")
	if not (NearlyQuest.offers(farm, ID) or QuestEngine.is_done(farm, ID)) or not near(farm, who):
		return no
	if stage in ["", "done"]:
		var task: String = "talk" if stage == "" else "play"
		return "" if act == "step" and arg == task else no
	if act != "answer" or arg != floorf(arg):
		return no
	if stage in ["guess", "practice_guess"]:
		var base: int = PRACTICE_GUESS if stage == "practice_guess" else GUESS
		return "" if int(arg) > base and int(arg) <= base + TOKENS else no
	var positions := layout(farm.side_state[ID])
	if arg == WEIGH + positions or arg == CLEAR:
		return ""
	for token: int in range(1, TOKENS + 1):
		if arg == move_arg(positions, token):
			return ""
	return no


static func new_round(row: Dictionary) -> int:
	@warning_ignore("integer_division")
	var attempt: int = int(row.found) / 10
	return ((attempt + 1) % ROUND_WRAP) * 10 + kept(row)


func step(_farm: Node, row: Dictionary, task: String) -> Dictionary:
	if task == "play":
		row.found = new_round(row)
	row.stage = "practice_one" if task == "play" else "weigh_one"
	row.value = 0
	return {"row": row, "line": ""}


func costs(value: float) -> bool:
	return value > GUESS and value <= GUESS + TOKENS


func judge(farm: Node, row: Dictionary, value: float) -> Dictionary:
	var arg := int(value)
	var stage: String = row.stage
	var odd := light(farm, row)
	if stage in ["guess", "practice_guess"]:
		var playing := practice(row)
		if arg - (PRACTICE_GUESS if playing else GUESS) == odd:
			return {"right": true, "stage": "done", "found": row.found if playing else row.found + odd,
				"value": 0, "line": line("played" if playing else "thanks", {"token": SP811.integer(odd)})}
		var message := line("practice_miss" if playing else "miss", {"token": SP811.integer(odd)})
		return {"right": playing, "stage": "practice_one", "retry_stage": "weigh_one",
			"value": LAYOUT_BASE * (RETRY + odd), "found": new_round(row), "line": message}
	var positions := layout(row)
	var notes: int = records(row) & (SHOW_TILT - 1) if records(row) < RETRY else 0
	var message: String = ""
	if arg == WEIGH + positions:
		var tilt := lean(positions, odd)
		var first: bool = stage in ["weigh_one", "practice_one"]
		notes += (tilt + 2) * (1 if first else 4) + SHOW_TILT
		message = report(tilt)
		stage = STAGES[STAGES.find(stage) + 1]
	elif arg == CLEAR:
		positions = 0
	else:
		@warning_ignore("integer_division")
		var token: int = arg / 3
		var before: int = arg % 3
		positions += ((before + 1) % 3 - before) * PLACES[token - 1]
	return {"right": true, "stage": stage, "value": positions + LAYOUT_BASE * notes, "line": message}


static func card(row: Dictionary) -> Dictionary:
	var page := {"title": line("title"), "lines": [], "choices": {}, "action": &"side_answer",
		"again": line("other_talk"), "again_action": other_talk, "cost": row.stage == "guess"}
	match str(row.stage):
		"":
			var minutes: int = int(tune().minutes)
			page.lines = [line("intro"), line("ask", {"each": SP811.integer(minutes), "total": SP811.integer(2 * minutes)})]
			page.action = &"side_step"
			page.choices["talk"] = line("start")
		"weigh_one", "weigh_two", "practice_one", "practice_two":
			page.lines = [line("move")]
			var last := records(row)
			if last >= RETRY:
				page.lines.push_front(line("practice_miss" if practice(row) else "miss", {"token": SP811.integer(last - RETRY)}))
			if row.stage in ["weigh_two", "practice_two"]:
				page.lines.append(line("second"))
			var positions := layout(row)
			var names: Array[String] = [line("tray"), line("left_pan"), line("right_pan")]
			page.columns = 3
			for token: int in range(1, TOKENS + 1):
				page.choices[float(move_arg(positions, token))] = line("where", {
					"token": SP811.integer(token), "pan": names[pan(positions, token)]})
			page.choices[float(WEIGH + positions)] = line("weigh")
			page.choices[float(CLEAR)] = line("clear")
		"guess", "practice_guess":
			page.lines = [line("guess")]
			page.columns = 3
			var base := PRACTICE_GUESS if practice(row) else GUESS
			for token: int in range(1, TOKENS + 1):
				page.choices[float(base + token)] = SP811.integer(token)
		"done":
			page.lines = [line("method"), line("after")]
			page.action = &"side_step"
			page.choices["play"] = line("play")
	return page


static func other_talk(page: SideCardUI) -> void:
	var from: Variant = page.get_parent()
	page.tree_exited.connect(func() -> void:
		if is_instance_valid(from) and from.is_inside_tree() and not QuestsUI.other_panel_open(from.get_tree()):
			ConversationUI.open_for(from, NPC), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	page.queue_free()


static func open(from: Node) -> bool:
	if QuestsUI.other_panel_open(from.get_tree()) or not near(GameState, GameState.local_player_id) \
			or not (NearlyQuest.offers(GameState, ID) or QuestEngine.is_done(GameState, ID)):
		return false
	SideCardUI.open_for(from, ID, card)
	return true
