extends RefCounted
## One farm played alone from its first morning, with the morning checks. Started by tools/soak.gd.

const Farmer: GDScript = preload("res://tools/soak_farmer.gd")
const Checks: GDScript = preload("res://tools/soak_checks.gd")
const Words: GDScript = preload("res://tools/soak_words.gd")
const Commands: GDScript = preload("res://tools/soak_commands.gd")
const Late: GDScript = preload("res://tools/soak_late.gd")
## A farm saved, played a day, loaded back and played the same day must come out the same. Every so many days.
const REPLAY_EVERY: int = 10
## The farm is closed and opened from its file, as a player who quits does. Every so many days.
const REOPEN_EVERY: int = 7
## The game's own scenes, opened with the farm as it stands when "views" is asked for.
const VIEWS_EVERY: int = 20
const VIEWS: Array[String] = ["main_farm", "dome_interior", "basalt_tunnels", "flooded_aquifer", "colony_mine", "ice_caves", "valles_marineris", "olympus_caves", "polar_caps",
	"phobos_hub", "phobos_deep", "phobos_deep2", "phobos_service_tunnel", "deimos_hub", "deimos_deep", "belt_hub", "belt_claim", "moon_hub", "moon_cave", "title_menu"]

## Stands in for the open scene. On a moon its walker stands by the camp's bed.
class Stage extends Node:
	var walker: Node3D = Node3D.new()
	func _init() -> void:
		add_child(walker)


var tree: SceneTree
var options: Dictionary
var errors: Object
var farmer: RefCounted
var words: RefCounted
var commands: Node
var stage: Node
var days: int = 0
## Times the game itself changed the scene (the 02:00 rescue does).
var opened_by_game: int = 0
## Opening an older save: what is not as it was written, for a person to read. New fields are left out.
var loaded_as: Array = []
## What a run with a guest adds to its report.
var extra: Dictionary = {}
var world_seed: int = 0
## Kind and text -> { kind, text, day, clock, times, last_day, after, trail }.
var faults: Dictionary = {}
var rows: Array[Dictionary] = []
var open_since: Dictionary = {}
## Daily ask -> the days it was done.
var asks: Dictionary = {}
var started: int = 0
var _doing: String = "starting"
var _watched: float = 0.0


func play(in_tree: SceneTree, with_options: Dictionary, with_errors: Object) -> int:
	tree = in_tree
	options = with_options
	errors = with_errors
	started = Time.get_ticks_msec()
	days = int(options.get("days", "10"))
	world_seed = int(options.get("seed", "1"))
	var kind: String = str(options.get("farmer", Farmer.CAREFUL))
	if not kind in Farmer.FARMERS:
		print("SOAK REFUSED: farmer must be one of %s." % [Farmer.FARMERS])
		return 2
	set_up()
	if options.has("host") or options.has("join"):
		return await (load("res://tools/soak_coop.gd") as GDScript).new().play(self, kind)
	var opened: String = open_farm()
	if opened != "":
		fault("farm did not open", opened)
		report()
		return 1
	farmer = make_farmer(GameState.local_player_id, kind)
	if options.has("slide"):
		farmer.slides_from = GameClock.get_day_index() + int(options["slide"])
	look_for_errors()
	var last_day: int = GameClock.get_day_index() + days
	while GameClock.get_day_index() < last_day:
		await one_day()
	if options.has("farms"):
		await shelf_check(kind)
	if options.has("save"):
		var problem: String = SaveGame.write(str(options["save"]))
		if problem != "":
			fault("save failed", problem)
	sync_cost()  # last: the farm comes out of it as a friend has it, without the host's secrets
	report()
	return 0


func set_up() -> void:
	GameClock.set_process(false)  # only run_clock() moves it, so a run comes out the same again
	CoopBeds.cooldown_ms = 0
	words = Words.new()
	commands = Commands.new()
	words.read(commands)
	set_scene(SceneSwitcher.FARM_SCENE)


func make_farmer(who: String, kind: String) -> RefCounted:
	var made: RefCounted = Farmer.new()
	made.start(who, kind, commands, words, world_seed)
	made.due_dates_only = options.has("stickers")
	made.odd_jobs = 60 if options.has("odds") else 0
	made.after = _after
	made.run_clock = run_clock
	made.set_scene = set_scene
	made.down_there = func(zone: String) -> void:
		reopen_check("closing the farm down in %s and opening it there" % zone, [zone, GameState.rover_depth])
		set_scene(SceneSwitcher.FARM_SCENE)
	made.stand_at = func(player: String, at: Vector2) -> void:
		CoopWalkers.stand(player, Vector3(at.x, Terrain.height(at, GameState.dug), at.y))
	return made


