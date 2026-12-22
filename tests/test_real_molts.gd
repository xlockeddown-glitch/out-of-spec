extends RefCounted
## Tarantulas molt as real ones do (Molts), and stay in sight. Ryan, Dec 22: "Let's ensure we follow how
## real life tarantulas scientifically operate". Silk is webbing and has its own clock.

const Paired: GDScript = preload("res://tests/test_pairing.gd")
const Mood: GDScript = preload("res://tests/test_spider_mood.gd")
const Fit: GDScript = preload("res://tests/test_tarantula_fit.gd")
const Robots: GDScript = preload("res://tests/test_robot_collect.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CURLY: String = "curlyhair"
const COBALT: String = "cobalt_sentinel"
const RUNNER: String = "banded_regolith_runner"
const WEAVER: String = "crystal_weaver"
## Seconds of a day, and a bit more than the arithmetic may be off.
const A_SECOND: float = 1.0 / 86400.0


## A farm on day 21 with eight tarantulas and a true climate (test_pairing.gd).
func _with_farm(body: Callable) -> String:
	return Paired.new()._with_farm(func(farm: GameStateScript) -> String:
		_true_climate(farm)
		return body.call(farm))


func _true_climate(farm: GameStateScript) -> void:
	for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
		farm.get_sensor(id).error = 0.0
		farm.get_sensor(id).max_error = 0.0


## `days` go by in `steps`, with the clock running: the molts, the pairing tank and the webbing.
func _run(farm: GameStateScript, days: float, steps: int) -> void:
	for i: int in steps:
		GameClock.elapsed_days += days / steps
		farm._on_time_advanced(days / steps)
		farm._tick_molt(days / steps)


func _put(farm: Node, id: String, ago: float) -> void:
	farm.last_molts[id] = GameClock.elapsed_days - ago


func _ready_spool(farm: Node, id: String) -> void:
	if id == CURLY:
		farm.molt_progress = 1.0
		farm.molt_stage = GameState.MoltStage.MOLTED
	else:
		farm.enclosures[id].merge({ "molt_progress": 1.0, "molt_stage": int(GameState.MoltStage.MOLTED) }, true)


# --- The rule --------------------------------------------------------------------

func test_each_species_has_its_own_days() -> String:
	for row: Dictionary in DataManager.get_records(GameState.SPECIES_TABLE):
		if row["molt_days"] == null:
			return "%s has no days of her own." % row["id"]
		var days: float = Molts.length(row["id"])
		if days != float(row["molt_days"]) or days < 8.0 or days > 14.0:
			return "%s molts every %s d." % [row["id"], days]
	return "" if Molts.length("nobody") == Molts.UNSET_DAYS else "One with no days set molts every %s d." % Molts.UNSET_DAYS


func test_the_stages_at_their_edges() -> String:
	for row: Array in [[0.0, Molts.Stage.SOFT], [1.0 - A_SECOND, Molts.Stage.SOFT], [1.0, Molts.Stage.BRIGHT], [8.0 - A_SECOND, Molts.Stage.BRIGHT],
			[8.0, Molts.Stage.PRE_MOLT], [10.0 - 2.0 / 24.0 - A_SECOND, Molts.Stage.PRE_MOLT], [10.0 - 2.0 / 24.0, Molts.Stage.MOLTING], [10.0 - A_SECOND, Molts.Stage.MOLTING]]:
		if Molts.stage_at(row[0], 10.0) != row[1]:
			return "%.5f d into ten: expected %s, got %s." % [row[0], Molts.Stage.keys()[row[1]], Molts.Stage.keys()[Molts.stage_at(row[0], 10.0)]]
	return ""


## The dinner lane asks may_eat: the names it relies on.
func test_what_each_stage_allows() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: String in [CURLY, COBALT]:
			_ready_spool(farm, id)
			# Days since her molt, may she eat, may her silk be taken.
			for row: Array in [[3.0, true, true], [Molts.length(id) - 1.0, false, true], [Molts.length(id) - 0.05, false, false], [0.5, false, false], [1.0, true, true]]:
				_put(farm, id, row[0])
				var open: bool = farm.is_spool_ready() if id == CURLY else farm.is_enclosure_spool_ready(id)
				if Molts.may_eat(farm, id) != row[1] or Molts.leave_her_be(farm, id) == row[2] or open != row[2]:
					return "%s, %.2f d after a molt: eats %s, spool %s." % [id, row[0], Molts.may_eat(farm, id), open]
				if not row[2]:
					var before: int = farm.optical_silk_spools
					if farm.collect_spool() if id == CURLY else farm.collect_enclosure_spool(id):
						return "%s gave silk while she should be left alone." % id
					var line: String = farm.molt_text() if id == CURLY else farm.enclosure_text(id)
					if farm.optical_silk_spools != before or not line.contains("leave her be"):
						return "The tank should say to leave her be: '%s'." % line
			if not (farm.collect_spool() if id == CURLY else farm.collect_enclosure_spool(id)):
				return "%s's spool waited for her, and can be taken now." % id
		return "")


