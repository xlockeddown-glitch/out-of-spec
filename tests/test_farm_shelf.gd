extends "res://tests/coop_net.gd"
## Several farms on one PC: each opens as it was, saves only itself, and is never deleted
## or written over. Everything here happens in a folder of the test's own.

const SyncScript: GDScript = preload("res://scripts/autoload/CoopSync.gd")
const TitleScript: GDScript = preload("res://scripts/ui/title_menu.gd")
const LongRecal: GDScript = preload("res://tests/test_long_recal.gd")
const Collapse: GDScript = preload("res://tests/test_collapse.gd")
const DIR: String = "user://test_farm_shelf/"
const ONE: String = DIR + "farm.save"
const TWO: String = DIR + "farm_2.save"
const THREE: String = DIR + "farm_3.save"
const EARLIER: String = DIR + "farm.save.old"
const INDEX: String = DIR + FarmShelf.INDEX

## A new farm's data, made once: GameState.new_farm() takes most of a second.
static var _made: Dictionary = {}
## The seed of the farm in memory before the test. Loading another seed is as slow, so farms
## share it unless a test is about whose is whose.
var _seed: int = 0


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for inside: String in DirAccess.get_directories_at(folder):
		_clear(folder.path_join(inside))
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


## Runs `body` on the live autoloads with an empty shelf, and puts them back.
func _on_a_shelf(body: Callable) -> String:
	var held: Dictionary = SaveGame.snapshot()
	_seed = held["farm"]["world_seed"]
	var shelf: FarmShelf = SaveGame.shelf
	var args: PackedStringArray = SaveGame.user_args
	var scene: String = SaveGame.open_scene
	var open: bool = SaveGame.farm_open
	var open_path: String = SaveGame.open_path
	var clock: Array = [GameClock.paused, GameClock.seconds_per_day]
	var note: String = CoopScenes._note
	var offer: bool = PickerUI.offer_next
	_clear(DIR)
	DirAccess.make_dir_absolute(DIR)
	SaveGame.shelf = FarmShelf.new(DIR)
	SaveGame.user_args = PackedStringArray()
	SaveGame.farm_open = false
	# A body that stops on a script error returns null, which must not pass.
	var out: Variant = body.call()
	var problem: String = out if out is String else "The test stopped early or did not return a String."
	_clear(DIR)
	SaveGame.shelf = shelf
	SaveGame.user_args = args
	SaveGame.farm_open = open
	SaveGame.open_path = open_path
	SaveGame.open_scene = scene
	SaveGame._autosave_queued = false
	GameClock.paused = clock[0]
	GameClock.seconds_per_day = clock[1]
	CoopScenes._note = note
	PickerUI.offer_next = offer
	var back: String = SaveGame.restore(held)
	return problem if problem != "" else back


## A farm file as an earlier build wrote it, SaveGame's bytes and no index. The farm is in memory too, but not open.
## Those builds had no list of the small games somebody has shown (ShownFirst).
func _put_farm(path: String, credits: int, day: int, xp: int = 0, world_seed: int = _seed) -> void:
	if _made.is_empty():
		GameState.new_farm()
		GameState.gem_state.erase(ShownFirst.KEY)
		_made = SaveGame.snapshot().duplicate(true)
	var data: Dictionary = _made.duplicate(true)
	data["clock"]["elapsed_days"] = day - 1 + 0.25
	data["farm"].merge({ "credits": credits, "lab_xp": xp, "world_seed": world_seed }, true)
	SaveGame.restore(data)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(SaveGame.to_bytes(SaveGame.snapshot()))
	file.close()


func _put_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## Every file under `folder`, and what is in it.
func _files(folder: String = DIR) -> Dictionary:
	var out: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		out[folder.path_join(file)] = FileAccess.get_file_as_bytes(folder.path_join(file))
	for inside: String in DirAccess.get_directories_at(folder):
		out.merge(_files(folder.path_join(inside)))
	return out


## The credits in the farm at `path`, or -1 when it does not load.
func _credits_in(path: String) -> int:
	var found: Dictionary = SaveGame.read_file(path)
	return found["data"]["farm"]["credits"] if found.has("data") else -1


func _names() -> Array:
	return SaveGame.farms().map(func(farm: Dictionary) -> String: return farm["name"])


## Puts `count` farms on the shelf with 100, 200, 300... credits, each opened and saved once,
## so each has a backup and is in the index. Returns "" or why not.
func _start(count: int, own_seeds: bool = false) -> String:
	for i: int in count:
		var path: String = SaveGame.shelf.free_path()
		_put_farm(path, 100 * (i + 1), 1, 0, 1000 + i if own_seeds else _seed)
		var problem: String = SaveGame.continue_farm(path)
		if problem == "":
			problem = SaveGame.write()
		if problem != "":
			return "%s: %s" % [path, problem]
	SaveGame.farm_open = false
	return ""


class CountingShelf extends FarmShelf:
	var files_read: int = 0
	var folders_read: int = 0

	func _files() -> PackedStringArray:
		files_read += 1
		return PackedStringArray(["farm.save.old.new", "farm_2.save.bak", "farm_21.save.new.tmp"])

	func _removed_folders() -> PackedStringArray:
		folders_read += 1
		var gone := PackedStringArray()
		for n: int in range(3, 21):
			gone.append("farm_%d.save_123_2" % n)
		return gone


func test_a_free_slot_lists_each_folder_once() -> String:
	var shelf := CountingShelf.new(DIR)
	var path: String = shelf.free_path()
	if path != DIR + "farm_21.save" or shelf.files_read != 1 or shelf.folders_read != 1:
		return "Free slot %s took %d file and %d folder lists." % [path, shelf.files_read, shelf.folders_read]
	return ""