## A new farm on this run's own seed, or a copy of a saved one. `late` makes an old one of it.
func open_farm() -> String:
	var problem: String = _open_farm()
	if problem != "" or not options.has("late"):
		return problem
	_doing = "making an old farm of it"
	extra["lifted"] = Late.dress(GameState.local_player_id)
	problem = GameState.farm_dict_problem(GameState.farm_to_dict())
	return problem if problem != "" else SaveGame.write()


func _open_farm() -> String:
	if options.has("load"):
		var copy: Error = DirAccess.copy_absolute(str(options["load"]), ProjectSettings.globalize_path(SaveGame.DEFAULT_PATH))
		if copy != OK:
			return "Could not copy the save (%d)." % copy
		var had: Dictionary = SaveGame.from_file_bytes(FileAccess.get_file_as_bytes(str(options["load"])), "The old save")
		var refused: String = SaveGame.continue_farm()
		if refused == "" and had.has("data"):
			_doing = "opening an older build's save"
			loaded_as = Checks.differences(had["data"]["farm"], GameState.farm_to_dict(), "", 40).filter(func(row: String) -> bool: return not ": new " in row)
		return refused
	var problem: String = SaveGame.start_new()
	if problem != "":
		return problem
	SaveGame.farm_open = false
	var fresh: Node = (GameState.get_script() as GDScript).new()
	fresh._set_up_farm(world_seed)
	problem = GameState.farm_from_dict(fresh.farm_to_dict())
	fresh.free()
	GameState.begin_tractor_job()
	GameState.update_quests()
	if options.has("unlocked"):
		PlaytestUnlock.apply(GameState)
	SaveGame.farm_open = problem == ""
	return problem if problem != "" else SaveGame.write()


## The clock runs as it does while someone plays: a second at a time, so everything that lives on it does.
func run_clock(seconds: float) -> void:
	for i: int in ceili(seconds):
		GameClock._process(1.0)


func one_day() -> void:
	var day: int = GameClock.get_day_index()
	farmer.trail.append("--- day %d" % day)
	set_scene(SceneSwitcher.FARM_SCENE)
	await farmer.play_day(day)
	if GameClock.get_day_index() == day:
		set_scene(SceneSwitcher.FARM_SCENE)
		if not await farmer.to_bed():
			fault("could not go to bed", "%s; at %s" % [farmer.tally.get(&"go_to_bed", [0, 0, "?"])[2], farmer.place()])
			GameClock.skip_to_next_morning()
	await tree.process_frame  # the autosave and the freed nodes
	await tree.process_frame
	_doing = "the morning"
	look_for_errors()
	morning(GameClock.get_day_index())
	if not farmer.stuck.is_empty():
		fault("on foot without a rover", farmer.stuck[0].get_slice(": ", 1), farmer.stuck[0])
		farmer.stuck.clear()
	if day % REPLAY_EVERY == 0:
		replay_check()
	if day % int(options.get("reopen", REOPEN_EVERY)) == 0:
		reopen_check("closing the farm and opening it from its file")
	if options.has("views") and day % VIEWS_EVERY == 0:
		await look_round()
	look_for_errors()


## Beds and moons ask which scene is open. None is here, so a bare node says it is the one.
func set_scene(path: String) -> void:
	if tree.current_scene != null and tree.current_scene != stage:
		tree.current_scene.queue_free()  # the game opened a real one, as it does when it carries a player home
		opened_by_game += 1
	if not is_instance_valid(stage):
		stage = Stage.new()
	if not stage.is_inside_tree():
		tree.root.add_child(stage)
	if tree.current_scene != stage:
		tree.current_scene = stage
	stage.scene_file_path = path
	var zone: String = ZonePresence.for_scene(path)[0] if not ZonePresence.for_scene(path).is_empty() else ""
	stage.walker.position = Camp.position(zone) if Camp.is_moon_camp(zone) else Vector3.ZERO


