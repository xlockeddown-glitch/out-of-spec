extends "res://tests/coop_farm.gd"

const Case: GDScript = preload("res://tests/test_star_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func test_camp_is_drawn_and_reachable() -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var issue: String = _camp_sweep()
	SaveGame.restore(saved)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return issue


func _camp_sweep() -> String:
	var context: Dictionary = LayoutSweep.lane_context()
	for world_seed: int in range(1, 61):
		GameState.set_world_seed(world_seed)
		SurfaceScatter.reset()
		EnvScatter.reset()
		var pieces: Array[Dictionary] = MapFillNear.layout(world_seed)
		var at: Vector2 = MapFillNear.telescope(world_seed)
		if not at.is_finite() or not pieces.any(func(p: Dictionary) -> bool:
				return p.at == at and p.kind == &"cute_fill_bench_telescope" and String(p.place).begins_with("stars_")):
			return "No telescope on seed %d" % world_seed
		var board: Vector2 = StarBoard.site(world_seed)
		if not board.is_finite() or board.distance_to(at) > 6.2:
			return "No board on seed %d" % world_seed
		for p: Dictionary in pieces:
			if not p.patch and board.distance_to(p.at) < p.radius + 1.12:
				return "The slate overlaps %s on seed %d" % [p.kind, world_seed]
		context.targets.clear()
		context.targets["bench"] = at
		if not LayoutSweep.lane_result(world_seed, context).unreachable.is_empty() or Terrain.is_near_water(Terrain.cell_at(at)):
			return "No way to the telescope on seed %d" % world_seed
	return ""


func test_eight_nights() -> String:
	for world_seed: int in 60:
		var seen: Dictionary = {}
		var last: Array[String] = []
		for day: int in 40:
			var up: Array[String] = StarPictures.deal(world_seed, day)
			if up.size() != 3 or up == last or up != StarPictures.deal(world_seed, day):
				return "Bad deal %s" % [up]
			for id: String in up:
				if up.count(id) != 1 or StarPictures.picture(id).is_empty():
					return "Bad picture " + id
				seen[id] = day
			if day >= 7 and (seen.size() != 12 or seen.values().min() <= day - 8):
				return "Missed a picture on seed %d by day %d" % [world_seed, day]
			last = up
	return ""


func test_one_night_across_midnight() -> String:
	var before: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 23.99)
	var up: Array[String] = StarPictures.tonight(743)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 0.01)
	var same: bool = StarPictures.tonight(743) == up
	GameClock.elapsed_days = before
	return "" if same else "The three changed at midnight."


func test_host_refusals_change_nothing() -> String:
	return Case.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		var cmd: Node = CommandsScript.new()
		cmd.state = farm
		cmd.walkers = walkers
		var at: Vector2 = MapFillNear.telescope(farm.world_seed)
		var up: Array[String] = StarPictures.tonight(farm.world_seed)
		var other: String = StarPictures.deal(farm.world_seed, GameClock.get_day_index() + 1)[0]
		var errors: String = ""
		for check: String in ["rover", "far", "day", "storm", "other", "unknown", "extra", "type", "dawn"]:
			GameClock.elapsed_days = Case._night(farm, check == "storm", 12.0 if check == "day" else (StarCase.dawn_hour() if check == "dawn" else 22.0))
			if check != "rover":
				Case.new()._walk(walkers, at + Vector2.RIGHT * (StarPictures.REACH + 0.01 if check == "far" else 0.0))
			var args: Array = {"extra":[up[0], HOST], "type":[1], "other":[other], "unknown":["moon"]}.get(check, [up[0]])
			var before: Dictionary = farm.farm_to_dict()
			if cmd.execute(HOST, &"star_picture", args) == "" or before != farm.farm_to_dict():
				errors += check + " "
		cmd.free()
		return errors, false)