func test_the_one_farm_of_an_earlier_build_opens_with_nothing_moved() -> String:
	return _on_a_shelf(func() -> String:
		if SaveGame.exists() or SaveGame.farm_path() != ONE or not SaveGame.farms().is_empty():
			return "Before any farm there is only the first place"
		_put_farm(ONE, 4321, 12, 500)
		var level: int = GameState.lab_level()
		var world: int = GameState.world_seed
		var whole: PackedByteArray = var_to_bytes(GameState.farm_to_dict())
		var before: Dictionary = _files()
		GameState.credits = 1
		GameState.tilled_cells[Vector3i(1, 0, 1)] = true
		var farms: Array[Dictionary] = SaveGame.farms()
		if farms.size() != 1 or farms[0]["path"] != ONE or farms[0]["name"] != FarmShelf.NAMES[0] or not farms[0]["loads"]:
			return "It must be on the shelf: %s" % [farms]
		if farms[0]["day"] != 12 or farms[0]["credits"] != 4321 or farms[0]["level"] != level or level < 2 or farms[0]["played"] <= 0.0:
			return "Its own day, level, credits and date: %s" % [farms]
		if _files() != before:
			return "Looking at the shelf must change no file"
		var problem: String = SaveGame.continue_farm()
		if problem != "" or not SaveGame.farm_open or GameState.world_seed != world or var_to_bytes(GameState.farm_to_dict()) != whole:
			return "It must open exactly as it was: %s" % problem
		if FileAccess.get_file_as_bytes(ONE) != before[ONE]:
			return "Opening it must not rewrite it"
		return "" if SaveGame.write() == "" and FileAccess.get_file_as_bytes(ONE + ".bak") == before[ONE] else "It saves where it always did, with the save before as .bak")


func test_a_set_aside_farm_is_back_and_no_new_farm_replaces_it() -> String:
	return _on_a_shelf(func() -> String:
		_put_farm(ONE, 20, 5)
		_put_farm(EARLIER, 10, 40)
		if _names() != [FarmShelf.NAMES[0], "Earlier farm"]:
			return "Both are on the shelf: %s" % [_names()]
		_put_text(INDEX, "{\"farms\": {\"farm.save.old\": {\"played\": 9e9}}}")
		if SaveGame.farm_path() != ONE:
			return "Continue opens the farm it always did, however new the other's file is"
		DirAccess.remove_absolute(INDEX)
		var kept: Dictionary = _files()
		for i: int in 2:
			var problem: String = SaveGame.start_new()
			if problem != "":
				return problem
		SaveGame.farm_open = false
		for path: String in kept:
			if FileAccess.get_file_as_bytes(path) != kept[path]:
				return "Two new farms must leave %s alone" % path
		if SaveGame.farms().size() != 4 or not FileAccess.file_exists(TWO) or not FileAccess.file_exists(THREE):
			return "Each new farm has a place of its own: %s" % [_files().keys()]
		if SaveGame.continue_farm(EARLIER) != "" or GameState.credits != 10:
			return "The earlier farm must open"
		GameState.credits = 11
		SaveGame._autosave()
		if _credits_in(EARLIER) != 11 or _credits_in(EARLIER + ".bak") != 10 or _credits_in(ONE) != 20:
			return "Played on, it saves itself and not the first farm"
		SaveGame.farm_open = false
		return "" if SaveGame.farm_path() == EARLIER else "Continue opens the one played last")


func test_a_new_farm_cut_short_by_an_earlier_build_loses_neither_old_one() -> String:
	return _on_a_shelf(func() -> String:
		# Stopped after both farms were moved aside and before the new one was placed.
		_put_farm(EARLIER, 20, 5)
		_put_farm(EARLIER + ".prev", 10, 40)
		_put_farm(ONE + ".new", 5, 1)
		if _names() != ["Earlier farm", "Older farm"] or SaveGame.farm_path() != EARLIER:
			return "Both are there, the newer one first: %s" % [_names()]
		var problem: String = SaveGame.start_new()
		SaveGame.farm_open = false
		return "" if problem == "" and _credits_in(EARLIER) == 20 and _credits_in(EARLIER + ".prev") == 10 else "A new farm must delete neither: %s %s" % [problem, _files().keys()])


func test_the_farm_lock_never_takes_the_port_friends_join_on() -> String:
	for band: int in 3:
		for number: int in 6000:
			var port: int = SaveGame._farm_port(band, number)
			if port == CoopSession.DEFAULT_PORT or port < 10000 + 6000 * band or port >= 16000 + 6000 * band:
				return "Band %d, number %d must not give port %d." % [band, number, port]
	return ""


func test_a_new_farm_cannot_replace_one_whose_older_farm_is_open() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(1)
		if problem != "":
			return problem
		_put_farm(EARLIER, 700, 1, 0, _seed)
		SaveGame.farm_open = false
		var other: Node = preload("res://scripts/autoload/SaveGame.gd").new()
		var held: RefCounted = other._lock_farm(EARLIER)
		var before: Dictionary = _files()
		if held == null:
			problem = "The other window could not open the older farm."
		elif SaveGame.start_new(ONE) == "" or _files() != before:
			problem = "A new farm must not move files the other window has open."
		held = null
		if problem == "" and SaveGame.start_new(ONE) != "":
			problem = "Once the other window closes, the new farm must start."
		SaveGame.farm_open = false
		other.free()
		return problem)


func test_a_cut_off_new_farm_leaves_nothing_behind() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(1)
		if problem != "":
			return problem
		SaveGame.farm_open = false
		_put_farm(ONE + ".new.tmp", 5, 1, 0, _seed)
		if SaveGame.start_new(ONE) != "":
			return "The new farm must start."
		SaveGame.farm_open = false
		for file: String in _files():
			if ".new" in file:
				return "%s was left beside the farm." % file
		return "")


func test_only_one_window_can_write_a_farm_until_it_closes() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "" or SaveGame.continue_farm(ONE) != "":
			return "The first window could not open its farm: " + problem
		GameState.credits = 123
		if SaveGame.write() != "":
			return "The owner must be able to save."
		var other: Node = preload("res://scripts/autoload/SaveGame.gd").new()
		other.shelf = FarmShelf.new(DIR)
		other.user_args = PackedStringArray()
		(Engine.get_main_loop() as SceneTree).root.add_child(other)
		var before: Dictionary = _files()
		GameState.credits = 999
		var refused: bool = other.continue_farm(ONE) != "" and not other.farm_open and GameState.credits == 999
		refused = refused and other.write(ONE) != "" and other.start_new(ONE) != "" and other.remove_farm(ONE) != ""
		if not refused or _files() != before:
			problem = "The other window must leave the open farm and its backup alone."
		elif other.continue_farm(TWO) != "" or GameState.credits != 200:
			problem = "The other farm must still open."
		SaveGame.farm_open = false
		if problem == "" and (other.continue_farm(ONE) != "" or GameState.credits != 123 or other.write() != ""):
			problem = "After closing, the next window must own the latest save."
		other.free()
		if problem == "" and SaveGame.continue_farm(ONE) != "":
			problem = "Closing the window must release its farm."
		SaveGame.farm_open = false
		return problem)


