extends RefCounted

const Tall := preload("res://tests/test_twelve_hundred_tall.gd")
const Offers := Tall.Offers
const G := preload("res://scripts/quest/goat_print.gd")
const ID := G.ID
const RIGHT: Array[float] = [11, 22, 31, 41, 52, 63]
const WRONG: Array[Array] = [[12], [21], [32], [42, 43], [53], []]
const SUMS: Array[Array] = [["0.083", "0.100"], ["0.114", "0.133"], ["0.150", "0.160"]]
var writes: Array[Array] = []

func _round_trip(farm: Node, older: bool = false) -> String:
	var saved: Dictionary = Offers.new()._saved(farm)
	if older:
		saved.side_state.erase(ID)
	var copy: Node = Offers.new()._farm()
	var issue: String = copy.farm_from_dict(saved)
	if issue == "" and (copy.side_state != farm.side_state or copy.quest_state.get(ID) != farm.quest_state.get(ID)):
		issue = "Lost %s on load." % farm.side_state[ID]
	if issue == "":
		farm.side_state = copy.side_state
	copy.free()
	return issue

func test_scores_and_boundaries() -> String:
	for q: int in 3:
		var distances: Array = [[4, 6], [7, 5], [7, 8]][q]
		var limit: float = [5.0, 6.0, 7.5][q]
		var h: float = [0.5, 0.8, 1.2][q]
		var s: float = [1.2, 1.2, 0.8][q]
		var d: float = [12, 9, 5][q]
		if G.beats(h, limit, s, d) or not is_equal_approx(h * d / s, limit):
			return "Equality won at %s." % limit
		for i: int in 2:
			if not is_equal_approx(G.START[q].distance_to(G.PADS[q][i]), distances[i]) or G.wins(q, i) != (distances[i] < limit):
				return "Expected %s m to %s." % [distances[i], "win" if distances[i] < limit else "lose"]
	return ""

func test_both_editions_and_endings() -> String:
	for edition: String in KnobCase.EDITIONS:
		for pick: String in Tall.Tall.OPTIONS:
			var issue: String = Tall.Duel.new()._with(_play.bind(edition, pick))
			if issue != "":
				return issue
	return ""

