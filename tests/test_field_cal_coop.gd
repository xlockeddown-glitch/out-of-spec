extends "res://tests/coop_net.gd"
## Slice 231: field calibration (218) and rover battery and fuel between a host and a guest
## over a real connection on this machine. Both ends share this process, so each is polled with
## FarmCommands.guest saying what its own machine would say.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const RoversScript: GDScript = preload("res://scripts/autoload/CoopRovers.gd")
const ICE: String = "ice_caves"
const WINDOW_QUEST: String = "window_dressing"
const LARDER_QUEST: String = "larder"
const STEP: Dictionary = { "check": "field_calibrated", "before_window": "phobos" }

var _host_end: Node
var _guest_end: Node
var _host_sync: Node
var _now: int = 0
var _stopped: Array[String] = []
## Empty, or [the host's day, the guest's day]: each end then keeps its own clock while polled.
var _clocks: Array[float] = []


## Polls the host as a host and the guest as a guest until `done`.
func _both(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	var held: bool = FarmCommands.guest
	var day: float = GameClock.elapsed_days
	var ok: bool = false
	while not ok and Time.get_ticks_msec() < deadline:
		FarmCommands.guest = false
		_poll_on_its_clock(_host_end, 0)
		FarmCommands.guest = true
		_poll_on_its_clock(_guest_end, 1)
		ok = done.call()
		OS.delay_msec(1)
	FarmCommands.guest = held
	if not _clocks.is_empty():
		GameClock.elapsed_days = day
	return ok


## Polls one end with its own day in the one GameClock, and keeps what the poll left there.
func _poll_on_its_clock(end: Node, which: int) -> void:
	if not _clocks.is_empty():
		GameClock.elapsed_days = _clocks[which]
	end.poll()
	if not _clocks.is_empty():
		_clocks[which] = GameClock.elapsed_days


## The host sends its farm, and the guest takes it (`done` says it has).
func _synced(done: Callable) -> bool:
	_now += 1000000
	FarmCommands.guest = false
	_host_sync.tick(_now)
	return _both(done)


## A command the guest presses, which the host runs.
func _guest_does(action: StringName, arguments: Array = []) -> Variant:
	var held: bool = FarmCommands.guest
	FarmCommands.guest = true
	var got: Array = _request(_guest_end, action, arguments)
	var answered: bool = _both(func() -> bool: return not got.is_empty())
	FarmCommands.guest = held
	return got[0] if answered else "No answer to %s." % action


## `setup` readies the host's farm before the guest joins; `body` gets the host's farm, the
## guest's and the guest's id, and runs as the host unless it says otherwise.
func _play(setup: Callable, body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_day: float = GameClock.elapsed_days
	var held_speed: float = GameClock.seconds_per_day
	var held_paused: bool = GameClock.paused
	var held_open: bool = SaveGame.farm_open
	var held_players: Array[String] = CoopSession.players.duplicate()
	var table: Dictionary = DataManager._records[&"quests"]
	var shipped: Dictionary = table["quests"]
	table["quests"] = { StringName(WINDOW_QUEST): shipped[StringName(WINDOW_QUEST)], StringName(LARDER_QUEST): shipped[StringName(LARDER_QUEST)],
			StringName(GameState.WILDLIFE_SURVEY_QUEST): shipped[StringName(GameState.WILDLIFE_SURVEY_QUEST)] }
	# Just after a Phobos window, so the next start is hours off.
	GameClock.elapsed_days = float(Shuttle.next_window("phobos", 0.0)["start"]) + 0.1
	_stopped.clear()
	_clocks.clear()
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = SyncScript.new()
	_host_sync.start(_host_end, _host_end.commands.state)
	var gs: GameStateScript = _host_end.commands.state
	gs.set_world_seed(231)
	gs.reset_credibility()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	setup.call(gs)
	FarmCommands.guest = true
	_guest_end = _session()
	var guest_sync: Node = SyncScript.new()
	guest_sync.start(_guest_end, _guest_end.commands.state)
	guest_sync.stopped.connect(func(text: String) -> void: _stopped.append(text))
	_guest_end.join(LOCAL, _host_end.port())
	var problem: String = "The guest got no farm: %s" % [_stopped]
	if _both(func() -> bool: return guest_sync.has_farm()):
		CoopSession.players.assign(_host_end.players)
		FarmCommands.guest = false
		var out: Variant = body.call(gs, _guest_end.commands.state, _guest_end.commands.state.local_player_id)
		problem = out if out is String else "The test stopped early."
		# A body that returned early may have left the ends on separate clocks.
		_clocks.clear()
		if problem == "" and not _stopped.is_empty():
			problem = "The guest dropped: %s" % [_stopped]
	problem = _finish(problem)
	_host_sync.free()
	guest_sync.free()
	table["quests"] = shipped
	CoopWalkers.out.clear()
	CoopSession.players.assign(held_players)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.seconds_per_day = held_speed
	GameClock.paused = held_paused
	SaveGame.farm_open = held_open
	return problem


func _passes(farm: GameStateScript, who: String) -> bool:
	return QuestEngine.check_value(farm, STEP, [], who) == 1


func test_a_guest_s_zone_calibration_is_field_calibration_until_a_window() -> String:
	var setup: Callable = func(gs: GameStateScript) -> void:
		gs.lab_xp = gs.xp_for_level(12)
		gs._count_quest_action(gs.local_player_id, gs.REACHED_PREFIX + Shuttle.PHOBOS)
		gs.update_quests()
	return _play(setup, func(gs: GameStateScript, copy: GameStateScript, gid: String) -> String:
		if not gs.quest_state.has(WINDOW_QUEST) or QuestEngine.is_done(gs, WINDOW_QUEST):
			return "Setup: Window Dressing must be open."
		var id: String = ""
		for unit: String in gs.bench_unit_ids():
			if gs.bench_problem(unit, gid) == "":
				id = unit
				break
		if id == "":
			return "Setup: no bench unit the guest can calibrate."
		gs.player_places[gid] = [ICE, 1]
		var answer: Variant = _guest_does(&"calibrate_at_bench", [id])
		if not answer is Dictionary or answer.is_empty() or answer.get("refused", false):
			return "The guest's calibration did not run: %s" % [answer]
		if gs.field_calibrations.get(gid, {}).get(ICE, {}).get("depth") != 1 or gs.field_calibrations.has(gs.local_player_id):
			return "The host did not record it for the guest: %s" % [gs.field_calibrations]
		if not QuestEngine.is_done(gs, WINDOW_QUEST):
			return "The quest is not done on the host."
		if not _both(func() -> bool: return QuestEngine.is_done(copy, WINDOW_QUEST) and _passes(copy, gid) and copy.field_calibrations == gs.field_calibrations):
			return "The guest's copy does not agree: %s" % [copy.field_calibrations]
		var fresh_day: float = GameClock.elapsed_days
		var window: float = float(Shuttle.next_window("phobos", fresh_day)["start"])
		# The host's clock moves to the window; the guest's stays where it was.
		_clocks.assign([window, fresh_day])
		GameClock.elapsed_days = _clocks[0]
		if _passes(gs, gid):
			return "Still fresh on the host after a window started."
		GameClock.elapsed_days = _clocks[1]
		if not _passes(copy, gid):
			return "Setup: on its own clock the guest's record must still be fresh."
		_now += 1000000
		GameClock.elapsed_days = _clocks[0]
		_host_sync.tick(_now)
		if not _both(func() -> bool: return _clocks[1] >= window):
			return "The host's clock did not reach the guest."
		if _clocks[0] != window:
			return "The host's clock moved: %s" % [_clocks]
		GameClock.elapsed_days = _clocks[1]
		_clocks.clear()
		if _passes(copy, gid) or copy.field_calibrations != gs.field_calibrations:
			return "The guest's record must be kept and be stale: %s" % [copy.field_calibrations]
		return "" if QuestEngine.is_done(copy, WINDOW_QUEST) else "A done quest must stay done.")


func test_a_guest_finishes_the_larder_wing_quest() -> String:
	var setup: Callable = func(gs: GameStateScript) -> void:
		gs.lab_xp = gs.xp_for_level(60)
		gs.update_quests()
		for i: int in GameState.LARDER_COLONY_SIZE:
			gs._add_spool(&"orbital_silk_spinner", false)
		gs.hygrometer.error = 0.0
		if gs.is_in_service(GameState.THERMOMETER_ID):
			gs.get_sensor(GameState.THERMOMETER_ID).error = 0.0
		gs.update_quests()
		gs.larder_crate()
		gs.update_quests()
		# The scale is in service once the wildlife survey is on the books.
		gs.quest_state[GameState.WILDLIFE_SURVEY_QUEST] = {
			"accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1,
		}
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			var reference: DriftingSensor = gs.get_sensor(GameState.LARDER_REFERENCE_KINDS[instrument][0])
			gs.owned_standards.get_or_add(reference.calibrated_by, GameClock.get_day_index())
			if not gs.certificates.has(reference.calibrated_by):
				gs._issue_certificate(reference.calibrated_by, GameClock.get_day_index(), null, 0.0, false, "the maker", "MKR")
			reference.last_cal_day = GameClock.get_day_index()
			reference.cal_due_day = GameClock.get_day_index()
	return _play(setup, func(gs: GameStateScript, copy: GameStateScript, gid: String) -> String:
		if gs.larder_state["crate"] != "sealed":
			return "Setup: the crate is %s." % gs.larder_state["crate"]
		(gs.action_counts.get_or_add(gid, {}) as Dictionary)["reached_phobos"] = { "count": 1, "xp": 0 }
		gs._set_place(gid, Shuttle.PHOBOS, 0)
		var xp: int = gs.lab_xp
		var credits: int = gs.credits
		var steps: Array = [[&"enter_phobos_deep", []], [&"larder_dock", []], [&"larder_wing_presence", [true]]]
		for instrument: String in GameState.LARDER_INSTRUMENTS:
			steps.append([&"larder_calibrate", [instrument]])
		steps.append([&"larder_release", []])
		for step: Array in steps:
			if QuestEngine.is_done(gs, LARDER_QUEST):
				return "Done too early, before %s." % step[0]
			var answer: Variant = _guest_does(step[0], step[1])
			if not answer is String or answer != "":
				return "%s %s answered '%s'." % [step[0], step[1], answer]
		if not QuestEngine.is_done(gs, LARDER_QUEST) or gs.credits != credits + 1500 or gs.lab_xp < xp + 13840:
			return "The host did not complete and pay it: %s" % [gs.quest_state.get(LARDER_QUEST)]
		if gs.field_calibrations.get(gid, {}).get(Shuttle.PHOBOS, {}).get("depth") != PhobosDepth.DEPTH or gs.field_calibrations.has(gs.local_player_id):
			return "The wing calibrations must be the guest's field record: %s" % [gs.field_calibrations]
		if not _both(func() -> bool: return QuestEngine.is_done(copy, LARDER_QUEST) and copy.credits == gs.credits and _passes(copy, gid) and copy.lab_xp == gs.lab_xp and copy.field_calibrations == gs.field_calibrations and copy.larder_state == gs.larder_state):
			return "The guest's copy does not agree: %s %s %s" % [copy.quest_state.get(LARDER_QUEST), copy.field_calibrations, copy.larder_state]
		return "")


func test_a_mid_session_farm_replaces_the_guest_s_field_calibrations() -> String:
	var setup: Callable = func(gs: GameStateScript) -> void:
		FieldCalibration.note(gs.field_calibrations, gs.local_player_id, ICE, 1, 0.5)
	return _play(setup, func(gs: GameStateScript, copy: GameStateScript, gid: String) -> String:
		if copy.field_calibrations != gs.field_calibrations or copy.field_calibrations.is_empty():
			return "Setup: joining brought %s." % [copy.field_calibrations]
		# The host moves on, and the guest holds a record the host never had.
		FieldCalibration.note(gs.field_calibrations, gs.local_player_id, ICE, 2, GameClock.elapsed_days)
		FieldCalibration.note(gs.field_calibrations, gid, "lava_tubes", 0, GameClock.elapsed_days)
		FieldCalibration.note(copy.field_calibrations, gid, ICE, 0, GameClock.elapsed_days)
		if not _synced(func() -> bool: return copy.field_calibrations == gs.field_calibrations):
			return "The guest has %s, the host %s." % [copy.field_calibrations, gs.field_calibrations]
		gs.credits += 1
		if not _synced(func() -> bool: return copy.credits == gs.credits):
			return "The next farm did not come."
		if copy.field_calibrations != gs.field_calibrations or not _passes(copy, gid):
			return "An unrelated update lost the records: %s" % [copy.field_calibrations]
		gs.field_calibrations.clear()
		return "" if _synced(func() -> bool: return copy.field_calibrations.is_empty()) else "The guest kept records the host dropped.")


func test_a_guest_s_drained_battery_is_full_after_the_day_rollover() -> String:
	return _play(func(_gs: GameStateScript) -> void: pass, func(gs: GameStateScript, copy: GameStateScript, gid: String) -> String:
		var rover: String = gs.rover_for(gid)
		if rover == "" or gs.rover_charge(rover) != 1.0 or copy.rover_charge(rover) != 1.0:
			return "Setup: the guest's rover '%s' must start full on both ends." % rover
		var heard: Array[int] = [0]
		copy.battery_changed.connect(func() -> void: heard[0] += 1)
		gs.add_rover_usage(1.0e5, gid, rover)
		if gs.rover_charge(rover) != 0.0:
			return "Setup: the host's pack is at %s." % gs.rover_charge(rover)
		if not _synced(func() -> bool: return copy.rover_charge(rover) == 0.0):
			return "The drain did not reach the guest."
		var drained_heard: int = heard[0]
		GameClock.elapsed_days += 1.0
		gs._on_day_started(GameClock.get_day_index())
		if gs.rover_charge(rover) != 1.0:
			return "The host's rollover left the pack at %s." % gs.rover_charge(rover)
		if not _synced(func() -> bool: return copy.rover_charge(rover) == 1.0):
			return "The guest's pack is still at %s after the rollover." % copy.rover_charge(rover)
		if gs.rover_fuel_liters(rover) != 0.0 or copy.rover_fuel_liters(rover) != 0.0:
			return "The overnight charge must leave the guest's tank empty on both ends."
		if drained_heard != 1 or heard[0] != 2:
			return "The guest's phone must hear the drain and the recharge once each, heard %d then %d." % [drained_heard, heard[0]]
		return "")


func test_a_guest_s_driving_drains_the_battery_on_both_ends() -> String:
	return _play(func(_gs: GameStateScript) -> void: pass, func(gs: GameStateScript, copy: GameStateScript, gid: String) -> String:
		var rover: String = gs.rover_for(gid)
		if rover == "" or gs.rover_charge(rover) != 1.0 or not _synced(func() -> bool: return copy.rover_transforms.has(rover)):
			return "Setup: the guest's rover '%s' must be full and on both ends." % rover
		var mine: Node = RoversScript.new()
		mine.start(_host_end, gs)
		var theirs: Node = RoversScript.new()
		FarmCommands.guest = true
		theirs.start(_guest_end, copy)
		FarmCommands.guest = false
		# The guest may take the wheel once the host has said who has it.
		mine.tick(Time.get_ticks_msec())
		if not _both(func() -> bool: return theirs._told_driver.has(rover)):
			mine.free()
			theirs.free()
			return "Setup: the host never told the guest who has the wheel."
		FarmCommands.guest = true
		var to: Transform3D = copy.rover_transforms[rover].translated(Vector3(10.0, 0.0, 0.0))
		var may: bool = theirs.moves_here(rover, true)
		theirs.moved(rover, to, 3.0, true)
		FarmCommands.guest = false
		var arrived: bool = _both(func() -> bool: return mine.driver(rover) == gid)
		var charge: float = gs.rover_charge(rover)
		var liters: float = gs.rover_fuel_liters(rover)
		var problem: String = ""
		if not may or not arrived:
			problem = "Setup: the host did not take the guest's drive."
		elif not is_equal_approx(charge, 1.0 - 10.0 / 5000.0):
			problem = "The guest's 10 m must drain the host's pack, got %f." % charge
		elif not is_equal_approx(liters, RoverFuel.TANK_L - 0.04 / gs.storm_range_factor()):
			problem = "The guest's 10 m must drain fuel at the weather-adjusted rate."
		elif not _synced(func() -> bool: return is_equal_approx(copy.rover_charge(rover), charge)):
			problem = "The guest's pack is at %f, the host's at %f." % [copy.rover_charge(rover), charge]
		elif not is_equal_approx(copy.rover_fuel_liters(rover), liters):
			problem = "The guest must see the host's fuel after driving."
		mine.free()
		theirs.free()
		return problem)
