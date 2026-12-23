extends "res://tests/coop_net.gd"
## Slice 507: Burrow End in co-op: the host's hatch, sale and letter reach a guest, and one who joins late.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const CURLY: String = "curlyhair"

var _host_end: Node
var _host_sync: Node
var _syncs: Array[Node] = []
var _walkers: Array[Node] = []
var _stopped: Array[String] = []
var _now: int = 0


func _both(done: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 3000
	var ok: bool = false
	while not ok and Time.get_ticks_msec() < deadline:
		FarmCommands.guest = false
		_host_end.poll()
		for end: Node in _sessions:
			if end != _host_end:
				FarmCommands.guest = true
				end.poll()
		FarmCommands.guest = false
		ok = done.call()
		OS.delay_msec(1)
	return ok


func _watch(end: Node) -> Node:
	var sync: Node = SyncScript.new()
	var farm: GameStateScript = end.commands.state
	sync.start(end, farm)
	sync.stopped.connect(func(msg: String) -> void: _stopped.append(msg))
	_syncs.append(sync)
	var walkers: Node = WalkersScript.new()
	walkers.start(end, farm, null)
	farm.walkers_node = walkers
	end.commands.walkers = walkers
	_walkers.append(walkers)
	return sync


func _join() -> Node:
	var end: Node = _session()
	var sync: Node = _watch(end)
	end.join(LOCAL, _host_end.port())
	return end if _both(func() -> bool: return sync.has_farm()) else null


## The host's farm on its first flare night, so that Kestrel is there to buy.
func _play(body: Callable) -> String:
	var held_guest: bool = FarmCommands.guest
	var held_day: float = GameClock.elapsed_days
	var held_paused: bool = GameClock.paused
	var held_waits: bool = GameClock.morning_waits
	var held_players: Array[String] = CoopSession.players.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)),
		DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0) + 1.0)
	GameClock.morning_waits = false
	GameClock.paused = true
	FarmCommands.guest = false
	_host_end = _host()
	_host_sync = _watch(_host_end)
	var farm: GameStateScript = _host_end.commands.state
	farm.set_world_seed(507)
	farm.reset_credibility()
	var guest: Node = _join()
	var problem: String = "Guest failed to join: %s" % [_stopped]
	if guest != null:
		CoopSession.players.assign(_host_end.players)
		var res: Variant = body.call(farm, guest)
		problem = res if res is String else "Test stopped early."
	for node: Node in _walkers + _syncs:
		node.free()
	_walkers.clear()
	_syncs.clear()
	_stopped.clear()
	problem = _finish(problem)
	CoopSession.players.assign(held_players)
	FarmCommands.guest = held_guest
	GameClock.elapsed_days = held_day
	GameClock.paused = held_paused
	GameClock.morning_waits = held_waits
	return problem


## Sends what changed. True once the guest's book is the host's.
func _sent(farm: GameStateScript, copy: GameStateScript) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.burrow_end_state == farm.burrow_end_state and copy.lab_xp == farm.lab_xp)


## A sac that is due now, in a tank that reads true.
func _hatch(farm: GameStateScript) -> void:
	var band: Array[float] = Pairing.band_for(CURLY, Pairing.HUMIDITY)
	farm.get_sensor(GameState.HYGROMETER_ID).error = 0.0
	farm.pairing_state.merge({ "stage": Pairing.SAC, "parents": [CURLY], "with_temp": false,
		"set_humidity_pct": (band[0] + band[1]) / 2.0, "started": GameClock.elapsed_days - Pairing.num("hatch_days") }, true)
	Pairing.tick(farm, 0.01, Pairing.errors(farm))


func _from_taddy(farm: GameStateScript) -> int:
	return farm.letters.filter(func(row: Dictionary) -> bool: return row["who"] == "Taddy Marrow").size()


func test_the_book_and_the_letter_reach_every_guest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var told: Array[int] = []
		copy.burrow_end_changed.connect(func() -> void: told.append(1))
		_hatch(farm)
		if farm.burrow_end_state["hatched"] != [CURLY]:
			return "Setup: the host's clutch must hatch: %s." % farm.pairing_state
		if not _sent(farm, copy) or told.size() != 1:
			return "The hatch did not reach the guest, told once: %s, told %d. %s" % [copy.burrow_end_state, told.size(), _stopped]
		var count: int = Pairing.sling_count(farm)
		if farm.sell_slings() != "" or count < 1 or farm.burrow_end_state["sold"] != count:
			return "Setup: the host's sale must go through: %s." % farm.burrow_end_state
		farm.lab_xp = farm.xp_for_level(20)
		if not _sent(farm, copy) or told.size() != 2:
			return "The sale did not reach the guest, told once: %s, told %d." % [copy.burrow_end_state, told.size()]
		# All the letter waits for is there now, but the morning is the host's.
		var before: Dictionary = copy.burrow_end_state.duplicate(true)
		var lines: int = copy.phone_count
		var day: int = GameClock.get_day_index() + 1
		FarmCommands.guest = true
		BurrowCase.dawn(copy, day)
		FarmCommands.guest = false
		if copy.burrow_end_state != before or copy.phone_count != lines or told.size() != 2:
			return "The guest's own dawn wrote something: %s." % copy.burrow_end_state
		GameClock.elapsed_days = float(day - 1)
		farm._on_day_started(day)
		if farm.burrow_end_state != { "stage": "letter", "day": day, "hatched": [CURLY], "sold": count }:
			return "Setup: the host's letter must come: %s." % farm.burrow_end_state
		if not _sent(farm, copy) or told.size() != 3 or copy.burrow_end_stage != "letter":
			return "The letter did not reach the guest, told once: %s, told %d." % [copy.burrow_end_state, told.size()]
		if _from_taddy(farm) != 1 or _from_taddy(copy) != 1:
			return "The letter stands once in each list: %d and %d." % [_from_taddy(farm), _from_taddy(copy)]
		var late: Node = _join()
		if late == null:
			return "The late guest did not join: %s" % [_stopped]
		var late_farm: GameStateScript = late.commands.state
		if late_farm.burrow_end_state != farm.burrow_end_state or _from_taddy(late_farm) != 1:
			return "The late guest has another book: %s, %d letters." % [late_farm.burrow_end_state, _from_taddy(late_farm)]
		return "")
