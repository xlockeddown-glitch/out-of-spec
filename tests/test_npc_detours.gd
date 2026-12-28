extends "res://tests/coop_net.gd"
## Slice 383: figures walk round what players built (NpcDetours).

const DT: float = 0.2


func _make_state(seed: int = 0) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed)
	return gs


func _fence(gs: GameStateScript, cell: Vector2i) -> void:
	gs.structures[cell] = { "kind": "fence", "rot": 0, "day_built": 1, "wear": 0, "upgraded": false, "repaired_day": -1 }
	gs.structures_changed.emit()


func _wall(gs: GameStateScript, cell: Vector2i) -> void:
	gs.stone_pieces[cell] = StonePieces.WALL
	gs.stone_changed.emit()


func _built_rects(gs: GameStateScript) -> Array[Rect2]:
	return NpcDetours.built_rects(gs.structures, gs.stone_pieces)


func _inside_built(gs: GameStateScript, at: Vector2) -> bool:
	for rect: Rect2 in _built_rects(gs):
		if rect.grow(0.01).has_point(at):
			return true
	return false


## A farm leg index of `id` whose middle is on open ground, or -1.
func _leg_at(id: String, want: int) -> int:
	var points: Array[Dictionary] = NpcRounds.route_points(id)
	var seen: int = -1
	for i: int in points.size():
		var j: int = (i + 1) % points.size()
		if points[i]["zone"] == "farm" and points[j]["zone"] == "farm":
			seen += 1
			if seen == want:
				return i
	return -1


func _leg_mid(id: String, leg: int) -> Vector2:
	var points: Array[Dictionary] = NpcRounds.route_points(id)
	return (points[leg]["at"] as Vector2).lerp(points[(leg + 1) % points.size()]["at"], 0.5)


## Walks Dr. Lin from her morning stop to her midday one; "" once she stands there.
func _walk_to_midday(gs: GameStateScript) -> String:
	var detour: Dictionary = gs.npc_detour("lin")
	var state: Dictionary = NpcRounds.step({}, "lin", NpcRounds.stops("lin")[0]["hour"], 1, 0.0, [], [], detour)
	var target: float = NpcRounds.target_distance("lin", 10.5)
	if state["s"] == target:
		return "Setup: the walk must start away from the midday stop."
	for step: int in 3000:
		state = NpcRounds.step(state, "lin", 10.5, 1, DT, [], [], detour)
		var pose: Dictionary = NpcRounds.pose(state, "lin", 10.5, detour)
		if pose["zone"] == "farm" and _inside_built(gs, pose["at"]):
			return "Dr. Lin is inside a building at %s." % pose["at"]
		if state["s"] == target:
			return ""
	return "Dr. Lin never got to her stop, left at %s." % state


## Walks a whole clock day at 0.2 s steps; "" or the first problem.
func _walk_day(gs: GameStateScript, id: String) -> String:
	var detour: Dictionary = gs.npc_detour(id)
	var state: Dictionary = {}
	var day: int = 1
	var reached: Dictionary = {}
	var last: Dictionary = {}
	for step: int in int(24.0 * 30.0 / DT):
		var hour: float = fposmod(6.0 + float(step) * DT / 30.0, 24.0)
		if hour < 6.0 and step > 0:
			day = 2
		state = NpcRounds.step(state, id, hour, day, DT, [], [], detour)
		var pose: Dictionary = NpcRounds.pose(state, id, hour, detour)
		if pose.get("zone") == "farm" and _inside_built(gs, pose["at"]):
			return "%s is inside a built cell at %s (hour %.2f)." % [id, pose["at"], hour]
		# With nothing to step aside for it walks: never further than its pace.
		if last.get("zone") == "farm" and pose["zone"] == "farm" and (last["at"] as Vector2).distance_to(pose["at"]) > NpcRounds.walk_speed() * DT + 0.02:
			return "%s jumped from %s to %s (hour %.2f)." % [id, last["at"], pose["at"], hour]
		last = pose
		if is_equal_approx(float(state["s"]), NpcRounds.target_distance(id, hour)):
			reached[NpcRounds.target_distance(id, hour)] = true
	for stop: Dictionary in NpcRounds.stops(id):
		if not reached.has(stop["s"]):
			return "%s never reached the %.2f h stop." % [id, stop["hour"]]
	return ""


