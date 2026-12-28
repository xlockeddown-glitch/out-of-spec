extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const ForageUIScript: GDScript = preload("res://scripts/ui/forage_ui.gd")


func test_ready_page_gate_practice_and_setting() -> String:
	var held_path: String = MinigameSettings.path
	MinigameSettings.path = "user://test_ready_page_settings.cfg"
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null
	DirAccess.remove_absolute(MinigameSettings.path)

	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return "No scene tree."

	# Find a forage item that triggers a quick game (style != "pick").
	var day: int = GameClock.get_day_index()
	var gs := GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	var level: int = 35
	var find: Dictionary = {}
	var style: String = ""
	for f: Dictionary in Forage.current(gs.world_seed):
		var s: String = ForageBar.choose(gs.world_seed, day, str(f.id), level, false, Forage.early_dew())
		if s not in ["pick", "lucky"]:
			find = f
			style = s
			break
	gs.free()
	if find.is_empty():
		return "No quick forage find found."

	var ui: Control = ForageUIScript.new()
	tree.root.add_child(ui)
	ui._find = find
	ui._day = day
	# Simulate opening while key is still held down (never released yet).
	ui._odd = false
	ui._practice_bar = ForageBar.new(style, MinigameSettings.Mode.RELAXED)
	ui.begin_ready("Test Find", "Test cue.", func() -> void: ui._practice_bar = null)
	ui._ready_released = false

	# 1. Held opening press must NOT advance past Ready.
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	ui._input(press)
	if not ui._ready_gate:
		ui.queue_free()
		MinigameSettings.path = held_path
		return "Held opening press skipped Ready gate."

	# 2. Ticking _process while waiting on Ready must not start a live timer.
	ui._process(120.0)
	if ui._bar != null or not ui._ready_gate:
		ui.queue_free()
		MinigameSettings.path = held_path
		return "Clock started before Ready."

	# 3. Releasing, then pressing Ready advances.
	var release := InputEventAction.new()
	release.action = &"interact"
	release.pressed = false
	ui._input(release)
	if not ui._ready_released:
		ui.queue_free()
		MinigameSettings.path = held_path
		return "Release did not arm Ready."
	ui._input(press)
	if ui._ready_gate or ui._practice_bar != null:
		ui.queue_free()
		MinigameSettings.path = held_path
		return "Ready press did not launch."

	# 4. Close leaves nothing pending and setting off skips Ready after first practice.
	ui.close()
	if not MinigameSettings.ask_before_quick():
		MinigameSettings.path = held_path
		return "ask_before_quick must default to true."
	MinigameSettings.mark_practiced("forage_" + style)
	MinigameSettings.set_ask_before_quick(false)
	if MinigameSettings.ask_before_quick():
		MinigameSettings.path = held_path
		return "set_ask_before_quick(false) did not persist."

	DirAccess.remove_absolute(MinigameSettings.path)
	MinigameSettings.path = held_path
	MinigameSettings._loaded_from = ""
	MinigameSettings._file = null
	return ""


func test_two_players_one_find_slower_player_told_kindly() -> String:
	return _play(_two_players_one_find)


func _two_players_one_find(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var finds: Array[Dictionary] = Forage.current(farm.world_seed)
	if finds.is_empty():
		return "No forage finds."
	var find: Dictionary = finds[0]
	for id: String in [ME, who]:
		_walk(id, find.at)

	# Host presses Ready and finishes first.
	var host_start: Dictionary = farm.forage_start(str(find.id), day, 0, false, ME)
	if not bool(host_start.get("ok", false)):
		return "Host forage_start failed: %s" % host_start
	var host_finish: Dictionary = farm.forage_finish(int(host_start.ticket), 900, ME)
	if not bool(host_finish.get("ok", false)):
		return "Host forage_finish failed: %s" % host_finish

	# Guest waited on Ready, then pressed Ready after host took it.
	var guest_start: Dictionary = _ask(guest, &"forage_start", [str(find.id), day, 0, false])
	if bool(guest_start.get("ok", false)) or str(guest_start.get("reason", "")) == "":
		return "Slower guest should be told kindly that find is gone: %s" % guest_start
	return ""
