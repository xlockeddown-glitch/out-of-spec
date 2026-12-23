class_name HullabalooCase
extends RefCounted
## The Hullabaloo Run: a shared story, with fixed bench readings and no finds or Boasts.

const TABLE: StringName = &"hullabaloo_run"
const QUESTS: Array[String] = ["free_trip", "as_advertised", "four_decimals"]
const STAGES: Array[String] = ["", "offered", "landed", "met_bunting", "met_otto", "sampled", "read_two", "solved", "told_fizz", "three_boxes", "scale_done", "clock_done", "gray_done", "shelved"]
const PIECES: Array[String] = ["whisperer", "scale", "clock", "gray"]


static func clean() -> Dictionary:
	return { "stage": "", "clock_done": false }


static func stage(state: Dictionary) -> String:
	return str(state.get("stage", ""))


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func piece(id: String) -> Dictionary:
	return DataManager.get_value(TABLE, "pieces/" + id, {})


static func notice(farm: Node) -> void:
	if FarmCommands.guest or stage(farm.hullabaloo_state) not in ["", "offered"]:
		return
	if farm.has_reached(Shuttle.HULLABALOO):
		_set_stage(farm, "landed")
	elif stage(farm.hullabaloo_state) == "" and farm.hullabaloo_voucher != Hullabaloo.NONE and farm.has_reached(Shuttle.PHOBOS):
		_set_stage(farm, "offered")


static func _set_stage(farm: Node, next: String) -> void:
	farm.hullabaloo_state["stage"] = next
	farm.hullabaloo_changed.emit()


## Who has the next quest conversation, and what they say at this shared stage.
## A blank speaker means the next action is at the bench, shuttle or shelf.
static func conversation(state: Dictionary) -> Dictionary:
	var now: String = stage(state)
	var speaker: String = str({ "landed": "bunting", "met_bunting": "otto", "met_otto": "fizz", "solved": "fizz", "told_fizz": "otto" }.get(now, ""))
	return { "speaker": speaker, "text": talk_line(state, speaker) if speaker != "" else "" }


## A character's current story line, including bench guidance while their quest is in progress.
static func talk_line(state: Dictionary, speaker: String) -> String:
	if speaker in ["fizz", "otto"]:
		return str(DataManager.get_value(StringName("character_" + speaker), "stages/" + stage(state), ""))
	return line(speaker + "_" + stage(state))


## The box and bench view for a fixed quest gadget: includes all CurioCase.shown keys.
static func shown(id: String) -> Dictionary:
	var gadget: Dictionary = piece(id)
	if gadget.is_empty():
		return {}
	var row: Dictionary = CurioCase.shown_piece(gadget)
	row.merge({ "id": id, "name": gadget["name"], "kind_name": CurioCase.kind(gadget["kind"])["name"],
		"claim": _claim_words(gadget), "color": Color.html(gadget["color"]) })
	return row


static func _claim_words(gadget: Dictionary) -> String:
	return str(gadget["claim_words"]) % SP811.number(gadget["claim"], int(CurioCase.kind(gadget["kind"])["decimals"]))


## The gadgets currently waiting at the bench, with the same reading fields as CurioCase.shown.
## Only the Whisperer needs a separate two-bath action before its answer can be entered.
static func waiting(state: Dictionary) -> Array[Dictionary]:
	var ids: Array[String] = []
	match stage(state):
		"sampled", "read_two":
			ids.append("whisperer")
		"three_boxes":
			ids.append("scale")
			if not state["clock_done"]:
				ids.append("clock")
		"scale_done":
			ids.append("clock")
		"clock_done":
			ids.append("gray")
	var out: Array[Dictionary] = []
	for id: String in ids:
		out.append(shown(id))
	return out


static func verdict(id: String) -> Dictionary:
	var gadget: Dictionary = piece(id)
	var kind_id: String = gadget["kind"]
	var solved: Dictionary = CurioCase.solve(kind_id, gadget["readings"], gadget["claim"])
	var lives: bool = solved["lives_up"]
	var stamp: String = CurioCase.line("truth" if lives else "out")
	var decimals: int = int(CurioCase.kind(kind_id)["decimals"])
	var parts: Array = [stamp, _claim_words(gadget), SP811.number(solved["measured"], decimals + 1), CurioCase.kind(kind_id)["unit"]]
	var words: String = CurioCase.line("verdict_lives") % parts if lives else CurioCase.line("verdict_misses") % (parts + [SP811.number(solved["miss"], 2)])
	if gadget.has("verdict"):
		words += " " + str(gadget["verdict"]) % SP811.number(solved["answer"], decimals)
	return { "lives_up": lives, "stamp": stamp, "measured": solved["measured"], "miss": solved["miss"], "text": words }


## The fixed quest place beside the regular Brag Shelf. Empty until the stamp is pinned.
static func shelf(state: Dictionary) -> Dictionary:
	if stage(state) != "shelved":
		return {}
	var row: Dictionary = shown("gray")
	row.merge(verdict("gray"), true)  # Its "text" is the verdict, not the bench question.
	return row