func test_two_windows_cannot_start_a_farm_in_the_same_free_place() -> String:
	return _on_a_shelf(func() -> String:
		_put_farm(ONE, 100, 1)
		var path: String = SaveGame.shelf.free_path()
		var writer := SaveGame._lock_farm(path)
		if writer == null or path != TWO:
			return "The first window must lock the next free place."
		var other: Node = preload("res://scripts/autoload/SaveGame.gd").new()
		other.shelf = FarmShelf.new(DIR)
		other.user_args = PackedStringArray()
		var before: Dictionary = _files()
		var problem: String = other.start_new()
		other.free()
		return "" if problem == SaveGame.FARM_BUSY and _files() == before else "The second window must leave the shelf alone.")


## The first lookup saw a free slot. Another window saved and closed before we locked it.
class StaleShelf extends FarmShelf:
	var first: String
	var rechecked: bool = false

	func free_path() -> String:
		if first.is_empty():
			rechecked = true
			return super()
		var path := first
		first = ""
		return path


func test_a_slot_filled_before_the_lock_is_checked_again() -> String:
	return _on_a_shelf(func() -> String:
		var shelf := StaleShelf.new(DIR)
		shelf.first = SaveGame.shelf.free_path()
		_put_farm(ONE, 123, 1)
		var before := _files()
		SaveGame.shelf = shelf
		if SaveGame.start_new() != SaveGame.FARM_BUSY or not shelf.rechecked or _files() != before:
			return "The second window must leave the newly saved farm alone."
		return "")


func test_two_farms_each_keep_only_their_own_day() -> String:
	return _on_a_shelf(func() -> String:
		if SaveGame.start_new() != "" or SaveGame.start_new() != "":
			return "Two farms must start"
		var seeds: Dictionary = { TWO: GameState.world_seed }
		for path: String in [ONE, TWO]:
			if SaveGame.continue_farm(path) != "":
				return "%s must open" % path
			seeds[path] = GameState.world_seed
			GameState.credits = 100 if path == ONE else 200
			GameState.tilled_cells[Vector3i(1 if path == ONE else 2, 0, 0)] = true
			GameClock.elapsed_days = 1.25 if path == ONE else 2.25
			SaveGame._autosave()
			SaveGame.farm_open = false  # back at the title
		if seeds[ONE] == seeds[TWO]:
			return "Each farm has a seed of its own, which this PC's pins and seen quests go by"
		for path: String in [ONE, TWO]:
			var mine: int = 1 if path == ONE else 2
			if SaveGame.continue_farm(path) != "" or GameState.world_seed != seeds[path]:
				return "%s must open as itself" % path
			if GameState.credits != 100 * mine or GameState.tilled_cells.keys() != [Vector3i(mine, 0, 0)] or SaveGame.farms()[mine - 1]["day"] != mine + 1:
				return "%s has something of the other farm" % path
			SaveGame.farm_open = false
		# With no farm open nothing is saved, whatever is still in memory.
		var before: Dictionary = _files()
		SaveGame._on_day_started()
		SaveGame._autosave()
		return "" if _files() == before else "At the title nothing may be saved")


func test_five_farms_and_a_clear_no_to_the_sixth() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(FarmShelf.MOST)
		if problem != "":
			return problem
		if _names() != FarmShelf.NAMES or FarmShelf.NAMES.size() != FarmShelf.MOST:
			return "Five farms, each with a name: %s" % [_names()]
		var before: Dictionary = _files()
		var seed_now: int = GameState.world_seed
		problem = SaveGame.start_new()
		if not str(FarmShelf.MOST) in problem or problem != SaveGame.new_farm_problem() or SaveGame.farm_open:
			return "The sixth must be refused, and say why: %s" % problem
		if _files() != before or GameState.world_seed != seed_now:
			return "A refused farm changes nothing"
		if SaveGame.remove_farm(THREE) != "" or SaveGame.start_new() != "" or FileAccess.file_exists(THREE):
			return "With one removed there is room again, in a place of its own"
		SaveGame.farm_open = false
		var names: Array = FarmShelf.NAMES.duplicate()
		names.remove_at(2)
		names.append("Farm %d" % (FarmShelf.MOST + 1))
		return "" if _names() == names and SaveGame.farms()[-1]["credits"] != 300 else "The new farm takes nothing of the removed one's: %s" % [_names()])


func test_a_save_that_stops_halfway_leaves_every_farm_able_to_open() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(3)
		if problem != "":
			return problem
		for path: String in [ONE, TWO, THREE]:
			var credits: int = _credits_in(path)
			# Stopped between the two renames.
			DirAccess.rename_absolute(path, path + ".tmp")
			if SaveGame.farms().size() != 3 or SaveGame.continue_farm(path) != "" or GameState.credits != credits:
				return "%s must open from its temporary file" % path
			SaveGame.farm_open = false
			if not FileAccess.file_exists(path) or FileAccess.file_exists(path + ".tmp"):
				return "Continue must put the recovered file back in place."
			# Stopped while writing: half a temporary file beside the whole save.
			_put_text(path + ".tmp", "half")
			if SaveGame.continue_farm(path) != "" or GameState.credits != credits or SaveGame.write() != "":
				return "Half a temporary file must not matter to %s" % path
			SaveGame.farm_open = false
		# A new farm that was written but never placed is no farm, and is in nobody's way.
		_put_farm(DIR + "farm_4.save.new", 1, 1)
		if SaveGame.farms().size() != 3 or SaveGame.start_new() != "" or not FileAccess.file_exists(DIR + "farm_4.save"):
			return "The next new farm takes that place"
		return "")


