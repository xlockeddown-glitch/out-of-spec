extends "res://tests/test_claim_coop.gd"
## Short Measure (slice 407) over a real connection. The guest and the host can each do every step.

const ShortTests: GDScript = preload("res://tests/test_short_case.gd")
const First: GDScript = preload("res://tests/test_barrel_case.gd")
const JOBS: Array = [[&"short_hear", []], [&"short_weigh", ["own", "check"]], [&"short_weigh", ["bnh", "check"]], [&"short_weigh", ["own", "half"]],
	[&"short_weigh", ["bnh", "half"]], [&"short_weigh", ["own", "full"]], [&"short_weigh", ["bnh", "full"]], [&"short_read", []],
	[&"short_name", ["percent"]], [&"short_settle", ["vance"]]]


# The claim's own tests run in their own file.
func test_guest_plays_the_claim_through_the_host() -> String:
	return ""


func test_late_guest_sees_the_claim_and_never_the_secret() -> String:
	return ""


func test_two_players_at_once() -> String:
	return ""


func test_the_host_finishes_after_a_guest_leaves() -> String:
	return ""


func test_no_synced_field_list_names_the_secret() -> String:
	return ""


func _open(farm: GameStateScript, ids: Array) -> void:
	# The farm travels whole, so the drums need a real well and tank behind them.
	var first: First = First.new()
	first._up(farm, farm.walkers_node, 4)
	first._trim(farm)
	farm.barrel_pump(true)
	BarrelCase.fill(farm, 1.0)
	farm.barrel_sell()
	farm.marmalade_next()
	farm.marmalade_secret = { "settle": 0, "knock": 0, "cloudy": 0.0 }
	farm.marmalade_state = ShortTests.sold_run(2)
	for id: String in ids:
		_walk(id, ShortCase.SPOT)


func _host_does(farm: GameStateScript, job: Array) -> Variant:
	return farm.callv(job[0], job[1] + [farm.local_player_id])


func _synced(guest: Node) -> bool:
	var farm: GameStateScript = _host_end.commands.state
	var copy: GameStateScript = guest.commands.state
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.short_state == farm.short_state and copy.short_stage == farm.short_stage)


## Alternate every job, then swap who starts, so each player does each step.
func test_guest_and_host_each_do_every_step() -> String:
	for first: int in 2:
		var why: String = _play(func(farm: GameStateScript, guest: Node) -> String:
			var copy: GameStateScript = guest.commands.state
			_open(farm, [farm.local_player_id, copy.local_player_id])
			var credits: Variant = farm.credits
			for i: int in JOBS.size():
				var answer: Variant = _ask(guest, JOBS[i][0], JOBS[i][1]) if (i + first) % 2 == 0 else _host_does(farm, JOBS[i])
				if not answer is Dictionary or not answer.ok or not _synced(guest):
					return "%s failed or did not reach the guest: %s" % [JOBS[i], answer]
			return "" if copy.short_stage == "vance" and farm.credits == credits and copy.credits == credits else "It should end settled, for 0 CR.")
		if why != "":
			return why
	return ""


func test_a_guest_away_from_the_meter_is_refused() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		_open(farm, [farm.local_player_id])
		_walk((guest.commands.state as GameStateScript).local_player_id, ShortCase.SPOT + Vector2(9.0, 0.0))
		var answer: Variant = _ask(guest, &"short_hear")
		return "" if answer is Dictionary and not answer.ok and farm.short_state == ShortCase.clean() else "Refused, please: %s" % [answer])


func test_both_at_once_and_a_late_guest() -> String:
	return _play(func(farm: GameStateScript, one: Node) -> String:
		var two: Node = _join()
		if two == null:
			return "The second guest got no farm."
		CoopSession.players.assign(_host_end.players)
		_open(farm, [farm.local_player_id, one.commands.state.local_player_id, two.commands.state.local_player_id])
		for job: Array in JOBS.slice(0, 8):
			var before: float = GameClock.elapsed_days
			var answers: Array = _race(one, two, job[0], job[1])
			var spent: float = (GameClock.elapsed_days - before) * GameClock.HOURS_PER_DAY
			var cost: float = ShortCase.hours_for("weigh") if job[0] == &"short_weigh" else 0.0
			if answers.size() != 2 or not answers[0].ok or not answers[1].ok or absf(spent - cost) > 0.01:
				return "%s at once should be done once: %s, %s h" % [job, answers, spent]
		_race(one, two, &"short_name", ["percent"])
		var ended: Array = []
		var quiet: Array = _request(one, &"short_settle", ["quiet"])
		var vance: Array = _request(two, &"short_settle", ["vance"])
		if not _both(func() -> bool: return not quiet.is_empty() and not vance.is_empty()):
			return "An ending got no answer."
		ended = [quiet[0].ok, vance[0].ok]
		if ended.count(true) != 1 or farm.short_state.ending != ("quiet" if ended[0] else "vance"):
			return "Two endings at once must leave the first."
		var late: Node = _join()
		return "" if late != null and late.commands.state.short_state == farm.short_state else "A late guest should see it settled.")


func test_a_bad_state_from_the_host_changes_nothing() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var kept: Dictionary = copy.short_state.duplicate(true)
		farm.short_state.fault = true
		var bytes: PackedByteArray = FarmSync.capture(farm)
		farm.short_state.fault = false
		FarmCommands.guest = true
		var why: String = FarmSync.update(bytes, copy)
		FarmCommands.guest = false
		return "" if why != "" and copy.short_state == kept else "A fault with no proof was taken from the host.")