# --- The clock -------------------------------------------------------------------

## Short steps, one night at a time or one long jump: she molts at the same moment.
func test_steps_sleep_and_jumps_agree() -> String:
	var seen: Array[Dictionary] = []
	for steps: int in [400, 13, 1]:
		var problem: String = _with_farm(func(farm: GameStateScript) -> String:
			Molts.settle(farm)
			for i: int in steps:
				GameClock.elapsed_days += 26.0 / steps
				Molts.tick(farm, 26.0 / steps)
			seen.append(farm.last_molts.duplicate())
			return "" if farm.last_molts.size() == 8 else "Eight spiders, %d molts." % farm.last_molts.size())
		if problem != "":
			return problem
	for id: String in seen[0]:
		if not is_equal_approx(seen[0][id], seen[1][id]) or not is_equal_approx(seen[0][id], seen[2][id]):
			return "%s last molted at %s, %s or %s." % [id, seen[0][id], seen[1][id], seen[2][id]]
	return ""


func test_they_do_not_lie_down_together() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		for id: StringName in GameState.CATCHABLE:
			farm.catch_species(String(id))
		for world: int in [1, 357, 626262, 9041]:
			farm.world_seed = world
			farm.last_molts.clear()
			Molts.settle(farm)
			var from: float = GameClock.elapsed_days
			for id: String in farm.last_molts:
				if Molts.stage(farm, id) != Molts.Stage.BRIGHT or Molts.skin_shows(farm, id):
					return "World %d: %s starts in the middle of a molt." % [world, id]
			for hour: int in 24 * 14:
				GameClock.elapsed_days = from + hour / 24.0
				var down: Array = farm.last_molts.keys().filter(func(id: String) -> bool: return Molts.stage(farm, id) == Molts.Stage.MOLTING)
				if down.size() > 3:
					return "World %d, hour %d: %s are all on their backs." % [world, hour, down]
			GameClock.elapsed_days = from
		return "")


## Nothing about the silk's pace moves, but for the hours in which nobody may take it.
func test_thirty_days_give_as_much_silk_but_for_the_hours_she_is_left_alone() -> String:
	var counts: Array[int] = []
	var closed: Array[int] = [0]
	for molts: bool in [false, true]:
		var problem: String = _with_farm(func(farm: GameStateScript) -> String:
			var got: int = 0
			var step: float = 10.0 / 1440.0
			for i: int in 30 * 144:
				GameClock.elapsed_days += step
				if molts:
					Molts.tick(farm, step)
				else:
					_put(farm, COBALT, 3.0)
				farm._tick_enclosures(step)
				if Molts.leave_her_be(farm, COBALT):
					closed[0] += 1
				if farm.collect_enclosure_spool(COBALT):
					got += 1
			counts.append(got)
			return "")
		if problem != "":
			return problem
	var lost: int = counts[0] - counts[1]
	# At 8 d apart there are three whole molts in the thirty days, and part of a fourth. Four steps of ten
	# minutes are one spool, and each molt can cut one short.
	if closed[0] < 3 * 150 or closed[0] > 4 * 160 or lost <= 0 or lost > ceili(closed[0] / 4.0) + 4:
		return "%d spools without molts and %d with; closed for %d steps." % [counts[0], counts[1], closed[0]]
	return ""