func test_a_write_that_fails_costs_no_farm() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "":
			return problem
		SaveGame.continue_farm(TWO)
		var before: Dictionary = _files()
		# A folder in the way of the temporary file stops the write.
		DirAccess.make_dir_absolute(TWO + ".tmp")
		GameState.credits = 999
		problem = SaveGame.write()
		DirAccess.remove_absolute(TWO + ".tmp")
		if problem == "" or _files() != before:
			return "A save that fails must say so and change nothing"
		# The same for a new farm, which must leave no half of itself.
		DirAccess.make_dir_absolute(THREE + ".new.tmp")
		problem = SaveGame.start_new()
		DirAccess.remove_absolute(THREE + ".new.tmp")
		if problem == "" or SaveGame.farm_open or SaveGame.open_path != "" or _files() != before:
			return "A new farm that fails must not open, and changes nothing"
		if SaveGame.farm_path() != TWO:
			return "Continue still opens the farm played last"
		# The index can't be written: the farm is saved all the same.
		SaveGame.continue_farm(ONE)
		DirAccess.make_dir_absolute(INDEX + ".tmp")
		GameState.credits = 101
		problem = SaveGame.write()
		var renamed: String = SaveGame.rename_farm(ONE, "New name")
		DirAccess.remove_absolute(INDEX + ".tmp")
		if problem != "" or _credits_in(ONE) != 101:
			return "The farm matters more than the index: %s" % problem
		return "" if renamed != "" else "A name that was not kept must say so")


## A full disk may show only as the file closes, when FileAccess no longer tells: the file
## is then short, and reading it back is what finds out.
func test_a_file_that_does_not_read_back_replaces_no_save() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(1)
		if problem != "" or SaveGame.continue_farm(ONE) != "":
			return "A farm must open: %s" % problem
		var before: Dictionary = _files()
		SaveGame.read_back = func(path: String) -> PackedByteArray: return FileAccess.get_file_as_bytes(path).slice(0, 4096)
		GameState.credits = 999
		var said: Array[String] = [SaveGame.write(), SaveGame.start_new()]
		SaveGame.read_back = FileAccess.get_file_as_bytes
		if "" in said:
			return "A short file must not count as saved: %s" % [said]
		for path: String in before:
			if FileAccess.get_file_as_bytes(path) != before[path]:
				return "%s must be as it was" % path
		return "" if _names().size() == 1 and SaveGame.continue_farm(ONE) == "" and GameState.credits == 100 else "The farm still opens")


func test_a_damaged_farm_costs_the_others_nothing() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(3)
		if problem != "":
			return problem
		# The last one played, with nothing to fall back on.
		_put_text(THREE, "damaged")
		DirAccess.remove_absolute(THREE + ".bak")
		var before: Dictionary = _files()
		var farms: Array[Dictionary] = SaveGame.farms()
		if farms.size() != 3 or farms[2]["loads"] or farms[2]["problem"] == "" or farms[2]["day"] != 1:
			return "It stays on the shelf, says why, and its last known day: %s" % [farms]
		if not farms[0]["loads"] or not farms[1]["loads"]:
			return "The others are fine"
		if SaveGame.farm_path() != THREE or SaveGame.continue_farm() == "" or SaveGame.farm_open:
			return "Continue must say it won't load, not open another farm instead"
		if _files() != before:
			return "Trying must change nothing"
		problem = SaveGame.start_new()
		SaveGame.farm_open = false
		if problem != "" or FileAccess.get_file_as_bytes(THREE) != before[THREE] or not FileAccess.file_exists(DIR + "farm_4.save"):
			return "A new farm must leave the damaged file where it is: %s" % problem
		# With a backup the farm opens from it, and the damaged file is kept too.
		_put_text(TWO, "damaged")
		farms = SaveGame.farms()
		if not farms[1]["loads"] or farms[1]["problem"] == "":
			return "The save before must stand in: %s" % [farms[1]]
		if SaveGame.continue_farm(TWO) != "" or SaveGame.write() != "" or not FileAccess.file_exists(TWO + ".unreadable"):
			return "It plays on, with the damaged file set aside"
		return "" if _credits_in(ONE) == 100 else "The first farm must be as it was")


func test_a_lost_or_broken_index_loses_no_farm() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(3)
		if problem == "":
			problem = SaveGame.rename_farm(TWO, "Mum's farm")
		if problem != "":
			return problem
		SaveGame.continue_farm(ONE)
		SaveGame.farm_open = false
		_put_text(INDEX, "{ broken")
		if SaveGame.farms()[1]["name"] != "Mum's farm":
			return "The index before still knows the names"
		for text: String in ["", "{ broken", "[]", "{}", "{\"farms\": 5}", "{\"last\": 7, \"farms\": {\"farm.save\": 3, \"farm_2.save\": {\"name\": 9, \"day\": \"x\", \"played\": \"y\"}, \"../x\": {}}}",
				"{\"last\": \"farm_9.save\", \"farms\": {\"farm_9.save\": {\"name\": \"Gone\"}}}"]:
			for tail: String in [".tmp", ".bak"]:
				DirAccess.remove_absolute(INDEX + tail)
			_put_text(INDEX, text)
			if text == "":
				DirAccess.remove_absolute(INDEX)
			var farms: Array[Dictionary] = SaveGame.farms()
			if _names() != FarmShelf.NAMES.slice(0, 3) or not farms.all(func(farm: Dictionary) -> bool: return farm["loads"] and farm["day"] == 1 and farm["played"] > 0.0):
				return "With the index %s every farm is still there: %s" % [text, farms]
			if not FileAccess.file_exists(SaveGame.farm_path()):
				return "With the index %s Continue still opens a farm" % text
		if SaveGame.continue_farm(TWO) != "" or GameState.credits != 200:
			return "And they open"
		SaveGame.farm_open = false
		return "" if SaveGame.farm_path() == TWO else "The index is made again as they are played")


