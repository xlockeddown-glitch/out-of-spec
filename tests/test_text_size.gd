extends RefCounted
## Larger text: the setting in the pause menu, and every panel at the largest size. The
## main window is shared by all tests, so _at() always puts its size back.

## Notes where a mouse event lands in the world's view, as the farm's own nodes hear it.
class Ear extends Node:
	var heard: Vector2 = Vector2.INF

	func _input(event: InputEvent) -> void:
		if event is InputEventMouse:
			heard = (event as InputEventMouse).position


const PanelPad: GDScript = preload("res://tests/test_panel_pad.gd")
const LongRecal: GDScript = preload("res://tests/test_long_recal_ui.gd")
const PairingTest := preload("res://tests/test_pairing_ui.gd")
const LiarUiTest := preload("res://tests/test_liar_ui.gd")
const NanaUiTest := preload("res://tests/test_nana_ui.gd")
const EchoUiTest := preload("res://tests/test_echo_ui.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const BenchScene: PackedScene = preload("res://ui/cal_bench_ui.tscn")
const LineTest := preload("res://tests/test_line_ui.gd")
const LARGEST: float = 1.25
const TEMP: String = "user://test_text_size.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 4) -> void:
	for i: int in count:
		await _tree().process_frame


## A burst of fits can reach the cap once. The counter keeps that value until another
## fit is queued, so watch for several frames in a row with no fit work after the shop has laid out.
func _until_brams_shop_settles(hud: FieldPhoneHUD) -> String:
	var first: int = hud._fit_runs
	var previous: int = first
	var quiet: int = 0
	var deadline: SceneTreeTimer = _tree().create_timer(2.0)
	while deadline.time_left > 0.0:
		await _tree().process_frame
		var runs: int = hud._fit_runs
		quiet = quiet + 1 if runs == previous and not hud._fit_queued else 0
		if runs > first and quiet >= 6 \
				and hud._bram_scroll.size.y >= 120.0 and hud._bram_scroll.get_combined_minimum_size().y > 1.0:
			return ""
		previous = runs
	if hud._bram_scroll.size.y < 120.0 or hud._bram_scroll.get_combined_minimum_size().y <= 1.0:
		return "His shop has %d px of its %d." % [hud._bram_scroll.size.y, hud._bram_panel.get_combined_minimum_size().y]
	if previous == first:
		return "The phone did not fit Bram's shop within two seconds."
	return "The phone kept fitting Bram's shop for two seconds."


## Containers sort deferred. A hidden phone can have a minimum size and no laid-out rectangle.
func _wait_for_layout(control: Control) -> bool:
	var deadline: SceneTreeTimer = _tree().create_timer(1.0)
	while deadline.time_left > 0.0:
		await _tree().process_frame
		if control.is_visible_in_tree() and control.size.y > 1.0 and control.size.y + 1.0 >= control.get_combined_minimum_size().y:
			return true
	return false


## Runs `body` with a settings file of its own and the window at `size`.
func _at(size: float, body: Callable) -> String:
	var root: Window = _tree().root
	var path_before: String = GameSettings.path
	var size_before: float = root.content_scale_factor
	GameSettings.path = TEMP
	DirAccess.remove_absolute(TEMP)
	GameSettings.reset()
	GameSettings._config().set_value("phone", "put_away", false)
	root.content_scale_factor = size
	var problem: String = await body.call()
	root.content_scale_factor = size_before
	GameSettings.path = path_before
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	return problem


## Opens things on the player's own farm, in a layer that is freed after.
func _on_a_farm(size: float, body: Callable) -> String:
	return await _at(size, func() -> String: return await PanelPad.new()._on_a_farm(body))


## "" or what stands outside the screen. What a list scrolls to is left out, the list itself is not.
func _outside(node: Node) -> String:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return ""
	if node is Control:
		var control := node as Control
		var view: Rect2 = control.get_viewport_rect().grow(1.0)
		var at: Rect2 = control.get_global_rect()
		if (control is BaseButton or control is Label or control is Range or control is LineEdit or control is ScrollContainer or control is PanelContainer) \
				and at.has_area() and not view.encloses(at):
			return "%s '%s' at %s, the screen is %s" % [control.get_class(), str(control.get("text")).left(30), at, view.size.round()]
		if control is ScrollContainer or control.clip_contents:
			return ""
	for child: Node in node.get_children():
		var problem: String = _outside(child)
		if problem != "":
			return problem
	return ""


func test_a_wrong_or_old_file_counts_as_normal() -> String:
	return await _at(1.0, func() -> String:
		if GameSettings.text_size() != 1.0:
			return "Without a file the size is normal."
		for kept: Variant in ["big", 3.0, 0.0, -1.25, NAN, INF, true, Vector2.ONE, [1.25], 1.2]:
			var file := ConfigFile.new()
			file.set_value("screen", "text_size", kept)
			file.save(TEMP)
			GameSettings.reset()
			GameSettings.apply_text_size()
			if GameSettings.text_size() != 1.0 or _tree().root.content_scale_factor != 1.0:
				return "%s in the file must count as normal, got %s." % [kept, GameSettings.text_size()]
		return "")


func test_it_is_seen_at_once_and_kept_for_the_next_start() -> String:
	return await _at(1.0, func() -> String:
		var root: Window = _tree().root
		for size: float in GameSettings.TEXT_SIZES:
			GameSettings.set_text_size(size)
			if not is_equal_approx(root.content_scale_factor, size):
				return "%s must be seen at once." % size
			# Closed and opened again: a new window, and the file read afresh.
			root.content_scale_factor = 1.0
			GameSettings.reset()
			var title: Control = (load("res://scenes/title_menu.tscn") as PackedScene).instantiate()
			root.add_child(title)
			var seen: float = root.content_scale_factor
			await _frames()
			var problem: String = _outside(title)
			title.free()
			if not is_equal_approx(seen, size):
				return "The title menu must start at %s, got %s." % [size, seen]
			if problem != "":
				return "Title menu at %s: %s" % [size, problem]
		return "")


## With a real pad: down to the row, right to Largest, A. The key keeps the focus while it all grows.
func test_a_pad_picks_it_in_the_pause_menu() -> String:
	var problem: String = await _on_a_farm(1.0, func(holder: Node) -> String:
		var pad: Object = PanelPad.new()
		var panel := PauseUI.new()
		holder.add_child(panel)
		panel.open()
		await _frames()
		if panel._rows.text_size_label.text != "Text size: Normal" or not panel._rows.text_size_keys[0].button_pressed:
			return "It must say Normal at first, got '%s'." % panel._rows.text_size_label.text
		panel._rows.volume.grab_focus()
		pad._pad(JOY_BUTTON_DPAD_DOWN)
		# The music slider sits between the volume and the text size.
		if pad._focus() != panel._rows.music:
			return "Down from the volume must go to the music slider, went to %s." % pad._focus()
		pad._pad(JOY_BUTTON_DPAD_DOWN)
		if not pad._focus() in panel._rows.text_size_keys:
			return "Down from the music must go to the text size, went to %s." % pad._focus()
		var largest: Button = panel._rows.text_size_keys.back()
		for i: int in 3:
			if pad._focus() != largest:
				pad._pad(JOY_BUTTON_DPAD_RIGHT)
		pad._pad(JOY_BUTTON_A)
		await _frames()
		if not is_equal_approx(_tree().root.content_scale_factor, LARGEST) or GameSettings.text_size() != LARGEST:
			return "A on Largest must make it %s." % LARGEST
		if pad._focus() != largest or not largest.button_pressed or panel._rows.text_size_label.text != "Text size: Largest":
			return "The key must keep the focus and the row must say Largest, got '%s'." % panel._rows.text_size_label.text
		var out: String = _outside(panel)
		if out != "":
			return out
		pad._pad(JOY_BUTTON_A)
		if not largest.button_pressed or GameSettings.text_size() != LARGEST:
			return "A second press must change nothing."
		panel.close()
		GameSettings.set_text_size(1.15)
		panel.open()
		return "" if panel._rows.text_size_label.text == "Text size: Larger" else "Opened again it must say what is kept.")
	_tree().paused = false
	return problem


func test_every_panel_fits_at_each_size() -> String:
	var problems: PackedStringArray = []
	for size: float in GameSettings.TEXT_SIZES:
		var said: String = await _on_a_farm(size, func(holder: Node) -> String:
			GameState.lab_xp = 900000
			for id: String in GameState.all_standard_ids():
				GameState.owned_standards[id] = GameClock.get_day_index()
			GameState._run_audit(GameClock.get_day_index())
			var out: PackedStringArray = []
			for kind: GDScript in [TraderUI, FabBenchUI, PlanBoardUI, RobotsUI, HouseUI, CookingUI, LoomUI, ShuttleUI,
					FastTravelUI, CatchCupUI, QuestsUI, SkillsUI, PickerUI, PauseUI, ControlsGuideUI, CoopUI, ToolRollUI,
					XpCertificateUI, NotebookUI, PairingUI, HydroTrayUI, PadKeyboard, LongListUI]:
				var panel: Control = kind.new()
				holder.add_child(panel)
				panel.call(&"open")
				await _frames(3)
				var problem: String = _outside(panel) if panel.visible else "it did not open"
				if problem != "":
					out.append("%s at %s: %s" % [kind.get_global_name(), size, problem])
				_tree().paused = false
				panel.free()
			var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
			holder.add_child(menu)
			menu.open()
			await _frames(3)
			if _outside(menu) != "":
				out.append("ActionsMenuUI at %s: %s" % [size, _outside(menu)])
			menu.free()
			# The audit report is a layer of its own.
			var report := AuditReportUI.new()
			report.index = GameState.audit_log.size() - 1
			holder.add_child(report)
			await _frames(3)
			if report.shown()["sections"].is_empty() or _outside(report) != "":
				out.append("AuditReportUI at %s: %s" % [size, _outside(report)])
			report.free()
			# Ballast's log is a layer of its own, shown at its fullest: twelve readings and a hint.
			var liar := LiarUiTest.new()
			GameState.quest_state[LiarCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
			liar._stand(LiarUiTest.BY_BALLAST)
			liar._at("readings", "now", "times_high", LiarCase.READS_MAX)
			var log := LiarUI.new()
			holder.add_child(log)
			await _frames(3)
			var log_problem: String = _outside(log) if is_instance_valid(log) else "it did not stay open: " + LiarUI.reach_problem()
			if log_problem != "":
				out.append("LiarUI at %s: %s" % [size, log_problem])
			if is_instance_valid(log):
				log.free()
			GameState.quest_state.erase(LiarCase.QUEST_ID)
			GameState.second_state.erase(LiarCase.KEY)
			GameState.second_secret.erase(LiarCase.KEY)
			# The ship's radio is a layer of its own too, shown at its fullest on each road: the row
			# she drove off from, and the two dials with a hint.
			var nana := NanaUiTest.new()
			GameState.quest_state[NanaCase.QUEST_ID] = { "accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1 }
			for face: String in ["park_gone", "aim_short"]:
				nana._to(face)
				var radio := NanaUI.new()
				holder.add_child(radio)
				await _frames(3)
				var radio_problem: String = _outside(radio) if is_instance_valid(radio) else "it did not stay open: " + NanaUI.reach_problem()
				if radio_problem != "" or not nana._problems.is_empty():
					out.append("NanaUI %s at %s: %s %s" % [face, size, radio_problem, nana._problems])
				if is_instance_valid(radio):
					radio.free()
			GameState.quest_state.erase(NanaCase.QUEST_ID)
			GameState.second_state.erase(NanaCase.KEY)
			GameState.second_secret.erase(NanaCase.KEY)
			# The singing cave's stone at its fullest, with every mark made, and a page of tea.
			var cave := EchoUiTest.new()
			for face: String in ["stone_marked", "curtain_missed", "tea"]:
				var echo_problem: String = await cave.shown_in(holder, face, _outside)
				if echo_problem != "":
					out.append("EchoUI %s at %s: %s" % [face, size, echo_problem])
			GameState.quest_state.erase(EchoCase.QUEST_ID)
			GameState.second_state.erase(EchoCase.KEY)
			GameState.second_secret.erase(EchoCase.KEY)
			return "\n".join(out))
		if said != "":
			problems.append(said)
	return "\n".join(problems)


## The pairing panel at its fullest: a choosy mother, both windows, when to calibrate again, and a refusal.
## A line of your own (slice 459): each page of the cards with three generations, a planned pair
## and a named spider. At the larger sizes a page scrolls inside the panel and follows the focus.
func test_the_line_cards_fit_at_each_size() -> String:
	for size: float in [1.0, 1.15, LARGEST]:
		var problem: String = await _on_a_farm(size, func(holder: Node) -> String:
			var held: Array = [GameState.line_state, GameState.line_secret, GameClock.elapsed_days, GameState.player_places.duplicate(true)]
			var cards: LineTest = LineTest.new()
			var said: String = cards.full_line()
			LineUI.open_for(holder)
			var screen: LineUI = holder.get_tree().get_first_node_in_group(LineUI.GROUP) as LineUI
			if screen == null:
				said = "The cards did not open."
			for page: String in LineUI.PAGES if said == "" else []:
				screen.page = page
				screen._refresh()
				screen.say("A reply of three lines that goes on and on and on. ".repeat(5))
				await _frames(3)
				var seen: Control = holder.get_viewport().gui_get_focus_owner()
				if said == "" and (not seen in screen._stops or not screen._scroll.get_global_rect().grow(1.0).intersects(seen.get_global_rect())):
					said = "The focus is out of sight on %s." % page
				if said == "":
					said = _outside(screen.get_child(0))
				if said == "" and screen._panel.get_global_rect().size.y > screen.get_viewport().get_visible_rect().size.y:
					said = "The panel is taller than the screen on %s." % page
			if screen != null:
				screen.free()
			cards.table_back()
			GameState.line_state = held[0]
			GameState.line_secret = held[1]
			GameClock.elapsed_days = held[2]
			GameState.player_places = held[3]
			return said)
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


func test_the_pairing_panel_fits_at_its_fullest() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		var said: String = PairingTest.new()._calibrated()
		if said != "":
			return said
		GameState.catch_species(PairingTest.COBALT)
		var panel := PairingUI.new()
		holder.add_child(panel)
		panel.open()
		PairingTest.new()._pick(panel, PairingTest.COBALT)
		PairingTest.new()._slider(panel, Pairing.HUMIDITY).value = 80.0
		panel._result.text = "A refusal of two lines that goes on and on. ".repeat(3)
		await _frames(3)
		var words: String = PairingTest.new()._all_text(panel)
		var box: Rect2 = panel._panel.get_global_rect()
		print("pairing panel at its fullest: ", box, " on ", panel.get_viewport_rect().size)
		var problem: String = _outside(panel) if words.contains("drifts about") else "The drift line must show: " + words
		panel.free()
		return problem)


## The fullest the bench gets: a web to brush off, the Long Recal's and the Master Audit's keys,
## a verdict of several lines, and Chet's row under them all.
func test_the_calibration_bench_fits_at_its_fullest() -> String:
	return await _at(LARGEST, func() -> String:
		return await LongRecal.new()._at_bench(func(bench: CalBenchUI) -> String:
			bench._result_label.text = "A long verdict that goes on. ".repeat(12)
			bench._chet_button.show()
			bench._chet_button.text = "HAND IT TO CHET"
			await _frames()
			return _outside(bench)))


func test_the_calibration_games_fit() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		for game_name: String in ["set_the_zero", "hold_the_reading", "fixed_points", "pump_to_points", "torque_to_spec", "thread_the_spool", "coffee_pour", "wring_the_blocks"]:
			var game: Control = (load("res://ui/minigames/%s.tscn" % game_name) as PackedScene).instantiate()
			holder.add_child(game)
			game.show()
			await _frames(3)
			var problem: String = _outside(game)
			game.free()
			if problem != "":
				return "%s: %s" % [game_name, problem]
		return "")


func test_the_long_recal_fits_at_every_stage() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _at(size, func() -> String: return await LongRecal.new().test_the_panel_fits_at_every_stage())
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


## Its longest pages don't fit, so the page scrolls: the word shows its top, SEE ALSO its end.
func test_the_handbook_and_the_key_list_fit() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		var guide := ControlsGuideUI.new()
		holder.add_child(guide)
		guide.open()
		var keys: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		await _frames()
		var problem: String = _outside(keys)
		keys.free()
		if problem != "":
			return "Key list: " + problem
		var book: HandbookUI = HandbookUI.open_from(guide)
		var scrolled: int = 0
		for i: int in book._rows.size():
			book._rows[i].grab_focus()
			await _frames(3)
			problem = _outside(book)
			if problem != "":
				return "Handbook, %s: %s" % [book._rows[i].text, problem]
			if book._page_scroll.scroll_vertical != 0:
				return "%s must start at its top." % book._rows[i].text
			if book._page.size.y > book._page_scroll.size.y + 1.0 and not book._see_buttons.is_empty():
				scrolled += 1
				book._see_buttons[0].grab_focus()
				await _frames(2)
				if book._page_scroll.scroll_vertical + book._page_scroll.size.y < book._page.size.y - 1.0:
					return "%s: SEE ALSO must show the end of the page." % book._rows[i].text
		book.free()
		return "" if scrolled > 0 else "Test setup: no page was long enough to scroll.")


