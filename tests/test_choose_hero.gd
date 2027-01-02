extends RefCounted
## Each player chooses who they are: Mika, Timo or Tuss. What is saved and shared, the page that
## asks (ChooseHeroUI), the switch on the clothes page (PickerUI) and the figures that follow.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Chooser: GDScript = preload("res://tests/helpers/chooser.gd")
const Click: GDScript = preload("res://tests/helpers/click.gd")
const ME: String = "player_1"
const PAL: String = "player_2"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `check` as the host with nobody's look saved, and puts everything back.
func _fresh(check: Callable) -> String:
	var held: Array = [GameState.player_loadouts, GameState.local_player_id, CoopSession.players.duplicate(), GameClock.paused,
		RoverController.input_blocked, PickerUI.offer_next, PickerUI.tell_next, FarmCommands.guest, GameState.action_counts.duplicate(true)]
	GameState.player_loadouts = {}
	GameState.local_player_id = ME
	CoopSession.players.clear()
	RoverController.input_blocked = false
	PickerUI.offer_next = false
	PickerUI.tell_next = false
	FarmCommands.guest = false
	GameClock.paused = false
	var problem: String = await check.call()
	while Chooser.take():
		pass
	GameState.player_loadouts = held[0]
	GameState.local_player_id = held[1]
	CoopSession.players = held[2]
	GameClock.paused = held[3]
	RoverController.input_blocked = held[4]
	PickerUI.offer_next = held[5]
	PickerUI.tell_next = held[6]
	FarmCommands.guest = held[7]
	GameState.action_counts = held[8]
	GameState.loadouts_changed.emit()
	return problem


## The choosing page, opened as a new farm does it.
func _with_page(check: Callable) -> String:
	return await _fresh(func() -> String:
		var picker := PickerUI.new()
		_tree().root.add_child(picker)
		var page: ChooseHeroUI = ChooseHeroUI.open_beside(picker)
		await _frames(3)
		var problem: String = await check.call(page)
		if is_instance_valid(page):
			page.free()
		picker.free()
		return problem)


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		_tree().root.push_input(event)


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		_tree().root.push_input(event)


func test_everyone_is_somebody_before_they_choose() -> String:
	return await _fresh(func() -> String:
		var found: Array[String] = []
		for player: String in [ME, PAL, "player_3", "player_4", "somebody"]:
			found.append(GameState.hero_of(player))
			if GameState.has_chosen_hero(player) or GameState.loadout_of(player).hero != found[-1]:
				return "%s has not chosen, and the look must say who they are." % player
		return "" if found == (["mika", "timo", "tuss", "mika", "mika"] as Array[String]) else "Found %s." % [found])


func test_a_choice_is_kept_with_the_clothes() -> String:
	return await _fresh(func() -> String:
		GameState.set_loadout("Quill", Loadout.encode({ Loadout.HEAD: &"sun_brim_hat" }), PAL)
		if GameState.set_hero("tuss", PAL) != "" or GameState.hero_of(PAL) != "tuss" or not GameState.has_chosen_hero(PAL):
			return "The choice did not count."
		if GameState.hero_of(ME) != "mika":
			return "One player's choice changed another player."
		var look: Dictionary = GameState.loadout_of(PAL)
		if look.name != "Quill" or look.parts[Loadout.HEAD] != &"sun_brim_hat":
			return "Choosing took the clothes off: %s." % [look]
		GameState.set_loadout("Quill", Loadout.encode({ Loadout.HEAD: &"default" }), PAL)
		if GameState.hero_of(PAL) != "tuss":
			return "Dressing changed who they are."
		GameState.set_hero("tuss", ME)
		return "" if GameState.hero_of(ME) == "tuss" and GameState.hero_of(PAL) == "tuss" else "Both may be the same one.")


