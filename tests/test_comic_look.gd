extends RefCounted
## Slice 426: the inked comic look. It comes and goes without leaving a trace on the scene, only
## Full hatches, and its setting stays on this computer.

const SHADERS: Array[String] = ["res://assets/shaders/comic_post.gdshader", "res://assets/shaders/comic_sky.gdshader",
	"res://assets/shaders/comic_rim.gdshader", "res://assets/shaders/comic_sprite_rim.gdshader"]
const CUTE_POST := "res://assets/shaders/cute_post.gdshader"
const VIEW_PX := Vector2i(1280, 720)
## Everything that saves or sends game state.
const SHARED: Array[String] = ["SaveGame", "FarmSync", "GameState", "CoopSync"]


# Cleanup stays in the caller, so an error inside a check cannot leak its settings file.
func _with_settings(check: Callable) -> String:
	# The gate still runs every file with the old look too, where a camera has no cute pass. The runner sets this
	# again before the next test.
	CuteLook._forced = 1
	var previous: String = GameSettings.path
	var sharpness: float = (Engine.get_main_loop() as SceneTree).root.scaling_3d_scale
	GameSettings.path = "user://test_comic_look.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	GameSettings.set_reduced_effects(false)
	var result: Variant = await check.call()
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = previous
	GameSettings.reset()
	(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = sharpness
	return result if result is String else "The check did not finish"


## Runs `check(place, camera)` in a small lit place with the game's camera. It has a view of its
## own, named as in the game so that the sharpness setting finds it.
func _in_a_place(check: Callable) -> String:
	return await _with_settings(func() -> String:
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
		var scene := Node.new()
		var frame := Control.new()
		frame.name = "WorldView"
		scene.add_child(frame)
		var view := SubViewport.new()
		view.name = "WorldViewport"
		view.size = VIEW_PX
		view.own_world_3d = true
		frame.add_child(view)
		view.add_child(place)
		(Engine.get_main_loop() as SceneTree).root.add_child(scene)
		camera.make_current()
		var result: Variant = await check.call(place, camera)
		scene.free()
		return result if result is String else "The check did not finish")


## Goes on once the nodes have had their frame, with the camera as the picture is drawn from it.
func _drawn_frame() -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(0.0).timeout


## How far the world is from whole drawn pixels, in shares of one: across, up.
func _off_pixel(camera: Camera3D, sharpness: float) -> Vector2:
	var pixel_m: float = camera.size / (VIEW_PX.y * sharpness)
	var axes: Basis = camera.global_basis.orthonormalized()
	var at := Vector2(camera.global_position.dot(axes.x) + camera.h_offset, camera.global_position.dot(axes.y) + camera.v_offset) / pixel_m
	return (at - at.round()).abs()


## Walks the camera in uneven steps and says when a frame is not drawn on whole pixels.
func _walk_on_pixels(camera: Camera3D, sharpness: float) -> String:
	var pixel_m: float = camera.size / (VIEW_PX.y * sharpness)
	for step: float in [0.21, 0.37, 0.81, 1.43]:
		camera.global_position += (camera.global_basis.x + camera.global_basis.y * 0.6) * step * pixel_m
		await _drawn_frame()
		var off: Vector2 = _off_pixel(camera, sharpness)
		if maxf(off.x, off.y) > 0.03:
			return "At sharpness %s a frame is drawn %s of a pixel off" % [sharpness, off]
	return ""


## Moves the picture a bit more each frame, on top of what it finds.
class Lifter extends Node:
	var camera: Camera3D
	var frames: int = 0

	func _process(_delta: float) -> void:
		camera.v_offset += 0.125
		frames += 1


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
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var world := place.get_node(^"World") as WorldEnvironment
		var sun := place.get_node(^"Sun") as DirectionalLight3D
		var cute := camera.get_node_or_null(^"CutePost") as Node3D
		if cute == null:
			return "The camera has no cute pass to swap"
		var environment: Environment = world.environment
		var world_before: Dictionary = _values(environment)
		var sun_before: Dictionary = _values(sun)
		var camera_before: Dictionary = _values(camera)
		var children: int = camera.get_child_count()
		ComicLook.enter(camera, place, 0.0)
		if _quads(camera) != 1 or cute.visible:
			return "The comic pass did not take the cute one's place"
		var walked: String = await _walk_on_pixels(camera, 1.0)
		if walked != "":
			return walked
		if camera.h_offset == 0.0 or camera.v_offset == 0.0:
			return "The view is not nudged, so there is nothing to put back"
		camera_before["transform"] = camera.transform
		if _values(sun) == sun_before:
			return "The sun did not change while the look was on"
		if camera.environment == null or camera.environment == environment:
			return "The comic environment is not a copy"
		if world.environment != environment or _values(environment) != world_before:
			return "The place's own environment changed"
		ComicLook.leave(camera)
		if _quads(camera) != 0 or camera.get_child_count() != children or not cute.visible:
			return "Leaving did not bring the cute pass back"
		if _values(camera) != camera_before or _values(sun) != sun_before or _values(environment) != world_before:
			return "Leaving left something changed on the camera, the sun or the environment"
		return "")


