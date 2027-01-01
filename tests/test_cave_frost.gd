extends RefCounted
## CaveFrost: placement, the whole job alone, saves, the prompt, the friend's pose and the screen.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const World := preload("res://tests/test_claim_world.gd")
const Mines := preload("res://tests/test_cave_cores.gd")
const Mode := MinigameSettings.Mode
const DAY := 3


func _fresh(seed_value: int = 4242) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed_value)
	return gs


func _picks(gs: Node, slot: int, day: int, answer: Dictionary) -> int:
	return FrostPeel.picks(FrostPeel.forks(gs.world_seed, day, slot, answer.level, answer.mode, CaveFrost.DEAL))


func _stand(gs: Node, area_id: String, at: Vector3) -> void:
	gs._walkers().in_area[gs.local_player_id] = {"area": area_id, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}


func test_placement_many_seeds_and_days() -> String:
	var gs := _fresh()
	var area := WalkArea.get_area(CaveFrost.AREA)
	var taken: Array[Vector2i] = [area.spawn_cell, area.hatch_cell]
	for group: Array in [area.doors, area.levers, area.caches, area.nodes, area.fishing_spots, area.ladders, area.pieces]:
		for part: Dictionary in group:
			taken.append(part.cell)
	for group: Dictionary in [Meetings.CAVES, Meetings.ROOMS]:
		for spec: Dictionary in group.values():
			if spec.area == area.id:
				taken.append_array(spec.cells)
	var shut := WalkAreaState.new(area).reachable(area.spawn_cell)
	var all_open := WalkAreaState.new(area)
	all_open.solved.assign(["d_frost", "d_beam", "recv"])
	var opened := all_open.reachable(area.spawn_cell)
	var problem := ""
	var early := CaveFrost.FIRST + CaveFrost.SECOND
	for cell: Vector2i in early + CaveFrost.DEEP:
		if area.char_at(cell) != WalkArea.FLOOR or cell in taken or not opened.has(cell) or shut.has(cell) != (cell in early) \
				or CaveFrost.wall(cell) == Vector3.ZERO:
			problem = "Bad site %s." % cell
	var seen: Dictionary = {}
	for seed_value: int in 60:
		gs.set_world_seed(seed_value * 977 + 1)
		for day: int in 40:
			gs.walk_areas[CaveFrost.AREA] = {}
			var before := CaveFrost.place_all(gs, day)
			gs.save_walk_area(CaveFrost.AREA, all_open)
			var after := CaveFrost.place_all(gs, day)
			for slot: int in CaveFrost.COUNT:
				if before[slot] == CaveFrost.NONE:
					if slot < 2:
						problem = "Fewer than two strips."
				elif not shut.has(before[slot]) or before[slot] != after[slot]:
					problem = "Seed %d day %d: a door moved or hid strip %d." % [seed_value, day, slot]
				if after[slot] != CaveFrost.NONE:
					seen[after[slot]] = true
			if absi(after[0].x - after[1].x) + absi(after[0].y - after[1].y) < 2:
				problem = "Crowded strips %s." % [after]
			if after != CaveFrost.place_all(gs, day):
				problem = "The same day placed other strips."
	if problem == "" and seen.size() != early.size() + CaveFrost.DEEP.size():
		problem = "Some sites never come up: %s" % [seen.keys()]
	gs.free()
	return problem


## Runs `check` alone in the caves on DAY, then puts the world back.
func _alone(check: Callable) -> String:
	var old := [GameClock.elapsed_days, CoopWalkers.in_area.duplicate(true)]
	var gs := _fresh()
	GameClock.elapsed_days = DAY - 1.0
	gs.player_places[gs.local_player_id] = [ZonePresence.FARM, 0]
	gs.walkers_node = CoopWalkers
	_stand(gs, CaveFrost.AREA, CaveFrost.center(CaveFrost.place(gs, 0, DAY)))
	var problem: String = check.call(gs, gs.local_player_id)
	GameClock.elapsed_days = old[0]
	CoopWalkers.in_area = old[1]
	gs.free()
	return problem


func test_whole_job_alone() -> String:
	return _alone(_whole_job)


