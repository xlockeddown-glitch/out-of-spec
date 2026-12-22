extends RefCounted
## Slice 426: the inked comic look. It comes and goes without leaving a trace on the scene, only
## Full hatches, and its setting stays on this computer.

const SHADERS: Array[String] = ["res://assets/shaders/comic_post.gdshader", "res://assets/shaders/comic_sky.gdshader"]
## Everything that saves or sends game state.
const SHARED: Array[String] = ["SaveGame", "FarmSync", "GameState", "CoopSync"]


# Cleanup stays in the caller, so an error inside a check cannot leak its settings file.
func _with_settings(check: Callable) -> String:
	var previous: String = GameSettings.path
	var forced: int = CuteLook._forced
	GameSettings.path = "user://test_comic_look.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings.set_reduced_effects(false)
	var result: Variant = check.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	CuteLook._forced = forced
	return result if result is String else "The check did not finish"


## Runs `check(place, camera)` in a small lit place with the game's camera.
func _in_a_place(check: Callable) -> String:
	return _with_settings(func() -> String:
		var place := Node3D.new()
		var world := WorldEnvironment.new()
		world.name = "World"
		world.environment = Environment.new()
		place.add_child(world)
		var sun := DirectionalLight3D.new()
		sun.name = "Sun"
		place.add_child(sun)
		var camera := IsoCamera.new()
		camera.name = "Camera"
		place.add_child(camera)
		(Engine.get_main_loop() as SceneTree).root.add_child(place)
		var result: Variant = check.call(place, camera)
		place.free()
		return result if result is String else "The check did not finish")


func _quads(camera: Camera3D) -> int:
	return camera.find_children("*", "ComicLook", false, false).size()


## Every stored value of the environment and its sky, to show that nothing was written to them.
func _values(of: Object) -> Dictionary:
	var values: Dictionary = {}
	for property: Dictionary in of.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE:
			values[property.name] = of.get(property.name)
	return values


func test_the_shaders_load() -> String:
	for path: String in SHADERS:
		var shader := load(path) as Shader
		if shader == null:
			return "%s does not load" % path
		if shader.get_shader_uniform_list().is_empty():
			return "%s does not compile" % path
	return ""


func test_leaving_puts_everything_back() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var world := place.get_node(^"World") as WorldEnvironment
		var sun := place.get_node(^"Sun") as DirectionalLight3D
		var cute := camera.get_node_or_null(^"CutePost") as Node3D
		if CuteLook.enabled() and cute == null:
			return "The camera has no cute pass to swap"
		var environment: Environment = world.environment
		var world_before: Dictionary = _values(environment)
		var sun_before: Dictionary = _values(sun)
		var camera_before: Dictionary = _values(camera)
		var children: int = camera.get_child_count()
		ComicLook.enter(camera, place, 0.0)
		if _quads(camera) != 1 or (cute != null and cute.visible):
			return "The comic pass did not take the cute one's place"
		if _values(sun) == sun_before:
			return "The sun did not change while the look was on"
		if camera.environment == null or camera.environment == environment:
			return "The comic environment is not a copy"
		if world.environment != environment or _values(environment) != world_before:
			return "The place's own environment changed"
		ComicLook.leave(camera)
		if _quads(camera) != 0 or camera.get_child_count() != children or (cute != null and not cute.visible):
			return "Leaving did not bring the cute pass back"
		if _values(camera) != camera_before or _values(sun) != sun_before or _values(environment) != world_before:
			return "Leaving left something changed on the camera, the sun or the environment"
		return "")


func test_removing_the_look_puts_a_shared_sun_back() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var world := place.get_node(^"World") as WorldEnvironment
		var sun := place.get_node(^"Sun") as DirectionalLight3D
		var world_before: Dictionary = _values(world.environment)
		var sun_before: Dictionary = _values(sun)
		var camera_before: Dictionary = _values(camera)
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		if _values(sun) == sun_before:
			return "The sun did not change while the look was on"
		camera.remove_child(look)
		look.free()
		if _values(sun) != sun_before or _values(world.environment) != world_before or _values(camera) != camera_before:
			return "Removing the look left the sun, the environment or the camera changed"
		# Never turned on, and gone twice over: nothing to put back and nothing breaks.
		var idle := ComicLook.new()
		camera.add_child(idle)
		camera.remove_child(idle)
		idle.free()
		return "")


