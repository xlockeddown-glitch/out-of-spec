extends RefCounted
## Screens change the farm through FarmCommands, which the co-op host will run.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

## List only actions whose screen is planned for a later slice. Keep empty when every action has a screen.
const NO_SCREEN_YET: Array[StringName] = [
	# The forge's screen comes in a later step.
	&"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"test_tool", &"set_gem", &"unset_gem", &"carry_tool",
]
## Sent by the side quests' reading card, which gets the action from its quest (slice 600).
const THROUGH_THE_CARD: Array[StringName] = [&"side_step", &"side_read", &"side_answer", &"side_choose"]
## The farm game screens that also send a cave job's actions, taken from the job's CaveJobs entry through its site.
const CAVE_JOB_SCREENS: Dictionary[String, String] = {
	"cave_cores": "res://scripts/ui/core_halves_ui.gd",
	"cave_frost": "res://scripts/ui/frost_zippers_ui.gd",
	"cave_sieve": "res://scripts/ui/grit_sieve_ui.gd",
}
## Not actions, and not for a screen to call either.
const RAW: Array[StringName] = [&"add_rover_usage", &"calibrate", &"park_rover", &"set_rover_uplink"]

signal answered(answer: Variant)

var _asked: Array = []


func _make() -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = GameStateScript.new()
	commands.state.build_registry()
	return commands


func _free(commands: Node) -> void:
	commands.state.free()
	commands.free()


func _ask_host(action: StringName, arguments: Array) -> Variant:
	_asked.append([action, arguments])
	return await answered


func test_every_action_is_a_typed_function() -> String:
	var commands: Node = _make()
	var bad: PackedStringArray = []
	for action: StringName in CommandsScript.ACTIONS:
		var method: Dictionary = commands._method(action)
		# A tank dip returns a Dictionary or a refusal String (test_fuel_gauge).
		var typed: bool = not method.is_empty() and method["return"]["type"] in [TYPE_STRING, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_DICTIONARY]
		if action == &"dip_fuel_tank" and not method.is_empty():
			typed = (method["return"]["usage"] & PROPERTY_USAGE_NIL_IS_VARIANT) != 0
		if not typed:
			bad.append(action)
			continue
		for arg: Dictionary in method["args"]:
			if not arg["type"] in [TYPE_STRING, TYPE_STRING_NAME, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3I, TYPE_ARRAY]:
				bad.append("%s %s" % [action, arg["name"]])
	_free(commands)
	return "" if bad.is_empty() else "Not plain, typed actions: " + ", ".join(bad)


func test_it_acts_for_the_named_player() -> String:
	var saved: float = GameClock.elapsed_days
	var commands: Node = _make()
	commands.state.local_player_id = "player_2"
	var mine: Dictionary = commands.request(&"calibrate_at_bench", [commands.state.HYGROMETER_ID])
	commands.state.player_places["player_3"] = [ZonePresence.DOME, 0]
	var theirs: Dictionary = commands.execute("player_3", &"calibrate_at_bench", [commands.state.HYGROMETER_ID])
	GameClock.elapsed_days = saved
	_free(commands)
	if mine.get("performed_by", "") != "player_2" or theirs.get("performed_by", "") != "player_3":
		return "Got %s and %s" % [mine, theirs]
	return ""