## The phone in Bram's bay. At this size it used to lay itself out again and again within one
## frame until the game ran out of memory.
func test_brams_shop_has_room_on_the_phone() -> String:
	var root: Window = _tree().root
	var old_size: Vector2i = root.size
	var old_units: Vector2i = root.content_scale_size
	var problem: String = ""
	for window_size: Vector2i in [Vector2i(844, 390), GameSettings.drawn_size()]:
		root.size = window_size
		root.content_scale_size = GameSettings.units_for(window_size)
		for text_size: float in GameSettings.TEXT_SIZES:
			problem = await _on_a_farm(text_size, _check_brams_shop)
			if problem != "":
				problem = "At %s and text size %s: %s" % [window_size, text_size, problem]
				break
		if problem != "":
			break
	root.size = old_size
	root.content_scale_size = old_units
	return problem


func _check_brams_shop(holder: Node) -> String:
	# The pocket choice is separate on a small window, where the phone starts put away.
	GameSettings._config().set_value("phone", "put_away_small", false)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 9.0)  # after the first days the steering card shows
	var hud: FieldPhoneHUD = HudScene.instantiate()
	holder.add_child(hud)
	hud.show_bram("Bring me 6 crystal ore and I'll bolt wider treads onto your rover. Carrying 2.", 6, 2, false)
	hud.show_fuel_can()
	hud.show_wheel_service("WHEEL NUTS OK: 0 m OF 1500 m", false)
	if not hud._bay_page.visible or not hud._bram_scroll.is_visible_in_tree() or hud._drift_card.is_visible_in_tree():
		return "Opening Bram's bay must show the shop and hide the steering drift."
	var shop: String = await _until_brams_shop_settles(hud)
	if shop != "":
		return shop
	hud.hide_bram()
	if not await _wait_for_layout(hud._drift_card):
		return "Out of his bay the steering drift did not lay out."
	var outside: String = _outside(hud) if not PhoneZoom.is_small() else ""
	return "" if outside == "" else "Out of his bay the phone does not fit: %s" % outside


