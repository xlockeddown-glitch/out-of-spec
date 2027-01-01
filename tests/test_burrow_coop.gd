extends "res://tests/coop_net.gd"
## Slice 507: Burrow End in co-op: the host's hatch, sale and letter reach a guest, and one who joins late.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const WalkersScript: GDScript = preload("res://scripts/autoload/CoopWalkers.gd")
const CURLY: String = "curlyhair"
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const BookTest = preload("res://tests/test_burrow_book.gd")
const PaperTest = preload("res://tests/test_burrow_paper.gd")

var _later: int = 0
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


## Sends the farm. True once these guests have the host's side quests, as a player sees the page before pressing.
func _see(ends: Array) -> bool:
	var farm: Node = _host_end.commands.state
	_host_sync.send_farm()
	return _both(func() -> bool: return ends.all(func(end: Node) -> bool: return end.commands.state.side_state == farm.side_state))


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


func _id(end: Node) -> String:
	return (end.commands.state as GameStateScript).local_player_id


func _host_walkers() -> Node:
	return _host_end.commands.walkers


func _walk(who: String, at: Vector2) -> void:
	_host_walkers().stand(who, Vector3(at.x, Terrain.height(at, _host_end.commands.state.dug), at.y))


## A test asks faster than a player: every link's token bucket is filled before each request.
func _refill() -> void:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)


## A request on a refilled link.
func _send(end: Node, action: StringName, args: Array) -> Array:
	_refill()
	return _request(end, action, args)


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	var held: bool = FarmCommands.guest
	FarmCommands.guest = end != _host_end
	var got: Array = _send(end, action, args)
	FarmCommands.guest = held
	return got[0] if _both(func() -> bool: return not got.is_empty()) else null


func _say(end: Node, cell: Vector2i) -> void:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(cell)
	_host_walkers().area_walked(_id(end), [at.x, at.y, at.z, 0.0, 0.0, BurrowEnd.ID], Time.get_ticks_msec())


func _inside(end: Node) -> bool:
	return _host_walkers().is_in_area(_id(end), BurrowEnd.ID)


## Through the door as a guest does it: a pass, then a first pose inside.
func _enter(end: Node) -> bool:
	_walk(_id(end), BurrowCase.HATCH_AT)
	_ask(end, &"burrow_step", ["enter"])
	_say(end, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
	return _inside(end)


## A guest walks on to `station`, with time enough for the way.
func _go(end: Node, station: String) -> void:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[station])
	_later += 600000
	_host_walkers().area_walked(_id(end), [at.x, at.y, at.z, 0.0, 0.0, BurrowEnd.ID], Time.get_ticks_msec() + _later)


func _refused(answer: Variant, key: String) -> bool:
	return answer is Dictionary and not answer.get("ok", true) and answer.get("line") == BurrowCase.line(key)


func test_a_guest_buries_and_the_host_reads() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.burrow_end_state = SoilTest.new()._book("open")
		if not _enter(guest):
			return "Setup: the guest must get in."
		_go(guest, "bench")
		var buried: Variant = _ask(guest, &"burrow_probe", ["bury", 0, 10, 0])
		if not (buried is Dictionary and buried.get("ok", false)) or not _sent(farm, copy) \
				or copy.burrow_end_state["probes"][0].get("depth") != 10:
			return "Both should see the lead the guest buried: %s, %s." % [buried, copy.burrow_end_state]
		GameClock.elapsed_days += 1.0
		var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS["bench"])
		_host_walkers().area_moved(BurrowEnd.ID, at, 0.0, 0.0)
		var read: Variant = _ask(_host_end, &"burrow_probe", ["read", 0, 0, 0])
		if not (read is Dictionary and read.get("ok", false)) or not _sent(farm, copy) \
				or not copy.burrow_end_state["records"].has("10"):
			return "Both should see the reading the host took: %s, %s." % [read, copy.burrow_end_state]
		return "")