func _after(action: StringName, arguments: Array, _answer: Variant) -> void:
	if options.has("watch"):  # watch=<instrument>: says when its true error moves by a tenth of its limit
		var sensor: DriftingSensor = GameState.get_sensor(str(options["watch"]))
		if absf(sensor.error - _watched) > sensor.mpe * 0.1:
			print("WATCH %s %s: %.3f -> %.3f after %s%s, due day %d" % [GameClock.format_now(), options["watch"], _watched, sensor.error, action, arguments, sensor.cal_due_day])
			_watched = sensor.error
	_doing = "%s%s" % [action, var_to_str(arguments).replace("\n", " ")]
	look_for_errors()
	note_asks()


func look_for_errors() -> void:
	for row: Dictionary in errors.take():
		var kind: String = "script error" if row["script"] else ("game warning" if row["warning"] else "engine error")
		fault(kind, "%s (%s)" % [row["text"], row["at"]], "; ".join(row["trace"]))


## Notes a fault once, with the first time it came and what led to it, and counts the rest.
func fault(kind: String, text: String, trace: String = "") -> void:
	# Numbers differ from day to day; the same fault is the same without them.
	var key: String = kind + "|" + RegEx.create_from_string("\\d+").sub(text, "#", true)
	if faults.has(key):
		faults[key]["times"] += 1
		faults[key]["last_day"] = GameClock.get_day_index()
		return
	faults[key] = { "kind": kind, "text": text, "day": GameClock.get_day_index(), "clock": GameClock.format_now(), "times": 1,
		"last_day": GameClock.get_day_index(), "after": _doing, "trace": trace, "trail": farmer.trail.duplicate() if farmer != null else [] }
	print("FAULT %s: %s [%s, after %s]" % [kind, text.left(300), GameClock.format_now(), _doing.left(120)])


## After every command: the next morning takes a done ask out, and a trip can end after midnight.
func note_asks() -> void:
	var me: String = GameState.local_player_id
	for id: Variant in GameState.player_quest_state.get(me, {}):
		var entry: Dictionary = GameState.player_quest_state[me][id]
		if str(id).begins_with("daily_") and int(entry.get("done", -1)) >= 0:
			asks[str(id)] = (asks.get(str(id), {}) as Dictionary).merged({ entry["done"]: true })


func morning(day: int) -> void:
	var data: Dictionary = GameState.farm_to_dict()
	for row: Array in Checks.round_trip(GameState, data) + Checks.dangling(GameState, words):
		# A load brings a traveller to the hub or home and says so on the phone. That is meant.
		if data["shuttle_trips"].is_empty() or not str(row[1]).trim_prefix("/").get_slice("/", 0).get_slice(":", 0) in ["phone_log", "phone_count", "dose_state", "badge_dose", "shuttle_trips"]:
			# The farmer is put where it wants to be, sometimes on a rock. A load nudges such a rover clear.
			if not str(row[1]).begins_with("/rover_transforms/"):
				fault(row[0], row[1])
	for path: String in Checks.not_finite(data):
		fault("not a finite number", path)
	var open: Dictionary = Checks.open_quests(GameState)
	for id: Variant in open_since.keys():
		if not open.has(id):
			open_since.erase(id)  # a daily one or a repeat starts again
	for id: String in open:
		if not open_since.has(id) or open_since[id][0] != open[id][1]:
			open_since[id] = [open[id][1], day]
	var sizes: Dictionary = Checks.sizes(data)
	var total: int = 0
	for key: String in sizes:
		total += sizes[key]
	var xp: int = 0
	for skill: Variant in GameState.player_skill_xp.get(farmer.who, {}):
		xp += int(GameState.player_skill_xp[farmer.who][skill])
	var shop: Dictionary = Late.left_to_buy(farmer.who)
	rows.append({ "day": day, "credits": GameState.credits, "shop": shop.size(), "shop_cr": shop.values().reduce(func(sum: int, price: int) -> int: return sum + price, 0), "xp": xp, "lab_xp": GameState.lab_xp, "lab_level": GameState.lab_level(), "credibility": GameState.credibility,
		"open_quests": open.size(), "done_quests": GameState.quest_state.values().filter(func(entry: Dictionary) -> bool: return int(entry.get("done", -1)) >= 0).size(),
		"spools": GameState.optical_silk_spools, "ore": GameState.crystal_ore, "stone": GameState.stone, "jobs_done": GameState.job_log.size(),
		"save_bytes": total, "memory_mb": snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), "ms": Time.get_ticks_msec() - started, "sizes": sizes })
	if options.has("verbose") or day % 10 == 1:
		print("day %d: %d CR, lab level %d, %d quests open, %d done, save %d bytes, %.1f s" % [day, GameState.credits, GameState.lab_level(), open.size(), rows[-1]["done_quests"], total, (Time.get_ticks_msec() - started) / 1000.0])


