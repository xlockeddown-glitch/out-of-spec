extends "res://tests/coop_net.gd"
## Between whole farms the host sends parts: only what changed. A guest who gets parts must have, and be
## shown, just what a guest who gets whole farms has.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const FarmTests: GDScript = preload("res://tests/test_farm_sync.gd")

var _syncs: Array[Node] = []
var _events: Array = []


class RejectedSend extends "res://scripts/autoload/CoopSession.gd":
	var requests := 0
	var reject_first := false

	func _send(to: int, message: Array) -> bool:
		if message[0] == FARM_WANTED:
			requests += 1
			if reject_first and requests == 1:
				return false
		return super(to, message)


func _new_session() -> Node:
	return RejectedSend.new()


# --- One farm, two guests: one takes whole farms, the other parts -------------------

## What `farm` emits, in order, with what the signals carry.
func _listen(farm: Node) -> Array:
	var heard: Array = []
	for sig: Dictionary in GameStateScript.get_script_signal_list():
		var name: String = sig["name"]
		farm.connect(name, func(...carried: Array) -> void: heard.append([name, var_to_str(carried)]))
	for id: Variant in farm.sensors:
		farm.sensors[id].error_changed.connect(func(error: float, band: int) -> void: heard.append([id, error, band]))
	return heard


## Runs body(host, step), where step(what: String, again: Array[String]) -> String brings both guests up
## to date after a change on the host and compares them. "" or the first difference.
func _side_by_side(body: Callable) -> String:
	var helper: RefCounted = FarmTests.new()
	return helper._as_guest(func(host: Node, _guest: Node, _bytes: PackedByteArray) -> String:
		var whole: Node = helper._make_state(7)
		var parts: Node = helper._make_state(7)
		for farm: Node in [whole, parts]:
			farm.local_player_id = "player_2"
		var bytes: PackedByteArray = FarmSync.capture(host)
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		var out: String = FarmSync.join(bytes, whole) + FarmSync.join(bytes, parts)
		var heard: Array = [_listen(whole), _listen(parts)]
		var held: Dictionary = { "marks": marks, "day": GameClock.elapsed_days }
		var step: Callable = func(what: String, again: Array[String]) -> String:
			var now_day: float = GameClock.elapsed_days
			var taken: Dictionary = FarmSync.snapshot(host)
			var now: Dictionary = FarmSync.marks_of(taken)
			var part: PackedByteArray = FarmSync.part(taken, now, held["marks"], again, host)
			var all: PackedByteArray = FarmSync.capture(host)
			held["marks"] = now
			FarmCommands.guest = true
			# One clock for all three farms, so each guest starts from the day it had.
			GameClock.elapsed_days = held["day"]
			var problem: String = FarmSync.update(all, whole)
			GameClock.elapsed_days = held["day"]
			problem += FarmSync.update_part(part, parts)
			FarmCommands.guest = false
			GameClock.elapsed_days = now_day
			held["day"] = now_day
			if problem != "":
				return "After %s: %s" % [what, problem]
			problem = helper._differs(whole.farm_to_dict(), parts.farm_to_dict(), "after %s" % what)
			for beside: String in ["certificates", "last_cal_records", "maybe_holder", "hut_holder", "well_crew", "pitch_runs"]:
				if problem == "" and var_to_bytes(whole.get(beside)) != var_to_bytes(parts.get(beside)):
					problem = "'%s' differs after %s: %s vs %s" % [beside, what, whole.get(beside), parts.get(beside)]
			if problem == "" and heard[0] != heard[1]:
				problem = "After %s a whole farm shows %s, a part %s" % [what, heard[0], heard[1]]
			heard[0].clear()
			heard[1].clear()
			return problem
		FarmCommands.guest = false
		if out == "":
			out = body.call(host, step)
		FarmCommands.guest = true
		whole.free()
		parts.free()
		return out)


