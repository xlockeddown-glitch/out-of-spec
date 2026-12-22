extends SceneTree
## Prints how long a farm command takes through FarmCommands, next to the farm's own
## function called directly, so a slow look-up on the way shows.
## Run on an idle machine:
##   godot --headless --path . --script res://tools/measure_commands.gd
## It plays on the autoloads' new farm and saves nothing. The numbers are for this
## machine and a debug build, not for a player's PC.

const REPEATS: int = 25


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# One frame, so that every autoload has run its _ready, as in a game.
	await process_frame
	var commands: Node = root.get_node("FarmCommands")
	var farm: Node = root.get_node("GameState")
	var player: String = farm.get("local_player_id")
	var rows: Array[Array] = [
		[&"read_probe", []],
		[&"tractor_inventory_opened", []],
		[&"set_lab_coat_color", ["teal"]],
		[&"talk_to_npc", ["bram"]],
		[&"start_minigame", ["bench", ""]],
		[&"sell_harvest_to_lin", []],
		[&"calibrate_at_bench", [farm.get("HYGROMETER_ID")]],
	]
	var started: int = Time.get_ticks_usec()
	commands.call("request", rows[0][0], rows[0][1])
	print("FIRST command after the start: %.2f ms" % _since(started))
	print("%-28s %10s %10s %10s" % ["median of %d, in ms" % REPEATS, "command", "longest", "guest"])
	var all_ms: float = 0.0
	for row: Array in rows:
		var times: Array[float] = []
		for i: int in REPEATS:
			started = Time.get_ticks_usec()
			commands.call("request", row[0], (row[1] as Array).duplicate())
			times.append(_since(started))
			all_ms += times[-1]
		times.sort()
		# What a guest's own screen does before it asks the host.
		var asks: Array[float] = []
		for i: int in REPEATS:
			started = Time.get_ticks_usec()
			commands.call("local_refusal", row[0], row[1])
			asks.append(_since(started))
		asks.sort()
		print("%-28s %10.3f %10.3f %10.3f" % [row[0], times[times.size() / 2], times[-1], asks[asks.size() / 2]])
	print("ALL %d commands: %.1f ms, %.2f ms each" % [rows.size() * REPEATS, all_ms, all_ms / (rows.size() * REPEATS)])
	for direct: StringName in [&"read_probe", &"tractor_inventory_opened"]:
		started = Time.get_ticks_usec()
		for i: int in REPEATS:
			farm.call(direct, player)
		print("DIRECT %s: %.4f ms" % [direct, _since(started) / REPEATS])
	quit()


func _since(started_usec: int) -> float:
	return (Time.get_ticks_usec() - started_usec) / 1000.0
