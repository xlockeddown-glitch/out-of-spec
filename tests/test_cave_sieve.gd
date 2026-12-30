extends RefCounted

const FrostTests := preload("res://tests/test_cave_frost.gd")
const Mode := MinigameSettings.Mode
const DAY := FrostTests.DAY


func test_the_banks_stay_dry_and_open() -> String:
	var farm := FrostTests.new()._fresh()
	var area := WalkArea.get_area(CaveSieve.AREA)
	var state := WalkAreaState.new(area)
	var reachable := state.reachable(area.spawn_cell)
	var taken: Array[Vector2i] = [area.spawn_cell, area.hatch_cell]
	for group: Array in [area.nodes, area.doors, area.levers, area.pieces, area.fishing_spots, area.ladders, area.caches]:
		for part: Dictionary in group:
			taken.append(part.cell)
	for spec: Dictionary in Meetings.CAVES.values():
		if spec.area == area.id:
			taken.append_array(spec.cells)
	taken.append_array(DripMarbles.SITES[DripMarbles.AREAS.find(area.id)].keys())
	var seen := {}
	var counts := {}
	var problem := ""
	var pool: Array[Vector2i] = [Vector2i(2, 2), Vector2i(2, 3), Vector2i(3, 2), Vector2i(3, 3)]
	for seed_value: int in 40:
		farm.world_seed = 23 + seed_value * 977
		for day: int in range(1, 41):
			var before := CaveSieve.place_all(farm, day)
			state.solved.assign(["sluice", "drain"])
			farm.save_walk_area(area.id, state)
			var after := CaveSieve.place_all(farm, day)
			state.solved.clear()
			farm.save_walk_area(area.id, state)
			if after != before:
				problem = "Opening the sluice or draining moved a pile."
			var count := 0
			for cell: Vector2i in before:
				if cell == CaveSieve.NONE:
					continue
				var at := CaveSieve.center(cell)
				var water_gap := INF
				for wet: Vector2i in pool:
					var offset := (at - area.cell_to_world(wet)).abs()
					water_gap = minf(water_gap, Vector2(maxf(0, offset.x - 1), maxf(0, offset.z - 1)).length())
				if cell in taken or cell not in reachable or area.char_at(cell) != WalkArea.FLOOR or water_gap < 0.5 or water_gap > 2.0:
					problem = "Bad pile at %s, water gap %s." % [cell, water_gap]
				count += 1
				seen[cell] = true
			counts[count] = true
	farm.free()
	if problem != "":
		return problem
	return "" if seen.size() == 5 and counts == {2: true, 3: true} else "Missing sites or daily counts."


func test_solo_commands_and_books() -> String:
	return FrostTests.new()._alone(_solo)


func _solo(farm: Node, me: String) -> String:
	FrostTests.new()._stand(farm, CaveSieve.AREA, CaveSieve.center(CaveSieve.place(farm, 0, DAY)))
	var commands := FarmCommands.get_script().new() as Node
	commands.state = farm
	commands.walkers = CoopWalkers
	var problem := _play_solo(commands, farm, me)
	commands.free()
	return problem


