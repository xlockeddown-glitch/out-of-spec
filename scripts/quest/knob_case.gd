class_name KnobCase
extends RefCounted
## Label the Knob (slice 432). Only the host writes the shared notebook. A reading
## is identified by its click, so the table, meter and hints all use the same data.

const TABLE: StringName = &"knob"
const KEY := "knob"
const QUEST_ID := "label_the_knob"
const STAGES: Array[String] = ["", "asked", "dial_read", "doubled", "dial_labelled", "honest_hour", "chosen"]
const EDITIONS: Array[String] = ["festival", "plain"]
const MAX_READINGS := 5
const MAX_DAY := 1000000


static func line(key: String) -> String:
	return str(DataManager.get_value(TABLE, "lines/" + key, ""))


static func num(key: String) -> float:
	return DataManager.get_number(TABLE, key, 0.0)


static func stage(state: Dictionary) -> String:
	return state.get(KEY, {}).get("stage", "")


static func open(farm: Node) -> bool:
	return farm.quest_state.has(QUEST_ID)


static func edition(state: Dictionary) -> String:
	return state.get(KEY, {}).get("edition", "")


static func locked(farm: Node) -> bool:
	return stage(farm.hullabaloo_state) == "chosen" and farm.quest_state[QUEST_ID].done != GameClock.get_day_index()


static func keepsake(farm: Node) -> String:
	match edition(farm.hullabaloo_state):
		"festival": return "first_brochure"
		"plain": return "dial_plate"
	return ""


static func honest(state: Dictionary, days: float) -> bool:
	var part: Dictionary = state.get(KEY, {})
	if not part.has("until"):
		return false
	var duration := num("honest_hours")
	if days < part.until and days >= float(part.until) - duration / GameClock.HOURS_PER_DAY - 1.0e-9:
		return true
	return edition(state) == "plain" and _scheduled(days, duration)


static func confetti(state: Dictionary, days: float) -> bool:
	return edition(state) == "festival" and (floori(days) + 1) % int(num("festival_days")) == 0 \
			and _scheduled(days, num("confetti_hours")) and not GameSettings.reduced_effects()


static func _scheduled(days: float, hours: float) -> bool:
	var day := floori(days) + 1
	return days >= GameClock.elapsed_at_hour(day, num("start_hour")) \
			and days < GameClock.elapsed_at_hour(day, num("start_hour") + hours)


static func talk_line(state: Dictionary, npc: String) -> String:
	if npc == Hullabaloo.FIZZ and edition(state) == "plain":
		return line("fizz")
	if npc == Hullabaloo.OTTO and honest(state, GameClock.elapsed_days):
		return line("otto_hour")
	if npc == Hullabaloo.PRU:
		match stage(state):
			"": return line("mystery")
			"dial_labelled": return line("confession")
			"honest_hour", "chosen":
				return line("pru_hour") if honest(state, GameClock.elapsed_days) else line("pretty")
			_: return line("pretty")
	return ""


static func readings() -> Array:
	return DataManager.get_value(TABLE, "readings", [])


static func label_at(position: int) -> int:
	return roundi(pow(2.0, position - 1))


static func old_position() -> int:
	var nearest := 1
	for pos: int in range(2, int(num("positions")) + 1):
		if absf(num("logbook") - label_at(pos)) < absf(num("logbook") - label_at(nearest)):
			nearest = pos
	return nearest


static func ratios() -> String:
	var values := readings()
	var pairs: PackedStringArray = []
	for i: int in range(1, values.size()):
		pairs.append(SP811.number(float(values[i]) / values[i - 1], 1))
	return ", ".join(pairs)


static func _refusal(farm: Node, from: String, who: String) -> String:
	var why := HullabalooCase._guard(farm, who)
	if why != "":
		return why
	if who not in farm.players_present() or not open(farm) or not QuestEngine.is_done(farm, LoudCase.QUEST_ID):
		return line("not_ready")
	var now := stage(farm.hullabaloo_state)
	if now != from:
		return line("already" if STAGES.find(now) > STAGES.find(from) else "not_ready")
	if from != "":
		var pose: Array = farm._walkers().moon_poses(Shuttle.HULLABALOO).get(who, [])
		var window := HullabalooTown.spot(HullabalooHub.READ_AT["FieldHouse"])
		if pose.is_empty() or Vector2(pose[0], pose[2]).distance_to(Vector2(window.x, window.z)) > HullabalooHub.NEAR_M + 0.5:
			return line("near")
	return ""


