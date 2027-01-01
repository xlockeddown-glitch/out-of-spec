extends RefCounted

func test_two_hundred_days() -> String:
	var context := LayoutSweep.lane_context()
	for world_seed: int in [0, 7, 99, 384, 424242]:
		var obstacles: Dictionary[Vector2i, String] = context.fixed.duplicate()
		for prop: Dictionary in BigScatter.props(world_seed):
			LayoutSweep._box(obstacles, prop.at, Vector2(prop.size.x, prop.size.z) * 0.5, "rock")
		var reachable := LayoutSweep._reachable(obstacles)
		var previous: Array[Dictionary] = []
		for day: int in 40:
			var today := Meetings.for_day(world_seed, day)
			if today == previous or today != Meetings.for_day(world_seed, day):
				return "The daily layout did not change or did not repeat."
			previous = today
			var problem := _check(today, Forage.for_day(world_seed, day), FarmBorders.open_ground(world_seed), reachable)
			if problem != "":
				return "Seed %d day %d. %s" % [world_seed, day, problem]
	return ""


func _check(today: Array[Dictionary], finds: Array[Dictionary], ground: FarmBorders.Taken, reachable: Dictionary) -> String:
	var counts: Dictionary = {}
	var sides: Dictionary = {}
	var gifts: int = 0
	var seen: Dictionary = {}
	for m: Dictionary in today:
		var at: Vector2 = m.at
		if seen.has(m.id) or seen.values().any(func(p: Vector2) -> bool: return at.distance_to(p) < 20):
			return "Crowded or repeated meeting %s." % m
		seen[m.id] = at
		if not ground.is_free(at, 4, {Terrain.cell_at(at): true}) or not reachable.has(Terrain.cell_at(at)):
			return "Blocked home at %s." % at
		if FarmBorders._cells(at, 4, 0).keys().any(func(c: Vector2i) -> bool: return ground.dressing.has(c)) or BiomeData.road_gap(at) <= BiomeData.ROAD_HALF_M + 4:
			return "Blocked ground at %s." % at
		if OuterFill.on_drawn_path(at, 4) or BiomeData.on_road(at) or Terrain.water_depth_m(at, true) > 0:
			return "Traffic or wet ground at %s." % at
		for p: Vector3 in WildAnimals.HOME_SPOTS.values():
			if at.distance_to(Vector2(p.x, p.z)) < 15:
				return "Too near a feeding spot."
		if finds.any(func(f: Dictionary) -> bool: return at.distance_to(f.at) < 8):
			return "Too near a find."
		var ring: bool = maxf(absf(at.x), absf(at.y)) >= 80
		if m.kind != "night_rabbits" and ring != (m.kind in ["pair", "file", "far_hen", "sleepers"]):
			return "Wrong region for %s." % m
		if ring:
			sides[Vector2(signf(at.x), 0) if absf(at.x) > 80 else Vector2(0, signf(at.y))] = true
		counts[m.kind] = int(counts.get(m.kind, 0)) + 1
		if m.gift in ["stone", "seed_stock"]:
			gifts += 1
	if gifts != 1 or sides.size() != 4 or counts != {"chicks": 1, "lookout": 1, "pair": 2, "file": 1, "far_hen": 1, "night_rabbits": 2, "sleepers": 1}:
		return "Got %s, %d sides, %d gifts." % [counts, sides.size(), gifts]
	return ""


func test_clock_loops() -> String:
	var host := Meetings.for_day(384, 1)
	var guest := Meetings.for_day(384, 1)
	for i: int in host.size():
		for minute: int in 1440:
			var at := Meetings.at_time(host[i], minute)
			if at.distance_to(host[i].at) > 3 or at != Meetings.at_time(guest[i], minute) or at != Meetings.at_time(host[i], minute + 1440):
				return "Loop left home or disagreed at %s." % minute
	return ""


const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func _with_farm(check: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 12.0)
	var farm: State = State.new()
	farm.build_registry()
	farm.set_world_seed(384)
	farm.walkers_node = CoopWalkers.get_script().new()
	var problem: String = check.call(farm, Meetings.for_day(farm.world_seed, 1))
	farm.walkers_node.free()
	farm.free()
	GameClock.elapsed_days = held
	return problem


func _stand(farm: State, at: Vector2) -> void:
	farm.walkers_node.stand(HOST, Vector3(at.x, 0, at.y))