func test_no_builds_is_exactly_as_authored() -> String:
	var gs: GameStateScript = _make_state()
	var problem: String = ""
	for id: String in NpcRounds.ids():
		if not gs.npc_detour(id).is_empty():
			problem = "With no builds %s needs no detour." % id
		for s: float in [0.0, 3.7, 20.0, 55.5]:
			if NpcRounds.point_at(id, s, gs.npc_detour(id)) != NpcRounds.point_at(id, s):
				problem = "With no builds %s at %s must be as authored." % [id, s]
	gs.free()
	return problem


func test_a_structure_and_a_wall_on_a_leg_are_walked_round() -> String:
	var problem: String = ""
	for id: String in ["lin", "bram"]:
		var gs: GameStateScript = _make_state()
		var leg: int = _leg_at(id, 1)
		var other: int = _leg_at(id, 3)
		_fence(gs, Terrain.cell_at(_leg_mid(id, leg)))
		if other >= 0:
			_wall(gs, Terrain.cell_at(_leg_mid(id, other)))
		if gs.npc_detour(id).is_empty():
			problem = "A build on %s's leg must make a detour." % id
		else:
			problem = _walk_day(gs, id)
		gs.free()
		if problem != "":
			break
	return problem


func test_a_building_right_on_a_stop_moves_the_stop() -> String:
	var gs: GameStateScript = _make_state()
	var stop: Dictionary = NpcRounds.stops("lin")[1]  # the midday farm stop
	_fence(gs, Terrain.cell_at(stop["at"]))
	var problem: String = "" if not gs.npc_detour("lin").is_empty() else "A building on her stop must make a detour."
	if problem == "":
		problem = _walk_to_midday(gs)
	gs.free()
	return problem


func test_a_stop_walled_in_on_all_sides_still_gets_reached() -> String:
	var gs: GameStateScript = _make_state()
	var stop: Dictionary = NpcRounds.stops("lin")[1]
	var middle: Vector2i = Terrain.cell_at(stop["at"])
	for x: int in range(-2, 3):
		for z: int in range(-2, 3):
			if maxi(absi(x), absi(z)) == 2:
				_wall(gs, middle + Vector2i(x, z))
	var problem: String = _walk_to_midday(gs)
	var beside: Vector2 = NpcRounds.point_at("lin", stop["s"], gs.npc_detour("lin"))["at"]
	if problem == "" and maxf(absf(beside.x - stop["at"].x), absf(beside.y - stop["at"].y)) < 4.0:
		problem = "She must stand outside the ring, not in it, got %s." % beside
	# The ring is shut, so looking further out cannot help: the first look is enough.
	var points: Array[Dictionary] = NpcRounds.route_points("lin")
	var ours: Array[Rect2] = NpcDetours._grown(_built_rects(gs))
	var solids: Array[Rect2] = ours + NpcDetours._grown(Structures.fixed_solids(0))
	for run: Array[int] in NpcDetours._runs(points):
		if problem == "" and not NpcDetours._try_run(points, run, ours, solids, NpcDetours.MARGIN_M)["whole"]:
			problem = "A stop that is shut in must not send the search further out."
	gs.free()
	return problem


