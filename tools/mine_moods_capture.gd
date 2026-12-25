extends SceneTree
## Look test for the Colony Mine's floor plans and moods: saves each plan from above and each mood at
## game zoom as PNGs, and with `measure` prints how well finds, hazards, ways out, the rover and labels
## stand out in each mood against the same floor without one.
## Needs a window (not headless) and its own user folder, so no save is touched:
##   APPDATA=<dir> LOCALAPPDATA=<dir> godot --path . --script res://tools/mine_moods_capture.gd -- \
##     out=<abs dir> what=plans|moods|measure [depth=<n>] [reduced]
## The game has one look, so there is no look argument.
## Game classes are loaded in _run: autoloads do not exist while this script compiles.

const SETTLE_FRAMES: int = 30
const SEED: int = 357

var _out: String = ""
var _plans: GDScript
var _mine: GDScript
var _moods: GDScript
var _zone: GDScript
var _rock: GDScript


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var what: String = "moods"
	var depth: int = 6
	var reduced: bool = "reduced" in OS.get_cmdline_user_args()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			_out = arg.substr(4)
		elif arg.begins_with("what="):
			what = arg.substr(5)
		elif arg.begins_with("depth="):
			depth = int(arg.substr(6))
	if DisplayServer.get_name() == "headless" or _out == "":
		printerr("mine_moods_capture: needs a window and out=<abs dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	_plans = load("res://scripts/world/mine_plans.gd")
	_mine = load("res://scripts/world/mine_depth.gd")
	_moods = load("res://scripts/world/zone_mood.gd")
	_zone = load("res://scripts/world/zone_depth.gd")
	_rock = load("res://scripts/world/tunnel_rock.gd")
	if what == "plans":
		await _shoot_plans()
	else:
		await _shoot_moods(what == "measure", depth, reduced)
	root.get_node("SaveGame").set(&"farm_open", false)
	quit(0)


## The mine at `depth` on `day`, standing still, with its own mood taken off.
func _open(depth: int, day: int) -> Node:
	var state: Node = root.get_node("GameState")
	var clock: Node = root.get_node("GameClock")
	root.get_node("SaveGame").set(&"farm_open", false)
	state.call("new_farm")
	state.call("set_world_seed", SEED)
	clock.set(&"paused", true)
	clock.set(&"elapsed_days", float(clock.call("elapsed_at_hour", day, 12.0)))
	state.set(&"rover_lent", true)
	state.set(&"rover_lights", true)
	state.set(&"rover_zone", "colony_mine")
	state.set(&"rover_depth", depth)
	var data: Dictionary = _mine.layout(SEED, depth, day)
	_zone.local_zone = "colony_mine"
	_zone.local_depth = depth
	_zone.local_layout = data
	var scene: Node = (load("res://scenes/colony_mine.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(SETTLE_FRAMES)
	var camera: Node = scene.get_node("WorldView/WorldViewport/World/IsoCamera")
	if camera.has_node("ZoneMood"):
		var own: Node = camera.get_node("ZoneMood")
		camera.remove_child(own)
		own.free()
	return scene


func _close(scene: Node) -> void:
	Engine.time_scale = 1.0
	root.remove_child(scene)
	scene.free()
	await process_frame


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _picture(scene: Node) -> Image:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = (scene.get_node("WorldView/WorldViewport") as SubViewport).get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	return image


func _look_at(camera: Camera3D, at: Vector3) -> void:
	camera.set_process(false)
	camera.global_position = at + camera.global_transform.basis.z * float(camera.get(&"distance_m"))


func _shoot_plans() -> void:
	for plan: Dictionary in _plans.PLANS:
		var day: int = 1
		while _mine.layout(SEED, 3, day)["plan"] != plan["id"]:
			day += 1
		var scene: Node = await _open(3, day)
		var camera: Camera3D = scene.get_node("WorldView/WorldViewport/World/IsoCamera")
		camera.set_process(false)
		camera.size = 70.0
		camera.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, 80.0, 0.0))
		(await _picture(scene)).save_png(_out.path_join("plan_%s.png" % plan["id"]))
		await _close(scene)


func _shoot_moods(measure: bool, depth: int, reduced: bool) -> void:
	# A day with bad air and an old charge in the open, else any (depth 6 shuts every room).
	var day: int = 1
	for candidate: int in range(1, 60):
		var data: Dictionary = _mine.layout(SEED, depth, candidate)
		if not (data["bad_air"] as Dictionary).is_empty() and not (data["charges"] as Array).is_empty():
			day = candidate
			break
	var scene: Node = await _open(depth, day)
	var world: Node = scene.get_node("WorldView/WorldViewport/World")
	var camera: Camera3D = world.get_node("IsoCamera")
	var rover: Node3D = world.get_node("Rover")
	var kinds: Array = [&""]
	kinds.append_array(_moods.KINDS_OF["colony_mine"])
	var views: Dictionary = { "start": rover.global_position }
	var data: Dictionary = _zone.local_layout
	if not (data["bad_air"] as Dictionary).is_empty():
		views["air"] = _rock.at_in(data["grid"], data["bad_air"]["cell"])
	views["fall"] = _rock.at_in(data["grid"], data["rockfalls"][0]["cell"])
	views["find"] = _rock.at_in(data["grid"], data["finds"][-1]["cell"])
	Engine.time_scale = 0.0
	var plain: Dictionary = {}
	for kind: StringName in kinds:
		var mood: Node = _moods.add_to(camera, kind, depth, rover, scene.call("_mood_spots"), scene.call("_hung_lamps"))
		if mood != null:
			mood.set_process(false)
			mood.set(&"_clock", 5.0)
			mood.call("set_reduced_effects", reduced)
		for view: String in views:
			_look_at(camera, views[view])
			var with_all: Image = await _picture(scene)
			var tag: String = "%s_%s" % ["plain" if kind == &"" else str(kind), view]
			with_all.save_png(_out.path_join("mood_%s.png" % tag))
			if measure:
				await _measure(scene, camera, kind, view, with_all, plain)
		if mood != null:
			camera.remove_child(mood)
			mood.free()
	await _close(scene)


## Hides each thing in turn: what changes in the picture is the thing. Its contrast is the WCAG ratio
## between it and the ground it covers, and `keeps` how much of the plain floor's colour change is left.
func _measure(scene: Node, camera: Camera3D, kind: StringName, view: String, with_all: Image, plain: Dictionary) -> void:
	for thing: Array in _things(scene):
		var node: Node3D = thing[1]
		var at: Vector2 = camera.unproject_position(node.global_position)
		if not Rect2(150, 150, 1620, 780).has_point(at) or not node.is_visible_in_tree():
			continue
		node.visible = false
		var without: Image = await _picture(scene)
		node.visible = true
		var key: String = view + str(thing[0]) + str(node.get_path())
		var pixels: Array = plain[key]["pixels"] if plain.has(key) else []
		if kind == &"":
			for y: int in range(maxi(int(at.y) - 150, 0), mini(int(at.y) + 150, 1080)):
				for x: int in range(maxi(int(at.x) - 150, 0), mini(int(at.x) + 150, 1920)):
					if _apart(with_all.get_pixel(x, y), without.get_pixel(x, y)) > 0.06:
						pixels.append(Vector2i(x, y))
		if pixels.size() < 30:
			continue
		var apart: float = 0.0
		var ratios: Array[float] = []
		for pixel: Vector2i in pixels:
			var here: Color = with_all.get_pixelv(pixel)
			var under: Color = without.get_pixelv(pixel)
			apart += _apart(here, under)
			var a: float = here.srgb_to_linear().get_luminance() + 0.05
			var b: float = under.srgb_to_linear().get_luminance() + 0.05
			ratios.append(maxf(a, b) / minf(a, b))
		ratios.sort()
		apart /= pixels.size()
		if kind == &"":
			plain[key] = { "pixels": pixels, "apart": apart }
		print("MEASURE %-10s %-6s %-12s ratio %5.2f  strong %5.2f  apart %.3f  keeps %.2f" % ["plain" if kind == &"" else str(kind), view, thing[0],
				ratios[ratios.size() / 2], ratios[int(ratios.size() * 0.9)], apart, apart / float(plain[key]["apart"])])


func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _things(scene: Node) -> Array:
	var world: Node = scene.get_node("WorldView/WorldViewport/World")
	var out: Array = [["rover", world.get_node("Rover")]]
	for holder: Array in [["prop", scene.get("_depth_props")], ["rockfall", scene.get("_rockfalls")], ["bad_air", scene.get("_bad_air")], ["charge", scene.get("_charges")]]:
		for child: Node in (holder[1] as Node).get_children():
			if child is Node3D:
				out.append([holder[0] if holder[0] != "prop" else str(child.name).left(12), child])
	for label: Node in world.find_children("*", "Label3D", true, false):
		out.append(["label", label])
	for exit: Node in world.find_children("*Exit*", "Node3D", true, false):
		if exit.get_parent() == world:
			out.append(["way_up", exit])
	return out
