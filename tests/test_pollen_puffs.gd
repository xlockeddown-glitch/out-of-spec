extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const Eggs := preload("res://tests/test_egg_runs.gd")
const Press := preload("res://tests/test_mug_trays.gd")
const Mode := MinigameSettings.Mode

## The rules for a day's stands. test_stands_walk_*.gd calls this for every recorded farm day.
func stands_problem(world: int, day: int, _before: Array, nests: Array) -> String:
	var sites := MugTrays._sites(world, day).duplicate()
	sites.append_array(SurveyNails.spots(GameState, day))
	sites.append_array(nests)
	for i: int in MugTrays.COUNT:
		sites.append(MugTrays.place(GameState, i, day))
	var count := 0
	for slot: int in PollenPuffs.COUNT:
		var at := PollenPuffs.place(GameState, slot, day)
		if not at.is_finite():
			continue
		count += 1
		var span: Vector2 = PollenPuffs.deal(world, day, slot, 25).span
		for p: Vector2 in [at, at + span, at - span]:
			var cell := Terrain.cell_at(p)
			if cell not in SurveyNails.paths(GameState) or cell in PollenPuffs._traffic or GameState.forage_covered(p) \
					or BiomeData.on_road(p) or DrawnPaths.on_drawn_path(p, 0.9) or Terrain.water_depth_m(p, true) > 0:
				return "Blocked trip at %s on %d, day %d." % [p, world, day]
			if sites.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3):
				return "Shared a stop at %s." % p
		sites.append(at)
	if count < 3 or count > 5:
		return "%d pots on seed %d, day %d." % [count, world, day]
	return ""

func test_every_trip() -> String:
	var counts := [0, 0, 0, 0]
	var showers := 0
	var ways := {}
	var farthest := {}
	for day: int in 2500:
		for slot: int in PollenPuffs.COUNT:
			var first := PollenPuffs.deal(41, day, slot, 1)
			counts[MugCall.TIERS.find(first.rarity)] += 1
			showers += int(first.shower)
			if day > 100:
				continue
			for level: int in [1, 9, 10, 24, 25, 99]:
				var row := PollenPuffs.deal(41, day, slot, level)
				if row != PollenPuffs.deal(41, day, slot, level) or row.rarity != first.rarity or row.gold != (row.rarity in ["rare", "legendary"]):
					return "The load changed."
				var far: float = PollenPuffs.FARTHEST_M[int(level >= 10) + int(level >= 25)]
				for i: int in PollenPuffs.GOAL:
					var puff: Vector2 = row.puffs[i]
					if puff.length() > far + 0.01 or puff.length() < 1.99 or (i > 0 and puff.distance_to(row.puffs[i - 1]) < 1.99):
						return "Puff %d of %s is too close, too far or in the same place again." % [i, row.puffs]
					ways[roundi(rad_to_deg(puff.angle()) / 15)] = true
					farthest[far] = maxf(farthest.get(far, 0.0), puff.length())
				for mode: int in [Mode.RELAXED, Mode.STANDARD, Mode.SHARP]:
					for step: int in PollenPuffs.GOAL * 2:
						var at := PollenPuffs.goal(row, step)
						var yaw := atan2(-at.x, -at.y)
						if not PollenPuffs.aligned(row, step, mode, at, yaw) or PollenPuffs.aligned(row, step, mode, at + Vector2.ONE * 1.5, yaw):
							return "Unreachable or too wide."
						if step % 2 == 0 and PollenPuffs.aligned(row, step, mode, at, yaw + PI):
							return "Caught it backwards."
	if ways.size() < 24 or farthest.values().any(func(m: float) -> bool: return m < 4.0) or farthest[6.0] <= farthest[4.5]:
		return "The puffs keep to the same few places: %d ways, %s." % [ways.size(), farthest]
	for i: int in counts.size():
		if absi(counts[i] - int(Fishing.rarity_weight(MugCall.TIERS[i])) * 100) > 180:
			return "Rarity counts %s." % [counts]
	return "" if showers > 0 and showers < 2000 else "Helmet weather."