## Changes of every kind a farm in play goes through, one after the other.
func _changes(host: Node) -> Dictionary:
	return {
		"nothing": func() -> void: pass,
		"build": func() -> void:
			host.built_rides["player_1"] = {"trail": [0, 0.0]}
			host._give_ride("player_1", "trail"),
		"ride": func() -> void: host.drain_ride("player_1", 165.0, "trail"),
		"a fish": func() -> void: Fishing._set_landed(host, host.HOST_PLAYER_ID, "ford_pool", GameClock.get_day_index(), 4),
		"credits": func() -> void: host.credits += 5,
		"a line on the phone": func() -> void: host.post_phone("HELLO"),
		"the same line until the phone is full": func() -> void:
			for i: int in host.PHONE_LOG_MAX + 3:
				host.post_phone("SAME"),
		"the same line once more": func() -> void: host.post_phone("SAME"),
		"an audit between two lines": func() -> void:
			host.post_phone("BEFORE")
			host.audit_log.append({ "day": 3, "passed": true, "phone_count": host.phone_count, "lines": [] })
			host.post_phone("AFTER"),
		"three audits, the old ones shortened": func() -> void:
			for i: int in 3:
				host.audit_log.append({ "day": 4 + i, "passed": true, "lines": [] })
			host.shorten_old_audits(),
		"a calibration": func() -> void: host.calibrate(GameStateScript.HYGROMETER_ID),
		"an old record marked suspect": func() -> void: host.cal_log[0]["traceable"] = not host.cal_log[0].get("traceable", true),
		"two mornings": func() -> void: (FarmTests.new() as RefCounted)._play(host, 7, 2),
		"tilling": func() -> void: host.tilled_cells[Vector3i(99, 0, 99)] = true,
		"digging": func() -> void:
			host.dig(Vector3i(21, 0, 20))
			host.dig(Vector3i(-30, 0, 5)),
		"filling": func() -> void: host.fill(Vector3i(20, 0, 20)),
		"a boulder": func() -> void: host.hit_boulder(&"RockB"),
		"skill": func() -> void: host.player_skill_xp["player_2"] = { "farming": 400 },
		"a new robot": func() -> void:
			host.robots["TR-2"] = { "frame": "trellis", "name": "Two (TR-2)", "state": "assembling", "done_day": 900, "ordered_by": host.local_player_id }
			host._sync_robot_sensors(host.robots),
		"the robot gone": func() -> void:
			host.robots.erase("TR-2")
			host._sync_robot_sensors(host.robots),
		"wide treads": func() -> void:
			host.has_wide_treads = true
			host.steering.usage_drift_rate *= DataManager.get_number(GameStateScript.ITEMS_TABLE, "wide_treads/usage_drift_multiplier", 0.5),
		"the rover lent to a zone": func() -> void:
			host.rover_zone = GameStateScript.TUNNELS_ZONE
			host.rover_lent = true
			host.rover_epoch += 1,
		"deeper": func() -> void: host.rover_depth = 1,
		"the rover home": func() -> void: host.rover_zone = "",
		"an older ruin's lamp": func() -> void: host.walk_collectibles["decor_crate_lamp"] = 1,
		"a lamp in stock too": func() -> void: host.decor_found["decor_crate_lamp"] = 2,
		"a tank without its spider": func() -> void:
			host.enclosures.erase("cobalt_sentinel")
			host.enclosure_origins.clear(),
		"who is at the bench": func() -> void:
			host.maybe_holder = "player_2"
			host.hut_holder = "player_3"
			host.well_crew = {},
		"horseshoes": func() -> void:
			host.pitch_book[host.HOST_PLAYER_ID] = PackedInt32Array([0, 1, 3])
			host.pitch_runs[host.HOST_PLAYER_ID] = {"number": 4},
		"a rover's tank": func() -> void: host.rover_fuel["rover_1"] = 3.5,
		"two drill cores": func() -> void:
			host.core_halves = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [1, 3] } },
		"two frost zippers": func() -> void:
			host.frost_zippers = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [1, 3] } },
		"two goats": func() -> void:
			host.asterisk_says = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"two packed baskets": func() -> void:
			host.lins_display = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [1, 3] } },
		"two sifted heaps": func() -> void:
			host.grit_sieve = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"two radio calls": func() -> void:
			host.say_again_chet = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"two rabbit crossings": func() -> void:
			host.rabbit_crossings = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [1, 3] } },
		"two warm tortoises": func() -> void:
			host.tortoise_days = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 2] } },
		"two dew trays": func() -> void:
			host.dew_trays = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [1, 3] } },
		"two pollen pots": func() -> void:
			host.pollen_puffs = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"a washed bot": func() -> void:
			host.bot_baths = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0] } },
		"two washing lines": func() -> void:
			host.wash_lines = {"day": GameClock.get_day_index(), "done": {GameState.HOST_PLAYER_ID: [0, 2]}},
		"two ledges": func() -> void:
			host.wobble_stacks = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 2] } },
		"two boats": func() -> void:
			host.puff_boats = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 1] } },
		"two egg catchers": func() -> void:
			host.egg_runs = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 2] } },
		"two lost mugs": func() -> void:
			host.mug_trays = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"two bowls of drip marbles": func() -> void:
			host.marble_days = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
		"two knock-knock stones": func() -> void:
			host.knock_stones = { "day": GameClock.get_day_index(), "done": { GameState.HOST_PLAYER_ID: [0, 3] } },
	}


func test_parts_give_the_same_farm_and_show_the_same_as_whole_farms() -> String:
	return _side_by_side(func(host: Node, step: Callable) -> String:
		var none: Array[String] = []
		var changes: Dictionary = _changes(host)
		for what: String in changes:
			changes[what].call()
			var problem: String = step.call(what, none)
			if problem != "":
				return problem
		return "")


