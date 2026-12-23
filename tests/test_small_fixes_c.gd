extends RefCounted

const GameStateScript = preload("res://scripts/autoload/GameState.gd")
const PuckerSoundsTest = preload("res://tests/test_pucker_sounds.gd")
const CavePropsTest = preload("res://tests/test_cave_props.gd")

## How far the highest ground under a rover must stand above the middle's to count as a slope.
const SLOPE_M: float = 0.1
const TURN_RAD: float = 0.7


func _state() -> Node:
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	gs.local_player_id = "player_1"
	return gs


## Runs `check` on a farm of its own, with no pads and no walkers, and puts both back.
func _on_bare_ground(check: Callable) -> String:
	var gs: Node = _state()
	var pads: Dictionary[Vector2i, float] = Terrain.level_points
	var walkers: Dictionary = CoopWalkers.out
	var none: Array[Vector2i] = []
	Terrain.use_pads(none, gs.dug)
	CoopWalkers.out = {}
	var problem: String = check.call(gs)
	Terrain.level_points = pads
	CoopWalkers.out = walkers
	gs.free()
	return problem


func _pose(at: Vector2, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TURN_RAD), Vector3(at.x, y, at.y))


## How far the highest ground under a rover at `at` is above the ground at its middle.
func _rise(gs: Node, at: Vector2) -> float:
	return Terrain.highest_under(_pose(at, 0.0), gs.dug) - Terrain.height(at, gs.dug)


## "" when the rover's middle is clearly lower than the ground under it and yet it stands on top.
func _rests(gs: Node, what: String) -> String:
	var pose: Transform3D = gs.rover_transforms[gs.ROVER]
	var centre: float = Terrain.height(Vector2(pose.origin.x, pose.origin.z), gs.dug)
	var high: float = Terrain.highest_under(pose, gs.dug)
	if high - centre < SLOPE_M:
		return "%s: the ground there is no slope (%f against %f)." % [what, high, centre]
	return "" if pose.origin.y >= high - 0.001 else "%s: the rover is %f m into the slope." % [what, high - pose.origin.y]


func test_a_rover_moved_off_the_pump_rests_on_the_slope() -> String:
	return _on_bare_ground(_pump_problem)


## Where the ground it is sent to is level, a hole beside it makes the slope.
func _pump_problem(gs: Node) -> String:
	var area: Rect2 = RiverPumpSite.STATION.merge(RiverPumpSite.PLANT_PAD)
	for z: int in int(area.size.y):
		for x: int in int(area.size.x):
			var at: Vector2 = area.position + Vector2(x + 0.5, z + 0.5)
			if not RiverPumpSite.covers(at, Terrain.ROVER_REACH_M):
				continue
			for side: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				gs.dug.clear()
				if side != Vector2i.ZERO:
					gs.dug[Terrain.cell_at(RiverSave._clear_of_pump(at, gs.dug, gs.stone_pieces)) + side] = 2
				if _rise(gs, RiverSave._clear_of_pump(at, gs.dug, gs.stone_pieces)) < SLOPE_M + 0.05:
					continue
				gs.rover_transforms[gs.ROVER] = _pose(at, Terrain.height(at, gs.dug))
				if RiverSave._move_pump_rovers(gs) != 1:
					return "The rover by the pump was not moved."
				return _rests(gs, "Off the pump")
	return "No spot by the pump sends a rover onto a slope."


func test_a_pad_levelling_the_ground_lifts_a_rover_clear_of_the_slope() -> String:
	return _on_bare_ground(_pad_problem)


func _pad_problem(gs: Node) -> String:
	var none: Array[Vector2i] = []
	for z: int in range(-55, 55):
		for x: int in range(-55, 55):
			# Just past the pad's east edge, so one side of the rover is over it.
			var at: Vector2 = Vector2(x + 1, z) * Terrain.CELL_M + Vector2(0.6, 1.0)
			Terrain.use_pads(none, gs.dug)
			var before: float = Terrain.highest_under(_pose(at, 0.0), gs.dug)
			var pad: Array[Vector2i] = [Vector2i(x, z)]
			Terrain.use_pads(pad, gs.dug)
			var after: float = Terrain.highest_under(_pose(at, 0.0), gs.dug)
			if after - maxf(before, Terrain.height(at, gs.dug)) < SLOPE_M:
				continue
			gs.rover_transforms[gs.ROVER] = _pose(at, before)
			gs._lift_to_ground()
			return _rests(gs, "Beside a new pad")
	return "No pad raises the ground under one side of a rover."


