extends Node
## Writes the farm to one file and reads it back. Autoloaded as `SaveGame`.
## Which file that is, of the farms on this PC: farm_path() and FarmShelf.
##
## The farm is shared, so in co-op the host saves. Values are stored in Godot's
## binary form without objects: Godot's JSON rounds floats, and a loaded farm
## must continue exactly as the saved one would.
##
## Plain form (version 1, to_bytes()): MAGIC, format version (32 bits), SHA-256 of the
## payload, then the payload (var_to_bytes of { clock, farm }). Co-op sends this form,
## and every save file was one before the packed form.
##
## Packed form (version 2, to_file_bytes()), what a save file is now: MAGIC, version,
## SHA-256 of all the rest of the file (magic, version, size and body), the payload's
## full size (32 bits), then the payload packed with zstd. An older game says it can't
## read it, and keeps the file.

## Emitted just before a save is taken, so scenes can park their rovers.
signal saving
## An autosave failed; `text` says why. Shown to the player.
signal save_failed(text: String)
## A morning's autosave was written.
signal saved

const MAGIC: String = "OOSSAVE1"
const VERSION: int = 1
const PACKED_VERSION: int = 2
const DEFAULT_PATH: String = "user://farm.save"
const HASH_BYTES: int = 32
## The most a packed file may unpack to, so that none can ask for all the memory. A farm
## bigger than this is written plain. A careful farm's day 100 is about 1 MB [ASSUMPTION].
const MOST_UNPACKED: int = 64 * 1024 * 1024
## An earlier ".old", held until the new farm is in place.
const PREVIOUS_OLD: String = ".old.prev"
## The clear no to one farm too many [PLACEHOLDER].
const SHELF_FULL: String = "Your shelf holds %d farms, and it is full. Remove one under MY FARMS to start another."

const FARM_BUSY: String = "This farm may be open in another window. Close it and try again."


## A local bind lasts only as long as its owner, even if the game crashes.
## No packets are sent or read. Take two of three ports for the file: any
## two writers would need at least one port in common, and one unrelated
## busy port cannot keep a farm shut.
class _Writer extends RefCounted:
	var path: String
	var ports: Array[PacketPeerUDP] = []


var _writer: _Writer


## The farms on this PC. Only tests set another.
var shelf: FarmShelf = FarmShelf.new()
## The file of the farm that is open, or "". Set by start_new() and continue_farm().
var open_path: String = ""
## True once a farm was opened from the title menu. A scene run on its own (the
## editor, tests) never autosaves over the player's farm.
var farm_open: bool = false:
	set(value):
		farm_open = value
		if not value:
			open_path = ""
			_writer = null
			pending_foot.clear()
## The scene the farm opened from the title menu starts in.
var open_scene: String = SceneSwitcher.FARM_SCENE
## Host-only saved on-foot pose waiting for the loaded scene to finish opening (never sent over co-op).
var pending_foot: Dictionary = {}
var _autosave_queued: bool = false
## Reads a file just written, to see that it is whole. Only tests set another.
var read_back: Callable = FileAccess.get_file_as_bytes
## Path -> the hash of the farm write() last put there, and the hash of the last bytes written.
var _good: Dictionary = {}
var _last_written: PackedByteArray = []
## How many save files have been unpacked, for the test of what a save reads again.
var unpacked: int = 0


## The user arguments of this launch. A test seam: tests set it to ask for
## `--playtest` without launching the game that way.
var user_args: PackedStringArray = OS.get_cmdline_user_args()


## Three bands from 10000 to 27999, under the ports Windows and Linux hand out themselves.
## Never the port a friend joins on: holding that would stop this farm being hosted.
static func _farm_port(band: int, number: int) -> int:
	var port: int = 10000 + 6000 * band + number % 6000
	return port + 1 if port == CoopSession.DEFAULT_PORT else port


func _lock_farm(path: String) -> _Writer:
	var key: String = ProjectSettings.globalize_path(path).simplify_path().to_lower()
	if _writer != null and _writer.path == key:
		return _writer
	var writer := _Writer.new()
	writer.path = key
	var slots: PackedByteArray = key.sha256_buffer()
	for i: int in 3:
		var number: int = _farm_port(i, slots.decode_u16(2 * i))
		var port := PacketPeerUDP.new()
		if port.bind(number, "127.0.0.1") == OK:
			writer.ports.append(port)
			if writer.ports.size() == 2:
				return writer
	return null


