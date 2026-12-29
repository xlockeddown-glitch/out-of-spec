extends RefCounted
## The farmer of tools/soak_old.gd: fields, calibration and talk by day, then a handful of commands
## with words out of that build's own tests. Simple on purpose: it has to run on any build.

var tree: SceneTree
var words: RefCounted
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var done: Dictionary = {}


func play(in_tree: SceneTree, options: Dictionary) -> int:
	tree = in_tree
	rng.seed = int(options.get("seed", "1"))
	words = (load("res://tools/soak_words.gd") as GDScript).new()
	words.read(FarmCommands)
	GameClock.set_process(false)
	CoopBeds.cooldown_ms = 0
	var stage: Node = Node.new()
	stage.scene_file_path = SceneSwitcher.FARM_SCENE
	tree.root.add_child(stage)
	tree.current_scene = stage
	var problem: String = SaveGame.start_new()
	if problem != "":
		print("SOAK OLD: no farm: ", problem)
		return 1
	if options.has("unlocked"):
		load("res://scripts/autoload/PlaytestUnlock.gd").apply(GameState)
	# The first morning's walk to the tractor is not what a save is made for.
	if "TRACTOR_JOB_DONE" in GameState.get_script().get_script_constant_map():
		GameState.tractor_job = GameState.get_script().get_script_constant_map()["TRACTOR_JOB_DONE"]
	CoopWalkers.out.clear()
	for i: int in int(options.get("days", "10")):
		await one_day()
	problem = SaveGame.write(str(options["save"]))
	print("SOAK OLD: day %d, %d CR, %d kinds of command done, save %s" % [GameClock.get_day_index(), GameState.credits, done.size(), problem if problem != "" else "written"])
	return 0 if problem == "" else 1


func act(action: StringName, arguments: Array = []) -> void:
	if not action in FarmCommands.ACTIONS:
		return
	var answer: Variant = await FarmCommands.request(action, arguments)
	if answer is String and answer == "" or answer is bool and answer or answer is int and answer > 0 or answer is Dictionary and answer.get("ok", false):
		done[action] = int(done.get(action, 0)) + 1


func one_day() -> void:
	var day: int = GameClock.get_day_index()
	for x: int in range(-2, 2):
		for z: int in range(-2, 2):
			var cell := Vector3i(x, 0, z)
			await act(&"harvest_crop", [cell])
			await act(&"till", [cell])
			await act(&"plant_crop", [cell, "dust_turnip", 0, GameState.seed_cost("dust_turnip")])
	await act(&"sell_harvest_to_lin")
	for npc: String in ["lin", "bram", "odalys", "orin"]:
		await act(&"talk_to_npc", [npc])
	for id: String in GameState.sensors.keys():
		if GameState.sensors[id].cal_due_day <= day + 1:
			await act(&"calibrate_at_bench", [id])
	_run_clock(120)
	_drive_to_dome()
	await act(&"use_airlock", ["dome"])
	await act(&"collect_spool")
	await act(&"slot_spool_into_relay")
	for i: int in 60:
		var action: StringName = FarmCommands.ACTIONS[rng.randi_range(0, FarmCommands.ACTIONS.size() - 1)]
		var said: Array = words.lines[action]
		if said.is_empty() or action in [&"go_to_bed", &"book_shuttle", &"book_long_haul", &"book_expedition"]:
			continue
		await act(action, said[rng.randi_range(0, said.size() - 1)].duplicate(true))
	await act(&"use_airlock", ["farm"])
	_run_clock(120)
	if GameClock.get_day_index() == day:
		await act(&"go_to_bed")
	if GameClock.get_day_index() == day:
		GameClock.skip_to_next_morning()
	await tree.process_frame


## Slice 831's dome takes only someone at its door. Older builds have no door to ask for.
func _drive_to_dome() -> void:
	if GameState.has_method(&"dome_door_spot"):
		var door: Vector2 = GameState.call(&"dome_door_spot")
		GameState.park_rover(GameState.rover_for(GameState.local_player_id), Transform3D(Basis.IDENTITY, Vector3(door.x, 0.05, door.y)))


func _run_clock(seconds: int) -> void:
	for i: int in seconds:
		GameClock._process(1.0)