func _stand(walkers: Node, who: String, turn: Dictionary, step: int) -> void:
	var goal := PollenPuffs.goal(turn.row, step)
	walkers.stand(who, ForageView._ground(turn.at + goal))
	walkers.out[who][3] = atan2(-goal.x, -goal.y)

func _park(farm: GameStateScript, point: Vector2) -> void:
	var at := Transform3D(Basis(Vector3.UP, PI / 4), GolfCart.ground(farm, point))
	farm.carts[ME] = {"at": at, "used": 0.0}
	farm.carts_changed.emit()

func test_host() -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(_turns)

func _turns(farm: GameStateScript, _finds: Array[Dictionary]) -> String:
	var w: Node = farm.walkers_node
	w.farm = farm
	var at := PollenPuffs.place(farm, 0, 3)
	w.stand(ME, ForageView._ground(at + Vector2.RIGHT * 4))
	if farm.pollen_start(0, 3, 0).ok:
		return "Too far away."
	w.stand(ME, ForageView._ground(at))
	if farm.pollen_start(-1, 3, 0).ok or farm.pollen_start(4, 3, 0).ok or farm.pollen_start(0, 2, 0).ok \
			or farm.pollen_start(0, 4, 0).ok or farm.pollen_start(0, 3, 4).ok or farm.pollen_start(0, 3, 0, "nobody").ok:
		return "Bad start."
	for gate: Dictionary in [w.driving, w.riding, w.in_area, w.in_zone, farm._fish_bites, farm._snow_turns, farm._foraging]:
		if is_same(gate, w.driving):
			gate[ME] = true
		else:
			gate[ME] = {}
		if farm.pollen_start(0, 3, 0).ok:
			return "Busy or away."
		gate.erase(ME)
	var a := farm.pollen_start(0, 3, 0, ME, -6)
	if not a.ok or farm.pollen_start(0, 3, 3, ME, -7) != a or not w.hands_busy(ME):
		return "Repeated start changed the game."
	farm.pollen_cancel(-6)
	if ME not in farm._pollen_turns:
		return "An older page canceled this one."
	farm.pollen_cancel(-7)
	if w.hands_busy(ME):
		return "Page cancel missed."
	# Half of the ground around the pot is dug up. Every puff finds a way through the other half.
	var tried := farm.pollen_start(0, 3, 0)
	farm.pollen_cancel(tried.ticket)
	var before := PollenPuffs.heard(tried.puffs)
	var toward := before[0].normalized()
	for x: int in range(-7, 8):
		for z: int in range(-7, 8):
			if Vector2(x, z).dot(toward) > 1.0 and Vector2(x, z).length() > 3:
				farm.dug[Terrain.cell_at(at + Vector2(x, z))] = 1
	var dug := PollenPuffs.drift_here(farm, at, 3, 0, 1, PollenPuffs.deal(farm.world_seed, 3, 0, 1).span)
	for puff: Vector2 in dug:
		for i: int in 9:
			if Terrain.cell_at(at + puff * i / 8) in farm.dug:
				return "A puff drifted across a hole."
	if dug == before:
		return "The holes changed nothing."
	farm.dug.clear()
	# Walking about near the pot is part of the game.
	var roam := farm.pollen_start(0, 3, 0)
	for bad: Variant in [null, [], [1.0], [1, 2, 3, 4, 5, 6, 7, 8, 9, 10], [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, NAN], [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 99.0]]:
		if not PollenPuffs.heard(bad).is_empty():
			return "Believed %s." % [bad]
	if PollenPuffs.heard(roam.puffs) != farm._pollen_turns[ME].row.puffs:
		return "The player was told of other puffs."
	w.stand(ME, ForageView._ground(at + Vector2.UP * 8))
	farm.prune_shapes()
	if ME not in farm._pollen_turns:
		return "Eight meters away ended the game."
	w.stand(ME, ForageView._ground(at))
	farm.pollen_cancel(roam.ticket)
	for leave: String in ["timeout", "far", "covered", "cart", "ride", "scene", "day"]:
		var b := farm.pollen_start(0, 3, 0)
		if not b.ok or b.ticket == a.ticket:
			return "No fresh ticket."
		farm.pollen_cancel(a.ticket)
		var held := farm._pollen_turns[ME]
		var cell := Terrain.cell_at(at + held.row.span)
		match leave:
			"timeout": held.until = -1
			"far": w.stand(ME, ForageView._ground(at + Vector2.UP * 11))
			"cart":
				_park(farm, at + PollenPuffs.goal(held.row, 0))
				farm.prune_shapes()
				if ME not in farm._pollen_turns or not held.has("cart_since"):
					return "A passing cart ended the turn at once."
				held.cart_since -= 1000
			"covered":
				farm.dug[cell] = 1
				farm.terrain_changed.emit()
				if PollenPuffs.place(farm, 0, 3) == at:
					return "The catch point was dug away."
			"ride": w.rolling[ME] = FirstWheels.BOARD
			"scene": w.out.erase(ME)
			"day": GameClock.elapsed_days += 1
		farm.prune_shapes()
		if w.hands_busy(ME) or farm.pollen_step(b.ticket, 0).ok:
			return "Kept a turn after " + leave
		w.rolling.clear()
		farm.carts.clear()
		farm.dug.clear()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12)
		w.stand(ME, ForageView._ground(at))
	var start := farm.pollen_start(0, 3, 0)
	var ticket: int = start.ticket
	var turn := farm._pollen_turns[ME]
	for step: int in PollenPuffs.GOAL * 2:
		_stand(w, ME, turn, step)
		if farm.pollen_step(ticket, step).ok or farm.pollen_finish(ticket, step).ok:
			return "Early trip."
		turn.from = 0
		if step == 9:
			_park(farm, at + turn.row.span)
			farm.crops_changed.emit()
			var blocked := farm.pollen_finish(ticket, step)
			if blocked.ok or blocked.reason != "A cart is in the way." or ME not in farm._pollen_turns or turn.answer.step != step:
				return "A passing cart finished or lost the last trip."
			farm.carts.clear()
			farm.prune_shapes()
			if turn.has("cart_since"):
				return "The host kept counting after the cart left."
		if farm.pollen_step(ticket, step + 1).ok or (step != 9 and farm.pollen_finish(ticket, 9).ok):
			return "Skipped a trip."
		if step == 9:
			if farm.pollen_step(ticket, step).ok or farm.pollen_finish(a.ticket, step).ok or farm.pollen_finish(ticket, 0).ok:
				return "Wrong finish or old ticket."
			if farm.skill_xp("agronomy", ME) or not farm.pollen_finish(ticket, step).ok:
				return "Missed the last drop."
			break
		if step % 2 == 0:
			w.out[ME][3] += PI
			if farm.pollen_step(ticket, step).ok:
				return "Wrong heading."
			w.out[ME][3] -= PI
		else:
			_stand(w, ME, turn, step - 1)
			if farm.pollen_step(ticket, step).ok:
				return "Emptied away from the pot."
			_stand(w, ME, turn, step)
		var answer := farm.pollen_step(ticket, step)
		if not answer.ok or answer.step != step + 1 or farm.pollen_step(ticket, step) != answer:
			return "Repeated a catch or drop."
	var xp := farm.skill_xp("agronomy", ME)
	if xp <= 0 or not farm.pollen_finish(ticket, 9).ok or farm.skill_xp("agronomy", ME) != xp or farm.pollen_start(0, 3, 0).ok:
		return "Wrong payment or the same pot twice."
	return ""