## True when this launch asked for the playtest (`--playtest`).
func playtest() -> bool:
	return PlaytestUnlock.requested(user_args)


## The file a save or load uses: `path`, or when none is given the open farm's, or with
## none open the last one played (FarmShelf.last_path(): DEFAULT_PATH until there are more).
## When the game was launched with `--playtest`, DEFAULT_PATH and every farm on the shelf
## (and their ".new", ".old", ".bak" and other siblings, even when a caller names them) are
## the playtest's own file instead, so a real farm is never read, written or moved.
func farm_path(path: String = "") -> String:
	if playtest():
		if path == "" or path.begins_with(DEFAULT_PATH):
			return PlaytestUnlock.save_path(DEFAULT_PATH, user_args) + path.substr(DEFAULT_PATH.length())
		var id: String = shelf.id_of(path)
		return PlaytestUnlock.save_path(DEFAULT_PATH, user_args) + path.substr(shelf.path_of(id).length()) if id != "" else path
	if path == "":
		return open_path if open_path != "" else shelf.last_path()
	return path


## Every farm on the shelf: { path, name, played, loads, problem }, and { day, level,
## credits } as its save has them, or as last known when it won't load. Reads every farm
## and changes nothing. A playtest has its own farm and no shelf.
func farms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if playtest():
		return out
	for id: String in shelf.ids():
		var farm: Dictionary = shelf.known(id)
		var found: Dictionary = check(shelf.path_of(id))
		farm["path"] = shelf.path_of(id)
		farm["loads"] = found.has("data")
		farm["problem"] = found.get("problem", "")
		if found.has("data"):
			farm.merge(facts_of(found["data"]), true)
		out.append(farm)
	return out


## What the shelf shows of a save's data.
func facts_of(data: Dictionary) -> Dictionary:
	var farm: Dictionary = data["farm"]
	return { "day": day_of(data), "level": GameState._level_for_xp(int(farm.get("lab_xp", 0))), "credits": int(farm.get("credits", 0)) }


## Takes a farm off the shelf (FarmShelf.remove). Returns "" or why not.
func remove_farm(path: String) -> String:
	if playtest() or not shelf.is_farm(path):
		return "There is no such farm on the shelf."
	if path == open_path:
		return "That farm is open."
	var writer: _Writer = _lock_farm(path)
	if writer == null:
		return FARM_BUSY
	return shelf.remove(shelf.id_of(path))


## Names a farm on the shelf. Returns "" or why not.
func rename_farm(path: String, to: String) -> String:
	if playtest() or not shelf.is_farm(path):
		return "There is no such farm on the shelf."
	return shelf.rename(shelf.id_of(path), to)


## Why no new farm can be started, or "". A playtest's new farm replaces its old one.
func new_farm_problem() -> String:
	return SHELF_FULL % FarmShelf.MOST if not playtest() and shelf.full() else ""


## The farm at `path` was just opened or saved as `data`. An index that can't be written
## costs only a name or a date: the farm is safe, so nothing is said.
func _note_farm(path: String, data: Dictionary, fresh: bool = false) -> void:
	if shelf.is_farm(path):
		shelf.note(shelf.id_of(path), facts_of(data), fresh)


## The warning shown when closing the window could not save. While it is up, the next close quits.
var _close_warning: PauseUI
## Ends the game on window close. Replaceable in tests.
var close_quitter: Callable
## Writes the farm on window close. Replaceable in tests.
var close_saver: Callable


func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	GameClock.day_started.connect(_on_day_started.unbind(1))


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if not farm_open or FarmCommands.guest:
		_quit_window()
		return
	# Closing again with the warning up still tries to save, and quits either way.
	var warned: bool = is_instance_valid(_close_warning) and _close_warning.visible
	var problem: String = _autosave_result()
	if problem == "" or warned:
		_quit_window()
		return
	_close_warning = PauseUI.show_save_failed(get_tree(), problem, close_saver, _quit_window)


func _quit_window() -> void:
	if close_quitter.is_valid():
		close_quitter.call()
	elif get_tree() != null:
		get_tree().quit()