func test_the_same_wrong_bed_twice_at_once_costs_one_hour() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.burrow_end_state = SoilTest.new()._book("probes")
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		for end: Node in [guest, other]:
			if not _enter(end):
				return "Setup: both guests must get in."
			_go(end, "bays")
		# Two friends in the same frame, then one friend's double press.
		# The guest's own game holds the second press back. Sent again after the answer, the host says it is there.
		var same: String = BurrowCase.line("bed/same")
		for press: Array in [[guest, other, ["curlyhair", 5, 0, 24], same], [guest, guest, ["mexican_redknee", 5, 0, 25], FarmCommands.WAITING_TEXT]]:
			var before: float = GameClock.elapsed_days
			FarmCommands.guest = true
			var one: Array = _send(press[0], &"burrow_bed", press[2])
			var two: Array = _send(press[1], &"burrow_bed", press[2])
			FarmCommands.guest = false
			if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
				return "An answer is missing: %s, %s." % [one, two]
			var said: Array = [WellUI.said_by(one[0]), WellUI.said_by(two[0])]
			if not BurrowCase.line("bed/shallow") in said or not press[3] in said:
				return "One is dug and one is refused: %s." % [said]
			if not _refused(_ask(press[1], &"burrow_bed", press[2]), "bed/same"):
				return "The same bed sent once more should be there already."
			if absf(GameClock.elapsed_days - before - 1.0 / 24.0) > 1e-9:
				return "Twice the same wrong bed cost %s h." % ((GameClock.elapsed_days - before) * 24.0)
		return "")


## The friend's bury is on the host, but not on the guest's page yet.
func test_a_friends_bury_not_seen_yet_is_not_moved() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.burrow_end_state = SoilTest.new()._book("met")
		if not _enter(guest) or not _sent(farm, copy):
			return "Setup: the guest must get in."
		_go(guest, "bench")
		var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS["bench"])
		_host_walkers().area_moved(BurrowEnd.ID, at, 0.0, 0.0)
		var theirs: Variant = _ask(_host_end, &"burrow_probe", ["bury", 0, 40, 0])
		if not (theirs is Dictionary and theirs["ok"]) or not copy.burrow_end_state["probes"][0].is_empty():
			return "Setup: buried, and the guest does not know: %s, %s." % [theirs, copy.burrow_end_state]
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		var press: Array = ["bury", 0, 20, BurrowSoil.depth_of(copy.burrow_end_state["probes"][0])]
		if not _refused(_ask(guest, &"burrow_probe", press), "probe/changed") or farm.burrow_end_state != before:
			return "The unseen lead was moved: %s." % farm.burrow_end_state
		for strange: Variant in [-40, 1 << 62, "40", 40.0, null]:
			var answer: Variant = _ask(guest, &"burrow_probe", ["bury", 0, 20, strange])
			if (answer is Dictionary and answer.get("ok", false)) or farm.burrow_end_state != before:
				return "%s was taken for a depth: %s." % [strange, answer]
		if not _sent(farm, copy):
			return "The friend's lead did not reach the guest."
		press[3] = BurrowSoil.depth_of(copy.burrow_end_state["probes"][0])
		var moved: Variant = _ask(guest, &"burrow_probe", press)
		return "" if press[3] == 40 and moved is Dictionary and moved["ok"] and farm.burrow_end_state["probes"][0]["depth"] == 20 \
			else "Seen, it can be moved: %s." % [moved])


func test_two_guests_on_one_lead_at_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.burrow_end_state = SoilTest.new()._book("met")
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		for end: Node in [guest, other]:
			if not _enter(end):
				return "Setup: both guests must get in."
			_go(end, "bench")
		var probes: Array = farm.burrow_end_state["probes"]
		var records: Dictionary = farm.burrow_end_state["records"]
		for job: Array in [["read", 0, 0, 0], ["bury", 0, 40, 30]]:
			probes[0] = { "depth": 30, "from": GameClock.elapsed_days - 1.0 }
			records.clear()
			FarmCommands.guest = true
			_refill()
			var one: Array = _request(guest, &"burrow_probe", job)
			_refill()
			var two: Array = _request(other, &"burrow_probe", ["read", 0, 0, 0])
			FarmCommands.guest = false
			if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
				return "An answer is missing: %s, %s." % [one, two]
			var said: String = "%s, %s, %s" % [one, two, farm.burrow_end_state]
			if job[0] == "read":
				if one[0]["ok"] == two[0]["ok"] or not (_refused(one[0], "probe/empty") or _refused(two[0], "probe/empty")) \
						or records.keys() != ["30"] or not probes[0].is_empty():
					return "One reads the lead and one finds it out: %s" % said
				continue
			# The bury first: the read has a day to wait. The read first: the lead is not where the other saw it.
			if one[0]["ok"]:
				if probes[0] != { "depth": 40, "from": GameClock.elapsed_days } or not records.is_empty() \
						or two[0]["ok"] or two[0]["line"] != BurrowCase.line("probe/wait") % 24:
					return "After the move the read must wait: %s" % said
			elif not _refused(one[0], "probe/changed") or not two[0]["ok"] or records.keys() != ["30"] or not probes[0].is_empty():
				return "After the read the move is refused: %s" % said
		return "" if _sent(farm, guest.commands.state) and _sent(farm, other.commands.state) else "Both guests should have the host's book.")


