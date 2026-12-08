extends RefCounted
## Slice 196: the Aquifer take answers in fields (AquiferDepth.find_result), so no screen
## reads the wording of a reply. World seed and clock are pinned for every test.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const SceneKit: GDScript = preload("res://tests/test_hazard_hint_scenes.gd")
const HOST := "player_1"
const GUEST := "player_2"
const SEED: int = 424242
const ZONE: String = "flooded_aquifer"
const START_DAY: int = 1


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.lab_xp = gs.xp_for_level(24)
	gs.credits = 1000
	gs.crystal_ore = 20
	gs.pump_owned = true
	gs.lifts_repaired = { ZONE: [3] }
	return gs


func _rover_at(gs: GameStateScript, depth: int, find: Dictionary, grid: Array, who: String = HOST) -> void:
	gs.rover_zone = ZONE
	gs.rover_lent = true
	gs.rover_depth = depth
	gs.rover_transforms[gs.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, TunnelRock.at_in(grid, find["cell"]))
	gs.player_places[who] = [ZONE, depth]


func _drain(gs: GameStateScript, depth: int, day: int) -> Dictionary:
	for plain: String in AquiferDepth.POOL_IDS:
		gs.pools_drained = ZoneDepth.with_taken(gs.pools_drained, ZONE, day, AquiferDepth.storage_id(depth, plain))
	return AquiferDepth.layout(SEED, depth, day, AquiferDepth.drained_today(gs.pools_drained, day))


func _fill(gs: GameStateScript, gaps: int) -> void:
	var cells: Array[Vector2i] = MineDepth.block_cells(SEED)
	for cell: Vector2i in cells.slice(0, GaugeSet.size_count() - gaps):
		gs.found_blocks[cell] = true


## First unsealed deep find from START_DAY: `want_case`, and `wading` 0 = dry, 1 = wades the pack.
func _pick(want_case: bool, wading: int) -> Dictionary:
	for offset: int in 250:
		var day: int = START_DAY + offset
		for depth: int in [4, 5, 6]:
			var data: Dictionary = AquiferDepth.layout(SEED, depth, day)
			for find: Dictionary in data["finds"]:
				if (str(find["kind"]) == AquiferDepth.CASE) != want_case or AquiferDepth.seal_problem(data, str(find["id"])) != "":
					continue
				if AquiferDepth.wades_to(data, data["start"], find["cell"]) != (wading == 1):
					continue
				return { "day": day, "depth": depth, "data": data, "find": find }
	return {}


## A state at the picked find, the clock set to its day (the caller restores it).
func _at(pick: Dictionary, drained: bool, gaps: int, supplies: int = 2) -> GameStateScript:
	var gs: GameStateScript = _state()
	GameClock.elapsed_days = float(int(pick["day"]) - 1)
	gs.camp_supplies = supplies
	_fill(gs, gaps)
	var data: Dictionary = _drain(gs, int(pick["depth"]), int(pick["day"])) if drained else pick["data"]
	_rover_at(gs, int(pick["depth"]), pick["find"], data["grid"])
	return gs


func _shape(result: Dictionary, ok: bool, block: bool, wet: String) -> String:
	if AquiferDepth.result_ok(result) != ok or AquiferDepth.result_block(result) != block or AquiferDepth.result_wet(result) != wet:
		return "ok/block/wet were %s/%s/'%s', expected %s/%s/'%s' (%s)." % [AquiferDepth.result_ok(result), AquiferDepth.result_block(result), AquiferDepth.result_wet(result), ok, block, wet, result]
	return ""