func test_a_name_the_game_does_not_know_is_refused_and_cleaned() -> String:
	return await _fresh(func() -> String:
		GameState.set_hero("tuss", PAL)
		for bad: String in ["", "nobody", "Tuss", "mika "]:
			if GameState.set_hero(bad, PAL) == "" or GameState.hero_of(PAL) != "tuss":
				return "'%s' was let in." % bad
		GameState.player_loadouts = { ME: { "hero": "dragon", "name": "Ada" }, PAL: { "hero": 7 }, "player_3": "broken" }
		for player: String in [ME, PAL, "player_3"]:
			if GameState.hero_of(player) != Loadout.first_hero(player) or GameState.has_chosen_hero(player):
				return "%s is %s." % [player, GameState.hero_of(player)]
		var loaded: Node = GameStateScript.new()
		loaded.build_registry()
		GameState.player_loadouts.erase("player_3")
		var problem: String = loaded.farm_from_dict(GameState.farm_to_dict())
		var kept: Dictionary = loaded.player_loadouts.duplicate(true)
		loaded.free()
		if problem != "":
			return problem
		if kept[ME].has("hero") or kept[PAL].has("hero"):
			return "A farm that is opened must drop a name it does not know: %s." % [kept]
		return "" if kept[ME].name == "Ada" else "The rest of the look must stay.")


func test_a_farm_keeps_the_choice_and_an_older_one_still_opens() -> String:
	return await _fresh(func() -> String:
		GameState.set_loadout("Ada", Loadout.encode({ Loadout.HEAD: &"sun_brim_hat" }), ME)
		GameState.set_loadout("Quill", Loadout.encode({}), PAL)
		var older: Dictionary = GameState.farm_to_dict().duplicate(true)
		GameState.set_hero("timo", ME)
		GameState.set_hero("tuss", PAL)
		var found: Array[String] = []
		for farm: Dictionary in [GameState.farm_to_dict(), older]:
			var loaded: Node = GameStateScript.new()
			loaded.build_registry()
			# Through text, as a save is.
			var problem: String = loaded.farm_from_dict(str_to_var(var_to_str(farm)))
			found.append_array([problem, loaded.hero_of(ME), loaded.hero_of(PAL), loaded.loadout_of(ME).name])
			loaded.free()
		return "" if found == (["", "timo", "tuss", "Ada", "", "mika", "timo", "Ada"] as Array[String]) else "Found %s." % [found])


func test_a_friend_who_comes_back_is_still_who_they_were() -> String:
	return await _fresh(func() -> String:
		var host: Node = GameStateScript.new()
		host.build_registry()
		var found: Array[String] = []
		found.append(host.set_hero("tuss", PAL))
		for visit: int in 2:
			var guest: Node = GameStateScript.new()
			guest.build_registry()
			guest.local_player_id = PAL
			var farm: PackedByteArray = FarmSync.capture(host)
			FarmCommands.guest = true
			found.append(FarmSync.join(farm, guest))
			FarmCommands.guest = false
			found.append(guest.hero_of(PAL))
			if PickerUI.should_offer_for_guest(guest, true):
				found.append("asked again")
			guest.free()
		host.free()
		return "" if found == (["", "", "tuss", "", "tuss"] as Array[String]) else "Found %s." % [found])


func test_the_command_changes_only_who_asks() -> String:
	return await _fresh(func() -> String:
		if FarmCommands.execute(PAL, &"set_hero", ["tuss"]) != "" or GameState.hero_of(PAL) != "tuss" or GameState.has_chosen_hero(ME):
			return "The friend's press did not change the friend alone."
		return "" if str(FarmCommands.execute(PAL, &"set_hero", ["dragon"])) != "" and GameState.hero_of(PAL) == "tuss" else "The host let in a name it does not know.")