func test_a_removed_farm_is_moved_whole_and_never_deleted() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(3)
		if problem == "":
			problem = SaveGame.rename_farm(TWO, "Doomed")
		if problem != "":
			return problem
		_put_farm(EARLIER, 10, 40)
		_put_text(TWO + ".unreadable", "old damage")
		SaveGame.continue_farm(TWO)
		var before: Dictionary = _files()
		if SaveGame.remove_farm(TWO) == "" or SaveGame.remove_farm("user://other.save") == "" or SaveGame.remove_farm(TWO + ".bak") == "" or _files() != before:
			return "Only a farm that is on the shelf and not open can go"
		SaveGame.farm_open = false
		problem = SaveGame.remove_farm(TWO)
		if problem != "" or _names() != [FarmShelf.NAMES[0], FarmShelf.NAMES[2], "Earlier farm"]:
			return "It must be off the shelf: %s %s" % [problem, _names()]
		var after: Dictionary = _files()
		for path: String in before:
			if path.get_file().begins_with(FarmShelf.INDEX):
				continue
			var now: Array = after.keys().filter(func(at: String) -> bool: return at.get_file() == path.get_file())
			if now.size() != 1 or after[now[0]] != before[path] or now[0].contains("/" + FarmShelf.REMOVED + "/") != path.begins_with(TWO):
				return "%s must be whole, in the folder only if it was that farm's: %s" % [path, now]
		# Another window may still have the removed farm open, so its place is not used again.
		if SaveGame.farm_path() == TWO or SaveGame.start_new() != "" or FileAccess.file_exists(TWO) or _names() != [FarmShelf.NAMES[0], FarmShelf.NAMES[2], FarmShelf.NAMES[3], "Earlier farm"]:
			return "A new farm takes neither the removed one's place nor its name: %s" % [_names()]
		SaveGame.farm_open = false
		# Put back by hand and removed again in the same second: a folder of its own.
		_put_farm(TWO, 10, 40)
		if SaveGame.remove_farm(TWO) != "" or DirAccess.get_directories_at(DIR + FarmShelf.REMOVED).size() != 2:
			return "One removed farm must not land on another"
		# The first farm goes without the one set aside from it.
		if SaveGame.remove_farm(ONE) != "" or _credits_in(EARLIER) != 10:
			return "The earlier farm is not the first farm's"
		# The folder can't be made: nothing moves.
		_clear(DIR + FarmShelf.REMOVED)
		_put_text(DIR + FarmShelf.REMOVED, "in the way")
		before = _files()
		return "" if SaveGame.remove_farm(THREE) != "" and _files() == before else "A farm that can't be moved must stay")


func test_a_name_is_only_a_name() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "":
			return problem
		var saves: Array = _files().keys()
		for to: Array in [["../../x\n[b]", "../../xb]"], ["  Mars & Sons  ", "Mars & Sons"], ["A name that is far too long", "A name that is f"], ["Farm.save", "Farm.save"], ["", FarmShelf.NAMES[1]]]:
			problem = SaveGame.rename_farm(TWO, to[0])
			if problem != "" or _names() != [FarmShelf.NAMES[0], to[1]]:
				return "'%s' must be kept as '%s': %s %s" % [to[0], to[1], problem, _names()]
		for path: String in _files():
			if not path in saves and not path.begins_with(INDEX):
				return "A name must never make a file: %s" % path
		if SaveGame.rename_farm(THREE, "x") == "" or SaveGame.rename_farm("user://other.save", "x") == "":
			return "Only a farm that is there has a name"
		SaveGame.rename_farm(ONE, "Kept")
		SaveGame.continue_farm(ONE)
		SaveGame.write()
		if _names()[0] != "Kept":
			return "Playing on keeps the name"
		# The player deleted a farm's files by hand: the next one there is a new farm.
		SaveGame.rename_farm(TWO, "Gone")
		for tail: String in ["", ".bak"]:
			DirAccess.remove_absolute(TWO + tail)
		if SaveGame.start_new() != "":
			return "A new farm must start"
		return "" if _names() == ["Kept", FarmShelf.NAMES[1]] else "A new farm does not get an old one's name: %s" % [_names()])


func test_a_playtest_touches_no_farm_on_the_shelf() -> String:
	var tails: Array[String] = ["", ".new", ".old", ".bak", ".tmp"]
	var clean: Callable = func() -> void:
		for tail: String in tails:
			if FileAccess.file_exists(PlaytestUnlock.PLAYTEST_PATH + tail):
				DirAccess.remove_absolute(PlaytestUnlock.PLAYTEST_PATH + tail)
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "":
			return problem
		var before: Dictionary = _files()
		clean.call()
		SaveGame.user_args = PackedStringArray([PlaytestUnlock.ARG])
		for path: String in ["", ONE, TWO, TWO + ".bak", EARLIER]:
			if not SaveGame.farm_path(path).begins_with(PlaytestUnlock.PLAYTEST_PATH):
				problem = "%s must be the playtest's own file" % path
		if problem == "" and (not SaveGame.farms().is_empty() or SaveGame.rename_farm(ONE, "x") == "" or SaveGame.remove_farm(ONE) == "" or SaveGame.new_farm_problem() != ""):
			problem = "A playtest has no shelf"
		for start: Callable in [SaveGame.start_new, SaveGame.start_new.bind(TWO), SaveGame.write, SaveGame.write.bind(TWO), SaveGame._autosave, SaveGame.continue_farm, SaveGame.continue_farm.bind(TWO), SaveGame.start_new]:
			if problem == "":
				var said: Variant = start.call()
				problem = said if said is String else ""
		SaveGame.farm_open = false
		clean.call()
		if problem == "" and _files() != before:
			problem = "A playtest changed the shelf: %s" % [_files().keys()]
		return problem)


## Opens the farm at `path` and hosts it as the game does, for one guest. `seen` gets what the guest got.
func _host_from(path: String, seen: Array) -> String:
	var problem: String = SaveGame.continue_farm(path)
	if problem != "":
		return problem
	var host: Node = _session()
	var spare: Node = host.commands.state
	host.commands.state = GameState
	var guest: Node = _session()
	var syncs: Array[Node] = []
	var ready: Array[bool] = []
	for session: Node in [host, guest]:
		var sync: Node = SyncScript.new()
		sync.start(session, session.commands.state)
		sync.farm_ready.connect(ready.append.bind(true))
		syncs.append(sync)
	problem = host.host(0, LOCAL)
	# Host and guest share this process, and a guest's game has no farm of its own open.
	SaveGame.farm_open = false
	FarmCommands.guest = true
	guest.join(LOCAL, host.port())
	if problem == "" and not _until(func() -> bool: return not ready.is_empty()):
		problem = "The farm must reach the guest: %s" % [_log]
	if problem == "":
		seen.append([guest.commands.state.world_seed, guest.commands.state.credits])
		if SaveGame.farm_open or SaveGame.open_path != "" or SaveGame.write() == "" or SaveGame.write(path) == "":
			problem = "A guest has no farm open and writes none"
	FarmCommands.guest = false
	SaveGame.farm_open = true
	SaveGame.open_path = path
	if problem == "":
		problem = SaveGame.write()
	for sync: Node in syncs:
		sync.free()
	host.leave()
	host.commands.state = spare
	SaveGame.farm_open = false
	return _finish(problem)


