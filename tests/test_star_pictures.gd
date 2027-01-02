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
		var stars: Dictionary = _section("STAR PICTURES", farm, HOST)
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
	return "" if found.size() == 12 and slate.get_surface_count() == 2 and StarBoard.drawing([]).get_surface_count() == 1 and triangles <= 2500 and slate.get_faces().size() > StarBoard.drawing([]).get_faces().size() else "Missing or expensive chalk."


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
	# A find in a full pack, or one lying farther off, does not hide the telescope's prompt.
	GameClock.elapsed_days = Case._night(GameState, false)
	await _stand(world, at)
	var stone: int = GameState.stone
	for full: bool in [true, false]:
		GameState.stone = StonePieces.MAX_STONE if full else 0
		farm._forage.left.assign([{"id": "probe", "kind": "stone", "at": at + (Vector2.UP * 0.3 if full else Vector2.RIGHT * 2.9)}])
		farm._forage._last_at = Vector2.INF
		var checks: int = MapFillNear.telescope_checks
		var target: Dictionary = farm.verb_target()
		if target.get("verb") != "Look at the stars" or target.get("at") != ClaimPatch.ground(at) + Vector3.UP:
			errors += "find hides scope full=%s " % full
		if MapFillNear.telescope_checks != checks + 1:
			errors += "expected one telescope coverage check "
	GameState.stone = stone
	farm._forage.left.clear()
	farm._forage._last_at = Vector2.INF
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
	var close_rect := screen._close.get_rect()
	var next_rect := screen._next.get_rect()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = screen._centre + screen.game.stars.back() * screen._radius / 10
	screen._click(click)
	if screen._wrong < 0 or screen._spark != 0:
		errors += "reduced miss "
	var before: int = screen.cursor
	var note_key: InputEventKey = world._press(KEY_F11)
	var release: InputEventKey = world._press(KEY_SPACE)
	release.pressed = false
	var right_stick := InputEventJoypadMotion.new()
	right_stick.axis = JOY_AXIS_RIGHT_X
	right_stick.axis_value = 0.9
	for event: InputEvent in [note_key, release, right_stick]:
		screen._input(event)
	# A note being typed over the lens keeps its own keys.
	PlaytestNotes._closing = true
	for code: Key in [KEY_SPACE, KEY_RIGHT, KEY_E, KEY_ESCAPE]:
		screen._input(world._press(code))
	PlaytestNotes._closing = false
	if screen.get_viewport().is_input_handled() or screen.cursor != before or not screen.game.chosen.is_empty() or screen.is_queued_for_deletion():
		errors += "swallowed "
	# The farm behind the lens gets no other key.
	screen._input(world._press(KEY_U))
	if not screen.get_viewport().is_input_handled() or screen.cursor != before or not screen.game.chosen.is_empty():
		errors += "key went through "
	for reply: String in [FarmCommands.MAYBE_DONE_TEXT, FarmCommands.WAITING_TEXT, ZonePresence.NO_ANSWER]:
		if StarPicturesUI._unsaved_words(reply).contains("Not saved"):
			errors += "no answer read as no "
	for i: int in screen.game.edges.size():
		screen.cursor = i
		screen._input(world._press(KEY_SPACE))
	await world._frames()
	if screen._fade != 1 or screen.game.row.id not in GameState.star_board or screen._words.text != screen.game.row.line:
		errors += "reveal "
	if screen._close.get_rect() != close_rect or screen._next.get_rect() != next_rect:
		errors += "the keys moved after the reveal "
	if screen._guide.intersects(screen._words.get_rect()) or screen._words.get_rect().intersects(close_rect):
		errors += "the caption overlaps the guide or Close "
	for item: Control in [screen._title, screen._words, screen._close, screen._next]:
		if not screen._card.encloses(item.get_rect()) or item.size != item.size.max(item.get_combined_minimum_size()):
			errors += "clipped " + str(item.name)
	screen.set_process(false)
	errors += await _refused_reply(world, viewport)
	viewport.free()
	GameSettings.set_reduced_effects(reduced)
	return errors