func test_bad_requests_are_refused() -> String:
	var commands: Node = _make()
	var problems: PackedStringArray = []
	var credits: int = commands.state.credits
	for bad: Array in [[&"add_credits", [1000]], [&"free", []], [&"set_interlock_override", ["robot_1"]],
			[&"set_interlock_override", ["robot_1", 1]],
			[&"calibrate", ["steering"]], [&"add_rover_usage", [1.0]], [&"park_rover", ["tractor", Transform3D.IDENTITY]],
			[&"rover_drove", [1.0]], [&"till", [Vector3(0.0, 0.0, 0.0)]], [&"mine_fissure", ["FissureA"]],
			[&"calibrate_at_bench", [null]],
			[&"forge_tool", ["hoe", 795.0, 332, 80]], [&"reforge_tool", [1, INF, 332, 80]],
			[&"test_tool", [1.5]],
			[&"give_tool", ["1", "player_2"]], [&"scrap_tool", [1, "player_1"]],
			[&"set_gem", [1, 2]], [&"unset_gem", ["1"]], [&"carry_tool", [1.0]],
			[&"fill_gem_order", ["diner", "0/0", "stamp", "player_1"]],
			[&"put_in_basket", [0, 1.5, "seen"]], [&"put_in_basket", [0, 1, "seen", "player_1"]],
			[&"gem_case_put", ["stamp", "player_1"]], [&"gem_case_take", ["ruby", "stamp", "player_1"]],
			[&"calibrate_at_bench", ["air_hygrometer", "player_9"]], [&"collect_spool", ["player_9", true, true]],
			[&"buy_substrate", [1]], [&"buy_substrate", ["rust_sand", "player_9"]],
			[&"buy_home_piece", [3]], [&"buy_home_piece", ["mushroom", "player_9"]],
			[&"set_home_piece", ["main", "hide"]], [&"set_home_piece", ["main", 1, "teapot"]], [&"set_home_piece", ["main", "hide", "teapot", "player_9"]],
			[&"lay_substrate", ["main"]], [&"lay_substrate", [4, "rust_sand"]], [&"lay_substrate", ["main", false]],
			[&"catch_species", ["cobalt_sentinel"]], [&"collect_enclosure_spool", []], [&"collect_enclosure_spool", [3]],
			[&"catch_sentinel", ["80"]], [&"catch_sentinel", []], [&"set_rover_lights", [1]], [&"watch_sentinel", ["rover_1_tunnels", Vector3.ZERO, 0.0]]]:
		if commands.problem(bad[0], bad[1]) == "":
			problems.append(str(bad))
	var kinds: Array = [commands.refusal(&"start_lab_grow", "no"), commands.refusal(&"collect_spool", "no"),
		commands.refusal(&"send_to_oirm", "no"), commands.refusal(&"add_credits", "no")]
	for bad: Array in [["player_2", &"add_credits", [1000]], ["", &"calibrate_at_bench", [commands.state.HYGROMETER_ID]]]:
		var answer: Variant = commands.execute(bad[0], bad[1], bad[2])
		if commands.state.credits != credits or not commands.state.cal_log.is_empty() or (answer is Dictionary and not answer.get("no_answer", false)):
			problems.append(str(bad))
	_free(commands)
	if not problems.is_empty():
		return "These must be refused: " + ", ".join(problems)
	if kinds[0] != "no" or kinds[1] != false or kinds[2].get("reason", "") != "no" or kinds[2]["ok"] or kinds[3] != "no":
		return "A refusal must have the action's own type, got %s" % [kinds]
	return ""


func test_a_guest_waits_for_the_host() -> String:
	var commands: Node = _make()
	commands.guest = true
	var cut_off: Variant = commands.request(&"start_lab_grow")
	if cut_off != "Not connected to the host." or not commands.state.lab_build.is_empty():
		_free(commands)
		return "A guest cut off from the host must do nothing, got %s" % cut_off
	commands.remote = _ask_host
	var got: Array = []
	var ask: Callable = func() -> void: got.append(await commands.request(&"start_lab_grow"))
	ask.call()
	if not got.is_empty() or _asked != [[&"start_lab_grow", []]]:
		_free(commands)
		return "The host must be asked, and nothing done here: %s, %s" % [got, _asked]
	ask.call()
	answered.emit("Not enough credits.")
	ask.call()
	answered.emit(7)
	var lab_build: Dictionary = commands.state.lab_build
	var asked: int = _asked.size()
	_free(commands)
	if got != ["Still waiting for the host.", "Not enough credits.", FarmCommands.MAYBE_DONE_TEXT] or asked != 2 or not lab_build.is_empty():
		return "Got %s after %d requests" % [got, asked]
	return ""


func test_guest_dip_accepts_readings_or_a_refusal() -> String:
	var commands: Node = _make()
	commands.guest = true
	commands.remote = _ask_host
	var got: Array = []
	var ask: Callable = func() -> void: got.append(await commands.request(&"dip_fuel_tank", [GameState.ROVER]))
	var readings: Dictionary = {"liters": 9.25, "gauge": 11.0, "text": "DIPSTICK", "band": DriftingSensor.Band.OUT_OF_TOLERANCE}
	for answer: Variant in [readings, "Stand beside the rover.", null]:
		ask.call()
		answered.emit(answer)
	_free(commands)
	if got != [readings, "Stand beside the rover.", FarmCommands.MAYBE_DONE_TEXT]:
		return "Unexpected dip answers: %s" % [got]
	return ""