## On the real farm, where the log ran out of the phone's foot in Bram's bay at normal size too.
func test_the_log_stays_in_the_phone_in_brams_bay() -> String:
	for size: float in GameSettings.TEXT_SIZES:
		var problem: String = await _on_a_farm(size, func(holder: Node) -> String:
			var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
			holder.add_child(farm)
			await _frames(6)
			farm.get(&"_bram_bay").set(&"rover_inside", true)
			farm.call(&"_on_rover_entered_bay")
			await _frames(6)
			var hud: FieldPhoneHUD = farm.get(&"_hud")
			var glass: Rect2 = (hud._bezel.get_node("Screen") as Control).get_global_rect()
			var log_end: float = hud._log_scroll.get_global_rect().end.y
			farm.get(&"_bram_bay").set(&"rover_inside", false)
			return "" if hud._bram_scroll.visible and log_end <= glass.end.y else "The log ends at %s, the glass at %s." % [log_end, glass.end.y])
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


## The stop itself, with a key that can't wrap, which is what set it off.
func test_a_phone_that_never_settles_still_draws() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		var hud: FieldPhoneHUD = HudScene.instantiate()
		holder.add_child(hud)
		await _frames()
		hud._trade_button.autowrap_mode = TextServer.AUTOWRAP_OFF
		hud.show_bram("Treads for ore.", 6, 2, false)
		hud._drift_card.show()
		var runs: int = hud._fit_runs
		await _frames(1)
		return "" if hud._fit_runs - runs <= 2 * FieldPhoneHUD.MAX_FITS_A_FRAME else "%d fits in one frame." % (hud._fit_runs - runs))


