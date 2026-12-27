extends RefCounted
## Playtest UI fixes: job order, lights row, robots panel placement, pause panel.

const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")


func _hud() -> FieldPhoneHUD:
	var hud: FieldPhoneHUD = HudScene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func test_offers_you_can_accept_come_first_with_their_own_index() -> String:
	var hud: FieldPhoneHUD = _hud()
	var got: Array[int] = []
	hud.accept_job_pressed.connect(func(i: int) -> void: got.append(i))
	var offers: Array[Dictionary] = [
		{ "text": "A", "disabled": true }, { "text": "B", "disabled": false }, { "text": "C", "disabled": true }]
	hud.show_jobs(PackedStringArray(), offers, "")
	var buttons: Array[Button] = []
	for child: Node in hud._jobs_box.get_children():
		buttons.append(child as Button)
	var problem: String = ""
	# Each button names the key of the board's own offer, not of its row.
	var want: Array[String] = []
	for pair: Array in [["B", 1], ["A", 0], ["C", 2]]:
		var tag: String = "" if Controls.shown_pad() else "  [%s]" % Controls.key_label(ActionsMenuUI.JOB_ACTIONS[int(pair[1])])
		want.append("ACCEPT %s%s" % [pair[0], tag])
	if buttons.size() != 3 or buttons[0].text != want[0] or buttons[1].text != want[1] or buttons[2].text != want[2]:
		problem = "Acceptable offers must come first, then the rest in order."
	else:
		buttons[0].pressed.emit()
		if got != [1]:
			problem = "A sorted button must still accept the board's own offer: %s" % [got]
	hud.free()
	return problem


func test_the_lights_row_says_which_is_set() -> String:
	var hud: FieldPhoneHUD = _hud()
	var problem: String = ""
	var label: Label = hud._lights_label
	if label.visible:
		problem = "The lights row must be hidden outside the tunnels."
	hud.set_lights(false)
	if not label.visible or label.text != "LIGHTS: LOW":
		problem = "Low lights must say LOW."
	hud.set_lights(true)
	if label.text != "LIGHTS: ON":
		problem = "Lights on must say ON."
	hud.free()
	return problem


## The phone starts in the pocket. Takes it out or puts it back; returns whether it was away.
func _phone_away(away: bool) -> bool:
	var was: bool = GameSettings.put_away()
	if was != away:
		GameSettings.toggle_phone()
	return was


func test_the_robots_panel_stays_clear_of_the_phone() -> String:
	var was_away: bool = _phone_away(false)
	var robots := RobotsUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(robots)
	var center: CenterContainer = robots.get_child(0)
	var ok: bool = is_equal_approx(center.anchor_right, FieldPhoneHUD.left_anchor(robots.get_viewport_rect().size))
	robots.free()
	_phone_away(was_away)
	return "" if ok else "The robots panel must end where the phone begins."


func test_the_phone_size_follows_its_one_scale() -> String:
	var hud: FieldPhoneHUD = _hud()
	var title: Label = hud.get_node("Bezel/Screen/Content/Title")
	var problem: String = ""
	if title.get_theme_font_size("font_size") != roundi(26.0 * FieldPhoneHUD.PHONE_SCALE):
		problem = "The title font must be its original size times PHONE_SCALE."
	elif not is_equal_approx(hud.anchor_left, FieldPhoneHUD.LEFT_ANCHOR):
		problem = "The phone must start at LEFT_ANCHOR."
	hud.free()
	for zone: String in ["main_farm", "basalt_tunnels", "colony_mine", "flooded_aquifer",
			"ice_caves", "olympus_caves", "polar_caps", "valles_marineris"]:
		var path: String = "res://scenes/%s.tscn" % zone
		var world: Control = (load(path) as PackedScene).instantiate().get_node("WorldView")
		if not world is PhoneWorldView or world.anchor_right != 1.0 or world.anchor_bottom != 1.0:
			problem = "The world in %s must use a full-window PhoneWorldView." % path
		if world.get_node_or_null("WorldViewport") == null or not world.get_node_or_null("../HUDLayer/FieldPhoneHUD") is FieldPhoneHUD:
			problem = "PhoneWorldView must find the world and the phone in %s." % path
		world.get_parent().free()
	return problem