func _whole_job(gs: GameStateScript, me: String) -> String:
	for bad: Array in [[-1, DAY, 0], [3, DAY, 0], [0, DAY + 1, 0], [0, DAY, 99]]:
		if gs.cave_frost_start(bad[0], bad[1], bad[2], me, -9).ok:
			return "Started with bad values %s." % [bad]
	if gs.cave_frost_start(0, DAY, Mode.STANDARD, me, 9).ok:
		return "A page number above zero started a turn."
	var backed := gs.cave_frost_start(0, DAY, Mode.STANDARD, me, -10)
	gs.cave_frost_cancel(backed.ticket, me)
	if not backed.ok or gs.holding_turn(me) or not gs.cave_frost.is_empty() or gs.skill_xp("scavenging", me) != 0:
		return "Backing out was not free: %s" % backed
	var start := gs.cave_frost_start(0, DAY, Mode.STANDARD, me, -11)
	if not start.ok or not gs.holding_turn(me):
		return "Could not start: %s" % start
	var picks := _picks(gs, 0, DAY, start)
	var early := gs.cave_frost_finish(start.ticket, picks, me)
	if early.ok or early.reason != CaveFrost.HURRY:
		return "Paid too soon: %s" % early
	gs._cave_frost_turns[me].from = 0
	var wrong := gs.cave_frost_finish(start.ticket, picks ^ 1, me)
	if wrong.ok or wrong.reason != CaveFrost.WRONG:
		return "A wrong pull was paid: %s" % wrong
	var paid := gs.cave_frost_finish(start.ticket, picks, me)
	var source := DataManager.get_record(GameState.SKILLS_TABLE, "frost_" + FrostPeel.rarity(gs.world_seed, DAY, 0, CaveFrost.DEAL), "xp_sources")
	var xp := roundi(float(source.xp) * SkillPaths.xp(gs, source, me))
	if not paid.ok or paid.xp != xp or gs.skill_xp("scavenging", me) != xp:
		return "Expected %d XP: %s" % [xp, paid]
	if not gs.cave_frost_finish(start.ticket, picks, me).ok or gs.skill_xp("scavenging", me) != xp:
		return "Asking again must give the same answer and no more XP."
	var again := gs.cave_frost_start(0, DAY, Mode.OFF, me, -12)
	if again.ok or again.reason != CaveFrost.TAKEN:
		return "Peeled twice in a day: %s" % again
	if not gs.frost_zippers.is_empty() or not gs.cave_cores.is_empty():
		return "Another job's book changed."
	GameClock.elapsed_days += 1.0
	_stand(gs, CaveFrost.AREA, CaveFrost.center(CaveFrost.place(gs, 0, DAY + 1)))
	return "" if gs.cave_frost_start(0, DAY + 1, Mode.OFF, me, -13).ok else "The strip did not come back the next day."


func test_mine_cores_work_beside_the_frost() -> String:
	return _alone(_both_jobs)


func _both_jobs(gs: GameStateScript, me: String) -> String:
	var frost := gs.cave_frost_start(0, DAY, Mode.OFF, me, -21)
	if not frost.ok or not gs.cave_frost_finish(frost.ticket, 0, me).ok:
		return "The frost failed: %s" % frost
	_stand(gs, CaveCores.AREA, CaveCores.center(CaveCores.place(gs, 0, DAY)))
	var core := gs.cave_core_start(0, DAY, Mode.OFF, me, -22)
	if not core.ok or not gs._cave_frost_turns.is_empty() or not gs.cave_core_finish(core.ticket, 0, me).ok:
		return "The core failed: %s" % core
	return "" if gs.cave_frost.done == {me: [0]} and gs.cave_cores.done == {me: [0]} else "The books mixed."