## The farm's picture keeps its pixels, a place in the world stays where it was on the screen,
## and back at normal everything is as the scene has it.
func test_the_farm_view_keeps_its_pixels_and_places() -> String:
	return await _at(1.0, func() -> String:
		var root: Window = _tree().root
		var host := Node.new()
		root.add_child(host)
		var view := PhoneWorldView.new()
		view.name = "WorldView"
		view.stretch = true
		view.anchor_right = 1.0
		view.anchor_bottom = 1.0
		var viewport := SubViewport.new()
		viewport.name = "WorldViewport"
		view.add_child(viewport)
		var camera := Camera3D.new()
		camera.position = Vector3(0.0, 0.0, 10.0)
		viewport.add_child(camera)
		var ear := Ear.new()
		viewport.add_child(ear)
		host.add_child(view)
		await _frames()
		var place := Vector3(2.0, 1.0, 0.0)
		var pixels: Vector2i = viewport.size
		var share: Vector2 = camera.unproject_position(place) / view.clear_rect().size
		var problem: String = ""
		for size: float in [1.0, 1.15, LARGEST, 1.0]:
			root.content_scale_factor = size
			await _frames()
			var screen: Vector2 = root.get_visible_rect().size
			if viewport.size != pixels:
				problem = "At %s the picture has %s pixels, not %s." % [size, viewport.size, pixels]
			elif view.clear_rect().size.distance_to(screen) > 1.0 or view.get_global_rect().size.distance_to(screen) > 1.0:
				problem = "At %s the view must fill the screen %s, got %s." % [size, screen, view.clear_rect().size]
			elif (camera.unproject_position(place) / screen).distance_to(share) > 0.002:
				problem = "At %s a place moved on the screen." % size
			else:
				# The way back, as a click goes: from the screen into the world.
				var at: Vector2 = camera.unproject_position(place)
				var hit: Variant = Plane(Vector3.BACK, 0.0).intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))
				# As the view hands a click on, in its own units: the world must hear the screen's.
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.position = at / view.scale
				viewport.push_input(click)
				if hit == null or (hit as Vector3).distance_to(place) > 0.02:
					problem = "At %s a point of the screen leads to %s, not %s." % [size, hit, place]
				elif ear.heard.distance_to(at) > 1.0:
					problem = "At %s the world hears the mouse at %s, not %s." % [size, ear.heard, at]
			if problem != "":
				break
		if problem == "" and (not view.stretch or view.scale != Vector2.ONE or view.anchor_right != 1.0 or viewport.size_2d_override != Vector2i.ZERO):
			problem = "Back at normal the view must be as the scene has it."
		host.free()
		return problem)


