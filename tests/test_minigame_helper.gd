extends RefCounted
## Co-op mini-game helper (docs/design/quests_levels_story.md section 7.6):
## (a) helper eligibility rule (dome scene, farm radius, unknown position, self,
##     playing, other scene, two candidates -> one),
## (b) 15 % sweet-spot / band / tolerance widening and monotonic score on the
##     same seed + presses (Set the Zero, Hold the Reading, Torque to Spec,
##     plus Fixed Points, Pump to Points, Wring the Blocks, Thread the Spool,
##     hint text, and practice exclusion),
## (c) host verification and floor(25 %) personal skill XP share with unchanged
##     player XP and lab XP, and ignored refused helpers,
## (d) alone -> no helper ever,
## (e) CoopSession.PROTOCOL is the pinned number.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const WatchScript: GDScript = preload("res://scripts/autoload/CoopWatch.gd")
const MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")

const ZERO_SCENE: PackedScene = preload("res://ui/minigames/set_the_zero.tscn")
const HOLD_SCENE: PackedScene = preload("res://ui/minigames/hold_the_reading.tscn")
const TORQUE_SCENE: PackedScene = preload("res://ui/minigames/torque_to_spec.tscn")
const SPOOL_SCENE: PackedScene = preload("res://ui/minigames/thread_the_spool.tscn")
const WRING_SCENE: PackedScene = preload("res://ui/minigames/wring_the_blocks.tscn")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

const HOST: String = "player_1"
const GUEST: String = "player_2"
const THIRD: String = "player_3"
const START: StringName = &"start_minigame"
const BENCH: StringName = &"calibrate_at_bench"
const SEAT: StringName = &"slot_spool_into_relay"
const SERVICE: StringName = &"service_wheels"
const BUILD: StringName = &"build_block_stack"
const CHECK: StringName = &"check_with_block"
const BAY_POS := Vector3(16.0, 0.0, -2.0)


## Fake co-op session matching test_coop_watch.gd's pattern.
class FakeSession:
	extends Node
	signal watched(player_id: String, entry: Array)
	signal watchers_told(entries: Dictionary)
	signal walked(player_id: String, pose: Array)
	signal walkers_told(poses: Dictionary)
	signal rover_driven(player_id: String, rover_id: String, pose: Array)
	signal rover_told(rover_id: String, driver_id: String, pose: Array)
	signal player_left(player_id: String)
	signal joined(player_id: String)
	var players: Array[String] = []
	var hosting: bool = false
	var guest: bool = false

	func is_hosting() -> bool:
		return hosting

	func is_guest() -> bool:
		return guest

	func _farm_commands() -> Node:
		return self

	func note_refusal(_player_id: String, _what: String, _now: int = 0) -> void:
		pass


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Builds an isolated host FarmCommands + GameState + fake session + walkers + rovers + watch.
func _env(players: Array[String], hosting: bool = true, guest: bool = false) -> Dictionary:
	var session := FakeSession.new()
	session.players = players
	session.hosting = hosting
	session.guest = guest
	var gs: Node = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(42)
	var rovers: Node = RoversScript.new()
	rovers.start(session, gs)
	var walkers: Node = WalkersScript.new()
	walkers.start(session, gs, rovers)
	var watch: Node = WatchScript.new()
	watch.start(session, gs)
	var commands: Node = CommandsScript.new()
	commands.state = gs
	commands.session = session
	commands.walkers = walkers
	commands.rovers = rovers
	commands.watch = watch
	return {
		"session": session,
		"gs": gs,
		"rovers": rovers,
		"walkers": walkers,
		"watch": watch,
		"commands": commands,
	}


func _free_env(env: Dictionary) -> void:
	for key: String in ["commands", "watch", "walkers", "rovers", "gs", "session"]:
		if env.has(key) and env[key] != null:
			(env[key] as Node).free()


# --- (a) Helper eligibility rule ---------------------------------------------

func test_helper_rule_dome_farm_and_exclusions() -> String:
	var players: Array = [HOST, GUEST]
	var host_pos := Vector3(16.0, 0.0, -2.0)

	# Dome: same scene is enough, no position required.
	var dome_ok: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, players, {},
		{ HOST: ZonePresence.DOME, GUEST: ZonePresence.DOME }, {})
	if dome_ok != GUEST:
		return "Dome same-scene helper must count, got '%s'." % dome_ok

	# Farm: within HELP_RADIUS of the player's position counts; outside does not.
	var inside: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, players,
		{ HOST: host_pos, GUEST: host_pos + Vector3(MinigameHelper.HELP_RADIUS, 0.0, 0.0) },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM }, {})
	if inside != GUEST:
		return "Farm helper at exact HELP_RADIUS must count, got '%s'." % inside

	var outside: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, players,
		{ HOST: host_pos, GUEST: host_pos + Vector3(MinigameHelper.HELP_RADIUS + 0.1, 0.0, 0.0) },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM }, {})
	if outside != "":
		return "Farm helper outside HELP_RADIUS must not count, got '%s'." % outside

	# Unknown candidate position on the farm: does not count.
	var unknown_pos: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, players, { HOST: host_pos },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM }, {})
	if unknown_pos != "":
		return "Farm helper with unknown position must not count, got '%s'." % unknown_pos

	# Unknown player position on the farm: does not count.
	var unknown_player: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.ROVER, players, { GUEST: Vector3.ZERO },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM }, {})
	if unknown_player != "":
		return "Farm helper when player position is unknown must not count, got '%s'." % unknown_player

	# The player themselves never counts.
	var self_only: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, [HOST, HOST], {},
		{ HOST: ZonePresence.DOME }, {})
	if self_only != "":
		return "Player themselves must never count as helper, got '%s'." % self_only

	# A player currently playing a mini-game does not count (Array or Dictionary set).
	var busy_dict: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, players, {},
		{ HOST: ZonePresence.DOME, GUEST: ZonePresence.DOME }, { GUEST: true })
	var busy_arr: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, players, {},
		{ HOST: ZonePresence.DOME, GUEST: ZonePresence.DOME }, [GUEST])
	if busy_dict != "" or busy_arr != "":
		return "A player currently playing a game must not count, got '%s' / '%s'." % [busy_dict, busy_arr]

	# A player in another scene does not count.
	var other_scene_dome: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, players, {},
		{ HOST: ZonePresence.DOME, GUEST: ZonePresence.FARM }, {})
	var other_scene_farm: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, players,
		{ HOST: host_pos, GUEST: host_pos },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.DOME }, {})
	if other_scene_dome != "" or other_scene_farm != "":
		return "A player in another scene must not count, got '%s' / '%s'." % [other_scene_dome, other_scene_farm]

	# Two candidates -> at most one: nearest to the player on the farm, smallest id on tie / dome.
	var three: Array = [HOST, THIRD, GUEST]
	var farm_nearest: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, three,
		{ HOST: host_pos, GUEST: host_pos + Vector3(3.0, 0.0, 0.0), THIRD: host_pos + Vector3(1.5, 0.0, 0.0) },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM, THIRD: ZonePresence.FARM }, {})
	if farm_nearest != THIRD:
		return "Farm must pick nearest candidate (%s), got '%s'." % [THIRD, farm_nearest]

	var farm_tie: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BRAM_BAY, three,
		{ HOST: host_pos, GUEST: host_pos + Vector3(2.0, 0.0, 0.0), THIRD: host_pos + Vector3(-2.0, 0.0, 0.0) },
		{ HOST: ZonePresence.FARM, GUEST: ZonePresence.FARM, THIRD: ZonePresence.FARM }, {})
	if farm_tie != GUEST:
		return "Farm distance tie must pick smallest player id (%s), got '%s'." % [GUEST, farm_tie]

	var dome_two: String = MinigameHelper.pick_helper(
		HOST, CoopWatch.BENCH, three, {},
		{ HOST: ZonePresence.DOME, GUEST: ZonePresence.DOME, THIRD: ZonePresence.DOME }, {})
	if dome_two != GUEST:
		return "Dome with two candidates must pick smallest player id (%s), got '%s'." % [GUEST, dome_two]

	return ""