func test_saves_old_saves_and_bad_values() -> String:
	var old_day := GameClock.elapsed_days
	var gs := _fresh()
	GameClock.elapsed_days = DAY - 1.0
	gs.guest_ids = {"abc": "guest_abc"}
	gs.cave_frost = {"day": DAY, "done": {GameState.HOST_PLAYER_ID: [0], "guest_abc": [1]}}
	gs._forget_a_guest([GameState.HOST_PLAYER_ID])
	var problems: PackedStringArray = []
	if gs.cave_frost.done != {GameState.HOST_PLAYER_ID: [0, 1]}:
		problems.append("A forgotten guest reopened a strip.")
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var loaded := _fresh(1)
	if loaded.farm_from_dict(saved) != "" or loaded.cave_frost != gs.cave_frost:
		problems.append("The book did not reload.")
	for bad: Variant in [null, 7, {"day": -5, "done": {"nobody": [99]}}, {"day": DAY, "done": {GameState.HOST_PLAYER_ID: [3]}}]:
		if bad == null:
			saved.erase("cave_frost") # a save from before this job
		else:
			saved["cave_frost"] = bad
		if loaded.farm_from_dict(saved) != "" or not loaded.cave_frost.is_empty():
			problems.append("Loaded %s as %s." % [bad, loaded.cave_frost])
	loaded.cave_frost = {"day": DAY, "done": {GameState.HOST_PLAYER_ID: [0]}}
	loaded.new_farm()
	if not loaded.cave_frost.is_empty():
		problems.append("A new farm kept the old frost.")
	GameClock.elapsed_days = float(DAY)
	if not gs.saved_to_dict(["cave_frost"]).cave_frost.done.is_empty():
		problems.append("Yesterday's strips were saved.")
	GameClock.elapsed_days = old_day
	gs.free()
	loaded.free()
	return " ".join(problems)


func test_cave_frost_does_not_tell_on_the_farm() -> String:
	var same := 0
	for day: int in range(1, 41):
		for slot: int in CaveFrost.COUNT:
			same += int(FrostPeel.forks(4242, day, slot, 1, Mode.STANDARD) == FrostPeel.forks(4242, day, slot, 1, Mode.STANDARD, CaveFrost.DEAL))
	return "" if same < 5 else "%d of 120 strips dealt like the farm's." % same


## Builds the caves seed by seed until `check` says "done" or names a problem.
func _in_the_caves(check: Callable) -> String:
	var world := World.new()
	var saved := world._saved()
	var old := [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, CoopWalkers.cave_job_poses.duplicate(true)]
	GameState.local_player_id = GameState.HOST_PLAYER_ID
	GameState.cave_frost = {}
	WalkAreaScene.area_id = CaveFrost.AREA
	var result := "No seed set up the case."
	for seed_value: int in range(1, 60):
		GameState.set_world_seed(seed_value)
		GameState.walk_areas[CaveFrost.AREA] = {}
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		GameState.get_tree().root.add_child(scene)
		var got: String = check.call(scene)
		scene.free()
		if got != "":
			result = "" if got == "done" else got
			break
	WalkAreaScene.area_id = old[0]
	WalkAreaScene.arrive_cell = old[1]
	CoopWalkers.cave_job_poses.assign(old[2])
	GameState.cave_frost = {}
	world._put_back(saved)
	return result


# Stands on each side of the halfway line between a strip and something else in reach of it.
func test_nearer_takes_the_key_at_the_ice_hole() -> String:
	return _in_the_caves(_boundary.bind("hole"))


func test_nearer_takes_the_key_at_a_mining_node() -> String:
	return _in_the_caves(_boundary.bind("node"))


func test_nearer_takes_the_key_beside_the_rabbits() -> String:
	return _in_the_caves(_boundary.bind("rabbits"))


func _hint_at(scene: WalkAreaScene, at: Vector3, with_jobs: bool) -> String:
	var jobs := scene.cave_jobs.duplicate()
	if not with_jobs:
		scene.cave_jobs.clear()
	scene.walker.global_position = at
	var hint := str(scene.nearest_target().get("hint", ""))
	scene.cave_jobs.assign(jobs)
	return hint