func _play_solo(commands: Node, farm: Node, me: String) -> String:
	for args: Array in [[-1, DAY, 0], [3, DAY, 0], [0, DAY + 1, 0], [0, DAY, 99], [0, DAY, 0, 2], ["0", DAY, 0]]:
		if commands.execute(me, &"cave_sieve_start", args).ok:
			return "Started with bad values %s." % [args]
	var supplies: Array[int] = [farm.stone, farm.crystal_ore]
	var args := [0, DAY, Mode.STANDARD, -13]
	var turn: Dictionary = commands.execute(me, &"cave_sieve_start", args)
	if not turn.ok:
		return "Could not start: %s." % turn
	commands.execute(me, &"cave_sieve_cancel", [-13])
	if farm.holding_turn(me) or not farm.cave_sieve.is_empty() or supplies != [farm.stone, farm.crystal_ore] or farm.skill_xp("earthworks", me) != 0:
		return "Closing cost a find or kept the turn."
	turn = commands.execute(me, &"cave_sieve_start", args)
	var row := SieveRound.deal(farm.world_seed, DAY, 0, turn.level, turn.mode, CaveSieve.DEAL)
	var picks := SieveRound.answer(row)
	if commands.execute(me, &"cave_sieve_finish", [turn.ticket, picks]).get("reason") != CaveSieve.HURRY:
		return "Paid too early."
	farm._cave_sieve_turns[me].from = 0
	if commands.execute(me, &"cave_sieve_finish", [turn.ticket, picks ^ 1]).get("reason") != CaveSieve.WRONG:
		return "Paid for the wrong answer."
	var paid: Dictionary = commands.execute(me, &"cave_sieve_finish", [turn.ticket, picks])
	var source := DataManager.get_record(GameState.SKILLS_TABLE, "grit_" + row.rarity, "xp_sources")
	var xp := roundi(float(source.xp) * SkillPaths.xp(farm, source, me))
	var good := "crystal_ore" if row.rarity in ["rare", "legendary"] else "stone"
	supplies[0 if good == "stone" else 1] += 1
	if not paid.ok or paid.good != good or paid.xp != xp or farm.skill_xp("earthworks", me) != xp or supplies != [farm.stone, farm.crystal_ore]:
		return "Expected one farm-size reward, got %s." % paid
	if commands.execute(me, &"cave_sieve_start", args).get("reason") != CaveSieve.TAKEN or not farm.grit_sieve.is_empty():
		return "Sifted twice or touched the farm book."
	for job: Dictionary in [CaveJobs.job(CaveCores.ID), CaveJobs.job(CaveFrost.ID)]:
		var at: Vector3 = job.script.center(job.script.place(farm, 0, DAY))
		FrostTests.new()._stand(farm, job.area, at)
		var other: Dictionary = commands.execute(me, job.start, [0, DAY, Mode.OFF])
		if not other.ok or not commands.execute(me, job.finish, [other.ticket, 0]).ok:
			return "%s failed beside the sieve." % job.id
	if farm.cave_sieve.done != {me: [0]}:
		return "Another job changed the sieve book."
	GameClock.elapsed_days += 1.0
	FrostTests.new()._stand(farm, CaveSieve.AREA, CaveSieve.center(CaveSieve.place(farm, 0, DAY + 1)))
	return "" if commands.execute(me, &"cave_sieve_start", [0, DAY + 1, Mode.OFF]).ok else "The pile stayed sieved."


func test_save_old_save_and_malformed_book() -> String:
	var old_day := GameClock.elapsed_days
	GameClock.elapsed_days = DAY - 1.0
	var farm := FrostTests.new()._fresh()
	var loaded := FrostTests.new()._fresh()
	farm.cave_sieve = {"day": DAY, "done": {GameState.HOST_PLAYER_ID: [0]}}
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	var problem := ""
	if loaded.farm_from_dict(saved) != "" or loaded.cave_sieve != farm.cave_sieve:
		problem = "The cave book did not reload."
	for bad: Variant in [null, 1, {"day": DAY, "done": {GameState.HOST_PLAYER_ID: [3]}}, {"day": DAY, "done": {"nobody": [0]}}]:
		loaded.cave_sieve = farm.cave_sieve.duplicate(true)
		if bad == null:
			saved.erase("cave_sieve")
		else:
			saved.cave_sieve = bad
		if loaded.farm_from_dict(saved) != "" or not loaded.cave_sieve.is_empty():
			problem = "Accepted a bad book or kept a book from the previous save: %s." % [bad]
	loaded.cave_sieve = farm.cave_sieve.duplicate(true)
	loaded.new_farm()
	if not loaded.cave_sieve.is_empty():
		problem = "New farms kept the sieve book."
	GameClock.elapsed_days = old_day
	farm.free()
	loaded.free()
	return problem