func test_a_guest_cannot_make_soil_or_ore() -> String:
	var commands: Node = _make()
	var problems: PackedStringArray = []
	for cell: Vector3i in [Vector3i(6, 0, 0), Vector3i(0, 0, -7), Vector3i(0, 1, 0)]:
		if commands.execute("player_2", &"till", [cell]):
			problems.append("Tilled off the plot: %s" % cell)
	if commands.execute("player_2", &"mine_fissure", [&"made_up"]) or commands.state.crystal_ore != 0:
		problems.append("Mined a fissure that is not there")
	if not commands.execute("player_2", &"till", [Vector3i(3, 0, -4)]) or not commands.execute("player_2", &"mine_fissure", [&"FissureH"]):
		problems.append("Real soil and fissures must work")
	if commands.execute("player_2", &"plant_crop", [Vector3i(3, 0, -4), "no_such_crop", 0, 0]) == "":
		problems.append("Planted a crop that is not in the data")
	var kinds: Array = [commands.refusal(&"sell_harvest_to_lin", "no"), commands.refusal(&"adjust_setpoint", "no")]
	if typeof(kinds[0]) != TYPE_INT or kinds[0] != 0 or kinds[1] != -1.0:
		problems.append("Refusals of the wrong kind: %s" % [kinds])
	_free(commands)
	var named: RegEx = RegEx.create_from_string(r"\[node name=.(\w+). type=.Node3D. parent=.WorldView/WorldViewport/World/Fissures.")
	var fissures: Array[StringName] = []
	for found: RegExMatch in named.search_all(FileAccess.get_file_as_string("res://scenes/main_farm.tscn")):
		fissures.append(StringName(found.get_string(1)))
	if fissures != GameStateScript.FISSURES:
		problems.append("GameState.FISSURES is not the scene's: %s" % [fissures])
	return "\n".join(problems)


func test_a_guest_breaks_only_boulders_that_stand() -> String:
	var commands: Node = _make()
	var problems: PackedStringArray = []
	for arguments: Array in [[], [&""], [&"FissureA"], [&"RockE"], [&"rocka"], ["RockA"], [0], [&"RockA", "player_1"]]:
		if commands.execute("player_2", &"hit_boulder", arguments) != 0:
			problems.append("Hit %s" % [arguments])
	if not commands.state.boulder_hits.is_empty():
		problems.append("A refused hit must change nothing")
	var told: Array = [0]
	commands.state.boulders_changed.connect(func() -> void: told[0] += 1)
	for hit: int in range(1, GameStateScript.BOULDER_HITS + 1):
		if commands.state.is_boulder_broken(&"RockA") or commands.execute("player_2", &"hit_boulder", [&"RockA"]) != hit:
			problems.append("Hit %d must count" % hit)
	if not commands.state.is_boulder_broken(&"RockA") or commands.state.is_boulder_broken(&"RockB"):
		problems.append("The last hit must break that boulder only")
	if commands.execute("player_2", &"hit_boulder", [&"RockA"]) != 0 or told[0] != GameStateScript.BOULDER_HITS:
		problems.append("A broken boulder can't be hit, and each hit is told once")
	_free(commands)
	var named: RegEx = RegEx.create_from_string(r"\[node name=.(\w+). type=.StaticBody3D. parent=.WorldView/WorldViewport/World/Rocks.")
	var boulders: Array[StringName] = []
	for found: RegExMatch in named.search_all(FileAccess.get_file_as_string("res://scenes/main_farm.tscn")):
		boulders.append(StringName(found.get_string(1)))
	if boulders != GameStateScript.BOULDERS:
		problems.append("GameState.BOULDERS is not the scene's: %s" % [boulders])
	return "\n".join(problems)