func test_once_per_player_per_night() -> String:
	return Case.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		var at: Vector2 = MapFillNear.telescope(farm.world_seed)
		Case.new()._walk(walkers, at + Vector2.RIGHT * (StarPictures.REACH - 0.01))
		var up: Array[String] = StarPictures.tonight(farm.world_seed)
		var credits: int = farm.credits
		for id: String in up:
			if farm.star_picture(id) != "":
				return "Refused inside reach."
			# The last two pictures and the retry come after midnight.
			GameClock.elapsed_days = Case._night(farm, false, 0.01)
			var before: Dictionary = farm.farm_to_dict()
			if farm.star_picture(id) == "" or before != farm.farm_to_dict():
				return "Paid twice for " + id
		if farm.skill_xp("navigation") != 12 or farm.credits != credits or not farm.skill_ways_text("navigation").contains("telescope"):
			return "Wrong first award or training."
		var page: Array[Dictionary] = Notebook.sections(Notebook.COLONY, farm, HOST)
		var stars: Dictionary = page.back()
		if Notebook.tally([stars]) != [3, 12] or Notebook.tally(Notebook.sections(Notebook.COLONY, farm, "player_2"))[0] != Notebook.tally(page)[0] - 3:
			return "Wrong notebook tally."
		for row: Dictionary in stars.rows:
			if not row.found and (row.name != "???" or not row.text.contains("day")):
				return "Missing hint."
		# Compare three ordinary stones at level one, allowing even a long detour.
		var distance: float = 0
		for find: Dictionary in Forage.for_day(farm.world_seed, GameClock.get_day_index()).slice(0, 3):
			distance += at.distance_to(find.at)
			at = find.at
			Case.new()._walk(walkers, at)
			if farm.take_forage(find.id, GameClock.get_day_index()) != "":
				return "Could not pick the stone."
		if farm.skill_xp("scavenging") < farm.skill_xp("navigation") or distance * 2 / Walker.SPEED_MPS > 600:
			return "More than ten minutes of forage."
		Case.new()._walk(walkers, MapFillNear.telescope(farm.world_seed))
		for later: int in 40:
			GameClock.elapsed_days += 1
			if up[0] in StarPictures.tonight(farm.world_seed) and StarPictures.sky(farm) == "":
				return "" if farm.star_picture(up[0]) == "" and farm.skill_xp("navigation") == 14 else "Wrong later award."
		return "No repeat.", false)


func test_save_and_missing_picture() -> String:
	return Case.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		Case.new()._walk(walkers, MapFillNear.telescope(farm.world_seed))
		var id: String = StarPictures.tonight(farm.world_seed)[0]
		if farm.star_picture(id) != "":
			return "No find."
		var book: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		farm.star_finds.clear()
		farm.star_board.clear()
		farm.star_night.clear()
		if farm.farm_from_dict(book) != "" or farm.star_board != [id] or farm.star_finds.get(HOST) != [id] or StarPictures.done(farm, HOST) != [id]:
			return "Lost a record on load."
		var many: Dictionary = {}
		for i: int in 66:
			many["player_%d" % i] = [id]
		for bad: Dictionary in [{"star_finds": many}, {"star_finds": {HOST: [false]}}, {"star_board": [id, id]},
				{"star_board": [1]}, {"star_finds": []}, {"star_night": {"day": 1, "done": []}},
				{"star_board": ["x".repeat(33)]}, {"star_night":{"day":-1,"done":{}}}, {"star_night":{"day":1,"done":{HOST:["a","b","c","d"]}}}]:
			if farm.farm_dict_problem(book.merged(bad, true)) == "":
				return "Accepted damaged records."
		for ids: Array in [book.star_board, book.star_finds[HOST], book.star_night.done[HOST]]:
			ids.append("retired")
		if farm.farm_from_dict(book) != "" or farm.star_board != [id] or farm.star_finds[HOST] != [id] or StarPictures.done(farm, HOST) != [id]:
			return "A retired picture spoiled the load."
		GameClock.elapsed_days = 0
		if farm.farm_from_dict(book) != "" or farm.star_board != [id] or farm.star_finds[HOST] != [id] or not farm.star_night.is_empty():
			return "The first morning lost the chalk or kept another night's pay."
		for key: String in ["star_finds", "star_board", "star_night"]:
			book.erase(key)
		return "" if farm.farm_from_dict(book) == "" and farm.star_board.is_empty() and farm.star_finds.is_empty() and farm.star_night.is_empty() else "Old book.", false)


