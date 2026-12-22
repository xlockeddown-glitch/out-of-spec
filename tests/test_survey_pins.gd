extends RefCounted
## Orin's survey on the ground (slice 406): where the crosses and pins stand for forty worlds,
## whether they can be walked to, and what is drawn at each step.

const FillSites := preload("res://tests/helpers/fill_sites.gd")
const StateHelper := preload("res://tests/test_planboard_kestrel_ui.gd")
const WORLDS: int = 40
const POST_CLEAR_M: float = 1.6
const PIN_CLEAR_M: float = 1.0

var _taken: Dictionary[Vector2i, bool] = {}
var _drives: Dictionary[Vector2i, bool] = {}


## Everything that stands or runs on the land in every world, apart from the survey itself.
func _fixed() -> Dictionary[Vector2i, bool]:
	if not _taken.is_empty():
		return _taken
	SurfaceScatter._mark_branches(_taken)
	SurfaceScatter._mark_footprints(_taken, LabQuarterDressing.landmark_footprints())
	for feet: Dictionary in [FrostDressing.landmark_footprints(), LandingDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(SurfaceScatter.SMALL_BASALT_LANE), FarmYard.landmark_footprints(),
			RelayArchLandmarks.landmark_footprints(), ColonyRuin.landmark_footprints(), MaybeShed.landmark_footprints(),
			ClaimPatch.landmark_footprints(), RiverPumpSite.landmark_footprints()]:
		SurfaceScatter._mark_footprints(_taken, feet)
	for box: Vector4 in LandingDressing.parts().values():
		SurfaceScatter._mark_box(_taken, Vector2(box.x, box.y), Vector2(box.z, box.w))
	return _taken


## Why nothing should stand at `at` in this world, or "".
func _problem(at: Vector2, reach: float, world_seed: int) -> String:
	if maxf(absf(at.x), absf(at.y)) > Terrain.HALF_M - 4.0:
		return "off the land"
	var site: String = FillSites.problem(at, reach)
	if site != "":
		return site
	var cells: Dictionary[Vector2i, bool] = {}
	SurfaceScatter._mark_box(cells, at, Vector2.ONE * reach)
	for cell: Vector2i in cells:
		if _fixed().has(cell):
			return "something built"
		if BiomeData.is_road_cell(cell) or BiomeData.is_plaza_cell(cell) or BiomeMarkers.is_blocked_cell(cell):
			return "a road or plaza"
		if WestRiver.is_near(cell):
			return "the river"
		if SurfaceScatter._rough_ground(cell, Terrain.PAD_STEP_M):
			return "rough ground"
		if SurfaceScatter._layout_cells(world_seed).has(cell) or SurfaceScatter._seed_delta(world_seed).has(cell) or SurfaceScatter._frost_cells(world_seed).has(cell):
			return "a rock, plant, vent or ore pocket"
	return ""


func test_crosses_and_pins_stand_on_clear_ground_in_forty_worlds() -> String:
	var problems: PackedStringArray = []
	for world_seed: int in range(1, WORLDS + 1):
		var secret: Dictionary = SurveyCase.draw_secret(world_seed)
		for pin: int in range(1, SurveyCase.CROSSES.size() + 1):
			var cross: String = _problem(SurveyCase.cross_at(pin), POST_CLEAR_M, world_seed)
			if cross != "":
				problems.append("world %d cross %d: %s" % [world_seed, pin, cross])
			# Not the spot itself: a failure must not print where a pin is.
			var stands: String = _problem(SurveyCase.true_pin(secret, pin), PIN_CLEAR_M, world_seed)
			if stands != "":
				problems.append("world %d pin %d: %s" % [world_seed, pin, stands])
	return "" if problems.is_empty() else "%d problems: %s" % [problems.size(), "; ".join(problems.slice(0, 6))]


## Cells a rover could cross from the farm: no steep ground, no deep water. On foot is easier.
func _reached() -> Dictionary[Vector2i, bool]:
	if not _drives.is_empty():
		return _drives
	var edge: int = int(Terrain.HALF_M / Terrain.CELL_M)
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	_drives[Vector2i.ZERO] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if _drives.has(next) or maxi(absi(next.x), absi(next.y)) >= edge or SurfaceScatter._rough_ground(next, Terrain.PAD_STEP_M):
				continue
			_drives[next] = true
			queue.append(next)
	return _drives