func test_two_changes_in_one_part_and_unchanged_variables_sent_again() -> String:
	return _side_by_side(func(host: Node, step: Callable) -> String:
		var every: Array[String] = []
		every.assign(FarmSync.snapshot(host).keys())
		var changes: Dictionary = _changes(host)
		var some: Array = []
		for what: String in changes:
			changes[what].call()
			some.append(what)
			if some.size() == 4:
				var problem: String = step.call(", ".join(some), every)
				if problem != "":
					return problem
				some.clear()
		return step.call(", ".join(some), every))


## The parts of `log` in a part: [start, rows] or the whole log, or null.
func _of(part: PackedByteArray, log: String) -> Variant:
	var data: Dictionary = bytes_to_var(part.slice(FarmSync.SUM_BYTES))
	return data["grown"].get(log, data["fields"].get(log))


class CountingFarm extends "res://scripts/autoload/GameState.gd":
	var shortened: Array[int] = []

	func _shorten_audit(report: Dictionary) -> void:
		shortened.append(report["day"])
		super(report)


func test_appending_an_audit_shortens_only_the_one_aging_out() -> String:
	var farm := CountingFarm.new()
	farm._set_up_farm(909)
	for day: int in range(1, 11):
		farm.audit_log.append({"day": day, "passed": true, "lines": [], "interlocks": [], "tire_check": {}})
	# Older saves can still arrive with every report whole.
	farm.shorten_old_audits()
	var problem: String = ""
	if farm.shortened.size() != 8 or farm.audit_log[0] != {"day": 1, "passed": true}:
		problem = "Loading must still shorten all old reports."
	farm.shortened.clear()
	farm._run_audit(11)
	if farm.shortened != [9] or farm.audit_log[8] != {"day": 9, "passed": true}:
		problem = "Appending day 11 shortened %s." % [farm.shortened]
	if not farm.audit_log[-2].has("lines") or not farm.audit_log[-1].has("lines"):
		problem = "The two newest reports need their lines."
	farm.free()
	return problem