func test_removing_the_look_puts_a_shared_sun_back() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var world := place.get_node(^"World") as WorldEnvironment
		var sun := place.get_node(^"Sun") as DirectionalLight3D
		var world_before: Dictionary = _values(world.environment)
		var sun_before: Dictionary = _values(sun)
		var camera_before: Dictionary = _values(camera)
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		if _values(sun) == sun_before:
			return "The sun did not change while the look was on"
		camera.position += Vector3(0.0123, 0.0071, 0.0)
		camera_before["transform"] = camera.transform
		await _drawn_frame()
		if camera.h_offset == 0.0:
			return "The view is not nudged, so there is nothing to put back"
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
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var first: ComicLook = ComicLook.enter(camera, place, 0.0)
		var second: ComicLook = ComicLook.enter(camera, place, 0.0)
		if first != second or _quads(camera) != 1:
			return "%d comic passes after entering twice" % _quads(camera)
		ComicLook.leave(camera)
		ComicLook.leave(camera)
		return "" if _quads(camera) == 0 else "A comic pass is left over")


func test_only_full_hatches() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var cute := camera.get_node_or_null(^"CutePost") as Node3D
		if cute == null:
			return "The camera has no cute pass to swap"
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		var children: int = camera.get_child_count()
		# Full comes first and again in between, so what it set has to be taken off.
		for picked: int in [2, 1, 2, 0]:
			GameSettings.set_comic_look(picked)
			var ink := look.material_override as ShaderMaterial
			var hatched: bool = ink.get_shader_parameter(&"hatch") != null or ink.get_shader_parameter(&"halftone") != null
			if picked == 0:
				if look.visible or camera.environment != null or not cute.visible:
					return "Off still draws the comic look"
			elif not look.visible or hatched != (picked == 2):
				return "%s: visible %s, hatched %s" % [ComicLook.NAMES[picked], look.visible, hatched]
			if camera.get_child_count() != children or look.get_child_count() != 0:
				return "%s made extra nodes" % ComicLook.NAMES[picked]
		return "")


func test_reduced_effects_hold_it_at_light() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		GameSettings.set_comic_look(2)
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		if (look.material_override as ShaderMaterial).get_shader_parameter(&"hatch") == null:
			return "Full does not hatch, so there is nothing to hold back"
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
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		GameSettings.set_comic_look(2)
		var look: ComicLook = ComicLook.enter(camera, place, 5.0)
		if look.visible:
			return "The fade in did not start at nothing"
		GameSettings.set_comic_look(1)
		var amount: Variant = (look.material_override as ShaderMaterial).get_shader_parameter(&"amount")
		return "" if look.visible and amount == 1.0 else "Light is stuck part way (visible %s, amount %s)" % [look.visible, amount])


func test_the_world_lands_on_whole_pixels() -> String:
	return await _in_a_place(func(_place: Node3D, camera: IsoCamera) -> String:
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


func test_each_frame_is_drawn_on_whole_pixels() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		ComicLook.enter(camera, place, 0.0)
		return await _walk_on_pixels(camera, 1.0))