func test_esc_opens_and_closes_the_pause_panel() -> String:
	var pause := PauseUI.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(pause)
	var problem: String = ""
	if pause.visible:
		problem = "The pause panel starts closed."
	pause.open()
	if not pause.visible:
		problem = "open() must show it."
	pause._resume_button.pressed.emit()
	if pause.visible:
		problem = "RESUME must close it."
	pause.free()
	return problem


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func test_an_open_pause_panel_takes_every_key() -> String:
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	var pause := PauseUI.new()
	root.add_child(pause)
	var problem: String = ""
	pause.open()
	root.get_tree().paused = false
	var seen: bool = false
	# _unhandled_input marks the event handled through the viewport; the call
	# must at least not close the panel on an ordinary key.
	pause._unhandled_input(_key(KEY_H))
	seen = pause.visible
	if not seen:
		problem = "An ordinary key must leave the panel open."
	pause._unhandled_input(_key(KEY_ESCAPE))
	if pause.visible:
		problem = "Esc must close it."
	pause.free()
	root.get_tree().paused = false
	return problem


func test_pause_stops_the_game_only_when_alone() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var pause := PauseUI.new()
	tree.root.add_child(pause)
	var problem: String = ""
	pause.open()
	if not PauseUI.is_alone() or not tree.paused or pause._title.text != "PAUSED":
		problem = "Alone, it must pause and say PAUSED."
	pause.close()
	if tree.paused:
		problem = "RESUME must unpause."
	CoopSession.players = ["player_1", "player_2"]
	pause.open()
	if tree.paused or pause._title.text != "MENU":
		problem = "With a guest it must run on and say MENU."
	pause.close()
	CoopSession.players = []
	pause.free()
	tree.paused = false
	return problem


func test_quit_warns_guests_then_reports_a_failed_save() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var pause := PauseUI.new()
	var quits: Array[int] = []
	pause.quitter = func() -> void: quits.append(1)
	pause.saver = func() -> String: return "Disk full."
	tree.root.add_child(pause)
	var farm_open: bool = SaveGame.farm_open
	SaveGame.farm_open = true
	var problem: String = ""
	CoopSession.players = ["player_1", "player_2"]
	pause.open()
	pause._on_quit()
	if not quits.is_empty() or not pause._note.text.contains("dropped"):
		problem = "The first press must only warn."
	pause._on_quit()
	if not quits.is_empty() or pause._note.text != "SAVE FAILED: Disk full.":
		problem = "A failed save must say so and not quit: %s" % pause._note.text
	CoopSession.players = []
	SaveGame.farm_open = farm_open
	pause.close()
	pause.free()
	tree.paused = false
	return problem


func test_the_menu_blocks_driving_keys_only_while_the_game_runs_on() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var pause := PauseUI.new()
	tree.root.add_child(pause)
	var problem: String = ""
	pause.open()
	if RoverController.input_blocked:
		problem = "Alone the tree is paused; nothing to block."
	pause.close()
	CoopSession.players = ["player_1", "player_2"]
	pause.open()
	if not RoverController.input_blocked:
		problem = "With a guest, the menu must block driving keys."
	pause.close()
	if RoverController.input_blocked:
		problem = "Closing must clear the block."
	CoopSession.players = []
	pause.free()
	tree.paused = false
	return problem


func test_the_menu_follows_players_joining_and_leaving() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var pause := PauseUI.new()
	tree.root.add_child(pause)
	var problem: String = ""
	pause.open()
	CoopSession.players = ["player_1", "player_2"]
	CoopSession.player_joined.emit("player_2")
	if tree.paused or pause._title.text != "MENU" or not RoverController.input_blocked:
		problem = "A guest joining must unpause and block driving keys."
	CoopSession.players = ["player_1"]
	CoopSession.player_left.emit("player_2")
	if not tree.paused or pause._title.text != "PAUSED" or RoverController.input_blocked:
		problem = "The guest leaving must pause again."
	pause.close()
	CoopSession.players = []
	pause.free()
	tree.paused = false
	return problem