func test_a_log_sends_its_new_rows_alone_unless_an_old_one_changed() -> String:
	var helper: RefCounted = FarmTests.new()
	return helper._as_guest(func(host: Node, _guest: Node, _bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		var had: int = host.cal_log.size()
		host.calibrate(GameStateScript.HYGROMETER_ID)
		var taken: Dictionary = FarmSync.snapshot(host)
		var now: Dictionary = FarmSync.marks_of(taken)
		var part: PackedByteArray = FarmSync.part(taken, now, marks, [], host)
		var none: PackedByteArray = FarmSync.part(taken, now, now, [], host)
		host.cal_log[0]["suspect"] = true
		taken = FarmSync.snapshot(host)
		var back: PackedByteArray = FarmSync.part(taken, FarmSync.marks_of(taken), now, [], host)
		FarmCommands.guest = true
		if had == 0 or _of(part, "cal_log") != [had, [host.cal_log[-1]]]:
			return "One new record must travel alone: %s" % [_of(part, "cal_log")]
		if not _of(back, "cal_log") is Array or (_of(back, "cal_log") as Array).size() != host.cal_log.size():
			return "A log that changed further back must go whole"
		var data: Dictionary = bytes_to_var(none.slice(FarmSync.SUM_BYTES))
		return "" if data["fields"].is_empty() and data["grown"].is_empty() else "A farm that did not change sends nothing: %s" % [data["fields"].keys()])


func test_synchronous_send_borrows_large_fields_without_changing_the_farm() -> String:
	return FarmTests.new()._as_guest(func(host: Node, _guest: Node, _bytes: PackedByteArray) -> String:
		var expected := FarmSync.snapshot(host)
		var borrowed := FarmSync.snapshot(host, true)
		var copies: int = 0
		for field: String in ["plantings", "structures", "walk_areas", "tilled_cells", "dug"]:
			if not is_same(borrowed[field], host.get(field)):
				copies += 1
		if copies != 0 or borrowed != expected or is_same(borrowed.npc_rounds, host.npc_rounds):
			return "The send made %d extra copies or changed the snapshot." % copies
		return "" if FarmSync.snapshot(host) == expected else "The send changed the live farm.")


func test_unchanged_logs_reuse_their_marks_between_commands() -> String:
	return _play_together(func(host: Node, guest: Node, sync: Node, _other: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var first: Dictionary = sync._sent[who].marks
		var rebuilt: int = 0
		for i: int in 3:
			host.commands.state.credits += 1
			sync.send_farm(who)
			for field: String in FarmSync.GROWS:
				if not is_same(first[field], sync._sent[who].marks[field]):
					rebuilt += 1
		if rebuilt != 0:
			return "Unchanged logs were hashed %d more times." % rebuilt
		FarmCommands.guest = false
		host.commands.state.calibrate(GameStateScript.HYGROMETER_ID)
		FarmCommands.guest = true
		sync.send_farm(who)
		var marks: Dictionary = sync._sent[who].marks
		if marks.cal_log == first.cal_log or not is_same(marks.job_log, first.job_log):
			return "Only the calibration log should need a new mark."
		return "" if _until(func() -> bool: return guest.commands.state.cal_log == host.commands.state.cal_log) else "The new row did not arrive.")


func test_waiting_standards_send_their_new_due_day_only_when_it_changes() -> String:
	return _play_together(func(host: Node, guest: Node, sync: Node, _other: Node) -> String:
		var farm: Node = host.commands.state
		var same: Callable = func() -> bool: return guest.commands.state.certificates == farm.certificates
		farm._hold_waiting_standards()
		sync.send_farm()
		if not _until(same):
			return "The guest must start with today's due days."
		var due: int = farm.certificates[farm.MASS_SET_ID].due_day
		GameClock.elapsed_days += 1.0
		farm._hold_waiting_standards()
		sync.send_farm()
		if farm.certificates[farm.MASS_SET_ID].due_day != due + 1:
			return "The waiting mass set's due day must move on."
		if not _until(same):
			return "The guest must get the new due days without a new certificate."
		var mark: Array = farm._sync_log_marks.certificate_log
		farm._hold_waiting_standards()
		sync.send_farm()
		return "" if is_same(mark, farm._sync_log_marks.certificate_log) else "The same day rebuilt the certificate mark.")


func test_a_recall_reaches_a_guest_who_already_has_the_calibration() -> String:
	return _play_together(func(host: Node, guest: Node, sync: Node, _other: Node) -> String:
		var farm: Node = host.commands.state
		FarmCommands.guest = false
		farm.hygrometer.error = 0.0  # A pass the recall will overturn.
		var record: Dictionary = farm.calibrate(GameStateScript.HYGROMETER_ID)
		FarmCommands.guest = true
		if not record.get("traceable", false):
			return "Need a traceable calibration."
		sync.send_farm()
		if not _until(func() -> bool: return guest.commands.state.cal_log == farm.cal_log):
			return "The calibration did not arrive."
		if farm.recall(record.standard_id, 1000.0, 0).size() != 1:
			return "The recall must flag the old row."
		sync.send_farm()
		return "" if _until(func() -> bool: return guest.commands.state.cal_log == farm.cal_log) else "The recall did not arrive.")


func test_an_unrelated_part_leaves_structures_and_old_certificates_alone() -> String:
	return FarmTests.new()._as_guest(func(host: Node, guest: Node, bytes: PackedByteArray) -> String:
		if FarmSync.join(bytes, guest) != "" or guest.certificate_log.is_empty():
			return "Need a farm with certificates."
		var fence := {"kind": "fence", "rot": 0}
		guest.structures[Vector2i.ZERO] = fence
		var pieces: Dictionary = guest.showpieces
		# This old row would fail if visited. The same fault in a new row must be caught.
		guest.certificate_log[0].gold_border = 1
		var had := FarmSync.marks_of(FarmSync.snapshot(host))
		host.credits += 1
		var taken := FarmSync.snapshot(host)
		var now := FarmSync.marks_of(taken)
		var part := FarmSync.part(taken, now, had, [], host)
		if FarmSync.update_part(part, guest) != "" or guest.credits != host.credits:
			return "An old certificate was read again."
		var copies := int(not is_same(guest.structures[Vector2i.ZERO], fence)) + int(not is_same(guest.showpieces, pieces))
		if copies != 0:
			return "An unrelated part made %d extra structure or showpiece copies." % copies
		host.certificate_log.append(guest.certificate_log[0].duplicate())
		taken = FarmSync.snapshot(host)
		part = FarmSync.part(taken, FarmSync.marks_of(taken), now, [], host)
		return "" if FarmSync.update_part(part, guest) == FarmSync.LACKS else "A bad new certificate passed.")


## A secret's value would be found by its name. No part may hold one, changed or not.
func test_a_changed_secret_never_travels() -> String:
	var helper: RefCounted = FarmTests.new()
	return helper._as_guest(func(host: Node, _guest: Node, _bytes: PackedByteArray) -> String:
		FarmCommands.guest = false
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host))
		var secrets: Array = (host.SAVED_FIELDS + host.SAVED_LATER).filter(func(field: String) -> bool: return field.ends_with("_secret"))
		for secret: String in secrets:
			host.get(secret)["told"] = 12345
		var every: Array[String] = []
		every.assign(FarmSync.snapshot(host).keys())
		var taken: Dictionary = FarmSync.snapshot(host)
		var text: String = var_to_str(bytes_to_var(FarmSync.part(taken, FarmSync.marks_of(taken), marks, every, host).slice(FarmSync.SUM_BYTES)))
		FarmCommands.guest = true
		var all: String = var_to_str(FarmSync._read(FarmSync.whole(taken, host)))
		return "" if secrets.size() >= 12 and "line_secret" in secrets and not "_secret" in all and not "12345" in all and not "_secret" in text and not "12345" in text else "A secret is in the part")