## Each morning. Deferred, because a bench job can cross 06:00 partway through
## its own changes.
func _on_day_started() -> void:
	if farm_open and not _autosave_queued:
		_autosave_queued = true  # one write, however many mornings a job crosses
		_autosave.call_deferred()


func _autosave() -> void:
	_autosave_result()


func _autosave_result() -> String:
	_autosave_queued = false
	if not farm_open or FarmCommands.guest:
		return ""
	var problem: String = close_saver.call() if close_saver.is_valid() else write()
	if problem != "":
		push_warning("SaveGame: " + problem)
		save_failed.emit("SAVE FAILED: " + problem)
	else:
		saved.emit()
	return problem


## Starts a new farm and saves it, in a free place on the shelf: no other farm is touched,
## and a full shelf refuses. With a `path`, or in a playtest, it goes there, and a farm
## already there is kept beside it as ".old". Returns "" or why not; on a problem no farm
## opens and the saved farms stay where they were.
func start_new(path: String = "") -> String:
	var free_slot: bool = path == "" and not playtest()
	if free_slot:
		if new_farm_problem() != "":
			return new_farm_problem()
		path = shelf.free_path()
	path = farm_path(path)
	var writer: _Writer = _lock_farm(path)
	if writer == null or (free_slot and shelf.free_path() != path):
		return FARM_BUSY
	# An explicit replacement may also move an older, separately playable farm.
	var old: _Writer
	var previous: _Writer
	if exists(path + ".old") or exists(path + PREVIOUS_OLD):
		old = _lock_farm(path + ".old")
		previous = _lock_farm(path + PREVIOUS_OLD)
		if old == null or previous == null:
			return FARM_BUSY
	farm_open = false
	pending_foot.clear()
	GameClock.elapsed_days = 0.0
	GameState.new_farm()
	GameState.begin_tractor_job()
	# The first quests are offered before the first save.
	GameState.update_quests()
	if playtest():
		PlaytestUnlock.apply(GameState)
	open_scene = SceneSwitcher.FARM_SCENE
	# Written whole before anything is moved, so a full disk costs nothing.
	var fresh: String = path + ".new"
	# Leftovers of a new farm that was cut off, never a farm anyone played.
	for leftover: String in [fresh, fresh + ".tmp", fresh + ".bak"]:
		if FileAccess.file_exists(leftover):
			DirAccess.remove_absolute(leftover)
	var problem: String = write(fresh)
	var made: Dictionary = {}
	if problem == "":
		made = read_file(fresh)
		problem = made.get("problem", "")
	var moved: Array[PackedStringArray] = []
	if problem == "":
		problem = _set_aside(path, moved)
	if problem == "":
		var error: Error = DirAccess.rename_absolute(fresh, path)
		if error != OK:
			problem = "Could not place %s (error %d)." % [path, error]
	if problem != "":
		moved.reverse()
		for pair: PackedStringArray in moved:
			# Stops at one that fails: the next could replace a farm still there.
			if DirAccess.rename_absolute(pair[1], pair[0]) != OK:
				break
		for leftover: String in [fresh, fresh + ".tmp"]:
			if FileAccess.file_exists(leftover):
				DirAccess.remove_absolute(leftover)
		return problem
	# Last: the old farm's other files must not back up the new one.
	for leftover: String in [path + ".tmp", path + ".bak", path + PREVIOUS_OLD]:
		if FileAccess.file_exists(leftover):
			DirAccess.remove_absolute(leftover)
	_writer = writer
	farm_open = true
	if not playtest():
		open_path = path
	_note_farm(path, made["data"], true)
	return ""