func _play(farm: Node, who: String, edition: String, pick: String) -> String:
	Tall.offer(farm, edition)
	if ID in farm.quest_state:
		return "Early offer."
	for task: Array in Tall.TASKS:
		Tall.stand(farm, who, task[2])
		if not farm.call(task[0], Tall.ID, pick if task[0] == &"side_choose" else task[1], who).ok:
			return "Tower failed."
	if ID not in farm.quest_state:
		return "Missing offer."
	var rewards: Dictionary = DataManager.get_record(QuestEngine.TABLE, ID, QuestEngine.SECTION).rewards
	if rewards.size() != 4 or not rewards.has_all(["credits", "lab_xp", "quest_points", "phone"]):
		return "Unexpected reward or gear."
	var cash: int = farm.credits
	var xp: int = farm.lab_xp
	var points := QuestEngine.points_of(farm, who)
	Tall.stand(farm, who, HullabalooHub.PRU_AT)
	if farm.side_step(ID, "talk", who).line != "PRU: She can't read. She just likes it large. I used to work with people like that.":
		return "Missing Pru."
	farm.side_changed.connect(func() -> void: writes.append([farm.side_state[ID].value, GameClock.elapsed_days]))
	for q: int in 7:
		var issue := _round_trip(farm)
		if issue != "" or farm.quest_state[ID].steps_done != G.STAGES.slice(0, q + 1) or farm.side_state[ID].stage != G.STAGES[q]:
			return "Stage %d. %s" % [q, issue]
		if q == 6:
			break
		var offset := 0.0
		for bad: float in WRONG[q]:
			Tall.stand(farm, who, G.PADS[q][int(bad) % 10 - 1] if q < 3 else G.STAND)
			for code: float in [bad + offset, bad + offset + 100]:
				var before: float = GameClock.elapsed_days
				var count := writes.size()
				for stale: int in range(0, int(offset), 100):
					if farm.side_answer(ID, bad + stale, who).ok or writes.size() != count or GameClock.elapsed_days != before:
						return "A late press cost another hour after %d retries." % int(offset / 100)
				var reply: Dictionary = farm.side_answer(ID, code, who)
				if reply.ok or writes.size() != count + 1 or writes.back() != [code, before] or absf((GameClock.elapsed_days - before) * 1440 - 60) > 1e-7:
					return "Wrong cost or signal at %s." % code
				var words: Array = SUMS[q] if q < 3 else ["*results may …" if bad == 42 else "*… contain moon"]
				for word: String in words:
					if not reply.line.contains(word):
						return "Missing hint in %s." % reply
				for signum: int in [1, -1]:
					issue = _round_trip(farm)
					if issue != "" or farm.side_state[ID].value != signum * code:
						return "Retry save %s. %s" % [code, issue]
					var time: float = GameClock.elapsed_days
					var wrong_place: Vector2 = G.PADS[q][2 - int(bad) % 10] if q < 3 else HullabalooHub.PLACES.Goat
					Tall.stand(farm, who, wrong_place)
					if farm.side_step(ID, G.UNDO[q % 3], who).ok:
						return "Remote rollback."
					Tall.stand(farm, who, G.PADS[q][int(bad) % 10 - 1] if q < 3 else G.STAND)
					if farm.side_answer(ID, code, who).ok or farm.side_step(ID, G.UNDO[q % 3], who).ok != (signum == 1) \
							or time != GameClock.elapsed_days or writes.size() != count + 2:
						return "Undo failed at %s." % code
				offset += 100
				if farm.side_answer(ID, bad, who).ok or writes.size() != count + 2 or farm.side_state[ID].value != -code:
					return "Replayed the first miss after %d rollbacks." % int(offset / 100)
		Tall.stand(farm, who, G.PADS[q][int(RIGHT[q]) % 10 - 1] if q < 3 else G.STAND)
		var now: float = GameClock.elapsed_days
		var previous := writes.size()
		if q >= 4 and (farm.side_answer(ID, (q + 1) * 10.0 + 1 + offset, who).ok or previous != writes.size()):
			return "Reused portrait scrap."
		if not farm.side_answer(ID, RIGHT[q] + offset, who).ok or now != GameClock.elapsed_days:
			return "Lost correct answer %s." % RIGHT[q]
	var final: Dictionary = farm.side_state.duplicate(true)
	farm.side_answer(ID, 63.0, who)
	farm.side_quests()
	if not QuestEngine.is_done(farm, ID) or farm.side_state != final or farm.credits != cash or farm.lab_xp != xp + 80 \
			or QuestEngine.points_of(farm, who) != points + 1 or preload("res://tests/test_quests.gd").new()._lines(farm, "Asterisk is home.") != 1:
		return "Final reward changed."
	return ""

func test_old_and_unexpected_rows() -> String:
	for bad: Dictionary in [{"stage": "gone"}, {"pick": "paint"}, {"value": INF}, {"value": NAN}]:
		if SideCase.problem({ID: {"stage": "loose"}.merged(bad, true)}, 0.0) == "":
			return "Accepted %s." % bad
	for stage: String in G.STAGES:
		for code: float in [999999, -4, 10.5, 39, 62]:
			if G.miss({"stage": stage, "value": code}) != -1:
				return "Invented a mistake."
	return Tall.Duel.new()._with(func(farm: Node, _who: String) -> String:
		GameClock.elapsed_days = -0.25
		return _round_trip(farm, true))

func test_evening() -> String:
	return Tall.Duel.new()._with(func(farm: Node, who: String) -> String:
		Offers._before_goat(farm)
		farm.side_quests()
		Tall.stand(farm, who, HullabalooHub.PRU_AT)
		farm.side_step(ID, "talk", who)
		Tall.stand(farm, who, G.PADS[0][1])
		farm.side_answer(ID, 12.0, who)
		GameClock.elapsed_days = 5.99
		GameClock.morning_waits = true
		if not farm.side_step(ID, "open", who).ok:
			return "Too late to undo."
		var before: Dictionary = farm.side_state.duplicate(true)
		var seen: Array[int] = []
		farm.side_changed.connect(func() -> void: seen.append(1))
		for i: int in 2:
			Tall.stand(farm, who, G.PADS[0][i])
			if farm.side_answer(ID, 11.0 + i, who).line != SideCase.words("refused") or farm.side_answer(ID, 111.0 + i, who) != {"ok": false, "line": GameState.NO_TIME_TONIGHT}:
				return "Evening leaked an answer."
		return "" if before == farm.side_state and seen.is_empty() and GameClock.elapsed_days == 5.99 else "Evening wrote.")