static func _guard(farm: Node, who: String) -> String:
	if FarmCommands.guest:
		return CurioCase.line("host_only")
	if who == farm.MANAGER_ID or farm.robots.has(who) or farm.place_of(who) != Shuttle.HULLABALOO:
		return CurioCase.line("not_here")
	return ""


static func talk(farm: Node, speaker: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	if speaker not in ["bunting", "fizz", "otto"]:
		return line("not_ready")
	notice(farm)
	var now: String = stage(farm.hullabaloo_state)
	var said: String = talk_line(farm.hullabaloo_state, speaker)
	if speaker == conversation(farm.hullabaloo_state)["speaker"] and speaker != "":
		_set_stage(farm, STAGES[STAGES.find(now) + 1])
		farm.hullabaloo_quests()
	return said if said != "" else line("not_ready")


static func take(farm: Node, id: String, who: String) -> String:
	var why: String = _guard(farm, who)
	if why != "":
		return why
	var now: String = stage(farm.hullabaloo_state)
	if id == "whisperer" and now == "sampled":
		_set_stage(farm, "read_two")
	elif id == "shelf" and now == "gray_done":
		_set_stage(farm, "shelved")
	else:
		return line("not_ready")
	farm.hullabaloo_quests()
	return ""


static func _refused(reason: String) -> Dictionary:
	return { "ok": false, "refused": true, "reason": reason }


static func test_piece(farm: Node, id: String, test_id: String, answer: float, who: String) -> Dictionary:
	var why: String = _guard(farm, who)
	if why != "":
		return _refused(why)
	var state: Dictionary = farm.hullabaloo_state
	var now: String = stage(state)
	if id == "gray" and now in ["three_boxes", "scale_done"]:
		return _refused(line("open_last"))
	if not waiting(state).any(func(row: Dictionary) -> bool: return row["id"] == id) or now == "sampled":
		return _refused(line("not_ready"))
	var gadget: Dictionary = piece(id)
	if test_id != CurioCase.kind(gadget["kind"])["test"]:
		return _refused(CurioCase.line("no_test"))
	if not is_finite(answer):
		return _refused(CurioCase.line("not_a_number"))
	# Asked before the answer is judged, so a full evening gives nothing away.
	var days: float = float(DataManager.get_value(TABLE, "wrong_minutes", 60)) / 1440.0
	if GameClock.waits_within(days):
		return _refused(farm.NO_TIME_TONIGHT)
	var judged: Dictionary = CurioCase.judge(gadget, answer)
	if not judged["right"]:
		if judged["mistake"] != "":
			judged["hint"] += " " + CurioCase.reading_hint(gadget)
		GameClock.advance(days)
		return { "ok": true, "right": false, "mistake": judged["mistake"], "hint": judged["hint"], "text": line("wrong") + " " + str(judged["hint"]) }
	match id:
		"whisperer":
			_set_stage(farm, "solved")
		"scale":
			_set_stage(farm, "clock_done" if state["clock_done"] else "scale_done")
		"clock":
			state["clock_done"] = true
			_set_stage(farm, "clock_done" if now == "scale_done" else "three_boxes")
		"gray":
			_set_stage(farm, "gray_done")
	farm.hullabaloo_quests()
	var said: Dictionary = verdict(id)
	said.merge({ "ok": true, "right": true, "boast": 0, "returned": "" })
	return said


## Ask the host for the next conversation. Await the returned line or refusal.
static func ask_talk(speaker: String) -> Variant:
	return await FarmCommands.request(&"hullabaloo_talk", [speaker])


## Ask the host to put the Whisperer in both baths ("whisperer") or pin the stamp ("shelf").
static func ask_take(id: String) -> Variant:
	return await FarmCommands.request(&"hullabaloo_take", [id])


## Ask the host to judge a waiting quest gadget. Await the CurioCase-style result.
static func ask_test(id: String, test_id: String, answer: float) -> Variant:
	return await FarmCommands.request(&"hullabaloo_test", [id, test_id, answer])


## Why a saved state cannot be loaded, or "". The clock may be finished before the scale.
static func problem(raw: Variant) -> String:
	if not raw is Dictionary or raw.size() != 2 + int(raw.has(LoudCase.KEY)) + int(raw.has(KnobCase.KEY)) or not raw.get("stage") is String or not raw.get("clock_done") is bool:
		return "has the wrong keys or types."
	if raw.has(LoudCase.KEY):
		if raw["stage"] != "shelved":
			return "has the duel before the Truth Stamp."
		var why: String = LoudCase.problem(raw[LoudCase.KEY])
		if why != "":
			return why
	if raw.has(KnobCase.KEY):
		if LoudCase.stage(raw) != "shrunk":
			return "has the dial before the duel."
		var why := KnobCase.problem(raw[KnobCase.KEY])
		if why != "":
			return why
	var index: int = STAGES.find(raw["stage"])
	if index < 0 or (index < STAGES.find("three_boxes") or raw["stage"] == "scale_done") and raw["clock_done"] \
			or index >= STAGES.find("clock_done") and not raw["clock_done"]:
		return "has steps out of order."
	return ""