func test_each_farm_is_hosted_as_itself() -> String:
	return _on_a_shelf(func() -> String:
		_put_farm(EARLIER, 10, 40, 0, 999)
		var problem: String = _start(2, true)
		if problem != "":
			return problem
		var seeds: Dictionary = {}
		for path: String in [ONE, TWO, THREE, EARLIER]:
			if FileAccess.file_exists(path):
				seeds[path] = SaveGame.read_file(path)["data"]["farm"]["world_seed"]
		if seeds.size() != 3:
			return "Three farms to host: %s" % [seeds]
		var seen: Array = []
		for path: String in seeds:
			var others: Dictionary = _files()
			problem = _host_from(path, seen)
			if problem != "":
				return "%s: %s" % [path, problem]
			if seen.back() != [seeds[path], _credits_in(path)]:
				return "The guest must get %s: %s" % [path, seen.back()]
			if SaveGame.read_file(path)["data"]["farm"]["guest_ids"].size() != 1:
				return "%s must know its guest" % path
			for file: String in others:
				if not file.begins_with(INDEX) and SaveGame.shelf.id_of(file) != path.get_file() and FileAccess.get_file_as_bytes(file) != others[file]:
					return "Hosting %s changed %s" % [path, file]
			if SaveGame.farm_path() != path:
				return "Continue opens the farm hosted last"
		return "")


func test_joining_a_friend_does_not_change_continue() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "":
			return problem
		SaveGame.continue_farm(ONE)
		SaveGame.farm_open = false
		var theirs: GameStateScript = GameStateScript.new()
		theirs.build_registry()
		theirs.credits = 5555
		var bytes: PackedByteArray = FarmSync.capture(theirs)
		theirs.free()
		var before: Dictionary = _files()
		FarmCommands.guest = true
		problem = FarmSync.join(bytes)
		SaveGame._on_day_started()
		SaveGame._autosave()
		FarmCommands.guest = false
		if problem != "" or GameState.credits != 5555:
			return "The friend's farm must open: %s" % problem
		SaveGame._autosave()  # back at the title, the friend's farm still in memory
		return "" if _files() == before and SaveGame.farm_path() == ONE else "A visit must write nothing and leave Continue as it was")


## Leaves something of another farm in every variable a save holds, whatever it is.
func _muddle() -> void:
	for field: String in GameState.SAVED_FIELDS + GameState.SAVED_LATER:
		var value: Variant = GameState.get(field)
		match typeof(value):
			TYPE_BOOL:
				GameState.set(field, not value)
			TYPE_INT, TYPE_FLOAT:
				GameState.set(field, value + 7)
			TYPE_STRING, TYPE_STRING_NAME:
				GameState.set(field, value + "x")
			TYPE_DICTIONARY:
				var other: Dictionary = value.duplicate()
				var key: Variant = type_convert(987, value.get_typed_key_builtin()) if value.is_typed_key() else "other_farm"
				other[key] = type_convert(null, value.get_typed_value_builtin()) if value.is_typed_value() else { "other_farm": true }
				GameState.set(field, other)
			TYPE_ARRAY:
				var other: Array = value.duplicate()
				other.append(type_convert(987, value.get_typed_builtin()) if value.is_typed() else "other_farm")
				GameState.set(field, other)


## The saved variables that differ between two farms.
func _differ(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(field: String) -> bool: return not b.has(field) or var_to_bytes(a[field]) != var_to_bytes(b[field]))


func test_no_saved_variable_carries_over_to_the_next_farm() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem != "":
			return problem
		SaveGame.continue_farm(TWO)
		var theirs: Dictionary = GameState.farm_to_dict()
		SaveGame.farm_open = false
		SaveGame.continue_farm(ONE)
		_muddle()
		var all: Array = GameState.SAVED_FIELDS + GameState.SAVED_LATER
		var same: Array = all.filter(func(field: String) -> bool: return var_to_bytes(GameState.get(field)) == var_to_bytes(theirs[field]))
		if same.size() > 0:
			return "The test must change every saved variable, not leave %s" % [same]
		SaveGame.farm_open = false
		problem = SaveGame.continue_farm(TWO)
		var left: Array = _differ(GameState.farm_to_dict(), theirs)
		return "" if problem == "" and left.is_empty() else "Farm 2 has something of farm 1 in %s %s" % [left, problem])


## A save from before any of the variables added since the first version.
func test_a_much_older_single_save_becomes_the_first_farm_with_nothing_lost() -> String:
	return _on_a_shelf(func() -> String:
		_put_farm(ONE, 4321, 12, 0)
		GameState.crystal_ore = 9
		GameState.tilled_cells[Vector3i(1, 0, 1)] = true
		var data: Dictionary = SaveGame.snapshot().duplicate(true)
		for field: String in GameState.SAVED_LATER:
			data["farm"].erase(field)
		var problem: String = SaveGame._write_data(data, ONE)
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(ONE)
		if problem != "" or not SaveGame.farms()[0]["loads"]:
			return "An old save must load: %s" % problem
		_muddle()
		if SaveGame.continue_farm() != "" or SaveGame.open_path != ONE or FileAccess.get_file_as_bytes(ONE) != bytes:
			return "It opens as the first farm, where it was and as it was"
		var opened: Dictionary = GameState.farm_to_dict()
		for field: String in data["farm"]:
			if field in GameState.SAVED_FIELDS and var_to_bytes(opened[field]) != var_to_bytes(data["farm"][field]) and field != "phone_log":
				return "Its %s must come back as saved" % field
		if opened["phone_log"].slice(0, data["farm"]["phone_log"].size()) != data["farm"]["phone_log"]:
			return "No line on its phone may be lost"
		SaveGame.write()
		SaveGame.start_new()
		SaveGame.write()
		SaveGame.farm_open = false
		problem = SaveGame.continue_farm(ONE)
		var left: Array = _differ(opened, GameState.farm_to_dict())
		return "" if problem == "" and left.is_empty() else "Beside a new farm it must stay the same: %s %s" % [left, problem])