func test_refusals_are_not_ok_and_carry_their_words() -> String:
	var saved: float = GameClock.elapsed_days
	var pick: Dictionary = _pick(false, 0)
	if pick.is_empty():
		return "No plain deep find in 250 days."
	var id: String = str(pick["find"]["id"])
	var day: int = int(pick["day"])
	var problems: Array[String] = []
	var gs: GameStateScript = _at(pick, true, 0)
	var wrong_day: Dictionary = gs.take_find_result(id, day - 1, HOST)
	if _shape(wrong_day, false, false, "") != "" or AquiferDepth.result_text(wrong_day) == "":
		problems.append("Wrong day: %s" % [wrong_day])
	var guest_far: Dictionary = gs.take_find_result(id, day, GUEST)
	if _shape(guest_far, false, false, "") != "" or AquiferDepth.result_text(guest_far) == "":
		problems.append("A guest who is not at the depth: %s" % [guest_far])
	gs.player_places[GUEST] = [ZONE, int(pick["depth"]) - 1]
	var guest_up: Dictionary = gs.take_find_result(id, day, GUEST)
	if _shape(guest_up, false, false, "") != "" or AquiferDepth.result_text(guest_up) == "" or not gs.finds_taken.is_empty():
		problems.append("A guest one depth up: %s" % [guest_up])
	var first: Dictionary = gs.take_find_result(id, day, HOST)
	if _shape(first, true, false, "") != "" or AquiferDepth.result_text(first) != "":
		problems.append("A plain dry find was not ok and empty: %s" % [first])
	var again: Dictionary = gs.take_find_result(id, day, HOST)
	if _shape(again, false, false, "") != "" or AquiferDepth.result_text(again) == "":
		problems.append("A find taken twice: %s" % [again])
	if gs.take_find(id, day, HOST) == "":
		problems.append("The String wrapper take_find lost the refusal text.")
	gs.free()
	GameClock.elapsed_days = saved
	return "\n".join(problems)


func test_success_fields_for_block_and_wet_pack() -> String:
	var saved: float = GameClock.elapsed_days
	var problems: Array[String] = []
	var dry_case: Dictionary = _pick(true, 0)
	var wet_case: Dictionary = _pick(true, 1)
	var wet_plain: Dictionary = _pick(false, 1)
	if dry_case.is_empty() or wet_case.is_empty() or wet_plain.is_empty():
		return "A needed Aquifer find is missing within 250 days."
	# Case with a gap, dry: the block and nothing else.
	var gs: GameStateScript = _at(dry_case, true, 1)
	var res: Dictionary = gs.take_find_result(str(dry_case["find"]["id"]), int(dry_case["day"]), HOST)
	problems.append(_shape(res, true, true, ""))
	if AquiferDepth.result_text(res) != AquiferDepth.CASE_BLOCK_REPLY:
		problems.append("Block text was '%s'." % AquiferDepth.result_text(res))
	gs.free()
	# Case with the set full, dry: ok, no block.
	gs = _at(dry_case, true, 0)
	problems.append(_shape(gs.take_find_result(str(dry_case["find"]["id"]), int(dry_case["day"]), HOST), true, false, ""))
	gs.free()
	# Case with a gap, wading: block and the spoiled-pack line.
	gs = _at(wet_case, false, 1)
	res = gs.take_find_result(str(wet_case["find"]["id"]), int(wet_case["day"]), HOST)
	problems.append(_shape(res, true, true, AquiferDepth.wet_pack_reply(true)))
	if AquiferDepth.result_text(res) != "%s %s" % [AquiferDepth.CASE_BLOCK_REPLY, AquiferDepth.wet_pack_reply(true)]:
		problems.append("Combined text was '%s'." % AquiferDepth.result_text(res))
	gs.free()
	# Wading with no rations to spoil: the plain wet line, no block.
	gs = _at(wet_plain, false, 0, 0)
	problems.append(_shape(gs.take_find_result(str(wet_plain["find"]["id"]), int(wet_plain["day"]), HOST), true, false, AquiferDepth.wet_pack_reply(false)))
	gs.free()
	GameClock.elapsed_days = saved
	problems = problems.filter(func(line: String) -> bool: return line != "")
	return "\n".join(problems)


func test_a_reply_with_other_wording_is_still_read_by_its_fields() -> String:
	var problems: Array[String] = []
	var reworded: Dictionary = { "ok": true, "block": true, "wet": "Soggy kit.", "text": "A line no build ever sent." }
	problems.append(_shape(reworded, true, true, "Soggy kit."))
	# Wording that looks like a success must not make a refusal one, nor the reverse.
	var lookalike: Dictionary = { "ok": false, "block": true, "wet": AquiferDepth.wet_pack_reply(true), "text": AquiferDepth.CASE_BLOCK_REPLY }
	problems.append(_shape(lookalike, false, false, ""))
	var refused: Dictionary = AquiferDepth.find_result(false, true, "Damp.", "No.")
	problems.append(_shape(refused, false, false, ""))
	if AquiferDepth.result_text(refused) != "No.":
		problems.append("A refusal's text was '%s'." % AquiferDepth.result_text(refused))
	var silent: Dictionary = { "ok": true, "block": false, "wet": "", "text": "Unheard-of words." }
	problems.append(_shape(silent, true, false, ""))
	for odd: Variant in ["", null, 3, "The case holds a gauge block your set was missing."]:
		if AquiferDepth.result_ok(odd) or AquiferDepth.result_block(odd) or AquiferDepth.result_wet(odd) != "":
			problems.append("A non-result %s read as a success." % [odd])
	problems = problems.filter(func(line: String) -> bool: return line != "")
	return "\n".join(problems)