## The checks a part leaves out (FarmSync.READ_APART) must be of variables nothing else is checked with.
## Read from the source: a line of farm_dict_problem() with one of them may name no variable outside its row.
func test_what_a_part_does_not_check_is_checked_alone() -> String:
	var source: String = FileAccess.get_file_as_string("res://scripts/autoload/GameState.gd")
	var from: int = source.find("\nfunc farm_dict_problem(")
	var body: String = source.substr(from, source.find("\n## Whether a saved record has these texts", from) - from)
	var saved: Array = GameStateScript.SAVED_FIELDS + GameStateScript.SAVED_LATER
	var quoted: RegEx = RegEx.create_from_string("\"(\\w+)\"")
	var helpers: RegEx = RegEx.create_from_string("(\\w+)\\.\\w+\\(data\\)")
	var paths: Dictionary = {}
	for of_class: Dictionary in ProjectSettings.get_global_class_list():
		paths[of_class["class"]] = of_class["path"]
	for row: Array in FarmSync.READ_APART:
		for field: String in row:
			if not field in saved:
				return "'%s' is not a saved variable" % field
			for line: String in body.split("\n"):
				if not "\"%s\"" % field in line:
					continue
				for found: RegExMatch in quoted.search_all(line):
					if found.get_string(1) in saved and not found.get_string(1) in row:
						return "'%s' is checked with '%s', so they belong in one row: %s" % [field, found.get_string(1), line.strip_edges()]
			for found: RegExMatch in helpers.search_all(body):
				var file: String = FileAccess.get_file_as_string(paths[found.get_string(1)])
				if "data.get(\"%s\"" % field in file:
					for other: RegExMatch in RegEx.create_from_string("data\\.get\\(\"(\\w+)\"").search_all(file):
						if other.get_string(1) in saved and not other.get_string(1) in row:
							return "%s checks '%s' with '%s', so they belong in one row" % [found.get_string(1), field, other.get_string(1)]
	return ""


# --- Over a connection ---------------------------------------------------------------

func _sync(session: Node) -> Node:
	var sync: Node = SyncScript.new()
	sync.start(session, session.commands.state)
	sync.stopped.connect(func(text: String) -> void: _events.append(text))
	_syncs.append(sync)
	return sync


## Runs `body` with a host and a guest whose farm has come, then puts the clock back.
func _play_together(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.seconds_per_day, GameClock.paused, SaveGame.farm_open]
	_events.clear()
	GameClock.elapsed_days = 2.25
	var host: Node = _host()
	host.commands.state._set_up_farm(99)
	var host_sync: Node = _sync(host)
	FarmCommands.guest = true
	var guest: Node = _session()
	var guest_sync: Node = _sync(guest)
	guest.join(LOCAL, host.port())
	var problem: String = "The farm must come after joining, got %s" % [_events]
	if _until(func() -> bool: return guest_sync.has_farm()):
		_log.clear()
		problem = body.call(host, guest, host_sync, guest_sync)
	problem = _finish(problem)
	for sync: Node in _syncs:
		sync.free()
	_syncs.clear()
	FarmCommands.guest = false
	GameClock.elapsed_days = held[0]
	GameClock.seconds_per_day = held[1]
	GameClock.paused = held[2]
	SaveGame.farm_open = held[3]
	return problem


## The farms and parts that came to `guest`, in order.
func _came(guest: Node, kind: String) -> Array:
	return _log.filter(func(entry: Array) -> bool: return entry[0] == guest.get_instance_id() and entry[1] == "state_received" and entry[2].has(kind))


func _same(host: Node, guest: Node) -> String:
	return FarmTests.new()._differs(host.commands.state.farm_to_dict(), guest.commands.state.farm_to_dict(), "on the guest", true)


func test_only_what_changed_is_sent_each_second() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, guest_sync: Node) -> String:
		host.commands.state.credits = 555
		host_sync.tick(1000000)
		if not _until(func() -> bool: return guest.commands.state.credits == 555):
			return "The change must come"
		if not _came(guest, "farm").is_empty() or _came(guest, "part").size() != 1:
			return "It must come in a part, not a whole farm"
		var whole: int = FarmSync.capture(host.commands.state).size()
		if _came(guest, "part")[0][2]["size"] * 3 > whole:
			return "A part must be small: %d of %d bytes" % [_came(guest, "part")[0][2]["size"], whole]
		return _same(host, guest) if guest_sync._number == 2 else "The part must be number 2")