## The same idle day twice: on from here, and on from a save of here. What differs is not in the save.
func replay_check() -> void:
	_doing = "an idle day, played on and played again from a save"
	if not GameState.shuttle_trips.is_empty():
		return
	GameState.update_quests_on_load()  # any command would, before the save
	var before: Dictionary = SaveGame.snapshot().duplicate(true)
	SaveGame.farm_open = false
	GameClock.skip_to_next_morning()
	var went: Dictionary = GameState.farm_to_dict()
	var problem: String = SaveGame.restore(before.duplicate(true))
	if problem != "":
		fault("save refused", problem)
	GameState.update_quests_on_load()
	GameClock.skip_to_next_morning()
	for row: String in Checks.differences(went, GameState.farm_to_dict(), "", 12):
		if row.begins_with("/rover_transforms/"):
			continue  # nudged off a rock, as in morning()
		fault("a loaded farm goes on differently", row)
	problem = SaveGame.restore(before)
	GameState.update_quests_on_load()
	SaveGame.farm_open = true


## `down` is [zone, depth] when the host's own player is there: the zone's screen says so again after a load.
func reopen_check(how: String, down: Array = []) -> void:
	_doing = how
	var problem: String = SaveGame.write()
	if problem != "":
		fault("save failed", problem)
		return
	var before: Dictionary = GameState.farm_to_dict()
	problem = SaveGame.continue_farm()
	if problem != "":
		fault("save refused", problem)
		SaveGame.farm_open = true
		return
	if not down.is_empty():
		set_scene(SceneSwitcher.FARM_SCENE)
		GameState.report_place(down[0], down[1], GameState.local_player_id)
	for row: String in Checks.differences(before, GameState.farm_to_dict()):
		if not row.begins_with("/rover_transforms/") and not Checks.is_idle_base(row):
			fault("opening the file changed the farm", "%s (%s)" % [row, how])


## What this farm would cost with a friend in it, in milliseconds a time: the host packs all of it once a
## second and after every command, and the friend's game takes all of it in. This computer's numbers.
func sync_cost() -> void:
	var bytes: PackedByteArray = FarmSync.capture(GameState)
	if bytes.is_empty():
		fault("too big to share", "%d bytes" % var_to_bytes(GameState.farm_to_dict()).size())
		return
	var packed: int = bytes.compress(FileAccess.COMPRESSION_ZSTD).size()
	var at: int = Time.get_ticks_usec()
	for i: int in 5:
		FarmSync.capture(GameState).compress(FileAccess.COMPRESSION_ZSTD)
	var host: float = (Time.get_ticks_usec() - at) / 5000.0
	at = Time.get_ticks_usec()
	FarmCommands.guest = true
	for i: int in 5:
		FarmSync.update(bytes)
	FarmCommands.guest = false
	extra["sync"] = { "kb": roundi(bytes.size() / 1024.0), "packed_kb": roundi(packed / 1024.0), "host_ms": snappedf(host, 0.1), "friend_ms": snappedf((Time.get_ticks_usec() - at) / 5000.0, 0.1) }


## The shelf of farms (MY FARMS): fills it, plays a day on each new farm, takes one away and starts
## one more. The first farm must come back as it was left, whatever was played beside it.
func shelf_check(kind: String) -> void:
	_doing = "several farms on the shelf"
	var first: String = SaveGame.open_path
	var problem: String = SaveGame.write()
	var left: Dictionary = GameState.farm_to_dict()
	var days_played: float = GameClock.elapsed_days
	var own_farmer: RefCounted = farmer
	var own_rows: Array[Dictionary] = rows.duplicate()
	for number: int in FarmShelf.MOST + 2:
		problem = SaveGame.start_new()
		if problem != "":
			if SaveGame.farms().size() != FarmShelf.MOST:
				fault("no new farm", problem)
			problem = SaveGame.remove_farm(str(SaveGame.farms()[1]["path"]))
			if problem != "":
				fault("farm not removed", problem)
			continue
		farmer = make_farmer(GameState.local_player_id, kind)
		await one_day()
		SaveGame.write()
	extra["shelf"] = SaveGame.farms().size()
	problem = SaveGame.continue_farm(first)
	farmer = own_farmer
	rows = own_rows
	if problem != "":
		fault("save refused", problem)
	elif GameClock.elapsed_days != days_played:
		fault("another farm's clock", "%f -> %f" % [days_played, GameClock.elapsed_days])
	for row: String in Checks.differences(left, GameState.farm_to_dict()):
		if not row.begins_with("/rover_transforms/") and not Checks.is_idle_base(row):
			fault("a farm changed beside another", row)
	look_for_errors()