func test_guest_and_host_together_then_late_join() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		GameClock.elapsed_days = Case._night(farm)
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var at: Vector2 = MapFillNear.telescope(farm.world_seed)
		var id: String = StarPictures.tonight(farm.world_seed)[0]
		_walk(HOST, at)
		_walk(who, Vector2.ZERO)
		for link: Dictionary in _host_end._links.values():
			link.tokens = float(SessionScript.BURST)
		if _ask(guest, &"star_picture", [id]) == "" or not farm.star_board.is_empty():
			return "Used the host's feet."
		_walk(who, at)
		var refresh: Array[int] = [0]
		copy.star_pictures_changed.connect(func() -> void: refresh[0] += 1)
		var sent: Array = _request(guest, &"star_picture", [id])
		if _host_end.commands.execute(HOST, &"star_picture", [id]) != "" or not _both(func() -> bool: return not sent.is_empty()) or sent != [""]:
			return "Both should finish."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.star_board == [id]) or refresh[0] == 0:
			return "No change on guest."
		var late: Node = _join()
		if late == null:
			return "Late join failed."
		for state: Node in [farm, copy, late.commands.state]:
			for player: String in [HOST, who]:
				if state.star_board != [id] or state.skill_xp("navigation", player) != 4 or StarPictures.done(state, player) != [id] or state.star_finds.get(player) != [id]:
					return "Missing credit or chalk."
		return "")


func test_outlines_moves_and_chalk() -> String:
	var found: Array[String] = []
	for row: Dictionary in StarPictures.pictures():
		found.append(row.id)
		for day: int in 4:
			var game := StarPictures.new(row.id, 74, day)
			var n: int = game.edges.size()
			if n < 4 or n > 8 or game.stars.size() <= n:
				return "Wrong size " + row.id
			for i: int in n:
				if game.edges[i] != Vector2i(i, (i + 1) % n):
					return "Broken path " + row.id
			for i: int in game.stars.size():
				if game.stars[i].length() > 9:
					return "Outside lens."
				for j: int in i:
					if game.stars[i].distance_to(game.stars[j]) < 1.99:
						return "Overlapping choices."
				var seen: Array[int] = [i]
				for cursor: int in game.stars.size():
					if cursor == seen.size():
						return "Trapped on %s" % row.id
					var here: int = seen[cursor]
					for k: int in 4:
						var next: int = game.moves[here][k]
						if here != next and (game.stars[next] - game.stars[here]).dot(StarPictures.DIRECTIONS[k]) <= 0:
							return "Backwards move."
						if next not in seen:
							seen.append(next)
			for i: int in n:
				if not game.choose(posmod(day + i * (1 if day % 2 else -1), n)):
					return "Could not trace " + row.id
				var kept: Array[int] = game.chosen.duplicate()
				if game.choose(n) or game.chosen != kept:
					return "A wrong star lost a line."
	var slate: ArrayMesh = StarBoard.drawing(found)
	var triangles: int = slate.get_faces().size() / 3
	print("Full slate: %d triangles" % triangles)
	return "" if found.size() == 12 and slate.get_surface_count() == 1 and triangles <= 2500 and slate.get_faces().size() > StarBoard.drawing([]).get_faces().size() else "Missing or expensive chalk."


# Fast headless frames can both land before the walker moves in physics.
func _stand(world: RefCounted, at: Vector2) -> void:
	await world._stand(at)
	await world._tree().physics_frame
	await world._frames()