func test_a_blocked_rover_takes_no_till_press() -> String:
	var rover: RoverController = RoverController.new()
	var event := InputEventAction.new()
	event.action = &"rover_till"
	event.pressed = true
	RoverController.input_blocked = true
	rover._input(event)
	var blocked: bool = rover._till_presses.is_empty()
	RoverController.input_blocked = false
	rover.free()
	return "" if blocked else "A till press must not count while the menu blocks keys."


func test_the_menu_closes_when_the_link_is_lost_and_rearms_on_a_new_guest() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var pause := PauseUI.new()
	tree.root.add_child(pause)
	var problem: String = ""
	CoopSession.players = ["player_1", "player_2"]
	pause.open()
	pause._on_quit()
	CoopSession.player_left.emit("player_2")
	if pause._armed or pause._note.text != "":
		problem = "The guest warning must reset when the guests change."
	# Only the menu hears it: the real swap to the title would still be running in later tests.
	var was_connected: bool = CoopSession.lost.is_connected(CoopScenes._on_lost)
	if was_connected:
		CoopSession.lost.disconnect(CoopScenes._on_lost)
	CoopSession.lost.emit()
	if was_connected:
		CoopSession.lost.connect(CoopScenes._on_lost)
	if pause.visible or RoverController.input_blocked or tree.paused:
		problem = "A lost link must close the menu and clear the block."
	CoopSession.players = []
	pause.free()
	tree.paused = false
	return problem


func test_zero_steering_and_the_dig_stamp_are_gated() -> String:
	var rover: RoverController = RoverController.new()
	rover.rover_id = &"test_rover"
	Input.action_press(&"rover_zero_steering")
	RoverController.input_blocked = true
	rover._sample_local_input(0.0)
	var blocked_ok: bool = rover._commands.is_empty()
	var scene: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var event := InputEventAction.new()
	event.action = &"rover_dig"
	event.pressed = true
	scene._input(event)
	var stamp_ok: bool = scene._dig_pressed_msec < 0
	RoverController.input_blocked = false
	scene._input(event)
	var stamp_set: bool = scene._dig_pressed_msec >= 0
	Input.action_release(&"rover_zero_steering")
	scene.free()
	rover.free()
	if not blocked_ok:
		return "Zero steering must not queue while the menu blocks keys."
	if not stamp_ok:
		return "A dig press while blocked must not count as ours."
	return "" if stamp_set else "An ordinary dig press must be stamped."


func test_phone_world_framing() -> String:
	var was_away: bool = _phone_away(false)
	var host := Control.new()
	var view := PhoneWorldView.new()
	view.name = "WorldView"
	view.stretch = true
	host.add_child(view)
	var viewport := SubViewport.new()
	viewport.name = "WorldViewport"
	view.add_child(viewport)
	var target := Node3D.new()
	viewport.add_child(target)
	var camera := IsoCamera.new()
	camera.target = target
	camera.current = true
	viewport.add_child(camera)
	var layer := Control.new()
	layer.name = "HUDLayer"
	host.add_child(layer)
	var phone: FieldPhoneHUD = HudScene.instantiate()
	layer.add_child(phone)
	var prompt := VerbPrompt.new()
	host.add_child(prompt)
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	var problem: String = ""
	if phone.mouse_filter != Control.MOUSE_FILTER_STOP or phone.mouse_force_pass_scroll_events:
		problem = "The phone must catch mouse buttons and scrolling across its margin."
	var start: Vector3 = camera.global_position
	for pixels: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(2560, 1440),
			Vector2(3440, 1440), Vector2(1280, 800)]:
		layer.size = pixels
		view.size = pixels
		view._process(0.0)
		var centre := Vector2(phone.position.x, pixels.y) * 0.5
		if camera.unproject_position(target.global_position).distance_to(centre) > 0.5:
			problem = "The target missed the clear centre at %s." % pixels
		prompt.limit = view.clear_rect().size
		if not prompt.point_at(pixels, "Inspect") or prompt.get_rect().end.x > phone.position.x or prompt.limit.y != pixels.y:
			problem = "The prompt must stay beside the phone at %s." % pixels
	camera.size = 32.0
	view._process(0.0)
	if camera.unproject_position(target.global_position).distance_to(view.clear_rect().get_center()) > 0.5:
		problem = "Zoom must preserve the clear centre."
	phone.hide()
	view._process(0.0)
	if camera.h_offset != 0.0 or camera.unproject_position(target.global_position).distance_to(view.size * 0.5) > 0.5:
		problem = "Hiding the phone must restore full-window framing."
	if camera.global_position != start:
		problem = "Framing must leave the camera node in place."
	host.free()
	_phone_away(was_away)
	return problem