func test_a_guest_asks_the_host_and_reads_the_fields_not_the_words() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _state()
	var commands: Node = CommandsScript.new()
	commands.state = gs
	commands.guest = true
	var calls: Array = []
	var sent: Array = [AquiferDepth.find_result(true, true, "Odd wet words.", "Odd block words.")]
	commands.remote = func(action: StringName, args: Array) -> Variant:
		calls.append([action, args])
		return sent[0]
	var answer: Variant = await commands.request(&"take_find_result", ["d4_f0", 5])
	if calls.size() != 1 or calls[0][0] != &"take_find_result":
		problems.append("The guest did not send take_find_result to the host once: %s." % [calls])
	problems.append(_shape(answer, true, true, "Odd wet words."))
	# A host that refuses.
	sent[0] = AquiferDepth.find_result(false, false, "", "Not today.")
	answer = await commands.request(&"take_find_result", ["d4_f0", 5])
	problems.append(_shape(answer, false, false, ""))
	if AquiferDepth.result_text(answer) != "Not today.":
		problems.append("The host's refusal text was lost: %s." % [answer])
	# An old host answering with a bare String is no answer, never a success.
	sent[0] = ""
	answer = await commands.request(&"take_find_result", ["d4_f0", 5])
	if AquiferDepth.result_ok(answer) or AquiferDepth.result_text(answer) == "":
		problems.append("A bare String reply read as a success: %s." % [answer])
	# A bad argument is refused in the same shape.
	var bad: Variant = await commands.request(&"take_find_result", [5])
	if AquiferDepth.result_ok(bad) or AquiferDepth.result_text(bad) == "":
		problems.append("A bad request was not a refusal: %s." % [bad])
	commands.free()
	gs.free()
	problems = problems.filter(func(line: String) -> bool: return line != "")
	return "\n".join(problems)


func test_the_host_runs_a_guests_take_through_the_command_and_answers_in_fields() -> String:
	var saved: float = GameClock.elapsed_days
	var pick: Dictionary = _pick(true, 0)
	if pick.is_empty():
		return "No dry deep case in 250 days."
	var problems: Array[String] = []
	var gs: GameStateScript = _at(pick, true, 1)
	gs.player_places[GUEST] = [ZONE, int(pick["depth"])]
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var id: String = str(pick["find"]["id"])
	var day: int = int(pick["day"])
	var credits: int = gs.credits
	var far: Variant = commands.execute(GUEST, &"take_find_result", [id, day - 1])
	if AquiferDepth.result_ok(far) or AquiferDepth.result_text(far) == "" or gs.credits != credits:
		problems.append("A guest's stale take was not refused in fields: %s." % [far])
	var taken: Variant = commands.execute(GUEST, &"take_find_result", [id, day])
	problems.append(_shape(taken, true, true, ""))
	if gs.credits <= credits:
		problems.append("The guest's take paid nothing.")
	var twice: Variant = commands.execute(GUEST, &"take_find_result", [id, day])
	if AquiferDepth.result_ok(twice):
		problems.append("A guest took the find twice.")
	commands.free()
	gs.free()
	GameClock.elapsed_days = saved
	problems = problems.filter(func(line: String) -> bool: return line != "")
	return "\n".join(problems)