func test_every_cross_and_pin_can_be_reached_from_the_farm() -> String:
	for pin: int in range(1, SurveyCase.CROSSES.size() + 1):
		if not _reached().has(Terrain.cell_at(SurveyCase.cross_at(pin))):
			return "Cross %d can't be reached." % pin
	for world_seed: int in range(1, WORLDS + 1):
		var secret: Dictionary = SurveyCase.draw_secret(world_seed)
		for pin: int in range(1, SurveyCase.CROSSES.size() + 1):
			if not _reached().has(Terrain.cell_at(SurveyCase.true_pin(secret, pin))):
				return "World %d: pin %d can't be reached." % [world_seed, pin]
	return ""


func test_scatter_keeps_off_the_crosses() -> String:
	var clear: Dictionary[Vector2i, bool] = SurfaceScatter.keep_clear(SurveyCase.CROSSES.size())
	for pin: int in range(1, SurveyCase.CROSSES.size() + 1):
		if not clear.has(Terrain.cell_at(SurveyCase.cross_at(pin))):
			return "Scatter may cover cross %d." % pin
	return "" if not SurveyPins.landmark_footprints().has("SurveyPin%d" % SurveyCase.ROZ_PIN) else "Pin 3 isn't where the others are."


# --- What is drawn --------------------------------------------------------------

func _row(pin: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = pin
	return SurveyCase.read(pin, SurveyCase.true_pin(SurveyCase.draw_secret(406), pin), rng)


func _names(pins: SurveyPins) -> Array:
	return pins.get_children().map(func(node: Node) -> String: return str(node.name))


func _want(pins: SurveyPins, has: Array, hasnt: Array, when: String) -> String:
	var names: Array = _names(pins)
	for one: String in has:
		if one not in names:
			return "%s: %s should stand there, got %s." % [when, one, names]
	for one: String in hasnt:
		if one in names:
			return "%s: %s should not be there." % [when, one]
	return ""


func test_the_survey_is_drawn_step_by_step() -> String:
	var helper := StateHelper.new()
	return await helper._with_state(func() -> String:
		GameState.world_seed = 406
		GameState.survey_state = SurveyCase.clean()
		GameState.quest_state.erase(SurveyCase.QUEST_ID)
		var pins := SurveyPins.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(pins)
		var why: String = await _steps(pins)
		pins.free()
		return why
	)


func _steps(pins: SurveyPins) -> String:
	if pins.get_child_count() > 0:
		return "Nothing should stand there before Orin asks."
	GameState.quest_state[SurveyCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
	GameState.quests_changed.emit()
	var why: String = _want(pins, ["Cross1", "Post5"], ["Pin1", "Arrow1", "Tripod1", "Mark"], "Asked")
	if why != "":
		return why
	var state: Dictionary = GameState.survey_state
	for pin: int in SurveyCase.FLAGGED:
		(state.sights as Array).append(_row(pin))
	GameState.survey_changed.emit()
	why = _want(pins, ["Pin1", "Arrow4", "Tripod2", "Dirt3"], ["Pin5", "Tripod5", "Arrow5", "Dirt1", "Mark"], "Sighted")
	if why != "":
		return why
	var flag: Node3D = pins.get_node("Pin2")
	if Vector2(flag.position.x, flag.position.z).distance_to(SurveyCase.pin_spot(state.sights[1])) > 0.01:
		return "A pin should stand where it was measured."
	(state.feet as Array).append(SurveyCase.ROZ_PIN)
	(state.left_out as Array).append(SurveyCase.ROZ_PIN)
	var spot: Dictionary = SurveyCase.fit(SurveyCase.RIGHT_KIND, SurveyCase.kept(state))
	state.answer = { "kind": SurveyCase.RIGHT_KIND, "at": spot.at, "radius": spot.radius }
	state.holes = [[10.0, 20.0]]
	GameState.survey_changed.emit()
	why = _want(pins, ["Mark", "Hole0", "Arrow3"], ["Tin"], "Marked")
	if why != "":
		return why
	var grey: MeshInstance3D = pins.get_node("Arrow3")
	if (grey.material_override as StandardMaterial3D).albedo_color != SurveyPins.ARROW_OUT:
		return "A pin left out should have a gray arrow."
	state.found = true
	GameState.survey_changed.emit()
	why = _want(pins, ["Tin", "TinHole"], ["Mark"], "Found")
	if why != "":
		return why
	var before: Node = pins.get_node("Tin")
	GameState.survey_changed.emit()
	return "" if pins.get_node("Tin") == before else "Nothing changed, so nothing should be drawn again."