func test_a_wall_in_front_of_a_walking_figure_does_not_move_it() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 9.0)
	var gs: GameStateScript = _make_state()
	gs.tick_npc_rounds(0.1)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.2)
	for i: int in 20:
		gs.tick_npc_rounds(0.1)
	var before: Vector2 = gs.npc_pose("bram")["at"]
	# Build on the leg Bram is walking, just ahead of him.
	var s: float = gs.npc_rounds["bram"]["s"]
	var ahead: Vector2 = NpcRounds.point_at("bram", s + 4.0)["at"]
	_fence(gs, Terrain.cell_at(ahead))
	var after: Vector2 = gs.npc_pose("bram")["at"]
	var problem: String = ""
	if before.distance_to(after) > 0.6:
		problem = "Building ahead must not jump Bram: %s to %s." % [before, after]
	for i: int in 600:
		gs.tick_npc_rounds(DT)
		var pose: Dictionary = gs.npc_pose("bram")
		if _inside_built(gs, pose["at"]):
			problem = "Bram walked into the new building at %s." % pose["at"]
			break
	gs.free()
	GameClock.elapsed_days = elapsed
	return problem


func test_a_rover_beside_a_wall_never_steps_the_figure_into_it() -> String:
	var gs: GameStateScript = _make_state()
	var leg: int = _leg_at("bram", 1)
	var mid: Vector2 = _leg_mid("bram", leg)
	var points: Array[Dictionary] = NpcRounds.route_points("bram")
	var dir: Vector2 = ((points[(leg + 1) % points.size()]["at"] as Vector2) - (points[leg]["at"] as Vector2)).normalized()
	var normal: Vector2 = Vector2(-dir.y, dir.x)
	# A wall where the step aside for a rover on the path would put him.
	_wall(gs, Terrain.cell_at(mid + normal * 2.9))
	var detour: Dictionary = gs.npc_detour("bram")
	var from: Dictionary = NpcRounds.step({}, "bram", 6.0, 1, 0.0, [], [], detour)
	var state: Dictionary = from
	var target: float = NpcRounds.target_distance("bram", 8.5)
	var problem: String = ""
	for step: int in 3000:
		state = NpcRounds.step(state, "bram", 8.5, 1, DT, [mid], [], detour)
		var pose: Dictionary = NpcRounds.pose(state, "bram", 8.5, detour)
		if _inside_built(gs, pose["at"]):
			problem = "The side step put Bram in the wall at %s." % pose["at"]
			break
		if state["s"] == target:
			break
	if problem == "" and state.get("s") != target:
		problem = "After waiting, Bram must get past the rover by the wall."
	gs.free()
	return problem


func test_removing_the_building_restores_the_authored_path() -> String:
	var gs: GameStateScript = _make_state()
	_fence(gs, Terrain.cell_at(_leg_mid("lin", _leg_at("lin", 1))))
	var problem: String = "" if not gs.npc_detour("lin").is_empty() else "Setup: the detour is missing."
	gs.structures.clear()
	gs.structures_changed.emit()
	if problem == "" and not gs.npc_detour("lin").is_empty():
		problem = "With the building gone the authored path is back."
	gs.free()
	return problem


func test_a_guest_shows_the_host_s_place_on_a_detour() -> String:
	var host: GameStateScript = _make_state()
	var guest: GameStateScript = _make_state()
	_fence(host, Terrain.cell_at(_leg_mid("bram", _leg_at("bram", 1))))
	guest.structures = host.structures.duplicate(true)
	guest.stone_pieces = host.stone_pieces.duplicate(true)
	guest.structures_changed.emit()
	var elapsed: float = GameClock.elapsed_days
	var was_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 9.0)
	FarmCommands.guest = false
	host.tick_npc_rounds(0.1)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.2)
	var problem: String = ""
	for i: int in 100:
		host.tick_npc_rounds(DT)
		guest.npc_rounds = host.npc_rounds.duplicate(true)
		FarmCommands.guest = true
		var host_pose: Dictionary = host.npc_pose("bram")
		var guest_pose: Dictionary = guest.npc_pose("bram")
		FarmCommands.guest = false
		if guest_pose != host_pose:
			problem = "Guest and host show Bram in different places: %s against %s." % [guest_pose, host_pose]
			break
		if _inside_built(host, guest_pose["at"]):
			problem = "The guest's Bram is inside a built cell."
			break
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	host.free()
	guest.free()
	return problem