## Opens the saved farm. Returns "" or why not.
func continue_farm(path: String = "") -> String:
	path = farm_path(path)
	var writer: _Writer = _lock_farm(path)
	if writer == null:
		return FARM_BUSY
	var found: Dictionary = {}
	var problem: String = _promote_temp(path, found)
	if problem != "":
		return problem
	if found.is_empty():
		found = check(path)
	problem = _restore_found(found)
	farm_open = problem == ""
	if farm_open:
		_writer = writer
		if not playtest():
			open_path = path
		_note_farm(path, found["data"])
	# A farm from before a quest existed is offered it now, not at a command; the rest
	# of the offers wait for dawn (update_quests_on_load).
	if farm_open:
		GameState.update_quests_on_load()
		if playtest():
			PlaytestUnlock.apply(GameState)
	# A farm that opens on the farm has its rover there, where it went in. A rover
	# below belongs to its depth (saved with it) and stays there: depth is never reset
	# as a side effect of continuing.
	if farm_open and open_scene == SceneSwitcher.FARM_SCENE and GameState.rover_in_tunnels and GameState.rover_depth == 0:
		GameState.rover_in_tunnels = false
		GameState.rover_place_changed.emit()
		_apply_pending_foot_now()
	return problem


## The day a save's data is on.
func day_of(data: Dictionary) -> int:
	return floori(data["clock"]["elapsed_days"]) + 1


## Moves the farm's files out of a new farm's way: the one that loads to ".old",
## one that doesn't to ".unreadable". A second one that loads is left in place.
## Adds [from, to] to `moved` for each.
func _set_aside(path: String, moved: Array[PackedStringArray]) -> String:
	var old_taken: bool = false
	for file_path: String in _candidates(path):
		var target: String = _unreadable_path(path)
		if read_file(file_path).has("data"):
			if old_taken:
				continue
			target = path + ".old"
			old_taken = true
			if FileAccess.file_exists(target):
				var previous: String = path + PREVIOUS_OLD
				var previous_error: Error = DirAccess.rename_absolute(target, previous)
				if previous_error != OK:
					return "Could not set aside %s (error %d)." % [target, previous_error]
				moved.append(PackedStringArray([target, previous]))
		var error: Error = DirAccess.rename_absolute(file_path, target)
		if error != OK:
			return "Could not set aside %s (error %d)." % [file_path, error]
		moved.append(PackedStringArray([file_path, target]))
	return ""


## Everything a save holds, as plain data. "haul_depth" is how far down a belt claim, an Outer Moons cave, the
## Phobos station decks or the Deimos stores the host is (0 elsewhere); a save without it opens at the hub.
## "lens_wiped" is whether the host has wiped the dust off down on Phobos or Deimos; a save without it is dusty.
func snapshot() -> Dictionary:
	saving.emit()
	var scene: String = get_tree().current_scene.scene_file_path if get_tree().current_scene != null else ""
	# Between two rooms the player is in neither, but their screen is still an elevator room.
	if scene == WalkAreaScene.SCENE_PATH and (GameState.in_elevator(GameState.local_player_id) or ElevatorRooms.has(WalkAreaScene.area_id)):
		scene = SceneSwitcher.VALLES_SCENE  # slice 531: opens out in the hub, where the suit air goes on
	elif scene == WalkAreaScene.SCENE_PATH:
		# A zone's crawlspace opens back in its hub, by the parked rover; every other room opens the farm.
		var area: WalkArea = WalkArea.get_area(WalkAreaScene.area_id)
		if area != null and SceneSwitcher.is_zone_scene(area.exit_scene):
			scene = area.exit_scene
	var place: String = GameState.place_of(GameState.local_player_id)
	var hauled: bool = place in [BeltDepth.ZONE, MoonDepth.ZONE]
	var deck: int = _moon_decks(place).find(scene) + 1
	var out: Dictionary = {
		# Presence is 0 all over Phobos and Deimos, so there the scene says how far down it is.
		"haul_depth": GameState.depth_of(GameState.local_player_id) if hauled else deck,
		"lens_wiped": deck > 0 and not (GameState.is_phobos_dusty() if place == Shuttle.PHOBOS else GameState.is_deimos_dusty()),
		"clock": { "elapsed_days": GameClock.elapsed_days },
		"farm": GameState.farm_to_dict(),
		"scene": scene,
	}
	var who: String = GameState.local_player_id
	if CoopWalkers.is_out_on_farm(who) and place == ZonePresence.FARM and not CoopWalkers.driving.has(who):
		var pose: Array = CoopWalkers.out.get(who, [])
		if pose.size() >= 4:
			out["foot_pose"] = [float(pose[0]), float(pose[1]), float(pose[2]), float(pose[3])]
	elif CoopWalkers.is_in_zone(who) and SceneSwitcher.is_zone_scene(scene) and not GameState.trip_on_foot:
		var pose: Array = CoopWalkers.pose_of(who)
		if pose.size() >= 4:
			out["zone_foot"] = true
			out["foot_pose"] = [float(pose[0]), float(pose[1]), float(pose[2]), float(pose[3])]
	return out