## Away from the telescope the host says no: the picture stays unfinished, the words fit, and a retry works.
func _refused_reply(world: RefCounted, viewport: Viewport) -> String:
	var errors: String = ""
	var at: Vector2 = MapFillNear.telescope(GameState.world_seed)
	await _stand(world, at)
	var screen := StarPicturesUI.new()
	viewport.add_child(screen)
	await world._frames()
	# The screen would close itself on the walk, so hold it still while the host's view changes.
	screen.set_process(false)
	await _stand(world, Vector2.ZERO)
	var id: String = screen.game.row.id
	for i: int in screen.game.edges.size():
		screen.cursor = i
		screen._input(world._press(KEY_SPACE))
	await world._frames()
	if screen._next.visible or not screen._unsaved or id in GameState.star_board or screen._fade != 0 \
			or not screen._words.text.begins_with("Not saved") or screen._title.text == screen.game.row.title:
		errors += "refusal shown as done "
	for item: Control in [screen._words, screen._close]:
		if not screen._card.encloses(item.get_rect()) or item.size != item.size.max(item.get_combined_minimum_size()):
			errors += "refusal clipped "
	var font: Font = screen._words.get_theme_font(&"font")
	var wide: float = font.get_multiline_string_size(screen._words.text, HORIZONTAL_ALIGNMENT_LEFT, screen._words.size.x, screen._words.get_theme_font_size(&"font_size")).y
	if wide > screen._words.size.y:
		errors += "refusal too tall "
	await _stand(world, at)
	screen._input(world._press(KEY_SPACE))
	await world._frames()
	if not screen._next.visible or screen._unsaved or id not in GameState.star_board:
		errors += "no retry "
	screen.free()  # Now, so the newest screen puts input back before the first one does.
	return errors


func test_ink_stays_inside_the_outline() -> String:
	var bad: Array[String] = []
	for row: Dictionary in StarPictures.pictures():
		var poly := PackedVector2Array()
		for p: Array in row.stars:
			poly.append(Vector2(p[0], p[1]))
		for stroke: Array in row.ink:
			for i: int in stroke.size() - 1:
				var from := Vector2(stroke[i][0], stroke[i][1])
				var to := Vector2(stroke[i + 1][0], stroke[i + 1][1])
				for step: int in 9:
					var at: Vector2 = from.lerp(to, step / 8.0)
					if not Geometry2D.is_point_in_polygon(at, poly) and _edge_gap(at, poly) > 0.05:
						bad.append(row.id)
	return "" if bad.is_empty() else "Ink leaves the outline: %s" % [bad]


func _edge_gap(at: Vector2, poly: PackedVector2Array) -> float:
	var gap: float = INF
	for i: int in poly.size():
		gap = minf(gap, Geometry2D.get_closest_point_to_segment(at, poly[i], poly[(i + 1) % poly.size()]).distance_to(at))
	return gap


func test_decoys_stay_clear() -> String:
	for row: Dictionary in StarPictures.pictures():
		for day: int in 30:
			var game := StarPictures.new(row.id, 74, day)
			var n: int = game.edges.size()
			if game.stars.size() != n + 14:
				return "Wrong decoy count for %s on day %d" % [row.id, day]
			var poly := PackedVector2Array(game.stars.slice(0, n))
			for i: int in range(n, game.stars.size()):
				if game.stars[i].length() > 8.61 or _edge_gap(game.stars[i], poly) < 1.49:
					return "Decoy too close to the edge or bezel in " + row.id
			var again := StarPictures.new(row.id, 74, day)
			if again.stars != game.stars:
				return "Not the same for every player."
	return ""


func test_rescue_search_runs_once() -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var errors: String = ""
	var searched: int = 0
	# Seed 523 is one where the first camp is hidden, so it needs the search.
	for world_seed: int in [453, 523]:
		GameState.set_world_seed(world_seed)
		MapFillNear.reset()
		var runs: int = MapFillNear.rescue_runs
		for _i: int in 3:
			MapFillNear.layout(world_seed)
			MapFillNear.telescope(world_seed)
			StarBoard.site(world_seed)
			MapFillNear.usable_telescope(world_seed)
		searched += MapFillNear.rescue_runs - runs
		if MapFillNear.rescue_runs - runs > 1:
			errors += "repeat on %d " % world_seed
	if searched == 0:
		errors += "no seed needed a rescue, so nothing was checked "
	SaveGame.restore(saved)
	SurfaceScatter.reset()
	EnvScatter.reset()
	MapFillNear.reset()
	return errors