func test_a_lower_sharpness_moves_by_its_own_pixels() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		ComicLook.enter(camera, place, 0.0)
		# Changed while the look is on, as from the pause menu.
		for share: float in [0.5, 0.75, 1.0]:
			GameSettings.set_sharpness(share)
			if (camera.get_viewport() as SubViewport).scaling_3d_scale != share:
				return "Test setup: the view does not follow the sharpness setting"
			camera.get_tree().paused = true
			var problem: String = await _walk_on_pixels(camera, share)
			camera.get_tree().paused = false
			if problem != "":
				return problem
		return "")


func test_what_else_moves_the_picture_is_kept() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		ComicLook.enter(camera, place, 0.0)
		camera.position += Vector3(0.0123, 0.0071, 0.0)
		await _drawn_frame()
		# Set once, right over the nudge, as the phone does it.
		camera.h_offset = 3.31
		await _drawn_frame()
		await _drawn_frame()
		var pixel_m: float = camera.size / VIEW_PX.y
		if absf(camera.h_offset - 3.31) > pixel_m * 0.51:
			return "A shift to 3.31 m came out as %s" % camera.h_offset
		var off: Vector2 = _off_pixel(camera, 1.0)
		if maxf(off.x, off.y) > 0.03:
			return "A shifted picture is %s of a pixel off" % off
		# Added to each frame: no nudge may creep into the sum.
		var lifter := Lifter.new()
		lifter.camera = camera
		place.add_child(lifter)
		for i: int in 6:
			await _drawn_frame()
		ComicLook.leave(camera)
		if lifter.frames < 5:
			return "Test setup: the lifter ran %d times" % lifter.frames
		if not is_equal_approx(camera.h_offset, 3.31) or not is_equal_approx(camera.v_offset, 0.125 * lifter.frames):
			return "Leaving left (%s, %s), not (3.31, %s)" % [camera.h_offset, camera.v_offset, 0.125 * lifter.frames]
		return "")


func test_the_setting_is_kept_here_and_nowhere_else() -> String:
	return await _with_settings(func() -> String:
		if GameSettings.comic_look() != 1:
			return "A new player does not start on Light"
		var older := ConfigFile.new()
		older.set_value("screen", "vsync", false)
		older.save(GameSettings.path)
		GameSettings.reset()
		if GameSettings.comic_look() != 1:
			return "A settings file from before the look does not start on Light"
		# Light is written down when it is picked, though it is also what it starts on.
		GameSettings.set_comic_look(1)
		var kept := ConfigFile.new()
		kept.load(GameSettings.path)
		if kept.get_value("look", "comic", -1) != 1:
			return "Picking Light was not written down"
		for picked: int in [0, 1, 2]:
			GameSettings.set_comic_look(picked)
			GameSettings.reset()
			if GameSettings.comic_look() != picked:
				return "%s was not kept" % ComicLook.NAMES[picked]
		GameSettings.set_comic_look(9)
		if GameSettings.comic_look() != 2:
			return "A level that does not exist was kept"
		for saved: Array in [[7, 2], [-3, 0], ["full", 1], [true, 1], [2.0, 1]]:
			var file := ConfigFile.new()
			file.set_value("look", "comic", saved[0])
			file.save(GameSettings.path)
			GameSettings.reset()
			if GameSettings.comic_look() != saved[1]:
				return "A saved %s read as %d, not %d" % [saved[0], GameSettings.comic_look(), saved[1]]
		for file: String in SHARED:
			var text: String = FileAccess.get_file_as_string("res://scripts/autoload/%s.gd" % file)
			if text == "":
				return "%s.gd could not be read" % file
			if text.containsn("comic") or text.containsn("brochure"):
				return "%s.gd knows about the comic look" % file
		return "")