## One farm in the middle of the Long Recal, one the morning after the collapse, one new.
func test_each_farm_keeps_its_own_story() -> String:
	return _on_a_shelf(func() -> String:
		var made: Dictionary = {}
		var keep: Callable = func(path: String, farm: Node) -> String:
			made[path] = { "clock": { "elapsed_days": GameClock.elapsed_days }, "farm": farm.farm_to_dict().duplicate(true) }
			return ""
		var recal: RefCounted = LongRecal.new()
		var collapse: RefCounted = Collapse.new()
		var problem: String = recal._with_farm(func(farm: Node) -> String:
			var why: String = LongRecal.begin(farm)
			return why if why != "" else keep.call(ONE, farm))
		if problem == "":
			problem = collapse._with_farm(func(farm: Node) -> String:
				Collapse.wonky(farm)
				return keep.call(TWO, farm))
		if problem != "":
			return problem
		for path: String in made:
			problem = SaveGame._write_data(made[path], path)
			if problem != "":
				return problem
		_put_farm(THREE, 300, 1)
		var stages: Dictionary = {}
		var before: Dictionary = {}
		for path: String in [ONE, TWO, THREE, TWO, ONE, THREE]:
			problem = SaveGame.continue_farm(path)
			if problem != "":
				return "%s: %s" % [path, problem]
			var now: Dictionary = GameState.farm_to_dict()
			if made.has(path):
				for field: String in ["recal_state", "certainty_state", "suspect_units", "cal_log", "certificate_log", "owned_standards", "sensors"]:
					if var_to_bytes(now[field]) != var_to_bytes(made[path]["farm"][field]):
						return "%s must open with its own %s" % [path, field]
				for id: String in made[path]["farm"]["quest_state"]:
					if var_to_bytes(now["quest_state"].get(id)) != var_to_bytes(made[path]["farm"]["quest_state"][id]):
						return "%s must open with its own quest %s" % [path, id]
			if before.has(path) and _differ(now, before[path]) != []:
				return "%s changed while another was open: %s" % [path, _differ(now, before[path])]
			before[path] = now
			stages[path] = [GameState.recal_stage, GameState.collapse_stage]
			if SaveGame.write() != "":
				return "%s must save" % path
			SaveGame.farm_open = false
		if stages[ONE][0] == "" or stages[ONE][1] != "" or stages[TWO] != ["", "wonky"] or stages[THREE] != ["", ""]:
			return "Each at its own place in the story: %s" % [stages]
		return "")


## What this player brings to friends' farms is one record for this PC, not a farm's.
func test_no_farm_on_the_shelf_touches_the_record_for_friends_farms() -> String:
	var at: String = CoopProfile.path
	CoopProfile.path = DIR + "coop_player.json"
	var problem: String = _on_a_shelf(func() -> String:
		var record: String = "{\"kept\": true}"
		_put_text(CoopProfile.path, record)
		var why: String = _start(2)
		if why == "":
			why = SaveGame.start_new()
		SaveGame.farm_open = false
		if why == "":
			why = SaveGame.remove_farm(TWO)
		return why if why != "" or FileAccess.get_file_as_string(CoopProfile.path) == record else "A farm changed it")
	CoopProfile.path = at
	return problem


func test_the_dates_are_plain_words() -> String:
	var shift: float = Time.get_time_zone_from_system()["bias"] * 60.0
	var noon: float = 20000 * 86400.0 + 43200.0 - shift
	for case: Array in [[noon, "Played today"], [noon + 60.0, "Played today"], [noon - 86400.0, "Played yesterday"], [noon - 43201.0, "Played yesterday"], [noon - 86400.0 * 12, "Played 12 days ago"]]:
		if FarmShelfUI.played_text(case[0], noon) != case[1]:
			return "%s, not %s" % [case[1], FarmShelfUI.played_text(case[0], noon)]
	return ""


func _title() -> Control:
	var title: Control = TitleScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(title)
	return title


## The buttons a player can see and press under `node`, by their words.
func _words(node: Node) -> Array:
	return node.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled).map(func(b: Button) -> String: return b.text)


func _press(node: Node, words: String, which: int = 0) -> void:
	var found: Array = node.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and b.text == words)
	(found[which] as Button).pressed.emit()


func _shelf_of(title: Node) -> FarmShelfUI:
	for child: Node in title.get_children():
		if child is FarmShelfUI:
			return child
	return null


func test_the_title_menu_with_no_one_and_several_farms() -> String:
	return _on_a_shelf(func() -> String:
		var title: Control = _title()
		var words: Array = _words(title)
		title.free()
		if FarmShelfUI.TITLE in words or words[0] != "NEW FARM":
			return "With no farm there is no shelf to show: %s" % [words]
		_put_farm(ONE, 20, 12)
		title = _title()
		words = _words(title)
		title.free()
		if words.slice(0, 3) != ["CONTINUE (DAY 12)", "NEW FARM", FarmShelfUI.TITLE]:
			return "One farm: Continue says what it always said: %s" % [words]
		_put_farm(TWO, 30, 3)
		SaveGame.continue_farm(TWO)
		SaveGame.farm_open = false
		title = _title()
		words = _words(title)
		var before: Dictionary = _files()
		title._on_new_farm()
		var asked: String = title._note.text
		title.free()
		if words[0] != "CONTINUE: %s (DAY 3)" % FarmShelf.NAMES[1]:
			return "With two, Continue says which: %s" % [words]
		return "" if FarmShelfUI.TITLE in asked and _files() == before else "NEW FARM still asks first, and says the others stay: %s" % asked)


func test_my_farms_opens_renames_removes_and_says_no() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(FarmShelf.MOST)
		if problem != "":
			return problem
		var title: Control = _title()
		problem = _use_my_farms(title)
		title.free()
		return problem)