## Webbing goes on while she is left alone, so her next spool is waiting.
func test_webbing_counts_on_through_a_molt() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_put(farm, CURLY, Molts.length(CURLY) - 0.05)
		_put(farm, COBALT, 0.1)
		farm._tick_molt(farm.molt_days() * 0.5)
		return "" if is_equal_approx(farm.molt_progress, 0.5) and is_equal_approx(farm.enclosures[COBALT]["molt_progress"], 0.5) \
			else "Webbing stopped: %s, %s." % [farm.molt_progress, farm.enclosures[COBALT]])


func test_a_robot_leaves_a_molting_one_alone() -> String:
	return Robots.new()._run(func(gs: GameStateScript) -> String:
		gs.catch_species(COBALT)
		_ready_spool(gs, CURLY)
		_ready_spool(gs, COBALT)
		_put(gs, CURLY, Molts.length(CURLY) - 0.05)
		_put(gs, COBALT, 3.0)
		if gs._robot_spool_tank() != COBALT:
			return "The robot should pass the molting one by: '%s'." % gs._robot_spool_tank()
		_put(gs, COBALT, 0.2)
		if gs._robot_spool_tank() != "":
			return "Nobody's silk is free: '%s'." % gs._robot_spool_tank()
		_put(gs, CURLY, 1.5)
		return "" if gs._robot_spool_tank() == "main" else "She has hardened, so the robot may come.")


# --- The old skin, and Lin ---------------------------------------------------------

func test_the_old_skin_goes_on_the_first_morning_she_is_hard() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		farm.last_molts[CURLY] = 20.6
		# The clock, does the skin lie there, is she still soft.
		for row: Array in [[20.6, true, true], [21.0, true, true], [21.59, true, true], [21.6, true, false], [21.99, true, false], [22.0, false, false], [28.0, false, false]]:
			GameClock.elapsed_days = row[0]
			if Molts.skin_shows(farm, CURLY) != row[1] or (Molts.stage(farm, CURLY) == Molts.Stage.SOFT) != row[2]:
				return "At %s: skin %s, %s." % [row[0], Molts.skin_shows(farm, CURLY), Molts.Stage.keys()[Molts.stage(farm, CURLY)]]
		# A guest's clock runs a little ahead of the host's word.
		GameClock.elapsed_days = 29.61
		return "" if Molts.stage(farm, CURLY) == Molts.Stage.SOFT and Molts.skin_shows(farm, CURLY) else "Past the ninth day she has molted, told or not.")


func test_lin_says_once_that_it_is_a_molt_and_only_when_someone_is_there() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var said: Callable = func() -> int: return farm.phone_log.filter(func(text: String) -> bool: return text == "LIN: " + Pairing.line("lin/first_molt")).size()
		if not Pairing.line("lin/first_molt").contains("not dead") or not Pairing.line("lin/first_molt").contains("molting"):
			return "The line must say what it is: '%s'." % Pairing.line("lin/first_molt")
		farm.player_places[GameState.HOST_PLAYER_ID] = [ZonePresence.FARM, 0]
		_put(farm, COBALT, Molts.length(COBALT) - 0.08)
		Molts.tick(farm, 0.001)
		if said.call() != 0:
			return "Nobody is in the dome to wonder."
		farm.player_places["player_2"] = [ZonePresence.DOME, 0]
		Molts.tick(farm, 0.001)
		Molts.tick(farm, 0.001)
		_put(farm, RUNNER, Molts.length(RUNNER) - 0.08)
		Molts.tick(farm, 0.001)
		return "" if said.call() == 1 else "Lin said it %d times." % said.call())


# --- Pairing -----------------------------------------------------------------------

