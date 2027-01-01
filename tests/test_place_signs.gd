extends RefCounted
## The signs over places and things in the dome, the four hubs and the seven zones' entrances:
## large enough to read, none over another, none under the dome's card, and one for every thing
## that can be used. At the normal and the largest text size.

const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const LARGEST: float = 1.25
const DOME: String = "dome_interior"
const HUBS: Array[String] = ["phobos_hub", "deimos_hub", "belt_hub", "moon_hub"]
## Scene -> the zone it is.
const ZONES: Dictionary[String, String] = {
	"basalt_tunnels": ZoneDepth.ZONE, "flooded_aquifer": AquiferDepth.ZONE, "ice_caves": IceDepth.ZONE, "colony_mine": MineDepth.ZONE,
	"polar_caps": PolarDepth.ZONE, "valles_marineris": VallesDepth.ZONE, "olympus_caves": OlympusDepth.ZONE,
}
## [PLACEHOLDER] The least height of a sign's capitals with their edge on a screen 720 lines high, px.
const LEAST_PX: float = 14.0
## A capital letter's height in the engine's font, as a part of its size.
const CAPITAL: float = 0.71

## What a zone's interact key can be on -> the words a sign over it may have.
const ZONE_SIGNS: Dictionary[String, Array] = {
	"rack": ["BEACON RACK"], "board": ["NOTICE BOARD"], "sign": ["NOTICE BOARD"], "spot": ["BEACON SPOT"],
	"hatch": ["WAY DOWN"], "lift": ["LIFT", "LIFT: BROKEN"], "camp": ["CAMP"], "walk_hatch": ["CRAWLSPACE"],
	"crawl_hatch": ["CRAWLSPACE", "DRILL HUT", "VENT CRAWL"], "vent_hatch": ["VENT HATCH"],
	"crate": ["HEATER CRATE", "PUMP CRATE", "PROP CRATE"], "fan_crate": ["FAN CRATE"], "pod": ["TEST POD"],
	"elevator": ["ELEVATOR"],
}
## The verbs of things to look at or pick up. They need no sign, and the dome has forty of them.
const NO_SIGN_VERBS: Array[String] = ["Look", "Read", "READ", "Inspect", "Pick up"]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body` with each scene open on a farm whose camps are all open, at text size `size`.
func _in_each(scenes: Array, size: float, body: Callable) -> String:
	var zone: String = GameState.rover_zone
	var depth: int = GameState.rover_depth
	var local: Array = [ZoneDepth.local_depth, ZoneDepth.local_layout, ZoneDepth.local_zone]
	var problem: String = await TextSize.new()._on_a_farm(size, func(holder: Node) -> String:
		GameSettings.set_text_size(size)
		GameState.camps_open.assign(Camp.CELLS.keys() + Camp.MOON_SPOTS.keys())
		for file: String in scenes:
			GameState.rover_zone = ZONES.get(file, "")
			GameState.rover_depth = 0
			ZoneDepth.set_local(0, {}, ZONES.get(file, ZoneDepth.ZONE))
			var scene: Node = (load("res://scenes/%s.tscn" % file) as PackedScene).instantiate()
			holder.add_child(scene)
			await _frames()
			var view: Viewport = scene.get_node_or_null(^"WorldView/WorldViewport") as Viewport
			var camera: Camera3D = (view if view != null else scene.get_viewport()).get_camera_3d()
			var iso := camera as IsoCamera
			if iso != null and is_instance_valid(iso.target):
				iso.global_position = iso._desired_position()
				await _frames()
			var problem: String = await body.call(scene, camera)
			Clickable.hovered = null
			scene.free()
			if problem != "":
				return "%s at %s: %s" % [file, size, problem]
		return "")
	GameState.rover_zone = zone
	GameState.rover_depth = depth
	ZoneDepth.set_local(local[0], local[1], local[2])
	return problem


## The place signs up in `scene`: those not hidden by whoever made them.
func _signs(scene: Node, camera: Camera3D) -> Array[ZoomLabel]:
	var out: Array[ZoomLabel] = []
	for node: Node in scene.find_children("*", "Label3D", true, false):
		var sign := node as ZoomLabel
		if sign != null and sign.is_in_group(ZoomLabel.GROUP) and sign.is_visible_in_tree() and sign.text != "" and sign.get_viewport() == camera.get_viewport():
			out.append(sign)
	return out


## The height of the letters with their edge, px of a screen 720 lines high.
func _tall_px(sign: ZoomLabel, camera: Camera3D) -> float:
	var m: float = (sign.font_size * CAPITAL + sign.outline_size * 0.5) * sign.pixel_size * sign.global_basis.get_scale().y
	return m / ZoomLabel.view_height_m(camera, sign.global_position) * 720.0


func test_every_sign_is_large_enough_and_none_covers_another() -> String:
	for size: float in [1.0, LARGEST]:
		var problem: String = await _in_each([DOME] + HUBS + ZONES.keys(), size, func(scene: Node, camera: Camera3D) -> String:
			var walking: bool = scene.has_node("DomeWalk")
			if walking:
				Clickable.hovered = scene.get_node("%BenchClick")
				scene.walk.mouse = true
				await _frames()
			var signs: Array[ZoomLabel] = _signs(scene, camera)
			if (walking and signs.size() != 1) or (not walking and signs.size() < 3):
				return "only %d signs" % signs.size()
			var picture: Rect2 = camera.get_viewport().get_visible_rect()
			for i: int in signs.size():
				var tall: float = _tall_px(signs[i], camera)
				if tall < LEAST_PX * size:
					return "%s is %.1f px tall" % [signs[i].text, tall]
				if signs[i].outline_modulate.get_luminance() > 0.1 or signs[i].modulate.get_luminance() < 0.5 or signs[i].outline_size < 0.35 * signs[i].font_size:
					return "%s has no light letters on a thick dark edge" % signs[i].text
				var box: Rect2 = signs[i].box_on(camera)
				if not picture.intersects(box):
					continue
				# From where you arrive there is room for all of them.
				if not signs[i].shows():
					return "%s has no room" % signs[i].text
				for j: int in range(i + 1, signs.size()):
					if box.intersects(signs[j].box_on(camera)):
						return "%s and %s touch" % [signs[i].text, signs[j].text]
			return "")
		if problem != "":
			return problem
	return ""


# --- A sign on every thing that can be used ------------------------------------------------

func test_every_thing_to_use_in_a_hub_has_a_sign() -> String:
	return await _in_each(HUBS, 1.0, func(scene: Node, camera: Camera3D) -> String:
		var signs: Array[ZoomLabel] = _signs(scene, camera)
		for node: Node in scene.find_children("*", "Clickable", true, false):
			var click := node as Clickable
			# An Inspectable is there to be looked at or found: Deimos' cache has no sign on purpose.
			# The belt's drifting lumps are for the player to find too, and they float about.
			if click is Inspectable or not click.enabled or click.name.begins_with("LumpClick"):
				continue
			var named: bool = signs.any(func(sign: ZoomLabel) -> bool:
				return Vector2(sign.global_position.x - click.global_position.x, sign.global_position.z - click.global_position.z).length() < (7.5 if click.name == "Dock" else 2.6))
			if not named:
				return "%s (%s) has no sign" % [click.name, click.hint]
		for sign: ZoomLabel in signs:
			if "CACHE" in sign.text or "SKIN" in sign.text or "POD" in sign.text:
				return "%s is for the player to find" % sign.text
		return "")


## The rover stands on every spot of the entrance; wherever the interact key would do something,
## the thing it would use has its own sign close by.
func test_every_thing_to_use_at_a_zones_entrance_has_a_sign() -> String:
	return await _in_each(ZONES.keys(), 1.0, func(scene: Node, camera: Camera3D) -> String:
		var signs: Array[ZoomLabel] = _signs(scene, camera)
		if not signs.any(func(sign: ZoomLabel) -> bool: return sign.text == WayUpBeacon.SIGN_HOME):
			return "the pad that leads home has no sign"
		var rover: Node3D = scene.get(&"_rover")
		var found: Dictionary[String, bool] = {}
		for x: int in range(-45, 46, 3):
			for z: int in range(-45, 46, 3):
				rover.global_position = Vector3(x, rover.global_position.y, z)
				scene.call(&"_process", 0.0)
				var target: Dictionary = scene.get(&"_hub_near")
				var kind: String = target.get("kind", "")
				if kind == "" or kind == "wrap_pack" or found.has(kind):
					continue
				found[kind] = true
				if not ZONE_SIGNS.has(kind):
					return "%s can be used here, and this test knows no sign for it" % kind
				if not signs.any(func(sign: ZoomLabel) -> bool:
						return sign.text in ZONE_SIGNS[kind] and Vector2(sign.global_position.x - x, sign.global_position.z - z).length() < 7.0):
					return "%s has no sign" % kind
		return "" if found.size() >= 3 else "only %s could be used" % [found.keys()])


## What is written over the dome's own stations, by node.
const DOME_NAMES: Dictionary[StringName, String] = {&"BenchClick": "CALIBRATION BENCH", &"AirlockClick": "AIRLOCK",
	&"FabricationBench": "FAB", &"HydroponicTrays": "TRAYS", &"FishTankClick": "FISH TANK"}


func test_every_station_in_the_dome_has_a_sign() -> String:
	return await _in_each([DOME], 1.0, func(scene: Node, camera: Camera3D) -> String:
		var names: Array[String] = []
		for node: Node in scene.find_children("*", "Clickable", true, false):
			var click := node as Clickable
			if not click.enabled or not click.is_visible_in_tree():
				continue
			click.set_hover(true)
			scene.walk.mouse = true
			await _frames(2)
			var signs: Array[ZoomLabel] = _signs(scene, camera)
			if signs.size() != 1 or not signs[0].shows() or signs[0].text.strip_edges() == "" or ":" in signs[0].text:
				return "%s has no single name" % click.hint
			# Over the thing itself (higher when the walker's head is in between), for all that are in the picture from the airlock.
			var shape: Vector2 = camera.unproject_position((click.find_children("*", "CollisionShape3D", true, false)[0] as Node3D).global_position)
			if camera.get_viewport().get_visible_rect().grow(-120.0).has_point(shape) and absf(signs[0].box_on(camera).get_center().x - shape.x) > 240.0:
				return "%s is named %s px away" % [click.hint, signs[0].box_on(camera).get_center() - shape]
			var path: String = str(scene.get_path_to(click))
			if DOME_NAMES.has(click.name) and signs[0].text != DOME_NAMES[click.name]:
				return "%s is named %s" % [path, signs[0].text]
			names.append(signs[0].text)
			click.set_hover(false)
		for word: String in ["AIRLOCK", "FAST TRAVEL", "LOOM", "KITCHEN", "PAIRING TANK", "DOME PLAN BOARD", "CALIBRATION BENCH"]:
			if names.count(word) != 1:
				return "%s should stand there once" % word
		return "")


func test_the_wall_says_how_large_no_area_is() -> String:
	return await _in_each([DOME], 1.0, func(scene: Node, _camera: Camera3D) -> String:
		for node: Node in scene.get_node("LabFloor").find_children("*", "Label3D", true, false):
			if "AREA" in (node as Label3D).text:
				return "the wall says %s; the plan board has the sizes" % (node as Label3D).text
		return "")


## A lab grown to every size, so the wall is full of benches of every kind.
func _grow_the_lab() -> void:
	for species: StringName in GameState.CATCHABLE:
		GameState.catch_species(String(species))
	GameState.lab_size = GameState.lab_sizes().size() - 1
	GameState.lab_areas = { "electrical": 1, "pressure": 1, "temperature": 1, "humidity": 3, "soil moisture": 2, "angle": 3 }


func test_a_group_of_like_benches_has_one_sign_on_each_side_of_the_airlock() -> String:
	return await _in_each([DOME], 1.0, func(scene: Node, _camera: Camera3D) -> String:
		_grow_the_lab()
		var floor_: Node = scene.get_node("LabFloor")
		floor_.rebuild()
		await _frames()
		var seen: Dictionary[String, int] = {}
		for node: Node in floor_.find_children("*", "Label3D", true, false):
			var sign := node as Label3D
			if sign.visible:
				return "A cabinet name came back after growth."
			if sign.text == "":
				continue
			var key: String = "%s %s" % ["right" if sign.position.x > 0.0 else "left", sign.text]
			seen[key] = seen.get(key, 0) + 1
		if seen.is_empty():
			return "the wall has no signs at all"
		for key: String in seen:
			if seen[key] > 1:
				return "%s stands %d times" % [key, seen[key]]
		return "")


func test_no_sign_of_a_bench_stands_in_front_of_a_tank() -> String:
	return await _in_each([DOME], 1.0, func(scene: Node, camera: Camera3D) -> String:
		for path: String in ["FabricationBench", "HydroponicTrays", "BenchClick"]:
			Clickable.hovered = scene.get_node("CalStation/" + path)
			scene.walk.mouse = true
			await _frames()
			var signs: Array[ZoomLabel] = _signs(scene, camera)
			if signs.size() != 1 or not signs[0].text in ["FAB", "TRAYS", "CALIBRATION BENCH"]:
				return "Missing bench sign at " + path
			if signs[0].box_on(camera).end.y > camera.unproject_position(Clickable.hovered.global_position).y:
				return "A low sign hangs over the tank in front of " + path
		return "")


# --- Who gives way ---------------------------------------------------------------------------

## A camera on its own world, 20 m high, with somebody to follow at the middle.
func _small_world(body: Callable) -> String:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 720)
	view.own_world_3d = true
	_tree().root.add_child(view)
	var stand := Node3D.new()
	view.add_child(stand)
	var camera := IsoCamera.new()
	camera.fade_occluders = false
	camera.follow_smoothing = 0.0
	camera.target = stand
	view.add_child(camera)
	camera.make_current()
	var problem: String = await body.call(view, stand)
	view.free()
	return problem


func test_the_nearer_sign_shows_and_keeps_its_place() -> String:
	return await _small_world(func(view: Node, stand: Node3D) -> String:
		var near := TunnelLook.label("NOTICE BOARD", Vector3(1.0, 0.0, 1.0)) as ZoomLabel
		var far := TunnelLook.label("HEATER CRATE", Vector3(-1.4, 0.0, -1.4)) as ZoomLabel
		far.position.y = 0.0
		view.add_child(near)
		view.add_child(far)
		# On the picture they lie on one another: the far one is lifted down onto the near one.
		far.position.y = -2.0
		await _frames(2)
		if not near.shows() or far.shows():
			return "The nearer of two signs in one place must show, and only that one."
		if far.modulate.a != 0.0:
			return "A sign that never had room must not be seen to go."
		stand.position = Vector3(-0.4, 0.0, -0.4)
		await _frames(2)
		if not near.shows() or far.shows():
			return "Half a step must not swap them."
		stand.position = Vector3(-2.0, 0.0, -2.0)
		await _frames(2)
		if near.shows() or not far.shows():
			return "Beside the other one, that one must show."
		near.visible = false
		stand.position = Vector3.ZERO
		await _frames(2)
		return "" if far.shows() else "A hidden sign must take no room.")


## A warning keeps its room when a place sign stands nearer, and also when that one was up first.
func test_a_warning_wins_over_a_nearer_place_sign() -> String:
	return await _small_world(func(view: Node, _stand: Node3D) -> String:
		var near := TunnelLook.label("NOTICE BOARD", Vector3(1.0, 0.0, 1.0)) as ZoomLabel
		view.add_child(near)
		await _frames(2)
		if not near.shows():
			return "With room to itself the place sign must show."
		var danger := TunnelLook.warning("BAD AIR", Vector3(-1.4, -2.0, -1.4), TunnelLook.BRASS) as ZoomLabel
		view.add_child(danger)
		await _frames(2)
		if not danger.shows() or near.shows():
			return "A warning must win over a nearer place sign."
		danger.text = ""
		await _frames(2)
		return "" if near.shows() else "A warning with no words must take no room.")


## The dangers that carry a sign, and the export's countdown.
func test_the_dangers_and_the_countdown_are_warnings() -> String:
	var mine: String = FileAccess.get_file_as_string("res://scripts/world/colony_mine.gd")
	for words: String in ["BAD AIR", "%s ROCKFALL", "OLD CHARGE"]:
		if not "TunnelLook.warning(\"%s\"" % words in mine:
			return "%s is no warning" % words
	var vents: String = FileAccess.get_file_as_string("res://scripts/world/vent_look.gd")
	for words: String in ["THIN AIR", "VENT BLAST"]:
		if not "TunnelLook.warning(\"%s\"" % words in vents:
			return "%s is no warning" % words
	return "" if "_count = TunnelLook.warning(" in FileAccess.get_file_as_string("res://scripts/world/export_launch.gd") else "the countdown is no warning"


func test_a_sign_follows_the_text_size_at_once() -> String:
	return await TextSize.new()._at(1.0, func() -> String:
		return await _small_world(func(view: Node, _stand: Node3D) -> String:
			var sign := TunnelLook.label("LIFT", Vector3.ZERO) as ZoomLabel
			view.add_child(sign)
			await _frames(2)
			var before: float = sign.scale.y
			GameSettings.set_text_size(LARGEST)
			await _frames(2)
			return "" if is_equal_approx(sign.scale.y, before * LARGEST) else "It went from %.2f to %.2f." % [before, sign.scale.y]))


# --- The dome's card -------------------------------------------------------------------------

func test_the_domes_card_is_folded_and_opens_at_the_main_tank() -> String:
	for size: float in [1.0, LARGEST]:
		var problem: String = await _in_each([DOME], size, func(scene: Node, camera: Camera3D) -> String:
			var card := scene.get_node("UI/StatusPanel") as Control
			var parts: Callable = func() -> Array: return card.get_node("VBox").get_children().filter(func(part: Node) -> bool: return (part as Control).visible).map(func(part: Node) -> String: return part.name)
			var folded: Array = parts.call()
			if not "HygroLabel" in folded or not "HygroBandLabel" in folded or "SilkLabel" in folded or "SpeciesLabel" in folded:
				return "folded it shows %s" % [folded]
			var small: Vector2 = card.size
			for sign: ZoomLabel in _signs(scene, camera):
				if sign.box_on(camera).intersects(card.get_global_rect()):
					return "%s is under the folded card" % sign.text
			Clickable.hovered = scene.get_node("%TerrariumClick")
			scene.walk.mouse = true
			await _frames()
			if (parts.call() as Array).size() < folded.size() + 3 or card.size.y <= small.y:
				return "at the main tank it still shows only %s" % [parts.call()]
			for sign: ZoomLabel in _signs(scene, camera):
				if sign.shows() and sign.box_on(camera).intersects(card.get_global_rect()):
					return "%s shows through the open card" % sign.text
			Clickable.hovered = null
			await _frames()
			return "" if card.size.is_equal_approx(small) and parts.call() == folded else "it stays open: %s" % card.size)
		if problem != "":
			return problem
	return ""


## The molt is told on the folded card while its silk waits.
func test_the_folded_card_says_when_the_silk_is_ready() -> String:
	return await _in_each([DOME], 1.0, func(scene: Node, _camera: Camera3D) -> String:
		var spool: Clickable = scene.get_node("%SpoolPickup")
		var line: Label = scene.get_node("%MoltLabel")
		scene.set_process(false)
		for ready: bool in [true, false]:
			spool.enabled = ready
			scene.call(&"_fold_card", false)
			if line.visible != ready:
				return "with the silk %s the line is %s" % ["ready" if ready else "not ready", "up" if line.visible else "gone"]
		return "")
