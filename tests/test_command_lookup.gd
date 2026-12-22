extends RefCounted
## FarmCommands asks the engine for a script's functions once, not at every press.

const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


## A farm that is not GameState's: the same names, other arguments and answers.
class OtherFarm extends Node:
	func till(where: String, how_deep: int, player_id: String) -> bool:
		return where == "" and how_deep == 0 and player_id == ""


## GameState's own farm with one function of its own.
class LentFarm extends "res://scripts/autoload/GameState.gd":
	func tractor_inventory_opened(visitor: String = "") -> String:
		return visitor


func _make(farm: Node) -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = farm
	return commands


func _free(commands: Node) -> void:
	commands.state.free()
	commands.free()


## What the look-up did before: the engine's list, read anew.
func _fresh(script: GDScript, action: StringName) -> Dictionary:
	for method: Dictionary in script.get_script_method_list():
		if method["name"] == action:
			return method
	return {}


func test_every_action_has_the_engines_own_record() -> String:
	var commands: Node = _make(GameStateScript.new())
	var fresh: Dictionary = {}
	for method: Dictionary in GameStateScript.get_script_method_list():
		if not fresh.has(method["name"]):
			fresh[method["name"]] = method
	var bad: PackedStringArray = []
	for action: StringName in CommandsScript.ACTIONS:
		var wanted: Dictionary = _fresh(CommandsScript, action) if action in CommandsScript.DONE_HERE else fresh.get(str(action), {})
		if wanted.is_empty() or commands._method(action) != wanted:
			bad.append(action)
	_free(commands)
	return "" if bad.is_empty() else "Not the engine's record: " + ", ".join(bad)


func test_an_unknown_name_is_still_no_command() -> String:
	var commands: Node = _make(GameStateScript.new())
	var record: Dictionary = commands._method(&"no_such_thing")
	var said: String = commands.problem(&"no_such_thing", [])
	# A function of the farm that is not an action, too.
	var raw: String = commands.problem(&"add_credits", [1000])
	_free(commands)
	if not record.is_empty() or said != "'no_such_thing' is not a farm command." or raw != "'add_credits' is not a farm command.":
		return "Got %s, '%s' and '%s'" % [record, said, raw]
	return ""


func test_two_farms_each_get_their_own() -> String:
	var ours: Node = _make(GameStateScript.new())
	var other: Node = _make(OtherFarm.new())
	var lent: Node = _make(LentFarm.new())
	# In turn, so that one farm's answer is there when the next one asks.
	var got: Array = []
	for i: int in 2:
		got.append([ours.problem(&"till", [Vector3i.ZERO]), other.problem(&"till", ["", 0]), other.problem(&"till", [Vector3i.ZERO]),
			ours._player_index(&"tractor_inventory_opened"), lent._player_index(&"tractor_inventory_opened"),
			lent.problem(&"till", [Vector3i.ZERO]), other._method(&"read_probe")])
	for commands: Node in [ours, other, lent]:
		_free(commands)
	var wanted: Array = ["", "", "'till' takes 2 arguments, not 1.", 0, -1, "", {}]
	return "" if got == [wanted, wanted] else "Got %s" % [got]


func test_what_an_action_takes_is_unchanged() -> String:
	var commands: Node = _make(GameStateScript.new())
	# Done here, not by the farm; the player among the arguments; a score at the end.
	var got: Array = [commands._method(&"use_walk_aid")["name"], commands._player_index(&"use_walk_aid"), commands._own_count(&"use_walk_aid"),
		commands._player_index(&"check_with_block"), commands._own_count(&"check_with_block"),
		commands._own_count(&"calibrate_at_bench"),
		commands.problem(&"calibrate_at_bench", ["air_hygrometer"]), commands.problem(&"calibrate_at_bench", ["air_hygrometer", 80]),
		commands.problem(&"calibrate_at_bench", ["air_hygrometer", 80, "player_2"]),
		commands.problem(&"calibrate_at_bench", ["air_hygrometer", "80"]),
		commands.problem(&"calibrate_at_bench", [7])]
	_free(commands)
	var wanted: Array = ["use_walk_aid", 2, 2, 1, 1, 1, "", "", "", "'calibrate_at_bench' has a bad score.", "'calibrate_at_bench' has a bad instrument_id."]
	return "" if got == wanted else "Got %s" % [got]


func test_a_hundred_commands_ask_the_engine_no_more() -> String:
	var commands: Node = _make(GameStateScript.new())
	commands.state.build_registry()
	commands.request(&"tractor_inventory_opened")
	commands.problem(&"use_walk_aid", ["", ""])
	var built: int = CommandsScript._tables_built
	for i: int in 50:
		commands.request(&"tractor_inventory_opened")
		commands.execute("player_2", &"calibrate_at_bench", [i])
		commands.local_refusal(&"use_walk_aid", ["", ""])
	# Another farm of the same script needs nothing new.
	var again: Node = _make(GameStateScript.new())
	again.problem(&"till", [Vector3i.ZERO])
	var more: int = CommandsScript._tables_built - built
	_free(again)
	_free(commands)
	return "" if more == 0 else "%d more lists were built" % more


func test_the_first_press_finds_them_ready() -> String:
	var kept: Dictionary = CommandsScript._method_tables.duplicate()
	CommandsScript._method_tables.clear()
	var commands: Node = CommandsScript.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(commands)
	var built: int = CommandsScript._tables_built
	commands.problem(&"till", [Vector3i.ZERO])
	commands.problem(&"use_walk_aid", ["", ""])
	var more: int = CommandsScript._tables_built - built
	commands.free()
	CommandsScript._method_tables.merge(kept)
	return "" if more == 0 else "The first press built %d lists" % more


func test_the_shared_records_cannot_be_changed() -> String:
	var commands: Node = _make(GameStateScript.new())
	var open: PackedStringArray = []
	for action: StringName in CommandsScript.ACTIONS:
		var record: Dictionary = commands._method(action)
		if not record.is_read_only() or not (record["args"] as Array).is_read_only():
			open.append(action)
	_free(commands)
	return "" if open.is_empty() else "Can be changed: " + ", ".join(open)