func test_a_molt_waits_for_a_clutch() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var pair: RefCounted = Paired.new()
		_put(farm, CURLY, 5.0)
		if pair._start(farm) != "":
			return "Setup: the pairing must start."
		_run(farm, 5.0, 11)
		if farm.pairing_state["stage"] != "" or not is_equal_approx(Molts.age(farm, CURLY), 5.0):
			return "Her molt should wait for her young: %s d, stage '%s'." % [Molts.age(farm, CURLY), farm.pairing_state["stage"]]
		# Two days of rest, then half a day of her own, in one long jump.
		_run(farm, 2.5, 1)
		return "" if absf(Molts.age(farm, CURLY) - 5.5) < 0.001 else "Rested, her time runs again: %s d." % Molts.age(farm, CURLY))


func test_an_old_skin_stays_gone_while_she_is_paired_and_rests() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var pair: RefCounted = Paired.new()
		# Day 21, a quarter past the morning: her skin went at dawn, and she may be paired at once.
		_put(farm, CURLY, 1.3)
		if pair._start(farm) != "":
			return "Setup: the pairing must start."
		for step: int in 80:
			_run(farm, 0.1, 1)
			if Molts.skin_shows(farm, CURLY) or Molts.pairing_problem(farm, CURLY) != "":
				return "Step %d, stage '%s': her old skin came back (%s d)." % [step, farm.pairing_state["stage"], Molts.age(farm, CURLY)]
		return "" if farm.pairing_state["stage"] == "" else "Setup: her young and her rest must be over by now.")


func test_nobody_pairs_one_that_is_about_to_molt_or_just_has() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var pair: RefCounted = Paired.new()
		# Day 21, a quarter past the morning. Days since her molt, words, and the days it says are left.
		for row: Array in [[8.0, "about to molt", "2.8 d."], [Molts.length(CURLY) - 0.05, "is molting", "1.8 d."], [0.5, "just molted", "0.8 d."], [1.1, "just molted", "0.8 d."]]:
			_put(farm, CURLY, row[0])
			var no: String = pair._start(farm)
			if not no.contains(row[1]) or not no.ends_with(row[2]) or farm.pairing_state["stage"] != "":
				return "%s d after a molt: '%s'." % [row[0], no]
		var left: float = 0.75
		GameClock.elapsed_days += left
		return "" if pair._start(farm) == "" else "The skin is gone and she is hard: '%s'." % pair._start(farm))


# --- Saves and guests ----------------------------------------------------------------

func test_a_save_keeps_it_and_an_old_one_starts_part_way() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		_put(farm, COBALT, 0.3)
		var data: Dictionary = farm.farm_to_dict()
		var loaded: GameStateScript = Paired.new()._farm()
		var problem: String = loaded.farm_from_dict(data.duplicate(true))
		if problem == "" and (loaded.last_molts != farm.last_molts or Molts.stage(loaded, COBALT) != Molts.Stage.SOFT):
			problem = "The save lost a molt: %s." % loaded.last_molts
		data.erase("last_molts")
		if problem == "":
			problem = loaded.farm_from_dict(data.duplicate(true))
		if problem == "":
			Molts.tick(loaded, 0.01)
			for id: String in Pairing.mothers(loaded):
				var share: float = Molts.age(loaded, id) / Molts.length(id)
				if share < Molts.FIRST_SHARE.x - 0.001 or share > Molts.FIRST_SHARE.y + 0.001:
					problem = "From an old save, %s starts at %.2f." % [id, share]
		if problem == "":
			loaded.last_molts[COBALT] = GameClock.elapsed_days + 400.0
			if Molts.stage(loaded, COBALT) != Molts.Stage.BRIGHT or Molts.skin_shows(loaded, COBALT):
				problem = "A molt that hasn't been yet counted."
			Molts.tick(loaded, 0.01)
			if Molts.stage(loaded, COBALT) != Molts.Stage.BRIGHT:
				problem = "A molt in the future is mended."
		for bad: Variant in [[], { COBALT: "x" }, { COBALT: INF }, { COBALT: 3 }, { "nobody": 1.0 }, { 4: 1.0 }]:
			data["last_molts"] = bad
			if problem == "" and loaded.farm_dict_problem(data) == "":
				problem = "%s should not load." % [bad]
		loaded.free()
		return problem)