func _new_session() -> Node:
	return Eggs.Lossy.new()

func _send_step(guest: Node, action: StringName, args: Array) -> Dictionary:
	for link: Dictionary in _host_end._links.values():
		link.tokens = float(SessionScript.BURST)
	return _ask(guest, action, args)

func test_friends() -> String:
	var tree := GameState.get_tree()
	await tree.physics_frame
	var walker := Walker.new()
	tree.root.add_child(walker)
	var problem := _play(_friends.bind(walker))
	walker.free()
	return problem

func _packet(guest: Node, walker: Walker) -> bool:
	var who: String = guest.commands.state.local_player_id
	var pos := walker.global_position
	var yaw := walker.rotation.y
	_now += WalkersScript.STILL_MS
	guest.commands.walkers.moved(pos, yaw, walker.model.speed_mps, _now)
	var w: Node = _host_end.commands.walkers
	# The test walks faster than the clock that the host checks distances by.
	w._reach.erase(who)
	return _both(func() -> bool: return w.spot(w.out[who]).is_equal_approx(pos) and absf(angle_difference(w.out[who][3], yaw)) < 0.001)

func _friends(farm: GameStateScript, guest: Node, walker: Walker) -> String:
	var who: String = guest.commands.state.local_player_id
	var at := PollenPuffs.place(farm, 0, 7)
	var w: Node = farm.walkers_node
	var args := [0, 7, Mode.SHARP, -6]
	_walk(who, at + Vector2.RIGHT * 5)
	if _send_step(guest, &"pollen_start", args).ok:
		return "Guest started from far away."
	_walk(who, at)
	_walk(ME, at)
	walker.position = GolfCart.ground(farm, at)
	guest.commands.walkers.went_out(at.x, at.y)
	var span: Vector2 = PollenPuffs.deal(farm.world_seed, 7, 0, 1).span
	_park(farm, at + span)
	var blocked := _send_step(guest, &"pollen_start", args)
	if blocked.ok or blocked.reason != "A cart is in the way." or who in farm._pollen_turns:
		return "Started a Sharp round through a cart."
	farm.carts.clear()
	farm.carts_changed.emit()
	for bad: Array in [[0, 7, 0, 0], [0, 7, 0, "page"], [0, 7, 0, -1, who], [0.0, 7, 0]]:
		if FarmCommands.problem(&"pollen_start", bad) == "":
			return "Bad page or player argument."
	guest.answer_timeout_ms = 100
	_host_end.drop = SessionScript.ANSWER
	if _send_step(guest, &"pollen_start", args).ok or who not in farm._pollen_turns:
		return "Opening answer did not drop."
	var turn := farm._pollen_turns[who]
	var ticket: int = turn.ticket
	if PollenPuffs.heard(turn.answer.puffs) != turn.row.puffs:
		return "The guest would look for other puffs than the host."
	_park(farm, at + span)
	if _send_step(guest, &"pollen_start", args) != turn.answer or farm.pollen_finish(ticket, 9, ME).ok:
		return "Wrong player or ticket after retry."
	farm.carts.clear()
	farm.carts_changed.emit()
	if _send_step(guest, &"pollen_finish", [ticket, 9]).ok or _send_step(guest, &"pollen_step", [ticket, -1]).ok:
		return "Guest skipped a trip."
	for step: int in 10:
		turn.from = 0
		var action := &"pollen_finish" if step == 9 else &"pollen_step"
		var ask := [ticket, step]
		var stop := at + PollenPuffs.goal(turn.row, step)
		var way := (stop - GolfCart.flat(walker.position)).normalized()
		var stride := Vector3(way.x, 0, way.y)
		for tick: int in 400:
			walker.walk(stride, 1.0 / 60)
			if GolfCart.flat(walker.position).distance_to(stop) <= (0.52 if step % 2 else 0.26):
				break
		if step == 0:
			walker.walk(-stride, 1.0 / 60)
			if not _packet(guest, walker) or _send_step(guest, action, ask).ok or turn.answer.step != 0:
				return "Guest caught a puff facing backwards."
			walker.walk(stride, 1.0 / 60)
		if not _packet(guest, walker):
			return "Guest walk did not reach the host at step %d." % step
		if step in [0, 9]:
			guest.drop = SessionScript.COMMAND
			if _send_step(guest, action, ask).ok or turn.answer.step != step or farm.skill_xp("agronomy", who):
				return "Lost request acted."
			_host_end.drop = SessionScript.ANSWER
			if _send_step(guest, action, ask).ok:
				return "The answer got through."
		var reply := _send_step(guest, action, ask)
		if not reply.ok or _send_step(guest, action, ask) != reply:
			return "Lost or repeated step %d." % step
		if step == 0:
			var watcher := _join()
			if not watcher or not _both(func() -> bool: return watcher.commands.walkers.gathering.get(who, {}).get("phase") == "carry"):
				return "Late join missed the loaded paddle."
			var find: Dictionary = watcher.commands.walkers.gathering[who].find
			if find.at != at or find.pollen != turn.row.gold:
				return "Wrong pot or cluster."
	var xp := farm.skill_xp("agronomy", who)
	var own := farm.pollen_start(0, 7, Mode.OFF)
	if xp <= 0 or not own.ok or not farm.pollen_finish(own.ticket, 0).ok or farm.skill_xp("agronomy", ME) != xp:
		return "Wrong pay for friends sharing a pot."
	if _send_step(guest, &"pollen_start", args).ok:
		return "Paid the guest twice."
	for id: String in ["-1", "01", "1.0", "11a", "4", "", str(Forage.WIDTH * Forage.WIDTH * 10)]:
		if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "pollen", id, "carry", 0])):
			return "Bad pose accepted."
	if guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "pollen", "0", "roll", 0])):
		return "Unknown phase."
	if not guest._guest_read(var_to_bytes([SessionScript.PICK_TOLD, ME, "pollen", "3", "cheer", 0])) or guest.commands.walkers.pollen_shower < 0:
		return "The helmet puff missed a friend."
	var next := PollenPuffs.place(farm, 1, 7)
	_walk(who, next)
	var b := _send_step(guest, &"pollen_start", [1, 7, 3])
	w.out.erase(who)
	if not b.ok or _send_step(guest, &"pollen_finish", [b.ticket, 0]).ok or farm.skill_xp("agronomy", who) != xp:
		return "Guest paid after leaving the scene."
	_walk(who, next)
	if not _send_step(guest, &"pollen_start", [1, 7, 0]).ok:
		return "Next pot blocked."
	guest.leave()
	if not _both(func() -> bool: return who not in _host_end.players) or w.hands_busy(who):
		return "Guest left holding a paddle."
	var again := _session()
	again.profile._key = guest.profile._key
	var sync := _watch(again)
	again.join(LOCAL, _host_end.port())
	if not _both(func() -> bool: return sync.has_farm()) or again.commands.state.local_player_id != who or again.commands.state.pollen_puffs != farm.pollen_puffs:
		return "Guest lost progress."
	CoopSession.players.assign(_host_end.players)
	_walk(who, at)
	return "Pot reopened." if _send_step(again, &"pollen_start", args).ok else ""