## Opens the real scenes on this farm for a moment each. Headless, so nothing is drawn or walked.
func look_round() -> void:
	SaveGame.farm_open = false
	var here: Array = (GameState.player_places.get(farmer.who, [ZonePresence.FARM, 0]) as Array).duplicate()
	var before: Dictionary = SaveGame.snapshot().duplicate(true)
	if is_instance_valid(stage):
		stage.queue_free()
	for scene: String in VIEWS:
		_doing = "opening %s" % scene
		var path: String = "res://scenes/%s.tscn" % scene
		if not ResourceLoader.exists(path) or tree.change_scene_to_file(path) != OK:
			fault("scene did not open", scene)
			continue
		for i: int in 12:
			await tree.process_frame
		look_for_errors()
	await tree.process_frame
	stage = null
	set_scene(SceneSwitcher.FARM_SCENE)
	var problem: String = SaveGame.restore(before)
	if problem != "":
		fault("save refused", problem)
	GameClock.paused = false  # the title screen stops the clock
	GameState.player_places[farmer.who] = here
	set_scene(SceneSwitcher.FARM_SCENE)
	SaveGame.farm_open = true


## Instrument -> [calibrations, found in tolerance].
func calibrations() -> Dictionary:
	var out: Dictionary = {}
	for record: Dictionary in GameState.cal_log:
		var row: Array = out.get_or_add(str(record["instrument_id"]), [0, 0])
		row[0] += 1
		row[1] += int(record.get("as_found_in_tolerance", true))
	return out


func report() -> void:
	look_for_errors()
	var asked: int = 0
	var done: int = 0
	var never: Dictionary = {}
	var tally: Dictionary = farmer.tally if farmer != null else {}
	for action: StringName in commands.ACTIONS:
		var row: Array = tally.get(action, [0, 0, "never asked"])
		asked += row[0]
		done += row[1]
		if row[1] == 0:
			never[action] = row[2]
	var stuck: Dictionary = {}
	var open: Dictionary = Checks.open_quests(GameState)
	for id: String in open:
		stuck[id] = { "taken": open[id][0], "steps": "%d of %d" % [open[id][1], open[id][2]], "since": open_since.get(id, [0, 0])[1] }
	var out: Dictionary = { "farmer": options.get("farmer", "careful"), "seed": world_seed, "options": options, "commit": options.get("commit", ""),
		"last_day": GameClock.get_day_index(), "seconds": (Time.get_ticks_msec() - started) / 1000.0, "scenes_opened_by_the_game": opened_by_game, "commands": asked, "commands_done": done,
		"kinds_done": commands.ACTIONS.size() - never.size(), "kinds": commands.ACTIONS.size(), "never_done": never, "been": farmer.been.keys() if farmer != null else [],
		"faults": faults.values(), "days": rows, "open_quests": stuck, "tally": tally, "audits": GameState.audit_log.duplicate(true), "calibrations": calibrations() }
	out["shop_left"] = Late.left_to_buy(farmer.who) if farmer != null else {}
	out["notes"] = farmer.notes if farmer != null else []
	out["asks"] = asks.keys().map(func(id: String) -> Array: return [id, asks[id].size()])
	var me: String = GameState.local_player_id
	out["skills"] = Array(GameState.skill_ids()).map(func(skill: String) -> Array: return [skill, GameState.skill_level(skill, me)])
	out["fish"] = (GameState.fish_log.get(me, {}) as Dictionary).keys()
	out["books"] = farmer.books if farmer != null else {}
	if not loaded_as.is_empty():
		out["loaded_as"] = loaded_as
	out.merge(extra)
	var folder: String = str(options.get("out", ""))
	if folder != "":
		DirAccess.make_dir_recursive_absolute(folder)
		var file: FileAccess = FileAccess.open(folder.path_join(str(options.get("name", "run")) + ".json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(out, "\t"))
	print("SOAK DONE: day %d, %d commands asked, %d done, %d of %d kinds, %d faults, %.0f s" % [out["last_day"], asked, done, out["kinds_done"], out["kinds"], faults.size(), out["seconds"]])