func test_save_load_and_late_join_keep_the_detour() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.0)
	var gs: GameStateScript = _make_state()
	_fence(gs, Terrain.cell_at(_leg_mid("lin", _leg_at("lin", 1))))
	gs.tick_npc_rounds(0.1)
	var detour: Dictionary = gs.npc_detour("lin")
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var loaded: GameStateScript = _make_state()
	var problem: String = loaded.farm_from_dict(data)
	if problem == "" and var_to_bytes(loaded.npc_detour("lin")) != var_to_bytes(detour):
		problem = "A loaded farm must work out the same detour."
	if problem == "" and loaded.npc_pose("lin") != gs.npc_pose("lin"):
		problem = "A loaded farm must show Dr. Lin where the saved one did."
	loaded.free()
	# A late joiner loads the same snapshot a join sends.
	var joiner: GameStateScript = _make_state()
	if problem == "":
		problem = joiner.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))
	if problem == "" and var_to_bytes(joiner.npc_detour("lin")) != var_to_bytes(detour):
		problem = "A late joiner must work out the host's detour."
	if problem == "" and joiner.npc_pose("lin") != gs.npc_pose("lin"):
		problem = "A late joiner must show Dr. Lin where the host does."
	joiner.free()
	gs.free()
	FarmCommands.guest = false
	GameClock.elapsed_days = elapsed
	return problem


func test_building_on_a_figure_is_refused() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.5)
	var gs: GameStateScript = _make_state()
	gs.stone = 100
	gs.tick_npc_rounds(0.1)
	# Stand Dr. Lin on a farm spot where a fence could otherwise go.
	var cell: Vector2i = Vector2i(1000000, 1000000)
	var length: float = NpcRounds.route_length("lin")
	var s: float = 0.0
	while s < length:
		gs.npc_rounds["lin"] = { "s": s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 }
		var pose: Dictionary = gs.npc_pose("lin")
		if pose.get("zone") == "farm":
			var here: Vector2i = Terrain.cell_at(pose["at"])
			if Structures.problem(here, "fence", 0, gs.structures, gs.stone_pieces, [], gs.dug, 0, [], 99) == "":
				cell = here
				break
		s += 0.5
	var problem: String = "" if cell.x != 1000000 else "Setup: no buildable farm spot found for Dr. Lin."
	var built: String = gs.place_structure(Vector3i(cell.x, 0, cell.y), "fence", 0) if problem == "" else ""
	if problem == "" and built != "Someone is standing there.":
		problem = "Building on Dr. Lin must be refused as for a player, got '%s'." % built
	if problem == "" and not gs.structures.is_empty():
		problem = "The refused fence must not be built."
	# Her places feed the stone walkers too: a pad there is refused, not built.
	var stone: String = gs.place_stone(Vector3i(cell.x, 0, cell.y), StonePieces.PAD) if problem == "" else ""
	if problem == "" and (stone == "" or not gs.stone_pieces.is_empty()):
		problem = "Stone on Dr. Lin must be refused and not built, got '%s'." % stone
	# With her elsewhere the same fence goes up: it was the figure refusing it.
	gs.npc_rounds["lin"] = { "s": 0.0, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 }
	if problem == "" and gs.place_structure(Vector3i(cell.x, 0, cell.y), "fence", 0) != "":
		problem = "With Dr. Lin elsewhere the fence must build."
	gs.free()
	GameClock.elapsed_days = elapsed
	return problem