func test_save() -> String:
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	GameState.pollen_puffs = book
	var data := GameState.farm_to_dict()
	if GameState.farm_from_dict(data) != "" or GameState.pollen_puffs != book:
		return "Lost pots on load."
	var many := {}
	for i: int in GameState.MAX_KNOWN_GUESTS + 2:
		many[str(i)] = [0]
	if KnockStones.valid({"day": day, "done": many}, many.keys(), PollenPuffs.COUNT):
		return "Too many players."
	for bad: Variant in [null, [], 0, {"day": -1, "done": {}}, {"day": SurveyNails.LIMIT + 1, "done": {}},
			{"day": 0.0, "done": {}}, {"day": day, "done": []}, {"day": day, "done": {}, "extra": 0},
			{"day": day, "done": {"nobody": [0]}}, {"day": day, "done": {ME: 1}}, {"day": day, "done": {ME: [0.0]}},
			{"day": day, "done": {ME: [-1]}}, {"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [1, 1]}},
			{"day": day, "done": {ME: [0, 1, 2, 3, 4]}}]:
		data.pollen_puffs = bad
		if GameState.farm_dict_problem(data) == "":
			return "Accepted %s." % [bad]
	data.pollen_puffs = {"day": day + 1, "done": {ME: [1]}}
	if GameState.farm_from_dict(data) != "" or not GameState.pollen_puffs.done.is_empty():
		return "A future pot counted."
	data.erase("pollen_puffs")
	if GameState.farm_from_dict(data) != "" or not GameState.pollen_puffs.is_empty():
		return "Old save."
	GameState.pollen_puffs = book
	GameState.guest_ids["key"] = "player_2"
	GameState.pollen_puffs.done["player_2"] = [1]
	var signals: Array = []
	GameState.pollen_puffs_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	GameState._forget_a_guest([ME])
	if signals.size() != 1 or "player_2" in GameState.pollen_puffs.done:
		return "Forgotten guest kept a pot."
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	return "" if GameState.pollen_puffs.is_empty() else "Pots carried to a new farm."

func test_panel() -> String:
	var root := GameState.get_tree().root
	var old := [root.content_scale_size, root.content_scale_factor, GameSettings.text_size(), GameSettings.sound_volume(),
		GameSettings.reduced_effects(), MinigameSettings.mode(), FarmCommands.remote, FarmCommands.guest, RoverController.input_blocked]
	var out := CoopWalkers.out.duplicate(true)
	GameState.new_farm()
	GameState.gem_state.erase(ShownFirst.KEY)
	GameState.set_world_seed(384)
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 12)
	root.content_scale_size = Vector2i(640, 360)
	root.content_scale_factor = 1.25
	GameSettings.set_text_size(1.25)
	GameSettings.set_sound_volume(0)
	RoverController.input_blocked = false
	var view := PollenPuffsView.new()
	root.add_child(view)
	var walker := Walker.new()
	walker.camera = Camera3D.new()
	view.add_child(walker.camera)
	view.add_child(walker)
	var problem := await _pages(root, view, walker)
	view.free()
	CoopWalkers.out.assign(out)
	root.content_scale_size = old[0]
	root.content_scale_factor = old[1]
	GameSettings.set_text_size(old[2])
	GameSettings.set_sound_volume(old[3])
	GameSettings.set_reduced_effects(old[4])
	MinigameSettings.set_mode(old[5])
	FarmCommands.remote = old[6]
	FarmCommands.guest = old[7]
	RoverController.input_blocked = old[8]
	return problem