## The scenes below the hub of Phobos or Deimos, from depth 1 down; none for any other place.
func _moon_decks(place: String) -> Array[String]:
	if place == Shuttle.PHOBOS:
		return [PhobosDeep.SCENE_PATH, PhobosDeep2.SCENE_PATH]
	if place == Shuttle.DEIMOS:
		return [DeimosDeep.SCENE_PATH]
	return []


## After a load has put the host at a moon's hub: the scene of the deck or store they were saved in, `depth`
## down, with the host's word that they are in it. "" (they stay at the hub) for a depth that is not there or
## that the farm has not opened. The dust is back on, as after any trip down, unless they had `wiped` it off.
func _go_down_on_a_moon(depth: int, wiped: bool) -> String:
	var place: String = GameState.place_of(GameState.local_player_id)
	var decks: Array[String] = _moon_decks(place)
	if depth < 1 or depth > decks.size():
		return ""
	var refused: String = GameState.enter_phobos_deep() if place == Shuttle.PHOBOS else GameState.enter_deimos_deep()
	if refused != "":
		return ""
	if wiped and place == Shuttle.PHOBOS:
		GameState.wipe_phobos_dust()
	elif wiped:
		GameState.wipe_deimos_dust()
	return decks[depth - 1]


## Restores snapshot(). Returns "" or why not; on a problem nothing changes.
## Scenes must reload afterward (they read GameState when they open).
func restore(data: Dictionary) -> String:
	var problem: String = data_problem(data)
	if problem != "":
		return problem
	_restore_checked(data)
	return ""


## Both restore() and the file decoder have already run data_problem().
func _restore_checked(data: Dictionary) -> void:
	pending_foot.clear()
	# The clock first, so listeners see the loaded day.
	GameClock.elapsed_days = data["clock"]["elapsed_days"]
	GameState.restore_checked_farm(data["farm"])
	GameState.shorten_old_audits()  # a save from before they were shortened as they aged
	# Anything else, and a save from before this, opens the farm.
	var in_tunnels: bool = GameState.rover_in_tunnels and SceneSwitcher.is_zone_scene(str(data.get("scene"))) and str(data.get("scene")) == SceneSwitcher.scene_for_zone(GameState.rover_zone)
	if in_tunnels and GameState.trip_on_foot:
		GameState._set_place(GameState.local_player_id, ZoneDepth.ZONE, GameState.rover_depth)
		CoopWalkers.arrive_below(GameState.local_player_id)
	# A day trip still on when the save was made carries on at its moon's hub.
	var on_a_moon: bool = GameState.shuttle_trips.has(GameState.local_player_id) 			and Shuttle.is_away_place(GameState.place_of(GameState.local_player_id))
	var moon_scene: String = ZoneData.hub_scene(StringName(GameState.place_of(GameState.local_player_id))) if on_a_moon else ""
	open_scene = moon_scene if moon_scene != "" else (SceneSwitcher.scene_for_zone(GameState.rover_zone) if in_tunnels else SceneSwitcher.FARM_SCENE)
	# Saved down in a belt claim or an Outer Moons cave: back down there, where the cold and dose go on.
	# Below on Phobos or Deimos: back in that deck or store, or in Phobos's service tunnel.
	var down: Variant = data.get("haul_depth")
	if on_a_moon and down is int and GameState.go_down_as_saved(down):
		if GameState.place_of(GameState.local_player_id) == BeltDepth.ZONE:
			BeltClaim.local_depth = down
			open_scene = BeltClaim.SCENE_PATH
		else:
			MoonCave.local_depth = down
			open_scene = MoonCave.SCENE_PATH
	elif on_a_moon:
		var wiped: Variant = data.get("lens_wiped")
		var deck: String = _go_down_on_a_moon(down, wiped is bool and wiped) if down is int else ""
		if deck != "":
			open_scene = deck
		elif GameState.place_of(GameState.local_player_id) == Shuttle.PHOBOS and str(data.get("scene")) == PhobosServiceTunnel.SCENE_PATH:
			open_scene = PhobosServiceTunnel.SCENE_PATH  # its scene stands them at the hub's end
			PhobosServiceTunnel.arrive_at_deep_hatch = false
	_read_foot_pose(data, in_tunnels)


