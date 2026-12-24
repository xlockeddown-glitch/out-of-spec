extends RefCounted
## Slice 559: everyone plays in the one look. The "Classic look" switch of slice 387 is gone, and a
## settings file that still holds its choice changes nothing.

const SETTINGS: String = "user://test_look_setting.cfg"


# Cleanup stays in the caller, so an error inside a check cannot leak its settings file.
func _with_settings(check: Callable) -> String:
	var previous: String = GameSettings.path
	GameSettings.path = SETTINGS
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.reset()
	CuteLook._forced = -1
	var result: Variant = check.call()
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.path = previous
	GameSettings.reset()
	return result if result is String else "The check did not finish"


## A settings file as the switch left it, with another choice beside it.
func _pick_the_old_classic() -> void:
	var file := ConfigFile.new()
	file.set_value("look", "cute", false)
	file.save(SETTINGS)
	GameSettings.reset()


func test_everyone_gets_the_one_look() -> String:
	return _with_settings(func() -> String:
		var rock := "res://assets/voxels/boulder_a_mossy.glb"
		if not CuteLook.enabled() or CuteLook.model_path(rock) == rock:
			return "A new player does not get the look"
		_pick_the_old_classic()
		if not CuteLook.enabled() or CuteLook.model_path(rock) == rock:
			return "A choice kept from the old switch still changes the look"
		# The other choices in that file still count, and saving one does no harm.
		GameSettings.set_reduced_effects(true)
		GameSettings.reset()
		if not GameSettings.reduced_effects() or not CuteLook.enabled():
			return "An old settings file lost a new choice"
		GameSettings.set_reduced_effects(false)
		return "")


func test_the_command_line_can_still_draw_the_plain_one() -> String:
	return _with_settings(func() -> String:
		for row: Array in [[["cute_look=1"], 1], [["cute_look"], 1], [["cute_look=0"], 0], [[], -1], [["--only=x"], -1]]:
			if CuteLook._look_in(PackedStringArray(row[0])) != row[1]:
				return "Wrong look for %s" % [row[0]]
		for forced: int in [-1, 0, 1]:
			CuteLook._forced = forced
			if CuteLook.enabled() != (forced != 0):
				return "Wrong look for cute_look at %d" % forced
		return "")


func test_the_menus_have_no_look_switch() -> String:
	return _with_settings(func() -> String:
		var pause := PauseUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(pause)
		var problem: String = ""
		if pause.find_child("ReducedEffectsButton", true, false) == null:
			problem = "The pause menu lost its reduced effects switch"
		for button: Node in pause.find_children("*", "Button", true, false):
			if (button as Button).text.to_lower().contains("look"):
				problem = "The pause menu still offers a look: %s" % (button as Button).text
		pause.free()
		return problem)