func _boundary(scene: WalkAreaScene, kind: String) -> String:
	var rival: String = {"hole": Fishing.NEED_POLE, "node": "Mine ", "rabbits": "Rabbits in the frost"}[kind]
	var view: CaveFrostView = scene.cave_jobs[0]
	var spots: Array[Vector3] = []
	match kind:
		"hole":
			spots.append(scene.area.cell_to_world(scene.area.fishing_spots[0].cell))
		"node":
			for node: Dictionary in scene.area.nodes:
				if HandMining.available(scene.state, node, floori(GameClock.elapsed_days)):
					spots.append(scene.area.cell_to_world(node.cell))
		"rabbits":
			if scene.cave_meeting != null and not scene.cave_meeting.target().is_empty():
				return "The meeting answered from across the cave."
			if scene.cave_meeting != null:
				spots.append(scene.cave_meeting.position)
	for spot: Vector3 in spots:
		for piece: MeshInstance3D in view._pieces:
			if not piece.visible or piece.position.distance_to(spot) > WalkArea.REACH_M:
				continue
			var other := _hint_at(scene, spot.lerp(piece.position, 0.45), false)
			var frost := _hint_at(scene, piece.position, true)
			# The other thing has to be the one the walker means, on both sides of the line.
			if other == "" or other != _hint_at(scene, spot, false) or other != _hint_at(scene, spot.lerp(piece.position, 0.55), false) \
					or "cave frost" not in frost or "cave frost" in other:
				continue
			if rival not in other:
				return "Expected the %s beside the strip, got: %s" % [kind, other]
			var near := _hint_at(scene, spot.lerp(piece.position, 0.45), true)
			var far := _hint_at(scene, spot.lerp(piece.position, 0.55), true)
			return "done" if near == other and far == frost else "The farther one took the key: %s then %s" % [near, far]
	return ""


func test_a_wrong_ticket_neither_pays_nor_frees_the_strip() -> String:
	return _alone(_wrong_ticket)


func _wrong_ticket(gs: GameStateScript, me: String) -> String:
	var start := gs.cave_frost_start(0, DAY, Mode.STANDARD, me, -31)
	if not start.ok:
		return "Could not start: %s" % start
	var picks := _picks(gs, 0, DAY, start)
	gs._cave_frost_turns[me].from = 0
	var held: Dictionary = gs._cave_frost_turns[me].duplicate(true)
	var other := gs.cave_frost_finish(start.ticket + 1, picks, me)
	if other.ok or other.reason != CaveTurns.OVER or gs.skill_xp("scavenging", me) != 0 or not gs.cave_frost.is_empty() \
			or gs._cave_frost_turns.get(me, {}) != held:
		return "Another ticket changed the turn: %s" % other
	for wrong: int in [start.ticket + 1, -32]:
		gs.cave_frost_cancel(wrong, me)
		if gs._cave_frost_turns.get(me, {}) != held:
			return "Cancel %d released the turn." % wrong
	var paid := gs.cave_frost_finish(start.ticket, picks, me)
	return "" if paid.ok and gs.skill_xp("scavenging", me) > 0 else "The real ticket did not finish: %s" % paid


func test_the_cave_frost_has_its_own_rarity() -> String:
	var differs := 0
	var seen: Dictionary = {}
	for day: int in range(1, 401):
		var here := FrostPeel.rarity(4242, day, 0, CaveFrost.DEAL)
		var farm := FrostPeel.rarity(4242, day, 0)
		differs += int(here != farm)
		var length := FrostPeel.forks(4242, day, 0, 1, Mode.STANDARD, CaveFrost.DEAL).size()
		if length != (18 if here == "rare" else 9):
			return "Day %d: a %s cave strip had %d forks while the farm's was %s." % [day, here, length, farm]
		if (here == "rare") != (farm == "rare"):
			seen[here == "rare"] = true
	return "" if differs > 40 and seen.size() == 2 else "The cave shares the farm's rarity: %d days differ." % differs


func test_friend_kneels_and_a_peeled_strip_shows() -> String:
	return _in_the_caves(_looks)


