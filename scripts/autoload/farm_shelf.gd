class_name FarmShelf
extends RefCounted
## The farms kept on this PC. A farm is a save file with a set name in one folder: the
## first is farm.save, where the only farm always was, and the next are farm_2.save,
## farm_3.save. Nothing is ever named after what a player types.
##
## The files alone say which farms there are. A small index beside them keeps what they
## can't: the names, when each was played, which was played last, and the last known day
## of a farm that no longer loads. Without it every farm is still found and opens.
##
## Looking never writes. Nothing here deletes a farm: a removed one is moved to a folder.

## How many farms can be kept [PLACEHOLDER].
const MOST: int = 5
const FIRST: String = "farm.save"
## Farms an earlier version set aside, played on where they are, and their names
## [PLACEHOLDER]. The second is left only by a new farm that was cut short.
const EARLIER: Dictionary = { "farm.save.old": "Earlier farm", "farm.save.old.prev": "Older farm" }
const INDEX: String = "farm_shelf.json"
const REMOVED: String = "removed"
## The first farms' names until the player gives one [PLACEHOLDER].
const NAMES: Array[String] = ["First Furrow", "Second Sunrise", "Third Time Lucky", "Fourth Rock", "Fifth Wheel"]
## The files that can hold a farm, as SaveGame._candidates() reads them.
const HOLDS_A_FARM: Array[String] = ["", ".tmp", ".bak"]
## What a new farm that was never placed leaves behind.
const NEVER_PLACED: Array[String] = [".new", ".new.tmp"]

var folder: String = "user://"
var _pattern: RegEx = RegEx.create_from_string("^(farm\\.save\\.old\\.prev|farm\\.save\\.old|farm\\.save|farm_(?:[2-9]|[1-9][0-9]+)\\.save)(\\..*)?$")


func _init(in_folder: String = "user://") -> void:
	folder = in_folder


func path_of(id: String) -> String:
	return folder + id


## The farm the file at `path` belongs to (its save's file name), or "".
func id_of(path: String) -> String:
	return _split(path.substr(folder.length()))[0] if path.begins_with(folder) else ""


## True if `path` is a farm's own save, not a file beside it.
func is_farm(path: String) -> bool:
	return id_of(path) != "" and path == path_of(id_of(path))


## [the farm, what follows its name] of a file name, or ["", ""].
func _split(file_name: String) -> PackedStringArray:
	var found: RegExMatch = _pattern.search(file_name)
	return PackedStringArray([found.get_string(1), found.get_string(2)]) if found != null else PackedStringArray(["", ""])


## Every file of the farm `id`: what follows its name in each.
func _tails(id: String) -> Array[String]:
	var out: Array[String] = []
	for file_name: String in _files():
		var parts: PackedStringArray = _split(file_name)
		if parts[0] == id:
			out.append(parts[1])
	return out


## The farms there are, in the order they were started, then the set-aside ones.
func ids() -> Array[String]:
	var out: Array[String] = []
	for file_name: String in _files():
		var parts: PackedStringArray = _split(file_name)
		if parts[0] != "" and parts[1] in HOLDS_A_FARM and not parts[0] in out:
			out.append(parts[0])
	out.sort_custom(func(a: String, b: String) -> bool: return _place(a) < _place(b))
	return out


func _place(id: String) -> int:
	if id in EARLIER:
		return (1 << 32) + EARLIER.keys().find(id)
	return _number(id)


static func _number(id: String) -> int:
	return 1 if id == FIRST else id.trim_prefix("farm_").to_int()


func full() -> bool:
	return ids().size() >= MOST


## Where the next new farm goes, or "" when the shelf is full. Never a place that has any
## file of another farm, not even one that can't be read, nor one a removed farm had: another
## window may still have that farm open and save it there.
func free_path() -> String:
	var occupied: Dictionary = {}
	var farms: Dictionary = {}
	for file_name: String in _files():
		var parts: PackedStringArray = _split(file_name)
		var id: String = parts[0]
		if id == "":
			continue
		if parts[1] in HOLDS_A_FARM:
			farms[id] = true
		if parts[1] not in NEVER_PLACED:
			occupied[id] = true
		# The first place shares its files' names with the farms once set aside from it.
		if id in EARLIER:
			occupied[FIRST] = true
	if farms.size() >= MOST:
		return ""
	for gone: String in _removed_folders():
		var end: int = gone.find(".save_")
		if end >= 0:
			occupied[gone.left(end + ".save".length())] = true
	var number: int = 1
	while occupied.has(_id(number)):
		number += 1
	return path_of(_id(number))


static func _id(number: int) -> String:
	return FIRST if number == 1 else "farm_%d.save" % number


func _files() -> PackedStringArray:
	return DirAccess.get_files_at(folder)


func _removed_folders() -> PackedStringArray:
	var removed: String = folder.path_join(REMOVED)
	return DirAccess.get_directories_at(removed) if DirAccess.dir_exists_absolute(removed) else PackedStringArray()


## The farm Continue opens: the last one played. If the index doesn't know, the one written
## last, and a set-aside one only when there is no other. Before any farm, the first place.
func last_path() -> String:
	var there: Array[String] = ids()
	var index: Dictionary = _read_index()
	if index["last"] in there:
		return path_of(index["last"])
	var best: String = FIRST
	var best_at: float = -1.0
	for id: String in there:
		var at: float = _played(id, index)
		if at > best_at and (best_at < 0.0 or not id in EARLIER):
			best = id
			best_at = at
	return path_of(best)