func test_a_boulder_must_be_close_in_front_and_stand() -> String:
	var boulder := Boulder.new()
	boulder.name = "RockD"
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4, 3, 2)
	var model := Node3D.new()
	model.name = "Model"
	boulder.add_child(shape)
	boulder.add_child(model)
	var saved: Dictionary = GameState.boulder_hits.duplicate()
	GameState.boulder_hits.clear()
	(Engine.get_main_loop() as SceneTree).root.add_child(boulder)
	boulder.position = Vector3(10, 0, 10)
	var problems: PackedStringArray = []
	for near: Vector3 in [Vector3(12.6, 5, 10), Vector3(10, 0, 8.4), Vector3(8, 0, 11.6), Vector3(10, 0, 10)]:
		if not boulder.is_in_reach(near):
			problems.append("%s must be in reach" % near)
	for far: Vector3 in [Vector3(12.8, 0, 10), Vector3(10, 0, 8.2), Vector3(12.6, 0, 11.6), Vector3.ZERO]:
		if boulder.is_in_reach(far):
			problems.append("%s must be out of reach" % far)
	var whole: float = model.scale.x
	GameState.hit_boulder(&"RockD")
	if model.scale.x >= whole or not model.visible:
		problems.append("A hit must show")
	for hit: int in GameState.BOULDER_HITS:
		GameState.hit_boulder(&"RockD")
	if boulder.is_in_reach(Vector3(10, 0, 8.4)) or model.visible:
		problems.append("A broken boulder must be gone")
	boulder.free()
	GameState.boulder_hits.assign(saved)
	return "\n".join(problems)


func test_a_guest_digs_and_fills_only_by_the_rules() -> String:
	var commands: Node = _make()
	commands.state.diggers["player_2"] = 0
	var problems: PackedStringArray = []
	for cell: Vector3i in [Vector3i(0, 0, 0), Vector3i(20, 1, 20), Vector3i(2147483647, 0, -2147483648), Vector3i(-59, 0, 59)]:
		if commands.execute("player_2", &"dig", [cell, 0, false]) == "" or commands.execute("player_2", &"fill", [cell, 0, false]) == "":
			problems.append("Changed the ground at %s" % cell)
	for arguments: Array in [[], [Vector2i(20, 20)], [Vector3(20, 0, 20)], ["x"], [Vector3i(20, 0, 20), "player_1"]]:
		for action: StringName in [&"dig", &"fill"]:
			if commands.execute("player_2", action, arguments) == "":
				problems.append("Did %s with %s" % [action, arguments])
	if not commands.state.dug.is_empty():
		problems.append("A refused dig must change nothing")
	var told: Array = [0]
	commands.state.terrain_changed.connect(func() -> void: told[0] += 1)
	var cell := Vector3i(20, 0, 20)
	if commands.execute("player_2", &"dig", [cell, 0, false]) != "" or commands.state.dug.get(Vector2i(20, 20), 0) != 1:
		problems.append("A guest must dig")
	if commands.execute("player_2", &"dig", [cell, 0, false]) == "" or commands.state.dug[Vector2i(20, 20)] != 1:
		problems.append("Dug too steep")
	if commands.execute("player_2", &"fill", [cell, 0, false]) != "" or not commands.state.dug.is_empty() or told[0] != 2:
		problems.append("A guest must fill, and each change be told")
	for action: StringName in [&"dig", &"fill"]:
		if action not in CoopWalkers.ON_FOOT or action in CoopWalkers.WHILE_RIDING or action in FarmCommands.NO_WAKE:
			problems.append("Wrong shovel permissions for " + action)
	_free(commands)
	return "\n".join(problems)


func test_zero_steering_is_no_calibration() -> String:
	var saved: float = GameClock.elapsed_days
	var commands: Node = _make()
	var record: Dictionary = commands.execute("player_2", &"zero_steering", [])
	var logged: int = commands.state.cal_log.size()
	GameClock.elapsed_days = saved
	_free(commands)
	if record.get("performed_by", "") != "player_2" or record.get("traceable", true) or logged != 1:
		return "Got %s, %d logged" % [record, logged]
	return ""