## A shut ring round most of a stretch's points: she walks past outside, not in there.
func test_a_ring_round_most_points_is_not_walked_into() -> String:
	var gs: GameStateScript = _make_state()
	var points: Array[Dictionary] = NpcRounds.route_points("lin")
	var low: Vector2i = Terrain.cell_at(points[5]["at"]) - Vector2i(2, 2)
	var high: Vector2i = Terrain.cell_at(points[8]["at"]) + Vector2i(2, 1)
	for x: int in range(low.x, high.x + 1):
		for z: int in range(low.y, high.y + 1):
			if x in [low.x, high.x] or z in [low.y, high.y]:
				gs.stone_pieces[Vector2i(x, z)] = StonePieces.WALL
	gs.stone_changed.emit()
	var ring := Rect2(Vector2(low) * Terrain.CELL_M, Vector2(high - low + Vector2i.ONE) * Terrain.CELL_M)
	var detour: Dictionary = gs.npc_detour("lin")
	var problem: String = ""
	for i: int in range(3, 10):
		var inside: bool = ring.has_point(points[i]["at"])
		if inside != (i in [4, 5, 7, 8]):
			problem = "Setup: point %d should be on the other side of the ring." % i
		var at: Vector2 = NpcRounds.point_at("lin", points[i]["s"], detour)["at"]
		# The last farm point shares its distance with the dome's side of the airlock.
		if problem == "" and i < 9 and (ring.has_point(at) or (not inside and at != points[i]["at"])):
			problem = "Point %d went to %s." % [i, at]
	if problem == "":
		problem = _walk_to_midday(gs)
	gs.free()
	return problem


## As many points in the ring as out of it, and the ones inside first: still outside.
func test_a_ring_round_half_the_points_is_not_walked_into() -> String:
	var points: Array[Dictionary] = []
	for at: Vector2 in [Vector2(20, 20), Vector2(21, 20), Vector2(40, 20), Vector2(40, 30)]:
		points.append({ "zone": "farm", "at": at, "s": 0.0 })
	points.append({ "zone": "dome", "at": Vector2.ZERO, "s": 0.0 })
	var built: Array[Rect2] = [Rect2(15, 15, 11, 1), Rect2(15, 25, 11, 1), Rect2(15, 15, 1, 11), Rect2(25, 15, 1, 11)]
	var none: Array[Rect2] = []
	var legs: Dictionary = NpcDetours.compute(points, built, none)["legs"]
	if legs.has(2):
		return "The points outside must stay where they are."
	for leg: int in [0, 1]:
		for at: Vector2 in legs[leg]:
			if Rect2(15, 15, 11, 11).has_point(at):
				return "Leg %d goes through the ring at %s." % [leg, at]
	return ""


## Stepped aside at a sharp turn when something is built: she stays where she stood.
func test_a_rebuild_at_a_sharp_turn_does_not_swing_the_side_step() -> String:
	var points: Array[Dictionary] = NpcRounds.route_points("lin")
	var hour: float = 14.0
	var built: Array[Rect2] = [Rect2(points[5]["at"] + Vector2(2.0, -1.0), Vector2.ONE)]
	var none: Array[Rect2] = []
	var detour: Dictionary = NpcDetours.compute(points, built, none)
	if detour.is_empty():
		return "Setup: a building this near must matter."
	for side: float in [-2.0, -0.5, 0.5, 2.0]:
		for turn: int in [4, 5, 6, 7, 8]:
			for short: float in [0.01, 0.04, 0.3]:
				var state: Dictionary = { "s": float(points[turn]["s"]) - short, "side": side, "held": 0.0, "yaw": 0.0, "day": 1 }
				var stood: Vector2 = NpcRounds.pose(state, "lin", hour)["at"]
				var moved: Dictionary = NpcRounds.carried(state, "lin", hour, {}, detour)
				var stands: Vector2 = NpcRounds.pose(moved, "lin", hour, detour)["at"]
				if stood.distance_to(stands) > 0.1 and not NpcDetours.hits_any(stood, stood, NpcDetours._grown(built)):
					return "Point %d, side %.1f: moved from %s to %s." % [turn, side, stood, stands]
	return ""


func test_detour_rebuild_keeps_ground_place_and_updates_revision() -> String:
	var elapsed: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.2)
	var gs: GameStateScript = _make_state()
	gs.tick_npc_rounds(0.1)
	var state: Dictionary = gs.npc_rounds.get("bram", {})
	var before: Vector2 = gs.npc_pose("bram")["at"]
	var revision: int = gs.npc_detour_revision()
	var s: float = float(state.get("s", 0.0))
	var ahead: Vector2 = NpcRounds.point_at("bram", s + 4.0)["at"]
	_fence(gs, Terrain.cell_at(ahead))
	var after: Vector2 = gs.npc_pose("bram")["at"]
	var problem: String = ""
	if gs.npc_detour_revision() <= revision:
		problem = "A changed detour must increment its revision."
	elif before.distance_to(after) > 0.6:
		problem = "Bram jumped more than 0.6 m on the new path: %s to %s." % [before, after]
	gs.free()
	GameClock.elapsed_days = elapsed
	return problem


