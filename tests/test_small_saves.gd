extends RefCounted
## The save file is packed, a file from before still opens, a damaged one is refused and kept,
## and old audits are shortened without touching what is counted or any calibration record.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const WallScript: GDScript = preload("res://scripts/dome/certificate_wall.gd")
const PATH: String = "user://test_small_saves.save"
const TAILS: Array[String] = ["", ".bak", ".tmp", ".unreadable", ".unreadable2", ".old", ".old.prev", ".new", ".new.tmp"]
## Where the parts of a packed file start.
const AT_VERSION: int = 8
const AT_HASH: int = 12
const AT_SIZE: int = 44
const AT_BODY: int = 48


func _clean_files() -> void:
	for tail: String in TAILS:
		if FileAccess.file_exists(PATH + tail):
			DirAccess.remove_absolute(PATH + tail)


## Runs `body` on the live autoloads and puts them back.
func _with_live(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot().duplicate(true)
	_clean_files()
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	_clean_files()
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


func _put(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _bytes(path: String = PATH) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)


## A packed file with a right hash around any size and body.
func _packed(size: int, body: PackedByteArray) -> PackedByteArray:
	var head: PackedByteArray = SaveGame._head(SaveGame.PACKED_VERSION)
	var sized: PackedByteArray = [0, 0, 0, 0]
	sized.encode_u32(0, size)
	return head + SaveGame._hash(head + sized + body) + sized + body


## A farm with ten audits held, a calibration of everything before each. Every fifth is left to
## slide, so that some are fined. `whole` gets a copy of each report as it was on its day.
func _ten_audits(whole: Array[Dictionary]) -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(424242)
	farm.credits = 1000000
	farm.audit_grace_used = true
	farm.audit_completed.connect(func(report: Dictionary) -> void: whole.append(report.duplicate(true)))
	for number: int in range(1, 11):
		var day: int = number * 5
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day - 1, 12.0)
		if number % 5 != 0:
			for id: String in farm.unit_ids():
				farm.calibrate(id, farm.local_player_id)
		for id: String in farm.standard_ids():
			farm.get_sensor(id).cal_due_day = day + 30
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 6.0)
		farm._run_audit(day)
	return farm


## Runs `body` with the farm of _ten_audits(), a twin that kept every report whole, and those reports.
func _with_audits(body: Callable) -> String:
	var elapsed: float = GameClock.elapsed_days
	var whole: Array[Dictionary] = []
	var farm: GameStateScript = _ten_audits(whole)
	var twin: GameStateScript = GameStateScript.new()
	twin.build_registry()
	var data: Dictionary = farm.farm_to_dict()
	data["audit_log"] = whole.duplicate(true)
	var problem: String = twin.farm_from_dict(data)
	if problem == "" and whole.size() != 10:
		problem = "Ten audits, not %d." % whole.size()
	if problem == "":
		var out: Variant = body.call(farm, twin, whole)
		problem = out if out is String else "The test stopped early or did not return a String."
	farm.free()
	twin.free()
	GameClock.elapsed_days = elapsed
	return problem


# --- The file -----------------------------------------------------------------

func test_a_save_file_is_packed_and_holds_the_same_farm() -> String:
	return _with_live(func() -> String:
		GameState.credits = 4242
		var data: Dictionary = SaveGame.snapshot()
		var problem: String = SaveGame._write_data(data, PATH)
		var bytes: PackedByteArray = _bytes()
		var plain: PackedByteArray = SaveGame.to_bytes(data)
		if problem != "" or bytes.decode_u32(AT_VERSION) != 2 or bytes.size() * 2 > plain.size():
			return "A new farm must be packed to less than half: %d of %d bytes. %s" % [bytes.size(), plain.size(), problem]
		var read: Dictionary = SaveGame.read_file(PATH)
		return "" if read.has("data") and var_to_bytes(read["data"]) == var_to_bytes(data) else "It must hold the same, to the last bit: %s" % read.get("problem", ""))


## Co-op packs on its way (CoopSync), and a guest on today's build knows only the plain form.
func test_co_op_still_sends_the_plain_form() -> String:
	return _with_live(func() -> String:
		var sent: PackedByteArray = FarmSync.capture()
		if sent.decode_u32(AT_VERSION) != 1 or SaveGame.from_bytes(sent, "sync").has("problem"):
			return "What a guest gets must stay version 1."
		var packed: Dictionary = SaveGame.from_bytes(SaveGame.to_file_bytes(SaveGame.snapshot()), "sync")
		return "" if packed.has("problem") else "A guest unpacks no save file: its size was never agreed.")