## Takes a save's on-foot pose, if it has a usable one. A bad one is left alone and the
## farm loads as it always did: it must never stop a farm from opening.
func _read_foot_pose(data: Dictionary, in_tunnels: bool) -> void:
	var raw: Variant = data.get("foot_pose")
	if not raw is Array or (raw as Array).size() < 4:
		return
	var numbers: Array[float] = []
	for i: int in 4:
		var value: Variant = (raw as Array)[i]
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(value)):
			return
		numbers.append(float(value))
	var pose: Array = [numbers[0], numbers[1], numbers[2], numbers[3], 0.0]
	var zone_foot: Variant = data.get("zone_foot")
	if zone_foot is bool and zone_foot:
		if not in_tunnels or GameState.trip_on_foot:
			return
		pending_foot = { "scene": open_scene, "zone": GameState.rover_zone, "depth": GameState.rover_depth, "pose": pose }
	elif open_scene == SceneSwitcher.FARM_SCENE and GameState.place_of(GameState.local_player_id) == ZonePresence.FARM:
		pending_foot = { "scene": SceneSwitcher.FARM_SCENE, "pose": pose }
	_apply_pending_foot_now()


## Stands the host where `pending_foot` says, without consuming it (a load's signals can
## move them again). False when that spot is no longer somewhere a person can stand.
func _apply_pending_foot_now() -> bool:
	if pending_foot.is_empty():
		return false
	var who: String = GameState.local_player_id
	var pose: Array = pending_foot["pose"]
	var at := Vector3(float(pose[0]), float(pose[1]), float(pose[2]))
	if str(pending_foot["scene"]) == SceneSwitcher.FARM_SCENE:
		# Off the land, in water, a dug hole, a wall, a building or a parked vehicle: no.
		var flat := Vector2(at.x, at.z)
		if not GolfCart.clear(GameState, "", Transform3D(Basis.IDENTITY, at), GolfCart.solids_for(GameState), true):
			return false
		# A bridge deck stands above the ground under it, so a saved height above ground is kept.
		at.y = maxf(at.y, Terrain.height(flat, GameState.dug))
		CoopWalkers.stand(who, at)
		CoopWalkers.out[who][3] = float(pose[3])
		return true
	var zone: String = str(pending_foot["zone"])
	var depth: int = int(pending_foot["depth"])
	at.y = 0.0
	if not (GameState.rover_in_tunnels and GameState.rover_zone == zone and GameState.rover_depth == depth) \
			or not CoopWalkers._zone_floor(at, Walker.RADIUS_M):
		return false
	CoopWalkers._put_in_zone(who, zone, depth, [at.x, 0.0, at.z, float(pose[3]), 0.0])
	return true


## The first scene to open after a load restores the saved on-foot pose, and no later one
## ever does. True when the host was stood there.
func apply_pending_foot(scene_path: String) -> bool:
	var stood: bool = str(pending_foot.get("scene", "")) == scene_path and _apply_pending_foot_now()
	pending_foot.clear()
	return stood


## Why `data` can't load, or "" if it can. Changes nothing.
func data_problem(data: Dictionary) -> String:
	var clock: Variant = data.get("clock")
	var farm: Variant = data.get("farm")
	if typeof(clock) != TYPE_DICTIONARY or typeof(farm) != TYPE_DICTIONARY:
		return "The save has no clock or no farm."
	var elapsed: Variant = clock.get("elapsed_days")
	if typeof(elapsed) != TYPE_FLOAT or not is_finite(elapsed) or elapsed < 0.0:
		return "The save's clock is bad."
	var farm_problem: String = GameState.farm_dict_problem(farm, {}, elapsed)  # slice 560: the save's clock
	if farm_problem != "":
		return farm_problem
	var held: int = absi(int((farm as Dictionary).get("audit_held_day", 0)))
	if held > floori(elapsed) + 1:
		return "The save's audit hold is dated after the save's day."
	return ""