func test_free_refusals_and_one_reward() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var calls: Array[bool] = []
		farm.meetings_changed.connect(func() -> void: calls.append(true))
		var m: Dictionary = today.front()
		var moved := "It has moved on."
		if farm.meet_animal(m.id, 1) != "Walk a little closer.":
			return "Called from a vehicle."
		_stand(farm, today.back().at)
		if farm.meet_animal(today.back().id, 1) != moved:
			return "Sleeping goats in daylight."
		var reach: float = 3.5 + Meetings.KINDS[m.kind].radius
		_stand(farm, m.at + Vector2.RIGHT * (reach + 0.01))
		if farm.meet_animal(m.id, 1) != "Walk a little closer.":
			return "Called from too far away."
		_stand(farm, m.at + Vector2.RIGHT * (reach - 0.01))
		if farm.meet_animal(m.id, 0) != moved or farm.meet_animal("missing", 1) != moved:
			return "Accepted a stale or invented slot."
		var cell := Terrain.cell_at(m.at) + Vector2i.RIGHT
		farm.structures[cell] = {"kind": "shed", "rot": 0}
		if farm.meet_animal(m.id, 1) != moved:
			return "Walked through a shed."
		farm.structures.clear()
		farm.plantings[Vector3i(cell.x, 0, cell.y)] = {}
		if farm.meet_animal(m.id, 1) != moved:
			return "Walked through a planting."
		farm.plantings.clear()
		if not calls.is_empty() or not farm.animals_met.is_empty() or farm.skill_xp("taming", HOST) != 0:
			return "A refusal changed the farm."
		var expected: Dictionary = {"chicks": 4, "lookout": 5, "pair": 6, "file": 7, "far_hen": 8, "night_rabbits": 9, "sleepers": 10}
		for meet: Dictionary in today:
			if Meetings.KINDS[meet.kind].night:
				GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 19.5)
			if meet != m:
				_stand(farm, meet.at)
			var before := farm.skill_xp("taming", HOST)
			var signals := calls.size()
			var line: String = DataManager.get_value(&"animals", "meetings/" + meet.kind).lines[0]
			var item := "stone" if meet.gift == "stone" else FabRules.COLLECTIBLE_INPUT + "seed_stock"
			var stock := TradeRules.stock(farm, item)
			if meet.gift != "":
				line += " There's something by its feet: %s." % TradeRules.good_name(item)
			if farm.meet_animal(meet.id, 1) != line or farm.meet_animal(meet.id, 1) != "You've already stopped here today.":
				return "Wrong line or second press for %s." % meet.id
			if calls.size() != signals + 1 or farm.skill_xp("taming", HOST) != before + expected[meet.kind] or TradeRules.stock(farm, item) != stock + int(meet.gift != ""):
				return "Wrong signal, XP or gift for %s." % meet.id
		return "")


func test_today_yesterday_and_bad_books() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var m: Dictionary = today.front()
		_stand(farm, m.at)
		farm.meet_animal(m.id, 1)
		var book := farm.farm_to_dict()
		farm.animals_met.clear()
		if farm.farm_from_dict(book) != "" or not farm.met_today(m.id, HOST):
			return "Reload lost this player's meeting."
		var old := book.duplicate(true)
		old.erase("animals_met")
		if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty():
			return "An old save inherited visits."
		for bad: Variant in [1, {"day": -1, "players": {}}, {"day": 1}, {"day": 1, "players": []},
				{"day": 1, "players": {1: []}}, {"day": 1, "players": {HOST: 2}}, {"day": 1, "players": {HOST: ["unknown"]}},
				{"day": 1, "players": {HOST: [m.id, m.id]}}, {"day": 1, "players": {HOST: [5]}}]:
			old.animals_met = bad
			if not farm.farm_from_dict(old).contains("animals_met"):
				return "Accepted bad record %s." % [bad]
		old.animals_met = {"day": 0, "players": {HOST: [m.id]}}
		if farm.farm_from_dict(old) != "" or not farm.animals_met.is_empty() or farm.farm_from_dict(book) != "":
			return "Day zero or valid reload failed."
		GameClock.elapsed_days += 1.0
		if farm.met_today(m.id, HOST) or not farm.farm_to_dict().animals_met.is_empty() or farm.farm_from_dict(book) != "" or not farm.animals_met.is_empty():
			return "Yesterday's record survived."
		_stand(farm, Meetings.for_day(farm.world_seed, 2).front().at)
		return "" if farm.meet_animal(m.id, 2).begins_with("The last chick stops") else "The line did not rotate.")


