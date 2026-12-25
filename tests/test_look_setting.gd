extends RefCounted
## Slice 559: everyone plays in the one look. The "Classic look" switch of slice 387 is gone, and a
## settings file that still holds its choice changes nothing.

## Its checks fill or swap cached models, so the runner drops them after each test.
const FRESH_MODELS_EACH_TEST := true
const SETTINGS: String = "user://test_look_setting.cfg"


# Cleanup stays in the caller, so an error inside a check cannot leak its settings file.
func _with_settings(check: Callable) -> String:
	var previous: String = GameSettings.path
	GameSettings.path = SETTINGS
	DirAccess.remove_absolute(SETTINGS)
	GameSettings.reset()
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
		var drawn := "res://assets/voxels_cute/boulder_a_mossy.glb"
		if CuteLook.model_path(rock) != drawn:
			return "A new player does not get the look"
		_pick_the_old_classic()
		if CuteLook.model_path(rock) != drawn:
			return "A choice kept from the old switch still changes the look"
		# The other choices in that file still count, and saving one does no harm.
		GameSettings.set_reduced_effects(true)
		GameSettings.reset()
		if not GameSettings.reduced_effects() or CuteLook.model_path(rock) != drawn:
			return "An old settings file lost a new choice"
		GameSettings.set_reduced_effects(false)
		return "")


## The runner turns `cute_look=0` away (test_runner_exit_code.gd). The game starts with it, and draws the same.
func test_nothing_kept_from_the_old_switch_changes_what_a_camera_gets() -> String:
	return _with_settings(func() -> String:
		_pick_the_old_classic()
		for reduced: bool in [false, true]:
			GameSettings.set_reduced_effects(reduced)
			var world := Node3D.new()
			var sun := DirectionalLight3D.new()
			var camera := Camera3D.new()
			world.add_child(sun)
			world.add_child(camera)
			CuteLook.install(camera)
			var posts: int = camera.find_children("CutePost", "MeshInstance3D", false, false).size()
			var is_lit: bool = is_equal_approx(sun.shadow_blur, 0.6) and sun.light_color == CuteLook.SUN
			world.free()
			if posts != 1 or not is_lit:
				return "With reduced effects %s a camera has %d cute passes, and its sun is right: %s" % [reduced, posts, is_lit]
		var code: String = (load("res://scripts/world/cute_look.gd") as GDScript).source_code
		return "The look reads the command line or the settings" if code.contains("cmdline") or code.contains("GameSettings") else "")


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