## Saves the farm. The save before it is kept beside it as ".bak". Returns ""
## or why it failed.
func write(path: String = "") -> String:
	path = farm_path(path)
	if FarmCommands.guest:
		return "Only the host saves the farm."
	# An explicit save outside an open game holds this only through the write.
	var writer: _Writer = _lock_farm(path)
	if writer == null:
		return FARM_BUSY
	var data: Dictionary = snapshot()
	# A farm that could not load again must not replace one that can.
	var problem: String = data_problem(data)
	if problem != "":
		return "The farm can't be saved: " + problem
	problem = _write_data(data, path)
	if problem == "":
		_good[path] = _last_written  # checked above, and read back
		_note_farm(path, data)
	return problem


## A stop between renames left the newest whole farm under the scratch name.
## Keep its exact bytes and the backup. Never open it for writing if the move fails.
func _promote_temp(path: String, found: Dictionary = {}) -> String:
	var temp: String = path + ".tmp"
	if FileAccess.file_exists(path) or not FileAccess.file_exists(temp):
		return ""
	var checked: Dictionary = read_file(temp)
	if not checked.has("data"):
		return ""
	var error: Error = DirAccess.rename_absolute(temp, path)
	if error != OK:
		return "Could not recover %s (error %d)." % [path, error]
	found["data"] = checked["data"]
	return ""


func _write_data(data: Dictionary, path: String) -> String:
	# A retry in the same window may have skipped Continue.
	var problem: String = _promote_temp(path)
	if problem != "":
		return problem
	# The new file is complete before it replaces the old one.
	var temp: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return "Could not write %s (error %d)." % [temp, FileAccess.get_open_error()]
	var bytes: PackedByteArray = to_file_bytes(data)
	_last_written = _hash(bytes)
	file.store_buffer(bytes)
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		return "Could not write %s (error %d)." % [temp, write_error]
	# A full disk may show only once the file is closed.
	if read_back.call(temp) != bytes:
		return "Could not write %s: it does not read back the same." % temp
	if FileAccess.file_exists(path):
		# A file this game can't read (damaged, or from a newer version) is set
		# aside: it must not replace a good backup, or be lost.
		var aside: String = path + ".bak" if _loads(path) else _unreadable_path(path)
		var aside_error: Error = DirAccess.rename_absolute(path, aside)
		if aside_error != OK:
			return "Could not back up %s (error %d)." % [path, aside_error]
	# Stopped here, the farm is in the temporary file; _candidates() finds it.
	var move_error: Error = DirAccess.rename_absolute(temp, path)
	if move_error != OK:
		return "Could not replace %s (error %d)." % [path, move_error]
	return ""


## Whether the farm file at `path` can be opened. One this game wrote itself, and that has not
## changed since, needs no second reading: that takes longer the older the farm is.
func _loads(path: String) -> bool:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	return _good.get(path) == _hash(bytes) or from_file_bytes(bytes, path).has("data")


## A name for a file that can't be read. One set aside earlier is kept.
func _unreadable_path(path: String) -> String:
	var aside: String = path + ".unreadable"
	var number: int = 2
	while FileAccess.file_exists(aside):
		aside = "%s.unreadable%d" % [path, number]
		number += 1
	return aside


## The files that can hold the farm, newest first. The temporary file counts
## only while the save is missing: a write stopped between its two renames.
func _candidates(path: String) -> Array[String]:
	var found: Array[String] = []
	for file_path: String in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(file_path) and not (file_path == path + ".tmp" and path in found):
			found.append(file_path)
	return found


## True if there is a save, or a file that stands in for one, to try.
func exists(path: String = "") -> bool:
	path = farm_path(path)
	return not _candidates(path).is_empty()


## What Continue would load: { data }, with { problem } too when the newest save
## won't load and one before it is used instead; { problem } alone when none
## loads; {} when there is no save.
func check(path: String = "") -> Dictionary:
	path = farm_path(path)
	var found: Dictionary = {}
	for file_path: String in _candidates(path):
		var result: Dictionary = read_file(file_path)
		if result.has("data"):
			found["data"] = result["data"]
			break
		if not found.has("problem"):
			found["problem"] = result["problem"]
	return found