func test_notebook_remembers_a_friend() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var hidden := Notebook._animals(farm).slice(3)
		for m: Dictionary in today:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22.0 if Meetings.KINDS[m.kind].night else 12.0)
			farm.walkers_node.stand("player_2", Vector3(m.at.x, 0, m.at.y))
			farm.meet_animal(m.id, 1, "player_2")
		GameClock.elapsed_days += 1.0
		var known := Notebook._animals(farm).slice(3)
		if hidden.size() != 27 or known.size() != 27:
			return "Twenty-seven rows should follow the feeding groups."
		for i: int in 7:
			var hint: String = "Take a walk close to home." if i < 2 else ("Go out after dark." if i >= 5 else "Far out, where the fields end.")
			var words: Dictionary = DataManager.get_value(&"animals", "meetings/" + Meetings.KINDS.keys()[i])
			if hidden[i].name != "???" or hidden[i].text != hint or hidden[i].found:
				return "Spoiled a meeting."
			if not known[i].found or known[i].name != words.name or known[i].text != words.verb:
				return "Forgot a friend's visit."
		return "")


const World: GDScript = preload("res://tests/test_claim_world.gd")


func test_farm_camera_key_and_rover() -> String:
	var world: World = World.new()
	var saved: Dictionary = world._saved()
	var paused := GameClock.paused
	var still := GameSettings.reduced_effects()
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	GameState.animals_met = {}
	GameSettings.set_reduced_effects(false)
	var farm: Node = await world._open_farm()
	farm._world_camera.follow_smoothing = 0.0
	var result: String = await _visit(world, farm, farm._meetings)
	world._end_farm(farm)
	world._put_back(saved)
	GameSettings.set_reduced_effects(still)
	GameClock.paused = paused
	return result


func _art(view: MeetingsView, models: Dictionary[String, Mesh]) -> String:
	var patches: MultiMesh = view._patches.multimesh
	var draws := 1 + patches.mesh.get_surface_count()
	var triangles := RoundKit.made("meeting_puff", view._puff).get_faces().size() / 3
	triangles += patches.mesh.get_faces().size() / 3 * patches.instance_count
	var animals := 0
	for group: Dictionary in view.groups:
		var spec: Dictionary = Meetings.KINDS[group.kind]
		animals += spec.count
		var adult: String = "sleepers" if group.kind == "sleepers" else spec.animal
		var batches: Dictionary[String, MultiMeshInstance3D] = {adult: group.node}
		if group.kind == "chicks":
			batches["chick"] = group.chicks
		for kind: String in batches:
			var node := batches[kind]
			var batch := node.multimesh
			var expected: int = spec.count if group.kind != "chicks" else (3 if kind == "chick" else 1)
			if batch.instance_count != expected or node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				return "Missing animal or unexpected shadow."
			var mesh := batch.mesh
			if models.get_or_add(kind, mesh) != mesh:
				return "Unshared %s mesh." % kind
			if absf(mesh.get_aabb().position.y) > 0.02:
				return "%s feet are off the ground." % kind
			var faces := mesh.get_faces().size() / 3
			if mesh.get_surface_count() != 1 or faces > (1400 if kind in ["goat", "sleepers"] else 900):
				return "Over budget %s mesh with %d triangles." % [kind, faces]
			draws += 1
			triangles += faces * batch.instance_count
		if group.has("stone"):
			draws += group.stone.mesh.get_surface_count()
			triangles += group.stone.mesh.get_faces().size() / 3
	if models.goat == models.sleepers:
		return "The sleeping goats still stand."
	if patches.instance_count != animals:
		return "Expected one patch per animal."
	print("  All meetings together cost %d draws and %d triangles." % [draws, triangles])
	if draws > 16 or triangles > 30000:
		return "Meetings exceeded their budget."
	return ""


func _patch_sizes(view: MeetingsView, target: Dictionary) -> Array[float]:
	var patches: MultiMesh = view._patches.multimesh
	var sizes: Array[float] = []
	var slot := 0
	for group: Dictionary in view._near:
		if not group.node.visible:
			continue
		for pose: Transform3D in group.poses:
			if group.id == target.id:
				var patch := view._patch_poses[slot]
				var floor_at := ForageView._ground(Vector2(pose.origin.x, pose.origin.z))
				if group.has("stone"):
					floor_at.y += group.stone.mesh.get_aabb().end.y * group.shown
					if not pose.origin.is_equal_approx(floor_at):
						return []
				if not patch.origin.is_equal_approx(floor_at + Vector3.UP * CuteLook.BLOB_LIFT_M):
					return []
				sizes.append(patch.basis.x.length())
			slot += 1
	if patches.visible_instance_count != slot:
		return []
	return sizes


