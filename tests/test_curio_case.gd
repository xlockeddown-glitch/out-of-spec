extends "res://tests/coop_net.gd"
## Returns Mountain and the Prove-It Bench (CurioCase, slice 429): the pile, the four tests,
## taking, testing, the Brag Shelf, Boasts and saves. Co-op is test_curio_coop.gd.

const HOST: String = "player_1"
const FRIEND: String = "player_2"
const SEED: int = 429429


func _on_moon(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	GameClock.elapsed_days = 6.25
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.player_places[HOST] = [Shuttle.HULLABALOO, 0]
	gs.player_places[FRIEND] = [Shuttle.HULLABALOO, 0]
	gs.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	var at: Vector3 = HullabalooTown.spot(HullabalooHub.READ_AT.Bench)
	for who: String in [HOST, FRIEND]:
		gs.walkers_node.on_moon[who] = {"moon": Shuttle.HULLABALOO, "pose": [at.x, at.y, at.z, 0.0, 0.0]}
	var out: Variant = body.call(gs)
	gs.walkers_node.free()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	gs.free()
	GameClock.elapsed_days = held
	FarmCommands.guest = held_guest
	return problem


func _piece(gs: GameStateScript, curio: String) -> Dictionary:
	var parts: Array = CurioCase.curio_parts(curio)
	return CurioCase.find(gs.world_seed, parts[0], parts[1])


func _answer(gs: GameStateScript, curio: String) -> float:
	var piece: Dictionary = _piece(gs, curio)
	return CurioCase.solve(piece["kind"], piece["readings"], piece["claim"])["answer"]


func _test_of(gs: GameStateScript, curio: String) -> String:
	return str(CurioCase.kind(_piece(gs, curio)["kind"])["test"])


## Takes find `index` of today for `who` and tests it right: test_curio's answer.
func _prove(gs: GameStateScript, index: int, who: String = HOST) -> Dictionary:
	var day: int = GameClock.get_day_index()
	var why: String = gs.take_hullabaloo_find(CurioCase.find_id(index), day, who)
	if why != "":
		return { "ok": false, "reason": "take: " + why }
	var curio: String = CurioCase.curio_id(day, index)
	return gs.test_curio(curio, _test_of(gs, curio), _answer(gs, curio), who)


func _all_finished(node: Variant) -> bool:
	if node is Dictionary:
		for key: Variant in node:
			if not _all_finished(node[key]):
				return false
		return true
	return not node is String or (str(node) != "" and not str(node).contains("[PLACEHOLDER]"))


func test_the_words_are_finished_and_the_chances_sum_to_100() -> String:
	var sum: int = 0
	for row: Dictionary in CurioCase.rarities():
		sum += int(row["chance_pct"])
	if sum != 100 or CurioCase.rarities().size() != 5:
		return "The five rarities' chances must sum to 100 %%, not %d." % sum
	var wanted: Dictionary = { "plain": [50, 85], "handy": [28, 65], "swanky": [14, 40], "outrageous": [6, 15], "preposterous": [2, 3] }
	for id: String in wanted:
		var row: Dictionary = CurioCase.rarity(id)
		if row.is_empty() or int(row["chance_pct"]) != wanted[id][0] or int(row["lives_up_pct"]) != wanted[id][1]:
			return "Rarity %s has the wrong chances: %s" % [id, row]
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/curios.json"))
	if not str(raw.get("_note", "")).contains("[PLACEHOLDER]"):
		return "data/curios.json must say its numbers are placeholders."
	for group: String in ["tests", "lines"]:
		if not _all_finished(raw[group]):
			return "Every line in '%s' must be finished, with no draft tag." % group
	if CurioCase.finds_per_day() != 6 or CurioCase.carry_limit() != 3 or CurioCase.shelf_size() != 12 or CurioCase.boasts_per_day() != 6 or CurioCase.wrong_minutes() != 60.0:
		return "6 finds a day, 3 carried, a shelf of 12, 6 Boasts a day, 1 hour for a wrong answer."
	for kind_id: String in CurioCase.KINDS:
		var kind: Dictionary = CurioCase.kind(kind_id)
		if not CurioCase.test_ids().has(kind.get("test", "")):
			return "%s has no test." % kind_id
		var last: float = INF if kind_id != CurioCase.NOISEMAKER else -INF
		for row: Dictionary in CurioCase.rarities():
			var claim: Dictionary = CurioCase.claim(kind_id, row["id"])
			# The game strips the mark as it loads the table, so read the file itself.
			var written: Variant = ((raw["kinds"] as Dictionary)[kind_id]["claims"] as Dictionary).get(row["id"], {})
			var words: String = str((written as Dictionary).get("words", ""))
			if claim.is_empty() or words == "" or words.contains("[PLACEHOLDER]"):
				return "%s %s needs a finished claim." % [row["id"], kind_id]
			var value: float = claim["value"]
			var tighter: bool = value > last if kind_id == CurioCase.NOISEMAKER else value < last
			if not tighter:
				return "%s claims must tighten as the box gets louder (%s)." % [kind_id, row["id"]]
			last = value
			var never: bool = claim.get("never", false)
			if never != (row["id"] == "preposterous" and kind_id in [CurioCase.CLOCK, CurioCase.NOISEMAKER]):
				return "Only the Preposterous clock and noisemaker can never live up (%s %s)." % [row["id"], kind_id]
			# The bench must be able to judge it: no smaller than two steps of what it can tell apart.
			if not never and kind_id != CurioCase.NOISEMAKER and value < 2.0 * float(kind["resolution"]) - 1e-9:
				return "%s %s claims less than the bench can judge." % [row["id"], kind_id]
			if CurioCase.claim_words(kind_id, row["id"]).contains("%s"):
				return "A claim's number must be written out."
	return ""


func test_same_seed_same_pile_and_every_find_its_own() -> String:
	var a: Array[Dictionary] = CurioCase.pile(SEED, 9)
	var b: Array[Dictionary] = CurioCase.pile(SEED, 9)
	if a.size() != 6 or str(a) != str(b):
		return "The same seed and day must give the same pile of 6."
	for index: int in 6:
		if str(CurioCase.find(SEED, 9, index)) != str(CurioCase.find(SEED, 9, index)):
			return "A find must be the same each time it is asked for."
		var row: Dictionary = a[index]
		if row["find"] != CurioCase.find_id(index) or row["id"] != CurioCase.curio_id(9, index) or not row["color"] is Color \
				or str(row["claim"]) == "" or str(row["rarity_name"]) == "" or str(row["kind_name"]) == "" or row["taken"]:
			return "A pile row lacks something: %s" % row
		for hidden: String in ["lives_up", "readings", "answer"]:
			if row.has(hidden):
				return "The pile must not say how good a gadget is."
	var differ: int = 0
	for day: int in range(10, 40):
		var looks: Callable = func(row: Dictionary) -> String: return str(row["rarity"]) + str(row["claim"])
		if CurioCase.pile(SEED, day).map(looks) != CurioCase.pile(SEED, day + 1).map(looks):
			differ += 1
		if str(CurioCase.find(SEED, day, 0)["readings"]) != str(CurioCase.find(SEED + 1, day, 0)["readings"]):
			differ += 1
	if differ < 50:
		return "Piles must change with the day and the seed (%d of 60)." % differ
	if CurioCase.curio_parts("h9_5") != [9, 5] or not CurioCase.curio_parts("h9_32").is_empty() or not CurioCase.curio_parts("h-1_2").is_empty() \
			or not CurioCase.curio_parts("h09_1").is_empty() or not CurioCase.curio_parts("x").is_empty() or not CurioCase.curio_parts("").is_empty():
		return "Gadget ids are read wrongly."
	return ""


func test_thousands_of_finds_keep_their_chances_and_their_word() -> String:
	var count: Dictionary = {}
	var lives: Dictionary = {}
	var kinds: Dictionary = {}
	var total: int = 0
	for world_seed: int in [11, 2024, 77123, 900001, 5]:
		for day: int in 400:
			for index: int in 6:
				var piece: Dictionary = CurioCase.find(world_seed, day, index)
				var where: String = "seed %d day %d find %d (%s %s)" % [world_seed, day, index, piece["rarity"], piece["kind"]]
				total += 1
				count[piece["rarity"]] = int(count.get(piece["rarity"], 0)) + 1
				kinds[piece["kind"]] = int(kinds.get(piece["kind"], 0)) + 1
				if piece["lives_up"]:
					lives[piece["rarity"]] = int(lives.get(piece["rarity"], 0)) + 1
				var kind: Dictionary = CurioCase.kind(piece["kind"])
				var solved: Dictionary = CurioCase.solve(piece["kind"], piece["readings"], piece["claim"])
				if solved["lives_up"] != piece["lives_up"]:
					return "The verdict from the shown readings disagrees with the roll: %s, measured %s for %s." % [where, solved["measured"], piece["claim"]]
				if piece["lives_up"] and bool(CurioCase.claim(piece["kind"], piece["rarity"]).get("never", false)):
					return "A claim nothing can live up to lived up: %s" % where
				if (solved["miss"] > 1.0) == piece["lives_up"] or not is_finite(solved["miss"]) or not is_finite(solved["answer"]):
					return "A gadget that misses must miss by more than 1 time, and only then: %s" % where
				# A player who rounds sensibly is right.
				var rounded: float = snappedf(solved["answer"], pow(10.0, -int(kind["decimals"])))
				if not CurioCase.judge(piece, rounded)["right"] or not CurioCase.judge(piece, solved["answer"])["right"]:
					return "The sensibly rounded answer %s must be right: %s" % [rounded, where]
				if (solved["mistakes"] as Dictionary).size() != 1:
					return "Each test has its common mistake: %s" % where
				for mistake: String in solved["mistakes"]:
					var judged: Dictionary = CurioCase.judge(piece, solved["mistakes"][mistake])
					if judged["right"] or judged["mistake"] != mistake or str(judged["hint"]) == "":
						return "The mistake '%s' must be wrong with its own hint: %s" % [mistake, where]
				var other: Dictionary = CurioCase.judge(piece, float(solved["answer"]) + 7.77)
				if other["right"] or other["mistake"] != "" or str(other["hint"]) == "" or str(other["hint"]).contains("%"):
					return "Any other wrong answer gets the general hint: %s" % where
				var shown: Dictionary = CurioCase.shown(world_seed, piece["curio"])
				if str(shown["text"]).contains("%s") or shown["readings"] != piece["readings"] or CurioCase.verdict_text(world_seed, piece["curio"]).contains("%s"):
					return "The shown readings and the verdict must be written out: %s" % where
	var pct: Dictionary = { "plain": [50, 85, 3.0, 3.0], "handy": [28, 65, 2.5, 4.0], "swanky": [14, 40, 2.0, 5.0], "outrageous": [6, 15, 1.5, 5.0], "preposterous": [2, 3, 1.0, 6.0] }
	for id: String in pct:
		var share: float = 100.0 * int(count.get(id, 0)) / total
		var up: float = 100.0 * int(lives.get(id, 0)) / maxi(int(count.get(id, 0)), 1)
		if absf(share - pct[id][0]) > pct[id][2]:
			return "%s came up %.1f %% of the time, not about %d %%." % [id, share, pct[id][0]]
		if absf(up - pct[id][1]) > pct[id][3]:
			return "%s lived up %.1f %% of the time, not about %d %%." % [id, up, pct[id][1]]
	for kind_id: String in CurioCase.KINDS:
		if int(kinds.get(kind_id, 0)) < total / 6:
			return "Too few of kind %s: %s" % [kind_id, kinds]
	return ""


func test_the_four_worked_examples() -> String:
	var cases: Array = [
		[CurioCase.THERMOMETER, { "ice": 0.30, "warm": 40.50, "third": 20.40, "again": 20.40 }, 20.00, 0.0, 0.004, 20.10, "offset_only"],
		[CurioCase.SCALE, { "weighings": [100.412, 100.413, 100.411, 100.412, 100.414] }, 0.4124, 0.0011, 0.00005, 0.414, "largest"],
		[CurioCase.CLOCK, { "runs": [1.80, 1.80] }, 259.2, 0.0, 0.0001, 1.80, "per_run"],
		[CurioCase.NOISEMAKER, { "calibrator": 96.0, "gadget": 102.0 }, 100.0, 100.0, 0.0001, 104.0, "added"],
	]
	for row: Array in cases:
		var solved: Dictionary = CurioCase.solve(row[0], row[1], 0.5)
		if absf(float(solved["answer"]) - float(row[2])) > float(row[4]) or absf(float(solved["measured"]) - float(row[3])) > float(row[4]):
			return "%s: the example gives %s and %s, not %s and %s." % [row[0], solved["answer"], solved["measured"], row[2], row[3]]
		var piece: Dictionary = { "kind": row[0], "readings": row[1], "claim": 0.5 }
		if not CurioCase.judge(piece, row[2])["right"]:
			return "%s: the example's answer must be right." % row[0]
		var wrong: Dictionary = CurioCase.judge(piece, row[5])
		if wrong["right"] or wrong["mistake"] != row[6]:
			return "%s: %s is the common mistake '%s': %s" % [row[0], row[5], row[6], wrong]
	var grows: Dictionary = CurioCase.judge({ "kind": CurioCase.THERMOMETER, "readings": cases[0][1], "claim": 0.5 }, 20.10)
	if not str(grows["hint"]).ends_with("Is it off by just as much in the warm bath?"):
		return "Taking off only the offset is answered with 'Is it off by just as much in the warm bath?': %s" % grows["hint"]
	# The noisemaker lives up when its real level is at least its claim.
	if not CurioCase.solve(CurioCase.NOISEMAKER, cases[3][1], 100.0)["lives_up"] or CurioCase.solve(CurioCase.NOISEMAKER, cases[3][1], 100.1)["lives_up"]:
		return "100.0 dB lives up to 100 dB and not to 100.1 dB."
	if CurioCase.solve(CurioCase.SCALE, cases[1][1], 0.001)["lives_up"] or not CurioCase.solve(CurioCase.SCALE, cases[1][1], 0.002)["lives_up"]:
		return "0.0011 g lives up to 0.002 g and not to 0.001 g."
	return ""


func test_taking_rules() -> String:
	return _on_moon(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		var credits: int = gs.credits
		var heard: Array[int] = [0]
		gs.curios_changed.connect(func() -> void: heard[0] += 1)
		if gs.take_hullabaloo_find(CurioCase.find_id(0), day - 1) == "" or gs.take_hullabaloo_find("rm_f6", day) == "" or gs.take_hullabaloo_find("", day) == "":
			return "Yesterday's pile and a find that is not there must be refused."
		gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
		if gs.take_hullabaloo_find(CurioCase.find_id(0), day) == "":
			return "The mountain is on Hullabaloo only."
		gs.player_places[HOST] = [Shuttle.HULLABALOO, 0]
		FarmCommands.guest = true
		var alone: String = gs.take_hullabaloo_find(CurioCase.find_id(0), day)
		FarmCommands.guest = false
		if alone == "" or heard[0] != 0 or not gs.curios.is_empty() or not gs.hullabaloo_finds_taken.is_empty():
			return "A guest's own game must not take a find, and a refusal changes nothing."
		if gs.take_hullabaloo_find(CurioCase.find_id(0), day) != "" or heard[0] != 1:
			return "The host must take a find."
		if gs.take_hullabaloo_find(CurioCase.find_id(0), day, FRIEND) == "" or gs.take_hullabaloo_find(CurioCase.find_id(0), day) == "":
			return "Two players must never get the same find."
		if gs.take_hullabaloo_find(CurioCase.find_id(1), day) != "" or gs.take_hullabaloo_find(CurioCase.find_id(2), day) != "":
			return "A player carries 3."
		if gs.take_hullabaloo_find(CurioCase.find_id(3), day) == "":
			return "A player who carries 3 untested gadgets can't take a 4th."
		if gs.take_hullabaloo_find(CurioCase.find_id(3), day, FRIEND) != "":
			return "The friend's hands are free."
		if CurioCase.carried_ids(gs.curios, HOST).size() != 3 or CurioCase.carried(gs.curios, gs.world_seed, FRIEND).size() != 1 \
				or CurioCase.untested(gs.curios, gs.world_seed).size() != 4 or CurioCase.holder_of(gs.curios, CurioCase.curio_id(day, 3)) != FRIEND:
			return "Who carries what is wrong: %s" % gs.curios
		var pile: Array[Dictionary] = CurioCase.pile(gs.world_seed, day, gs.hullabaloo_finds_taken)
		if not pile[0]["taken"] or not pile[3]["taken"] or pile[4]["taken"]:
			return "The pile must show what was dug out."
		# Proving one frees a hand; tomorrow's pile is new.
		var first: String = CurioCase.curio_id(day, 0)
		if not gs.test_curio(first, _test_of(gs, first), _answer(gs, first)).get("right", false) or gs.take_hullabaloo_find(CurioCase.find_id(4), day) != "":
			return "A proven gadget frees a hand."
		GameClock.elapsed_days += 1.0
		if gs.take_hullabaloo_find(CurioCase.find_id(0), day, FRIEND) == "" or gs.take_hullabaloo_find(CurioCase.find_id(0), day + 1, FRIEND) != "":
			return "A new day brings a new pile, and yesterday's is refused."
		if gs.credits != credits:
			return "Taking must cost and pay 0 CR."
		return "")


func test_testing_rules_hints_and_the_hour() -> String:
	return _on_moon(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		var credits: int = gs.credits
		for index: int in 3:
			gs.take_hullabaloo_find(CurioCase.find_id(index), day, FRIEND)
		var curio: String = CurioCase.curio_id(day, 0)
		var right_test: String = _test_of(gs, curio)
		var answer: float = _answer(gs, curio)
		var at: float = GameClock.elapsed_days
		# Refusals are free.
		for wrong_test: String in CurioCase.test_ids():
			if wrong_test != right_test:
				var refused: Dictionary = gs.test_curio(curio, wrong_test, answer)
				if refused.get("ok", true) or not refused.get("refused", false) or str(refused["reason"]) == "" or str(refused["reason"]).contains("%s"):
					return "A test that does not suit the kind is refused with a line that says why: %s" % refused
		for bad: float in [NAN, INF, -INF]:
			if gs.test_curio(curio, right_test, bad).get("ok", true):
				return "An answer that is no finite number must be refused."
		if gs.test_curio("h0_0", right_test, answer).get("ok", true) or gs.test_curio(curio, "guess", answer).get("ok", true) or gs.test_curio("", right_test, answer).get("ok", true):
			return "An unknown gadget or test must be refused."
		gs.player_places[HOST] = [ZonePresence.DOME, 0]
		if gs.test_curio(curio, right_test, answer).get("ok", true):
			return "The bench is on Hullabaloo only."
		gs.player_places[HOST] = [Shuttle.HULLABALOO, 0]
		FarmCommands.guest = true
		var alone: Dictionary = gs.test_curio(curio, right_test, answer)
		FarmCommands.guest = false
		if alone.get("ok", true):
			return "A guest's own game must not judge."
		if GameClock.elapsed_days != at or CurioCase.untested(gs.curios, gs.world_seed).size() != 3 or not gs.boasts.is_empty():
			return "Refusals must be free of charge."
		# Each common mistake: its own hint, and 1 hour, once.
		var piece: Dictionary = _piece(gs, curio)
		var solved: Dictionary = CurioCase.solve(piece["kind"], piece["readings"], piece["claim"])
		var mistake: String = (solved["mistakes"] as Dictionary).keys()[0]
		var wrong: Dictionary = gs.test_curio(curio, right_test, solved["mistakes"][mistake])
		if not wrong.get("ok", false) or wrong.get("right", true) or wrong["mistake"] != mistake \
				or wrong["hint"] != str(CurioCase.test(right_test)["mistakes"][mistake]) or not str(wrong["text"]).contains(wrong["hint"]):
			return "A common mistake must get its own hint: %s" % wrong
		if absf(GameClock.elapsed_days - at - 1.0 / 24.0) > 1e-9:
			return "A wrong answer must cost 1 hour, once."
		var general: Dictionary = gs.test_curio(curio, right_test, answer + 55.5)
		if general.get("right", true) or general["mistake"] != "" or general["hint"] == wrong["hint"] or str(general["hint"]) == "":
			return "Any other wrong answer gets the general hint: %s" % general
		if absf(GameClock.elapsed_days - at - 2.0 / 24.0) > 1e-9 or CurioCase.untested(gs.curios, gs.world_seed).size() != 3:
			return "Each wrong answer costs 1 hour and nothing else."
		# No dead end: the host proves the piece a friend carries, also after the friend left.
		gs.player_places.erase(FRIEND)
		var done: Dictionary = gs.test_curio(curio, right_test, answer)
		var verdict: Dictionary = CurioCase.verdict(gs.world_seed, curio)
		if not done.get("right", false) or done["lives_up"] != piece["lives_up"] or done["stamp"] != ("TRUTH STAMP" if piece["lives_up"] else "OUT OF SPEC") \
				or done["boast"] != 1 or done["returned"] != "" or not str(done["text"]).contains(done["stamp"]) or verdict["text"] == "":
			return "A right answer stamps the gadget: %s" % done
		if (done["miss"] > 1.0) == piece["lives_up"]:
			return "The stamp says by how many times it misses: %s" % done
		var shelf: Array[Dictionary] = CurioCase.shelf(gs.curios, gs.world_seed)
		if shelf.size() != 1 or shelf[0]["id"] != curio or shelf[0]["stamp"] != done["stamp"] or CurioCase.untested(gs.curios, gs.world_seed).size() != 2:
			return "A proven gadget goes on the shelf: %s" % gs.curios
		if CurioCase.boasts_total(gs.boasts) != 1 or CurioCase.boasts_left(gs.boasts, day) != 5:
			return "A right answer earns 1 Boast: %s" % gs.boasts
		if gs.test_curio(curio, right_test, answer).get("ok", true) or absf(GameClock.elapsed_days - at - 2.0 / 24.0) > 1e-9:
			return "A proven gadget can't be proven twice, and a right answer takes no hour."
		if gs.credits != credits:
			return "Testing must cost and pay 0 CR."
		return "")


func test_six_boasts_a_farm_day_over_midnight() -> String:
	return _on_moon(func(gs: GameStateScript) -> String:
		var credits: int = gs.credits
		var day: int = GameClock.get_day_index()
		for index: int in 3:
			if gs.take_hullabaloo_find(CurioCase.find_id(index), day, FRIEND) != "":
				return "The friend takes 3."
		GameClock.elapsed_days += 1.0
		for index: int in 6:
			var done: Dictionary = _prove(gs, index)
			if not done.get("right", false) or done["boast"] != 1:
				return "Boast %d of the day must be earned: %s" % [index + 1, done]
		if CurioCase.boasts_total(gs.boasts) != 6 or CurioCase.boasts_left(gs.boasts, day + 1) != 0:
			return "6 Boasts, none left today: %s" % gs.boasts
		var old: String = CurioCase.curio_id(day, 0)
		var seventh: Dictionary = gs.test_curio(old, _test_of(gs, old), _answer(gs, old))
		if not seventh.get("right", false) or seventh["boast"] != 0 or CurioCase.boasts_total(gs.boasts) != 6 or CurioCase.shelf(gs.curios, gs.world_seed).size() != 7:
			return "The 7th of a day is stamped and shelved but earns no Boast: %s" % seventh
		if CurioCase.boasts_left(gs.boasts, day + 2) != 6:
			return "Tomorrow has its own 6."
		GameClock.elapsed_days += 1.0
		old = CurioCase.curio_id(day, 1)
		var next: Dictionary = gs.test_curio(old, _test_of(gs, old), _answer(gs, old))
		if next.get("boast", 0) != 1 or CurioCase.boasts_total(gs.boasts) != 7 or CurioCase.boasts_left(gs.boasts, day + 2) != 5:
			return "After midnight a Boast can be earned again: %s %s" % [next, gs.boasts]
		if gs.credits != credits:
			return "Boasts are never CR."
		return "")


func test_the_shelf_holds_12_and_sends_the_right_one_back() -> String:
	return _on_moon(func(gs: GameStateScript) -> String:
		var credits: int = gs.credits
		var expected: Array[String] = []
		var sent_back: int = 0
		for _lap: int in 5:
			var day: int = GameClock.get_day_index()
			for index: int in 6:
				var curio: String = CurioCase.curio_id(day, index)
				var back: String = ""
				if expected.size() >= 12:
					back = expected[0]
					for old: String in expected:
						if not _piece(gs, old)["lives_up"]:
							back = old
							break
					expected.erase(back)
					sent_back += 1
				expected.append(curio)
				var done: Dictionary = _prove(gs, index)
				if not done.get("right", false) or done["returned"] != back:
					return "Gadget %d: '%s' should have gone back, not '%s' (%s)." % [expected.size(), back, done.get("returned"), done.get("reason", "")]
				if (back != "") != str(done["text"]).contains("went back on the mountain"):
					return "The answer must say when a gadget goes back on the mountain: %s" % done["text"]
				var shelf: Array[Dictionary] = CurioCase.shelf(gs.curios, gs.world_seed)
				if shelf.map(func(row: Dictionary) -> String: return row["id"]) != expected or shelf.size() > 12:
					return "The shelf is not in order: %s" % [shelf.map(func(row: Dictionary) -> String: return row["id"])]
			GameClock.elapsed_days += 1.0
		if sent_back != 18 or CurioCase.shelf(gs.curios, gs.world_seed).size() != 12:
			return "30 gadgets on a shelf of 12 send 18 back."
		# When every one lives up, the oldest of all goes.
		var good: Array = []
		for day: int in range(100, 400):
			for index: int in 6:
				if good.size() < 13 and CurioCase.find(gs.world_seed, day, index)["lives_up"]:
					good.append(CurioCase.curio_id(day, index))
		var full: Dictionary = { CurioCase.UNTESTED: [{ "id": good[12], "holder": HOST }], CurioCase.SHELF: good.slice(0, 12) }
		var after: Array = CurioCase.with_shelved(full, gs.world_seed, good[12])
		if after[1] != good[0] or after[0][CurioCase.SHELF] != good.slice(1, 13) or not (after[0][CurioCase.UNTESTED] as Array).is_empty():
			return "When all 12 live up, the oldest of all goes back."
		if gs.credits != credits:
			return "The shelf is worth 0 CR."
		return "")


## data/curios.json's limits are for playing and may shrink: a farm saved under larger ones still
## loads whole, and the next gadget brings the shelf down to size.
func _larger_limits(gs: GameStateScript, saved: Dictionary, other: GameStateScript) -> String:
	var day: int = GameClock.get_day_index()
	var big: Dictionary = saved.duplicate(true)
	var waiting: Array = []
	for index: int in CurioCase.carry_limit() + 2:
		waiting.append({ "id": CurioCase.curio_id(3, index), "holder": FRIEND })
	var on_shelf: Array = []
	for index: int in CurioCase.shelf_size() + 3:
		on_shelf.append(CurioCase.curio_id(index + 10, CurioCase.finds_per_day()))
	big["curios"] = { CurioCase.UNTESTED: waiting, CurioCase.SHELF: on_shelf }
	big["hullabaloo_finds_taken"] = { "day": day, "ids": [CurioCase.find_id(CurioCase.finds_per_day())] }
	big["boasts"] = { "total": 40, "day": day, "today": CurioCase.boasts_per_day() + 2 }
	var why: String = other.farm_from_dict(big)
	if why != "" or other.curios != big["curios"] or CurioCase.boasts_left(other.boasts, day) != 0:
		return "A farm saved under larger limits must load whole: '%s'" % why
	if CurioCase.shelf(other.curios, gs.world_seed).size() != on_shelf.size():
		return "Every gadget on the larger shelf must still be read."
	var after: Array = CurioCase.with_shelved(other.curios, gs.world_seed, waiting[0]["id"])
	if after[0][CurioCase.SHELF].size() != CurioCase.shelf_size() or after[0][CurioCase.SHELF][-1] != waiting[0]["id"] or after[1] == "":
		return "The next gadget must bring the shelf down to %d." % CurioCase.shelf_size()
	return ""


func test_save_load_old_and_damaged_saves() -> String:
	return _on_moon(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		_prove(gs, 0)
		_prove(gs, 1)
		gs.take_hullabaloo_find(CurioCase.find_id(2), day, FRIEND)
		var saved: Dictionary = gs.farm_to_dict()
		for answer: String in ["answer", "lives_up", "readings", "verdict", "stamp"]:
			if var_to_str([saved["curios"], saved["boasts"], saved["hullabaloo_finds_taken"]]).contains(answer):
				return "The farm must not hold a gadget's answer or verdict ('%s')." % answer
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var why: String = other.farm_from_dict(saved)
		var problem: String = ""
		if why != "" or other.curios != gs.curios or other.boasts != gs.boasts or other.hullabaloo_finds_taken != gs.hullabaloo_finds_taken \
				or CurioCase.shelf(other.curios, other.world_seed).size() != 2 or CurioCase.boasts_total(other.boasts) != 2:
			problem = "A save must bring the mountain, the gadgets and the Boasts back: '%s'" % why
		if problem == "":
			var old: Dictionary = saved.duplicate(true)
			for field: String in ["hullabaloo_finds_taken", "curios", "boasts"]:
				old.erase(field)
			why = other.farm_from_dict(old)
			if why != "" or not other.curios.is_empty() or not other.boasts.is_empty() or not other.hullabaloo_finds_taken.is_empty() \
					or CurioCase.boasts_left(other.boasts, day) != 6 or not CurioCase.shelf(other.curios, other.world_seed).is_empty():
				problem = "An old save without them must load empty: '%s'" % why
		if problem == "":
			gs.hullabaloo_finds_taken = { "day": day - 1, "ids": [CurioCase.find_id(0)] }
			if not (gs.farm_to_dict()["hullabaloo_finds_taken"] as Dictionary).is_empty():
				problem = "Yesterday's taken finds must be pruned on save."
		var first: String = CurioCase.curio_id(day, 0)
		var held: Dictionary = { "id": CurioCase.curio_id(day, 2), "holder": FRIEND }
		var many: Array = []
		for index: int in CurioCase.MAX_UNTESTED + 1:
			many.append({ "id": CurioCase.curio_id(index, 1), "holder": FRIEND })
		var long_shelf: Array = []
		for index: int in CurioCase.MAX_SHELF + 1:
			long_shelf.append(CurioCase.curio_id(index, 0))
		if problem == "":
			problem = _larger_limits(gs, saved, other)
		var damaged: Array = [
			["hullabaloo_finds_taken", []], ["hullabaloo_finds_taken", { "day": day }], ["hullabaloo_finds_taken", { "day": -1, "ids": [] }],
			["hullabaloo_finds_taken", { "day": float(day), "ids": [] }], ["hullabaloo_finds_taken", { "day": day, "ids": ["rm_f32"] }],
			["hullabaloo_finds_taken", { "day": day, "ids": ["rm_f1", "rm_f1"] }], ["hullabaloo_finds_taken", { "day": day, "ids": [1] }],
			["hullabaloo_finds_taken", { "day": day, "ids": [], "more": 1 }],
			["curios", []], ["curios", { "untested": [] }], ["curios", { "untested": {}, "shelf": [] }], ["curios", { "untested": [], "shelf": [], "more": [] }],
			["curios", { "untested": [first], "shelf": [] }], ["curios", { "untested": [{ "id": "h1_32", "holder": FRIEND }], "shelf": [] }],
			["curios", { "untested": [{ "id": first, "holder": "" }], "shelf": [] }], ["curios", { "untested": [{ "id": first, "holder": 7 }], "shelf": [] }],
			["curios", { "untested": [{ "id": first }], "shelf": [] }], ["curios", { "untested": [{ "id": first, "holder": FRIEND, "answer": 1.0 }], "shelf": [] }],
			["curios", { "untested": [held, held], "shelf": [] }], ["curios", { "untested": [held], "shelf": [held["id"]] }],
			["curios", { "untested": many, "shelf": [] }], ["curios", { "untested": [], "shelf": long_shelf }],
			["curios", { "untested": [], "shelf": [first, first] }], ["curios", { "untested": [], "shelf": ["nothing"] }], ["curios", { "untested": [], "shelf": [3] }],
			["boasts", []], ["boasts", { "total": 2 }], ["boasts", { "total": 2.0, "day": day, "today": 1 }], ["boasts", { "total": NAN, "day": day, "today": 1 }],
			["boasts", { "total": -1, "day": day, "today": 0 }], ["boasts", { "total": 1, "day": day, "today": 2 }],
			["boasts", { "total": 2, "day": -3, "today": 1 }], ["boasts", { "total": 2, "day": day, "today": 1, "credits": 5 }],
		]
		for row: Array in damaged:
			if problem == "":
				var bad: Dictionary = saved.duplicate(true)
				bad[row[0]] = row[1]
				if other.farm_from_dict(bad) == "":
					problem = "A damaged '%s' must be refused: %s" % [row[0], row[1]]
		other.free()
		return problem)


func test_too_late_for_a_wrong_answer_refuses_for_free() -> String:
	var held: bool = GameClock.morning_waits
	var problem: String = _on_moon(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		gs.take_hullabaloo_find(CurioCase.find_id(0), day, HOST)
		var curio: String = CurioCase.curio_id(day, 0)
		GameClock.morning_waits = true
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 5.5)
		var at: float = GameClock.elapsed_days
		for off: float in [0.0, 55.5]:
			var late: Dictionary = gs.test_curio(curio, _test_of(gs, curio), _answer(gs, curio) + off)
			if not late.get("refused", false) or late["reason"] != GameState.NO_TIME_TONIGHT:
				return "No hour is left tonight, right or wrong: %s" % late
		if GameClock.elapsed_days != at or CurioCase.untested(gs.curios, gs.world_seed).size() != 1 or not gs.boasts.is_empty():
			return "Too late must cost nothing and change nothing."
		return "")
	GameClock.morning_waits = held
	return problem