func test_digging_under_the_camp_hides_it() -> String:
	return Case.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		var world_seed: int = farm.world_seed
		var at: Vector2 = MapFillNear.telescope(world_seed)
		Case.new()._walk(walkers, at)
		if not StarPictures.near(farm, HOST):
			return "Not at the telescope."
		var board: Vector2 = StarBoard.site(world_seed)
		farm.dug[Terrain.cell_at(at)] = 1
		if StarPictures.near(farm, HOST) or StarPictures.report(farm, HOST, StarPictures.tonight(world_seed)[0]) == "" \
				or MapFillNear.usable_telescope(world_seed, farm).is_finite() or not MapFillNear.covered(board, 0.05, farm) == farm.dug.has(Terrain.cell_at(board)):
			return "A dug-over telescope still works."
		farm.dug.clear()
		farm.stone_pieces[Terrain.cell_at(at)] = 1
		var stone: bool = MapFillNear.usable_telescope(world_seed, farm).is_finite()
		farm.stone_pieces.clear()
		return "A stone-covered telescope still works." if stone else "", false)


func test_problem_takes_any_type() -> String:
	var wrong: Array = [null, 5, "x", [], {}, [1], {"day": "x", "done": 5}, 2.5, true]
	for key: String in ["star_night", "guest_ids", "star_board", "star_finds"]:
		for bad: Variant in wrong:
			var text: String = StarPictures.problem({key: bad})
			if bad is Dictionary and (bad.is_empty() or key == "guest_ids") or key == "star_board" and bad is Array and bad.is_empty():
				continue
			if text == "":
				return "Accepted %s as %s." % [key, bad]
	return "" if StarPictures.problem({}) == "" else "Rejected an empty book."


func test_notebook_hint_after_dawn() -> String:
	return Case.new()._with_farm(func(farm: Node, walkers: Node) -> String:
		var errors: String = ""
		for hour: float in [StarCase.dawn_hour() + 0.01, 5.5, 6.5, 12.0, 22.0]:
			GameClock.elapsed_days = Case._night(farm, false, hour)
			for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, HOST):
				for row: Dictionary in section.rows:
					if str(row.get("text", "")).contains("Star camp") and (str(row.text).contains("day 0") or str(row.text).contains("day -")):
						errors += "bad day at %s " % hour
		GameClock.elapsed_days = Case._night(farm, false, StarCase.dawn_hour() + 0.01)
		var day: int = GameClock.get_day_index()
		var hints: String = str(_section("STAR PICTURES", farm, HOST).rows)
		if hints.contains("day %d," % day) or not hints.contains("day %d," % (day + 1)):
			errors += "no next night "
		return errors, false)


func test_forgetting_a_guest_forgets_their_stars() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm.guest_ids = {"hash": "player_2"}
	farm.star_finds = {"player_2": ["kettle"], HOST: ["boot"]}
	farm.star_night = {"day": 3, "done": {"player_2": ["kettle"], HOST: ["boot"]}}
	farm._forget_a_guest([HOST])
	var ok: bool = not farm.star_finds.has("player_2") and not farm.star_night.done.has("player_2") and farm.star_finds.has(HOST)
	farm.free()
	return "" if ok else "A gone guest still holds chalk or credit."


func test_the_board_is_not_a_second_telescope() -> String:
	var saved: Dictionary = SaveGame.snapshot()
	var board := StarBoard.new()
	GameState.set_world_seed(453)
	MapFillNear.reset()
	(Engine.get_main_loop() as SceneTree).root.add_child(board)
	var shown: bool = board.visible
	var at: Vector2 = MapFillNear.telescope(453)
	GameState.dug[Terrain.cell_at(at)] = 1
	GameState.terrain_changed.emit()
	var hidden: bool = not board.visible
	GameState.dug.erase(Terrain.cell_at(at))
	GameState.terrain_changed.emit()
	var back: bool = board.visible
	board.free()
	SaveGame.restore(saved)
	MapFillNear.reset()
	return "" if shown and hidden and back else "The slate does not follow the telescope (%s %s %s)" % [shown, hidden, back]


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}