## How far the first animal's feet are off the ground.
func _height(m: Dictionary) -> float:
	var feet: Vector3 = m.poses.front().origin
	return feet.y - ForageView._ground(Vector2(feet.x, feet.z)).y


func _visit(world: World, farm: Node, view: MeetingsView) -> String:
	var models: Dictionary[String, Mesh] = {}
	var art := _art(view, models)
	if art != "":
		return art
	var lookout := ZoneDepth.find_in({"finds": view.groups}, "lookout_0")
	for m: Dictionary in view.groups:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 22 if Meetings.KINDS[m.kind].night else 12)
		var drive := _drive(farm, view, m)
		if drive != "":
			return drive
	# Check the feet on both stones and catch the rabbits at the top of a hop.
	for m: Dictionary in view.groups:
		if not m.has("stone") and m.kind != "night_rabbits":
			continue
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12 if m.has("stone") else 23 + 0.5 / 60)
		var hops: bool = m.kind == "night_rabbits"
		await world._stand(m.at + Vector2.RIGHT * (8 if hops else 1))
		# Animals in the picture take 20 s to change over, and where the camera is by now depends on the machine.
		m.shown = 1.0
		view._process(0.016)
		if _patch_sizes(view, m).size() != Meetings.KINDS[m.kind].count:
			return "Misplaced shadow under %s." % m.id
		if hops:
			m.paused = 0.0
			for frame: int in 30:
				view._process(0.016)
			if _height(m) < 0.2:
				return "Missed the hop: %.2f m up, hop %.2f, %.2f behind." % [_height(m), m.hop, m.paused]
			# They come down to wait for a player close by, at the same clock time.
			await world._stand(m.at + Vector2.RIGHT)
			for frame: int in 30:
				view._process(0.016)
			if _height(m) > 0.01:
				return "The rabbits wait in the air."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	var hen := ZoneDepth.find_in({"finds": view.groups}, "chicks_0")
	hen.shown = 1.0
	await world._stand(hen.at + Vector2.RIGHT)
	for frame: int in 60:
		if farm._verb_prompt.visible and farm._verb_prompt.text.contains("Hen with three chicks"):
			break
		await world._frames(1)
	if not farm._verb_prompt.visible or not farm._verb_prompt.text.contains("Hen with three chicks  Count them"):
		return "Wrong E label %s." % farm._verb_prompt.text
	GameSettings.set_reduced_effects(true)
	view._process(0.1)
	var poses: Array = hen.poses.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 17)
	await world._frames()
	if poses.size() != 4 or poses != hen.poses:
		return "Movement with reduced effects."
	var height: float = models.hen.get_aabb().size.y * poses[0].basis.y.length()
	for i: int in range(1, 4):
		var ratio: float = models.chick.get_aabb().size.y * poses[i].basis.y.length() / height
		if models.chick == models.hen or ratio < 0.40 or ratio > 0.45:
			return "Wrong chick model or relative height %f." % ratio
	GameSettings.set_reduced_effects(false)
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames(3)
	if not GameState.met_today(hen.id, HOST) or farm.verb_target().has("meeting") or not world._log(farm).back().contains("You count three chicks. You count again to be sure, and there are still three."):
		return "E did not leave one line and remove the prompt."
	if not view.has_node("Puff"):
		return "No puff for the walker."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 20)
	await world._frames()
	if not hen.node.visible or hen.wait <= 0 or not view.get_viewport().get_camera_3d().is_position_in_frustum(ForageView._ground(hen.at)):
		return "The chicks vanished in view at dusk."
	await world._tree().create_timer(0.95).timeout
	if view.has_node("Puff"):
		return "The puff stayed up."
	var full := _patch_sizes(view, hen)
	view._process(19.1)
	view._process(0.2)
	if hen.shown >= 1 or hen.shown <= 0:
		return "No soft shrink after the wait."
	var fading := _patch_sizes(view, hen)
	if full.size() != 4 or fading.size() != 4:
		return "Visible patches did not match the animals."
	for i: int in 4:
		if full[i] <= 0 or not is_equal_approx(fading[i], full[i] * hen.shown):
			return "Patch %d did not shrink with its bird." % i
	# Anything still on screen fades softly, however far; only what is off screen goes at once.
	var camera := view.get_viewport().get_camera_3d()
	for far: float in [14.0, 17.0]:
		await world._stand(hen.at + Vector2.RIGHT * far)
		if not camera.is_position_in_frustum(ForageView._ground(hen.at)):
			return "The hen should be on screen %s m away." % far
		if not hen.node.visible or hen.shown <= 0 or hen.wait <= 0:
			return "The chicks popped out in view %s m away at dusk." % far
	await world._stand(hen.at + Vector2.RIGHT * 60)
	await world._frames(3)
	if camera.is_position_in_frustum(ForageView._ground(hen.at)) or hen.node.visible:
		return "Still here after dusk, off screen."
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	var feed: Vector3 = farm._animals._groups.dome_hen.spot_pos
	GameState.marmalade_state = {"sheet": MarmaladeRun.sheet_for(400, 400, 0.02)}
	var find: Dictionary = farm._forage.left.front()
	for at: Vector2 in [find.at, Vector2(feed.x, feed.z), DoorGrease.spot()]:
		lookout.at = at
		view._last = Vector2.INF
		await world._stand(at)
		var old: Dictionary = farm.verb_target()
		if view.target().is_empty() or not (old.has("forage") or old.has("door") or old.get("verb") == WildAnimals.VERB_FEED):
			return "Lost an older prompt to %s." % old
	# With both in reach, E goes to whichever is nearer.
	for near: bool in [true, false]:
		lookout.at = find.at + Vector2.RIGHT * (1.9 if near else -0.8)
		view._last = Vector2.INF
		await world._stand(find.at + Vector2.RIGHT * 1.2)
		var chosen: Dictionary = farm.verb_target()
		if farm._forage.target().is_empty() or view.target().is_empty():
			return "The find and the goat are not both in reach."
		if chosen.has("meeting") != near or chosen.has("forage") == near:
			return "The nearer one did not get E (goat nearer: %s): %s" % [near, chosen]
	var prompt := await _prompt_beside_rover_and_ping(world, farm, view, lookout)
	if prompt != "":
		return prompt
	for id: String in ["file_0", "pair_0", "lookout_0"]:
		var pass_problem := await _offset_pass(farm, view, ZoneDepth.find_in({"finds": view.groups}, id))
		if pass_problem != "":
			return pass_problem
	for id: String in ["file_0", "chicks_0", "night_rabbits_0"]:
		var wait_problem := _long_wait(farm, view, ZoneDepth.find_in({"finds": view.groups}, id))
		if wait_problem == "":
			wait_problem = _circled(farm, view, ZoneDepth.find_in({"finds": view.groups}, id))
		if wait_problem != "":
			return "%s: %s" % [id, wait_problem]
	var change := await _day_change(world, view)
	if change != "":
		return change
	# Guests follow the date without the host's day_started signal.
	GameClock.elapsed_days += 1
	await world._stand(Vector2.ZERO)
	if view.day != 5:
		return "Guest view kept yesterday's places."
	return _art(view, models)