func test_the_domes_card_covers_no_more_than_before() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
		holder.add_child(dome)
		await _frames()
		var card := dome.get_node("UI/StatusPanel") as Control
		var covers: Vector2 = card.size * LARGEST
		var words: Vector2 = card.get_combined_minimum_size() * LARGEST
		dome.free()
		return "" if covers.x <= maxf(561.0, words.x) and covers.y <= maxf(307.0, words.y) else "It covers %s of the screen." % covers)


## At the largest size the card lies over two tanks, so a click on it goes on to the tank.
func test_the_domes_card_lets_clicks_through() -> String:
	var dome: Node = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	var card := dome.get_node("UI/StatusPanel") as Control
	var stops: Array[Control] = [card]
	for part: Node in card.find_children("*", "Control", true, false):
		stops.append(part as Control)
	var wrong: String = ""
	for part: Control in stops:
		if part.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			wrong = "%s takes the click" % part.name
	dome.free()
	return wrong


func test_at_normal_the_panels_are_as_drawn() -> String:
	return await _on_a_farm(1.0, func(holder: Node) -> String:
		var bench: CalBenchUI = BenchScene.instantiate()
		holder.add_child(bench)
		if (bench.get_node("Panel/Content") as Control).get_theme_constant(&"separation") != 14 or bench._calibrate_button.custom_minimum_size.y != 64.0:
			return "The bench must keep its gaps and keys."
		var guide := ControlsGuideUI.new()
		holder.add_child(guide)
		var book: HandbookUI = HandbookUI.open_from(guide)
		if book._scroll.custom_minimum_size != Vector2(HandbookUI.LIST_WIDTH, HandbookUI.PAGE_HEIGHT):
			return "The handbook must keep its page."
		book.free()
		var keys: KeyBindingsUI = KeyBindingsUI.open_from(guide)
		return "" if keys._scroll.custom_minimum_size.y == KeyBindingsUI.LIST_HEIGHT else "The key list must keep its height.")