func test_a_file_from_before_opens_and_is_kept_by_the_first_save() -> String:
	return _with_live(func() -> String:
		GameState.credits = 4242
		GameClock.elapsed_days = 11.25
		var before: PackedByteArray = SaveGame.to_bytes(SaveGame.snapshot())
		_put(PATH, before)
		GameState.credits = 1
		var problem: String = SaveGame.continue_farm(PATH)
		SaveGame.farm_open = false
		if problem != "" or GameState.credits != 4242 or GameClock.elapsed_days != 11.25 or _bytes() != before:
			return "It must open as it was, and not be rewritten by it: %s" % problem
		var opened: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		problem = SaveGame.write(PATH)
		if problem != "" or _bytes(PATH + ".bak") != before or _bytes().decode_u32(AT_VERSION) != 2:
			return "The first save must pack the farm and keep the old file as it was: %s" % problem
		GameState.credits = 1
		problem = SaveGame.read(PATH)
		return "" if problem == "" and var_to_bytes(GameState.farm_to_dict()) == opened else "It must open again the same: %s" % problem)


func test_one_wrong_byte_anywhere_is_refused_and_the_file_kept() -> String:
	return _with_live(func() -> String:
		if SaveGame.write(PATH) != "":
			return "Setup: the farm must save."
		var good: PackedByteArray = _bytes()
		var spots: Array[int] = [0, AT_VERSION - 1, AT_VERSION, AT_VERSION + 3, AT_HASH, AT_SIZE - 1, AT_SIZE, AT_SIZE + 3,
			AT_BODY, AT_BODY + 4, good.size() / 2, good.size() - 1]
		GameState.credits = 777
		for at: int in spots:
			for flip: int in [1, 3, 0x80, 0xFF]:  # 3 turns version 2 into 1
				var bad: PackedByteArray = good.duplicate()
				bad[at] ^= flip
				_put(PATH, bad)
				if SaveGame.read(PATH) == "" or GameState.credits != 777:
					return "Byte %d changed by %d must be refused." % [at, flip]
		for bad: PackedByteArray in [good.slice(0, AT_SIZE), good.slice(0, AT_BODY), good.slice(0, AT_BODY + 1), good.slice(0, -1), good + PackedByteArray([0])]:
			_put(PATH, bad)
			if SaveGame.read(PATH) == "" or GameState.credits != 777:
				return "A file of %d of %d bytes must be refused." % [bad.size(), good.size()]
			if SaveGame.write(PATH) != "" or _bytes(PATH + ".unreadable") != bad or FileAccess.file_exists(PATH + ".bak"):
				return "A damaged file must be set aside whole, not lost and not the backup."
			_clean_files()
		return "")


func test_a_newer_file_is_refused_with_its_version_and_kept() -> String:
	return _with_live(func() -> String:
		SaveGame.write(PATH)
		var newer: PackedByteArray = _bytes()
		newer.encode_u32(AT_VERSION, 3)
		_put(PATH, newer)
		var problem: String = SaveGame.read(PATH)
		if not problem.contains("version 3") or not problem.contains("versions 1 to 2"):
			return "It must say which versions: %s" % problem
		return "" if SaveGame.write(PATH) == "" and _bytes(PATH + ".unreadable") == newer else "It must be kept.")


## A whole file with a right hash can still lie about its size.
func test_a_file_may_not_ask_for_all_the_memory() -> String:
	return _with_live(func() -> String:
		var payload: PackedByteArray = var_to_bytes(SaveGame.snapshot())
		var body: PackedByteArray = payload.compress(FileAccess.COMPRESSION_ZSTD)
		if SaveGame.from_file_bytes(_packed(payload.size(), body), "test").has("problem"):
			return "Setup: with the right size it must load."
		for size: int in [0, payload.size() - 1, payload.size() + 1, 0xFFFFFFFF]:
			if SaveGame.from_file_bytes(_packed(size, body), "test").get("problem", "") != "test is damaged.":
				return "A size of %d must be refused." % size
		if SaveGame.from_file_bytes(_packed(payload.size(), payload), "test").get("problem", "") != "test is damaged.":
			return "A body that isn't packed must be refused."
		# A small file that would really unpack to more than the limit is refused before it does.
		var huge: PackedByteArray = []
		huge.resize(SaveGame.MOST_UNPACKED + 4)
		var bomb: PackedByteArray = _packed(huge.size(), huge.compress(FileAccess.COMPRESSION_ZSTD))
		return "" if SaveGame.from_file_bytes(bomb, "test")["problem"] == "test is damaged." else "It must not be unpacked: %d bytes." % bomb.size())


## A farm too big to be unpacked again is written plain, never as a file nobody can open.
func test_a_farm_over_the_limit_is_written_plain() -> String:
	var huge: PackedByteArray = []
	huge.resize(SaveGame.MOST_UNPACKED)
	var bytes: PackedByteArray = SaveGame.to_file_bytes({ "blob": huge })
	return "" if bytes.decode_u32(AT_VERSION) == 1 and bytes.size() > SaveGame.MOST_UNPACKED else "Over the limit it must be the plain form."


# --- Old audits ---------------------------------------------------------------