func test_rover_reports_are_the_hosts_alone() -> String:
	var commands: Node = _make()
	var gs: Node = commands.state
	var problems: PackedStringArray = []
	var error: float = gs.steering.error
	var asked: int = _asked.size()
	commands.guest = true
	commands.remote = _ask_host
	commands.rover_drove(100.0)
	commands.rover_uplink("tractor", true)
	commands.rover_parked("tractor", Transform3D.IDENTITY)
	if gs.steering.error != error or not gs.rover_uplinks.is_empty() or not gs.rover_transforms.is_empty() or _asked.size() != asked:
		problems.append("A guest's rover must change and ask nothing")
	commands.guest = false
	for bad: float in [NAN, INF, -5.0]:
		commands.rover_drove(bad)
	commands.rover_parked("tractor", Transform3D(Basis.IDENTITY, Vector3(NAN, 0.0, 0.0)))
	if gs.steering.error != error or not gs.rover_transforms.is_empty():
		problems.append("Bad reports must be ignored")
	commands.rover_drove(100.0)
	commands.rover_uplink("tractor", true)
	commands.rover_parked("tractor", Transform3D.IDENTITY)
	if gs.steering.error == error or not gs.rover_uplinks.has("tractor") or not gs.rover_transforms.has("tractor"):
		problems.append("The host's rover must count")
	_free(commands)
	return "\n".join(problems)


func test_a_refused_till_is_not_shown() -> String:
	var saved: Dictionary = GameState.tilled_cells.duplicate()
	var grid := FarmGrid.new()
	grid._ready()
	var cell := Vector3i(2, 0, 2)
	GameState.tilled_cells.erase(cell)
	grid.set_cell_item(cell, FarmGrid.Tile.SOIL_UNTILLED)
	FarmCommands.guest = true  # and not connected
	var result: int = await grid.till_cell(cell)
	FarmCommands.guest = false
	var item: int = grid.get_cell_item(cell)
	grid.free()
	GameState.tilled_cells = saved
	if result != FarmGrid.TillResult.REFUSED or item != FarmGrid.Tile.SOIL_UNTILLED:
		return "Got result %d, tile %d" % [result, item]
	return ""


## The actions a script asks for: named in the request itself (either side of an "if ... else"), kept in a
## variable that the same function sets, or handed to a function that passes its first argument on.
## A screen whose tests give it a stand-in for FarmCommands asks through its _asker().
## `heirs` is the text of the scripts that extend this one: they may set the variable or call the function instead.
static func _asked_in(text: String, heirs: String = "") -> Array[StringName]:
	var request: RegEx = RegEx.create_from_string(r"(?:FarmCommands|\b_asker\(\))\.request(?:\.bind)?\(([^,()\[\]]*)")
	var literal: RegEx = RegEx.create_from_string(r"&\"(\w+)\"")
	var word: RegEx = RegEx.create_from_string(r"^\w+$")
	var out: Array[StringName] = []
	for body: String in ("\n" + text).replace("\nstatic func ", "\nfunc ").split("\nfunc "):
		for call: RegExMatch in request.search_all(body):
			var what: String = call.get_string(1).strip_edges()
			var places: PackedStringArray = [what]
			if word.search(what) != null:
				var passes_on: RegExMatch = RegEx.create_from_string(r"^(\w+)\(%s\s*:" % what).search(body)
				var given: String = r"(?m)^\s*(?:var\s+)?%s\b[^=\n]*=(?!=)(.*)$" % what
				if passes_on != null:
					given = r"(?<![\w.])%s\(([^,()\[\]]*)" % passes_on.get_string(1)
				for found: RegExMatch in RegEx.create_from_string(given).search_all((text if passes_on != null else body) + "\n" + heirs):
					places.append(found.get_string(1))
			for place: String in places:
				for found: RegExMatch in literal.search_all(place):
					out.append(StringName(found.get_string(1)))
	return out