func test_the_page_shows_all_three_and_marks_one() -> String:
	return await _with_page(func(page: ChooseHeroUI) -> String:
		var names: Array[String] = []
		for card: ChooseHeroUI.Card in page._cards:
			names.append(card._words.text)
			if card.walker.body() != card.id or not card.walker.is_visible_in_tree():
				return "No live figure of %s." % card.id
		if names != (["Mika", "Timo", "Tuss"] as Array[String]):
			return "The names are %s." % [names]
		if page.marked() != "mika" or not page._cards[0].has_focus() or not GameClock.paused or not RoverController.input_blocked:
			return "It must start on the one they are, with the farm waiting behind it."
		page._cards[2].grab_focus()
		await _frames(1)
		if page.marked() != "tuss" or not page._cards[2]._star.visible or page._cards[0]._star.visible or page._cards[2].walker._motion._cheer_s <= 0.0:
			return "The marked one must show it and be happy."
		return "" if not GameState.has_chosen_hero() else "Looking at one is not choosing it yet.")


## Presses once with `press`, then waits for the page to go.
func _chosen_by(press: Callable, expected: String, seconds: float = 3.0) -> String:
	return await _with_page(func(page: ChooseHeroUI) -> String:
		await press.call(page)
		if GameState.hero_of(ME) != expected or not GameState.has_chosen_hero(ME):
			return "One press must choose %s, found %s." % [expected, GameState.hero_of(ME)]
		var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
		while is_instance_valid(page) and not page.is_queued_for_deletion() and Time.get_ticks_msec() < until:
			await _frames(1)
		if is_instance_valid(page) and not page.is_queued_for_deletion():
			return "The page stays after the choice."
		return "" if not GameClock.paused and not RoverController.input_blocked else "The farm must go on after the choice.")


func test_one_press_chooses_with_mouse_keys_and_controller() -> String:
	var ways: Dictionary[String, Array] = {
		"mouse": [func(page: ChooseHeroUI) -> void: Click.on(page._cards[1]), "timo"],
		"enter": [func(_page: ChooseHeroUI) -> void: _key(KEY_ENTER), "mika"],
		"arrows": [func(_page: ChooseHeroUI) -> void:
			_key(KEY_RIGHT)
			_key(KEY_RIGHT)
			_key(KEY_ENTER), "tuss"],
		"round the end": [func(_page: ChooseHeroUI) -> void:
			_key(KEY_LEFT)
			_key(KEY_ENTER), "tuss"],
		"controller": [func(_page: ChooseHeroUI) -> void:
			_pad(JOY_BUTTON_DPAD_RIGHT)
			_pad(JOY_BUTTON_A), "timo"],
		"escape": [func(_page: ChooseHeroUI) -> void:
			_key(KEY_RIGHT)
			_key(KEY_ESCAPE), "timo"],
	}
	for way: String in ways:
		var problem: String = await _chosen_by(ways[way][0], ways[way][1])
		if problem != "":
			return "%s: %s" % [way, problem]
	return ""


func test_a_second_press_does_not_wait_and_does_not_change_it() -> String:
	return await _with_page(func(page: ChooseHeroUI) -> String:
		page.choose(1)
		page.choose(2)
		await _frames(2)
		if is_instance_valid(page) and not page.is_queued_for_deletion():
			return "The second press must go to the farm at once."
		return "" if GameState.hero_of(ME) == "timo" else "The second press changed the choice.")


func test_the_page_fits_every_screen() -> String:
	var root: Window = _tree().root
	var was: Array = [root.size, root.content_scale_size, root.content_scale_factor, root.content_scale_mode]
	var problem: String = ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(844, 390)]:
		for factor: float in [1.0, 1.25]:
			root.size = dim
			root.content_scale_size = GameSettings.units_for(dim)
			root.content_scale_factor = factor
			var found: String = await _with_page(func(page: ChooseHeroUI) -> String:
				await _frames(4)
				var screen: Rect2 = page.get_viewport_rect().grow(0.5)
				if not screen.encloses(page._paper.get_global_rect()):
					return "The paper is %s on %s." % [page._paper.get_global_rect(), screen]
				for card: ChooseHeroUI.Card in page._cards:
					if card.get_global_rect().size.x * PhoneZoom.pixels() < 96.0:
						return "A card is too narrow for a finger."
				return "")
			if found != "" and problem == "":
				problem = "%s at %.2f: %s" % [dim, factor, found]
	root.size = was[0]
	root.content_scale_size = was[1]
	root.content_scale_factor = was[2]
	root.content_scale_mode = was[3]
	return problem