func test_a_rover_moved_out_of_deep_water_rests_on_the_bank() -> String:
	return _on_bare_ground(_river_problem)


func _river_problem(gs: Node) -> String:
	for z: int in range(WestRiver.AREA.position.y, WestRiver.AREA.end.y):
		for x: int in range(WestRiver.AREA.position.x, WestRiver.AREA.end.x):
			var at := Vector2(x + 0.5, z + 0.5)
			var clear: Vector2 = Terrain.clear_of_deep(at)
			if clear == at or WestRiver.shore_m(at) > WestRiver.REACH_M or _rise(gs, clear) < SLOPE_M + 0.05:
				continue
			gs.rover_transforms[gs.ROVER] = _pose(at, Terrain.height(at, gs.dug))
			if RiverSave._move_rovers(gs) != 1:
				return "The rover in the river was not moved."
			return _rests(gs, "Out of the river")
	return "No deep water sends a rover onto a sloping bank."


func test_the_drum_is_heard_as_soon_as_it_stands_there() -> String:
	var lake: PuckerSoundsTest = PuckerSoundsTest.new()
	# The farm opens at the stage that "why" and "drum" share.
	return await lake._on_farm(2, _drum_problem.bind(lake))


func _drum_problem(farm: Node, sounds: PuckerSounds, lake: PuckerSoundsTest) -> String:
	lake._put(farm, PuckerLook.DRUM_AT)
	for row: Array in [["why", false], ["drum", true], ["q3", true], ["why", false]]:
		_mark(row[0])
		lake._step(sounds, 3.0)
		if (&"drum" in lake._playing(sounds)) != row[1]:
			return "At \"%s\" the drum is %s." % [row[0], "silent" if row[1] else "heard"]
	GameState.pucker_state = { "mark": "drum", "day": 0 }
	var saved: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
	_mark("why")
	lake._step(sounds, 3.0)
	var loaded: Dictionary = SaveGame.from_bytes(saved, "Test")
	var problem: String = loaded["problem"] if loaded.has("problem") else SaveGame.restore(loaded["data"])
	if problem != "" or str(GameState.pucker_state.get("mark")) != "drum":
		return "The load did not work: %s" % problem
	lake._put(farm, PuckerLook.DRUM_AT)
	lake._step(sounds, 3.0)
	return "" if &"drum" in lake._playing(sounds) else "A farm loaded at \"drum\" has a silent drum."


func _mark(mark: String) -> void:
	GameState.pucker_state = { "mark": mark, "day": 0 }
	GameState.pucker_changed.emit()


func test_the_dropped_ladder_is_not_called_raised() -> String:
	var cave: CavePropsTest = CavePropsTest.new()
	return await cave._with_look(CuteLook._forced, cave._in_area.bind(VallesCrawl.ID, _ladder_problem))


func _ladder_problem(scene: WalkAreaScene) -> String:
	var before: Array[String] = _words_on(scene.pieces.nodes["ladder"])
	for turn: int in 5:
		scene.state.use_piece("winch")
	var problem: String = scene.state.use_piece("ladder")
	scene.pieces.refresh()
	if problem != "" or not "ladder" in scene.state.solved:
		return "The ladder did not drop: %s" % problem
	var after: Array[String] = _words_on(scene.pieces.nodes["ladder"])
	if before != after or before != (["LADDER"] as Array[String]):
		return "The ladder reads %s, then %s." % [before, after]
	return ""


func _words_on(prop: Node3D) -> Array[String]:
	var words: Array[String] = []
	for sign_: Label3D in prop.find_children("*", "Label3D", true, false):
		words.append(sign_.text)
	return words