## Slice 516a: the one who pressed, the host and a third player each hear a push once, whoever pressed.
func test_everybody_hears_one_trowel_for_one_push() -> String:
	var held: Dictionary = GameState.burrow_end_state
	var sets: Array[BurrowSounds] = []
	var problem: String = _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.burrow_end_state = SoilTest.new()._book("probes")
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		for end: Node in [guest, other]:
			if not _enter(end):
				return "Setup: both guests must get in."
		if not _sent(farm, guest.commands.state) or not _sent(farm, other.commands.state):
			return "Setup: both guests should have the book."
		var heard: Array[int] = [0, 0, 0]
		var farms: Array[GameStateScript] = [farm, guest.commands.state, other.commands.state]
		for i: int in farms.size():
			sets.append(_ears(farms[i], func() -> void: heard[i] += 1))
		# A bed by a guest, a lead by the other guest, a bed by the host. All wrong or empty: no answer is heard.
		_go(guest, "bays")
		_go(other, "bench")
		var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS["bays"])
		_host_walkers().area_moved(BurrowEnd.ID, at, 0.0, 0.0)
		var times: int = 0
		for press: Array in [[guest, &"burrow_bed", ["curlyhair", 5, 0, 24]], [other, &"burrow_probe", ["bury", 0, 10, 0]],
				[_host_end, &"burrow_bed", ["mexican_redknee", 5, 0, 25]]]:
			var answer: Variant = _ask(press[0], press[1], press[2])
			times += 1
			if answer == null or not _sent(farm, farms[1]) or not _sent(farm, farms[2]):
				return "Press %d did not reach everybody: %s." % [times, answer]
			for again: int in 2:  # what is sent again is not news
				_sent(farm, farms[1])
			if heard != [times, times, times]:
				return "After press %d (%s) the host, the guest and the other heard %s." % [times, WellUI.said_by(answer), heard]
		return "")
	for sounds: BurrowSounds in sets:
		sounds.free()
	GameState.burrow_end_state = held
	return problem


## Burrow End's sounds as the player on `farm` hears them. Each has a game to itself, so its book is
## put in place of this one's while its news is told. Every trowel asked for counts, however close.
func _ears(farm: GameStateScript, on_trowel: Callable) -> BurrowSounds:
	var sounds: BurrowSounds = BurrowSounds.build(null)
	var tell: Callable = func(what: Callable) -> void:
		var mine: Dictionary = GameState.burrow_end_state
		GameState.burrow_end_state = farm.burrow_end_state
		what.call()
		GameState.burrow_end_state = mine
		if sounds._wanted.has(&"trowel"):
			on_trowel.call()
		sounds._wanted.clear()
	tell.call(sounds._hush)
	sounds._hush_s = 0.0
	farm.burrow_end_changed.connect(tell.bind(sounds._on_burrow_end_changed))
	return sounds


