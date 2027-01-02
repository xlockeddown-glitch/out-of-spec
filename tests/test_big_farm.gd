extends "res://tests/coop_net.gd"
## Slice 1269: a farm with thousands of calibrations behind it is saved, opened and joined with every
## row, and every page that reads the rows says the same afterwards.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const FarmTests: GDScript = preload("res://tests/test_farm_sync.gd")
const PATH: String = "user://test_big_farm.save"
## What a careful farm has on about day 670, at the 7.5 a day measured over its first 400.
const ROWS: int = 5000
const DAYS: int = 670
## A certificate some of the rows rest on, for the page that lists what a lost one leaves unproven.
const LOST: String = "lost-1269"

var _helper: RefCounted = FarmTests.new()


## A farm on day DAYS whose log is ROWS long. The rows are ones the game itself wrote, with other days and
## as-founds, each instrument's in the order of its days.
func _old_farm() -> Node:
	var farm: Node = _helper._worn()
	GameClock.elapsed_days = float(DAYS)
	var written: Array = farm.cal_log.duplicate(true)
	var dice := RandomNumberGenerator.new()
	dice.seed = 1269
	var rows: Array[Dictionary] = []
	for i: int in ROWS - written.size():
		var row: Dictionary = written[i % written.size()].duplicate(true)
		var day: int = 1 + i * (DAYS - 10) / ROWS
		row["due_day"] = day + int(row["due_day"]) - int(row["day"])
		row["day"] = day
		row["as_found"] = float(row["as_found"]) + dice.randf_range(-0.5, 0.5) * float(row["mpe"])
		row["as_found_in_tolerance"] = absf(row["as_found"]) <= float(row["mpe"])
		if i % 50 == 0:
			row["sticker"] = CertaintyCase.SOURCE
			row["traceable"] = true
			row["standard_certificate"] = LOST
		rows.append(row)
	rows.append_array(written)
	farm.cal_log = rows
	farm._run_audit(DAYS)
	return farm


## What each page and count that reads the log says.
func _answers(farm: Node) -> Dictionary:
	var out: Dictionary = {
		"reliability": ReliabilityUI.page(farm),
		"stickers": CertaintyCase.records(farm),
		"exposure": DriftExposure.of(farm, DAYS),
		"audit": AuditReport.page(farm, farm.audit_log.size() - 1),
	}
	var chains: Dictionary = {}
	for id: String in farm.unit_ids():
		chains[id] = [farm.traceability_chain(id), farm._last_traceable_record(id)]
	out["chains"] = chains
	out["unproven"] = RecoveryChain.unproven(farm, "sat_salt_set", { "id": LOST, "day": 400 })
	return out


## "" or the first thing two farms don't say alike. The recall comes last: it writes to the log.
func _alike(a: Node, b: Node, recalls: bool = true) -> String:
	# The manager calibrates a few more before the audit.
	if a.cal_log.size() < ROWS or b.cal_log.size() != a.cal_log.size():
		return "there must be %d rows or more, the same on both: %d and %d" % [ROWS, a.cal_log.size(), b.cal_log.size()]
	if var_to_bytes(a.cal_log) != var_to_bytes(b.cal_log):
		return "the rows differ"
	var one: Dictionary = _answers(a)
	var other: Dictionary = _answers(b)
	for what: String in one:
		if var_to_bytes(one[what]) != var_to_bytes(other[what]):
			return "'%s' differs" % what
	if one.stickers.is_empty() or one.unproven.is_empty():
		return "the log must give the pages something to read: %d stickers, %d unproven" % [one.stickers.size(), one.unproven.size()]
	if recalls:
		var standard: String = a.cal_log[0]["standard_id"]
		var back: Array = [a.recall(standard, 1000.0, 500), b.recall(standard, 1000.0, 500)]
		if back[0].is_empty() or var_to_bytes(back[0]) != var_to_bytes(back[1]) or var_to_bytes(a.cal_log) != var_to_bytes(b.cal_log):
			return "a recall reaches %d and %d calibrations" % [back[0].size(), back[1].size()]
	return ""


func _with_old_farm(body: Callable) -> String:
	var held: Array = [GameClock.elapsed_days, GameClock.seconds_per_day, GameClock.paused, SaveGame.farm_open]
	var farm: Node = _old_farm()
	var out: Variant = body.call(farm)
	FarmCommands.guest = false
	farm.free()
	GameClock.elapsed_days = held[0]
	GameClock.seconds_per_day = held[1]
	GameClock.paused = held[2]
	SaveGame.farm_open = held[3]
	return out if out is String else "The test stopped early or did not return a String."


## Through the packed file of today and through the plain one of before, which opens as it always did.
func test_an_old_farm_is_saved_and_opened_with_every_row() -> String:
	return _with_old_farm(func(farm: Node) -> String:
		var data: Dictionary = SaveGame.snapshot().duplicate()
		data["farm"] = farm.farm_to_dict()
		var packed: PackedByteArray = SaveGame.to_file_bytes(data)
		var plain: PackedByteArray = SaveGame.to_bytes(data)
		if packed.size() * 4 > plain.size():
			return "the file must be packed: %d of %d" % [packed.size(), plain.size()]
		for bytes: PackedByteArray in [packed, plain]:
			var read: Dictionary = SaveGame.from_file_bytes(bytes, PATH)
			if not read.has("data"):
				return "the file must open: %s" % [read]
			var opened: Node = _helper._make_state(7)
			var problem: String = opened.farm_from_dict(read["data"]["farm"])
			if problem == "":
				problem = _helper._differs(farm.farm_to_dict(), opened.farm_to_dict(), "after opening")
			if problem == "":
				problem = _alike(farm, opened, bytes == plain)
			opened.free()
			if problem != "":
				return problem
		return "")


## Over a connection, then one more calibration as a part.
func test_a_friend_who_joins_an_old_farm_has_the_hosts_pages() -> String:
	return _with_old_farm(func(farm: Node) -> String:
		var syncs: Array[Node] = []
		var stopped: Array = []
		var host: Node = _session()
		var made: Node = host.commands.state
		host.commands.state = farm
		for session: Node in [host, _session()]:
			var sync: Node = SyncScript.new()
			sync.start(session, session.commands.state)
			sync.stopped.connect(func(text: String) -> void: stopped.append(text))
			syncs.append(sync)
		host.host(0, LOCAL)
		var guest: Node = _sessions[1]
		var copy: Node = guest.commands.state
		FarmCommands.guest = true
		guest.join(LOCAL, host.port())
		var problem: String = ""
		if not _until(func() -> bool: return syncs[1].has_farm()):
			problem = "the friend must have the farm: %s" % [stopped]
		if problem == "":
			problem = _alike(farm, copy, false)
		if problem == "":
			farm.cal_log[0]["traceable"] = not farm.cal_log[0]["traceable"]
			farm._sync_log_marks.erase("cal_log")
			farm.cal_log.append(farm.cal_log.back().duplicate(true))
			farm.cal_log.remove_at(1)
			syncs[0].send_farm()
			if not _until(func() -> bool: return var_to_bytes(copy.cal_log) == var_to_bytes(farm.cal_log)):
				problem = "what changed must come"
			else:
				FarmCommands.guest = false
				problem = _alike(farm, copy)
		host.commands.state = made
		for sync: Node in syncs:
			sync.free()
		return _finish(problem))
