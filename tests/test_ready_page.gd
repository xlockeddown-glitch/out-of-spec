extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const ForageUIScript: GDScript = preload("res://scripts/ui/forage_ui.gd")


func _fresh_settings() -> String:
	var held: String = MinigameSettings.path
	MinigameSettings.path = "user://test_ready_page_settings.cfg"
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null
	DirAccess.remove_absolute(MinigameSettings.path)
	return held


func _restore_settings(held: String) -> void:
	DirAccess.remove_absolute(MinigameSettings.path)
	MinigameSettings.path = held
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null


func _key(action: StringName, down: bool) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = down
	return e


## A forage page on its Ready gate with a counter standing in for the host request.
func _page(counter: Array) -> Control:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var ui: Control = ForageUIScript.new()
	tree.root.add_child(ui)
	ui.begin_ready("Test find", "Cue.", func() -> void: counter[0] += 1)
	return ui


func test_ready_waits_for_a_second_press_and_never_for_the_clock() -> String:
	var held: String = _fresh_settings()
	var sent: Array = [0]
	var ui: Control = _page(sent)
	var problem: String = ""
	if not "Ready?" in ui._hint.text:
		problem = "The page does not say Ready."
	# The press that opened the page is still down: it must not count.
	ui._ready_released = false
	ui._input(_key(&"interact", true))
	if sent[0] != 0 or not ui._ready_gate:
		problem = "A held opening press started the game."
	# Two minutes of frames on Ready: still no request, still waiting, no bar.
	for i: int in 120 * 10:
		ui.tick_ready()
	if problem == "" and (sent[0] != 0 or not ui._ready_gate or ui._bar != null):
		problem = "Waiting on Ready started something."
	# Held until nothing is down: letting go arms it (the pad path polls this).
	if problem == "":
		ui._ready_released = false
		ui.tick_ready()
		if not ui._ready_released:
			problem = "Nothing held, but Ready stayed unarmed."
	if problem == "":
		ui._ready_released = false
		ui._input(_key(&"interact", false))
		if not ui._ready_released:
			problem = "Letting go did not arm Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 1 or ui._ready_gate:
			problem = "The second press did not start once (sent %d)." % sent[0]
	ui.queue_free()
	_restore_settings(held)
	return problem


func test_close_on_ready_costs_nothing() -> String:
	var held: String = _fresh_settings()
	var sent: Array = [0]
	var ui: Control = _page(sent)
	ui._ready_released = true
	ui._input(_key(&"ui_cancel", true))
	var problem: String = ""
	if not ui._closed or sent[0] != 0:
		problem = "Close on Ready sent a start (%d) or stayed open." % sent[0]
	ui.queue_free()
	_restore_settings(held)
	return problem


func test_host_clock_starts_at_the_start_command() -> String:
	return _play(_clock_at_start)


func _clock_at_start(farm: GameStateScript, _guest: Node) -> String:
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	_walk(ME, find.at)
	if farm._foraging.has(ME):
		return "A turn existed before any start command."
	var start: Dictionary = farm.forage_start(str(find.id), day, 0, true, ME)
	if not bool(start.get("ok", false)):
		return "forage_start failed: %s" % start
	var age: int = Time.get_ticks_msec() - int(farm._foraging[ME].started)
	if age > 2000:
		return "The host clock began before the start command (%d ms)." % age
	return ""


func test_ready_cue_names_the_button_and_the_odd_find_lists_steps_in_order() -> String:
	var plain: String = ForageUIScript.ready_cue("brush", "[E]", false)
	if not plain.begins_with("[E] or click.") or "Practice" in plain:
		return "Plain cue wrong: %s" % plain
	if not "Practice (untimed)" in ForageUIScript.ready_cue("dig", "[E]", true):
		return "First time cue lacks practice."
	var odd: String = ForageUIScript.ready_cue("lucky", "[E]", false)
	var one: int = odd.find("1. Brush off")
	var two: int = odd.find("2. Dig around")
	var three: int = odd.find("3. Lift gently")
	if one < 0 or two < one or three < two:
		return "Odd find steps missing or out of order: %s" % odd
	return ""


func test_practice_once_per_kind_and_the_setting() -> String:
	var held: String = _fresh_settings()
	var problem: String = ""
	if not MinigameSettings.ask_before_quick():
		problem = "Ask before quick games must default on."
	elif MinigameSettings.practiced("forage_dig"):
		problem = "Dig practised before it was played."
	else:
		MinigameSettings.mark_practiced("forage_dig")
		if not MinigameSettings.practiced("forage_dig") or MinigameSettings.practiced("forage_brush"):
			problem = "Practice is not remembered once per kind."
	if problem == "":
		MinigameSettings.set_ask_before_quick(false)
		MinigameSettings._loaded_from = ""
		MinigameSettings._file = null
		if MinigameSettings.ask_before_quick():
			problem = "Setting off was not kept."
	_restore_settings(held)
	return problem


