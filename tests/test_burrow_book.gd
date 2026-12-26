extends RefCounted
## Slice 513. Use the same farms, clocks and room as the walk tests.

const HomesTest = preload("res://tests/test_burrow_homes.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const KIND: String = "curlyhair"
const TREE: String = "crystal_weaver"
const OTHER: String = "mexican_redknee"


func _book() -> Dictionary:
	var book: Dictionary = SoilTest.new()._book("beds")
	book.merge({ "stage": "walkout", "day": 3, "hatched": [KIND, TREE, OTHER],
		"homes": { KIND: { "count": 6, "day": 1, "walk": 2.5 } } }, true)
	return book


func _card(number: int, kind: String, day: int, filled: int = 0) -> Dictionary:
	return { "number": number, "kind": kind, "day": day, "filled": filled }


func _said(answer: Dictionary, key: String, ok: bool = false) -> bool:
	return answer == { "ok": ok, "line": BurrowCase.line(key) } and answer["line"] != ""


func test_spells_are_four_days_and_the_same_after_midnight_on_both_screens() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var book: Dictionary = farm.burrow_end_state.duplicate(true)
		for kind: String in BurrowSoil.KINDS:
			var spells: Array[String] = []
			for door: int in range(1, 7):
				var spell: String = ""
				for day: int in range(1, 61):
					GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 20.0)
					var closed: bool = BurrowBook.is_closed(kind, door, GameClock.get_day_index())
					GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 2.0)
					FarmCommands.guest = true
					var same: bool = BurrowBook.is_closed(kind, door, GameClock.get_day_index()) == closed
					FarmCommands.guest = false
					if not same:
						return "Different door after midnight: %s, %d, day %d." % [kind, door, day]
					if closed and not BurrowBook.is_closed(kind, door, day - 1):
						for offset: int in 5:
							if BurrowBook.is_closed(kind, door, day + offset) != (offset < 4):
								return "Spell length at %s door %d, day %d." % [kind, door, day]
					spell += "C" if closed else "."
				if spell.count("C") != 12 or spell in spells:
					return "Expected a separate four days in twenty: %s, %d, %s." % [kind, door, spell]
				spells.append(spell)
		return "" if farm.burrow_end_state == book else "Looking at a door wrote to the book.")


func test_room_and_count_agree_at_every_door() -> String:
	return await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, _scene: WalkAreaScene) -> String:
		var room := world._tree().get_first_node_in_group(BurrowEndRoom.GROUP) as BurrowEndRoom
		var book: Dictionary = _book()
		for kind: String in BurrowSoil.KINDS:
			book["homes"][kind] = { "count": 6, "day": 1, "walk": 2.5 }
		GameState.burrow_end_state = book
		GameState.burrow_end_changed.emit()
		for day: int in range(4, 64):
			for hour: float in [20.0, 1.0, 12.0]:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, hour)
				room._process(0.0)
				for i: int in BurrowSoil.KINDS.size():
					var kind: String = BurrowSoil.KINDS[i]
					var group: Node = room.get_node("Bay%d/Home" % (i + 1))
					var up: bool = SpiderHabits.part_now(kind) != SpiderHabits.Part.DAY
					var visible: int = 0
					for door: int in range(1, 7):
						var closed: bool = BurrowBook.is_closed(kind, door, day)
						var spider := group.get_node("Young%d" % (7 - door)) as Node3D
						var veil := group.get_node("Mouth%d/Veil" % door) as MeshInstance3D
						if veil.is_visible_in_tree() != closed or spider.is_visible_in_tree() != (up and not closed):
							return "Wrong veil or spider at %s door %d on day %d at %s." % [kind, door, day, hour]
						if spider.visible:
							visible += 1
					if visible != BurrowBook.at_home(kind, 6, day):
						return "Counting %s on day %d disagrees with the room." % [kind, day]
		for home: Dictionary in book["homes"].values():
			home["walk"] = GameClock.elapsed_days - 0.95 / GameClock.HOURS_PER_DAY
		room._process(0.0)
		for veil: Node in room.find_children("Veil", "MeshInstance3D", true, false):
			if (veil as Node3D).visible:
				return "A door closed before the line finished."
		return "")