func _looks(scene: WalkAreaScene) -> String:
	var view: CaveFrostView = scene.cave_jobs[0]
	var piece := view._pieces[1]
	CoopWalkers.cave_job_poses["player_2"] = {"area": CaveFrost.AREA, "id": CaveFrost.ID, "phase": CaveFrost.POSE, "mode": Mode.STANDARD}
	scene._show_friend("player_2", [piece.position.x, 0.0, piece.position.z + 0.3, 0.0, 0.0], 0.0)
	var at: Variant = (scene.friends["player_2"] as WalkerModel).marble_turn.get("find", {}).get("at")
	if at != piece.global_position:
		return "The friend knelt toward %s, not the strip at %s." % [at, piece.global_position]
	scene.walker.global_position = piece.global_position
	var frosted := piece.mesh
	if view.target().is_empty():
		return "No prompt at the strip."
	GameState.cave_frost = {"day": view.day, "done": {"player_2": [1]}}
	GameState.cave_frost_changed.emit()
	return "done" if piece.mesh != frosted and piece.visible and view.target().is_empty() else "A peeled strip still looked or acted frosted."


## A lost start, "Ask again", a lost finish and the answer that follows keep one page and one ticket.
func test_screen_asks_again_with_the_same_page_and_ticket() -> String:
	var root := GameState.get_tree().root
	var old := [FarmCommands.guest, FarmCommands.remote, MinigameSettings.mode(), GameState.cave_frost, CoopWalkers.in_area.duplicate(true)]
	var day := GameClock.get_day_index()
	var cell := CaveFrost.place(GameState, 0, day)
	_stand(GameState, CaveFrost.AREA, CaveFrost.center(cell))
	GameState.cave_frost = {}
	var host := {"sent": [], "replies": [], "hold": false}
	FarmCommands.guest = true
	MinigameSettings.set_mode(Mode.STANDARD)
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args.duplicate()])
		if action == &"cave_frost_cancel":
			return ""
		while host.hold:
			await root.get_tree().process_frame
		return host.replies.pop_front()
	var started := {"ok": true, "ticket": 77, "mode": Mode.STANDARD, "level": 1}
	var problems: PackedStringArray = []
	for recovery: String in ["asked", "book"]:
		GameState.cave_frost = {}
		host.sent.clear()
		host.replies = [null, started, null, {"ok": true, "ticket": 77, "xp": 13, "got": {"xp": {"scavenging": 13}}}]
		var page := FrostZippersUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day, CaveFrostView.site(cell, CaveFrost.center(cell)))
		for frame: int in 3:
			await root.get_tree().process_frame
		var first := [&"cave_frost_start", [0, day, Mode.STANDARD, page._page_id]]
		if not page._lost or page._lift.text != "Ask again" or page._hint.text != "No reply yet.":
			problems.append("A lost start looked like: " + page._hint.text)
		page._rest = false
		page._on_lift()
		for frame: int in 3:
			await root.get_tree().process_frame
		if host.sent != [first, first] or page._ticket != 77:
			problems.append("Asking again changed the page: %s" % [host.sent])
		page._pulls = page._path.duplicate()
		page._ready_at = 0
		page._request()
		for frame: int in 3:
			await root.get_tree().process_frame
		var finish := [&"cave_frost_finish", [77, FrostPeel.picks(page._path)]]
		if not page._lost or page._lift.text != "Ask again" or page._end >= 0:
			problems.append("A lost finish looked like: " + page._hint.text)
		if recovery == "asked":
			page._on_lift()
			for frame: int in 3:
				await root.get_tree().process_frame
			if host.sent != [first, first, finish, finish] or "You earned 13 Scavenging XP." not in page._hint.text:
				problems.append("The host's answer was not shown: %s %s" % [page._hint.text, host.sent])
		else:
			GameState.cave_frost = {"day": day, "done": {GameState.local_player_id: [0]}}
			page._process(0.1)
			if page._end < 0 or "XP" in page._hint.text or page._lift.visible or host.sent != [first, first, finish]:
				problems.append("The saved finish guessed an amount: " + page._hint.text)
		page.close()
	# A reply that lands after the page closed changes nothing and sends nothing more.
	GameState.cave_frost = {}
	host.sent.clear()
	host.replies = [started]
	host.hold = true
	var late := FrostZippersUI.new()
	root.add_child(late)
	late.set_process(false)
	late.start(0, day, CaveFrostView.site(cell, CaveFrost.center(cell)))
	var page_id := late._page_id
	late.close()
	host.hold = false
	if late._ticket or not late._path.is_empty():
		problems.append("A closed page changed before the reply.")
	for frame: int in 3:
		if is_instance_valid(late) and (late._ticket or not late._path.is_empty()):
			problems.append("A late reply opened a closed page.")
		await root.get_tree().process_frame
	if not host.replies.is_empty() or host.sent != [[&"cave_frost_start", [0, day, Mode.STANDARD, page_id]], [&"cave_frost_cancel", [page_id]]]:
		problems.append("After closing it sent %s." % [host.sent])
	FarmCommands.guest = old[0]
	FarmCommands.remote = old[1]
	MinigameSettings.set_mode(old[2])
	GameState.cave_frost = old[3]
	CoopWalkers.in_area = old[4]
	return " ".join(problems)


