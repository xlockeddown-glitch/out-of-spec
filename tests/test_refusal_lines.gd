extends RefCounted
## Slice 348: refusal lines that say what is needed. E on foot with the tractor still locked
## points at the errand; L on foot gets the on-foot refusal first; the pump and Bram's
## standards quote the price; a rejected argument is named, not blamed on the panel.

const FarmScene: PackedScene = preload("res://scenes/main_farm.tscn")
const CommandsScript: GDScript = preload("res://scripts/autoload/FarmCommands.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _said(farm: Node, line: String) -> int:
	var hud: FieldPhoneHUD = farm.get(&"_hud")
	return Array(hud._log_lines).count(line)


func _forget_last_log(farm: Node) -> void:
	(farm.get(&"_hud") as FieldPhoneHUD)._last_log_msec = -1000000


## The farm scene with the host on foot beside the rover and the tractor job at `job`.
func _farm_on_foot(job: int) -> Array:
	var saved: Dictionary = {
		"held": SaveGame.snapshot(), "local": GameState.local_player_id, "guest": FarmCommands.guest,
		"job": GameState.tractor_job, "out": CoopWalkers.out.duplicate(true),
		"riding": CoopWalkers.riding.duplicate(true), "part": GameState.walk_collectibles.duplicate(),
	}
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	GameState.tractor_job = job
	GameState.ensure_player_rover("player_1")
	var farm: Node = FarmScene.instantiate()
	_tree().root.add_child(farm)
	_tree().root.gui_release_focus()
	var rover: RoverController = farm.get(&"_rover")
	var at: Vector3 = rover.global_position + Vector3(3.0, 0.0, 0.0)
	CoopWalkers.out["player_1"] = [at.x, at.y, at.z, 0.0, 0.0]
	return [farm, saved]


func _end(made: Array, problem: String) -> String:
	var farm: Node = made[0]
	var saved: Dictionary = made[1]
	_tree().root.remove_child(farm)
	farm.free()
	SaveGame.restore(saved["held"])
	GameState.local_player_id = saved["local"]
	FarmCommands.guest = saved["guest"]
	GameState.tractor_job = saved["job"]
	GameState.walk_collectibles = (saved["part"] as Dictionary).duplicate()
	CoopWalkers.out = (saved["out"] as Dictionary).duplicate(true)
	CoopWalkers.riding = (saved["riding"] as Dictionary).duplicate(true)
	return problem


func _commands() -> Node:
	var commands: Node = CommandsScript.new()
	commands.state = GameStateScript.new()
	commands.state.build_registry()
	return commands


func _free(commands: Node) -> void:
	commands.state.free()
	commands.free()


# --- 1. E on foot with the tractor locked ----------------------------------------

func test_e_on_foot_before_the_part_points_at_the_cal_pad() -> String:
	var made: Array = _farm_on_foot(GameState.TRACTOR_JOB_PICK_UP)
	var farm: Node = made[0]
	var line: String = "On foot. " + GameState.tractor_errand_line("player_1")
	var problem: String = ""
	_tree().root.push_input(_press(KEY_E))
	if _said(farm, line) != 1:
		problem = "E on foot, part not picked up, must say '%s'." % line
	elif not line.contains("drive coupling") or not line.contains("field cal pad"):
		problem = "The line must name the part and the cal pad: '%s'." % line
	elif _said(farm, CoopWalkers.REFUSAL) != 0:
		problem = "The get-in-the-rover line must not be said for a rover that will not start."
	return _end(made, problem)


func test_e_on_foot_with_the_part_in_the_pack_says_to_fit_it() -> String:
	var made: Array = _farm_on_foot(GameState.TRACTOR_JOB_FIT)
	var farm: Node = made[0]
	GameState.walk_collectibles[GameState.TRACTOR_PART_ID] = 1
	var line: String = "On foot. " + GameState.tractor_errand_line("player_1")
	var problem: String = ""
	_tree().root.push_input(_press(KEY_E))
	if _said(farm, line) != 1 or not line.contains("Fit it"):
		problem = "E on foot with the part picked up must say to fit it, got '%s' (said %d)." % [line, _said(farm, line)]
	return _end(made, problem)


func test_e_on_foot_with_a_working_tractor_keeps_the_old_line() -> String:
	var made: Array = _farm_on_foot(GameState.TRACTOR_JOB_DONE)
	var farm: Node = made[0]
	var problem: String = ""
	_tree().root.push_input(_press(KEY_E))
	if _said(farm, CoopWalkers.REFUSAL) != 1:
		problem = "With the tractor fitted, E on foot must still say the get-in-the-rover line."
	return _end(made, problem)


# --- 2. L on foot ------------------------------------------------------------------

func test_l_on_foot_gets_the_on_foot_refusal_first() -> String:
	var made: Array = _farm_on_foot(GameState.TRACTOR_JOB_DONE)
	var farm: Node = made[0]
	var automatic: String = (farm.get_script() as Script).get_script_constant_map()["HEADLIGHTS_AUTOMATIC"]
	var problem: String = ""
	_tree().root.push_input(_press(KEY_L))
	if _said(farm, CoopWalkers.REFUSAL) != 1 or _said(farm, automatic) != 0:
		problem = "L on foot must give the on-foot refusal and not the headlights line."
	return _end(made, problem)


# --- 3. buy_pump and buy_standard on foot ---------------------------------------------

func test_buy_pump_on_foot_quotes_the_price() -> String:
	var commands: Node = _commands()
	var saved: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.out["player_2"] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var said: String = str(commands.execute("player_2", &"buy_pump", []))
	CoopWalkers.out = saved
	_free(commands)
	if AquiferDepth.PUMP_COST_CREDITS != 150:
		return "The pump costs 150 CR, got %d." % AquiferDepth.PUMP_COST_CREDITS
	if said == CoopWalkers.REFUSAL or not said.contains("150 CR") or not said.contains("rover"):
		return "The pump refusal must say the rover is needed and quote 150 CR, got '%s'." % said
	return ""


## The standard's price straight from the data file, not through DriftingSensor or GameState.
func _data_price(id: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sensor_drift_config.json"))
	if not parsed is Dictionary:
		return {}
	return (parsed as Dictionary).get("instruments", {}).get(id, {})


func test_buy_standard_on_foot_quotes_the_price_bram_shows() -> String:
	var made: Array = _farm_on_foot(GameState.TRACTOR_JOB_DONE)
	var farm: Node = made[0]
	GameState.tier1_unlocked = true
	GameState.lab_gates_kept = GameState.all_lab_gate_ids()  # Exercise the priced catalog row.
	var catalog: Array[String] = GameState.bram_catalog()
	if catalog.is_empty():
		return _end(made, "Bram's catalog is empty with tier 1 open.")
	var id: String = catalog[0]
	GameState.owned_standards.erase(id)
	farm.call(&"_refresh_bram")
	var hud: FieldPhoneHUD = farm.get(&"_hud")
	var at: int = Array(hud._standard_ids).find(id)
	var shown: String = (hud._standards_box.get_child(at) as Button).text if at >= 0 else ""
	var data: Dictionary = _data_price(id)
	var credits: int = int(data.get("price_credits", 0))
	var ore: int = int(data.get("price_ore", 0))
	var said: String = str(FarmCommands.execute("player_1", &"buy_standard", [id]))
	var quoted: String = said.get_slice("(", 1).get_slice(")", 0) if said.contains("(") else ""
	var problem: String = ""
	if credits <= 0 or ore <= 0:
		problem = "'%s' has no price in the data file." % id
	elif shown == "" or not shown.contains(" CR + "):
		problem = "Bram's panel must show a price for '%s', got '%s'." % [id, shown]
	elif quoted == "" or not shown.contains(quoted.to_upper()):
		problem = "The refusal must quote the price Bram's panel shows ('%s'), got '%s'." % [shown, said]
	elif not quoted.begins_with("%s CR + %d crystal ore" % [SP811.integer(credits), ore]):
		problem = "The refusal must quote the data file's %d CR + %d ore, got '%s'." % [credits, ore, said]
	elif not said.contains("Bram's bay"):
		problem = "The standard's refusal must say the rover is needed, got '%s'." % said
	return _end(made, problem)


func test_buy_standard_on_foot_for_a_non_standard_quotes_no_price() -> String:
	var commands: Node = _commands()
	var said: String = commands.on_foot_line(&"buy_standard", [commands.state.HYGROMETER_ID], "player_2")
	_free(commands)
	if said.contains(" CR") or not said.contains("Bram's bay"):
		return "Something Bram does not sell must not get a price, got '%s'." % said
	return ""


func test_buy_standard_on_foot_with_a_locked_tractor_names_the_errand() -> String:
	var commands: Node = _commands()
	var gs: Node = commands.state
	gs.tractor_job = gs.TRACTOR_JOB_PICK_UP
	var said: String = commands.on_foot_line(&"buy_standard", [gs.HYGROMETER_ID], gs.HOST_PLAYER_ID)
	var errand: String = gs.tractor_errand_line(gs.HOST_PLAYER_ID)
	_free(commands)
	if errand == "" or not said.contains(errand) or said.contains("Get in the rover first"):
		return "A host whose tractor is locked must hear the errand, got '%s'." % said
	return ""


## A guest's FarmCommands whose requests reach `host` as player_2, the way the link sends them.
func _guest_of(host: Node) -> Node:
	var guest: Node = CommandsScript.new()
	guest.state = host.state
	guest.guest = true
	guest.remote = func(action: StringName, arguments: Array) -> Variant:
		return host.execute("player_2", action, arguments)
	return guest


func test_a_guest_on_foot_hears_the_refusals_through_request() -> String:
	var host: Node = _commands()
	var guest: Node = _guest_of(host)
	var gs: Node = host.state
	gs.tractor_job = gs.TRACTOR_JOB_PICK_UP
	var saved: Dictionary = CoopWalkers.out.duplicate(true)
	CoopWalkers.out["player_1"] = [0.0, 0.0, 0.0, 0.0, 0.0]
	CoopWalkers.out["player_2"] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var pump: String = str(await guest.request(&"buy_pump", []))
	var id: String = gs.bram_catalog()[0] if not gs.bram_catalog().is_empty() else ""
	var standard: String = str(await guest.request(&"buy_standard", [id]))
	var treads_guest: String = str(await guest.request(&"buy_wide_treads", []))
	var treads_host: String = str(host.execute("player_1", &"buy_wide_treads", []))
	var errand: String = gs.tractor_errand_line("player_1")
	var price: String = gs.standard_price_text(id, "player_2")
	CoopWalkers.out = saved
	guest.free()
	_free(host)
	var bad: PackedStringArray = []
	if not pump.contains("150 CR") or not pump.ends_with("Get in the rover first."):
		bad.append("guest pump: '%s'" % pump)
	if id == "" or price == "" or not standard.contains(price) or not standard.ends_with("Walk to Bram's bay."):
		bad.append("guest standard (%s): '%s'" % [price, standard])
	if treads_guest != CoopWalkers.REFUSAL:
		bad.append("guest, host's tractor locked, must get the plain on-foot line: '%s'" % treads_guest)
	if errand == "" or treads_host != "On foot. " + errand:
		bad.append("host, tractor locked, must hear the errand: '%s'" % treads_host)
	return "" if bad.is_empty() else "; ".join(bad)


# --- 4. Rejected arguments are named ------------------------------------------------------

func test_a_bad_trade_or_house_argument_is_named_not_blamed_on_the_panel() -> String:
	var commands: Node = _commands()
	var bad: PackedStringArray = []
	var cases: Array = [
		[&"trade_buy", [5, 3], "line id"],
		[&"trade_sell", ["ore", "three"], "units"],
		[&"upgrade_house", ["two"], "tier"],
	]
	for item: Array in cases:
		var said: String = str(commands.execute("player_2", item[0], item[1]))
		if said.contains("panel") or said.contains("Try it again") or not said.contains(item[2]) or not said.contains("rejected"):
			bad.append("%s -> '%s'" % [item[0], said])
	_free(commands)
	return "" if bad.is_empty() else "A rejected argument must be named: " + "; ".join(bad)