func _drive(farm: Node, view: MeetingsView, m: Dictionary) -> String:
	var car: RoverController = farm._rover
	var home: Vector2 = m.at
	car.global_transform = Transform3D(Basis.IDENTITY, ForageView._ground(home + Vector2.DOWN * 3) + Vector3.UP * 0.4)
	car.global_position.z += 12
	view._process(0.016)
	car.global_position.z -= 12
	for step: int in 61:
		view._process(0.016)
		if not m.node.visible or m.poses.size() != Meetings.KINDS[m.kind].count or farm.verb_target().has("meeting"):
			return "No lookout or a meeting prompt in the seat."
		for pose: Transform3D in m.poses:
			var delta := pose.origin - car.global_position
			if absf(delta.x) < 1.5 and absf(delta.z) < 1.9:
				return "The rover overlapped %s." % m.kind
		if absf(car.global_position.z - (home.y + 3 - step * 0.1)) > 0.01:
			return "The rover slowed down near %s at step %d." % [m.kind, step]
		car.global_position.y = car.ground.highest_under(car.global_transform, car.half_length_m, car.half_track_m) + 0.12
		car.move_and_collide(Vector3.FORWARD * 0.1)
	return ""


## Where the goat stands, away from every other thing that wants E.
func _prompt_beside_rover_and_ping(world: World, farm: Node, view: MeetingsView, lookout: Dictionary) -> String:
	var spot: Vector2 = ZoneDepth.find_in({"finds": view.groups}, "file_0").at
	lookout.at = spot
	view._last = Vector2.INF
	await world._park(farm, spot + Vector2(4, 0))
	await world._stand(spot + Vector2(0, 1.5))
	# The walker follows its place on the physics step, which a fast machine can run less often than a frame.
	for i: int in 2:
		await view.get_tree().physics_frame
	if not farm._walkers.rover_in_reach() or not farm.verb_target().has("meeting"):
		return "A parked rover took E from the goat: %s" % farm.verb_target()
	if not farm.walker_caption().ends_with(FarmWalkers.GET_IN_CAPTION):
		return "Getting in lost its hint beside the animals: %s" % farm.walker_caption()
	var quest: Variant = GameState.quest_state.get(PingCase.QUEST_ID)
	var held_rings: Variant = GameState.second_state.get(PingCase.KEY)
	GameState.quest_state[PingCase.QUEST_ID] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	var state := PingCase.clean()
	state.mark = [spot.x + 40.0, spot.y]
	GameState.second_state[PingCase.KEY] = state
	var problem := ""
	if not PingCase.looking(GameState) or not farm.verb_target().has("meeting"):
		problem = "The ping quest's map took E from the goat: %s" % farm.verb_target()
	var empty: Vector2 = spot + Vector2(0, -30)
	await world._stand(empty)
	# The walker's body follows in a physics step, which two drawn frames may not include.
	for step: int in 3:
		await world._tree().physics_frame
	await world._frames()
	if problem == "" and farm.verb_target().get("ping", "") != "map":
		problem = "The ping quest lost its map with no animal near: %s" % farm.verb_target()
	GameState.quest_state.erase(PingCase.QUEST_ID)
	if quest != null:
		GameState.quest_state[PingCase.QUEST_ID] = quest
	GameState.second_state.erase(PingCase.KEY)
	if held_rings != null:
		GameState.second_state[PingCase.KEY] = held_rings
	await world._park(farm, Vector2(0, 8))
	return problem