func _open(root: Window, view: PollenPuffsView, walker: Walker) -> PollenPuffsUI:
	GameState.pollen_puffs = {}
	view.refresh()
	CoopWalkers.gathering.erase(ME)
	walker.position = view.pots[0].position
	CoopWalkers.stand(ME, walker.position)
	var page := PollenPuffsUI.new()
	root.add_child(page)
	page.set_process(false)
	page.start(view, 0, walker)
	for i: int in 4:
		await root.get_tree().process_frame
	return page

func _obstructions(root: Window, view: PollenPuffsView, walker: Walker) -> String:
	# A distant drive must not even rebuild the ground cache key.
	PollenPuffs._key = []
	_park(GameState, Vector2.ZERO)
	GameState.carts.clear()
	GameState.carts_changed.emit()
	if not PollenPuffs._key.is_empty():
		return "Driving past the pots checked the whole farm."
	MinigameSettings.set_mode(Mode.SHARP)
	var page := await _open(root, view, walker)
	if not page._ticket:
		page.close()
		return "No Sharp round to block."
	var at := page._at
	var ticket := page._ticket
	var messages: Array[String] = []
	page.done.connect(func(words: String) -> void: messages.append(words))
	var beside: Vector2 = at + page._row.span
	var catch_at := at + PollenPuffs.goal(page._row, 0)
	_park(GameState, beside)
	page._process(0.75)
	var withdrew := not page._closed and view.pots[0].visible and not view._ring.visible and 0 not in view.left
	GameState.carts.clear()
	GameState.carts_changed.emit()
	page._process(0.1)
	if not withdrew or view.left.get(0) != at or not view._ring.visible or GameState._pollen_turns.get(ME, {}).get("ticket") != ticket:
		page.close()
		return "A crossing cart should pause the walk and leave the same ticket."
	_park(GameState, catch_at)
	page._process(0.75)
	var paused := not page._closed and page._hint.text == "A cart is in the way."
	page._process(0.25)
	var expired := page._closed and messages == ["A cart is in the way."]
	page.close()
	GameState.carts.clear()
	GameState.carts_changed.emit()
	if not paused or not expired or view.left.get(0) != at or ME in GameState._pollen_turns:
		return "A cart should take the pot out of play only while it blocks the walk."
	page = await _open(root, view, walker)
	messages.clear()
	page.done.connect(func(words: String) -> void: messages.append(words))
	page._process(0.1)
	for far: float in [8.0, 12.0]:
		walker.position = ForageView._ground(at + Vector2.UP * far)
		CoopWalkers.stand(ME, walker.position)
		page._process(0.1)
		if page._closed != (far > PollenPuffs.AREA_M):
			page.close()
			return "%.0f meters from the pot, closed is %s." % [far, page._closed]
	if messages != [PollenPuffs.AWAY] or ME in GameState._pollen_turns or view.left.get(0) != at or walker.paddle_walk.is_valid():
		return "Walking away should end the game politely and leave the pot."
	for lower_first: bool in [true, false]:
		page = await _open(root, view, walker)
		if not page._ticket or RoverController.input_blocked or not RoverController.panel_has_stick(root.get_tree()):
			page.close()
			return "The strip should hold the stick through the modal group."
		var top := GatherPanel.new()
		root.add_child(top)
		if not lower_first:
			top.close()
		page._process(PollenPuffs.WAIT)
		var closed := page._closed and not walker.paddle_walk.is_valid() and RoverController.input_blocked == lower_first
		top.close()
		page.close()
		if not closed or RoverController.input_blocked or RoverController.panel_has_stick(root.get_tree()):
			return "The wrong panel held the keys after timeout."
		var before := walker.position.x
		Input.action_press(&"rover_steer_right")
		await root.get_tree().physics_frame
		await root.get_tree().physics_frame
		Input.action_release(&"rover_steer_right")
		if walker.position.x <= before:
			return "The walker stayed stuck after both panels closed."
	return ""