## Walls strewn along the routes (some right over points and stops), rovers parked about:
## every figure still gets to its next stop, never through a building.
func test_walls_strewn_on_the_routes_never_hold_a_figure() -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var ids: Array[String] = NpcRounds.ids()
	for trial: int in 36:
		var id: String = ids[trial % ids.size()]
		var length: float = NpcRounds.route_length(id)
		var gs: GameStateScript = _make_state()
		for i: int in [3, 12, 40, 120][trial % 4]:
			var on: Dictionary = NpcRounds.point_at(id, rng.randf() * length)
			if on["zone"] != "farm":
				continue
			var cell: Vector2i = Terrain.cell_at(on["at"] + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)))
			var way: Vector2i = Vector2i(1, 0) if rng.randf() < 0.5 else Vector2i(0, 1)
			for k: int in rng.randi_range(1, 6):
				gs.stone_pieces[cell + way * k] = StonePieces.WALL
		gs.stone_changed.emit()
		var detour: Dictionary = gs.npc_detour(id)
		var rovers: Array[Vector2] = []
		for i: int in 3:
			var near: Dictionary = NpcRounds.point_at(id, rng.randf() * length, detour)
			if near["zone"] == "farm":
				rovers.append(near["at"] + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0)))
		var stops: Array[Dictionary] = NpcRounds.stops(id)
		var first: int = rng.randi() % stops.size()
		var hour: float = stops[(first + 1) % stops.size()]["hour"]
		var state: Dictionary = NpcRounds.step({}, id, stops[first]["hour"], 1, 0.0, [], [], detour)
		var rects: Array[Rect2] = _built_rects(gs)
		var problem: String = ""
		var waited: float = 0.0
		while state["s"] != NpcRounds.target_distance(id, hour) and waited < 900.0 and problem == "":
			state = NpcRounds.step(state, id, hour, 1, DT, rovers, [], detour)
			waited += DT
			var pose: Dictionary = NpcRounds.pose(state, id, hour, detour)
			for rect: Rect2 in rects:
				if pose["zone"] == "farm" and rect.grow(NpcDetours.BODY_M - 0.01).has_point(pose["at"]):
					problem = "in or against a wall at %s" % pose["at"]
		if waited >= 900.0:
			problem = "stuck at %s" % state
		gs.free()
		if problem != "":
			return "trial %d, %s: %s." % [trial, id, problem]
	return ""