## One car passes the group a little off the middle and turns on the way, a second sits sideways beside the line, so the nearest car changes. Nobody
## jumps, and nobody stands under a car.
func _offset_pass(farm: Node, view: MeetingsView, m: Dictionary) -> String:
	var home: Vector2 = m.at
	var car: RoverController = farm._rover
	GameState.ensure_player_rover("player_2")
	farm._sync_other_rovers()
	var others: Array[RoverController] = farm.other_rover_nodes()
	if others.is_empty():
		return "No second car."
	var parked: RoverController = others.front()
	CoopWalkers.out["player_1"] = [home.x, 0.0, home.y + 30, 0.0, 0.0]
	view._last = Vector2.INF
	parked.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), ForageView._ground(home + Vector2(-5.5, 0)) + Vector3.UP * 0.4)
	var before: Array[Vector2] = []
	for step: int in 261:
		var along := home.y + 13.0 - step * 0.1
		var turn := Basis(Vector3.UP, deg_to_rad(clampf(step - 100, 0, 70) * 0.4))
		car.global_transform = Transform3D(turn, ForageView._ground(Vector2(home.x - 2.5, along)) + Vector3.UP * 0.4)
		view._process(0.016)
		if not m.node.visible or m.poses.size() != Meetings.KINDS[m.kind].count:
			return "%s went missing in the pass at step %d." % [m.kind, step]
		for i: int in m.poses.size():
			var at := Vector2(m.poses[i].origin.x, m.poses[i].origin.z)
			if step > 0 and at.distance_to(before[i]) > 0.5:
				return "%s %d jumped %.2f m in one frame at step %d." % [m.kind, i, at.distance_to(before[i]), step]
			if i < before.size():
				before[i] = at
			else:
				before.append(at)
			for vehicle: RoverController in [car, parked]:
				var local: Vector3 = vehicle.global_basis.inverse() * (m.poses[i].origin - vehicle.global_position)
				if absf(local.x) < 1.5 and absf(local.z) < 1.9:
					return "A car drove over %s %d at step %d." % [m.kind, i, step]
	farm._other_rovers.erase(others.front().rover_id)
	parked.queue_free()
	return ""