func test_round_refusals_in_order_are_free() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.burrow_end_state = _book()
		var state: Dictionary = farm.burrow_end_state
		var told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: told.append(1))
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 12.0)
		FarmCommands.guest = true
		var guest: Dictionary = farm.burrow_round(TREE, 1, -1)
		FarmCommands.guest = false
		HomesTest.new()._stand(walkers, GameState.HOST_PLAYER_ID, "cards")
		if not _said(guest, "not_host") or not _said(farm.burrow_round(TREE, 1, -1), "too_far_bays"):
			return "The host checks the station first."
		SoilTest.new()._at(farm, "bays")
		if not _said(farm.burrow_round(TREE, 1, -1), "home/kind") or not _said(farm.burrow_round(OTHER, 1, -1), "round/wait"):
			return "Only the six bays with a home can be counted."
		for walk: float in [-1.0, GameClock.elapsed_days]:
			state["homes"][OTHER] = { "count": 1, "day": 1, "walk": walk }
			if not _said(farm.burrow_round(OTHER, 1, -1), "round/wait"):
				return "The whole line must finish first."
		if not _said(farm.burrow_round(KIND, 1, -1), "round/dusk"):
			return "By day the answer is dusk."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
		var start: float = GameClock.elapsed_days
		var before: Dictionary = state.duplicate(true)
		var wrong: int = (BurrowBook.at_home(KIND, 6, 12) + 1) % 7
		for row: Array in [[11, -1, "day"], [13, 0, "day"], [12, -1, "bad"], [12, 7, "bad"], [12, wrong, "wrong"]]:
			var answer: Dictionary = farm.burrow_round(KIND, row[0], row[1])
			if not _said(answer, "round/" + row[2]) or GameClock.elapsed_days != start or before != state:
				return "Round %s was not refused free: %s." % [row, answer]
		return "" if told.is_empty() else "A refusal sent a signal.")


func test_three_evenings_and_only_the_last_three() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.burrow_end_state = _book()
		var told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: told.append(1))
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var expected: Array = []
		var days: Array[int] = [12, 15, 20, 28]
		for i: int in days.size():
			var day: int = days[i]
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 20.0)
			if SpiderHabits.part_now(KIND) != SpiderHabits.Part.DUSK:
				return "Expected dusk."
			var seen: int = BurrowBook.at_home(KIND, 6, day)
			var now: float = GameClock.elapsed_days
			var first: Dictionary = farm.burrow_round(KIND, day, seen)
			expected.append({ "day": day, "seen": seen })
			if i > 2:
				expected.pop_front()
			if not first["ok"] or farm.burrow_end_state["rounds"] != { KIND: expected } or now != GameClock.elapsed_days:
				return "Wrong record: %s, %s." % [first, farm.burrow_end_state]
			var before: Dictionary = farm.burrow_end_state.duplicate(true)
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 1.0)
			# Story counts can be read back. The fourth evening is the first paid one.
			var repeat: Dictionary = first.duplicate()
			if i == 3:
				if not _said(first, "round/logged", true) or before.get("doors_day") != day:
					return "The fourth evening needs its own entry."
				repeat.ok = false
			if repeat != farm.burrow_round(KIND, day, seen) or not _said(farm.burrow_round(KIND, day, (seen + 1) % 7), "round/written") \
					or farm.burrow_end_state != before or told.size() != i + 1:
				return "Only the first press writes and tells."
			if farm.burrow_end_stage != ("walkout" if i < 2 else "counted") or (i >= 2 and before["day"] != days[2]):
				return "Only the third evening moves the stage."
		return "" if xp == farm.lab_xp and credits == farm.credits else "A count paid something.")


func test_first_card_then_a_week_from_posting_or_filling() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var phone: int = farm.phone_count
		BurrowCase.dawn(farm, 11)
		if not farm.burrow_end_state["order"].is_empty():
			return "A card before the walk."
		farm.burrow_end_state = _book()
		var book: Dictionary = farm.burrow_end_state
		book["hatched"].insert(1, KIND + "+" + OTHER)
		FarmCommands.guest = true
		BurrowCase.dawn(farm, 12)
		FarmCommands.guest = false
		if not book["order"].is_empty() or phone != farm.phone_count:
			return "A guest posted a card."
		SoilTest.new()._at(farm, "cards")
		farm.pairing_state["slings"] = { TREE: 6 }
		for day: int in range(12, 37):
			GameClock.elapsed_days = float(day - 1)
			BurrowCase.dawn(farm, day)
			var wanted: Dictionary = _card(1, KIND, 12)
			if day >= 19:
				wanted = _card(2, TREE, 19, 22 if day > 22 else 0)
			if day >= 29:
				wanted = _card(3, OTHER, 29)
			if day >= 36:
				wanted = _card(4, KIND, 36)
			if wanted != book["order"] or farm.phone_count != phone + 1:
				return "Day %d, wanted %s with one call, got %s." % [day, wanted, book["order"]]
			if day == 22 and not farm.burrow_order(2, TREE)["ok"]:
				return "Tree kinds can go to the other keeper."
		return "" if book["sold"] == 6 and Pairing.sling_count(farm) == 0 else "An unanswered card cost stock.")