func test_the_settings_row_picks_each_level() -> String:
	return await _with_settings(func() -> String:
		var rows := SettingsRows.new(true)
		(Engine.get_main_loop() as SceneTree).root.add_child(rows)
		rows.refresh()
		var seen: Array[String] = [rows.brochure_label.text]
		for which: int in [2, 0, 1, 2]:
			rows.brochure_keys[which].pressed.emit()
			seen.append(rows.brochure_label.text)
			if GameSettings.comic_look() != which:
				seen.append("%s was not picked" % ComicLook.NAMES[which])
		rows.reduced_effects.button_pressed = true
		seen.append(rows.brochure_label.text)
		rows.free()
		var wanted: Array[String] = ["Brochure Style: Light", "Brochure Style: Full", "Brochure Style: Off",
			"Brochure Style: Light", "Brochure Style: Full", "Brochure Style: Full (Light while effects are reduced)"]
		return "" if seen == wanted else "The row read %s" % [seen])


func test_the_settings_have_no_brochure_row_until_a_place_exists() -> String:
	return await _with_settings(func() -> String:
		var rows := SettingsRows.new()
		var shown: bool = not rows.brochure_keys.is_empty() or rows.brochure_label != null
		rows.free()
		return "" if shown == ComicLook.PLACES_IN_BUILD else "The brochure row is %s with PLACES_IN_BUILD %s" % ["shown" if shown else "hidden", ComicLook.PLACES_IN_BUILD])


func test_a_pad_reaches_the_brochure_row_and_leaves_it() -> String:
	return await _with_settings(func() -> String:
		var box := VBoxContainer.new()
		var rows := SettingsRows.new(true)
		var below := Button.new()
		box.add_child(rows)
		box.add_child(below)
		(Engine.get_main_loop() as SceneTree).root.add_child(box)
		rows.lead_down_to(below)
		var problem: String = ""
		for key: Button in rows.sharpness_keys:
			if key.get_node_or_null(key.focus_neighbor_bottom) != rows.brochure_keys[0]:
				problem = "Down from sharpness does not reach the brochure row"
		for key: Button in rows.brochure_keys:
			if key.get_node_or_null(key.focus_neighbor_top) != rows.sharpness_keys[0] or key.get_node_or_null(key.focus_neighbor_bottom) != below:
				problem = "Up or down from %s goes nowhere good" % key.text
		box.free()
		return problem)


func test_see_through_things_get_a_line_only_while_the_look_is_on() -> String:
	return await _in_a_place(func(place: Node3D, camera: IsoCamera) -> String:
		var water := MeshInstance3D.new()
		water.mesh = BoxMesh.new()
		var own := StandardMaterial3D.new()
		water.material_overlay = own
		var star := Sprite3D.new()
		var dust := CPUParticles3D.new()
		var plain := MeshInstance3D.new()
		plain.mesh = BoxMesh.new()
		for thing: GeometryInstance3D in [water, star, dust, plain]:
			place.add_child(thing)
		for thing: GeometryInstance3D in [water, star, dust]:
			ComicLook.outline(thing)
		var look: ComicLook = ComicLook.enter(camera, place, 0.0)
		look.show_on(4)
		for picked: int in [1, 0, 2, 1]:
			GameSettings.set_comic_look(picked)
			if picked == 0:
				if water.material_overlay != own or star.material_overlay != null:
					return "Off keeps a line"
				continue
			for thing: GeometryInstance3D in [water, star]:
				var rim := thing.material_overlay as ShaderMaterial
				if rim == null or rim.get_shader_parameter(&"seen_on") != 4 or rim.get_shader_parameter(&"amount") != 1.0:
					return "%s: %s has no line, or not on this camera alone" % [ComicLook.NAMES[picked], thing.get_class()]
			if dust.material_overlay != null or plain.material_overlay != null:
				return "Dust, or something nobody marked, got a line"
		# One that is gone by then must not stop the rest being put back.
		star.free()
		ComicLook.leave(camera)
		return "" if water.material_overlay == own else "Leaving did not give the water its own overlay back")


func _open_patch(under: Node) -> ComicPatch:
	var patch := (load("res://scenes/comic_patch.tscn") as PackedScene).instantiate() as ComicPatch
	under.add_child(patch)
	return patch