## A car beside a walking group for a whole loop of the clock, then turning right round, then a player waiting there, then nobody.
func _long_wait(farm: Node, view: MeetingsView, m: Dictionary) -> String:
	var home: Vector2 = m.at
	var car: RoverController = farm._rover
	var began := GameClock.elapsed_days
	var out: Array = CoopWalkers.out["player_1"]
	var far := home + Vector2(0, 40)
	var near := home + Vector2(0, 5)
	var cars: Array[RoverController] = [car]
	m.shown = 1.0
	m.prev = -1.0
	m.paused = 0.0
	var before: Array[Vector2] = []
	var problem := ""
	var highest := 0.0
	# Steps of 0.05 game minutes: alone, car parked, car turning, player waiting, alone again.
	for step: int in 4000:
		GameClock.elapsed_days += 0.05 / 1440.0
		var foot := near if step >= 1500 and step < 2000 else far
		CoopWalkers.out["player_1"] = [foot.x, 0.0, foot.y, 0.0, 0.0]
		var here := step >= 100 and step < 1400
		var gap := minf(minf(step - 100, 1400 - step) * 0.1, 6.0) if here else 0.0
		var turn := clampf(step - 700, 0, 600) * TAU * 1.5 / 600
		car.global_transform = Transform3D(Basis(Vector3.UP, turn), ForageView._ground(home + Vector2(12.3 - gap, 0)) + Vector3.UP * 0.4)
		view._pose(m, foot, cars, 0.016)
		for i: int in m.poses.size():
			var at := Vector2(m.poses[i].origin.x, m.poses[i].origin.z)
			if i < before.size() and at.distance_to(before[i]) > 0.5:
				problem = "%d jumped %.2f m in one frame at step %d." % [i, at.distance_to(before[i]), step]
			if i < before.size():
				before[i] = at
			else:
				before.append(at)
			if step > 1600 and step < 2000:
				highest = maxf(highest, m.poses[i].origin.y - ForageView._ground(at).y)
		if problem != "":
			break
	if problem == "" and highest > 0.02:
		problem = "They hang %.2f m up while someone waits." % highest
	if problem == "" and m.paused != 0.0:
		problem = "Still %.1f minutes behind the clock after everyone left." % m.paused
	GameClock.elapsed_days = began
	CoopWalkers.out["player_1"] = out
	m.prev = -1.0
	m.paused = 0.0
	return problem


## A car parks close, drives two and a half laps round the group and leaves. Nobody floats beside it or whirls after it.
func _circled(farm: Node, view: MeetingsView, m: Dictionary) -> String:
	var home: Vector2 = m.at
	var began := GameClock.elapsed_days
	var out: Array = CoopWalkers.out["player_1"]
	var far := home + Vector2(0, 40)
	CoopWalkers.out["player_1"] = [far.x, 0.0, far.y, 0.0, 0.0]
	var cars: Array[RoverController] = [farm._rover]
	m.shown = 1.0
	m.prev = -1.0
	m.paused = 0.0
	var before: Array[Vector2] = []
	var problem := ""
	var swept := 0.0
	# Draw three times between physics ticks.
	m.sway = 0.0
	for frame: int in 60:
		if frame % 3 == 0:
			farm._rover.global_position = ForageView._ground(home + Vector2(7.8 - frame * 0.025, 0))
		view._pose(m, far, cars, 1.0 / 180)
	if m.sway < 0.99:
		problem = "The hop vanished between physics ticks."
	for frame: int in 60:
		view._pose(m, far, cars, 1.0 / 180)
	if m.sway > 0.01:
		problem = "Still hopping beside a parked car."
	for step: int in 3000:
		GameClock.elapsed_days += 0.05 / 1440.0
		# In to 5.7 m, parked, round at 6 m/s, then slowly off.
		var gap := maxf(5.7, 12.0 - step * 0.1) + maxf(0, step - 1700) * 0.005
		var lap := clampf(step - 400, 0, 933) / 933.0 * TAU * 2.5
		var place := home + Vector2.from_angle(lap) * gap
		farm._rover.global_transform = Transform3D(Basis(Vector3.UP, -lap), ForageView._ground(place) + Vector3.UP * 0.4)
		view._pose(m, far, cars, 0.016)
		for i: int in m.poses.size():
			var at := Vector2(m.poses[i].origin.x, m.poses[i].origin.z)
			if i < before.size():
				var moved := at.distance_to(before[i])
				if moved > 0.3:
					problem = "%d moved %.2f m in one frame at step %d of the car's loop." % [i, moved, step]
				if i == 0 and step >= 1700 and step < 2200:
					swept += moved
				before[i] = at
			else:
				before.append(at)
			var high: float = m.poses[i].origin.y - ForageView._ground(at).y
			var parked := step > 200 and step < 400 or step > 1500 and step < 1700
			if parked and not m.has("stone") and high > 0.02:
				problem = "%d hangs %.2f m up beside a parked car." % [i, high]
		if problem != "":
			break
	# Three quarters of a lap at 3 m is 14 m. The car went round two and a half times.
	if problem == "" and swept > 15:
		problem = "Swept %.1f m round its home as the car left." % swept
	if problem == "" and Meetings.KINDS[m.kind].radius > 0:
		# A guest's clock may step back a little while the group is still catching up.
		m.paused = 5.0
		GameClock.elapsed_days -= 0.02 / 1440.0
		view._pose(m, far, cars, 0.016)
		if m.paused < 4.9:
			problem = "A clock stepping back dropped the catch-up to %.1f." % m.paused
	GameClock.elapsed_days = began
	CoopWalkers.out["player_1"] = out
	m.prev = -1.0
	m.paused = 0.0
	return problem