static func _save(farm: Node, next: String, additions: Dictionary = {}) -> void:
	var part: Dictionary = farm.hullabaloo_state.get(KEY, {})
	part.stage = next
	part.merge(additions, true)
	farm.hullabaloo_state[KEY] = part
	if QuestEngine.update(farm, farm.players_present(), true, {}, [QUEST_ID] as Array[String]):
		farm.quests_changed.emit()
	farm.hullabaloo_changed.emit()


static func _refused(reason: String) -> Dictionary:
	return {"ok": false, "refused": true, "reason": reason}


static func _right(text: String) -> Dictionary:
	return {"ok": true, "right": true, "text": text}


static func _wrong(mistake: String, hint: String) -> Dictionary:
	GameClock.advance(num("wrong_minutes") / 1440.0)
	return {"ok": true, "right": false, "mistake": mistake, "hint": hint, "text": line("wrong") + " " + hint}


static func start(farm: Node, who: String) -> String:
	var why := _refusal(farm, "", who)
	if why == "":
		_save(farm, "asked", {"read": []})
	return why


static func read(farm: Node, pos: int, who: String) -> Dictionary:
	var why := _refusal(farm, "asked", who)
	if why != "":
		return _refused(why)
	var taken: Array = farm.hullabaloo_state[KEY].read
	if pos < 1 or pos > readings().size():
		return _refused(line("not_ready"))
	if taken.has(pos):
		return _refused(line("already"))
	taken.append(pos)
	_save(farm, "dial_read" if taken.size() == readings().size() else "asked")
	return _right(line("reading") % SP811.number(readings()[pos - 1], 1))


## The last two questions share a log step. Keep the plate even if the
## player walks away between writing the label and opening Pru's book.
static func answer(farm: Node, question: String, value: float, who: String) -> Dictionary:
	var why := _refusal(farm, "dial_read" if question == "predict" else "doubled", who)
	if why != "":
		return _refused(why)
	var written: bool = farm.hullabaloo_state[KEY].get("written", false)
	if question == "label" and written:
		return _refused(line("already"))
	if question == "log" and (not written or value < 1 or value > num("positions") or value != floorf(value)):
		return _refused(line("not_ready"))
	if not is_finite(value):
		return _refused(CurioCase.line("not_a_number"))
	if GameClock.waits_within(num("wrong_minutes") / 1440.0):
		return _refused(farm.NO_TIME_TONIGHT)
	match question:
		"predict":
			var next := readings().size() + 1
			var target := label_at(next)
			if absf(value - target) > target * num("tolerance_pct") / 100.0 + 1.0e-9:
				return _prediction_hint(value)
			_save(farm, "doubled", {"written": false})
			return _right(line("right_predict") % SP811.number(next, 0))
		"label":
			if value != label_at(int(num("positions"))):
				return _label_hint(value)
			_save(farm, "doubled", {"written": true})
			return _right(line("right_label"))
		"log":
			if value != old_position():
				return _wrong("compare", line("compare") % SP811.number(num("logbook"), 1))
			farm.hullabaloo_state[KEY].erase("written")
			_save(farm, "dial_labelled")
			return _right(line("confession"))
	return _refused(line("not_ready"))


static func _prediction_hint(value: float) -> Dictionary:
	var values := readings()
	var last: float = values.back()
	var mean: float = (last - values.front()) / (values.size() - 1)
	var step: float = last - values[-2]
	var mistake := "other"
	var shown := SP811.number(value, 1)
	var hint := line("other") % SP811.number(last, 1)
	if absf(value - last - mean) <= num("slip_margin"):
		mistake = "average"
		hint = line(mistake) % [shown, SP811.number(mean, 1)]
	elif absf(value - last - step) <= num("slip_margin"):
		mistake = "last"
		hint = line(mistake) % [shown, SP811.number(step, 1)]
	elif absf(value - label_at(values.size() + 2)) <= num("slip_margin"):
		mistake = "ahead"
		hint = line(mistake) % [shown, SP811.number(last, 1)]
	return _wrong(mistake, hint + " " + line("ratios") % ratios())