func test_entering_twice_makes_one_pass() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var first: ComicLook = ComicLook.enter(camera, place, 0.0)
		var second: ComicLook = ComicLook.enter(camera, place, 0.0)
		if first != second or _quads(camera) != 1:
			return "%d comic passes after entering twice" % _quads(camera)
		ComicLook.leave(camera)
		ComicLook.leave(camera)
		return "" if _quads(camera) == 0 else "A comic pass is left over")


func test_only_full_hatches() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var cute := camera.get_node_or_null(^"CutePost") as Node3D
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		var children: int = camera.get_child_count()
		# Full comes first and again in between, so what it set has to be taken off.
		for picked: int in [2, 1, 2, 0]:
			GameSettings.set_comic_look(picked)
			var ink := look.material_override as ShaderMaterial
			var hatched: bool = ink.get_shader_parameter(&"hatch") != null or ink.get_shader_parameter(&"halftone") != null
			if picked == 0:
				if look.visible or camera.environment != null or (cute != null and not cute.visible):
					return "Off still draws the comic look"
			elif not look.visible or hatched != (picked == 2):
				return "%s: visible %s, hatched %s" % [ComicLook.NAMES[picked], look.visible, hatched]
			if camera.get_child_count() != children or look.get_child_count() != 0:
				return "%s made extra nodes" % ComicLook.NAMES[picked]
		return "")


func test_reduced_effects_hold_it_at_light() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		GameSettings.set_reduced_effects(true)
		if ComicLook.level() != ComicLook.Level.LIGHT or GameSettings.comic_look() != 2:
			return "Reduced effects do not hold Full at Light and keep the pick"
		if (look.material_override as ShaderMaterial).get_shader_parameter(&"hatch") != null:
			return "The look on screen did not follow"
		GameSettings.set_comic_look(0)
		if ComicLook.level() != ComicLook.Level.OFF:
			return "Reduced effects turned Off into something else"
		return "")


func test_leaving_full_in_mid_fade_finishes_the_fade() -> String:
	return _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var look: ComicLook = ComicLook.enter(camera, place, 5.0)
		if look.visible:
			return "The fade in did not start at nothing"
		GameSettings.set_comic_look(1)
		var amount: Variant = (look.material_override as ShaderMaterial).get_shader_parameter(&"amount")
		return "" if look.visible and amount == 1.0 else "Light is stuck part way (visible %s, amount %s)" % [look.visible, amount])


func test_the_world_lands_on_whole_pixels() -> String:
	return _in_a_place(func(_place: Node3D, camera: IsoCamera) -> String:
		var view := Vector2(1920, 1080)
		var pixel_m: float = camera.size / view.y
		var axes: Basis = camera.global_basis.orthonormalized()
		for step: float in [0.0, 0.2, 0.37, 0.81, 1.43]:
			camera.global_position = Vector3(3.1, 7.7, -2.3) + (axes.x + axes.y * 0.6) * step * pixel_m
			var nudge: Vector2 = ComicLook.pixel_nudge(camera, view)
			if maxf(absf(nudge.x), absf(nudge.y)) > pixel_m * 0.51:
				return "The nudge is over half a pixel: %s" % (nudge / pixel_m)
			var at: Vector3 = camera.global_position + axes.x * nudge.x + axes.y * nudge.y
			for axis: Vector3 in [axes.x, axes.y]:
				var pixels: float = at.dot(axis) / pixel_m
				if absf(pixels - roundf(pixels)) > 0.02:
					return "Step %s lands %.3f of a pixel off" % [step, absf(pixels - roundf(pixels))]
		return "")