func test_live_find_helper_uses_walkers_rovers_and_watch() -> String:
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs: Node = env["gs"]
	var walkers: Node = env["walkers"]
	var rovers: Node = env["rovers"]
	var watch: Node = env["watch"]
	var session: Node = env["session"]

	# On the farm: rover parked at Bram's bay, guest on foot 3 m from player -> counts.
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walkers.stand(GUEST, BAY_POS + Vector3(3.0, 0.0, 0.0))
	var found: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if found != GUEST:
		_free_env(env)
		return "On-foot guest within 4 m of player must help, got '%s'." % found

	# Walk guest to 5 m away -> outside client HELP_RADIUS, but inside host HELP_RADIUS + 2 m slack!
	walkers.stand(GUEST, BAY_POS + Vector3(5.0, 0.0, 0.0))
	var client_far: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	var host_slack: bool = MinigameHelper.host_allows(HOST, GUEST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if client_far != "" or not host_slack:
		_free_env(env)
		return "5 m must be outside client radius ('%s') and inside host slack (%s)." % [client_far, str(host_slack)]

	# Guest back in their own rover near host -> rover position counts; if host's rover is away, unknown -> does not count.
	walkers.out.erase(GUEST)
	gs.rover_transforms[gs.rover_for(GUEST)] = Transform3D(Basis.IDENTITY, BAY_POS + Vector3(3.0, 0.0, 0.0))
	var in_rover: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if in_rover != GUEST:
		_free_env(env)
		return "Guest in rover with player must count, got '%s'." % in_rover
	gs.rover_zone = "lava_tubes"
	gs.rover_lent = true
	var rover_away: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if rover_away != "":
		_free_env(env)
		return "When rover is away, non-walking positions are unknown and must not count, got '%s'." % rover_away
	gs.rover_lent = false
	gs.rover_zone = ""

	# Active CoopWatch entry blocks helping; lingering finished grade does NOT block helping.
	watch.entries[GUEST] = ["set_the_zero", "cal_bench", 0.5, "", false]
	var while_playing: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if while_playing != "":
		_free_env(env)
		return "Guest actively playing a game must not help, got '%s'." % while_playing
	watch.entries[GUEST] = ["set_the_zero", "cal_bench", 1.0, "FINE", false]
	var after_grade: String = MinigameHelper.find_helper(HOST, CoopWatch.BRAM_BAY, session, gs, walkers, rovers, watch)
	if after_grade != GUEST:
		_free_env(env)
		return "Lingering grade means guest is no longer playing and may help, got '%s'." % after_grade

	_free_env(env)
	return ""


# --- (b) 15 % widening, hints, practice exclusion, monotonic scoring ---------

func test_widening_and_hint_across_all_seven_games() -> String:
	var factor: float = 1.0 + MinigameHelper.HELP_WIDENING
	var mode: int = MinigameSettings.Mode.STANDARD

	# 1. Set the Zero
	var zero: SetTheZero = ZERO_SCENE.instantiate()
	_root().add_child(zero)
	zero.helper_name = ""
	zero.play(0.4, mode, 123, "Probe")
	var zero_plain: float = zero.sweet_half()
	zero.skip()
	zero.helper_name = "Sam"
	zero.play(0.4, mode, 123, "Probe")
	var zero_helped: float = zero.sweet_half()
	var zero_hint: String = (zero.get_node("%HintLabel") as Label).text
	zero.skip()
	# Practice does not widen or show helper hint.
	zero.practice = true
	zero.helper_name = "Sam"
	zero.play(0.4, mode, 123, "Probe")
	var zero_practice: float = zero.sweet_half()
	var zero_practice_hint: String = (zero.get_node("%HintLabel") as Label).text
	zero.skip()
	zero.free()
	if not is_equal_approx(zero_helped, zero_plain * factor):
		return "SetTheZero sweet_half must widen by 15%%: %f vs %f." % [zero_helped, zero_plain * factor]
	if not "Sam holds the standard steady." in zero_hint:
		return "SetTheZero hint must name helper, got: %s" % zero_hint
	if not is_equal_approx(zero_practice, zero_plain) or "holds the standard steady" in zero_practice_hint:
		return "Practice round must not widen or show helper hint."

	# 2. Hold the Reading
	var hold: HoldTheReading = HOLD_SCENE.instantiate()
	_root().add_child(hold)
	hold.helper_name = ""
	hold.play(0.3, mode, 123, "Hygrometer")
	var hold_plain: float = hold.band()
	hold.skip()
	hold.helper_name = "Sam"
	hold.play(0.3, mode, 123, "Hygrometer")
	var hold_helped: float = hold.band()
	var hold_hint: String = (hold.get_node("%HintLabel") as Label).text
	hold.skip()
	hold.free()
	if not is_equal_approx(hold_helped, hold_plain * factor):
		return "HoldTheReading band must widen by 15%%: %f vs %f." % [hold_helped, hold_plain * factor]
	if not "Sam holds the standard steady." in hold_hint:
		return "HoldTheReading hint must name helper, got: %s" % hold_hint

	# 3. Torque to Spec
	var torque: TorqueToSpec = TORQUE_SCENE.instantiate()
	_root().add_child(torque)
	torque.helper_name = ""
	torque.play(0.5, mode, 123, "Wheel nuts")
	var torque_plain: float = torque.sweet_half()
	torque.skip()
	torque.helper_name = "Sam"
	torque.play(0.5, mode, 123, "Wheel nuts")
	var torque_helped: float = torque.sweet_half()
	var torque_hint: String = (torque.get_node("%HintLabel") as Label).text
	torque.skip()
	torque.free()
	if not is_equal_approx(torque_helped, torque_plain * factor):
		return "TorqueToSpec sweet_half must widen by 15%%: %f vs %f." % [torque_helped, torque_plain * factor]
	if not "Sam holds the standard steady." in torque_hint:
		return "TorqueToSpec hint must name helper, got: %s" % torque_hint

	# 4. Fixed Points (BenchGame subclass)
	var fixed := FixedPoints.new()
	_root().add_child(fixed)
	fixed.helper_name = ""
	fixed.play(0.25, mode, 123, "Thermometer")
	var fixed_plain: float = fixed.sweet_half()
	fixed.skip()
	fixed.helper_name = "Sam"
	fixed.play(0.25, mode, 123, "Thermometer")
	var fixed_helped: float = fixed.sweet_half()
	fixed.skip()
	fixed.free()
	if not is_equal_approx(fixed_helped, fixed_plain * factor):
		return "FixedPoints sweet_half must widen by 15%%: %f vs %f." % [fixed_helped, fixed_plain * factor]

	# 5. Pump to Points (BenchGame subclass)
	var pump := PumpToPoints.new()
	_root().add_child(pump)
	pump.helper_name = ""
	pump.play(0.25, mode, 123, "Pressure")
	var pump_plain: float = pump.band()
	pump.skip()
	pump.helper_name = "Sam"
	pump.play(0.25, mode, 123, "Pressure")
	var pump_helped: float = pump.band()
	pump.skip()
	pump.free()
	if not is_equal_approx(pump_helped, pump_plain * factor):
		return "PumpToPoints band must widen by 15%%: %f vs %f." % [pump_helped, pump_plain * factor]

	# 6. Wring the Blocks
	var wring: WringTheBlocks = WRING_SCENE.instantiate()
	_root().add_child(wring)
	var stack: Dictionary = { "target": GaugeSet.SIZES_TEN_THOUSANDTHS[0] + GaugeSet.SIZES_TEN_THOUSANDTHS[1], "tray": [0, 1] }
	wring.helper_name = ""
	wring.play(0.2, mode, 123, stack, "Stack")
	var wring_green_plain: float = wring.green_half()
	var wring_mark_plain: float = wring.mark_half()
	wring.skip()
	wring.helper_name = "Sam"
	wring.play(0.2, mode, 123, stack, "Stack")
	var wring_green_helped: float = wring.green_half()
	var wring_mark_helped: float = wring.mark_half()
	wring.skip()
	wring.free()
	if not is_equal_approx(wring_green_helped, wring_green_plain * factor) or not is_equal_approx(wring_mark_helped, wring_mark_plain * factor):
		return "WringTheBlocks green and mark must widen by 15%%."

	# 7. Thread the Spool
	var spool: ThreadTheSpool = SPOOL_SCENE.instantiate()
	_root().add_child(spool)
	spool.helper_name = ""
	spool.play(0.3, mode, 123, "Relay")
	var spool_plain: float = spool.slot()
	spool.skip()
	spool.helper_name = "Sam"
	spool.play(0.3, mode, 123, "Relay")
	var spool_helped: float = spool.slot()
	spool.skip()
	spool.free()
	if not is_equal_approx(spool_helped, spool_plain * factor):
		return "ThreadTheSpool slot must widen by 15%%: %f vs %f." % [spool_helped, spool_plain * factor]

	return ""


func _play_zero_run(seed_val: int, fine_wait: float, helper: String) -> int:
	var game: SetTheZero = ZERO_SCENE.instantiate()
	_root().add_child(game)
	var got: Array[int] = []
	game.finished.connect(func(s: int) -> void: got.append(s))
	game.helper_name = helper
	game.play(0.0, MinigameSettings.Mode.STANDARD, seed_val, "Probe")
	game.advance(0.45)
	game.press()
	game.advance(SetTheZero.SETTLE_S + 0.05)
	game.advance(fine_wait)
	game.press()
	game.advance(SetTheZero.RESULT_S + 0.05)
	game.free()
	return got[0] if not got.is_empty() else MinigameScore.SKIPPED


func _play_hold_run(seed_val: int, pattern: Array[float], helper: String) -> int:
	var game: HoldTheReading = HOLD_SCENE.instantiate()
	_root().add_child(game)
	var got: Array[int] = []
	game.finished.connect(func(s: int) -> void: got.append(s))
	game.helper_name = helper
	game.play(0.0, MinigameSettings.Mode.STANDARD, seed_val, "Hygrometer")
	var down: bool = true
	for dur: float in pattern:
		game.hold(down)
		game.advance(dur)
		down = not down
	game.hold(false)
	game.advance(HoldTheReading.RUN_S + HoldTheReading.RESULT_S + 0.5)
	game.free()
	return got[0] if not got.is_empty() else MinigameScore.SKIPPED


func _play_torque_run(seed_val: int, hold_durs: Array[float], helper: String) -> int:
	var game: TorqueToSpec = TORQUE_SCENE.instantiate()
	_root().add_child(game)
	var got: Array[int] = []
	game.finished.connect(func(s: int) -> void: got.append(s))
	game.helper_name = helper
	game.play(0.0, MinigameSettings.Mode.STANDARD, seed_val, "Wheel nuts")
	for i: int in TorqueToSpec.NUTS:
		game.hold(true)
		game.advance(hold_durs[i])
		game.hold(false)
		game.advance(TorqueToSpec.SET_S + 0.05)
	game.advance(TorqueToSpec.RESULT_S + 0.1)
	game.free()
	return got[0] if not got.is_empty() else MinigameScore.SKIPPED


func test_same_seed_and_presses_score_higher_or_equal_with_helper() -> String:
	# Set the Zero: across several stop timings, helper never scores lower and at least one scores higher.
	var zero_strict: bool = false
	for step: int in range(6, 26):
		var wait: float = 0.25 + step * 0.07
		var plain: int = _play_zero_run(701, wait, "")
		var helped: int = _play_zero_run(701, wait, "Sam")
		if helped < plain:
			return "SetTheZero helped score %d < plain %d at wait %.2f." % [helped, plain, wait]
		if helped > plain:
			zero_strict = true
	if not zero_strict:
		return "SetTheZero helper widening must improve at least one timing."

	# Hold the Reading: identical hold/release pattern across several seeds.
	var hold_strict: bool = false
	var pattern: Array[float] = [0.6, 0.7, 0.8, 0.6, 0.9, 0.7, 0.6, 0.8, 0.7, 0.6, 0.8, 0.7, 0.6, 0.7, 0.8, 0.7]
	for seed_val: int in [11, 22, 33, 44, 55]:
		var plain: int = _play_hold_run(seed_val, pattern, "")
		var helped: int = _play_hold_run(seed_val, pattern, "Sam")
		if helped < plain:
			return "HoldTheReading helped score %d < plain %d on seed %d." % [helped, plain, seed_val]
		if helped > plain:
			hold_strict = true
	if not hold_strict:
		return "HoldTheReading helper widening must improve at least one seed."

	# Torque to Spec: identical hold durations for the 5 nuts across several seeds.
	var torque_strict: bool = false
	var holds: Array[float] = [0.85, 1.05, 0.95, 1.15, 0.9]
	for seed_val: int in [101, 202, 303, 404, 505]:
		var plain: int = _play_torque_run(seed_val, holds, "")
		var helped: int = _play_torque_run(seed_val, holds, "Sam")
		if helped < plain:
			return "TorqueToSpec helped score %d < plain %d on seed %d." % [helped, plain, seed_val]
		if helped > plain:
			torque_strict = true
	if not torque_strict:
		return "TorqueToSpec helper widening must improve at least one seed."

	return ""


# --- (c) Host XP sharing and refusal -----------------------------------------

func _run_bench_cal(helper_id: String, helper_scene: String, helper_playing: bool = false, players: Array[String] = [HOST, GUEST], hosting: bool = true, call_start: bool = true) -> Dictionary:
	var saved_days: float = GameClock.elapsed_days
	var env: Dictionary = _env(players, hosting, false)
	var gs: Node = env["gs"]
	var commands: Node = env["commands"]
	var watch: Node = env["watch"]
	gs.player_places[HOST] = [ZonePresence.DOME, 0]
	if GUEST in players:
		gs.player_places[GUEST] = [helper_scene, 0]
	if helper_playing:
		watch.entries[GUEST] = ["set_the_zero", "cal_bench", 0.5, "", false]
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	var standard: DriftingSensor = gs.get_sensor(sensor.calibrated_by)
	sensor._rng.seed = 811
	sensor.error = sensor.mpe * 0.25
	if standard != null:
		standard.error = 0.0
	if call_start:
		commands.execute(HOST, START, [CoopWatch.BENCH, "" if helper_id == "__NO_ARG__" else helper_id])
	var args: Array = [id, 95, helper_id] if helper_id != "__NO_ARG__" else [id, 95]
	var answer: Variant = commands.execute(HOST, BENCH, args)
	var out: Dictionary = {
		"ok": answer is Dictionary and (answer as Dictionary).has("as_left"),
		"player_cal": gs.skill_xp("calibration", HOST),
		"player_unc": gs.skill_xp("uncertainty", HOST),
		"helper_cal": gs.skill_xp("calibration", GUEST),
		"helper_unc": gs.skill_xp("uncertainty", GUEST),
		"lab_xp": gs.lab_xp,
	}
	_free_env(env)
	GameClock.elapsed_days = saved_days
	return out


func test_host_xp_for_valid_and_refused_helpers() -> String:
	# Baseline without helper.
	var base: Dictionary = _run_bench_cal("", ZonePresence.DOME)
	if not base["ok"] or base["player_cal"] <= 0 or base["lab_xp"] <= 0:
		return "Baseline calibration must earn player and lab XP, got %s." % [base]
	if base["helper_cal"] != 0 or base["helper_unc"] != 0:
		return "No helper must earn 0 XP, got %s." % [base]

	# Valid helper in dome: gets floor(25 %) of each personal skill XP gained; player & lab XP unchanged.
	var helped: Dictionary = _run_bench_cal(GUEST, ZonePresence.DOME)
	if not helped["ok"]:
		return "Helped calibration must succeed."
	if helped["player_cal"] != base["player_cal"] or helped["player_unc"] != base["player_unc"]:
		return "Player XP must be unchanged with a helper: %s vs %s." % [helped, base]
	if helped["lab_xp"] != base["lab_xp"]:
		return "Lab XP must be unchanged with a helper: %d vs %d." % [helped["lab_xp"], base["lab_xp"]]
	var expect_cal: int = floori(float(base["player_cal"]) * MinigameHelper.HELPER_SHARE)
	var expect_unc: int = floori(float(base["player_unc"]) * MinigameHelper.HELPER_SHARE)
	if helped["helper_cal"] != expect_cal or helped["helper_unc"] != expect_unc:
		return "Helper XP must be floor(25%%): expected cal=%d unc=%d, got cal=%d unc=%d." % [
			expect_cal, expect_unc, helped["helper_cal"], helped["helper_unc"]]

	# Refused helper (wrong scene): round still counts for player, helper gets nothing.
	var wrong_scene: Dictionary = _run_bench_cal(GUEST, ZonePresence.FARM)
	if not wrong_scene["ok"] or wrong_scene["player_cal"] != base["player_cal"] or wrong_scene["lab_xp"] != base["lab_xp"]:
		return "Refused helper must not break the player's round: %s." % [wrong_scene]
	if wrong_scene["helper_cal"] != 0 or wrong_scene["helper_unc"] != 0:
		return "Helper in another scene must get 0 XP, got %s." % [wrong_scene]

	# Refused helper (playing a game themselves): round still counts, helper gets nothing.
	var busy: Dictionary = _run_bench_cal(GUEST, ZonePresence.DOME, true)
	if not busy["ok"] or busy["player_cal"] != base["player_cal"]:
		return "Busy helper refusal must not break the player's round."
	if busy["helper_cal"] != 0 or busy["helper_unc"] != 0:
		return "Helper who is playing must get 0 XP, got %s." % [busy]

	# Refused helper (player naming themselves): round still counts, no bonus XP.
	var self_claim: Dictionary = _run_bench_cal(HOST, ZonePresence.DOME)
	if not self_claim["ok"] or self_claim["player_cal"] != base["player_cal"]:
		return "Self-helper claim must give no extra XP to player: %s vs %s." % [self_claim, base]

	# Farm command (Torque to Spec -> service_wheels): within host slack counts, outside slack refused.
	var torque_ok: String = _check_wheel_service_helper(5.5, true)
	if torque_ok != "":
		return torque_ok
	var torque_far: String = _check_wheel_service_helper(6.5, false)
	if torque_far != "":
		return torque_far

	return ""


func _check_wheel_service_helper(distance_m: float, expect_paid: bool) -> String:
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs: Node = env["gs"]
	var commands: Node = env["commands"]
	var walkers: Node = env["walkers"]
	gs.wheel_meters = gs.wheel_service_due_m() + 10.0
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walkers.stand(GUEST, BAY_POS + Vector3(distance_m, 0.0, 0.0))
	# Give the farm the Torque to Spec quest ("to_the_click") so service_allowed counts the score.
	gs.update_quests([HOST, GUEST] as Array[String], true)
	if not QuestEngine.has_minigame_step(gs, MinigameScore.TORQUE_TO_SPEC, "", HOST):
		_free_env(env)
		return "Expected to_the_click quest to open when wheels are due."
	var lab_before: int = gs.lab_xp
	commands.execute(HOST, START, [CoopWatch.BRAM_BAY, GUEST])
	var err: Variant = commands.execute(HOST, SERVICE, [95, GUEST])
	var player_rob: int = gs.skill_xp("robotics", HOST)
	var helper_rob: int = gs.skill_xp("robotics", GUEST)
	var lab_after: int = gs.lab_xp
	_free_env(env)
	if not (err is String and (err as String) == ""):
		return "service_wheels must succeed, got '%s'." % [err]
	if player_rob <= 0 or lab_after <= lab_before:
		return "service_wheels must award player Robotics XP and lab XP."
	var expected: int = floori(float(player_rob) * MinigameHelper.HELPER_SHARE) if expect_paid else 0
	if helper_rob != expected:
		return "At %.1f m from player, expected helper Robotics XP %d, got %d (player got %d)." % [
			distance_m, expected, helper_rob, player_rob]
	return ""


# --- (d) Alone, no helper ever -----------------------------------------------

func test_alone_never_has_a_helper() -> String:
	# No session (not hosting, not guest, empty players).
	var env_solo: Dictionary = _env([] as Array[String], false, false)
	var solo_pick: String = MinigameHelper.find_helper(HOST, CoopWatch.BENCH, env_solo["session"], env_solo["gs"], env_solo["walkers"], env_solo["rovers"], env_solo["watch"])
	var solo_host: bool = MinigameHelper.host_allows(HOST, GUEST, CoopWatch.BENCH, env_solo["session"], env_solo["gs"], env_solo["walkers"], env_solo["rovers"], env_solo["watch"])
	_free_env(env_solo)
	if solo_pick != "" or solo_host:
		return "Alone with no session must never find or allow a helper."

	# Hosting with only 1 player.
	var env_one: Dictionary = _env([HOST] as Array[String], true, false)
	var one_pick: String = MinigameHelper.find_helper(HOST, CoopWatch.BENCH, env_one["session"], env_one["gs"], env_one["walkers"], env_one["rovers"], env_one["watch"])
	var one_host: bool = MinigameHelper.host_allows(HOST, GUEST, CoopWatch.BENCH, env_one["session"], env_one["gs"], env_one["walkers"], env_one["rovers"], env_one["watch"])
	_free_env(env_one)
	if one_pick != "" or one_host:
		return "Hosting alone must never find or allow a helper."

	# Even if a solo FarmCommands call passes a helper id, it is ignored and gives 0 XP.
	var solo_cal: Dictionary = _run_bench_cal(GUEST, ZonePresence.DOME, false, [] as Array[String], false)
	if not solo_cal["ok"] or solo_cal["helper_cal"] != 0 or solo_cal["helper_unc"] != 0:
		return "Alone calibration with a claimed helper must still run and pay helper 0 XP, got %s." % [solo_cal]

	return ""


# --- (e) Protocol bumped to 57 -----------------------------------------------

func test_protocol_is_57_and_command_shapes() -> String:
	if CoopSession.PROTOCOL != ProtocolPin.EXPECTED:
		return "CoopSession.PROTOCOL must be %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var commands: Node = env["commands"]
	var id: String = env["gs"].STEERING_ID
	var problems: Array[String] = []
	if commands.problem(START, [CoopWatch.BENCH, GUEST]) != "" or commands.problem(START, [CoopWatch.RELAY, ""]) != "":
		problems.append("start_minigame must accept [place, helper_id]")
	if commands.problem(START, [123, GUEST]) == "" or commands.problem(START, [CoopWatch.BENCH, 123]) == "" or commands.problem(START, [CoopWatch.BENCH]) == "":
		problems.append("start_minigame must refuse bad shapes")
	if commands.problem(BENCH, [id, 90, GUEST]) != "" or commands.problem(BENCH, [id, 90, ""]) != "":
		problems.append("calibrate_at_bench must accept [id, score, helper_id]")
	if commands.problem(SEAT, [90, GUEST]) != "" or commands.problem(SERVICE, [90, ""]) != "":
		problems.append("seat and service must accept [score, helper_id]")
	if commands.problem(BUILD, [1000, 90, GUEST]) != "":
		problems.append("build_block_stack must accept [target, score, helper_id]")
	if commands.problem(BENCH, [id, 90, 123]) == "" or commands.problem(SERVICE, [90, 90]) == "" or commands.problem(BUILD, [1000, 90, 123]) == "":
		problems.append("non-String helper_id must be refused")
	_free_env(env)
	return "\n".join(problems)


# --- Review finding 1: host records validated helper when the round starts ---

func test_host_records_helper_at_round_start() -> String:
	var saved_days: float = GameClock.elapsed_days

	# 1a. No start record -> pay nobody even when a helper is eligible right now.
	var no_start: Dictionary = _run_bench_cal(GUEST, ZonePresence.DOME, false, [HOST, GUEST] as Array[String], true, false)
	if not no_start["ok"] or no_start["helper_cal"] != 0 or no_start["helper_unc"] != 0:
		GameClock.elapsed_days = saved_days
		return "Without a start_minigame record, helper must get 0 XP, got %s." % [no_start]

	# 1b. Guest arrives mid-round: start happened alone, helper arrives before score -> pays nobody.
	var env_arrive: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_a: Node = env_arrive["gs"]
	var cmd_a: Node = env_arrive["commands"]
	gs_a.player_places[HOST] = [ZonePresence.DOME, 0]
	gs_a.player_places[GUEST] = [ZonePresence.FARM, 0]
	var started_alone: Dictionary = cmd_a.execute(HOST, START, [CoopWatch.BENCH, GUEST])
	if not started_alone.get("ok", false) or started_alone.get("helper", "x") != "":
		_free_env(env_arrive)
		GameClock.elapsed_days = saved_days
		return "Start with helper in another scene must record '', got %s." % [started_alone]
	# Helper arrives mid-round before the score lands.
	gs_a.player_places[GUEST] = [ZonePresence.DOME, 0]
	cmd_a.execute(HOST, BENCH, [gs_a.STEERING_ID, 95, GUEST])
	var arrived_cal: int = gs_a.skill_xp("calibration", GUEST)
	var arrived_unc: int = gs_a.skill_xp("uncertainty", GUEST)
	_free_env(env_arrive)
	if arrived_cal != 0 or arrived_unc != 0:
		GameClock.elapsed_days = saved_days
		return "Mid-round arrival must get 0 XP, got cal=%d unc=%d." % [arrived_cal, arrived_unc]

	# 1c. Real helper validated at start walks away mid-round (leaves dome / walks far on farm / starts playing) -> STILL gets paid.
	var env_leave: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_l: Node = env_leave["gs"]
	var cmd_l: Node = env_leave["commands"]
	var watch_l: Node = env_leave["watch"]
	gs_l.player_places[HOST] = [ZonePresence.DOME, 0]
	gs_l.player_places[GUEST] = [ZonePresence.DOME, 0]
	var started_ok: Dictionary = cmd_l.execute(HOST, START, [CoopWatch.BENCH, GUEST])
	if not started_ok.get("ok", false) or started_ok.get("helper", "") != GUEST:
		_free_env(env_leave)
		GameClock.elapsed_days = saved_days
		return "Valid start_minigame must record GUEST, got %s." % [started_ok]
	# Helper leaves the dome AND starts playing another game before the score arrives.
	gs_l.player_places[GUEST] = [ZonePresence.FARM, 0]
	watch_l.entries[GUEST] = ["wring_the_blocks", "rover", 0.5, "", false]
	cmd_l.execute(HOST, BENCH, [gs_l.STEERING_ID, 95, GUEST])
	var host_cal: int = gs_l.skill_xp("calibration", HOST)
	var host_unc: int = gs_l.skill_xp("uncertainty", HOST)
	var left_cal: int = gs_l.skill_xp("calibration", GUEST)
	var left_unc: int = gs_l.skill_xp("uncertainty", GUEST)
	# Second round without a new start record must NOT pay again (record was consumed).
	cmd_l.execute(HOST, BENCH, [gs_l.HYGROMETER_ID, 95, GUEST])
	var after_second_cal: int = gs_l.skill_xp("calibration", GUEST)
	_free_env(env_leave)
	if left_cal != floori(float(host_cal) * MinigameHelper.HELPER_SHARE) or left_unc != floori(float(host_unc) * MinigameHelper.HELPER_SHARE) or left_cal <= 0:
		GameClock.elapsed_days = saved_days
		return "Helper who walked away mid-round must still be paid: got cal=%d unc=%d (player cal=%d unc=%d)." % [
			left_cal, left_unc, host_cal, host_unc]
	if after_second_cal != left_cal:
		GameClock.elapsed_days = saved_days
		return "Start record must be consumed after one round, not reused (%d -> %d)." % [left_cal, after_second_cal]

	# 1d. Station keying: a start record at ROVER does not pay for BRAM_BAY, and unknown stations are refused.
	var env_key: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_k: Node = env_key["gs"]
	var cmd_k: Node = env_key["commands"]
	var walkers_k: Node = env_key["walkers"]
	gs_k.wheel_meters = gs_k.wheel_service_due_m() + 10.0
	gs_k.player_places[HOST] = [ZonePresence.FARM, 0]
	gs_k.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs_k.rover_transforms[gs_k.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walkers_k.stand(GUEST, BAY_POS + Vector3(2.0, 0.0, 0.0))
	gs_k.update_quests([HOST, GUEST] as Array[String], true)
	var bad_station: Variant = cmd_k.execute(HOST, START, ["not_a_station", GUEST])
	cmd_k.execute(HOST, START, [CoopWatch.ROVER, GUEST])
	cmd_k.execute(HOST, SERVICE, [95, GUEST])
	var wrong_station_rob: int = gs_k.skill_xp("robotics", GUEST)
	_free_env(env_key)
	GameClock.elapsed_days = saved_days
	if not (bad_station is Dictionary and (bad_station as Dictionary).get("refused", false)):
		return "start_minigame with an unknown station must be refused, got %s." % [bad_station]
	if wrong_station_rob != 0:
		return "Start record for ROVER must not pay BRAM_BAY service_wheels, got %d." % wrong_station_rob

	return ""


# --- Review finding 2: SKIPPED (-1) rounds pay no helper XP and no effect ----

func test_skipped_round_pays_no_helper_xp_and_no_effect() -> String:
	var saved_days: float = GameClock.elapsed_days

	# 2a. Bench calibration with SKIPPED (-1) when game IS due: allowed() clamps -1 to 0 for RECORD_KEY,
	# but helper must get 0 XP, as_left matches plain, and start record is consumed.
	var env_plain: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_p: Node = env_plain["gs"]
	var id_p: String = gs_p.STEERING_ID
	gs_p.get_sensor(id_p)._rng.seed = 811
	gs_p.get_sensor(id_p).error = gs_p.get_sensor(id_p).mpe * 0.25
	gs_p.get_sensor(gs_p.get_sensor(id_p).calibrated_by).error = 0.0
	var plain_ans: Dictionary = env_plain["commands"].execute(HOST, BENCH, [id_p])
	_free_env(env_plain)

	var env_skip: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_s: Node = env_skip["gs"]
	var cmd_s: Node = env_skip["commands"]
	gs_s.player_places[HOST] = [ZonePresence.DOME, 0]
	gs_s.player_places[GUEST] = [ZonePresence.DOME, 0]
	var id_s: String = gs_s.STEERING_ID
	gs_s.get_sensor(id_s)._rng.seed = 811
	gs_s.get_sensor(id_s).error = gs_s.get_sensor(id_s).mpe * 0.25
	gs_s.get_sensor(gs_s.get_sensor(id_s).calibrated_by).error = 0.0
	cmd_s.execute(HOST, START, [CoopWatch.BENCH, GUEST])
	var skip_ans: Dictionary = cmd_s.execute(HOST, BENCH, [id_s, MinigameScore.SKIPPED, GUEST])
	var skip_cal: int = gs_s.skill_xp("calibration", GUEST)
	var skip_unc: int = gs_s.skill_xp("uncertainty", GUEST)
	# Also ensure negative score (-50) pays nothing and that the skipped round consumed the start record.
	cmd_s.execute(HOST, BENCH, [gs_s.HYGROMETER_ID, 95, GUEST])
	var after_consumed: int = gs_s.skill_xp("calibration", GUEST)
	_free_env(env_skip)
	if not skip_ans.has("as_left") or not is_equal_approx(float(skip_ans["as_left"]), float(plain_ans["as_left"])):
		GameClock.elapsed_days = saved_days
		return "Skipped bench round must produce plain as_left with no helper effect."
	if skip_cal != 0 or skip_unc != 0:
		GameClock.elapsed_days = saved_days
		return "Skipped (-1) bench round must pay 0 helper XP, got cal=%d unc=%d." % [skip_cal, skip_unc]
	if after_consumed != 0:
		GameClock.elapsed_days = saved_days
		return "Skipped round must consume its start record so a later unstarted round pays 0, got %d." % after_consumed

	# 2b. Wheel service (Torque to Spec) skipped (-1) pays 0 helper XP.
	var env_w: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_w: Node = env_w["gs"]
	var cmd_w: Node = env_w["commands"]
	var walk_w: Node = env_w["walkers"]
	gs_w.wheel_meters = gs_w.wheel_service_due_m() + 10.0
	gs_w.player_places[HOST] = [ZonePresence.FARM, 0]
	gs_w.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs_w.rover_transforms[gs_w.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walk_w.stand(GUEST, BAY_POS + Vector3(2.0, 0.0, 0.0))
	gs_w.update_quests([HOST, GUEST] as Array[String], true)
	cmd_w.execute(HOST, START, [CoopWatch.BRAM_BAY, GUEST])
	cmd_w.execute(HOST, SERVICE, [MinigameScore.SKIPPED, GUEST])
	var wheel_skip_rob: int = gs_w.skill_xp("robotics", GUEST)
	_free_env(env_w)
	if wheel_skip_rob != 0:
		GameClock.elapsed_days = saved_days
		return "Skipped (-1) service_wheels must pay 0 helper XP, got %d." % wheel_skip_rob

	# 2c. Relay spool seat (Thread the Spool) skipped (-1) pays 0 helper XP.
	var env_r: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs_r: Node = env_r["gs"]
	var cmd_r: Node = env_r["commands"]
	var walk_r: Node = env_r["walkers"]
	gs_r._add_spool(gs_r.dome_species_id)
	gs_r.player_places[HOST] = [ZonePresence.FARM, 0]
	gs_r.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs_r.rover_transforms[gs_r.ROVER] = Transform3D(Basis.IDENTITY, Vector3(30.0, 0.0, 10.0))
	walk_r.stand(GUEST, Vector3(32.0, 0.0, 10.0))
	gs_r.update_quests([HOST, GUEST] as Array[String], true)
	cmd_r.execute(HOST, START, [CoopWatch.RELAY, GUEST])
	cmd_r.execute(HOST, SEAT, [MinigameScore.SKIPPED, GUEST])
	var spool_skip_hus: int = gs_r.skill_xp("husbandry", GUEST)
	_free_env(env_r)
	GameClock.elapsed_days = saved_days
	if spool_skip_hus != 0:
		return "Skipped (-1) slot_spool_into_relay must pay 0 helper XP, got %d." % spool_skip_hus

	return ""


# --- Review finding 3: farm distance measured from player's position ---------

func test_farm_distance_measured_from_player_position_not_station() -> String:
	var saved_days: float = GameClock.elapsed_days
	var env: Dictionary = _env([HOST, GUEST, THIRD] as Array[String], true, false)
	var gs: Node = env["gs"]
	var cmd: Node = env["commands"]
	var walkers: Node = env["walkers"]
	var rovers: Node = env["rovers"]
	var watch: Node = env["watch"]
	var session: Node = env["session"]

	# Put the player far away from SatelliteRelay, with GUEST 3 m from player and THIRD at the relay station.
	var far_player := Vector3(45.0, 0.0, -25.0)
	var relay_station := Vector3(Terrain.RELAY.x, 0.0, Terrain.RELAY.y)
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs.player_places[THIRD] = [ZonePresence.FARM, 0]
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, far_player)
	walkers.stand(GUEST, far_player + Vector3(3.0, 0.0, 0.0))
	walkers.stand(THIRD, relay_station)

	var picked: String = MinigameHelper.find_helper(HOST, CoopWatch.RELAY, session, gs, walkers, rovers, watch)
	var near_ok: bool = MinigameHelper.host_allows(HOST, GUEST, CoopWatch.RELAY, session, gs, walkers, rovers, watch)
	var station_ok: bool = MinigameHelper.host_allows(HOST, THIRD, CoopWatch.RELAY, session, gs, walkers, rovers, watch)
	if picked != GUEST or not near_ok or station_ok:
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Thread the Spool must measure from player position, not relay station: picked='%s' near=%s station=%s." % [
			picked, str(near_ok), str(station_ok)]

	# End-to-end slot_spool_into_relay: THIRD (at station) is rejected; GUEST (near player) is paid.
	gs._add_spool(gs.dome_species_id)
	gs.update_quests([HOST, GUEST, THIRD] as Array[String], true)
	if not QuestEngine.has_minigame_step(gs, MinigameScore.THREAD_THE_SPOOL, "", HOST):
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Expected a_clean_line quest to open when a spool is held."
	var reject_station: Dictionary = cmd.execute(HOST, START, [CoopWatch.RELAY, THIRD])
	if reject_station.get("helper", "x") != "":
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Bystander at relay station far from player must not be recorded, got %s." % [reject_station]
	var accept_near: Dictionary = cmd.execute(HOST, START, [CoopWatch.RELAY, GUEST])
	if accept_near.get("helper", "") != GUEST:
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Helper near player must be recorded for Thread the Spool, got %s." % [accept_near]
	var seated: Variant = cmd.execute(HOST, SEAT, [95, GUEST])
	var host_hus: int = gs.skill_xp("husbandry", HOST)
	var guest_hus: int = gs.skill_xp("husbandry", GUEST)
	var third_hus: int = gs.skill_xp("husbandry", THIRD)
	_free_env(env)
	GameClock.elapsed_days = saved_days
	if not (seated is bool and seated) or host_hus <= 0:
		return "slot_spool_into_relay must succeed and pay player Husbandry XP."
	var expected: int = floori(float(host_hus) * MinigameHelper.HELPER_SHARE)
	if guest_hus != expected or third_hus != 0:
		return "Expected helper near player to get %d Husbandry XP and station bystander 0, got %d / %d." % [
			expected, guest_hus, third_hus]
	return ""


# --- Helpers for Wring the Blocks (missing_blocks P3 quest) ------------------

func _dig_blocks(gs: Node, count: int, player: String = HOST) -> void:
	var none: Dictionary[Vector2i, int] = {}
	var left: int = count
	for x: int in range(-40, 40):
		for z: int in range(-40, 40):
			var cell := Vector2i(x, z)
			if left <= 0 or gs.found_blocks.has(cell):
				continue
			if Terrain.dig_problem(cell, gs.dug, gs.world_seed, gs.stone_pieces) != "" or Terrain.dig_problem(cell, none, gs.world_seed, gs.stone_pieces) != "" or ReferenceBlock.at(gs.world_seed, cell).is_empty():
				continue
			var before: int = gs.found_blocks.size()
			gs.dig(Vector3i(cell.x, 0, cell.y), player)
			if gs.found_blocks.size() > before:
				left -= 1
	gs.update_quests([HOST, GUEST] as Array[String], false)


func _open_wring_step(env: Dictionary) -> void:
	var gs: Node = env["gs"]
	var cmd: Node = env["commands"]
	_dig_blocks(gs, 2, HOST)
	GameClock.elapsed_days = 1.0
	var week: Dictionary = preload("res://tests/helpers/no_first_week.gd").off()
	gs.update_quests([HOST, GUEST] as Array[String], true)
	preload("res://tests/helpers/no_first_week.gd").back(week)
	_dig_blocks(gs, 3, HOST)
	cmd.execute(HOST, CHECK, [gs.STEERING_ID])


# --- Review finding 4: Wring the Blocks practice has no helper ---------------

func test_wring_practice_disables_helper() -> String:
	var saved_days: float = GameClock.elapsed_days
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs: Node = env["gs"]
	var cmd: Node = env["commands"]
	var walkers: Node = env["walkers"]
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walkers.stand(GUEST, BAY_POS + Vector3(2.0, 0.0, 0.0))

	# Dig two blocks so a stack can be built, but do NOT open the missing_blocks stack step.
	_dig_blocks(gs, 2, HOST)
	if MainFarmScript.wring_counts_for_helper(gs, HOST):
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Wring the Blocks must not enable a helper when no quest step can accept the score."

	# Even if start_minigame was called, host build_block_stack without an open step forces SKIPPED and pays 0 XP.
	var stack: Dictionary = gs.block_stack_target(HOST)
	cmd.execute(HOST, START, [CoopWatch.ROVER, GUEST])
	var ans: Dictionary = cmd.execute(HOST, BUILD, [int(stack["target"]), 95, GUEST])
	var practice_earth: int = gs.skill_xp("earthworks", GUEST)
	if int(ans.get("score", 0)) != MinigameScore.SKIPPED or practice_earth != 0:
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Practice build_block_stack must stay SKIPPED and pay 0 helper XP, got %s / %d." % [ans, practice_earth]

	# WringTheBlocks UI with practice = true never widens or shows the helper hint.
	var wring: WringTheBlocks = WRING_SCENE.instantiate()
	_root().add_child(wring)
	var mode: int = MinigameSettings.Mode.STANDARD
	var ui_stack: Dictionary = { "target": GaugeSet.SIZES_TEN_THOUSANDTHS[0] + GaugeSet.SIZES_TEN_THOUSANDTHS[1], "tray": [0, 1] }
	wring.practice = false
	wring.helper_name = ""
	wring.play(0.2, mode, 123, ui_stack, "Stack")
	var plain_green: float = wring.green_half()
	var plain_mark: float = wring.mark_half()
	wring.skip()
	wring.practice = true
	wring.helper_name = "Sam"
	wring.play(0.2, mode, 123, ui_stack, "Stack")
	var prac_green: float = wring.green_half()
	var prac_mark: float = wring.mark_half()
	var prac_hint: String = (wring.get_node("%HintLabel") as Label).text
	wring.skip()
	wring.free()
	if not is_equal_approx(prac_green, plain_green) or not is_equal_approx(prac_mark, plain_mark):
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Practice WringTheBlocks must not widen green/mark for a helper."
	if "holds the standard steady" in prac_hint:
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Practice WringTheBlocks must not show helper hint, got: %s" % prac_hint

	# Once the missing_blocks stack step IS open, wring_counts_for_helper becomes true.
	_open_wring_step(env)
	var counts_now: bool = MainFarmScript.wring_counts_for_helper(gs, HOST)
	_free_env(env)
	GameClock.elapsed_days = saved_days
	if not counts_now:
		return "Wring the Blocks must enable a helper when an open quest step can accept the score."
	return ""


# --- Review finding 5: Wring the Blocks pays helper after quest update -------

func test_wring_the_blocks_pays_helper_earthworks_xp_after_quest_update() -> String:
	var saved_days: float = GameClock.elapsed_days
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs: Node = env["gs"]
	var cmd: Node = env["commands"]
	var walkers: Node = env["walkers"]
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	gs.rover_transforms[gs.ROVER] = Transform3D(Basis.IDENTITY, BAY_POS)
	walkers.stand(GUEST, BAY_POS + Vector3(2.0, 0.0, 0.0))

	_open_wring_step(env)
	if not QuestEngine.has_minigame_step(gs, MinigameScore.WRING_THE_BLOCKS, "", HOST):
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Expected missing_blocks stack step to be open."

	var stack: Dictionary = gs.block_stack_target(HOST)
	var host_before: int = gs.skill_xp("earthworks", HOST)
	var guest_before: int = gs.skill_xp("earthworks", GUEST)
	var lab_before: int = gs.lab_xp

	var started: Dictionary = cmd.execute(HOST, START, [CoopWatch.ROVER, GUEST])
	if started.get("helper", "") != GUEST:
		_free_env(env)
		GameClock.elapsed_days = saved_days
		return "Expected start_minigame to record GUEST at ROVER, got %s." % [started]
	var built: Dictionary = cmd.execute(HOST, BUILD, [int(stack["target"]), 95, GUEST])
	var host_gained: int = gs.skill_xp("earthworks", HOST) - host_before
	var guest_gained: int = gs.skill_xp("earthworks", GUEST) - guest_before
	var lab_after: int = gs.lab_xp
	_free_env(env)
	GameClock.elapsed_days = saved_days

	if int(built.get("score", -1)) != 95:
		return "Wring the Blocks must keep score 95 when stack step is open, got %s." % [built]
	if host_gained <= 0:
		return "Finishing missing_blocks must award Earthworks XP to player, got %d." % host_gained
	var expected_helper: int = floori(float(host_gained) * MinigameHelper.HELPER_SHARE)
	if guest_gained != expected_helper:
		return "Wring the Blocks helper must receive floor(25%%) of Earthworks XP (%d), got %d (player gained %d)." % [
			expected_helper, guest_gained, host_gained]
	if lab_after != lab_before:
		return "Wring the Blocks helper must not alter lab XP (%d vs %d)." % [lab_after, lab_before]
	return ""


# --- Review finding 6: unrelated skill XP during bench time does not leak ----

func test_unrelated_skill_xp_during_bench_does_not_leak_to_helper() -> String:
	var saved_days: float = GameClock.elapsed_days
	var env: Dictionary = _env([HOST, GUEST] as Array[String], true, false)
	var gs: Node = env["gs"]
	var cmd: Node = env["commands"]
	gs.player_places[HOST] = [ZonePresence.DOME, 0]
	gs.player_places[GUEST] = [ZonePresence.DOME, 0]
	var id: String = gs.STEERING_ID
	var sensor: DriftingSensor = gs.get_sensor(id)
	sensor._rng.seed = 811
	sensor.error = sensor.mpe * 0.25
	gs.get_sensor(sensor.calibrated_by).error = 0.0

	# Simulate a scheduled robot card firing during calibrate_at_bench's bench-time clock advance.
	var robot_fired: Array[bool] = [false]
	var on_tick: Callable = func(_delta: float) -> void:
		if not robot_fired[0]:
			robot_fired[0] = true
			gs.give_skill_xp("robotics", 40, HOST)
	GameClock.time_advanced.connect(on_tick)
	cmd.execute(HOST, START, [CoopWatch.BENCH, GUEST])
	var ans: Dictionary = cmd.execute(HOST, BENCH, [id, 95, GUEST])
	GameClock.time_advanced.disconnect(on_tick)

	var host_cal: int = gs.skill_xp("calibration", HOST)
	var host_unc: int = gs.skill_xp("uncertainty", HOST)
	var host_rob: int = gs.skill_xp("robotics", HOST)
	var guest_cal: int = gs.skill_xp("calibration", GUEST)
	var guest_unc: int = gs.skill_xp("uncertainty", GUEST)
	var guest_rob: int = gs.skill_xp("robotics", GUEST)
	_free_env(env)
	GameClock.elapsed_days = saved_days

	if not ans.has("as_left") or not robot_fired[0] or host_rob != 40:
		return "Expected bench time advance to trigger simulated Robotics XP (fired=%s, host_rob=%d)." % [
			str(robot_fired[0]), host_rob]
	if guest_rob != 0:
		return "Scheduled Robotics XP during bench time must not leak to helper, got %d." % guest_rob
	if guest_cal != floori(float(host_cal) * MinigameHelper.HELPER_SHARE) or guest_unc != floori(float(host_unc) * MinigameHelper.HELPER_SHARE):
		return "Helper must still receive Calibration/Uncertainty XP share: got cal=%d unc=%d (player cal=%d unc=%d)." % [
			guest_cal, guest_unc, host_cal, host_unc]

	# Also verify skills_for_action maps each of the four mini-game actions to its own skill(s).
	if MinigameHelper.skills_for_action(BENCH) != (["calibration", "uncertainty"] as Array[String]) \
			or MinigameHelper.skills_for_action(SEAT) != (["husbandry"] as Array[String]) \
			or MinigameHelper.skills_for_action(SERVICE) != (["robotics"] as Array[String]) \
			or MinigameHelper.skills_for_action(BUILD) != (["earthworks"] as Array[String]):
		return "skills_for_action returned unexpected skill sets."
	return ""