func test_phone_world_without_a_phone_and_camera_swaps() -> String:
	var view := PhoneWorldView.new()
	var viewport := SubViewport.new()
	viewport.name = "WorldViewport"
	view.add_child(viewport)
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.size = Vector2(1920, 1080)
	view._process(0.0)
	var problem: String = ""
	if view.clear_rect() != Rect2(0, 0, 1920, 1080):
		problem = "With no phone the whole view is clear."
	var first := IsoCamera.new()
	var second := IsoCamera.new()
	viewport.add_child(first)
	viewport.add_child(second)
	var phone := Control.new()
	view.add_child(phone)
	view._phone = phone
	first.make_current()
	view._process(0.0)
	if problem.is_empty() and first.h_offset != 0.0:
		problem = "A phone that is not laid out yet must not shift the view."
	phone.position.x = 1428.0
	view._process(0.0)
	if problem.is_empty() and first.h_offset <= 0.0:
		problem = "The phone must shift the current camera."
	second.make_current()
	view._process(0.0)
	if problem.is_empty() and (first.h_offset != 0.0 or second.h_offset <= 0.0):
		problem = "A camera swap must move the shift to the new camera."
	view.free()
	return problem


func test_wind_fits_the_wide_view() -> String:
	var view := PhoneWorldView.new()
	var viewport := SubViewport.new()
	viewport.name = "WorldViewport"
	viewport.size = Vector2i(1920, 1080)
	view.add_child(viewport)
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	var camera := IsoCamera.new()
	viewport.add_child(camera)
	var dust := CPUParticles3D.new()
	dust.emission_box_extents = Vector3(16.0, 1.0, 16.0)
	viewport.add_child(dust)
	var wind: Vector3 = Vector3(1.0, 0.0, 0.5).normalized()
	camera.h_offset = 5.0
	FrostWind.fit_wind(camera, dust, wind, 16.0, 70)
	var problem: String = ""
	var fitted: int = dust.amount
	if dust.emission_box_extents.x < camera.size * 0.5 * 1920.0 / 1080.0 or dust.emission_box_extents.y != 1.0:
		problem = "The dust box must reach both sides of the view and keep its height."
	elif not (dust.global_basis * dust.direction).is_equal_approx(wind):
		problem = "Turning the box must not turn the wind."
	elif not dust.global_position.is_equal_approx(camera.global_basis.x * 5.0):
		problem = "The dust box must follow the shifted view centre."
	elif fitted <= 70:
		problem = "A wider box needs more dust to keep its density."
	camera.size = 22.5
	FrostWind.fit_wind(camera, dust, wind, 16.0, 70)
	if problem.is_empty() and dust.amount != fitted:
		problem = "A small view change must not restart the dust."
	camera.size = 200.0
	FrostWind.fit_wind(camera, dust, wind, 16.0, 70)
	if problem.is_empty() and dust.amount != 70 * FrostWind.MAX_FIT_GAIN:
		problem = "The dust count must stay capped."
	view.free()
	return problem