## Groups on screen when the day changes shrink away and the new ones grow in; the rest need no show.
func _day_change(world: World, view: MeetingsView) -> String:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	var old := ZoneDepth.find_in({"finds": view.groups}, "chicks_0")
	await world._stand(old.at + Vector2.RIGHT * 5)
	old.shown = 1.0
	old.wait = 0.0
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 6.01)
	view._process(0.016)
	if view.day != 4 or not old.node.visible or old.shown < 1:
		return "Yesterday's group blinked out at 06:00."
	for i: int in 6:
		view._process(21.0)
		if view.day == 5:
			break
	if view.day != 5:
		return "The new day never came."
	var fresh := ZoneDepth.find_in({"finds": view.groups}, "chicks_0")
	await world._stand(fresh.at + Vector2.RIGHT * 5)
	view._layout()
	fresh = ZoneDepth.find_in({"finds": view.groups}, "chicks_0")
	var camera := view.get_viewport().get_camera_3d()
	var grew := false
	for m: Dictionary in view.groups:
		var wanted: bool = Meetings.KINDS[m.kind].night == GameState.forage_night()
		var seen := view._in_view(camera, m)
		if wanted and m.shown != (0.0 if seen else 1.0):
			return "%s should start %s but began at %s." % [m.id, "at zero" if seen else "full", m.shown]
		grew = grew or (seen and wanted)
	if not grew:
		return "No new group on screen to grow in."
	view._process(0.1)
	view._process(0.1)
	if fresh.shown <= 0 or fresh.shown >= 1:
		return "The new group did not grow in: %s." % fresh.shown
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12)
	for i: int in 6:
		view._process(21.0)
		if view.day == 4:
			break
	await world._stand(Vector2.ZERO)
	return "" if view.day == 4 else "Could not return to day four."


func test_full_store_refuses_the_gift_and_changes_nothing() -> String:
	return _with_farm(func(farm: State, today: Array[Dictionary]) -> String:
		var m: Dictionary = today.filter(func(entry: Dictionary) -> bool: return entry.gift != "").front()
		if Meetings.KINDS[m.kind].night:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(1, 22.0)
		var item := "stone" if m.gift == "stone" else FabRules.COLLECTIBLE_INPUT + "seed_stock"
		if m.gift == "stone":
			farm.stone = StonePieces.MAX_STONE
		else:
			farm.walk_collectibles["seed_stock"] = WalkAreaState.COUNT_MAX
		var calls: Array[bool] = []
		farm.meetings_changed.connect(func() -> void: calls.append(true))
		_stand(farm, m.at)
		var full := TradeRules.room_problem(farm, item, 1)
		var stock := TradeRules.stock(farm, item)
		if full == "" or farm.meet_animal(m.id, 1) != full:
			return "A full store did not refuse the gift."
		if not farm.animals_met.is_empty() or farm.skill_xp("taming", HOST) != 0 or TradeRules.stock(farm, item) != stock or not calls.is_empty():
			return "The refusal changed the record, XP or gift."
		return "")