func _use_my_farms(title: Control) -> String:
	title._on_new_farm()
	if title._confirm_buttons.visible or title._note.text != SaveGame.new_farm_problem():
		return "NEW FARM must say no to a sixth farm: %s" % title._note.text
	_press(title, FarmShelfUI.TITLE)
	var ui: FarmShelfUI = _shelf_of(title)
	if ui == null or _words(ui).count("OPEN") != 5 or _words(title) != _words(ui):
		return "MY FARMS shows five farms to open, and only those buttons: %s" % [_words(title)]
	if ui._count.text != "5 of 5 farms":
		return "It counts them: %s" % ui._count.text
	var before: Dictionary = _files()
	_press(ui, "START A NEW FARM")
	if ui._note.text != SaveGame.new_farm_problem() or not ui._note.visible or _files() != before:
		return "And says the same no"
	var card: int = ui._cards.get_child(1).get_instance_id()
	_press(ui, "REMOVE", 1)
	if not FarmShelf.NAMES[1] in ui._ask.text or not ui._back.has_focus():
		return "Removing asks first, with BACK picked: %s" % ui._ask.text
	_press(ui, "BACK")
	if _files() != before or _names().size() != 5:
		return "BACK must change nothing"
	if ui._cards.get_child(1).get_instance_id() != card or not ui._cards.get_child(1).is_ancestor_of(ui.get_viewport().gui_get_focus_owner()):
		return "BACK must reuse the card and focus it."
	_press(ui, "RENAME", 1)
	_press(ui, "BACK")
	if ui._cards.get_child(1).get_instance_id() != card:
		return "Cancelling a rename replaced a farm card."
	_press(ui, "RENAME", 1)
	if ui._name_field.text != FarmShelf.NAMES[1]:
		return "The name it has is there to change"
	ui._name_field.text = "Dustbowl"
	_press(ui, "RENAME")
	if _names()[1] != "Dustbowl" or not ui._list_view.visible:
		return "The new name must be kept: %s" % [_names()]
	_press(ui, "REMOVE", 4)
	_press(ui, "REMOVE")
	if _names().size() != 4 or ui._count.text != "4 of 5 farms":
		return "The fifth must be gone: %s" % [_names()]
	# It was the one Continue opened. The menu is built again.
	_press(ui, "BACK")
	if _shelf_of(title) != null or not title._main_buttons.visible or not _words(title)[0].begins_with("CONTINUE: ") or FarmShelf.NAMES[4] in _words(title)[0]:
		return "Back at the menu Continue opens a farm that is there: %s" % [_words(title)]
	# A farm that won't load can't be opened, only named or removed.
	_put_text(TWO, "damaged")
	DirAccess.remove_absolute(TWO + ".bak")
	title._show_farms()
	ui = _shelf_of(title)
	if _words(ui).count("OPEN") != 3 or _words(ui).count("RENAME") != 4:
		return "Three of four can open: %s" % [_words(ui)]
	# What the title does with it is a scene change, which a test leaves alone.
	ui.opened.disconnect(title._open)
	var said: Array[String] = []
	ui.opened.connect(func(why: String) -> void: said.append(why))
	_press(ui, "OPEN", 1)
	if said != ([""] as Array[String]) or SaveGame.open_path != THREE or GameState.credits != 300:
		return "OPEN must open that farm: %s, %s" % [said, SaveGame.open_path]
	return ""


## Keeps what the engine itself reports, such as a folder that can't be opened.
class EngineErrorLog extends Logger:
	var said: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		said.append(code + " " + rationale)


## The folder of removed farms is only made by the first removal.
func test_a_new_farm_on_a_shelf_with_nothing_removed_reports_no_error() -> String:
	return _on_a_shelf(func() -> String:
		var log := EngineErrorLog.new()
		OS.add_logger(log)
		var path: String = SaveGame.shelf.free_path()
		OS.remove_logger(log)
		if path == "":
			return "There is room for a farm."
		return "" if log.said.is_empty() else "; ".join(log.said))


## The menu's own saver runs here: only the quit is replaced.
func test_save_and_quit_writes_the_open_farm_and_a_guest_writes_nothing() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(2)
		if problem == "":
			problem = SaveGame.continue_farm(TWO)
		if problem != "":
			return problem
		var guest: bool = FarmCommands.guest
		var paused: bool = (Engine.get_main_loop() as SceneTree).paused
		var quits: Array[bool] = []
		var pause := PauseUI.new()
		pause.quitter = func() -> void: quits.append(true)
		(Engine.get_main_loop() as SceneTree).root.add_child(pause)
		pause.open()
		GameState.credits = 77
		FarmCommands.guest = true
		pause._on_quit()
		pause._on_quit()
		if _credits_in(TWO) != 200 or _credits_in(ONE) != 100 or quits.size() != 1:
			problem = "A guest leaves and writes nothing: %d %d" % [_credits_in(ONE), _credits_in(TWO)]
		FarmCommands.guest = false
		pause.close()
		pause.open()
		pause._on_quit()
		pause._on_quit()
		if problem == "" and (_credits_in(TWO) != 77 or _credits_in(ONE) != 100 or quits.size() != 2):
			problem = "Save and Quit writes the open farm only: %d %d" % [_credits_in(ONE), _credits_in(TWO)]
		pause.close()
		pause.free()
		(Engine.get_main_loop() as SceneTree).paused = paused
		FarmCommands.guest = guest
		SaveGame.farm_open = false
		return problem)


func test_closing_the_window_saves_the_open_farm() -> String:
	return _on_a_shelf(func() -> String:
		var problem: String = _start(1)
		if problem == "":
			problem = SaveGame.continue_farm(ONE)
		if problem != "":
			return problem
		var guest: bool = FarmCommands.guest
		FarmCommands.guest = false
		# The real quitter would end the test run.
		var held_quitter: Callable = SaveGame.close_quitter
		SaveGame.close_quitter = func() -> void: pass
		GameState.credits = 55
		SaveGame.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		if _credits_in(ONE) != 55:
			problem = "Closing the window saves at once: %d" % _credits_in(ONE)
		FarmCommands.guest = true
		GameState.credits = 66
		SaveGame.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		if problem == "" and _credits_in(ONE) != 55:
			problem = "A guest's closing window writes nothing."
		FarmCommands.guest = false
		SaveGame.farm_open = false
		SaveGame.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
		if problem == "" and _credits_in(ONE) != 55:
			problem = "With no farm open, closing the window writes nothing."
		FarmCommands.guest = guest
		SaveGame.close_quitter = held_quitter
		return problem)