func test_a_guest_sees_the_same_stage() -> String:
	return _with_farm(func(farm: GameStateScript) -> String:
		var guest: GameStateScript = Paired.new()._farm()
		FarmCommands.guest = true
		var problem: String = FarmSync.join(FarmSync.capture(farm), guest)
		var told: Array[int] = [0]
		guest.molts_changed.connect(func() -> void: told[0] += 1)
		for ago: float in [Molts.length(COBALT) - 0.04, 0.4, 3.0]:
			_put(farm, COBALT, ago)
			problem = FarmSync.update(FarmSync.capture(farm), guest) if problem == "" else problem
			if problem == "" and Molts.stage(guest, COBALT) != Molts.stage(farm, COBALT):
				problem = "%.2f d after a molt the guest sees another stage." % ago
		FarmCommands.guest = false
		guest.free()
		if problem == "" and told[0] != 3:
			problem = "The guest was told %d times of three changes." % told[0]
		return problem)


# --- In the tank -------------------------------------------------------------------

## Every spider is in sight at every stage and inside her glass, and so are her mat, her skin and her web.
func test_every_spider_stays_in_sight_and_in_her_tank() -> String:
	var fit: RefCounted = Fit.new()
	return fit._with_dome(func(dome: Node) -> String:
		var bad: Array[String] = []
		for tank: Terrarium in dome._moody_tanks:
			var glass: ModelSlot = tank.get_node("TankModel")
			var id: String = tank._who()
			var up: Dictionary[Molts.Stage, float] = {}
			for ago: float in [3.0, Molts.length(id) - 1.0, Molts.length(id) - 0.01, 0.01]:
				_put(GameState, id, ago)
				tank._first_look = true
				tank._process(1.0)
				var stage: Molts.Stage = Molts.stage(GameState, id)
				up[stage] = (tank.tarantula.global_basis * tank._model.basis * Vector3.UP).normalized().y
				if not tank.tarantula.is_visible_in_tree():
					bad.append("%s can't be seen %s" % [id, Molts.Stage.keys()[stage]])
				var parts: Array[Node3D] = [tank.tarantula]
				if tank.exuvia.visible != (stage == Molts.Stage.SOFT) or tank._mat.visible != (stage in [Molts.Stage.MOLTING, Molts.Stage.SOFT]):
					bad.append("%s: wrong skin or mat %s" % [id, Molts.Stage.keys()[stage]])
				if tank.exuvia.visible:
					parts.append(tank.exuvia)
				for part: Node3D in parts:
					var out: float = fit._outside_mm(part, glass)
					if out > Fit.SLACK_MM:
						bad.append("%s, %s %s: %.0f mm" % [id, part.name, Molts.Stage.keys()[stage], out])
				var looks: Node = tank.tarantula.find_children("*", "MeshInstance3D", true, false).back()
				var over: Material = (looks as MeshInstance3D).material_overlay
				var plush := tank._model as PlushSpider
				# A plush one (the cute look) dulls and pales her own coat, with nothing laid over it.
				if plush != null and (over != null or plush.wash != [PlushSpider.NO_WASH, PlushSpider.DULL_WASH, PlushSpider.DULL_WASH, PlushSpider.SOFT_WASH][stage]):
					bad.append("%s: wrong plush colors %s" % [id, Molts.Stage.keys()[stage]])
				elif plush == null and over != [null, tank._dim_mat, tank._dim_mat, tank._pale_mat][stage]:
					bad.append("%s: wrong colors %s" % [id, Molts.Stage.keys()[stage]])
				if (tank.molt_text() == "") != (stage == Molts.Stage.BRIGHT):
					bad.append("%s: a look says '%s'" % [id, tank.molt_text()])
			if up[Molts.Stage.MOLTING] > -0.99 or up[Molts.Stage.SOFT] < -0.01 or up[Molts.Stage.PRE_MOLT] < -0.01:
				bad.append("%s should lie on her back only to molt: %s" % [id, up])
			# Her web and her mat, by their corners.
			var walls: Dictionary = fit._outline(glass)
			var points: Array[Vector3] = []
			var threads: Array[Transform3D] = TankSilk.threads(glass)
			if threads.size() != TankSilk.THREADS or tank._web.multimesh.instance_count != TankSilk.THREADS:
				bad.append("%s: %d threads" % [id, threads.size()])
			for thread: Transform3D in threads:
				points.append(thread * Vector3(0.0, 0.0, -0.5))
				points.append(thread * Vector3(0.0, 0.0, 0.5))
			for i: int in 8:
				points.append(tank._mat.position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0) * (tank._mat.mesh as CylinderMesh).top_radius)
			for point: Vector3 in points:
				var at: Vector3 = glass.transform.affine_inverse() * point / glass.model_scale
				var cut: int = roundi(at.y * Fit.CUTS)
				if not walls.has(cut) or not Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), walls[cut]):
					bad.append("%s: silk outside the glass at %s" % [id, at])
					break
		return "" if bad.is_empty() and dome._moody_tanks.size() == 12 else "%d tanks. %s" % [dome._moody_tanks.size(), ", ".join(bad)])