func test_the_scan_knows_how_a_screen_asks() -> String:
	for row: Array in [
		["func a():\n\tFarmCommands.request(&\"dig\", [1])", [&"dig"]],
		["func a():\n\tFarmCommands.request.bind(&\"dig\")", [&"dig"]],
		["func a():\n\tFarmCommands.request(&\"dig\" if held else &\"fill\", [1])", [&"dig", &"fill"]],
		["func a():\n\t_pending = &\"dig\"\n\tawait FarmCommands.request(_pending, [1])\n\t_pending = &\"\"", [&"dig"]],
		["func a():\n\t_ask(&\"dig\", [])\nfunc _ask(action: StringName, args: Array):\n\tFarmCommands.request(action, args)", [&"dig"]],
		["func a():\n\tawait _asker().request(&\"dig\", [1])", [&"dig"]],
		["func a():\n\t_ask(&\"dig\", [])\nfunc _ask(action: StringName, args: Array):\n\t_asker().request(action, args)", [&"dig"]],
		# A name that never reaches a request does not count.
		["func a():\n\t_pending = &\"dig\"\nfunc b():\n\tFarmCommands.request(_pending, [1])", []],
		["func a():\n\t_show(&\"dig\")\nfunc _show(action: StringName):\n\tprint(action)", []],
		["func a():\n\tif action == &\"dig\":\n\t\tFarmCommands.request(action, [])", []],
		["func a():\n\tGameState.dig(1)", []],
	]:
		var got: Array[StringName] = _asked_in(row[0])
		if got != Array(row[1], TYPE_STRING_NAME, &"", null):
			return "%s gave %s, not %s" % [row[0], got, row[1]]
	var base: String = "func close():\n\tFarmCommands.request(_cancel)"
	if not _asked_in(base).is_empty() or _asked_in(base, "func _init():\n\t_cancel = &\"dig\"").count(&"dig") != 1:
		return "A variable that an heir sets must count for its base"
	var asks: String = "func _ask(action: StringName, args: Array):\n\tFarmCommands.request(action, args)"
	if _asked_in(asks, "func a():\n\t_ask(&\"dig\", [])").count(&"dig") != 1:
		return "A command that an heir hands to its base must count"
	return ""


## It knows only the listed actions, and the calls named here that must not be
## made raw: another GameState change would pass unseen. The seed and starting set
## point (cycle_seed, adjust_planting_offset) are choices, sent with each planting.
func test_screens_do_not_change_the_farm_directly() -> String:
	var direct: RegEx = RegEx.create_from_string(r"GameState\s*\.\s*(%s)\b" % "|".join(CommandsScript.ACTIONS + RAW))
	var comment: RegEx = RegEx.create_from_string(r"(?m)(^|\s)#.*$")
	var problems: PackedStringArray = []
	var asked: Dictionary = {}
	var texts: Dictionary[String, String] = {}
	var heirs: Dictionary[String, String] = {}  # by the class they extend
	var named: RegEx = RegEx.create_from_string(r"(?m)^class_name\s+(\w+)")
	var parent: RegEx = RegEx.create_from_string(r"(?m)^extends\s+(\w+)")
	for dir: String in ["res://scripts", "res://scripts/camera", "res://scripts/dome", "res://scripts/metrology",
			"res://scripts/quest", "res://scripts/rover", "res://scripts/ui", "res://scripts/world"]:
		for file: String in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var text: String = comment.sub(FileAccess.get_file_as_string(dir + "/" + file), "", true)
			for found: RegExMatch in direct.search_all(text):
				problems.append("%s: %s" % [file, found.get_string()])
			texts[dir + "/" + file] = text
			var base: RegExMatch = parent.search(text)
			if base != null:
				heirs[base.get_string(1)] = heirs.get(base.get_string(1), "") + "\n" + text
	for text: String in texts.values():
		var own: RegExMatch = named.search(text)
		for action: StringName in _asked_in(text, heirs.get(own.get_string(1), "") if own != null else ""):
			asked[action] = true
	for action: StringName in CommandsScript.ACTIONS:
		if action in [&"pour_fuel", &"stow_fuel_can", &"take_fuel_can"]:
			continue # Sent through GameState.fuel_can_plan; checked below.
		elif action in THROUGH_THE_CARD or CaveJobs.is_action(action):
			continue # Checked below too.
		elif not asked.has(action) and not action in NO_SCREEN_YET:
			problems.append("No screen asks for %s" % action)
	for action: StringName in asked:
		if not action in CommandsScript.ACTIONS:
			problems.append("%s is not an action" % action)
	for action: StringName in NO_SCREEN_YET:
		if asked.has(action):
			problems.append("NO_SCREEN_YET lists %s but a screen asks for it" % action)
		if not action in CommandsScript.ACTIONS:
			problems.append("NO_SCREEN_YET lists %s but it is not an action" % action)
	var card: String = FileAccess.get_file_as_string("res://scripts/ui/side_card_ui.gd")
	if not "await FarmCommands.request(action, [quest, arg])" in card:
		problems.append("The side card must send its action through FarmCommands.request")
	for action: StringName in THROUGH_THE_CARD:
		if not "&\"%s\"" % action in card or not action in CommandsScript.ACTIONS:
			problems.append("The side card must know the action %s" % action)
	var panel: String = FileAccess.get_file_as_string("res://scripts/ui/gather_panel.gd") # sends every cancel
	for entry: Dictionary in CaveJobs.entries().values():
		var screen: String = FileAccess.get_file_as_string(CAVE_JOB_SCREENS.get(entry.book, ""))
		var site: Dictionary = CaveJobView.site_of(entry, Vector2i.ZERO, Vector3.ZERO, {})
		for kind: String in ["start", "finish", "cancel"]:
			if not "_site.get(\"%s\", &\"" % kind in screen:
				problems.append("The screen for %s must take its %s action from the site" % [entry.book, kind])
			if site[kind] != entry[kind] or not entry[kind] in CommandsScript.ACTIONS:
				problems.append("The site for %s must give the action %s" % [entry.book, entry[kind]])
		if not "FarmCommands.request(action," in screen or not "extends GatherPanel" in screen or not "FarmCommands.request(_cancel," in panel:
			problems.append("The screen for %s must send its actions through FarmCommands.request" % entry.book)
	for scene: String in ["res://scripts/main_farm.gd", "res://scripts/basalt_tunnels.gd"]:
		if not "FarmCommands.request(plan[\"action\"], plan[\"args\"])" in FileAccess.get_file_as_string(scene):
			problems.append("%s must send the fuel-can plan through FarmCommands.request" % scene)
	return "\n".join(problems)


