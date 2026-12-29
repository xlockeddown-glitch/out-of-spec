extends "res://tests/coop_net.gd"
## Finds on Phobos Station deck 2: a daily layout of 2 to 4 with a crew note every day,
## taken through the host as deck 1's are, once each, for a little more pay; kept in the
## same saved field under ids of their own; and hidden in the scene once taken.

const PhobosTests := preload("res://tests/test_phobos_deep.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"


func _on_deck(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.lab_gates_kept = [PhobosDepth.DEEP_GATE]
	gs.set_world_seed(717171)
	gs.local_player_id = HOST
	gs.player_places[HOST] = [Shuttle.PHOBOS, 0]
	var out: Variant = body.call(gs)
	gs.free()
	GameClock.elapsed_days = held
	return out if out is String else "The test stopped early or did not return a String."


func _finds(world_seed: int) -> Array:
	return PhobosDepth2.layout(world_seed, GameClock.get_day_index())["finds"]


func test_every_day_has_finds_you_can_reach_and_a_note() -> String:
	if PhobosDepth2.layout(424242, 5) != PhobosDepth2.layout(424242, 5):
		return "Same seed and day must give the same finds."
	var counts: Dictionary = {}
	var kinds: Dictionary = {}
	for seed_index: int in 20:
		var world_seed: int = 1000 + seed_index * 7919
		for day: int in range(1, 31):
			var label: String = "seed %d day %d" % [world_seed, day]
			var data: Dictionary = PhobosDepth2.layout(world_seed, day)
			var finds: Array = data["finds"]
			var reached: Array[Vector2i] = ZoneDepth.reachable(data["grid"], PhobosDepth2.START_CELL)
			var cells: Array[Vector2i] = []
			counts[finds.size()] = true
			for index: int in finds.size():
				var find: Dictionary = finds[index]
				var cell: Vector2i = find["cell"]
				kinds[find["kind"]] = true
				if find["id"] != PhobosDepth2.find_id(index) or not PhobosDepth2.is_valid_find_id(find["id"]) or PhobosDepth.is_valid_find_id(find["id"]):
					return "Find id %s is not one of deck 2's own (%s)." % [find["id"], label]
				if not cell in reached or cell in cells or cell in [PhobosDepth2.LIFT_CELL, PhobosDepth2.START_CELL]:
					return "Find at %s is cut off, doubled or on the lift (%s)." % [cell, label]
				cells.append(cell)
				if (find["kind"] == PhobosDepth2.NOTE_KIND) != (int(find["note"]) >= 0) or int(find["note"]) >= PhobosDepth2.NOTES.size():
					return "Only station data carries a note, and a real one (%s)." % label
			if finds.is_empty() or int(finds[0]["note"]) < 0:
				return "Every day needs a crew note (%s)." % label
	counts.sort()
	if counts.keys() != range(PhobosDepth2.MIN_FINDS, PhobosDepth2.MAX_FINDS + 1):
		return "Expected every count from 2 to 4, got %s." % [counts.keys()]
	if kinds.size() != 2 or not kinds.has_all(PhobosDepth.REWARDS.keys()):
		return "Deck 2 gives deck 1's two kinds, got %s." % [kinds.keys()]
	return ""


func test_a_visit_a_day_turns_through_every_note() -> String:
	for note: String in PhobosDepth2.NOTES:
		if note == "" or PhobosDepth2.NOTES.count(note) != 1:
			return "A note is empty or repeated: '%s'" % note
	var first_day: int = 9
	var seen: Dictionary = {}
	for day: int in range(first_day, first_day + PhobosDepth2.NOTES.size()):
		var today: Dictionary = {}
		for find: Dictionary in PhobosDepth2.layout(717171, day)["finds"]:
			if int(find["note"]) >= 0:
				if today.has(find["note"]):
					return "Day %d shows one note twice." % day
				today[find["note"]] = true
		seen[PhobosDepth2.layout(717171, day)["finds"][0]["note"]] = true
	return "" if seen.size() == PhobosDepth2.NOTES.size() else "Only %d notes in as many days as there are notes." % seen.size()


func test_a_find_pays_once_more_than_deck_1_and_only_on_the_decks() -> String:
	return _on_deck(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		var finds: Array = _finds(gs.world_seed)
		var fid: String = finds[0]["id"]
		var kind: String = finds[0]["kind"]
		var start: int = gs.credits
		if gs.take_phobos_find(fid, day) == "":
			return "A deck 2 find must be refused from the hub."
		gs.enter_phobos_deep()
		if gs.take_phobos_find(fid, day - 1) == "" or gs.take_phobos_find("d2_f9", day) == "":
			return "Yesterday's deck and an unknown find must be refused."
		if gs.credits != start or not gs.phobos_finds_taken_today().is_empty():
			return "A refused take must change nothing."
		# Still dusty from the trip down: the cut applies on deck 2 as well.
		var dusty_pay: int = PhobosDepth2.reward_credits(kind, true)
		if PhobosTests.take_at_case(gs, fid, day) != "" or gs.credits != start + dusty_pay:
			return "A dusty take must pay %d, got %d." % [dusty_pay, gs.credits - start]
		if gs.take_phobos_find(fid, day) == "" or gs.credits != start + dusty_pay:
			return "A second take must be refused and pay nothing."
		if int((gs.action_counts.get(HOST, {}) as Dictionary).get(gs.FIND_PREFIX + Shuttle.PHOBOS + ":" + kind, {}).get("count", 0)) != 1:
			return "The find must count as a Phobos find of its kind."
		gs.wipe_phobos_dust()
		var before: int = gs.credits
		var next_kind: String = finds[1]["kind"]
		if PhobosTests.take_at_case(gs, finds[1]["id"], day) != "" or gs.credits - before != PhobosDepth.reward_credits(next_kind) + PhobosDepth2.EXTRA_CREDITS:
			return "A clean take must pay deck 1's price plus the extra, got %d." % (gs.credits - before)
		if dusty_pay >= PhobosDepth2.reward_credits(kind) or dusty_pay <= PhobosDepth.reward_credits(kind, true):
			return "Dust must cut the pay, and deck 2 must still beat deck 1."
		# Deck 1's finds of the same number are still there, at deck 1's price.
		var upstairs: Dictionary = PhobosDepth.layout(gs.world_seed, day)["finds"][0]
		before = gs.credits
		if PhobosTests.take_at_case(gs, upstairs["id"], day) != "" or gs.credits - before != PhobosDepth.reward_credits(upstairs["kind"]):
			return "Taking deck 2's find must leave deck 1's alone."
		return "")


## Gauge blocks lie on deck 1 only: on a day when a deck 1 find holds one, taking
## everything on deck 2 gives none.
func test_deck_2_never_holds_a_gauge_block() -> String:
	return _on_deck(func(gs: GameStateScript) -> String:
		var day: int = 0
		for other_day: int in range(7, 200):
			if PhobosDepth.block_find_id(gs.world_seed, PhobosDepth.layout(gs.world_seed, other_day)) != "":
				day = other_day
				break
		if day == 0:
			return "No deck 1 find holds a block in 200 days."
		GameClock.elapsed_days = float(day - 1) + 0.25
		gs.enter_phobos_deep()
		for find: Dictionary in _finds(gs.world_seed):
			var why: String = PhobosTests.take_at_case(gs, find["id"], day)
			if why != "" or not gs.found_blocks.is_empty():
				return "Deck 2's %s must give no block: '%s' %s" % [find["id"], why, gs.found_blocks]
		PhobosTests.take_at_case(gs, PhobosDepth.block_find_id(gs.world_seed, PhobosDepth.layout(gs.world_seed, day)), day)
		return "" if gs.found_blocks.size() == 1 else "Deck 1's own find must still give its block.")


func test_saves_keep_them_and_old_saves_load() -> String:
	return _on_deck(func(gs: GameStateScript) -> String:
		var day: int = GameClock.get_day_index()
		var upstairs: String = PhobosDepth.layout(gs.world_seed, day)["finds"][0]["id"]
		var fid: String = _finds(gs.world_seed)[0]["id"]
		gs.enter_phobos_deep()
		PhobosTests.take_at_case(gs, upstairs, day)
		var old_save: Dictionary = gs.farm_to_dict()  # as a build without deck 2 finds writes it
		PhobosTests.take_at_case(gs, fid, day)
		var new_save: Dictionary = gs.farm_to_dict()
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = ""
		var why: String = other.farm_from_dict(new_save)
		if why != "" or other.phobos_finds_taken_today() != [upstairs, fid]:
			problem = "A save must keep both decks' finds: '%s' %s" % [why, other.phobos_finds_taken_today()]
		why = other.farm_from_dict(old_save)
		if problem == "" and (why != "" or other.phobos_finds_taken_today() != [upstairs]):
			problem = "An old save must load: '%s'" % why
		for ids: Array in [["d2_f4"], ["d3_f0"], [fid, fid]]:
			var bad: Dictionary = new_save.duplicate(true)
			bad["phobos_finds_taken"] = { "day": day, "ids": ids }
			if problem == "" and other.farm_dict_problem(bad) == "":
				problem = "A save with find ids %s must be refused." % [ids]
		other.free()
		return problem)


func test_a_guest_takes_one_through_the_host() -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = 6.25
	var host: Node = _host()
	var farm: GameStateScript = host.commands.state
	farm.lab_gates_kept = [PhobosDepth.DEEP_GATE]
	for who: String in [HOST, GUEST]:
		farm.player_places[who] = [Shuttle.PHOBOS, 0]
	var guest: Node = _guest(host)
	var day: int = GameClock.get_day_index()
	var find: Dictionary = _finds(farm.world_seed)[0]
	var fid: String = find["id"]
	var problem: String = ""
	var early: Array = _request(guest, &"take_phobos_find", [fid, day])
	_until(func() -> bool: return not early.is_empty())
	if early.is_empty() or early == [""]:
		problem = "A guest in the hub must be refused: %s" % [early]
	farm.enter_phobos_deep(HOST)
	farm.enter_phobos_deep(GUEST)
	var before: int = farm.credits
	var held_poses := CoopWalkers.on_moon.duplicate()
	CoopWalkers.on_moon[GUEST] = PhobosTests.at_case(find)
	var got: Array = _request(guest, &"take_phobos_find", [fid, day])
	_until(func() -> bool: return not got.is_empty())
	CoopWalkers.on_moon = held_poses
	if problem == "" and (got != [""] or farm.credits - before != PhobosDepth2.reward_credits(find["kind"], true)):
		problem = "The host must take and pay a guest's find: %s, %d credits" % [got, farm.credits - before]
	if problem == "" and farm.take_phobos_find(fid, day, HOST) == "":
		problem = "What a guest took must be gone for the host."
	# The guest's own copy learns it from the host's update.
	var state: GameStateScript = guest.commands.state
	if problem == "" and not state.phobos_finds_taken_today().is_empty():
		problem = "A guest must not record a find itself."
	var heard: Array[int] = [0]
	state.phobos_finds_changed.connect(func() -> void: heard[0] += 1)
	FarmCommands.guest = true
	var why: String = FarmSync.update(FarmSync.capture(farm), state)
	FarmCommands.guest = false
	if problem == "" and (why != "" or heard[0] < 1 or state.phobos_finds_taken_today() != [fid]):
		problem = "The guest must be sent the taken find: '%s' %s" % [why, state.phobos_finds_taken_today()]
	GameClock.elapsed_days = held
	return _finish(problem)


## Opens the real scene, takes the first find by hand, and hides one another player took.
func test_scene_shows_takes_and_hides_finds() -> String:
	var held: Dictionary = {}
	for field: String in ["shuttle_trips", "player_places", "_on_phobos_deck", "_phobos_wiped", "phobos_finds_taken", "action_counts", "prospect_log", "player_skill_xp"]:
		held[field] = (GameState.get(field) as Dictionary).duplicate(true)
	var held_credits: int = GameState.credits
	var held_clock: float = GameClock.elapsed_days
	var me: String = GameState.local_player_id
	GameClock.elapsed_days = 6.25
	GameState.shuttle_trips[me] = { "moon": Shuttle.PHOBOS, "ends_at": 1.0e9 }
	GameState.player_places[me] = [Shuttle.PHOBOS, 0]
	GameState._on_phobos_deck[me] = PhobosDepth.DEPTH
	GameState._phobos_wiped.erase(me)
	GameState.phobos_finds_taken = {}
	var deck: PhobosDeep2 = (load(PhobosDeep2.SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(deck)
	var finds: Array = _finds(GameState.world_seed)
	var problem: String = ""
	deck._process(0.0)
	if deck.find_nodes.size() != finds.size() or deck.find_clicks.size() != finds.size():
		problem = "The deck must show all %d finds, got %d." % [finds.size(), deck.find_nodes.size()]
	elif not deck.dusty or deck._hint.text != PhobosDepth2.DUSTY_TEXT or not deck._clock.text.ends_with("[DUSTY]"):
		problem = "Arriving dusty must say so: '%s' '%s'" % [deck._hint.text, deck._clock.text]
	if problem == "":
		var click: Clickable = deck.find_clicks[0]
		var before: int = GameState.credits
		deck.walker.position = click.position + Vector3(PhobosDepth2.REACH_M + 1.0, 0.0, 0.0)
		click.clicked.emit()
		if GameState.credits != before or deck._hint.text != PhobosDepth2.TOO_FAR_TEXT:
			problem = "A find out of reach must not be taken."
		# Put a bulkhead between the live walker and the case, within clicking distance.
		var grid: PackedStringArray = deck.layout_data.grid.duplicate()
		var cell: Vector2i = finds[0].cell
		var side := 1 if cell.x < PhobosDepth2.WIDTH / 2 else -1
		var row: String = grid[cell.y]
		row[cell.x + side] = "#"
		row[cell.x + 2 * side] = "."
		deck.layout_data.grid[cell.y] = row
		deck.walker.position = click.position + Vector3.RIGHT * side * PhobosDepth2.REACH_M
		var held_link := [FarmCommands.guest, FarmCommands.remote]
		var asked: Array[StringName] = []
		FarmCommands.guest = true
		FarmCommands.remote = func(action: StringName, _args: Array) -> String:
			asked.append(action)
			return "Blocked."
		deck._hint.text = ""
		click.clicked.emit()
		FarmCommands.guest = held_link[0]
		FarmCommands.remote = held_link[1]
		deck.layout_data.grid = grid
		if not asked.is_empty() or deck._hint.text != PhobosDepth2.TOO_FAR_TEXT:
			problem = "Deck 2 sent a take through a bulkhead."
		deck.walker.position = click.position
		CoopWalkers.moon_moved(CoopWalkers.MOON_DECK_2, click.position, 0.0, 0.0)
		click.clicked.emit()
		await (Engine.get_main_loop() as SceneTree).process_frame
		var pay: int = PhobosDepth2.reward_credits(finds[0]["kind"], true)
		var note: String = PhobosDepth2.NOTES[finds[0]["note"]]
		if problem == "" and (GameState.credits - before != pay or not str(pay) in deck._hint.text or not note in deck._hint.text):
			problem = "Taking it must pay %d and show its note: '%s'" % [pay, deck._hint.text]
		if problem == "" and (deck.find_nodes[0].visible or click.enabled or click.collision_layer != 0 or not deck.find_nodes[1].visible):
			problem = "Only the taken find must go."
	if problem == "":
		GameState.phobos_finds_taken = PhobosDepth.with_taken(GameState.phobos_finds_taken, GameClock.get_day_index(), finds[1]["id"])
		GameState.phobos_finds_changed.emit()
		if deck.find_nodes[1].visible or deck.find_clicks[1].enabled:
			problem = "A find another player took must go from this screen."
	deck.get_parent().remove_child(deck)
	deck.free()
	if problem == "" and GameState.phobos_finds_changed.get_connections().any(func(c: Dictionary) -> bool: return (c["callable"] as Callable).get_method() == &"_show_finds"):
		problem = "Leaving the deck must drop its find signal."
	for field: String in held:
		GameState.set(field, held[field])
	GameState.credits = held_credits
	GameClock.elapsed_days = held_clock
	return problem


func test_taken_text_never_claims_an_amount_it_did_not_see() -> String:
	var kind: String = PhobosDepth2.NOTE_KIND
	var full: int = PhobosDepth2.reward_credits(kind)
	if not "%s CR." % SP811.integer(full) in PhobosDepth2.taken_text(kind, full, -1) or not "dusty" in PhobosDepth2.taken_text(kind, PhobosDepth2.reward_credits(kind, true), -1):
		return "A plain and a dusty pay must each be named."
	if PhobosDepth2.taken_text(kind, 999, -1) != "Took station data.":
		return "Another change to the wallet must not be claimed as pay."
	return "" if PhobosDepth2.NOTES[3] in PhobosDepth2.taken_text(kind, 999, 3) else "The note must show either way."
