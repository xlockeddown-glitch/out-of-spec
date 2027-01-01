extends RefCounted
## Slice 355: every phone button can be reached by the keyboard and by the pad.
## One test for each button: its input action is in the InputMap with a key, the
## actions menu (the pad's route) offers it in each scene that shows the button,
## and sending the action does what pressing the button does. The scenes are the
## real ones, with the commands caught on their way to a host.

const FARM: String = "res://scenes/main_farm.tscn"
const TUNNELS: String = "res://scenes/basalt_tunnels.tscn"

var _asked: Array = []
## What the host answers: null for no answer, "" for done, words for a refusal.
var _reply: Variant = null


func _host(action: StringName, arguments: Array) -> Variant:
	_asked.append([action, arguments.duplicate(true)])
	return _reply


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _has_key(action: StringName) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			return true
	return false


## The scene's actions menu, as the scene made it.
func _menu(scene: Node) -> ActionsMenuUI:
	for found: Node in scene.find_children("*", "", true, false):
		if found is ActionsMenuUI:
			return found
	return null


func _offered(scene: Node, action: StringName) -> bool:
	var menu: ActionsMenuUI = _menu(scene)
	if menu == null:
		return false
	for row: Dictionary in menu.rows():
		if row["action"] == action:
			return true
	return false


## What one press did: the commands asked of the host, the phone's new log lines, Bram's line.
func _effect(scene: Node, act: Callable) -> Array:
	_asked.clear()
	scene._hud._log_lines.clear()
	if "_armed_standard" in scene:
		scene._armed_standard = ""
		scene._bram_line = ""
	act.call()
	return [_asked.duplicate(true), Array(scene._hud._log_lines), scene.get("_bram_line")]


## Runs `body` on the scene with every command caught, then puts the game back.
func _in_scene(path: String, body: Callable) -> String:
	var held: Dictionary = {
		"guest": FarmCommands.guest, "remote": FarmCommands.remote, "tier1": GameState.tier1_unlocked,
		"board": GameState.job_board.duplicate(true), "blocked": RoverController.input_blocked,
	}
	var farm: Dictionary = SaveGame.snapshot().duplicate(true)
	preload("res://tests/test_within_reach.gd").grow()
	var scene: Node = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(scene)
	FarmCommands.guest = true
	FarmCommands.remote = _host
	var out: Variant = body.call(scene)
	FarmCommands.guest = held["guest"]
	FarmCommands.remote = held["remote"]
	GameState.tier1_unlocked = held["tier1"]
	GameState.job_board = held["board"]
	scene.get_parent().remove_child(scene)
	scene.free()
	SaveGame.restore(farm)
	RoverController.input_blocked = held["blocked"]
	return out if out is String else "The test stopped early."


## "" if the action does in `scene` what `button` (the signal's emit) does, and both do something.
func _same(scene: Node, action: StringName, button: Callable, what: String) -> String:
	var by_button: Array = _effect(scene, button)
	var by_action: Array = _effect(scene, func() -> void: scene._unhandled_input(_press(action)))
	if by_button[0].is_empty() and by_button[1].is_empty() and str(by_button[2]) in ["", "<null>"]:
		return "%s: the button did nothing the test can see." % what
	if by_action != by_button:
		return "%s: %s did %s, the button did %s." % [what, action, by_action, by_button]
	return ""


func _check(action: StringName, paths: Array[String], emit: Callable, what: String, set_up: Callable = Callable()) -> String:
	if not _has_key(action):
		return "%s: %s is not in the InputMap with a key." % [what, action]
	for path: String in paths:
		var problem: String = _in_scene(path, func(scene: Node) -> String:
			if set_up.is_valid():
				set_up.call(scene)
			if not _offered(scene, action):
				return "%s: the actions menu in %s does not offer %s." % [what, path.get_file(), action]
			return _same(scene, action, func() -> void: emit.call(scene), "%s in %s" % [what, path.get_file()]))
		if problem != "":
			return problem
	return ""