func test_filled_card_pays_once_even_with_six_left() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.burrow_end_state = _book()
		var book: Dictionary = farm.burrow_end_state
		if not _said(farm.burrow_order(1, KIND), "too_far_cards"):
			return "The board must be in reach."
		SoilTest.new()._at(farm, "cards")
		if not _said(farm.burrow_order(1, KIND), "order/none"):
			return "There is no card yet."
		var credits: int = farm.credits
		var now: float = GameClock.elapsed_days
		book["sold"] = 7
		book["order"] = _card(2, KIND, 10)
		var told: Array[String] = []
		farm.pairing_changed.connect(func() -> void: told.append("pairing"))
		farm.burrow_end_changed.connect(func() -> void: told.append("book"))
		farm.pairing_state["slings"] = { KIND: 5, OTHER: 8 }
		if not _said(farm.burrow_order(1, KIND), "order/changed") or not _said(farm.burrow_order(2, OTHER), "order/changed") \
				or not _said(farm.burrow_order(2, KIND), "order/short") or farm.credits != credits or book["sold"] != 7 \
				or book["order"]["filled"] != 0 or farm.pairing_state["slings"] != { KIND: 5, OTHER: 8 } or not told.is_empty():
			return "A stale or short order was not refused free."
		farm.pairing_state["slings"][KIND] = 12
		var first: Dictionary = farm.burrow_order(2, KIND)
		var second: Dictionary = farm.burrow_order(2, KIND)
		if not first["ok"] or not _said(second, "order/already", true) or not _said(farm.burrow_order(1, KIND), "order/changed") \
				or farm.credits != credits + 72 or book["sold"] != 13 or book["order"] != _card(2, KIND, 10, 12) \
				or farm.pairing_state["slings"] != { KIND: 6, OTHER: 8 } or told != ["pairing", "book"] or GameClock.elapsed_days != now:
			return "One sale only: %s, %s, %s, %s." % [first, second, book, told]
		return "")


func test_the_commands_accept_only_the_named_arguments() -> String:
	for args: Array in [[], [KIND, true, 1], [KIND, 7, 1.0], [KIND, 7, 1, "player_2"], [0, 7, 1]]:
		if FarmCommands.problem(&"burrow_round", args) == "":
			return "Bad round accepted: %s." % [args]
	for args: Array in [[], [true, KIND], [1.0, KIND], [1, 7], [1, KIND, "player_2"]]:
		if FarmCommands.problem(&"burrow_order", args) == "":
			return "Bad order accepted: %s." % [args]
	return ""


func _counted() -> Dictionary:
	var state: Dictionary = _book()
	state["stage"] = "counted"
	state["day"] = 17
	state["rounds"] = { KIND: [{ "day": 6, "seen": 0 }, { "day": 12, "seen": 6 }, { "day": 17, "seen": 4 }] }
	state["order"] = _card(7, TREE, 16, 19)
	return state


func test_four_seven_eight_ten_and_eleven_keys_load_and_mend() -> String:
	return HomesTest.new()._with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var save: Dictionary = farm.farm_to_dict()
		for keys: int in [4, 7, 8, 10, 11]:
			var state: Dictionary = _counted() if keys >= 10 else _book()
			state.erase("rogue_mornings")
			state.erase("sign")
			state.erase("last")
			if keys == 11:
				state["signed"] = 18  # A clock behind it.
			else:
				state.erase("signed")
			if keys < 10:
				state.erase("rounds")
				state.erase("order")
			if keys < 8:
				state.erase("homes")
				state["stage"] = "beds"
			if keys == 4:
				state["stage"] = "met"
				for key: String in ["bays", "records", "probes"]:
					state.erase(key)
			if state.size() != keys:
				return "Setup: %d keys, not %d." % [state.size(), keys]
			save["burrow_end_state"] = state
			var wanted: Dictionary = BurrowCase.clean()
			wanted.merge(state.duplicate(true), true)
			if keys == 11:
				wanted["signed"] = 12
			if keys >= 10:
				wanted["day"] = 12
				wanted["rounds"][KIND][2]["day"] = 12
				wanted["order"] = _card(7, TREE, 12, 12)
			var why: String = HomesTest.new()._loaded(save, func(other: GameStateScript) -> String:
				var book: Dictionary = other.burrow_end_state
				if book.size() != 14 or book != wanted or BurrowCase.problem(book) != "":
					return "Wrong book for %d keys: %s." % [keys, book]
				if keys >= 10:
					if not _said(other.burrow_order(7, TREE), "too_far_cards"):
						return "Reach must still be checked on a filled card."
					if book["rounds"][KIND][1]["day"] != 12 or state["order"]["day"] != 16:
						return "The repair changed the source or reordered days."
				return "")
			if why != "":
				return why
		return "")