## What the index knows of the farm `id`: { name, played } and, once it was played with
## this index, { day, level, credits }.
func known(id: String) -> Dictionary:
	var index: Dictionary = _read_index()
	var row: Dictionary = index["farms"].get(id, {}).duplicate()
	if row.get("name", "") == "":
		row["name"] = default_name(id)
	row["played"] = _played(id, index)
	return row


static func default_name(id: String) -> String:
	if id in EARLIER:
		return EARLIER[id]
	var number: int = _number(id)
	return NAMES[number - 1] if number <= NAMES.size() else "Farm %d" % number


## When the farm was last played (Unix time): from the index, or its newest file.
func _played(id: String, index: Dictionary) -> float:
	var at: float = index["farms"].get(id, {}).get("played", 0.0)
	if at > 0.0:
		return at
	for tail: String in _tails(id):
		if tail in HOLDS_A_FARM:
			at = maxf(at, FileAccess.get_modified_time(path_of(id + tail)))
	return at


## The farm `id` was opened or saved now. `facts` is { day, level, credits }. `fresh` is a
## new farm, which takes nothing from one that was there before. Returns "" or why not;
## the farm itself is safe either way.
func note(id: String, facts: Dictionary, fresh: bool = false) -> String:
	var index: Dictionary = _read_index()
	var row: Dictionary = {} if fresh else index["farms"].get(id, {})
	row.merge(facts, true)
	row["played"] = Time.get_unix_time_from_system()
	index["farms"][id] = row
	index["last"] = id
	return _write_index(index)


## Names the farm `id`; an empty name gives it its first one back. Returns "" or why not.
func rename(id: String, to: String) -> String:
	if not id in ids():
		return "That farm is not there any more."
	var index: Dictionary = _read_index()
	var row: Dictionary = index["farms"].get(id, {})
	row["name"] = Loadout.clean_name(to)
	index["farms"][id] = row
	return _write_index(index)


## Takes the farm `id` off the shelf: all its files are moved to a folder of their own in
## REMOVED. Returns "" or why not; on a problem they are where they were.
func remove(id: String) -> String:
	var tails: Array[String] = _tails(id)
	if tails.is_empty():
		return "That farm is not there any more."
	# The save itself goes last, so a stop halfway leaves the newest one on the shelf.
	tails.sort_custom(func(a: String, b: String) -> bool: return _last_to_go(a) < _last_to_go(b))
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "").replace("T", "_")
	var into: String = folder.path_join(REMOVED).path_join("%s_%s" % [id, stamp])
	var number: int = 2
	while DirAccess.dir_exists_absolute(into) or FileAccess.file_exists(into):
		into = folder.path_join(REMOVED).path_join("%s_%s_%d" % [id, stamp, number])
		number += 1
	var error: Error = DirAccess.make_dir_recursive_absolute(into)
	if error != OK:
		return "Could not make the folder %s (error %d)." % [into, error]
	for i: int in tails.size():
		error = DirAccess.rename_absolute(path_of(id + tails[i]), into.path_join(id + tails[i]))
		if error != OK:
			for back: int in range(i - 1, -1, -1):
				DirAccess.rename_absolute(into.path_join(id + tails[back]), path_of(id + tails[back]))
			DirAccess.remove_absolute(into)  # only an empty folder goes
			return "Could not move %s (error %d)." % [path_of(id + tails[i]), error]
	var index: Dictionary = _read_index()
	index["farms"].erase(id)
	if index["last"] == id:
		index["last"] = ""
	_write_index(index)  # without it the farm is gone from the shelf all the same
	return ""


static func _last_to_go(tail: String) -> int:
	return [".bak", ".tmp", ""].find(tail)


## { last, farms: { id: row } }, with only what is well formed: the player may edit the file.
func _read_index() -> Dictionary:
	var out: Dictionary = { "last": "", "farms": {} }
	var read: Dictionary = {}
	for tail: String in ["", ".tmp", ".bak"]:
		read = _parse(path_of(INDEX + tail))
		if not read.is_empty():
			break
	out["last"] = read["last"] if read.get("last") is String else ""
	for id: Variant in read.get("farms", {}):
		var given: Variant = read["farms"][id]
		if not given is Dictionary or _split(str(id))[0] != str(id):
			continue
		var row: Dictionary = {}
		if given.get("name") is String:
			row["name"] = Loadout.clean_name(given["name"])
		for key: String in ["day", "level", "credits", "played"]:
			if given.get(key) is float and is_finite(given[key]):
				row[key] = given[key] if key == "played" else int(given[key])
		out["farms"][str(id)] = row
	return out


## The index in the file at `path`, or {} when it holds none.
static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()  # says nothing about a bad file, as JSON.parse_string() would
	if json.parse(FileAccess.get_file_as_bytes(path).get_string_from_utf8()) != OK or not json.data is Dictionary:
		return {}
	return json.data if json.data.get("farms") is Dictionary else {}


## Writes the index whole beside the old one, reads it back, then puts it in place.
func _write_index(index: Dictionary) -> String:
	var path: String = path_of(INDEX)
	var temp: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Could not write %s (error %d)." % [temp, FileAccess.get_open_error()]
	file.store_string(JSON.stringify(index, "\t"))
	file.close()
	if _parse(temp).is_empty():
		return "Could not write %s." % temp
	if not _parse(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	var error: Error = DirAccess.rename_absolute(temp, path)
	return "" if error == OK else "Could not replace %s (error %d)." % [path, error]