func test_two_players_one_find_second_is_told_kindly() -> String:
	return _play(_two_players_one_find)


func _two_players_one_find(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	for id: String in [ME, who]:
		_walk(id, find.at)
	var host_took: String = farm.take_forage(str(find.id), day, ME)
	if farm.forage_start(str(find.id), day, 0, true, ME).get("ok", false):
		return "The find stayed after the host took it: %s" % host_took
	var guest_start: Dictionary = _ask(guest, &"forage_start", [str(find.id), day, 0, true])
	if bool(guest_start.get("ok", false)) or str(guest_start.get("reason", "")) == "":
		return "Slower guest should be told kindly that the find is gone: %s" % guest_start
	return ""


func test_a_pad_button_held_when_the_page_opens_does_not_count() -> String:
	var held: String = _fresh_settings()
	var was_active: bool = Pads.active
	Pads.active = true
	Input.action_press(&"interact")
	var sent: Array = [0]
	var ui: Control = _page(sent)
	var problem: String = ""
	ui.tick_ready()
	if ui._ready_released:
		problem = "A button still held armed Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 0:
			problem = "A held pad button started the game."
	Input.action_release(&"interact")
	if problem == "":
		ui.tick_ready()
		if not ui._ready_released:
			problem = "Letting go of the pad button did not arm Ready."
	if problem == "":
		ui._input(_key(&"interact", true))
		if sent[0] != 1:
			problem = "The next press after letting go did not start (sent %d)." % sent[0]
	Pads.active = was_active
	ui.queue_free()
	_restore_settings(held)
	return problem


func test_mining_and_brushing_pages_share_the_same_still_start() -> String:
	var held: String = _fresh_settings()
	var problem: String = ""
	for script: GDScript in [load("res://scripts/ui/mining_ui.gd"), load("res://scripts/ui/shape_ui.gd")]:
		var sent: Array = [0]
		var ui: Control = script.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(ui)
		ui.begin_ready("Title", "Cue.", func() -> void: sent[0] += 1)
		ui._ready_released = true
		for i: int in 600:
			ui.tick_ready()
		if sent[0] != 0 or not "Ready?" in ui._hint.text:
			problem = "%s did not wait on Ready." % script.resource_path
		if problem == "":
			ui._input(_key(&"interact", true))
			if sent[0] != 1:
				problem = "%s second press did not start." % script.resource_path
		ui.queue_free()
		if problem != "":
			break
	_restore_settings(held)
	return problem


func test_bedtime_with_the_ready_page_open_leaves_nothing_started() -> String:
	return _play(_bedtime_on_ready)


func _bedtime_on_ready(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	_walk(ME, find.at)
	# The Ready page sends nothing, so the day turn has nothing of this player's to clear.
	farm._on_day_started(day + 1)
	if farm._foraging.has(ME) or farm._foraging.has(who):
		return "A find was started by an open Ready page."
	var late: Dictionary = farm.forage_start(str(find.id), day - 1, 0, true, ME)
	if bool(late.get("ok", false)):
		return "The second press after the day turned still started yesterday's find."
	if str(late.get("reason", "")) == "":
		return "The stale start gave no reason."
	return ""


func test_the_real_forage_page_opens_still_and_asks_the_host_for_nothing() -> String:
	var held: String = _fresh_settings()
	var day: int = GameClock.get_day_index()
	var id: String = ""
	for d: int in range(day, day + 40):
		for kind: String in Forage.KINDS:
			for i: int in Forage.KINDS[kind].spots:
				if id == "" and kind not in ["list", "print", "dew"] and ForageBar.lucky(GameState.world_seed, d, "%s_%d" % [kind, i], false):
					id = "%s_%d" % [kind, i]
					day = d
	if id == "":
		_restore_settings(held)
		return "No odd find to open."
	var ui: Control = ForageUIScript.new()
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	(Engine.get_main_loop() as SceneTree).root.add_child(ui)
	ui.start({"id": id, "kind": id.get_slice("_", 0), "at": Vector2.ZERO}, day, false)
	await (Engine.get_main_loop() as SceneTree).process_frame
	await (Engine.get_main_loop() as SceneTree).process_frame
	var problem: String = ""
	if not ui._ready_gate or ui._pending or ui._bar != null:
		problem = "The odd find did not wait on Ready (gate %s, pending %s)." % [ui._ready_gate, ui._pending]
	elif not "Ready?" in ui._hint.text or not "1." in ui._hint.text:
		problem = "The odd find's page does not show its steps and Ready: '%s'" % ui._hint.text
	ui.queue_free()
	_restore_settings(held)
	return problem