## The guest's copy is put wrong in every way a part would not mend, then only quiet seconds pass.
func test_a_copy_that_went_wrong_is_mended_by_the_quiet_seconds() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		var copy: Node = guest.commands.state
		copy.credits = 1
		copy.tilled_cells[Vector3i(9, 0, 9)] = true
		copy.quest_state.clear()
		var left: Array = [_same(host, guest)]
		var seconds: int = 0
		while left[0] != "" and seconds < 60:
			seconds += 1
			var got: int = _came(guest, "part").size()
			host_sync.tick(1000000 + seconds * SyncScript.FARM_MS)
			_until(func() -> bool: return _came(guest, "part").size() > got)
			left[0] = _same(host, guest)
		if left[0] != "":
			return "Still wrong after %d seconds: %s" % [seconds, left[0]]
		if not _came(guest, "farm").is_empty():
			return "No whole farm is needed for that"
		copy.cal_log.append({ "instrument_id": "x" })
		for i: int in 60:
			host_sync.tick(2000000 + i * SyncScript.FARM_MS)
			if _until(func() -> bool: return _came(guest, "part").size() > i) and not _came(guest, "farm").is_empty():
				break
		return _same(host, guest))


func test_a_lost_part_brings_the_whole_farm() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		host.commands.state.credits = 555
		var taken: Dictionary = FarmSync.snapshot(host.commands.state)
		# As if a part with it had been sent and never came.
		host_sync._sent["player_2"] = { "number": 2, "marks": FarmSync.marks_of(taken) }
		host.commands.state.crystal_ore = 7
		var asked: Array = []
		host.farm_wanted.connect(func(player: String) -> void: asked.append(player))
		host_sync.send_farm()
		host_sync.send_farm()
		if not _until(func() -> bool: return not asked.is_empty()) or asked != ["player_2"]:
			return "The guest must ask once: %s" % [asked]
		if guest.commands.state.crystal_ore == 7:
			return "A part must not be put on a farm it was not made for"
		host_sync.tick(1000000)
		if not _until(func() -> bool: return _came(guest, "farm").size() == 1):
			return "The whole farm must come"
		host.commands.state.credits = 556
		host_sync.send_farm()
		if not _until(func() -> bool: return guest.commands.state.credits == 556) or _came(guest, "farm").size() != 1:
			return "Parts must go on after it"
		return _same(host, guest) if _events.is_empty() else "Got %s" % [_events])


func test_a_rejected_whole_farm_request_is_retried_until_the_farm_arrives() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, guest_sync: Node) -> String:
		guest.reject_first = true
		host.commands.state.credits = 555
		host_sync._sent["player_2"].number += 1
		host_sync.send_farm()
		if not _until(func() -> bool: return guest.requests == 1):
			return "The gap did not trigger a request."
		var now := Time.get_ticks_msec()
		guest_sync.tick(now)
		if guest.requests != 1:
			return "The guest asked again at once."
		guest_sync.tick(now + 10000)
		if not _until(func() -> bool: return not host_sync._sent["player_2"].has("marks")):
			return "The guest never asked again."
		host_sync.send_farm()
		if not _until(func() -> bool: return guest.commands.state.credits == 555):
			return "The missing farm never came."
		guest_sync.tick(now + 20000)
		return "" if guest.requests == 2 else "Requests continued after the whole farm arrived.")


func test_a_part_twice_or_late_changes_nothing() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, guest_sync: Node) -> String:
		for credits: int in [501, 502]:
			host.commands.state.credits = credits
			host_sync.send_farm()
		if not _until(func() -> bool: return guest.commands.state.credits == 502):
			return "Both parts must come"
		var asked: Array = []
		host.farm_wanted.connect(func(player: String) -> void: asked.append(player))
		var sent: Array = _came(guest, "part")
		host.send_state(sent[1][2])
		host.send_state(sent[0][2])
		if not _until(func() -> bool: return _came(guest, "part").size() == 4):
			return "They must come again"
		if guest.commands.state.credits != 502 or guest_sync._number != 3:
			return "An old part must be left alone"
		_until(func() -> bool: return not asked.is_empty() or _came(guest, "part").size() > 4)
		return _same(host, guest) if asked.is_empty() and _events.is_empty() else "Nothing to ask for: %s %s" % [asked, _events])


func _made(fields: Dictionary, grown: Dictionary = {}, clock: Dictionary = FarmSync.clock()) -> Dictionary:
	var bytes: PackedByteArray = var_to_bytes({ "clock": clock, "fields": fields, "grown": grown })
	return SyncScript._packed("part", FarmSync._sum(bytes) + bytes, 2)