func test_the_clothes_page_changes_it_at_once_for_free() -> String:
	return await _fresh(func() -> String:
		var picker := PickerUI.new()
		_tree().root.add_child(picker)
		picker.open()
		await _frames(2)
		var credits: float = GameState.credits
		var row: Node = picker.find_child("Row_hero", true, false)
		var problem: String = ""
		if row == null or row.get_index() != 0 or picker._hero_label.text != "Mika":
			problem = "Who you are comes first on the page."
		for expected: String in ["timo", "tuss", "mika"]:
			(picker.find_child("Next_hero", true, false) as Button).pressed.emit()
			await _frames(1)
			if problem == "" and (GameState.hero_of(ME) != expected or picker._preview.walker_model().body() != expected or picker._hero_label.text != HeroBody.called(expected)):
				problem = "The switch to %s must show at once, found %s." % [expected, picker._preview.walker_model().body()]
		(picker.find_child("Prev_hero", true, false) as Button).pressed.emit()
		await _frames(1)
		if problem == "" and GameState.hero_of(ME) != "tuss":
			problem = "The other arrow goes back."
		if problem == "" and GameState.credits != credits:
			problem = "It is free."
		picker.close()
		picker.free()
		return problem)


func test_figures_follow_their_player() -> String:
	return await _fresh(func() -> String:
		var root: Window = _tree().root
		var mine := WalkerModel.new(ME)
		var friend := WalkerModel.new(PAL)
		var in_a_menu := WalkerModel.new()
		for model: WalkerModel in [mine, friend, in_a_menu]:
			root.add_child(model)
		var found: Array[String] = [mine.body(), friend.body(), in_a_menu.body()]
		GameState.set_hero("tuss", PAL)
		found.append_array([mine.body(), friend.body(), in_a_menu.body()])
		in_a_menu.show_hero_of(PAL)
		found.append(in_a_menu.body())
		GameState.set_hero("timo", ME)
		found.append_array([mine.body(), friend.body()])
		for model: WalkerModel in [mine, friend, in_a_menu]:
			model.free()
		var right: Array[String] = ["mika", "timo", "mika", "mika", "tuss", "mika", "tuss", "timo", "tuss"]
		return "" if found == right else "Found %s." % [found])


func test_an_old_farm_says_once_where_to_choose() -> String:
	var hints: String = HazardHints.path
	HazardHints.path = "user://test_choose_hero_hints.cfg"
	DirAccess.remove_absolute(HazardHints.path)
	var problem: String = await _fresh(func() -> String:
		var heard: Array[String] = []
		for opened: int in 2:
			PickerUI.tell_next = true
			var picker := PickerUI.new()
			picker.line.connect(func(text: String) -> void: heard.append(text))
			_tree().root.add_child(picker)
			for i: int in 3:
				picker._process(0.1)
			picker.free()
		if heard.size() != 1 or not "CHARACTER AND TRACTOR" in heard[0]:
			return "It must say so once, found %s." % [heard]
		DirAccess.remove_absolute(HazardHints.path)
		HazardHints._file = null
		GameState.set_hero("tuss", ME)
		PickerUI.tell_next = true
		var after := PickerUI.new()
		after.line.connect(func(text: String) -> void: heard.append(text))
		_tree().root.add_child(after)
		after._process(0.1)
		after.free()
		return "" if heard.size() == 1 and not PickerUI.tell_next else "Nobody who has chosen needs to hear it.")
	DirAccess.remove_absolute(HazardHints.path)
	HazardHints.path = hints
	return problem