## The cute passes on one camera, whatever they are called.
func _cute_passes(camera: Camera3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for node: Node in camera.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader.resource_path == CUTE_POST:
			found.append(node as MeshInstance3D)
	return found


## One cute pass on this camera, in its place, on this layer, and showing or not.
func _wrong_cute_pass(camera: Camera3D, layer: int, shown: bool) -> String:
	var passes: Array[MeshInstance3D] = _cute_passes(camera)
	if passes.size() != 1:
		return "%d cute passes on %s" % [passes.size(), camera.name]
	var cute: MeshInstance3D = passes[0]
	if cute != camera.get_node_or_null(^"CutePost") or cute.transform != Transform3D.IDENTITY:
		return "The cute pass is not at its place on the camera"
	if cute.layers != layer or cute.visible != shown:
		return "The cute pass is on layer %d, visible %s" % [cute.layers, cute.visible]
	return ""


func test_the_patch_opens_and_its_keys_work() -> String:
	return await _with_settings(func() -> String:
		var tree := Engine.get_main_loop() as SceneTree
		var patch: ComicPatch = _open_patch(tree.root)
		var problem: String = await _press_all(patch)
		var camera: IsoCamera = patch.camera
		patch.free()
		if problem == "" and is_instance_valid(camera):
			problem = "Closing the patch left its camera"
		return problem)


func _press_all(patch: ComicPatch) -> String:
	if _quads(patch.camera) != 1:
		return "The patch does not open in the comic look"
	var stage: Node3D = patch._stage
	# It opens on Light. The cute pass shows only where the comic one does not.
	var problem: String = _wrong_cute_pass(patch.camera, ComicPatch.MAIN_LAYER, false)
	if problem != "":
		return "Light: " + problem
	for wanted: int in [2, 0]:
		_press(patch, KEY_F1)
		if GameSettings.comic_look() != wanted:
			return "F1 does not go on to %s" % ComicLook.NAMES[wanted]
		problem = _wrong_cute_pass(patch.camera, ComicPatch.MAIN_LAYER, wanted == 0)
		if problem != "" or patch.look.visible != (wanted != 0):
			return "%s: the comic pass visible %s. %s" % [ComicLook.NAMES[wanted], patch.look.visible, problem]
	_press(patch, KEY_F1)
	# The comparison comes and goes with its key, over and over.
	for on: bool in [true, false, true]:
		_press(patch, KEY_F2)
		if (patch._split != null) != on or not patch._keys.text.contains("F2  Compare with and without: %s\n" % ("On" if on else "Off")):
			return "F2 does not turn the split screen %s" % ("on" if on else "off")
		problem = _wrong_cute_pass(patch.camera, ComicPatch.MAIN_LAYER, false)
		if problem == "" and (_quads(patch.camera) != 1 or not patch.look.visible):
			problem = "%d comic passes on the main camera, visible %s" % [_quads(patch.camera), patch.look.visible]
		if on and problem == "":
			problem = _wrong_plain_side(patch)
		if problem != "":
			return "Split %s: %s" % ["on" if on else "off", problem]
		if not on:
			await _drawn_frame()
			if patch.find_children("*", "Camera3D", true, false) != [patch.camera]:
				return "The plain half stays behind when the split closes"
	# The plain side goes where the main camera goes.
	patch.camera.follow_smoothing = 0.0
	var from: Vector3 = patch.camera.global_position
	patch.walker.position += Vector3(3.0, 0.0, 2.0)
	await _drawn_frame()
	await _drawn_frame()
	if patch.camera.global_position.distance_to(from) < 1.0:
		return "Test setup: the camera did not move"
	problem = _wrong_plain_side(patch)
	if problem != "":
		return "After a walk: " + problem
	# F3 swapped the look once. It is nobody's key now.
	var before: String = patch._keys.text
	_press(patch, KEY_F3)
	if patch._stage != stage or patch._split == null or patch._keys.text != before or before.contains("F3"):
		return "F3 still does something"
	_press(patch, KEY_F2)
	_press(patch, KEY_F4)
	if patch._split != null or not patch._gpu_shown:
		return "F2 or F4 does not switch"
	_press(patch, KEY_F4)
	return "F4 does not switch back" if patch._gpu_shown else ""


## The half without the comic look: one cute pass of its own, none of the comic one, and the same view.
func _wrong_plain_side(patch: ComicPatch) -> String:
	var plain: Camera3D = patch._plain_camera
	var problem: String = _wrong_cute_pass(plain, ComicPatch.PLAIN_LAYER, true)
	if problem != "":
		return problem
	if _quads(plain) != 0 or plain.cull_mask & ComicPatch.MAIN_LAYER or not plain.cull_mask & ComicPatch.PLAIN_LAYER or patch.camera.cull_mask & ComicPatch.PLAIN_LAYER:
		return "The two halves see each other's pass"
	if not plain.global_transform.is_equal_approx(patch.camera.global_transform) or plain.size != patch.camera.size:
		return "The plain half looks somewhere else"
	return ""


func _press(patch: ComicPatch, code: Key) -> void:
	patch._unhandled_key_input(_key(code))


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


## A crate and a bare box by name: where it stands, how big it is, and whether its edges are round.
func test_the_patch_rounds_its_boxes_but_not_the_ground() -> String:
	return await _with_settings(func() -> String:
		var patch: ComicPatch = _open_patch((Engine.get_main_loop() as SceneTree).root)
		var problem: String = ""
		for row: Array in [["Crate", Vector3(5.0, 0.6, 0.0), Vector3.ONE * 1.2, true], ["Wall", Vector3(0.5, 1.5, -4.0), Vector3(5.0, 3.0, 0.5), true],
				["CodeBox", Vector3(8.0, 0.75, 5.0), Vector3(2.4, 1.5, 0.8), true], ["SignBoard", Vector3(-0.6, 1.35, 8.2), Vector3(1.9, 0.7, 0.12), true],
				["Ground", Vector3(0.0, -0.5, 0.0), Vector3(40.0, 1.0, 40.0), false], ["Water", Vector3(-9.0, 0.06, 9.0), Vector3(3.0, 0.1, 3.0), false]]:
			var box := patch._stage.get_node_or_null(NodePath(row[0])) as MeshInstance3D
			if box == null or box.position != row[1] or not box.mesh.get_aabb().size.is_equal_approx(row[2]):
				problem = "%s is not in its place or not its size" % row[0]
			elif row[3] and box.mesh != CuteLook.box_mesh(row[2]):
				problem = "%s has not got the game's round edges" % row[0]
			elif not row[3] and not box.mesh is BoxMesh:
				problem = "%s is not a bare box" % row[0]
		patch.free()
		return problem)


## Real key events, in a view with the playtest note box in it, as in the game.
func test_the_patch_keys_rest_while_a_note_is_typed() -> String:
	return await _with_settings(func() -> String:
		var view := SubViewport.new()
		view.size = VIEW_PX
		view.own_world_3d = true
		(Engine.get_main_loop() as SceneTree).root.add_child(view)
		var patch: ComicPatch = _open_patch(view)
		var notes: Node = (load("res://scripts/autoload/PlaytestNotes.gd") as GDScript).new()
		notes.set(&"base_dir", "user://test_comic_look_notes")
		view.add_child(notes)
		var problem: String = ""
		view.push_input(_key(KEY_F11))
		if not notes.call("is_open"):
			problem = "Test setup: the note box did not open"
		for code: Key in [KEY_F1, KEY_F2, KEY_F4]:
			view.push_input(_key(code))
		if patch._split != null or patch._gpu_shown or GameSettings.comic_look() != 1:
			problem = "A key of the patch worked while a note was typed"
		view.push_input(_key(KEY_ESCAPE))
		notes.set(&"_closing", false)  # As on the next frame.
		for code: Key in [KEY_F1, KEY_F2, KEY_F4]:
			view.push_input(_key(code))
		if problem == "" and (patch._split == null or not patch._gpu_shown or GameSettings.comic_look() != 2):
			problem = "The keys do not work again once the note is closed"
		view.free()
		return problem)