## A bad variable: the whole farm is asked for, which says what is what. The guest's copy stays whole.
func test_a_bad_variable_in_a_part_is_not_put() -> String:
	for bad: Array in [[{ "credits": "no" }], [{ "credits": 5, "robots": 3 }], [{ "sensors": { "x": 1 } }], [{ "stone": -1 }], [{ "rover_depth": 1 }],
			[{ "_spool_damaged": [true, true, true] }], [{ "well_crew": 3 }], [{ "maybe_holder": 1 }], [{ "audit_held_day": 99999 }],
			[{}, { "cal_log": [0, [{ "instrument_id": "x" }]] }], [{}, { "cal_log": [4, []] }], [{ "credits": 5 }, { "job_log": [2, [{}]] }]]:
		var problem: String = _play_together(func(host: Node, guest: Node, host_sync: Node, guest_sync: Node) -> String:
			var before: PackedByteArray = var_to_bytes(guest.commands.state.farm_to_dict())
			var asked: Array = []
			host.farm_wanted.connect(func(player: String) -> void: asked.append(player))
			host.send_state(_made(bad[0], bad[1] if bad.size() > 1 else {}))
			if not _until(func() -> bool: return not asked.is_empty()):
				return "%s must make the guest ask: %s" % [bad, _events]
			if var_to_bytes(guest.commands.state.farm_to_dict()) != before:
				return "%s must change nothing" % [bad]
			host_sync.tick(1000000)
			if not _until(func() -> bool: return not guest_sync._waiting) or not _events.is_empty():
				return "The whole farm must come after %s: %s" % [bad, _events]
			return _same(host, guest))
		if problem != "":
			return problem
	return ""


## What no host of this game sends ends the connection, as a bad farm does.
func test_a_part_that_makes_no_sense_ends_the_connection() -> String:
	# Sound but for one number that is not what was sent.
	var sent: PackedByteArray = var_to_bytes({ "clock": FarmSync.clock(), "fields": { "credits": 5 }, "grown": {} })
	var damaged: PackedByteArray = var_to_bytes({ "clock": FarmSync.clock(), "fields": { "credits": 6 }, "grown": {} })
	for bad: Dictionary in [_made({ "claim_secret": {} }), _made({ "no_such_thing": 1 }), _made({ 3: 1 }), _made({}, { "audit_log": [0, []] }), _made({}, { "cal_log": [0] }),
			_made({}, { "cal_log": 1 }), _made({}, {}, {}), _made({ "skill_curve": 1 }), SyncScript._packed("part", FarmSync._sum(sent) + damaged, 2)]:
		var problem: String = _play_together(func(host: Node, guest: Node, _host_sync: Node, _guest_sync: Node) -> String:
			var credits: int = guest.commands.state.credits
			host.send_state(bad)
			if not _until(func() -> bool: return _got(guest, "lost")):
				return "%s must end the connection" % [bad]
			return "" if guest.commands.state.credits == credits and _events.size() == 1 else "It must change nothing and say why: %s" % [_events])
		if problem != "":
			return problem
	return ""


## A farm too big to send whole ends the game only for the guest who needs all of it.
func test_a_farm_too_big_to_send_whole_leaves_the_other_guests_in() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		var other: Node = _session()
		var other_sync: Node = _sync(other)
		other.join(LOCAL, host.port())
		if not _until(func() -> bool: return other_sync.has_farm()):
			return "The second guest must have the farm: %s" % [_events]
		_log.clear()
		host.commands.state.walk_areas["big"] = "x".repeat(FarmSync.MAX_BYTES)
		var marks: Dictionary = FarmSync.marks_of(FarmSync.snapshot(host.commands.state))
		host_sync._sent["player_2"] = { "number": 1 }  # it asked for all of it
		host_sync._sent["player_3"]["marks"] = marks  # it has the big thing already
		host.commands.state.credits = 555
		host_sync.send_farm()
		if not _until(func() -> bool: return other.commands.state.credits == 555):
			return "Who has the farm must still get what changed: %s" % [_events]
		if not _until(func() -> bool: return _came(guest, "too_big").size() == 1) or not _came(other, "too_big").is_empty():
			return "Only who needs the whole farm must be told it is too big"
		if not host_sync.is_too_big():
			return "The host must be shown it"
		host.commands.state.walk_areas.erase("big")
		return "")