func test_every_bad_round_and_order_is_refused_without_data() -> String:
	var soil := SoilTest.new()
	var valid: Dictionary = _counted()
	var row: Dictionary = valid["rounds"][KIND][0]
	var card: Dictionary = valid["order"]
	var bad: Array[Dictionary] = []
	for keys: int in [5, 6, 8, 9]:
		var partial: Dictionary = valid.duplicate(true)
		for key: String in BurrowCase.KEYS.slice(keys):
			partial.erase(key)
		bad.append(partial)
	for key: String in ["order", "rounds"]:
		var wrong_keys: Dictionary = valid.duplicate(true)
		wrong_keys.erase(key)
		wrong_keys["extra"] = {}
		bad.append(wrong_keys)
	var unwalked: Dictionary = _book()
	unwalked["homes"][OTHER] = { "count": 1, "day": 1, "walk": -1.0 }
	unwalked["rounds"] = { OTHER: [row] }
	bad.append(unwalked)
	bad.append(soil._with(soil._book("beds"), "order", card))
	bad.append(soil._with(valid, "rounds", { KIND: [row, row] }))
	bad.append(soil._with(valid, "rounds", {}))
	var small: Dictionary = _book()
	small["homes"][KIND]["count"] = 2
	small["rounds"] = { KIND: [{ "day": 4, "seen": 3 }] }
	bad.append(small)
	for rounds: Variant in [null, [], { OTHER: [row] }, { 1: [row] }, { KIND: {} }, { KIND: [] },
			{ KIND: [row, row, row, row] }, { KIND: [{ "day": 7, "seen": 1 }, row] }]:
		bad.append(soil._with(_book(), "rounds", rounds))
	for malformed: Variant in [[], false, { "day": 1 }, { "seen": 2 }, { "day": 1, "seen": 2, "more": 1 },
			{ "day": 0, "seen": 0 }, { "day": BurrowCase.MAX_DAY + 1, "seen": 0 },
			{ "day": 1, "seen": -1 }, { "day": 1, "seen": 7 }]:
		bad.append(soil._with(_book(), "rounds", { KIND: [malformed] }))
	for malformed: Variant in [null, [], { "kind": KIND }, soil._with(card, "new", 1), _card(0, KIND, 1),
			_card(BurrowCase.MAX_DAY + 1, KIND, 1), _card(1, "brazilian_black", 1), _card(1, KIND + "+" + TREE, 1),
			_card(1, KIND, 0), _card(1, KIND, BurrowCase.MAX_DAY + 1), _card(1, KIND, 5, 4), _card(1, KIND, 1, -1),
			_card(1, KIND, 1, BurrowCase.MAX_DAY + 1)]:
		bad.append(soil._with(_book(), "order", malformed))
	for value: Variant in [1e300, INF, NAN, 1.0, 0.0, true, false, null, "1"]:
		for key: String in ["day", "seen"]:
			bad.append(soil._with(_book(), "rounds", { KIND: [soil._with(row, key, value)] }))
		for key: String in ["kind", "number", "day", "filled"]:
			bad.append(soil._with(_book(), "order", soil._with(card, key, value)))
	var edge: Dictionary = _book()
	edge["order"] = _card(BurrowCase.MAX_DAY, KIND, BurrowCase.MAX_DAY, BurrowCase.MAX_DAY)
	edge["rounds"] = { KIND: [row, row, { "day": BurrowCase.MAX_DAY, "seen": 6 }] }
	var species: Dictionary = DataManager._records[GameState.SPECIES_TABLE]
	var words: Variant = DataManager._raw[BurrowCase.TABLE]
	var why: String = ""
	for empty: bool in [false, true]:
		if empty:
			DataManager._records[GameState.SPECIES_TABLE] = {}
			DataManager._raw[BurrowCase.TABLE] = {}
		for book: Dictionary in [valid, edge, soil._with(_book(), "order", _card(1, TREE, 1))]:
			if BurrowCase.problem(book) != "":
				why = "Valid book refused: %s." % book
		for book: Dictionary in bad:
			if BurrowCase.problem(book) == "":
				why = "Bad book accepted: %s." % book
				break
	DataManager._records[GameState.SPECIES_TABLE] = species
	DataManager._raw[BurrowCase.TABLE] = words
	return why