func test_a_guest_far_from_the_rover_acts_on_nothing_there() -> String:
	var commands: Node = _make()
	var state: Node = commands.state
	state.local_player_id = "player_1"
	# Before the rover's place is known, or in the tunnels, nothing is judged.
	var anywhere: Vector3i = Vector3i(30, 0, 30)
	if not commands.is_within_reach(&"dig", [anywhere]):
		_free(commands)
		return "No place is known"
	state.rover_transforms[state.ROVER] = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 1.0))
	state.rover_transforms[state.rover_for("player_2")] = Transform3D(Basis.IDENTITY, Vector3(1.0, 0.0, 1.0))
	var near: Array = [commands.is_within_reach(&"dig", [Vector3i(0, 0, 0)]), commands.is_within_reach(&"till", [Vector3i(1, 0, 1)]),
		commands.is_within_reach(&"fill", [Vector3i(0, 0, 2)])]
	var planting := [anywhere, "", 0, state.seed_cost(state.current_seed())]
	if commands.problem(&"plant_crop", planting) != "":
		_free(commands)
		return "Reach must use a complete planting request."
	var far: Array = [commands.is_within_reach(&"dig", [anywhere]), commands.is_within_reach(&"plant_crop", planting),
		commands.is_within_reach(&"place_stone", [anywhere, 0]), commands.is_within_reach(&"harvest_crop", [anywhere])]
	state.diggers = {"player_1": 0, "player_2": 0}
	var guest_dig: Variant = commands.execute("player_2", &"dig", [anywhere, 0, false])
	var guest_till: Variant = commands.execute("player_2", &"till", [Vector3i(0, 0, 0)])
	var host_dig: Variant = commands.execute("player_1", &"dig", [anywhere, 0])
	var other: bool = commands.is_within_reach(&"get_into_rover", [])
	state.rover_in_tunnels = true
	var away: bool = commands.is_within_reach(&"dig", [anywhere])
	_free(commands)
	if near.has(false):
		return "Near the rover must be in reach: %s" % [near]
	if far.has(true) or str(guest_dig) != CommandsScript.FAR_REFUSAL:
		return "Far must be refused: %s, %s" % [far, guest_dig]
	if str(guest_till) == CommandsScript.FAR_REFUSAL:
		return "Near the rover must be done"
	if str(host_dig) == CommandsScript.FAR_REFUSAL:
		return "The host's own screen judges its own reach"
	return "" if other and away else "Only cells, and only on the farm"