func test_install_silk_spool_has_a_key_and_a_menu_row() -> String:
	var problem: String = _check(&"install_spool", [FARM, TUNNELS],
		func(scene: Node) -> void: scene._hud.slot_spool_pressed.emit(), "INSTALL SILK SPOOL")
	if problem != "":
		return problem
	var hud: FieldPhoneHUD = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var want: String = "INSTALL SILK SPOOL  [%s]" % Controls.short_prompt(&"install_spool")
	if hud._slot_spool_button.text != want:
		problem = "The spool button must name its key: '%s', not '%s'." % [want, hud._slot_spool_button.text]
	hud.free()
	return problem


func test_wrap_encoder_has_a_key_and_a_menu_row() -> String:
	# Only the farm shows this button: the tunnels never open the wrap.
	var problem: String = _check(&"wrap_encoder", [FARM],
		func(scene: Node) -> void: scene._hud.wrap_encoder_pressed.emit(), "WRAP ENCODER")
	if problem != "":
		return problem
	var hud: FieldPhoneHUD = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var want: String = "WRAP ENCODER  [%s]" % Controls.short_prompt(&"wrap_encoder")
	if hud._wrap_encoder_button.text != want:
		problem = "The wrap button must name its key: '%s', not '%s'." % [want, hud._wrap_encoder_button.text]
	hud.free()
	return problem


func test_loom_has_a_key_and_a_menu_row() -> String:
	var problem: String = _check(&"open_loom", [FARM, TUNNELS],
		func(scene: Node) -> void: scene._hud.loom_pressed.emit(), "LOOM")
	if problem != "":
		return problem
	var hud: FieldPhoneHUD = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.set_loom("")
	var want: String = "LOOM  [%s]" % Controls.short_prompt(&"open_loom")
	if hud._loom_button.text != want:
		problem = "The Loom button must name its key: '%s', not '%s'." % [want, hud._loom_button.text]
	hud.free()
	return problem


## The rover standing in Bram's bay, in the pose the game keeps and in the bay's own box.
func _park_in_bay(scene: Node) -> void:
	var who: String = GameState.local_player_id
	var at: Vector3 = RoverAutopilot.stop_position("bram_bay")
	GameState.rover_transforms[GameState.rover_for(who)] = Transform3D(Basis.IDENTITY, at)
	scene._rover.global_position = at
	scene._bram_bay.rover_inside = true


## Had its route before this slice (Y, a handler and a menu row): held here so it stays.
func test_wheel_service_has_a_key_and_a_menu_row() -> String:
	return _check(&"wheel_service", [FARM],
		func(scene: Node) -> void: scene._hud.wheel_service_pressed.emit(), "WHEELS",
		func(scene: Node) -> void: _park_in_bay(scene))


## Had its route before this slice (1 to 9, a handler and menu rows): held here so it stays.
func test_buy_standard_has_a_key_and_a_menu_row() -> String:
	var catalog: Array[String] = GameState.bram_catalog()
	if catalog.is_empty():
		return "Bram's catalog is empty."
	for i: int in mini(catalog.size(), ActionsMenuUI.BUY_ACTIONS.size()):
		var id: String = catalog[i]
		var problem: String = _check(ActionsMenuUI.BUY_ACTIONS[i], [FARM],
			func(scene: Node) -> void: scene._hud.buy_standard_pressed.emit(id), "BUY %s" % id,
			func(scene: Node) -> void:
				GameState.tier1_unlocked = true
				_park_in_bay(scene))
		if problem != "":
			return problem
	return ""


func test_actions_keeps_the_offer_on_the_button_when_the_board_moves() -> String:
	return _moved_offer(false)


func test_actions_keeps_the_offer_when_the_phone_is_put_away() -> String:
	return _moved_offer(true)