## Slice 512: the rack and the bays hold every sling once between them.
func test_two_friends_and_a_sale_never_count_a_sling_twice() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		farm.burrow_end_state = SoilTest.new()._book("beds")
		for end: Node in [guest, other]:
			if not _enter(end):
				return "Setup: both guests must get in."
			_go(end, "bays")
		farm.pairing_state["slings"] = { CURLY: 8 }

		FarmCommands.guest = true
		var one: Array = _send(guest, &"burrow_settle", [CURLY, 3])
		var two: Array = _send(other, &"burrow_settle", [CURLY, 3])
		FarmCommands.guest = false
		if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
			return "An answer is missing: %s, %s." % [one, two]
		var moved: Array = [one[0], two[0]].filter(func(answer: Variant) -> bool: return answer is Dictionary and answer.get("ok", false))
		if moved.size() != 1 or not (_refused(one[0], "home/occupied") or _refused(two[0], "home/occupied")) \
				or farm.pairing_state["slings"] != { CURLY: 5 } or farm.burrow_end_state["homes"][CURLY]["count"] != 3:
			return "One group moves and the rack goes down once: %s, %s, %s." % [one, two, farm.pairing_state["slings"]]
		# The host is with Kestrel. Try the sale on either side of receiving the guest's request.
		farm.player_places[_id(_host_end)] = [ZonePresence.DOME, 0]
		for sale_first: bool in [true, false]:
			farm.burrow_end_state = SoilTest.new()._book("beds")
			farm.pairing_state["slings"] = { CURLY: 8 }
			var sold: int = farm.burrow_end_state["sold"]

			FarmCommands.guest = true
			var asked: Array = _send(guest, &"burrow_settle", [CURLY, 3])
			FarmCommands.guest = false
			if not sale_first and not _both(func() -> bool: return not asked.is_empty()):
				return "No answer."
			var sale: Array = _send(_host_end, &"sell_slings", [])
			if sale != [""]:
				return "Setup: the sale must go through: %s." % [sale]
			if not _both(func() -> bool: return not asked.is_empty()):
				return "No answer."
			var homed: int = farm.burrow_end_state["homes"].get(CURLY, {}).get("count", 0)
			if Pairing.sling_count(farm) + homed + farm.burrow_end_state["sold"] - sold != 8 or homed != (0 if sale_first else 3):
				return "A sling was counted twice (sale first %s): %d homed, %s." % [sale_first, homed, farm.burrow_end_state]
		return "")


func test_a_guest_starts_a_walk_and_a_late_guest_sees_it_halfway() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		farm.burrow_end_state = SoilTest.new()._book("beds")
		if not _enter(guest):
			return "Setup: the guest must get in."
		_go(guest, "bays")
		farm.pairing_state["slings"] = { CURLY: 4 }
		var settled: Variant = _ask(guest, &"burrow_settle", [CURLY, 4])
		if not (settled is Dictionary and settled.get("ok", false)) or farm.action_xp("burrow_home", _id(guest)) != 25:
			return "The guest should settle a group and earn the XP: %s." % [settled]
		if not _sent(farm, copy) or not copy.pairing_state["slings"].is_empty():
			return "The guest should see both the home and the empty rack."
		var day: int = GameClock.get_day_index() + 1
		var dusk: bool = false
		for quarter: int in 96:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day, quarter / 4.0 + 0.05)
			if SpiderHabits.part_now(CURLY) == SpiderHabits.Part.DUSK:
				dusk = true
				break
		if not dusk:
			return "No dusk."
		var walked: Variant = _ask(guest, &"burrow_walk", [CURLY, false])
		if not (walked is Dictionary and walked.get("ok", false)) or farm.burrow_end_stage != "walkout" or not _sent(farm, copy):
			return "The host should see the walk the guest began: %s, %s." % [walked, farm.burrow_end_state]
		GameClock.elapsed_days += BurrowHomes.WALK_H / 2.0 / GameClock.HOURS_PER_DAY
		var late: Node = _join()
		if late == null:
			return "The late guest did not join: %s" % [_stopped]
		var home: Dictionary = (late.commands.state as GameStateScript).burrow_end_state["homes"].get(CURLY, {})
		var host_home: Dictionary = farm.burrow_end_state["homes"][CURLY]
		if home != host_home or absf(BurrowHomes.progress(home) - 0.5) > 0.001:
			return "The late guest's line is elsewhere: %s, %s." % [home, host_home]
		for index: int in home["count"]:
			var here: Dictionary = BurrowHomes.walk_at(index, home["count"], BurrowHomes.progress(home))
			if here != BurrowHomes.walk_at(index, host_home["count"], BurrowHomes.progress(host_home)):
				return "The late guest sees spider %d in a different place." % index
		return "")


func test_a_guest_in_the_wrong_place_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.burrow_end_state = SoilTest.new()._book("probes")
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		var start: float = GameClock.elapsed_days
		var bed: Array = ["curlyhair", 30, 32, 24]
		_walk(_id(guest), BurrowCase.HATCH_AT)
		if not _refused(_ask(guest, &"burrow_bed", bed), "not_inside") or not _refused(_ask(guest, &"burrow_probe", ["bury", 0, 30, 0]), "not_inside"):
			return "At the door nothing is dug or buried."
		if not _enter(guest):
			return "Setup: the guest must get in."
		_go(guest, "bench")
		if not _refused(_ask(guest, &"burrow_bed", bed), "too_far_bays"):
			return "The beds are not dug from the bench."
		_go(guest, "bays")
		if not _refused(_ask(guest, &"burrow_probe", ["bury", 0, 30, 0]), "too_far_bench"):
			return "The leads are not buried from the beds."
		_host_walkers().in_area[_id(guest)]["area"] = QuietHouse.ID
		if not _refused(_ask(guest, &"burrow_bed", bed), "not_inside"):
			return "Another house is not this one."
		return "" if farm.burrow_end_state == before and GameClock.elapsed_days == start else "A refusal changed something.")


