extends RefCounted
## The scene of the farm's own moon (OwnMoonHub): ground one can stand on everywhere on all three rocks, the
## flag going up in front of who is there, the plaque, the pebble that comes back, the way home, and the row
## at the shuttle's terminal. The rules are in test_own_moon_trip.gd.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const ME: String = "player_1"
const SIGNED: Dictionary = { "jar": 0, "rock": "potato", "name": "Crumb", "by": ME, "signed_day": 62, "arrives_day": 65 }
const LANDED: Dictionary = { "day": 66, "who": ["Ada", "Bo"] }
const HALF: Dictionary[String, Vector2] = {
	"snowball": Vector2(19.5, 19.5), "potato": Vector2(23.0, 18.6), "thimble": Vector2(20.0, 18.8),
}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body(hub)` on `moon` with this player's trip on, and puts everything back.
func _on(moon: Dictionary, body: Callable) -> String:
	var picking: bool = _tree().root.physics_object_picking
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var calm: bool = GameSettings.reduced_effects()
	var tethered: bool = PhobosWalker.tethered
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.own_moon = moon.duplicate(true)
		GameClock.elapsed_days = 65.2
		GameState.shuttle_trips = { ME: { "moon": Shuttle.OWN, "ends_at": OwnMoon.trip_end(65.2) } }
		GameState.player_places[ME] = [Shuttle.OWN, 0]
		var hub := (load(SceneSwitcher.OWN_MOON_SCENE) as PackedScene).instantiate() as OwnMoonHub
		hub.change_scene = func(_path: String) -> void: pass
		_tree().root.add_child(hub)
		var said: String = await body.call(hub)
		hub.free()
		return said)
	GameState.shuttle_trips = trips
	CoopWalkers.out.erase(ME)
	GameSettings.set_reduced_effects(calm)
	PhobosWalker.tethered = tethered
	_tree().root.physics_object_picking = picking
	return problem


func _stand(hub: OwnMoonHub, spot: String, off: Vector2 = Vector2(1.0, 1.0)) -> void:
	var at: Vector3 = hub._spots()[spot]
	hub.walker.global_position = OwnMoonGround.on(hub._rock, Vector2(at.x, at.z) + off)


# --- The ground -------------------------------------------------------------------

## Half a meter apart over all that a walker can reach: above y 0, never too steep to stand on, and the net
## of heights the walker stands on is the ground that is drawn.
func test_all_of_it_can_be_walked_on_every_rock() -> String:
	for rock: String in OwnMoon.rocks():
		if not OwnMoonGround.SHAPES.has(rock):
			return "%s has no ground." % rock
		var body: StaticBody3D = OwnMoonGround.body(rock)
		var shape: CollisionShape3D = (body.get_child(0) as CollisionShape3D) if body.get_child_count() == 1 else null
		var net: HeightMapShape3D = (shape.shape as HeightMapShape3D) if shape != null else null
		var problem: String = _ground_body(rock, body, shape, net)
		body.free()
		if problem != "":
			return problem
		var side: int = net.map_width
		var heights: PackedFloat32Array = net.map_data
		var most: int = floori(OwnMoonGround.WALK_M * 2.0)
		for x: int in range(-most, most + 1):
			for z: int in range(-most, most + 1):
				var at := Vector2(x, z) * 0.5
				if at.length() > OwnMoonGround.WALK_M:
					continue
				var high: float = OwnMoonGround.height(rock, at)
				var slope := Vector2(OwnMoonGround.height(rock, at + Vector2(0.1, 0.0)) - OwnMoonGround.height(rock, at - Vector2(0.1, 0.0)),
					OwnMoonGround.height(rock, at + Vector2(0.0, 0.1)) - OwnMoonGround.height(rock, at - Vector2(0.0, 0.1))) / 0.2
				if high < 0.3 or high > OwnMoonGround.TOP_M + 0.5 or rad_to_deg(atan(slope.length())) > OwnMoonHub.SLOPE_DEG - 2.0:
					return "%s at %s: %.2f m up, %.0f degrees." % [rock, at, high, rad_to_deg(atan(slope.length()))]
				var drawn: float = heights[(z + (side - 1) / 2) * side + x + (side - 1) / 2] * 0.5
				if absf(drawn - high) > 0.001:
					return "%s at %s: one stands at %.3f m on ground at %.3f m." % [rock, at, drawn, high]
		if OwnMoonGround.height(rock, Vector2.ZERO) - OwnMoonGround.height(rock, -OwnMoonGround.AWAY * OwnMoonGround.WALK_M) < 1.5:
			return "%s: it goes away under one's feet." % rock
	return ""


func _ground_body(rock: String, body: StaticBody3D, shape: CollisionShape3D, net: HeightMapShape3D) -> String:
	if body.name != &"Ground" or body.collision_layer != 1 or body.collision_mask != 0 or body.get_child_count() != 1:
		return "%s: %s has layer %d, mask %d and %d children." % [rock, body.name, body.collision_layer, body.collision_mask, body.get_child_count()]
	if shape == null or shape.disabled or net == null:
		return "%s has no active height map." % rock
	if net.map_width != 67 or net.map_depth != 67 or not shape.scale.is_equal_approx(Vector3.ONE * 0.5):
		return "%s: %d by %d at %s." % [rock, net.map_width, net.map_depth, shape.scale]
	return ""


## The five places part 3 builds on, the console and the flag: level where they are, apart from each other,
## within reach, and the same on every rock.
func test_every_spot_is_level_and_has_room() -> String:
	var spots: Dictionary[String, Array] = OwnMoonGround.LEVELS.duplicate()
	spots["Flag"] = [OwnMoonHub.FLAG_AT, 0.0, 0.0]
	spots["Pebble"] = [OwnMoonHub.PEBBLE_AT, 0.0, 0.0]
	for rock: String in OwnMoon.rocks():
		for spot: String in OwnMoonGround.LEVELS:
			var row: Array = OwnMoonGround.LEVELS[spot]
			for step: int in 8:
				var at: Vector2 = row[0] + Vector2.from_angle(TAU * step / 8.0) * (float(row[1]) - 0.05)
				if absf(OwnMoonGround.height(rock, at) - OwnMoonGround.level_of(rock, spot)) > 0.02:
					return "%s: %s is not level at %s." % [rock, spot, at]
	for spot: String in spots:
		if (spots[spot][0] as Vector2).length() > OwnMoonGround.WALK_M - 1.0:
			return "%s can't be walked up to." % spot
		for other: String in spots:
			if spot != other and (spots[spot][0] as Vector2).distance_to(spots[other][0]) < float(spots[spot][1]) + float(spots[other][1]) + 1.4:
				return "%s and %s stand in each other." % [spot, other]
	for need: String in ["Ship", "Console", "Hut", "Garden", "Hall", "Observatory"]:
		if not OwnMoonGround.LEVELS.has(need):
			return "%s has no place." % need
		if float(OwnMoonGround.LEVELS[need][1]) < (1.2 if need == "Console" else 2.0):
			return "%s has no room to build on." % need
	return ""


func test_each_ground_rock_is_whole() -> String:
	var kept: Dictionary[String, ArrayMesh] = OwnMoonGround._made
	OwnMoonGround._made = {}
	var problem: String = _ground_rocks()
	OwnMoonGround._made = kept
	return problem


func _ground_rocks() -> String:
	var seen: Dictionary[String, ArrayMesh] = {}
	for rock: String in OwnMoon.rocks():
		var mesh: ArrayMesh = OwnMoonGround.mesh(rock)
		if mesh == null or mesh.get_surface_count() != 1:
			return "%s needs one ground surface." % rock
		if mesh in seen.values():
			return "%s reused the ground of %s." % [rock, seen.find_key(mesh)]
		if OwnMoonGround.mesh(rock) != mesh:
			return "%s rebuilt its ground." % rock
		seen[rock] = mesh
		var box: AABB = mesh.get_aabb()
		if box.size.x < 32.0 or box.size.x > 48.0 or box.size.z < 32.0 or box.end.y > OwnMoonGround.TOP_M + 0.6 or box.size.y < 15.0:
			return "%s is %s." % [rock, box]
		var arrays: Array = mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_NORMAL] == null:
			return "%s has no points or normals." % rock
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if points.is_empty() or normals.size() != points.size():
			return "%s has %d points and %d normals." % [rock, points.size(), normals.size()]
		var out: int = 0
		var span := Vector2.ZERO
		for i: int in points.size():
			out += 1 if normals[i].dot(points[i] - Vector3(0.0, OwnMoonGround.TOP_M - OwnMoonGround.DOME_M, 0.0)) > 0.0 else 0
			var flat := Vector2(points[i].x, points[i].z)
			span = span.max(Vector2(flat.dot(OwnMoonGround.RIGHT), flat.dot(OwnMoonGround.AWAY)))
		if out < points.size() * 0.97:
			return "%s is inside out: %d of %d point out." % [rock, out, points.size()]
		if not HALF.has(rock):
			return "%s has no expected span." % rock
		if absf(span.x - HALF[rock].x) > 0.001 or absf(span.y - HALF[rock].y) > 0.001:
			return "%s reaches %s m along the picture and away." % [rock, span]
	for rock: String in HALF:
		if not seen.has(rock) or OwnMoonGround.mesh(rock) != seen[rock]:
			return "%s was missing or rebuilt after another landing." % rock
	return ""


func test_ground_skin_meets_the_walk_surface() -> String:
	for rock: String in HALF:
		var mesh: ArrayMesh = OwnMoonGround.mesh(rock)
		if mesh == null or mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			return "%s needs one triangle surface." % rock
		var problem: String = _skin_problem(rock, mesh.surface_get_arrays(0))
		if problem != "":
			return "%s: %s" % [rock, problem]
	return ""


func _skin_problem(rock: String, arrays: Array) -> String:
	for slot: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
		if arrays[slot] == null:
			return "Missing array %d." % slot
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if points.is_empty() or colors.size() != points.size() or arrays[Mesh.ARRAY_NORMAL].size() != points.size() or indices.size() != 17280 * 3:
		return "%d vertices, %d colors, %d normals, %d indices." % [points.size(), colors.size(), arrays[Mesh.ARRAY_NORMAL].size(), indices.size()]
	for index: int in indices:
		if index < 0 or index >= points.size():
			return "Index %d outside %d vertices." % [index, points.size()]
	# First hollow, height before grain, roughness, noise seed and ground mixed with 85 % hollow.
	var sample: Array = {
		"snowball": [Vector2(3.4, 4.0), 4.30550, 0.10, 9, Color(0.7005, 0.7885, 0.8765)],
		"potato": [Vector2(4.0, 3.6), 4.16304, 0.18, 62, Color(0.473, 0.2625, 0.172)],
		"thimble": [Vector2(4.2, 4.6), 3.36047, 0.14, 115, Color(0.572, 0.548, 0.5385)],
	}[rock]
	var noise := FastNoiseLite.new()
	noise.seed = sample[3]
	noise.frequency = 0.16
	var hollow: float = OwnMoonGround.height(rock, sample[0])
	if absf(hollow - (sample[1] + sample[2] * noise.get_noise_2dv(sample[0]))) > 0.001:
		return "Hollow at %s is %.4f m high." % [sample[0], hollow]
	var levels: Dictionary = {}
	var walked: int = 0
	var rim: int = 0
	var tinted: int = 0
	for i: int in points.size():
		var p: Vector3 = points[i]
		if not p.is_finite():
			return "Vertex %d is %s." % [i, p]
		var flat := Vector2(p.x, p.z)
		if p.y < 0.0 or flat.length() > 14.5:
			continue
		var high: float = OwnMoonGround.height(rock, flat)
		if absf(p.y - high) > 0.001:
			return "At %s the skin is %.4f m high and the walk surface is %.4f m." % [flat, p.y, high]
		walked += 1
		if flat.length() >= 14.0:
			rim += 1
		for spot: String in OwnMoonGround.LEVELS:
			var disk: Array = OwnMoonGround.LEVELS[spot]
			if flat.distance_to(disk[0]) <= float(disk[1]):
				levels[spot] = true
		if flat.distance_to(sample[0]) < 0.9:
			var tint: Color = (sample[4] as Color).darkened(clampf(0.05 + 0.14 * noise.get_noise_3dv(p * 3.0), 0.0, 0.25))
			# The committed colors are stored as bytes.
			if absi(colors[i].r8 - tint.r8) > 1 or absi(colors[i].g8 - tint.g8) > 1 or absi(colors[i].b8 - tint.b8) > 1 or colors[i].a8 != 255:
				return "Hollow at %s is %s, expected %s." % [p, colors[i], tint]
			tinted += 1
	if walked < 1500 or rim < 30 or levels.size() != 7 or tinted == 0:
		return "%d on top, %d at rim, %s level spots, %d hollow samples." % [walked, rim, levels.keys(), tinted]
	return _seam_problem(HALF[rock], points, indices)


## Halfway out on the top, both adjacent rings must share the edge from sector 119 to sector 0.
func _seam_problem(half: Vector2, points: PackedVector3Array, indices: PackedInt32Array) -> String:
	var first: Vector2 = OwnMoonGround.RIGHT * half.x * 0.5
	var last: Vector2 = first * cos(TAU / 120) - OwnMoonGround.AWAY * half.y * 0.5 * sin(TAU / 120)
	var inside: int = 0
	var outside: int = 0
	for i: int in range(0, indices.size(), 3):
		for j: int in 3:
			var a: Vector3 = points[indices[i + j]]
			if a.y <= 0.0 or Vector2(a.x, a.z).distance_to(first) > 0.001:
				continue
			var b: Vector3 = points[indices[i + (j + 1) % 3]]
			var c: Vector3 = points[indices[i + (j + 2) % 3]]
			if b.y > 0.0 and Vector2(b.x, b.z).distance_to(last) < 0.001 and c.y > 0.0 and Vector2(c.x, c.z).length() < first.length() - 0.1:
				inside += 1
			if c.y > 0.0 and Vector2(c.x, c.z).distance_to(last) < 0.001 and b.y > 0.0 and Vector2(b.x, b.z).length() > first.length() + 0.1:
				outside += 1
	return "" if inside == 1 and outside == 1 else "Seam has %d inner and %d outer triangles." % [inside, outside]


## The walker's own physics: they land by the shuttle, stand, walk to the edge and no farther, jump and come
## down, and one put inside the rock is on it again.
func test_a_walker_stands_walks_to_the_edge_and_comes_down_again() -> String:
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		var walker: PhobosWalker = hub.walker
		walker.set_physics_process(false)
		var ground: Callable = func() -> float: return OwnMoonGround.height("potato", Vector2(walker.global_position.x, walker.global_position.z))
		await _tree().physics_frame
		await _tree().physics_frame
		for i: int in 30:
			walker.walk(Vector3.ZERO, 1.0 / 60.0)
		if not walker.is_on_floor() or absf(walker.global_position.y - ground.call()) > 0.08:
			return "They stand on the ground: %.2f and %.2f." % [walker.global_position.y, ground.call()]
		if walker.global_position.distance_to(hub._spots()["Ship"]) > 9.0 or hub.camera.size != OwnMoonHub.VIEW_M:
			return "By the shuttle, in the picture of the whole moon."
		var worst: float = 0.0
		for i: int in 60 * 9:
			walker.walk(Vector3(0.6, 0.0, 0.8), 1.0 / 60.0)
			worst = maxf(worst, absf(walker.global_position.y - ground.call()))
		var out: float = Vector2(walker.global_position.x, walker.global_position.z).length()
		if worst > 0.4 or absf(out - OwnMoonGround.WALK_M) > 0.05:
			return "On the ground all the way to the edge: %.2f m off it, %.2f m out." % [worst, out]
		PhobosWalker.tethered = false
		var top: float = 0.0
		for i: int in 10:
			walker.walk(Vector3.ZERO, 1.0 / 60.0)
		walker.walk(Vector3.ZERO, 1.0 / 60.0, true)
		var ticks: int = 0
		while not walker.is_on_floor() and ticks < 600:
			walker.walk(Vector3.ZERO, 1.0 / 60.0)
			top = maxf(top, walker.global_position.y - ground.call())
			ticks += 1
		if top < 1.3 or top > 2.2 or ticks < 150 or ticks >= 600:
			return "A jump goes %.2f m up and takes %.1f s." % [top, ticks / 60.0]
		walker.global_position = Vector3(3.0, 0.5, 3.0)
		hub._physics_process(0.02)
		return "" if walker.global_position.y > ground.call() else "One inside the rock is on it again: %s." % walker.global_position)


# --- The flag -----------------------------------------------------------------------

func test_the_first_one_plants_it_and_it_goes_up() -> String:
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		hub._process(0.0)
		if not hub._flag_sign.visible or hub.flag._pole.visible or not hub.flag._lying.visible or hub.flag_click.verb != OwnMoon.line("flag_verb"):
			return "At first the pole lies there, with a sign."
		_stand(hub, "Flag", Vector2(5.0, 0.0))
		hub.flag_click.clicked.emit()
		await _frames()
		if GameState.own_moon.has("first_landing") or hub._hint.text != Shuttle.text("hub_too_far") or hub._can_prompt(hub.flag_click):
			return "Not from 5 m away: '%s'." % hub._hint.text
		_stand(hub, "Flag")
		if not hub._can_prompt(hub.flag_click):
			return "Beside it the prompt shows."
		hub.flag_click.clicked.emit()
		await _frames()
		if OwnMoon.first_landing(GameState.own_moon).get("day") != 66 or hub.flag.is_up() or not hub.flag._pole.visible or hub._flag_sign.visible or hub.flag._lying.visible:
			return "Pressed, it is going up: '%s', %s." % [hub._hint.text, GameState.own_moon]
		if hub.flag_click.verb != PhobosHub.VERB_READ:
			return "Now it can be read."
		var low: float = hub.flag._pole.position.y
		for i: int in 30:
			hub.flag._process(0.1)
		if low >= -0.01 or not hub.flag.is_up() or hub.flag._pole.position.y != 0.0 or not is_equal_approx(hub.flag._cloth.scale.x, 1.0) or not hub.flag._plaque.visible:
			return "Up, open, and the plaque is there: %s, %s." % [low, hub.flag._pole.position]
		hub.flag_click.clicked.emit()
		var said: String = hub._hint.text
		if not said.contains("day 66") or not said.contains("Crumb") or said.contains("PLACEHOLDER") or said != OwnMoon.plaque_text(GameState.own_moon):
			return "The plaque reads it out: '%s'." % said
		return "")


## A friend's press: the flag goes up on this screen from the record alone. On the next visit it stands.
func test_it_goes_up_for_who_looks_on_and_stands_for_who_comes_later() -> String:
	var problem: String = await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		GameState.own_moon = SIGNED.merged({ "first_landing": LANDED })
		GameState.own_moon_changed.emit()
		if hub.flag.is_up() or not hub.flag._pole.visible:
			return "It goes up for a friend who looks on."
		hub.flag._process(OwnMoonFlag.RAISE_S)
		GameState.own_moon_changed.emit()
		return "" if hub.flag.is_up() and hub.flag._paint.text == "DAY 66" else "And stays up.")
	if problem != "":
		return problem
	problem = await _on(SIGNED.merged({ "first_landing": LANDED }), func(hub: OwnMoonHub) -> String:
		return "" if hub.flag.is_up() and not hub._flag_sign.visible and hub.flag_click.verb == PhobosHub.VERB_READ else "It stands from the start.")
	if problem != "":
		return problem
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		GameSettings.set_reduced_effects(true)
		GameState.own_moon = SIGNED.merged({ "first_landing": LANDED })
		GameState.own_moon_changed.emit()
		return "" if hub.flag.is_up() else "With reduced effects it is up at once.")


## The one key and the one button that use things (E and A) plant it, and nothing else does.
func test_the_key_and_the_pad_plant_it() -> String:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_E
	key.pressed = true
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	for event: InputEvent in [key, button]:
		var problem: String = await _on(SIGNED, func(hub: OwnMoonHub) -> String:
			_stand(hub, "Flag")
			await _frames()
			hub._pad_pointer.selected = hub.flag_click
			hub._process(0.0)
			if not hub._verb_prompt.visible or not hub._verb_prompt.text.contains(OwnMoon.line("flag_verb")):
				return "The prompt says what it does: '%s'." % hub._verb_prompt.text
			hub._unhandled_input(event)
			await _frames()
			return "" if GameState.own_moon.has("first_landing") else "It must plant the flag.")
		if problem != "":
			return "%s: %s" % [event.as_text(), problem]
	return ""


## Teal, amber and red mean a reading, and the flag is none.
func test_the_flag_has_none_of_the_reading_colors() -> String:
	for color: Color in [OwnMoonFlag.CLOTH, OwnMoonFlag.INK, OwnMoonFlag.EDGE]:
		for reading: Color in [ScopeTheme.TEAL, ScopeTheme.AMBER, ScopeTheme.RED]:
			if color == reading:
				return "%s means a reading." % color
	for row: String in OwnMoonFlag.EMBLEM:
		if row.length() != OwnMoonFlag.EMBLEM[0].length() or row != row.reverse():
			return "The emblem is even on both sides: '%s'." % row
	var size: Vector2 = OwnMoonFlag.cloth_size()
	var box: AABB = OwnMoonFlag.cloth_mesh().get_aabb()
	return "" if is_equal_approx(box.size.x, size.x) and is_equal_approx(box.size.y, size.y) and OwnMoonFlag.POLE_M > size.y + 1.8 else "It hangs over one's head: %s." % box


# --- The pebble ------------------------------------------------------------------------

func test_the_pebble_goes_round_and_comes_back() -> String:
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		var stone: OwnMoonPebble = hub.pebble
		stone.set_process(false)
		var home: Vector3 = stone.position
		_stand(hub, "Pebble", Vector2(6.0, 0.0))
		hub.pebble_click.clicked.emit()
		if stone.is_away() or hub._hint.text != PlayerText.clean(OwnMoon.line("pebble_far")):
			return "Not from 6 m away: '%s'." % hub._hint.text
		_stand(hub, "Pebble", Vector2(1.2, 0.0))
		var credits: int = GameState.credits
		hub.pebble_click.clicked.emit()
		if not stone.is_away() or hub.pebble_click.enabled or stone.kick(Vector3.RIGHT):
			return "Kicked it is gone, and can't be kicked again."
		stone._process(0.3)
		if stone.position.x >= home.x or stone.position.y <= home.y:
			return "Away from who kicked it, and up: %s from %s." % [stone.position, home]
		var under: bool = false
		for i: int in 200:
			if not stone.is_away():
				break
			stone._process(0.05)
			under = under or stone.position.y < OwnMoonGround.TOP_M - OwnMoonGround.DOME_M - OwnMoonGround.BELLY_M
		if not under or stone.is_away() or stone.position != home or not hub.pebble_click.enabled or stone.rounds != 1:
			return "Under the moon and back where it lay: %s." % stone.position
		if not hub._hint.text.contains("9.0 s") or hub._hint.text.contains("PLACEHOLDER") or GameState.credits != credits:
			return "It says how long, and pays nothing: '%s'." % hub._hint.text
		return "")


## Whichever way it is kicked, on every rock, it never goes through the ground, the shuttle or the flag.
func test_the_pebble_flies_clear_of_everything() -> String:
	for rock: String in OwnMoon.rocks():
		var stone: OwnMoonPebble = OwnMoonPebble.make(rock, OwnMoonGround.on(rock, OwnMoonHub.PEBBLE_AT))
		for turn: int in 24:
			stone._gone_s = -1.0
			stone.kick(Vector3.RIGHT.rotated(Vector3.UP, TAU * turn / 24.0))
			for i: int in range(1, 200):
				var at: Vector3 = stone.at(i / 200.0)
				var flat := Vector2(at.x, at.z)
				if OwnMoonGround.out_at(rock, flat) < 1.0:
					var above: float = at.y - OwnMoonGround.height(rock, flat)
					var middle: float = OwnMoonGround.TOP_M - OwnMoonGround.DOME_M
					var out: float = OwnMoonGround.out_at(rock, flat)
					var belly: float = middle - OwnMoonGround.BELLY_M * sqrt(1.0 - out * out)
					if above < 0.0 and at.y > belly:
						stone.free()
						return "%s, way %d: in the rock at %s." % [rock, turn, at]
					var need: float = 4.6 if flat.distance_to(OwnMoonGround.LEVELS["Ship"][0]) < 6.4 else (4.6 if flat.distance_to(OwnMoonHub.FLAG_AT) < 0.6 else 0.0)
					if above > 0.0 and above < need:
						stone.free()
						return "%s, way %d: %.1f m over the ground at %s." % [rock, turn, above, at]
		stone.free()
	return ""


# --- The rest of the place -----------------------------------------------------------------

func test_dents_stay_clear_on_all_three_rocks() -> String:
	for rock: String in OwnMoon.rocks():
		var problem := await _on(SIGNED.merged({"rock": rock}, true), func(hub: OwnMoonHub) -> String:
			var field := hub.finds
			GameState.belt_finds_taken = {}
			field.lay_out()
			var free := field.free_ground()
			for day: int in range(1, 61):
				var spots := field.spots_on(day, free)
				if spots.size() != 6 or spots != field.spots_on(day, free):
					return "Day %d has no steady set of six dents." % day
				for at: Vector2 in spots:
					if not OwnMoonHub._is_free(at) or at.length() >= OwnMoonGround.WALK_M:
						return "A dent is off the path at %s." % at
					for visit: Vector2 in FarTalks.cells(Shuttle.OWN):
						if at.distance_to(visit) < MoonFindField.VISITOR_M:
							return "A dent stands under a visitor."
			for lump: DriftField.Lump in field.lumps:
				hub.walker.position = lump.home
				if not is_equal_approx(lump.home.y, hub.ground_y(lump.home)) or hub._without_mouse(hub._key_pick) != lump.click:
					return "The dent at %s is out of reach." % lump.home
			return "")
		if problem != "":
			return "%s: %s" % [rock, problem]
	return ""


func test_a_scoop_brings_the_find_up_and_fills_the_shelf() -> String:
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		var field := hub.finds
		GameState.belt_finds_taken = {}
		GameState.action_counts = {}
		field.lay_out()
		var lump := field.lumps[0]
		hub.walker.position = lump.home
		if not lump.find.visible or not lump.dust.visible:
			return "The dent has nothing at the bottom."
		lump.click.clicked.emit()
		field._process(1.2)
		if lump.dust.visible or not lump.body.global_position.is_equal_approx(hub.walker.global_position + Vector3.UP * DriftField.OVER_M):
			return "The find did not hop up."
		field._process(DriftField.DONE_S)
		hub.walker.position = field._rack.position
		if not lump.gone or hub._without_mouse(hub._key_pick) != field.rack_click or not field._rack.has_node("Kept_" + lump.kind):
			return "The shelf by the flag is missing the find or its prompt."
		return "")


func test_the_console_flies_home_and_the_name_is_on_the_screen() -> String:
	return await _on(SIGNED, func(hub: OwnMoonHub) -> String:
		var seen: Array[String] = []
		hub.change_scene = func(path: String) -> void: seen.append(path)
		hub._process(0.0)
		if not hub._clock.text.ends_with("Crumb") or hub.board_click != null:
			return "The moon's name is at the top, and there is no board: '%s'." % hub._clock.text
		_stand(hub, "Console")
		hub.console_click.clicked.emit()
		await _frames()
		if seen != [SceneSwitcher.FARM_SCENE] or GameState.shuttle_trips.has(ME):
			return "The console flies home: %s." % [seen]
		for click: Node in hub.find_children("*", "Clickable", true, false):
			if (click as Clickable).verb == "" or (click as Clickable).hint == "" or (click as Clickable).hint.contains("PLACEHOLDER"):
				return "%s says what it is." % click.name
		return "")


## Everything stands on this moon's own ground, and nothing one could trip over but the ship and the console.
## Whoever drops in (slice 1081) is as solid as their things.
func test_nothing_floats_and_only_two_things_are_solid() -> String:
	for rock: String in OwnMoon.rocks():
		var problem: String = await _on(SIGNED.merged({ "rock": rock }, true), func(hub: OwnMoonHub) -> String:
			for spot: String in hub._spots():
				var at: Vector3 = hub._spots()[spot]
				if not is_equal_approx(at.y, OwnMoonGround.height(rock, Vector2(at.x, at.z))):
					return "%s is at %s." % [spot, at]
			if not is_equal_approx(hub.shuttle.position.y, hub._spots()["Ship"].y):
				return "The shuttle stands on it."
			if not is_equal_approx(hub.flag.position.y, hub._spots()["Flag"].y):
				return "The flag stands on it."
			for body: Node in hub.find_children("*", "StaticBody3D", true, false):
				if body.name != "Ground" and not hub.shuttle.is_ancestor_of(body) and not hub.get_node("ConsoleDesk").is_ancestor_of(body) \
						and not (hub.chance_person != null and hub.chance_person.is_ancestor_of(body)):
					return "%s is solid." % hub.get_path_to(body)
			return "")
		if problem != "":
			return "%s: %s" % [rock, problem]
	return ""


## A guest's copy may come late: a record that isn't there yet opens as the first rock, and nothing breaks.
func test_it_opens_without_a_record() -> String:
	return await _on({}, func(hub: OwnMoonHub) -> String:
		hub._process(0.0)
		return "" if hub._rock == OwnMoon.rocks()[0] and not hub.flag.is_up() else "The first rock, no flag.")


# --- The terminal --------------------------------------------------------------------------

## Runs `body(ui, seen)` with the terminal open at 09:00 of day 66, on foot at the pad.
func _terminal(moon: Dictionary, body: Callable) -> String:
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.own_moon = moon.duplicate(true)
		GameState.shuttle_licensed = true
		GameState.credits = 500
		GameState.shuttle_trips = {}
		GameState.player_places.clear()
		GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 9.0)
		var ui := ShuttleUI.new()
		var seen: Array[String] = []
		ui.change_scene = func(path: String) -> void: seen.append(path)
		_tree().root.add_child(ui)
		ui.open()
		var said: String = await body.call(ui, seen)
		ui.free()
		return said)
	GameState.shuttle_trips = trips
	CoopWalkers.out.erase(ME)
	return problem


func _said(ui: ShuttleUI) -> String:
	return "\n".join(ui._own_card.lines.get_children().filter(func(line: Node) -> bool: return line is Label and (line as Label).visible).map(func(line: Label) -> String: return line.text))


func test_the_terminal_has_a_row_from_the_day_it_is_there() -> String:
	for moon: Dictionary in [{}, { "jar": 9000 }, SIGNED.merged({ "arrives_day": 67 }, true)]:
		var problem: String = await _terminal(moon, func(ui: ShuttleUI, _seen: Array[String]) -> String:
			return "No row yet." if ui._own_card.book.is_visible_in_tree() else "")
		if problem != "":
			return "%s: %s" % [moon, problem]
	return await _terminal(SIGNED, func(ui: ShuttleUI, seen: Array[String]) -> String:
		var card: ShuttleUI.PlaceCard = ui._own_card
		if not card.book.is_visible_in_tree() or card.book.disabled or not card.title.text.contains("Crumb") or not card.book.text.contains("Crumb") \
				or card.price.text != "FREE" or not _said(ui).contains("02:00") or not _said(ui).contains("no flag on it yet") or _said(ui).contains("PLACEHOLDER"):
			return "The row has its name, its price and when one is home: '%s', '%s'." % [card.title.text, _said(ui)]
		GameState.credits = 0
		ui._refresh()
		if card.book.disabled or card.price.text != "FREE":
			return "An empty wallet does not close it: '%s'." % _said(ui)
		GameState.credits = 500
		card.book.grab_focus()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 1.5)
		ui._refresh()
		if not card.book.disabled or not _said(ui).contains("Too late") or not ui._close_button.has_focus():
			return "Late at night it is grey and says why, and a pad keeps something to steer: '%s'." % _said(ui)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 9.0)
		GameState.own_moon = SIGNED.merged({ "first_landing": LANDED })
		GameState.own_moon_changed.emit()
		if card.book.disabled or _said(ui).contains("no flag on it yet"):
			return "With the flag up the row no longer says there is none: '%s'." % _said(ui)
		card.book.pressed.emit()
		await _frames()
		if seen != [SceneSwitcher.OWN_MOON_SCENE] or ui.visible or GameState.credits != 500 or GameState.place_of(ME) != Shuttle.OWN:
			return "Pressed, it flies: %s, %d CR, %s." % [seen, GameState.credits, ui._status.text]
		return "")


func test_a_refusal_stays_on_the_terminal() -> String:
	return await _terminal(SIGNED, func(ui: ShuttleUI, seen: Array[String]) -> String:
		GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 20.0))
		ui._own_card.book.pressed.emit()
		await _frames()
		return "" if ui.visible and seen.is_empty() and ui._status.text == Shuttle.text("far_text") and GameState.credits == 500 else "'%s', %s." % [ui._status.text, seen])


## With every row there, at every text size: all of them inside the picture or a scroll away, for a pad too.
func test_the_terminal_fits_with_every_row_at_each_text_size() -> String:
	var problems: PackedStringArray = []
	for size: float in GameSettings.TEXT_SIZES:
		var said: String = await TextSize.new()._on_a_farm(size, func(holder: Node) -> String:
			GameState.shuttle_licensed = true
			GameState.credits = 0
			GameState.own_moon = SIGNED.merged({ "name": "WWWWWWWWWWWWWWWW", "arrives_day": 1 }, true)
			var ui := ShuttleUI.new()
			holder.add_child(ui)
			ui.open()
			await _frames(3)
			var problem: String = TextSize.new()._outside(ui)
			GameState.credits = 5000
			ui._refresh()
			ui._own_card.book.grab_focus()
			await _frames(3)
			var scroll := ui.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
			if problem == "" and not scroll.get_global_rect().grow(1.0).encloses(ui._own_card.book.get_global_rect()):
				problem = "the Book button is out of sight with the focus on it: %s in %s" % [ui._own_card.book.get_global_rect(), scroll.get_global_rect()]
			ui.free()
			return problem)
		if said != "":
			problems.append("%s: %s" % [size, said])
	return "\n".join(problems)