func test_pool_prompt_and_sieved_pile() -> String:
	var world := FrostTests.World.new()
	var saved := world._saved()
	var old := [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameState.cave_sieve, CoopWalkers.cave_job_poses.duplicate(true)]
	WalkAreaScene.area_id = CaveSieve.AREA
	GameState.cave_sieve = {}
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	GameState.get_tree().root.add_child(scene)
	var view := scene.cave_jobs[0] as CaveSieveView
	var piece := view._pieces[1]
	var at := piece.global_position
	var pool := scene.area.cell_to_world(scene.area.fishing_spots[0].cell)
	CoopWalkers.cave_job_poses["player_2"] = {"area": CaveSieve.AREA, "id": CaveSieve.ID, "phase": CaveSieve.POSE, "mode": Mode.STANDARD}
	scene._show_friend("player_2", [at.x, 0.0, at.z + 0.15, 0.0, 0.0], 0.0)
	var friend_model: WalkerModel = scene.friends["player_2"]
	var problem := ""
	if friend_model.marble_turn.get("find", {}).get("at") != at:
		problem = "The friend knelt toward the wrong pile."
	var probes := [pool.lerp(at, 0.4), pool.lerp(at, 0.6)]
	var pool_call: Callable = scene._interactions["fish:aquifer_pool"][0]
	scene.walker.global_position = probes[0]
	var nearer_pool: Variant = scene.nearest_target().get("call")
	if nearer_pool != pool_call or "wet grit" not in FrostTests.new()._hint_at(scene, probes[1], true):
		problem = "The farther pool or pile took the key."
	var unsieved := piece.mesh
	scene.walker.global_position = at
	GameState.cave_sieve = {"day": view.day, "done": {"player_2": [1]}}
	GameState.cave_sieve_changed.emit()
	if not piece.visible or piece.mesh == unsieved or view.target().get("at") == piece.position:
		problem = "A sieved pile disappeared or still looked ready."
	for probe: Vector3 in probes:
		scene.walker.global_position = probe
		if scene.nearest_target().get("call") != pool_call:
			problem = "The pool did not keep the key beside a sieved pile."
	scene.free()
	WalkAreaScene.area_id = old[0]
	WalkAreaScene.arrive_cell = old[1]
	GameState.cave_sieve = old[2]
	CoopWalkers.cave_job_poses.assign(old[3])
	world._put_back(saved)
	return problem


func test_pool_seam_and_animal_go_by_distance() -> String:
	var world := FrostTests.World.new()
	var saved := world._saved()
	var old := [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameState.cave_sieve]
	WalkAreaScene.area_id = CaveSieve.AREA
	GameState.cave_sieve = {}
	GameState.walk_areas[CaveSieve.AREA] = {}
	var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
	GameState.get_tree().root.add_child(scene)
	var problem := _rivals(scene)
	scene.free()
	WalkAreaScene.area_id = old[0]
	WalkAreaScene.arrive_cell = old[1]
	GameState.cave_sieve = old[2]
	world._put_back(saved)
	return problem


# Stands each side of halfway between the pool and a rival, with a pile ready (but farther than both) and sieved.
func _rivals(scene: WalkAreaScene) -> String:
	var pool := scene.area.cell_to_world(scene.area.fishing_spots[0].cell)
	var meeting := scene.cave_meeting
	meeting.meeting = {"id": "aquifer_rabbits", "kind": "aquifer_rabbits"}
	meeting.day = GameClock.get_day_index()
	meeting.position = pool + Vector3.RIGHT * 4.0
	var rivals := [
		["seam", scene.area.cell_to_world(scene.area.node_in("travertine").cell), scene._interactions["deposit:travertine"][0]],
		["animal", meeting.position, meeting._meet],
	]
	for rival: Array in rivals:
		meeting.set_process(rival[0] == "animal")
		var way: Vector3 = (rival[1] - pool).normalized()
		for pile: String in ["ready", "sieved"]:
			var view := scene.cave_jobs[0] as CaveSieveView
			for piece: MeshInstance3D in view._pieces:
				piece.visible = piece == view._pieces[1]
			view._pieces[1].position = pool.lerp(rival[1], 0.5) + Vector3(-way.z, 0, way.x) * 2.4
			GameState.cave_sieve = {} if pile == "ready" else {"day": view.day, "done": {"player_2": [1]}}
			for weight: float in [0.45, 0.55]:
				scene.walker.global_position = pool.lerp(rival[1], weight)
				if pile == "ready" and scene.cave_jobs[0].target().is_empty():
					return "The ready pile was out of reach beside the %s." % rival[0]
				var want: Callable = scene._interactions["fish:aquifer_pool"][0] if weight < 0.5 else rival[2]
				if scene.nearest_target().get("call") != want:
					return "Pool or %s, pile %s, at %s: the farther one took the key." % [rival[0], pile, weight]
	return ""


