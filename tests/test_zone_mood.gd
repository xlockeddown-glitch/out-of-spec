extends RefCounted
## Moods of the Colony Mine's floors (ZoneMood): worked out the same by every player, never the same
## two days running, light at depth 1, never a status colour, gentle, and quieter with reduced effects.

const SEEDS: Array[int] = [1, 357, 424242]
const DAYS: int = 60


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _free(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func _keep() -> Dictionary:
	return {
		"rover_zone": GameState.rover_zone, "rover_lent": GameState.rover_lent,
		"rover_lights": GameState.rover_lights, "rover_depth": GameState.rover_depth,
		"world_seed": GameState.world_seed, "zone": ZoneDepth.local_zone,
		"depth": ZoneDepth.local_depth, "layout": ZoneDepth.local_layout,
	}


func _put_back(kept: Dictionary) -> void:
	for key: String in ["rover_zone", "rover_lent", "rover_lights", "rover_depth", "world_seed"]:
		GameState.set(key, kept[key])
	ZoneDepth.local_zone = kept["zone"]
	ZoneDepth.local_depth = kept["depth"]
	ZoneDepth.local_layout = kept["layout"]


## Every key in `data`, however deep.
func _all_keys(data: Variant, at: String = "") -> Array[String]:
	var out: Array[String] = []
	if data is Dictionary:
		for key: Variant in data:
			out.append(at + str(key))
			out.append_array(_all_keys(data[key], at + str(key) + "/"))
	return out


## A seed whose `depth` has (or has not) a mood today.
func _seed_with(depth: int, moody: bool) -> int:
	for world_seed: int in range(1, 200):
		if (ZoneMood.pick(MineDepth.ZONE, world_seed, depth, GameClock.get_day_index()) != &"") == moody:
			return world_seed
	return -1


func _mine(world_seed: int, depth: int) -> ColonyMine:
	GameState.world_seed = world_seed
	GameState.rover_zone = MineDepth.ZONE
	GameState.rover_lent = true
	GameState.rover_lights = true
	GameState.rover_depth = depth
	ZoneDepth.local_zone = MineDepth.ZONE
	ZoneDepth.local_depth = depth
	ZoneDepth.local_layout = MineDepth.layout(world_seed, depth, GameClock.get_day_index())
	var scene := (load("res://scenes/colony_mine.tscn") as PackedScene).instantiate() as ColonyMine
	_root().add_child(scene)
	return scene


func _mood_of(scene: Node) -> ZoneMood:
	return scene.get_node_or_null("WorldView/WorldViewport/World/IsoCamera/ZoneMood") as ZoneMood


func _setting(mood: ZoneMood, uniform: StringName) -> Variant:
	return (mood.material_override as ShaderMaterial).get_shader_parameter(uniform)


func test_every_mood_turns_up_and_some_floors_stay_plain() -> String:
	var seen: Dictionary = {}
	var floors: int = 0
	for world_seed: int in SEEDS:
		for depth: int in range(2, MineDepth.MAX_DEPTH + 1):
			for day: int in DAYS:
				var mood: StringName = ZoneMood.pick(MineDepth.ZONE, world_seed, depth, day)
				seen[mood] = int(seen.get(mood, 0)) + 1
				floors += 1
	for kind: StringName in ZoneMood.KINDS:
		if not seen.has(kind):
			return "mood %s never turns up" % kind
	var plain: float = float(seen.get(&"", 0)) / floors
	return "" if plain > 0.3 and plain < 0.5 else "%.2f of the floors are plain, not about 0.4" % plain


func test_a_mood_is_not_next_door_or_back_tomorrow() -> String:
	for world_seed: int in SEEDS:
		for day: int in DAYS:
			var today: Dictionary = {}
			for depth: int in range(2, MineDepth.MAX_DEPTH + 1):
				var mood: StringName = ZoneMood.pick(MineDepth.ZONE, world_seed, depth, day)
				if mood == &"":
					continue
				if today.has(mood):
					return "seed %d day %d: depths %d and %d are both %s" % [world_seed, day, today[mood], depth, mood]
				today[mood] = depth
				if ZoneMood.pick(MineDepth.ZONE, world_seed, depth, day + 1) == mood:
					return "seed %d depth %d: %s on days %d and %d" % [world_seed, depth, mood, day, day + 1]
	return ""


func test_a_floor_plan_does_not_always_bring_the_same_mood() -> String:
	for world_seed: int in SEEDS:
		for depth: int in range(2, MineDepth.MAX_DEPTH + 1):
			var seen: Dictionary = {}
			for day: int in range(1, 200):
				var mood: StringName = ZoneMood.pick(MineDepth.ZONE, world_seed, depth, day)
				if mood != &"":
					(seen.get_or_add(MinePlans.plan_index(world_seed, depth, day), {}) as Dictionary)[mood] = true
			for plan: int in MinePlans.PLANS.size():
				if (seen.get(plan, {}) as Dictionary).size() < 4:
					return "seed %d depth %d: plan %d only ever has the moods %s" % [world_seed, depth, plan, seen.get(plan, {}).keys()]
	return ""


func test_the_clock_never_jumps() -> String:
	var camera := Camera3D.new()
	_root().add_child(camera)
	var mood: ZoneMood = ZoneMood.add_to(camera, ZoneMood.SMOKY, 3, null)
	mood.set_reduced_effects(false)
	var problem: String = ""
	for turn: int in [1, 2]:
		mood._clock = ZoneMood.CLOCK_S * turn - 0.05
		mood._process(0.0)
		var before: float = _setting(mood, &"clock")
		mood._process(0.1)
		if absf(float(_setting(mood, &"clock")) - before) > 0.11:
			problem = "the smoke jumps after %d hours" % turn
	_free(camera)
	return problem


func test_a_taken_find_loses_its_clear_spot() -> String:
	var kept: Dictionary = _keep()
	var taken: Dictionary = GameState.finds_taken
	var scene: ColonyMine = _mine(_seed_with(4, true), 4)
	var mood: ZoneMood = _mood_of(scene)
	var before: int = _setting(mood, &"spot_count")
	var find_id: String = ZoneDepth.local_layout["finds"][0]["id"]
	GameState.finds_taken = ZoneDepth.with_taken(taken, MineDepth.ZONE, GameClock.get_day_index(), find_id)
	GameState.finds_changed.emit()
	var after: int = _setting(mood, &"spot_count")
	_free(scene)
	GameState.finds_taken = taken
	_put_back(kept)
	return "" if after == before - 1 else "%d clear spots before the find was taken, %d after" % [before, after]


func test_depth_1_has_a_light_mood_now_and_then_and_the_yard_none() -> String:
	var moody: int = 0
	for world_seed: int in SEEDS:
		for day: int in DAYS:
			if ZoneMood.pick(MineDepth.ZONE, world_seed, 0, day) != &"":
				return "the yard got a mood"
			var mood: StringName = ZoneMood.pick(MineDepth.ZONE, world_seed, 1, day)
			if mood != &"":
				moody += 1
				if not mood in [ZoneMood.DUSTY, ZoneMood.GLITTER, ZoneMood.DAMP]:
					return "depth 1 got the heavy mood %s" % mood
	var share: float = float(moody) / (SEEDS.size() * DAYS)
	return "" if share > 0.1 and share < 0.45 else "depth 1 has a mood on %.2f of its days" % share


func test_host_and_guest_see_the_same_mood_and_nothing_is_saved() -> String:
	var kept: Dictionary = _keep()
	var problem: String = ""
	var world_seed: int = _seed_with(4, true)
	var expected: StringName = ZoneMood.pick(MineDepth.ZONE, world_seed, 4, GameClock.get_day_index())
	var keys: Array[String] = _all_keys(SaveGame.snapshot())
	# Everything a guest does not share with the host is different here: chance and who they are.
	var own_id: String = GameState.local_player_id
	for who: String in [own_id, "somebody_else"]:
		seed(hash(who))
		GameState.local_player_id = who
		var scene: ColonyMine = _mine(world_seed, 4)
		var mood: ZoneMood = _mood_of(scene)
		if mood == null or mood.mood != expected:
			problem = "%s sees %s, not %s" % [who, mood.mood if mood != null else &"nothing", expected]
		_free(scene)
	GameState.local_player_id = own_id
	if problem == "" and (_all_keys(SaveGame.snapshot()) != keys or ZoneMood.line_for(expected) in JSON.stringify(SaveGame.snapshot())):
		problem = "the mood got into the save"
	_put_back(kept)
	return problem


func test_the_arrival_line_is_the_last_thing_on_the_phone() -> String:
	var kept: Dictionary = _keep()
	var problem: String = ""
	var world_seed: int = _seed_with(3, true)
	var scene: ColonyMine = _mine(world_seed, 3)
	var lines: PackedStringArray = scene._hud._log_lines
	var line: String = PlayerText.glue(PlayerText.clean(ZoneMood.line_for(_mood_of(scene).mood)))
	if lines.is_empty() or lines[-1] != line:
		problem = "the phone ends with '%s', not the mood's line" % ("" if lines.is_empty() else lines[-1])
	_free(scene)
	scene = _mine(_seed_with(3, false), 3)
	if problem == "" and _mood_of(scene) != null:
		problem = "a plain floor has a mood over it"
	if problem == "" and not scene._hud._log_lines.is_empty() and scene._hud._log_lines[-1].begins_with("MINE OFFICE"):
		problem = "a plain floor has a mood's line"
	_free(scene)
	_put_back(kept)
	if problem == "":
		var said: Dictionary = {}
		for kind: StringName in ZoneMood.KINDS:
			if ZoneMood.line_for(kind) == "" or said.has(ZoneMood.line_for(kind)):
				return "%s has no line of its own" % kind
			said[ZoneMood.line_for(kind)] = true
		if ZoneMood.line_for(&"") != "":
			return "a plain floor has a line"
	return problem


func test_everything_that_matters_is_kept_clear() -> String:
	var kept: Dictionary = _keep()
	var problem: String = ""
	var with_air: int = 0
	for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
		var scene: ColonyMine = _mine(_seed_with(depth, true), depth)
		var mood: ZoneMood = _mood_of(scene)
		var spots: PackedVector4Array = _setting(mood, &"spots")
		var count: int = _setting(mood, &"spot_count")
		var data: Dictionary = ZoneDepth.local_layout
		var wanted: Array[Vector3] = [ZoneDepth.ascent_position()]
		if ZoneDepth.has_way_down(depth):
			wanted.append(ZoneDepth.descent_position(depth))
		if ZoneDepth.is_lift_depth(depth, MineDepth.ZONE):
			wanted.append(ZoneDepth.lift_position(depth))
		for list: String in ["finds", "rockfalls", "charges"]:
			for thing: Dictionary in data.get(list, []):
				wanted.append(TunnelRock.at_in(data["grid"], thing["cell"]))
		if not (data["bad_air"] as Dictionary).is_empty():
			with_air += 1
			wanted.append(TunnelRock.at_in(data["grid"], data["bad_air"]["cell"]))
		for place: Vector3 in wanted:
			var clear: bool = false
			for i: int in count:
				clear = clear or Vector2(spots[i].x - place.x, spots[i].z - place.z).length() < 0.1
			if not clear and problem == "":
				problem = "depth %d: nothing keeps %s clear" % [depth, place]
		# Nobody walks in the mine yet, so a stand-in shows that a player on foot is in the clear too.
		if problem == "":
			var on_foot := Node3D.new()
			scene.add_child(on_foot)
			var person := Node3D.new()
			on_foot.add_child(person)
			person.global_position = Vector3(3.0, 0.0, -6.0)
			mood.people = on_foot
			mood._process(0.0)
			var people: PackedVector4Array = _setting(mood, &"people")
			if int(_setting(mood, &"people_count")) != 1 or not is_equal_approx(people[0].z, -6.0):
				problem = "depth %d: a player on foot is not kept clear" % depth
			person.free()
			mood._process(0.0)
			if problem == "" and int(_setting(mood, &"people_count")) != 0:
				problem = "a player who left still has a clear spot"
		_free(scene)
	_put_back(kept)
	if problem == "" and with_air == 0:
		problem = "no floor here had bad air"
	return problem


func test_reduced_effects_stills_and_thins_every_mood() -> String:
	var old_path: String = GameSettings.path
	GameSettings.path = "user://test_zone_mood_settings.cfg"
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.reset()
	var camera := Camera3D.new()
	_root().add_child(camera)
	var problem: String = ""
	for kind: StringName in ZoneMood.KINDS:
		var mood: ZoneMood = ZoneMood.add_to(camera, kind, 4, null)
		mood._process(0.5)
		var full: float = _setting(mood, &"strength")
		if is_zero_approx(_setting(mood, &"clock")) or is_zero_approx(_setting(mood, &"grain")):
			problem = "%s does not move with full effects" % kind
		GameSettings.set_reduced_effects(true)
		var at: float = _setting(mood, &"clock")
		mood._process(0.7)
		var calm: Array = [_setting(mood, &"strength"), _setting(mood, &"grain"), _setting(mood, &"clock"), _setting(mood, &"lamp")]
		if float(calm[0]) >= full or calm[1] != 0.0 or calm[2] != at or calm[3] != 1.0:
			problem = "%s with reduced effects: strength, grain, clock, lamp are %s" % [kind, calm]
		mood.free()
		# Arriving with the setting already on.
		mood = ZoneMood.add_to(camera, kind, 4, null)
		mood._process(0.7)
		if _setting(mood, &"grain") != 0.0 or _setting(mood, &"clock") != 0.0 or float(_setting(mood, &"strength")) >= full:
			problem = "%s ignores reduced effects on arrival" % kind
		mood.free()
		GameSettings.set_reduced_effects(false)
	_free(camera)
	DirAccess.remove_absolute(GameSettings.path)
	GameSettings.path = old_path
	GameSettings.reset()
	return problem


## Counted as turns of the brightness, up or down, in any one second.
func test_flicker_is_slow_and_gentle() -> String:
	const STEP: float = 0.01
	var turns: Array[float] = []
	var rising: bool = ZoneMood.flicker_at(STEP) > ZoneMood.flicker_at(0.0)
	var low: float = 1.0
	for i: int in range(1, 60000):
		var now: float = ZoneMood.flicker_at(i * STEP)
		var next: float = ZoneMood.flicker_at((i + 1) * STEP)
		low = minf(low, now)
		if now < 0.0 or now > 1.0:
			return "lamp brightness %f is outside 0 to 1" % now
		if absf(next - now) > 0.03:
			return "the lamps jump by %f in a hundredth of a second" % absf(next - now)
		if (next > now) != rising:
			rising = not rising
			turns.append(i * STEP)
			if turns.size() > 3 and turns[-1] - turns[-4] < 1.0:
				return "more than three changes in a second at %.1f s" % turns[-1]
	if low > 0.6:
		return "the lamps never dim, so they do not flicker"
	# The clock starts again every hour: that must not show.
	return "" if absf(ZoneMood.flicker_at(3600.0) - ZoneMood.flicker_at(0.0)) < 0.01 else "the lamps jump when the clock starts again"


func test_a_mood_adds_one_picture_and_no_lights() -> String:
	var kept: Dictionary = _keep()
	var problem: String = ""
	var camera := Camera3D.new()
	_root().add_child(camera)
	for kind: StringName in ZoneMood.KINDS:
		var mood: ZoneMood = ZoneMood.add_to(camera, kind, 6, null)
		if mood.get_child_count() != 0 or mood.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			problem = "%s adds more than one picture" % kind
		if (mood.material_override as ShaderMaterial).render_priority >= 0:
			problem = "%s is drawn over the labels" % kind
		mood.free()
	if ZoneMood.add_to(camera, &"", 6, null) != null or ZoneMood.add_to(camera, &"nonsense", 6, null) != null or camera.get_child_count() != 0:
		problem = "a plain floor still got a picture"
	_free(camera)
	var lights: Array[int] = []
	for moody: bool in [true, false]:
		var scene: ColonyMine = _mine(_seed_with(5, moody), 5)
		lights.append(scene.find_children("*", "Light3D", true, false).size())
		_free(scene)
	if problem == "" and lights[0] != lights[1]:
		problem = "a floor with a mood has %d lights, a plain one %d" % lights
	_put_back(kept)
	return problem


## Reads the shader's own colours: teal, amber, red and the bad air's yellow green mean something here.
func test_no_mood_uses_a_status_colour() -> String:
	var code: String = (load("res://assets/shaders/zone_mood.gdshader") as Shader).code
	var find := RegEx.create_from_string("vec3\\((0?\\.\\d+|1\\.0|0\\.0), (0?\\.\\d+|1\\.0|0\\.0), (0?\\.\\d+|1\\.0|0\\.0)\\)")
	var body: String = code.substr(code.find("vec3 tint"))
	var found: Array[RegExMatch] = find.search_all(body)
	if found.size() < 8:
		return "only %d colours found in the shader" % found.size()
	for hit: RegExMatch in found:
		var color := Color(float(hit.get_string(1)), float(hit.get_string(2)), float(hit.get_string(3))).linear_to_srgb()
		var hue: float = color.h * 360.0
		if color.v < 0.2:
			continue  # near black
		if color.s > 0.45 or (hue > 45.0 and hue < 200.0 and color.s > 0.12):
			return "%s (hue %d, saturation %.2f) is too close to a status colour" % [hit.get_string(), hue, color.s]
	return ""