func test_a_late_guest_has_it_all_and_can_finish() -> String:
	return _play(func(farm: GameStateScript, _first: Node) -> String:
		var soil := SoilTest.new()
		var state: Dictionary = soil._book("probes")
		state["probes"][0] = { "depth": 30, "from": GameClock.elapsed_days }
		for kind: String in BurrowSoil.KINDS.slice(0, 5):
			state["bays"][kind] = soil._bed(kind)
		farm.burrow_end_state = state
		var late: Node = _join()
		if late == null:
			return "The late guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		var copy: GameStateScript = late.commands.state
		if copy.burrow_end_state != farm.burrow_end_state:
			return "The late guest has another book: %s." % copy.burrow_end_state
		if not _enter(late):
			return "The late guest can't go in."
		_go(late, "bench")
		_ask(late, &"burrow_probe", ["bury", 1, 40, 0])
		GameClock.elapsed_days += 1.0
		var read: Variant = _ask(late, &"burrow_probe", ["read", 1, 0, 0])
		_go(late, "bays")
		var vent: Dictionary = soil._bed("basalt_thermal_vent")
		var dug: Variant = _ask(late, &"burrow_bed", ["basalt_thermal_vent", vent["depth"], vent["water"], vent["pipe"]])
		if not (dug is Dictionary and dug.get("ok", false)) or farm.burrow_end_stage != "beds" \
				or not _sent(farm, copy) or copy.burrow_end_stage != "beds":
			return "The late guest should finish the beds: %s, %s." % [dug, farm.burrow_end_state]
		# Nothing sent or held says how far a lead is off.
		for answer: Variant in [read, dug]:
			if not answer is Dictionary or not answer.keys().all(func(key: String) -> bool: return key in ["ok", "line", "sound"]):
				return "An answer holds more than its words: %s." % [answer]
		var keys: Array = copy.burrow_end_state.keys()
		if keys.size() != BurrowCase.KEYS.size() or not copy.burrow_end_state.has_all(BurrowCase.KEYS):
			return "The book holds more than it should: %s." % [keys]
		if copy.burrow_end_state["probes"][0].keys() != ["depth", "from"] \
				or copy.burrow_end_state["records"]["40"].keys() != BurrowSoil.RECORD_KEYS:
			return "A lead or a record holds more than it should: %s." % copy.burrow_end_state
		return "")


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
		# In date, so that this dawn is no ROGUE morning.
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).cal_due_day = 90
		farm.exposure_tier = 0
		farm._on_day_started(day)
		if farm.burrow_end_state != { "stage": "letter", "day": day, "hatched": [CURLY], "sold": count, "probes": [{}, {}, {}], "records": {}, "bays": {}, "homes": {}, "rounds": {}, "order": {}, "signed": 0, "rogue_mornings": 0, "sign": 0, "last": 0 }:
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