func test_real_prompt_and_interruptions() -> String:
	var world: RefCounted = preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var was_paused: bool = GameClock.paused
	var was_guest: bool = CoopWalkers._was_guest
	GameClock.paused = true
	GameState.set_world_seed(453)
	var farm: Node = await world._open_farm()
	var at: Vector2 = MapFillNear.telescope(GameState.world_seed)
	await _stand(world, at)
	var errors: String = ""
	var prop := Inspectable.new()
	prop.prop_id = "crate"
	farm._forage.add_child(prop)
	prop.global_position = ClaimPatch.ground(at + Vector2.LEFT)
	if farm.verb_target().get("prop") != prop:
		errors += "prop "
	prop.free()
	var bram: Node3D = farm._npc_view.figure("bram")
	bram.visible = true
	bram.global_position = ClaimPatch.ground(at + Vector2.RIGHT)
	if farm.verb_target().get("npc") != "bram":
		errors += "person "
	bram.visible = false
	await world._park(farm, at + Vector2.UP * 2)
	if farm.verb_target().get("action") != &"get_out_in":
		errors += "rover "
	await world._park(farm, Vector2.ZERO)
	# Force a tie even though the camp normally lands well away from the stand.
	GameState.quest_state[StarCase.QUEST_ID] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	GameState.second_state[StarCase.KEY] = StarCase.clean()
	GameState.second_state[StarCase.KEY].lent = true
	await _stand(world, StarCase.SHIP_STAND)
	MapFillNear._bench = StarCase.SHIP_STAND
	if farm.verb_target().get("star") != "scope":
		errors += "scope "
	MapFillNear._bench = at
	GameState.quest_state.erase(StarCase.QUEST_ID)
	GameState.second_state.erase(StarCase.KEY)
	for why: String in ["day", "dust", "dawn", "storm", "moved", "load", "cancel", "disconnect"]:
		GameClock.elapsed_days = Case._night(GameState, why == "dust", 12.0 if why == "day" else 22.0)
		await _stand(world, at)
		if world._verb(farm) != "Look at the stars":
			errors += "prompt %s %s %s " % [why, farm.verb_target(), CoopWalkers.out]
			break
		farm._unhandled_input(world._press(KEY_E))
		await world._frames()
		var screen: StarPicturesUI = farm.get_node_or_null("Eyepiece") as StarPicturesUI
		if why in ["day", "dust"]:
			if screen != null or StarPictures.sky(GameState) == "":
				errors += why
			continue
		if screen == null:
			errors += "missing screen "
			break
		if not CoopSession.lost.is_connected(screen.queue_free):
			errors += "disconnect signal "
		match why:
			"dawn": GameClock.elapsed_days = Case._night(GameState, false, 4.51)
			"storm": GameClock.elapsed_days = Case._night(GameState, true)
			"moved": await _stand(world, Vector2.ZERO)
			"load": GameState.farm_loaded.emit()
			"disconnect": FarmCommands.guest = true
			"cancel":
				var push := InputEventJoypadMotion.new()
				push.axis = JOY_AXIS_LEFT_X
				push.axis_value = 0.9
				var expected: int = screen.game.moves[screen.cursor][1]
				screen._input(push)
				screen._input(push)
				if screen.cursor != expected:
					errors += "stick "
				screen._input(world._press(KEY_ESCAPE))
				await world._frames()  # Let the first lens return control before opening another.
				errors += await _finish_in_small_window(world)
		await world._frames()
		FarmCommands.guest = false
		if is_instance_valid(screen) or RoverController.input_blocked:
			errors += why
			break
	CoopWalkers._was_guest = was_guest
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = was_paused
	return errors

func _finish_in_small_window(world: RefCounted) -> String:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.size_2d_override = Vector2i(Vector2(1920, 1080) / GameSettings.TEXT_SIZES.back())
	viewport.size_2d_override_stretch = true
	world._tree().root.add_child(viewport)
	var reduced: bool = GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(true)
	var screen := StarPicturesUI.new()
	viewport.add_child(screen)
	await world._frames()
	var errors: String = ""
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen._centre + screen.game.stars.back() * screen._radius / 10
	screen._click(click)
	if screen._wrong < 0 or screen._spark != 0:
		errors += "reduced miss "
	for i: int in screen.game.edges.size():
		screen.cursor = i
		screen._input(world._press(KEY_SPACE))
	await world._frames()
	if screen._fade != 1 or screen.game.row.id not in GameState.star_board or screen._words.text != screen.game.row.line:
		errors += "reveal "
	for item: Control in [screen._title, screen._words, screen._close, screen._next]:
		if not screen._card.encloses(item.get_rect()) or item.size != item.size.max(item.get_combined_minimum_size()):
			errors += "clipped " + str(item.name)
	viewport.free()
	GameSettings.set_reduced_effects(reduced)
	return errors