static func _label_hint(value: float) -> Dictionary:
	var pos := int(num("positions"))
	var last := label_at(pos - 1)
	var gap := last - label_at(pos - 2)
	var shown := SP811.number(value, 0)
	if value == pos:
		return _wrong("index", line("index") % shown)
	if value == last + gap:
		return _wrong("add", line("add") % [shown, SP811.number(gap, 0)])
	if value == label_at(pos + 1):
		return _wrong("extra", line("extra") % shown)
	return _wrong("double", line("double") % SP811.number(last, 0))


static func turn(farm: Node, who: String) -> Dictionary:
	var why := _refusal(farm, "dial_labelled", who)
	if why != "":
		return _refused(why)
	_save(farm, "honest_hour", {"until": GameClock.elapsed_days + num("honest_hours") / GameClock.HOURS_PER_DAY})
	return _right(line("hour"))


## Compare with the edition the player previewed against. A second confirmation
## in flight cannot silently replace the first player's decision.
static func choose(farm: Node, pick: String, previous: String, who: String) -> Dictionary:
	var why := _refusal(farm, "honest_hour" if previous == "" else "chosen", who)
	if why != "":
		return _refused(why)
	if locked(farm):
		return _refused(line("locked"))
	if pick not in EDITIONS or pick == previous or previous != edition(farm.hullabaloo_state):
		return _refused(line("already"))
	_save(farm, "chosen", {"edition": pick})
	return _right(line("picked_" + pick))


static func ask_start() -> Variant:
	return await FarmCommands.request(&"knob_start", [])


static func ask_read(pos: int) -> Variant:
	return await FarmCommands.request(&"knob_read", [pos])


static func ask_predict(value: float) -> Variant:
	return await FarmCommands.request(&"knob_predict", [value])


static func ask_label(value: float) -> Variant:
	return await FarmCommands.request(&"knob_label", [value])


static func ask_log(pos: int) -> Variant:
	return await FarmCommands.request(&"knob_log", [pos])


static func ask_turn() -> Variant:
	return await FarmCommands.request(&"knob_turn", [])


static func ask_choose(pick: String, previous: String) -> Variant:
	return await FarmCommands.request(&"knob_choose", [pick, previous])


static func problem(raw: Variant) -> String:
	if not raw is Dictionary or raw.size() > 4 or not raw.get("stage") is String or not raw.get("read") is Array:
		return "has a damaged dial."
	var now: String = raw.stage
	if now.length() > 16 or STAGES.find(now) < 1:
		return "has an unknown dial stage."
	var taken: Array = raw.read
	if taken.size() > MAX_READINGS or (taken.size() == readings().size()) != (now != "asked"):
		return "has the wrong number of readings."
	var seen := {}
	for pos: Variant in taken:
		if not pos is int or pos < 1 or pos > readings().size() or seen.has(pos):
			return "has an invalid or repeated reading."
		seen[pos] = true
	var keys := 2
	if now == "doubled":
		keys += 1
		if not raw.get("written") is bool:
			return "has no label status."
	if now in ["honest_hour", "chosen"]:
		keys += 1
		if not raw.get("until") is float or not is_finite(raw.until) or raw.until < num("honest_hours") / GameClock.HOURS_PER_DAY or raw.until > MAX_DAY:
			return "has an invalid Honest Hour."
	if now == "chosen":
		keys += 1
		if not raw.get("edition") is String or raw.edition.length() > 8 or raw.edition not in EDITIONS:
			return "has an invalid edition."
	return "" if raw.size() == keys else "has unexpected dial fields."


static func steps_problem(state: Dictionary, quests: Dictionary) -> String:
	var now := stage(state)
	var entry: Dictionary = quests.get(QUEST_ID, {})
	if entry.is_empty() and now == "":
		return ""
	if entry.is_empty() or int(quests.get(LoudCase.QUEST_ID, {}).get("done", -1)) < 0 \
			or entry.steps_done != STAGES.slice(1, STAGES.find(now) + 1) \
			or (entry.done >= 0) != (now == "chosen"):
		return "'hullabaloo_state' has the dial steps out of order."
	if now == "chosen" and (entry.done < 1 or entry.done > MAX_DAY or state[KEY].until > entry.done + num("honest_hours") / GameClock.HOURS_PER_DAY):
		return "'hullabaloo_state' has an invalid edition day."
	return ""