func test_the_lamp_and_door_work_over_the_wire() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var host_told: Array[int] = []
		var guest_told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: host_told.append(1))
		copy.burrow_end_changed.connect(func() -> void: guest_told.append(1))
		_hatch(farm)
		farm.lab_xp = farm.xp_for_level(20)
		var day: int = GameClock.get_day_index() + 1
		GameClock.elapsed_days = float(day - 1)
		farm._on_day_started(day)
		GameClock.elapsed_days = float(day)
		farm._on_day_started(day + 1)
		if farm.burrow_end_stage != "open" or not _sent(farm, copy) or copy.burrow_end_stage != "open":
			return "The open stage did not reach the guest: host=%s, guest=%s" % [farm.burrow_end_stage, copy.burrow_end_stage]
		var who: String = _id(guest)
		var walkers: Node = _host_walkers()
		# A guest without a pass is kept out.
		_say(guest, Vector2i(2, 4))
		if _inside(guest):
			return "A guest without a pass must be kept out."
		# Asking at the door twice gives a pass twice, and moves to "met" once.
		_walk(who, BurrowCase.HATCH_AT)
		host_told.clear()
		guest_told.clear()
		var first: Variant = _ask(guest, &"burrow_step", ["enter"])
		var second: Variant = _ask(guest, &"burrow_step", ["enter"])
		if not (first is Dictionary and first.get("ok", false)) or not (second is Dictionary and second.get("ok", false)):
			return "Entering twice should give a pass twice: %s, %s" % [first, second]
		if farm.burrow_end_stage != "met" or host_told.size() != 1 or not _sent(farm, copy) or guest_told.size() != 1 or copy.burrow_end_stage != "met":
			return "The first enter moves to 'met' and tells once: host_told=%d, guest_told=%d, stage=%s" % [host_told.size(), guest_told.size(), copy.burrow_end_stage]
		# Walk in, then out, then verify the pass was dropped and a new "enter" lets them back in.
		_say(guest, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
		if not _inside(guest) or walkers.is_out(who):
			return "The guest should be inside Burrow End."
		walkers.area_walked(who, [0.0, 0.0, 0.0, 0.0, 0.0, ""], Time.get_ticks_msec())
		if walkers.is_in_area(who) or not walkers.is_out_on_farm(who):
			return "The guest should stand outside the door after leaving."
		if ClaimCase.foot_of(farm, who).distance_to(BurrowCase.DOOR_AT) > 0.1:
			return "The guest came out at %s instead of %s." % [ClaimCase.foot_of(farm, who), BurrowCase.DOOR_AT]
		_say(guest, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
		if _inside(guest):
			return "Leaving should drop the pass."
		_walk(who, BurrowCase.HATCH_AT)
		var again: Variant = _ask(guest, &"burrow_step", ["enter"])
		_say(guest, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
		if not (again is Dictionary and again.get("ok", false)) or not _inside(guest):
			return "Out and in again should work: %s" % [again]
		# A late joiner sees "met" and can also enter.
		var late: Node = _join()
		if late == null:
			return "The late guest did not join: %s" % [_stopped]
		CoopSession.players.assign(_host_end.players)
		var late_farm: GameStateScript = late.commands.state
		if late_farm.burrow_end_state != farm.burrow_end_state or late_farm.burrow_end_stage != "met":
			return "The late guest has another stage: %s" % late_farm.burrow_end_state
		_walk(_id(late), BurrowCase.HATCH_AT)
		var late_ans: Variant = _ask(late, &"burrow_step", ["enter"])
		_say(late, WalkArea.get_area(BurrowEnd.ID).spawn_cell)
		if not (late_ans is Dictionary and late_ans.get("ok", false)) or not _inside(late):
			return "The late guest could not enter: %s" % [late_ans]
		return "")


func test_two_guests_fill_one_card_and_count_two_bays_over_the_wire() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s." % [_stopped]
		CoopSession.players.assign(_host_end.players)
		var day: int = GameClock.get_day_index()
		var book: Dictionary = BookTest.new()._book()
		book["homes"][BookTest.OTHER] = { "count": 4, "day": 1, "walk": 2.5 }
		farm.burrow_end_state = book
		farm.pairing_state["slings"] = { CURLY: 12 }
		BurrowCase.dawn(farm, day)
		var credits: int = farm.credits
		for end: Node in [guest, other]:
			if not _enter(end) or not _sent(farm, end.commands.state):
				return "Both guests should be inside with the card."
			_go(end, "cards")
		FarmCommands.guest = true
		var one: Array = _send(guest, &"burrow_order", [1, CURLY])
		var two: Array = _send(other, &"burrow_order", [1, CURLY])
		FarmCommands.guest = false
		if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
			return "A keeper's reply did not arrive."
		var said: Array = [WellUI.said_by(one[0]), WellUI.said_by(two[0])]
		if not one[0]["ok"] or not two[0]["ok"] or BurrowCase.line("order/already") not in said \
				or BurrowCase.line("order/done") % 72 not in said or book["order"]["filled"] != day \
				or farm.credits != credits + 72 or book["sold"] != 6 or farm.pairing_state["slings"] != { CURLY: 6 }:
			return "One sale and two replies: %s, %s." % [said, book]
		for end: Node in [guest, other]:
			if not _sent(farm, end.commands.state) or end.commands.state.credits != farm.credits \
					or end.commands.state.pairing_state["slings"] != { CURLY: 6 }:
				return "The sale must reach both friends."
			_go(end, "bays")
		var curly: int = BurrowBook.at_home(CURLY, 6, day)
		var knee: int = BurrowBook.at_home(BookTest.OTHER, 4, day)
		FarmCommands.guest = true
		one = _send(guest, &"burrow_round", [CURLY, day, BurrowBook.at_home(CURLY, 6, day)])
		two = _send(other, &"burrow_round", [BookTest.OTHER, day, BurrowBook.at_home(BookTest.OTHER, 4, day)])
		FarmCommands.guest = false
		if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
			return "A count reply did not arrive."
		if not one[0]["ok"] or not two[0]["ok"] or book["rounds"] != { CURLY: [{ "day": day, "seen": curly }],
				BookTest.OTHER: [{ "day": day, "seen": knee }] }:
			return "Two friends count independently: %s, %s, %s." % [one, two, book]
		if not _sent(farm, guest.commands.state) or not _sent(farm, other.commands.state):
			return "A friend's count did not arrive."
		var late: Node = _join()
		if late == null or late.commands.state.burrow_end_state != book or late.commands.state.credits != credits + 72 \
				or late.commands.state.pairing_state["slings"] != { CURLY: 6 }:
			return "The late guest needs the counts, filled card, credits and rack."
		return "")


func test_two_guests_sign_at_once_and_it_is_written_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _join()
		if other == null:
			return "The second guest did not join: %s." % [_stopped]
		CoopSession.players.assign(_host_end.players)
		farm.burrow_end_state = PaperTest.new()._ready_book()
		farm.burrow_end_state["order"] = {}
		farm.burrow_end_changed.emit()
		var people: int = farm.players_present().size()
		for end: Node in [guest, other]:
			if not _enter(end) or not _sent(farm, end.commands.state):
				return "Both guests should be inside."
			_go(end, "cards")
			if not _both(func() -> bool: return BurrowPaper.missing(end.commands.state).is_empty()):
				return "A guest's own copy should show nothing missing: %s." % [BurrowPaper.missing(end.commands.state)]
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		var told: Array[int] = []
		farm.burrow_end_changed.connect(func() -> void: told.append(1))
		if people != 3 or not _refused(_ask(guest, &"burrow_sign", [people - 1]), "paper/people") \
				or farm.burrow_end_state != before or not told.is_empty():
			return "A number of names from before the other guest came is refused free."
		FarmCommands.guest = true
		var one: Array = _send(guest, &"burrow_sign", [people])
		var two: Array = _send(other, &"burrow_sign", [people])
		FarmCommands.guest = false
		if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
			return "An answer did not arrive."
		var said: Array = [WellUI.said_by(one[0]), WellUI.said_by(two[0])]
		before["signed"] = GameClock.get_day_index()
		if not one[0]["ok"] or not two[0]["ok"] or BurrowCase.line("paper/done") not in said \
				or BurrowCase.line("paper/already") not in said or told.size() != 1 or farm.burrow_end_state != before:
			return "Signed once, with two answers: %s, told %d, %s." % [said, told.size(), farm.burrow_end_state]
		for end: Node in [guest, other]:
			if not _sent(farm, end.commands.state) or end.commands.state.burrow_end_state != before:
				return "The signing must reach both friends."
		var late: Node = _join()
		if late == null or late.commands.state.burrow_end_state != before:
			return "The late guest should see it signed."
		var frames: Array = CertificateWall.earned_from(late.commands.state).filter(func(row: Dictionary) -> bool: return row["id"] == "dealer_agreement")
		return "" if frames.size() == 1 else "The late guest's wall should hold the frame once: %s." % [frames])