func _moved_offer(put_away: bool) -> String:
	return _in_scene(FARM, func(scene: Node) -> String:
		var templates: Array[Dictionary] = GameState._job_templates()
		GameState.job_board.clear()
		GameState.job_board.append(templates[0])
		GameState.job_board.append(templates[1])
		var settings: ConfigFile = GameSettings._config()
		var previous: Variant = settings.get_value("phone", "put_away") if settings.has_section_key("phone", "put_away") else null
		settings.set_value("phone", "put_away", put_away)
		scene._hud._switch(false)
		settings.set_value("phone", "put_away", previous)
		scene._hud.set_driving(true)
		scene._refresh_jobs_hud()
		scene._hud.set_page(FieldPhoneHUD.Page.TASKS, false)
		var menu: ActionsMenuUI = _menu(scene)
		menu.open()
		for button: Button in menu.buttons():
			if button.get_meta(&"action") == ActionsMenuUI.JOB_ACTIONS[0]:
				GameState.job_board.remove_at(0)
				# Make the replacement available: a locked job would skip reveal anyway.
				var offers: Array[Dictionary] = [{ "id": templates[1].id, "text": GameState.job_offer_text(templates[1]), "disabled": false }]
				scene._hud.show_jobs(PackedStringArray(), offers, "")
				_asked.clear()
				_reply = "That offer has changed. Check the job board again."
				button.pressed.emit()
				_reply = null
				if _asked != [[&"accept_job", [0, templates[0].id]]]:
					return "The menu must send the offer it named: %s" % [_asked]
				if scene._hud.put_away != put_away or not "JOB NOT ACCEPTED: That offer has changed. Check the job board again." in scene._hud._log_lines:
					return "Show the host's refusal without revealing a different job."
				return ""
		return "No first job in Actions.")


## One action for each offer the board can hold, so each ACCEPT button has its own.
func test_accept_job_has_a_key_and_a_menu_row_for_each_offer() -> String:
	var constants: Dictionary = (ActionsMenuUI as GDScript).get_script_constant_map()
	if not constants.has("JOB_ACTIONS"):
		return "The actions menu has no accept-job actions."
	var actions: Array = constants["JOB_ACTIONS"]
	var most: int = int(GameState._jobs_number("board_size", 3.0)) + GameState.BOARD_SLOT_GATES.size()
	if actions.size() != most:
		return "The board can hold %d offers but there are %d accept-job actions." % [most, actions.size()]
	var templates: Array[Dictionary] = GameState._job_templates()
	if templates.is_empty():
		return "No job templates to offer."
	for i: int in most:
		var index: int = i
		var problem: String = _check(actions[i], [FARM, TUNNELS],
			func(scene: Node) -> void: scene._hud.accept_job_pressed.emit(index), "ACCEPT JOB %d" % (i + 1),
			func(scene: Node) -> void:
				GameState.job_board.clear()
				for n: int in most:
					GameState.job_board.append(templates[n % templates.size()].duplicate(true))
				# At the wheel with the job rows on screen: the key does what the row's button does.
				scene._hud.set_driving(true)
				scene._refresh_jobs_hud()
				scene._hud.set_page(FieldPhoneHUD.Page.TASKS, false))
		if problem != "":
			return problem
		if _asked.is_empty() or _asked[-1] != [&"accept_job", [i, templates[i % templates.size()].id]]:
			return "%s must ask to accept offer %d, asked %s." % [actions[i], i, _asked]
	# On the keyboard each ACCEPT button names its key.
	var hud: FieldPhoneHUD = (load("res://ui/field_phone_hud.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var was_pad: bool = Controls.shown_pad()
	var offers: Array[Dictionary] = [{ "text": "one", "disabled": false }, { "text": "two", "disabled": false }]
	hud.show_jobs(PackedStringArray(), offers, "")
	var problem: String = ""
	var buttons: Array[Node] = hud._jobs_box.find_children("*", "Button", false, false)
	if was_pad:
		problem = ""  # a pad shows no tag: the actions menu lists the offers
	elif buttons.size() != 2 or not (buttons[1] as Button).text.ends_with("[%s]" % Controls.key_label(actions[1])):
		problem = "An ACCEPT button must end with its key."
	hud.free()
	return problem
