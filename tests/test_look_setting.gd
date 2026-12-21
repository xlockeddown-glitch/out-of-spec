extends RefCounted
## Slice 387: the cute look is on by default, and "Classic look" in the pause menu turns it off
## from the next start.


# Cleanup stays in the caller, so an error inside a check cannot leak its settings file.
func _with_settings(check: Callable) -> String:
	var previous: String = GameSettings.path
	GameSettings.path = "user://test_look_setting.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	CuteLook._forced = -1
	CuteLook._held = -1
	var result: Variant = check.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	return result if result is String else "The check did not finish"


## What the next start does: every cached choice is gone and the file is read again.
func _start_again() -> void:
	CuteLook._held = -1
	GameSettings.reset()


func test_a_new_player_gets_the_cute_look() -> String:
	return _with_settings(func() -> String:
		if not CuteLook.enabled():
			return "The cute look is not the default"
		var rock := "res://assets/voxels/boulder_a_mossy.glb"
		if CuteLook.model_path(rock) == rock:
			return "The default look loads the classic model"
		return "")


func test_the_choice_waits_for_the_next_start() -> String:
	return _with_settings(func() -> String:
		for cute: bool in [false, true]:
			var before := CuteLook.enabled()
			CuteLook.choose_for_next_start(cute)
			if CuteLook.enabled() != before:
				return "The running game changed look on the switch to cute=%s" % cute
			_start_again()
			if CuteLook.enabled() != cute:
				return "The next start forgot the choice cute=%s" % cute
		# Changing it and back again leaves both this run and the next one alone, in either look.
		for cute: bool in [true, false]:
			GameSettings.set_cute_look(cute)
			_start_again()
			for choice: bool in [not cute, cute]:
				CuteLook.choose_for_next_start(choice)
				if CuteLook.enabled() != cute:
					return "Switching there and back changed the running look (cute=%s)" % cute
			_start_again()
			if CuteLook.enabled() != cute:
				return "Switching there and back changed the next start (cute=%s)" % cute
		return "")


func test_the_command_line_beats_the_setting() -> String:
	return _with_settings(func() -> String:
		for row: Array in [[["cute_look=1"], 1], [["cute_look"], 1], [["cute_look=0"], 0], [[], -1], [["--only=x"], -1]]:
			if CuteLook._look_in(PackedStringArray(row[0])) != row[1]:
				return "Wrong look for %s" % [row[0]]
		for forced: int in [0, 1]:
			CuteLook._forced = forced
			GameSettings.set_cute_look(forced == 0)
			if CuteLook.enabled() != (forced == 1):
				return "The setting beat cute_look=%d" % forced
			# Start from the other saved choice, so a choice that is not saved shows.
			GameSettings.set_cute_look(forced == 1)
			CuteLook.choose_for_next_start(forced == 0)
			GameSettings.reset()
			CuteLook._held = int(forced == 0)
			if CuteLook.enabled() != (forced == 1) or GameSettings.cute_look() != (forced == 0):
				return "A menu choice under cute_look=%d was lost or changed the running look" % forced
			CuteLook._held = -1
		return "")


func test_the_pause_menu_switch() -> String:
	return _with_settings(func() -> String:
		var pause := PauseUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(pause)
		var problem := _check_switch(pause)
		pause.free()
		return problem)


func _check_switch(pause: PauseUI) -> String:
	var button := pause.find_child("ClassicLookButton", true, false) as CheckButton
	if button == null:
		return "The pause menu has no look switch"
	if button.button_pressed:
		return "The switch starts on classic"
	button.button_pressed = true
	if GameSettings.cute_look() or not CuteLook.enabled():
		return "Switching to classic did not wait for the next start"
	button.button_pressed = false
	if not GameSettings.cute_look():
		return "Switching back did not save the cute look"
	# Opening the menu shows the saved choice and saves nothing itself.
	GameSettings.set_cute_look(false)
	var saves: Array[bool] = []
	button.toggled.connect(func(on: bool) -> void: saves.append(on))
	pause.open()
	var shown := button.button_pressed
	pause.close()
	if not shown or not saves.is_empty():
		return "Opening the menu did not just show the saved choice"
	return ""