## Slice 1231: a very late farm is over 4 MB and a friend can still join it.
func test_a_farm_over_four_megabytes_reaches_a_late_guest() -> String:
	return _play_together(func(host: Node, _guest: Node, _host_sync: Node, _guest_sync: Node) -> String:
		var row: Dictionary = { "instrument_id": "scale_1", "standard_id": "mass_set", "result": "pass", "mpe": 5.0, "acceptance_limit": 4.0, "as_found": 1.0, "as_left": 0.0, "as_found_in_tolerance": true,
			"days_in_service": 3, "day": 1, "due_day": 6, "on_time": true, "half_run": true, "interval_evidence": true }
		var each: int = var_to_bytes(row).size()
		var log: Array = host.commands.state.cal_log
		for i: int in ceili(5.0 * 1024 * 1024 / each):
			var next: Dictionary = row.duplicate()
			next["day"] = i
			next["due_day"] = i + 5
			next["as_found"] = float(i % 7)
			log.append(next)
		var bytes: PackedByteArray = FarmSync.capture(host.commands.state)
		if bytes.size() <= 4 * 1024 * 1024:
			return "The farm must be over 4 MB: %d" % bytes.size()
		print("  late farm: %d bytes, %d packed" % [bytes.size(), bytes.compress(FileAccess.COMPRESSION_ZSTD).size()])
		var late: Node = _session()
		var late_sync: Node = _sync(late)
		late.join(LOCAL, host.port())
		if not _until(func() -> bool: return late_sync.has_farm()):
			return "Who comes later must have the farm: %s" % [_events]
		var came: int = late.commands.state.cal_log.size()
		var want: int = log.size()
		log.clear()
		return "" if came == want else "%d of %d rows came" % [came, want])


## A farm that packs worse than the link takes is said to be too big, not left unsent.
func test_a_farm_that_packs_too_big_for_the_link_is_said() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		var dice := RandomNumberGenerator.new()
		dice.seed = 1231
		var noise := PackedByteArray()
		noise.resize(CoopSession.MAX_HOST_BYTES + 65536)
		for i: int in range(0, noise.size(), 4):
			noise.encode_u32(i, dice.randi())
		_log.clear()
		host.commands.state.walk_areas["big"] = noise
		host_sync._sent["player_2"] = { "number": 1 }  # it asked for all of it
		host_sync.send_farm()
		var said: bool = _until(func() -> bool: return _came(guest, "too_big").size() == 1)
		host.commands.state.walk_areas.erase("big")
		return "" if said and host_sync.is_too_big() else "The host and the guest must be told: %s" % [_events])


## Slice 1269: the friend hangs up as soon as it is told. What the host is shown must outlast that, until
## a whole farm gets through to somebody.
func test_the_host_still_reads_why_after_the_friend_is_gone() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		host.commands.state.walk_areas["big"] = "x".repeat(FarmSync.MAX_BYTES)
		host_sync._sent["player_2"] = { "number": 1 }  # it asked for all of it
		host_sync.send_farm()
		if not _until(func() -> bool: return host.players.size() == 1):
			return "The friend must be out: %s" % [_events]
		if not SyncScript.TOO_BIG in _events:
			return "The friend must read why: %s" % [_events]
		host_sync.send_farm()  # what player_left asks for, a frame later
		host_sync.tick(1000000)
		var shown: String = CoopUI.strip_text(host.players, "player_1", true, host_sync.is_too_big())
		if not "TOO BIG" in shown:
			return "The host must still read why, not '%s'" % shown
		host.commands.state.walk_areas.erase("big")
		guest.leave()
		FarmCommands.guest = true
		var refused: String = guest.join(LOCAL, host.port())
		if refused != "":
			return "The friend must be able to try again: %s" % refused
		if not _until(func() -> bool: return host.players.size() == 2 and not host_sync.is_too_big()):
			return "Once a farm gets through it must no longer be said: %s, too big %s, %s" % [host.players, host_sync.is_too_big(), _events]
		return "")


func test_a_guest_who_comes_later_or_comes_back_gets_a_whole_farm() -> String:
	return _play_together(func(host: Node, guest: Node, host_sync: Node, _guest_sync: Node) -> String:
		host.commands.state.credits = 321
		host_sync.send_farm()
		var late: Node = _session()
		var late_sync: Node = _sync(late)
		late.join(LOCAL, host.port())
		if not _until(func() -> bool: return late_sync.has_farm()) or _same(host, late) != "":
			return "Who comes later must have the farm: %s" % [_same(host, late)]
		guest.leave()
		FarmCommands.guest = true
		if not _until(func() -> bool: return host.players.size() == 2):
			return "The host must see the first guest go"
		if host_sync._sent.size() != 1:
			return "What a guest who left had must be forgotten: %s" % [host_sync._sent.keys()]
		host.commands.state.credits = 322
		guest.join(LOCAL, host.port())
		if not _until(func() -> bool: return _came(guest, "farm").size() == 1 and guest.commands.state.credits == 322):
			return "Who comes back must get a whole farm: %s" % [_events]
		host.commands.state.credits = 323
		host_sync.send_farm()
		if not _until(func() -> bool: return guest.commands.state.credits == 323 and late.commands.state.credits == 323):
			return "Both must follow the farm"
		return _same(host, guest) + _same(host, late))