func test_a_guest_drills_only_ore_beside_their_rover() -> String:
	var commands: Node = _make()
	var state: GameStateScript = commands.state
	var rover: String = state.rover_for("player_2")
	var problems: PackedStringArray = []
	state.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	if commands.execute("player_2", &"mine_fissure", [&"FissureA"]) or state.crystal_ore != 0:
		problems.append("Drilled a fissure from across the farm.")
	if commands.execute("player_2", &"hit_boulder", [&"RockA"]) != 0:
		problems.append("Drilled a boulder from across the farm.")
	var fissure: Vector2 = OreFissure.SPOTS[0]
	state.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3(fissure.x, 0.0, fissure.y))
	if not commands.execute("player_2", &"mine_fissure", [&"FissureA"]):
		problems.append("A fissure under the rover should be drilled.")
	var rock: Vector2 = FarmBoulders.position_of(&"RockA", state.world_seed)
	var off: float = FarmBoulders.half_size(&"RockA").x + 1.5
	state.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3(rock.x + off, 0.0, rock.y))
	if commands.execute("player_2", &"hit_boulder", [&"RockA"]) != 1:
		problems.append("A boulder in front of the rover should be drilled.")
	_free(commands)
	return " ".join(problems)


func test_a_joined_guest_always_has_a_rover_pose_for_ore_reach() -> String:
	var commands: Node = _make()
	var state: GameStateScript = commands.state
	var guest: String = state.let_in_guest("a-guest-key", {}, ["player_1"])
	var rover: String = state.rover_for(guest)
	var problems: PackedStringArray = []
	# Joining parks a rover, so the reach check is never without a pose to judge from.
	if guest == "" or not state.rover_transforms.has(rover):
		problems.append("A guest joined with no rover pose.")
	var ore: int = state.crystal_ore
	state.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	if commands.execute(guest, &"mine_fissure", [&"FissureA"]) or state.crystal_ore != ore:
		problems.append("A joined guest drilled from across the farm.")
	_free(commands)
	return " ".join(problems)


func test_guest_ore_reach_allows_for_lag_and_picks_the_right_rover() -> String:
	var commands: Node = _make()
	var state: GameStateScript = commands.state
	var rover: String = state.rover_for("player_2")
	var other: String = state.rover_for("player_3")
	var spot: Vector2 = OreFissure.SPOTS[0]
	var beside := Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.0, spot.y))
	var lagged := Transform3D(Basis.IDENTITY, Vector3(spot.x - 9.0, 0.0, spot.y))
	var far := Transform3D(Basis.IDENTITY, Vector3(spot.x - 50.0, 0.0, spot.y))
	var lent: Variant = CoopWalkers.borrowed.get("player_2")
	var problems: PackedStringArray = []
	var reaches := func() -> bool: return commands.is_within_reach(&"mine_fissure", [&"FissureA"], "player_2")
	state.rover_transforms[rover] = lagged
	if not reaches.call():
		problems.append("A lagging pose 9 m off should still reach.")
	state.rover_transforms[rover] = Transform3D(Basis.IDENTITY, Vector3(spot.x - 11.0, 0.0, spot.y))
	if reaches.call():
		problems.append("11 m is out of reach.")
	# A borrowed tractor is the one they sit in.
	CoopWalkers.borrowed["player_2"] = other
	state.rover_transforms[rover] = far
	state.rover_transforms[other] = beside
	if not reaches.call():
		problems.append("The borrowed tractor is beside the ore.")
	state.rover_transforms[rover] = beside
	state.rover_transforms[other] = far
	if reaches.call():
		problems.append("Their own rover does not count while they drive another.")
	if lent == null:
		CoopWalkers.borrowed.erase("player_2")
	else:
		CoopWalkers.borrowed["player_2"] = lent
	state.rover_zone = MineDepth.ZONE  # a rover is only lent into a zone
	state.rover_lent = true
	state.rover_lent_from = rover
	if reaches.call():
		problems.append("A rover that is away reaches nothing.")
	# An unknown name is the farm's to refuse, as before.
	for action: StringName in [&"mine_fissure", &"hit_boulder"]:
		if not commands.is_within_reach(action, [&"NoSuchOre"], "player_2"):
			problems.append("%s of an unknown name was held to reach." % action)
	_free(commands)
	return " ".join(problems)