func test_the_setting_is_kept_here_and_nowhere_else() -> String:
	return _with_settings(func() -> String:
		if GameSettings.comic_look() != 2:
			return "A new player does not start on Full"
		for picked: int in [0, 1, 2]:
			GameSettings.set_comic_look(picked)
			GameSettings.reset()
			if GameSettings.comic_look() != picked:
				return "%s was not kept" % ComicLook.NAMES[picked]
		GameSettings.set_comic_look(9)
		if GameSettings.comic_look() != 2:
			return "A level that does not exist was kept"
		for saved: Array in [[7, 2], [-3, 0]]:
			var file := ConfigFile.new()
			file.set_value("look", "comic", saved[0])
			file.save(GameSettings.path)
			GameSettings.reset()
			if GameSettings.comic_look() != saved[1]:
				return "A saved %d read as %d, not %d" % [saved[0], GameSettings.comic_look(), saved[1]]
		for file: String in SHARED:
			var text: String = FileAccess.get_file_as_string("res://scripts/autoload/%s.gd" % file)
			if text == "":
				return "%s.gd could not be read" % file
			if text.containsn("comic") or text.containsn("brochure"):
				return "%s.gd knows about the comic look" % file
		return "")


func test_the_pause_menu_goes_round_the_levels() -> String:
	return _with_settings(func() -> String:
		var pause := PauseUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(pause)
		var body := VBoxContainer.new()
		pause.add_child(body)
		pause._add_brochure_row(body)
		var button := body.find_child("BrochureStyleButton", true, false) as Button
		var seen: Array[String] = []
		if button != null:
			for i: int in 3:
				seen.append(button.text)
				button.pressed.emit()
			GameSettings.set_reduced_effects(true)
			button.pressed.emit()
			button.pressed.emit()
			button.pressed.emit()
			seen.append(button.text)
		pause.free()
		var wanted: Array[String] = ["Brochure Style: Full", "Brochure Style: Off", "Brochure Style: Light",
			"Brochure Style: Full (Light while effects are reduced)"]
		return "" if seen == wanted else "The button read %s" % [seen])


func test_the_pause_menu_has_no_brochure_row_until_a_place_exists() -> String:
	return _with_settings(func() -> String:
		var pause := PauseUI.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(pause)
		var found: bool = pause.find_child("BrochureStyleButton", true, false) != null
		pause.free()
		return "" if found == ComicLook.PLACES_IN_BUILD else "The brochure button is %s with PLACES_IN_BUILD %s" % ["shown" if found else "hidden", ComicLook.PLACES_IN_BUILD])


func test_the_patch_opens_and_its_keys_work() -> String:
	return _with_settings(func() -> String:
		CuteLook._forced = 1
		var patch := (load("res://scenes/comic_patch.tscn") as PackedScene).instantiate() as ComicPatch
		(Engine.get_main_loop() as SceneTree).root.add_child(patch)
		var problem: String = _press_all(patch)
		patch.free()
		if problem == "" and CuteLook._forced != 1:
			problem = "Closing the patch left its look switched"
		return problem)


func _press_all(patch: ComicPatch) -> String:
	if _quads(patch.camera) != 1:
		return "The patch does not open in the comic look"
	_press(patch, KEY_F1)
	if GameSettings.comic_look() != 0:
		return "F1 does not go on from Full to Off"
	_press(patch, KEY_F2)
	if patch._split == null:
		return "F2 does not split the screen"
	_press(patch, KEY_F3)
	if CuteLook.enabled() or patch.camera.has_node(^"CutePost") or _quads(patch.camera) != 1 or patch._split == null:
		return "F3 does not show the same thing in the classic look"
	_press(patch, KEY_F2)
	_press(patch, KEY_F4)
	return "" if patch._split == null and patch._gpu_shown else "F2 or F4 does not switch"


func _press(patch: ComicPatch, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	patch._unhandled_key_input(event)
