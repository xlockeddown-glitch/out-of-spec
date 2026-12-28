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
	var host_start: Dictionary = farm.forage_start(str(find.id), day, 0, true, ME)
	if not bool(host_start.get("ok", false)):
		return "Host forage_start failed: %s" % host_start
	farm._foraging[ME].started -= 60000
	var host_finish: Dictionary = farm.forage_finish(int(host_start.ticket), 900, ME)
	if not bool(host_finish.get("ok", false)):
		return "Host forage_finish failed: %s" % host_finish
	var guest_start: Dictionary = _ask(guest, &"forage_start", [str(find.id), day, 0, true])
	if bool(guest_start.get("ok", false)) or str(guest_start.get("reason", "")) == "":
		return "Slower guest should be told kindly that the find is gone: %s" % guest_start
	return ""