func _pages(root: Window, view: PollenPuffsView, walker: Walker) -> String:
	var input := Press.new()
	var blocked := RoverController.input_blocked
	var problem := await _obstructions(root, view, walker)
	if problem != "":
		return problem
	for mode: int in 4:
		GameSettings.set_reduced_effects(mode == Mode.RELAXED)
		MinigameSettings.set_mode(mode)
		var page := await _open(root, view, walker)
		var error := ""
		if not page._ticket or not page._go.has_focus() or not page.get_rect().encloses(page._panel.get_global_rect()):
			error = "Start, focus or fit. " + page._hint.text
		input._press(page._go, "pad")
		if page._guided or not page._pending:
			error = "Opening press carried through."
		page._process(0.1)
		if mode == Mode.OFF:
			input._press(page._go, "mouse")
		else:
			for i: int in 10:
				if error != "":
					break
				var turn := GameState._pollen_turns[ME]
				turn.from = 0
				if mode == Mode.SHARP and i == 1:
					page._request()
					if page._hint.text != "Walk back to the pot." or page._ticket != turn.ticket or page._step != i:
						error = "A refused drop lost the trip."
						break
				input._press(page._go, ["mouse", "key", "pad"][i % 3])
				if not page._guided or page._direction() == Vector3.ZERO:
					error = "No walk at %d. %s" % [i, page._hint.text]
					break
				var before := walker.position
				for frame: int in 400:
					await root.get_tree().physics_frame
					if page._direction() == Vector3.ZERO:
						break
				if GolfCart.flat(walker.position - before).length() < 1.0:
					error = "A trip barely moved."
				if mode == Mode.SHARP and i == 0:
					# A turn can reach the host before the catch request.
					var wind: Vector2 = turn.row.puffs[0]
					var key := &"rover_steer_left" if wind.x > 0 else &"rover_steer_right"
					if absf(wind.y) > absf(wind.x):
						key = &"rover_forward" if wind.y > 0 else &"rover_reverse"
					Input.action_press(key)
					await root.get_tree().physics_frame
					Input.action_release(key)
					page._request()
					if page._hint.text != "Face the puff inside the ring." or page._ticket != turn.ticket or page._step != i:
						error = "A refused heading lost the trip."
						break
					input._press(page._go, "key")
					await root.get_tree().physics_frame
					if not page._guided or page._step != i:
						error = "The paddle resent the catch instead of turning."
						break
				page._process(5.0)
				if i < 9 and (page._step != i + 1 or not page._go.has_focus()):
					error = "Lost a trip or focus."
				await root.get_tree().process_frame
		if error == "" and (page._pending or not page._back.has_focus() or not page._hint.text.contains("Agronomy XP")):
			error = "Missing result."
		page.close()
		if error != "" or walker.paddle_walk.is_valid() or RoverController.input_blocked != blocked:
			return "Closing the paddle. " + error
	MinigameSettings.set_mode(Mode.OFF)
	FarmCommands.guest = true
	var host := {"hold": true, "sent": [], "replies": [{"ok": false, "reason": "Hold steady."}, null]}
	FarmCommands.remote = func(action: StringName, args: Array) -> Variant:
		host.sent.append([action, args])
		if action == &"pollen_start" or (action == &"pollen_finish" and host.hold):
			while host.hold:
				await root.get_tree().process_frame
			if action == &"pollen_finish":
				return {"ok": true, "ticket": 77}
			return {"ok": true, "ticket": 77, "mode": 3, "level": 1, "step": 0}
		return host.replies.pop_front() if action == &"pollen_finish" else ""
	for how: String in ["esc", "pad", "mouse", "load"]:
		host.hold = how != "mouse"
		var page := await _open(root, view, walker)
		page._process(0.1)
		var cancel := page._page_id
		if how == "mouse":
			host.hold = true
			input._press(page._go, "key")
			cancel = 77
		match how:
			"esc":
				var esc := InputEventKey.new()
				esc.keycode = KEY_ESCAPE
				input._key(root, esc)
			"pad":
				var back := InputEventJoypadButton.new()
				back.button_index = JOY_BUTTON_B
				input._key(root, back)
			"mouse": input._press(page._back, "mouse")
			"load": GameState.farm_loaded.emit()
		host.hold = false
		if not page._closed or [&"pollen_cancel", [cancel]] not in host.sent or walker.paddle_walk.is_valid():
			page.close()
			return "Failed to cancel with " + how
		await root.get_tree().process_frame
	var covered := await _open(root, view, walker)
	covered._process(0.1)
	host.hold = true
	input._press(covered._go, "key")
	var top := GatherPanel.new()
	root.add_child(top)
	host.hold = false
	await root.get_tree().process_frame
	covered._process(0.1)
	var finished := not covered._go.visible and covered._hint.text.contains("Agronomy XP") and top._track.has_focus()
	top.close()
	covered._process(0.1)
	var focused := covered._back.has_focus()
	covered.close()
	if not finished or not focused:
		return "The final reply stole focus or left Close without it."
	var last := await _open(root, view, walker)
	last._process(0.1)
	input._press(last._go, "key")
	var refused := not last._lost and last._ticket == 77 and last._hint.text == "Hold steady." and last._go.text == "Fill the pot"
	input._press(last._go, "key")
	var lost := last._lost and last._pending
	GameState.pollen_puffs = {"day": view.day, "done": {ME: [0]}}
	last._process(0.1)
	last.close()
	return "" if refused and lost and not last._pending else "Refusal, loss or late payment."