func test_an_order_and_kestrel_sell_only_the_rack_in_either_order() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		farm.burrow_end_state = BookTest.new()._book()
		if not _enter(guest):
			return "The guest could not get in."
		_go(guest, "cards")
		farm.player_places[_id(_host_end)] = [ZonePresence.DOME, 0]
		for kestrel_first: bool in [true, false]:
			var day: int = GameClock.get_day_index()
			var credits: int = farm.credits
			farm.burrow_end_state = BookTest.new()._book()
			farm.pairing_state["slings"] = { CURLY: 8 }
			BurrowCase.dawn(farm, day)
			FarmCommands.guest = true
			var answer: Array = _send(guest, &"burrow_order", [1, CURLY])
			FarmCommands.guest = false
			if not kestrel_first and not _both(func() -> bool: return not answer.is_empty()):
				return "The order did not arrive before Kestrel."
			if _send(_host_end, &"sell_slings", []) != [""]:
				return "Kestrel should have eight or two to take."
			if not _both(func() -> bool: return not answer.is_empty()):
				return "The guest got no answer."
			var book: Dictionary = farm.burrow_end_state
			if answer[0]["ok"] == kestrel_first or (kestrel_first and not _refused(answer[0], "order/short")) \
					or book["order"]["filled"] != (0 if kestrel_first else day) or book["sold"] != 8 \
					or farm.credits != credits + 96 or Pairing.sling_count(farm) != 0:
				return "Only eight young in all (Kestrel first %s): %s, %s." % [kestrel_first, answer, book]
		return "")