## Loads what check() found. Returns "" or why it failed; on a problem nothing
## changes.
func read(path: String = "") -> String:
	return _restore_found(check(path))


func _restore_found(found: Dictionary) -> String:
	if found.has("data"):
		_restore_checked(found["data"])
		return ""
	return found.get("problem", "There is no saved farm.")


## { data } from a save file that can load, or { problem }.
func read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return { "problem": "%s does not exist." % path }
	return from_file_bytes(FileAccess.get_file_as_bytes(path), path)


## `data` as a save file holds it: packed. Plain if it is too big to unpack again, or if
## what was packed does not unpack to the same, so a farm is never written unreadable.
func to_file_bytes(data: Dictionary) -> PackedByteArray:
	var payload: PackedByteArray = var_to_bytes(data)
	if payload.size() <= MOST_UNPACKED:
		var body: PackedByteArray = payload.compress(FileAccess.COMPRESSION_ZSTD)
		if not body.is_empty() and body.decompress(payload.size(), FileAccess.COMPRESSION_ZSTD) == payload:
			var size: PackedByteArray = []
			size.resize(4)
			size.encode_u32(0, payload.size())
			var head: PackedByteArray = _head(PACKED_VERSION)
			return head + _hash(head + size + body) + size + body
	return _plain(payload)


## { data } that can load from a save file of either form, or { problem } about `path`.
func from_file_bytes(bytes: PackedByteArray, path: String) -> Dictionary:
	var head: PackedByteArray = _head(PACKED_VERSION)
	if bytes.slice(0, head.size()) != head:
		return from_bytes(bytes, path, PACKED_VERSION)
	var start: int = head.size() + HASH_BYTES
	# The hash comes first: nothing damaged is ever unpacked.
	if bytes.size() <= start + 4 or _hash(head + bytes.slice(start)) != bytes.slice(head.size(), start):
		return { "problem": "%s is damaged." % path }
	var size: int = bytes.decode_u32(start)
	if size <= 0 or size > MOST_UNPACKED:
		return { "problem": "%s is damaged." % path }
	unpacked += 1
	var payload: PackedByteArray = bytes.slice(start + 4).decompress(size, FileAccess.COMPRESSION_ZSTD)
	if payload.size() != size:
		return { "problem": "%s is damaged." % path }
	return _from_payload(payload, path)


## `data` in the plain form, as co-op sends it.
func to_bytes(data: Dictionary) -> PackedByteArray:
	return _plain(var_to_bytes(data))


func _plain(payload: PackedByteArray) -> PackedByteArray:
	return _head(VERSION) + _hash(payload) + payload


## MAGIC and a format version.
func _head(version: int) -> PackedByteArray:
	var head: PackedByteArray = MAGIC.to_ascii_buffer()
	head.resize(MAGIC.length() + 4)
	head.encode_u32(MAGIC.length(), version)
	return head


## { data } that can load from to_bytes(), or { problem } about `path`. `newest` is the
## newest version the caller reads, for the words alone: only the plain form is read here.
func from_bytes(bytes: PackedByteArray, path: String, newest: int = VERSION) -> Dictionary:
	var header: int = MAGIC.length() + 4 + HASH_BYTES
	if bytes.size() <= header or bytes.slice(0, MAGIC.length()) != MAGIC.to_ascii_buffer():
		return { "problem": "%s is not a save file." % path }
	var version: int = bytes.decode_u32(MAGIC.length())
	if version != VERSION:
		return { "problem": "%s is save version %d; this game reads %s." % [path, version,
			"version %d" % VERSION if newest == VERSION else "versions %d to %d" % [VERSION, newest]] }
	var payload: PackedByteArray = bytes.slice(header)
	if _hash(payload) != bytes.slice(MAGIC.length() + 4, header):
		return { "problem": "%s is damaged." % path }
	return _from_payload(payload, path)


func _from_payload(payload: PackedByteArray, path: String) -> Dictionary:
	var data: Variant = bytes_to_var(payload)
	if typeof(data) != TYPE_DICTIONARY:
		return { "problem": "%s holds no farm." % path }
	var problem: String = data_problem(data)
	if problem != "":
		return { "problem": "%s can't load: %s" % [path, problem] }
	return { "data": data }


func _hash(payload: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(payload)
	return context.finish()