func test_the_web_thickens_and_the_spider_stays_when_its_spool_is_taken() -> String:
	return await Mood.new()._dome(func(dome: Node) -> String:
		for tank: Terrarium in [dome.get_node("Terrarium"), dome._sentinel_tank]:
			var id: String = tank._who()
			_put(GameState, id, 3.0)
			var before: int = -1
			for progress: float in [0.0, 0.3, 0.7, 1.0]:
				GameState.molt_progress = progress
				GameState.molt_stage = GameState._molt_stage_at(progress)
				GameState.enclosures[COBALT].merge({ "molt_progress": progress, "molt_stage": int(GameState.molt_stage) }, true)
				GameState.molt_changed.emit(progress, GameState.molt_stage)
				GameState.enclosures_changed.emit()
				var spun: int = tank._web.multimesh.visible_instance_count
				if not tank.tarantula.visible or spun <= before or tank._web.visible != (progress > 0.0) or tank.spool_pickup.enabled != (progress == 1.0):
					return "%s at %s: %d threads after %d." % [id, progress, spun, before]
				before = spun
			if before != TankSilk.THREADS:
				return "A spool's worth is the whole web."
			tank.spool_pickup.activate()
			await (Engine.get_main_loop() as SceneTree).process_frame
			if GameState.optical_silk_spools < 1 or not tank.tarantula.visible or tank.exuvia.visible or tank._web.visible or tank.spool_pickup.visible:
				return "%s: the spool goes, the web with it, and she stays." % id
			GameState.optical_silk_spools = 0
		return "")


## With the player watching she turns over; with reduced effects she just lies there.
func test_she_turns_over_in_front_of_you() -> String:
	return await Mood.new()._dome(func(dome: Node) -> String:
		var tank: Terrarium = dome.get_node("Terrarium")
		var length: float = Molts.length(CURLY)
		for reduced: bool in [true, false]:  # ends as it began: the setting is remembered
			GameSettings.set_reduced_effects(reduced)
			_put(GameState, CURLY, length - 0.5)
			tank._process(10.0)
			tank._process(10.0)
			_put(GameState, CURLY, length - 0.05)
			tank._process(Terrarium.ROLL_S * 0.6)
			if (tank._roll == 1.0) != reduced or tank._roll == 0.0:
				return "Reduced effects %s: she is %.2f of the way over." % [reduced, tank._roll]
			tank._process(10.0)
			if tank._roll != 1.0 or not tank.molt_text().contains("She's fine"):
				return "On her back, a look must say she is fine: '%s'." % tank.molt_text()
			dome._terrarium_click.activate()
			if not (dome.get_node("%HintLabel") as Label).text.contains(tank.molt_text()):
				return "The click says '%s'." % (dome.get_node("%HintLabel") as Label).text
		return "")