func test_compliance_sign_over_the_wire() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var other: Node = _join()
		if other == null:
			return "The second guest did not join."
		CoopSession.players.assign(_host_end.players)
		farm.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
		var refused: Variant = _ask(guest, &"burrow_zone_sign", [true])
		if not refused is Dictionary or refused.get("ok", true) or ZoneSign.is_up(farm):
			return "The sign is only at the bench."
		for end: Node in [guest, other]:
			farm.player_places[_id(end)] = [ZonePresence.DOME, 0]
		for order: Array in [[guest, other], [other, guest]]:
			farm.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
			for up: bool in [true, false]:
				FarmCommands.guest = true
				var one: Array = _send(order[0], &"burrow_zone_sign", [up])
				var two: Array = _send(order[1], &"burrow_zone_sign", [up])
				FarmCommands.guest = false
				if not _both(func() -> bool: return not one.is_empty() and not two.is_empty()):
					return "Missing sign answer."
				var lines: Array = [one[0].get("line"), two[0].get("line")]
				if not one[0].get("ok") or not two[0].get("ok") or ZoneSign.is_up(farm) != up \
						or ZoneSign.line("up" if up else "down") not in lines or ZoneSign.line("already_up" if up else "already_down") not in lines:
					return "Concurrent sign answers: %s." % [lines]
				for end: Node in [guest, other]:
					if not _sent(farm, end.commands.state):
						return "The sign did not sync."
		# Opposite requests can cross. The answers must describe one of the two
		# possible host orders, and the resulting book must match that order.
		for order: Array in [[guest, other], [other, guest]]:
			farm.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
			FarmCommands.guest = true
			var hang: Array = _send(order[0], &"burrow_zone_sign", [true])
			var take: Array = _send(order[1], &"burrow_zone_sign", [false])
			FarmCommands.guest = false
			if not _both(func() -> bool: return not hang.is_empty() and not take.is_empty()):
				return "Missing crossed answer."
			if not hang[0].get("ok") or not take[0].get("ok") or hang[0].get("line") != ZoneSign.line("up"):
				return "A crossed request was refused."
			if ZoneSign.is_up(farm) != (take[0].get("line") == ZoneSign.line("already_down")):
				return "Crossed requests have an inconsistent sign."
			ZoneSign.down(farm)
		farm.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
		if not farm.burrow_zone_sign(true).ok:
			return "The host could not hang it."
		var late: Node = _join()
		return "" if late != null and late.commands.state.burrow_end_state == farm.burrow_end_state else "A late guest missed the sign.")


func test_a_crop_picked_under_the_sign_keeps_its_mark_over_the_wire() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var cell := Vector3i(3, 0, 3)
		farm.burrow_end_state["sign"] = GameClock.get_day_index()
		farm.plantings[cell] = { "crop_id": "dust_turnip", "days_grown": 90, "out_of_band_days": 0, "setpoint": 0.2 }
		if not farm.harvest_crop(cell).get("zone", false) or not _sent(farm, copy):
			return "The host picks one under the sign."
		if copy.harvest_bin != farm.harvest_bin or not copy.harvest_bin[-1].get("zone", false):
			return "The guest's bin: %s" % [copy.harvest_bin]
		ZoneSign.down(farm)
		if not _sent(farm, copy):
			return "The sign's end did not sync."
		var low: int = farm.crop_sale_price({ "crop_id": "dust_turnip", "in_spec": false })
		return "" if not ZoneSign.is_up(copy) and copy.crop_sale_price(copy.harvest_bin[-1]) == low and farm.crop_sale_price(farm.harvest_bin[-1]) == low \
			else "The mark keeps the price on both sides.")