## A wall far longer than the ground first looked at has an end further out: found, not
## given up on (the stops beyond it stay where they are).
func test_a_long_wall_is_walked_round_at_its_end() -> String:
	var gs: GameStateScript = _make_state()
	var leg: int = _leg_at("bram", 3)
	var points: Array[Dictionary] = NpcRounds.route_points("bram")
	var from: Vector2 = points[leg]["at"]
	var to: Vector2 = points[(leg + 1) % points.size()]["at"]
	var across: Vector2i = Vector2i(1, 0) if absf(to.y - from.y) > absf(to.x - from.x) else Vector2i(0, 1)
	var middle: Vector2i = Terrain.cell_at(_leg_mid("bram", leg))
	for k: int in range(-16, 17):
		gs.stone_pieces[middle + across * k] = StonePieces.WALL
	gs.stone_changed.emit()
	var detour: Dictionary = gs.npc_detour("bram")
	var out: String = "" if (detour.get("legs", {}) as Dictionary).has(leg) else "The leg was not changed."
	for stop: Dictionary in NpcRounds.stops("bram"):
		if stop["zone"] == "farm" and out == "" and not _inside_built(gs, stop["at"]):
			var at: Vector2 = NpcRounds.point_at("bram", stop["s"], detour)["at"]
			# Bram's evening stop goes with the horseshoe pit, which such a wall can move.
			var evening: bool = stop["point"] == GameState.Shoes.BRAM_STAND and gs.pit_site().is_finite()
			if at.distance_to(gs.pit_site() + GameState.Shoes.BRAM if evening else stop["at"]) > 0.01:
				out = "The stop at %s moved to %s." % [stop["at"], at]
	# Each stop from the one before, the hour held: the way round may outlast a stop's hours.
	var stops: Array[Dictionary] = NpcRounds.stops("bram")
	for i: int in stops.size():
		var hour: float = stops[(i + 1) % stops.size()]["hour"]
		var state: Dictionary = NpcRounds.step({}, "bram", stops[i]["hour"], 1, 0.0, [], [], detour)
		var waited: float = 0.0
		while out == "" and state["s"] != NpcRounds.target_distance("bram", hour):
			state = NpcRounds.step(state, "bram", hour, 1, DT, [], [], detour)
			waited += DT
			if _inside_built(gs, NpcRounds.pose(state, "bram", hour, detour)["at"]):
				out = "Inside the wall on the way to the %.2f h stop." % hour
			elif waited > 400.0:
				out = "The %.2f h stop was never reached." % hour
	gs.free()
	return out


## A route with every point built over goes to open ground on whichever side has some.
func test_open_ground_is_found_on_any_side() -> String:
	var box := Rect2(0.0, 0.0, 20.0, 20.0)
	for open: int in 4:
		var solid: Array[Rect2] = [Rect2(-1, -1, 22, 2), Rect2(-1, 19, 22, 3), Rect2(-1, -1, 2, 23), Rect2(19, -1, 3, 23)]
		solid.remove_at(open)
		if NpcDetours._outside(NpcDetours._grid(box, solid)) == Vector2i.MAX:
			return "Open ground on side %d was not found." % open
	return ""


## NpcDetours works on stretches of farm points, so one alone between dome points would be missed.
func test_no_route_has_a_lone_farm_point() -> String:
	for id: String in NpcRounds.ids():
		var points: Array[Dictionary] = NpcRounds.route_points(id)
		for i: int in points.size():
			if points[i]["zone"] == "farm" and points[i - 1]["zone"] != "farm" and points[(i + 1) % points.size()]["zone"] != "farm":
				return "%s has a farm point alone at %s." % [id, points[i]["at"]]
	return ""


## The host moves a state onto a new detour; a guest only shows what the host sends.
func test_a_guest_leaves_the_host_s_states_alone() -> String:
	var elapsed: float = GameClock.elapsed_days
	var was_guest: bool = FarmCommands.guest
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 10.2)
	var problem: String = ""
	for guest: bool in [true, false]:
		FarmCommands.guest = guest
		var gs: GameStateScript = _make_state()
		gs.npc_detour("bram")
		var leg: int = _leg_at("bram", 1)
		var points: Array[Dictionary] = NpcRounds.route_points("bram")
		var s: float = float(points[leg]["s"]) + 0.3 * (points[leg]["at"] as Vector2).distance_to(points[leg + 1]["at"])
		gs.npc_rounds["bram"] = { "s": s, "side": 0.0, "held": 0.0, "yaw": 0.0, "day": 3 }
		var sent: Dictionary = gs.npc_rounds.duplicate(true)
		_fence(gs, Terrain.cell_at(_leg_mid("bram", leg)))
		if gs.npc_detour("bram").is_empty():
			problem = "Setup: the fence makes no detour."
		elif guest and gs.npc_rounds != sent:
			problem = "A guest changed the host's states: %s to %s." % [sent, gs.npc_rounds]
		elif not guest and gs.npc_rounds == sent:
			problem = "The host must carry its states onto the new detour."
		gs.free()
	FarmCommands.guest = was_guest
	GameClock.elapsed_days = elapsed
	return problem