func test_ten_audits_two_whole_and_all_counted() -> String:
	return _with_audits(func(farm: GameStateScript, twin: GameStateScript, whole: Array[Dictionary]) -> String:
		if farm.audit_log.size() != 10:
			return "No report may be dropped: %d." % farm.audit_log.size()
		var fined: int = 0
		for i: int in 10:
			var want: Dictionary = whole[i].duplicate(true)
			fined += int(want["total_fine"] > 0)
			if want["lines"].is_empty():
				return "Setup: an audit has lines on its day."
			if i < 8:
				for key: String in ["lines", "interlocks", "tire_check"]:
					want.erase(key)
			if var_to_bytes(farm.audit_log[i]) != var_to_bytes(want):
				return "Report %d must be %s, not %s" % [i, want, farm.audit_log[i]]
		if fined == 0 or fined == 10:
			return "Setup: some audits pass and some are fined, not %d." % fined
		if var_to_bytes(farm.audit_log).size() * 3 > var_to_bytes(whole).size():
			return "Ten audits must take a third at most."
		if WallScript.earned_from(farm) != WallScript.earned_from(twin) or WallScript.earned_from(farm).is_empty():
			return "The certificate wall must be the same."
		for one: GameStateScript in [farm, twin]:
			one.quest_state[TransferCase.AFTER] = { "done": 12 }
			one.lab_xp = 0
			one._credit_lab_from_logs()
		if farm.lab_xp != twin.lab_xp or farm.lab_xp <= 0:
			return "The lab credit must be the same: %d and %d." % [farm.lab_xp, twin.lab_xp]
		for day: int in [15, 16, 51]:
			if TransferCase.is_due(farm, day) != TransferCase.is_due(twin, day) or TransferCase.is_due(farm, day) != (day > 15):
				return "Form T-4 must be due as before on day %d." % day
		return "")


## Opening a farm from before shortens what it has, and nothing else about it changes.
func test_an_old_save_is_shortened_when_it_opens() -> String:
	return _with_live(func() -> String:
		return _with_audits(func(_farm: GameStateScript, twin: GameStateScript, whole: Array[Dictionary]) -> String:
			_put(PATH, SaveGame.to_bytes({ "clock": { "elapsed_days": GameClock.elapsed_days }, "farm": twin.farm_to_dict() }))
			var problem: String = SaveGame.read(PATH)
			if problem != "" or GameState.audit_log.size() != 10:
				return "It must open with ten audits: %s" % problem
			for i: int in 10:
				if GameState.audit_log[i].has("lines") != (i >= 8) or GameState.audit_log[i]["total_fine"] != whole[i]["total_fine"]:
					return "Only the newest two keep their lines (report %d)." % i
			return "" if var_to_bytes(GameState.cal_log) == var_to_bytes(twin.cal_log) and GameState._cal_index_at_last_audit == twin._cal_index_at_last_audit \
				else "The calibration log must be every row, in its place."))


## The recall reads calibration records alone, however far back it reaches.
func test_a_recall_over_ten_audits_flags_the_same_rows() -> String:
	return _with_audits(func(farm: GameStateScript, twin: GameStateScript, _whole: Array[Dictionary]) -> String:
		var standard: String = farm.steering.calibrated_by
		var error: float = farm.steering.mpe * 3.0
		var rows: Array[int] = [farm.recall(standard, error, 1).size(), twin.recall(standard, error, 1).size()]
		if rows[0] != rows[1] or rows[0] < 5 or not farm.cal_log.any(func(row: Dictionary) -> bool: return row.get("suspect", false) and int(row["day"]) < 10):
			return "The recall must reach the first audit, the same in both: %s rows." % [rows]
		return "" if var_to_bytes(farm.cal_log) == var_to_bytes(twin.cal_log) and farm.suspect_units == twin.suspect_units else "The same rows must be suspect.")


## A guest is sent the shortened reports, and hears each audit once.
func test_a_guest_hears_an_audit_once() -> String:
	var held: bool = FarmCommands.guest
	var problem: String = _with_audits(func(farm: GameStateScript, _twin: GameStateScript, _whole: Array[Dictionary]) -> String:
		var guest: GameStateScript = GameStateScript.new()
		guest.build_registry()
		var heard: Array[Dictionary] = []
		guest.audit_completed.connect(func(report: Dictionary) -> void: heard.append(report))
		var sent: PackedByteArray = FarmSync.capture(farm)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(55, 6.0)
		farm._run_audit(55)
		var later: PackedByteArray = FarmSync.capture(farm)
		FarmCommands.guest = true
		var out: String = FarmSync.join(sent, guest)
		if out == "" and not heard.is_empty():
			out = "A guest who joins hears no old audit."
		for i: int in 2:
			out += FarmSync.update(later, guest)
		if out == "" and (heard.size() != 1 or int(heard[0]["day"]) != 55 or heard[0]["lines"].is_empty()):
			out = "The new audit is heard once, with its lines: %d heard." % heard.size()
		if out == "" and var_to_bytes(guest.audit_log) != var_to_bytes(farm.audit_log):
			out = "The guest's audits must be the host's."
		FarmCommands.guest = false
		guest.free()
		return out)
	FarmCommands.guest = held
	return problem