## BELOW_ONLY: a take from the farm or the dome is a late one. It is refused, and unlike a
## take from below it does not get the player out of bed.
func test_a_take_from_the_farm_or_dome_is_refused_and_wakes_nobody() -> String:
	var saved: float = GameClock.elapsed_days
	var held_bed: Array[String] = CoopBeds.in_bed.duplicate()
	var pick: Dictionary = _pick(false, 0)
	if pick.is_empty():
		return "No plain deep find in 250 days."
	var problems: Array[String] = []
	var gs: GameStateScript = _at(pick, true, 0)
	var commands: Node = CommandsScript.new()
	commands.state = gs
	var args: Array = [str(pick["find"]["id"]), int(pick["day"])]
	var credits: int = gs.credits
	for place: String in [ZonePresence.FARM, ZonePresence.DOME]:
		CoopBeds.in_bed.assign([GUEST])
		gs.player_places[GUEST] = [place, 0]
		var late: Variant = commands.execute(GUEST, &"take_find_result", args)
		if AquiferDepth.result_ok(late) or AquiferDepth.result_text(late) != "Finds lie where the rover is.":
			problems.append("A take from the %s answered %s." % [place, late])
		if not GUEST in CoopBeds.in_bed:
			problems.append("A take from the %s got the player up." % place)
	if gs.credits != credits or not gs.finds_taken.is_empty():
		problems.append("A refused take paid or was recorded.")
	# Control: from below even a refused take (a stale day) gets the player up.
	gs.player_places[GUEST] = [ZONE, int(pick["depth"])]
	CoopBeds.in_bed.assign([GUEST])
	var stale_day: Variant = commands.execute(GUEST, &"take_find_result", [args[0], int(pick["day"]) - 1])
	if AquiferDepth.result_ok(stale_day) or GUEST in CoopBeds.in_bed:
		problems.append("A refused take from below: %s, in bed %s." % [stale_day, CoopBeds.in_bed])
	# The same call from below succeeds, and that player is up.
	CoopBeds.in_bed.assign([GUEST])
	var taken: Variant = commands.execute(GUEST, &"take_find_result", args)
	problems.append(_shape(taken, true, false, ""))
	if GUEST in CoopBeds.in_bed:
		problems.append("A take from below left the player in bed.")
	CoopBeds.in_bed.assign(held_bed)
	commands.free()
	gs.free()
	GameClock.elapsed_days = saved
	problems = problems.filter(func(line: String) -> bool: return line != "")
	return "\n".join(problems)


## The real Aquifer scene's _use_find, with the host's answer canned.
func test_the_scene_logs_a_take_by_its_fields() -> String:
	var kit: RefCounted = SceneKit.new()
	var snap: Dictionary = kit._snapshot()
	kit._prepare(snap)
	var held_remote: Callable = FarmCommands.remote
	GameState.rover_zone = AquiferDepth.ZONE
	GameState.rover_depth = 1
	GameState.rover_lent = true
	GameState.pools_drained = {}
	GameState.valves_shut = {}
	GameState.finds_taken = {}
	var scene: FloodedAquifer = (load(SceneSwitcher.AQUIFER_SCENE) as PackedScene).instantiate() as FloodedAquifer
	kit._root().add_child(scene)
	var hud: Node = scene.get("_hud") as Node
	var finds: Array = ZoneDepth.local_layout.get("finds", [])
	if hud == null or finds.is_empty():
		return kit._finish(snap, [scene], "No HUD or no find at depth 1.")
	var id: String = str(finds[0]["id"])
	var reward: String = "FIND: " + AquiferDepth.reward_text(str(finds[0]["kind"]), 1)
	var tip: String = str(HazardHints.WORDS[&"water"])
	var cases: Array = [
		[AquiferDepth.find_result(false, true, "Damp.", "Not today."), ["FIND: Not today."]],
		[AquiferDepth.find_result(true, false, "", "Words on a success."), [reward]],
		[AquiferDepth.find_result(true, true, "Soggy.", "Other words."), [reward, "FIND: " + AquiferDepth.CASE_BLOCK_REPLY, "WET PACK: Soggy.", tip]],
		[AquiferDepth.find_result(true, true, "", "Other words."), [reward, "FIND: " + AquiferDepth.CASE_BLOCK_REPLY]],
		[AquiferDepth.find_result(true, false, "Soggy.", "Other words."), [reward, "WET PACK: Soggy.", tip]],
	]
	var sent: Array = [null]
	var calls: Array = []
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		calls.append([action, args])
		return sent[0]
	var problems: Array[String] = []
	for case: Array in cases:
		sent[0] = case[0]
		calls.clear()
		kit._forget_hints()  # the water tip is once per player: each wet case starts unseen
		kit._clear_log(hud)
		await scene._use_find(id)
		var lines: Array = Array(hud.get("_log_lines"))
		if lines != case[1]:
			problems.append("For %s the log was %s, expected %s." % [case[0], lines, case[1]])
		if calls != [[&"take_find_result", [id, int(ZoneDepth.local_layout.get("day", 0))]]]:
			problems.append("The scene sent %s." % [calls])
	FarmCommands.remote = held_remote
	return kit._finish(snap, [scene], "\n".join(problems))