## A page too long for its room, with a pad: the right stick scrolls it, and on SEE ALSO the D-pad
## goes down it before it leaves. The arrow keys show its end at once and go straight on, as before.
func test_a_pad_reads_a_long_handbook_page() -> String:
	return await _on_a_farm(LARGEST, func(holder: Node) -> String:
		var book := HandbookUI.new()
		holder.add_child(book)
		await _frames()
		var problem: String = await _read_with_a_pad(book)
		for action: StringName in [&"phone_scroll_down", &"phone_scroll_up"]:
			Input.action_release(action)
		book.free()
		return problem)


func _press(event: InputEvent) -> void:
	event.set(&"pressed", true)
	_tree().root.push_input(event)
	await _frames(2)
	event = event.duplicate()
	event.set(&"pressed", false)
	_tree().root.push_input(event)
	await _frames(2)


func _pad(index: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = index
	await _press(event)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	await _press(event)


func _read_with_a_pad(book: HandbookUI) -> String:
	var view: Viewport = _tree().root
	var row: Button = null
	var over: float = 0.0
	for one: Button in book._rows:
		one.grab_focus()
		await _frames(3)
		var more: float = book._page.size.y - book._page_scroll.size.y
		if more > over and not book._see_buttons.is_empty():
			row = one
			over = more
	if row == null:
		return "Test setup: no page was long enough to scroll."
	row.grab_focus()
	await _frames(3)
	over = floorf(over)
	Input.action_press(&"phone_scroll_down")
	await _frames(3)
	if book._page_scroll.scroll_vertical <= 0:
		return "The right stick must scroll the page down."
	Input.action_release(&"phone_scroll_down")
	var there: int = book._page_scroll.scroll_vertical
	await _frames(3)
	if book._page_scroll.scroll_vertical != there or view.gui_get_focus_owner() != row:
		return "Let go, the page stands still and the word keeps the focus."
	Input.action_press(&"phone_scroll_up")
	for i: int in 200:
		if book._page_scroll.scroll_vertical == 0:
			break
		await _frames(1)
	Input.action_release(&"phone_scroll_up")
	if book._page_scroll.scroll_vertical != 0:
		return "The right stick must scroll it up again."
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	var link: Button = book._see_buttons[0]
	if view.gui_get_focus_owner() != link or book._page_scroll.scroll_vertical != 0:
		return "Right goes to SEE ALSO with the page still at its top, not at %d." % book._page_scroll.scroll_vertical
	var presses: int = 0
	while view.gui_get_focus_owner() == link and presses < 20:
		if book._page_scroll.scroll_vertical >= over:
			break
		await _pad(JOY_BUTTON_DPAD_DOWN)
		presses += 1
	if view.gui_get_focus_owner() != link or book._page_scroll.scroll_vertical < over:
		return "Down must go to the page's end before it leaves: at %d of %d." % [book._page_scroll.scroll_vertical, over]
	await _pad(JOY_BUTTON_DPAD_DOWN)
	if view.gui_get_focus_owner() != book._close_button:
		return "From the end, down goes on to BACK."
	link.grab_focus()
	book._page_scroll.scroll_vertical = ceili(over)
	await _pad(JOY_BUTTON_DPAD_UP)
	if view.gui_get_focus_owner() != link or book._page_scroll.scroll_vertical >= over:
		return "Up must go back up the page first."
	for i: int in 20:
		if view.gui_get_focus_owner() != link:
			break
		await _pad(JOY_BUTTON_DPAD_UP)
	if view.gui_get_focus_owner() != row or book._page_scroll.scroll_vertical != 0:
		return "From the top, up goes back to the word."
	await _key(KEY_RIGHT)
	if view.gui_get_focus_owner() != link or book._page_scroll.scroll_vertical < over:
		return "The right arrow key must show the end, as before."
	book._page_scroll.scroll_vertical = 0
	await _key(KEY_DOWN)
	return "" if view.gui_get_focus_owner() == book._close_button else "The down arrow key must go straight on, as before."