func test_a_full_store_keeps_the_find_for_later() -> String:
	return FrostTests.new()._alone(_full_store)


func _full_store(farm: Node, me: String) -> String:
	FrostTests.new()._stand(farm, CaveSieve.AREA, CaveSieve.center(CaveSieve.place(farm, 0, DAY)))
	var turn: Dictionary = farm.cave_sieve_start(0, DAY, Mode.OFF, me, -51)
	if not turn.ok:
		return "Could not start: %s" % turn
	var dealt := CaveSieve.deal(farm, 0, DAY, turn.level, turn.mode)
	var picks := SieveRound.answer(dealt.row)
	var good: String = dealt.good
	var cap := StonePieces.MAX_STONE if good == "stone" else WalkAreaState.COUNT_MAX
	farm.set(good, cap)
	farm._cave_sieve_turns[me].from = 0
	var full: Dictionary = farm.cave_sieve_finish(turn.ticket, picks, me)
	if full.ok or full.reason != TradeRules.room_problem(farm, good, 1) or farm.get(good) != cap \
			or farm.skill_xp("earthworks", me) != 0 or not farm.cave_sieve.is_empty():
		return "A full store was paid or counted the pile: %s" % full
	farm.set(good, cap - 1)
	var paid: Dictionary = farm.cave_sieve_finish(turn.ticket, picks, me)
	var xp: int = farm.skill_xp("earthworks", me)
	if not paid.ok or paid.good != good or xp <= 0 or farm.get(good) != cap or farm.cave_sieve.done != {me: [0]}:
		return "The same ticket did not pay once there was room: %s" % paid
	farm.set(good, cap - 1)
	farm.cave_sieve_finish(turn.ticket, picks, me)
	return "" if farm.get(good) == cap - 1 and farm.skill_xp("earthworks", me) == xp else "Paid twice for one pile."


func test_lost_finish_only_recovers_this_players_find() -> String:
	var day := GameClock.get_day_index()
	var cell := CaveSieve.place(GameState, 0, day)
	var at := CaveSieve.center(cell)
	var old := [GameState.cave_sieve, CoopWalkers.in_area.duplicate(true), FarmCommands.guest, FarmCommands.remote]
	FrostTests.new()._stand(GameState, CaveSieve.AREA, at)
	FarmCommands.guest = true
	FarmCommands.remote = func(action: StringName, _args: Array) -> Variant:
		return {"ok": true, "ticket": 7, "mode": Mode.OFF, "level": 1} if action == &"cave_sieve_start" else null
	var blocked := RoverController.input_blocked
	var page := GritSieveUI.new()
	GameState.get_tree().root.add_child(page)
	page.set_process(false)
	page.start(0, day, CaveSieveView.site(cell, at))
	page._request()
	GameState.cave_sieve = {"day": day, "done": {"player_2": [0]}}
	page._process(0.1)
	var waiting := page._lost and page._stage == "retry"
	GameState.cave_sieve = {"day": day, "done": {GameState.local_player_id: [0]}}
	page._process(0.1)
	var done := page._stage == "done" and not page._pending
	page.close()
	GameState.cave_sieve = old[0]
	CoopWalkers.in_area = old[1]
	FarmCommands.guest = old[2]
	FarmCommands.remote = old[3]
	if RoverController.input_blocked != blocked:
		return "Closing the sieve left walking input blocked."
	return "" if waiting and done else "Lost finish recovered the wrong player's find."