## The page asks for its own commands, ends on a final refusal, and only counts this player's finish.
func test_screen_at_both_places() -> String:
	var root := GameState.get_tree().root
	var old := [FarmCommands.guest, FarmCommands.remote, MinigameSettings.mode(), GameState.cave_frost, CoopWalkers.in_area.duplicate(true)]
	var day := GameClock.get_day_index()
	var cell := CaveFrost.place(GameState, 0, day)
	_stand(GameState, CaveFrost.AREA, CaveFrost.center(cell))
	var host := {"start": "", "finish": "", "sent": []}
	FarmCommands.guest = true
	MinigameSettings.set_mode(Mode.OFF)
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		host.sent.append(action)
		if action == &"cave_frost_start" and host.start == "":
			return {"ok": true, "ticket": 5, "mode": Mode.STANDARD, "level": 1}
		if action == &"cave_frost_finish" and host.finish == "lost":
			return null
		return {"ok": false, "reason": host.start + host.finish}
	var problems: PackedStringArray = []
	for case: Array in [["start", CaveFrost.TAKEN], ["start", CaveFrost.MOVED], ["start", CaveFrost.BUSY],
			["finish", CaveFrost.LAPSED], ["finish", CaveFrost.OVER], ["finish", "lost"]]:
		host.start = case[1] if case[0] == "start" else ""
		host.finish = case[1] if case[0] == "finish" else ""
		host.sent.clear()
		var page := FrostZippersUI.new()
		root.add_child(page)
		page.set_process(false)
		page.start(0, day, CaveFrostView.site(cell, CaveFrost.center(cell)))
		for frame: int in 3:
			await root.get_tree().process_frame
		if case[0] == "finish":
			if page._path != FrostPeel.forks(GameState.world_seed, day, 0, 1, Mode.STANDARD, CaveFrost.DEAL):
				problems.append("The screen dealt another strip than the host.")
			page._pulls = page._path.duplicate()
			page._ready_at = 0
			page._request()
			for frame: int in 3:
				await root.get_tree().process_frame
		if case[1] == "lost":
			for who: String in ["player_2", GameState.local_player_id]:
				GameState.cave_frost = {"day": day, "done": {who: [0]}}
				page._process(0.1)
				if (page._end >= 0) != (who == GameState.local_player_id):
					problems.append("After a lost reply, %s's finish showed wrong." % who)
		elif page._hint.text != case[1] or page._lift.visible != (case[1] == CaveFrost.BUSY):
			problems.append("%s %s: %s" % [case[0], case[1], page._hint.text])
		if page._cancel != &"cave_frost_cancel" or host.sent[-1] != StringName("cave_frost_" + case[0]):
			problems.append("The cave page sent %s." % [host.sent])
		page.close()
	var farm_page := FrostZippersUI.new()
	root.add_child(farm_page)
	farm_page.set_process(false)
	farm_page.start(0, day)
	if farm_page._cancel != &"frost_cancel" or not farm_page._site.is_empty():
		problems.append("The farm page took the cave's place.")
	farm_page.close()
	FarmCommands.guest = old[0]
	FarmCommands.remote = old[1]
	MinigameSettings.set_mode(old[2])
	GameState.cave_frost = old[3]
	CoopWalkers.in_area = old[4]
	return " ".join(problems)
