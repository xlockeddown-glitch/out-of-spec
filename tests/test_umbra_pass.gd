extends RefCounted
## Slice 562: the pass on the farm. The share of light left, the light really drawn, the storm haze
## and the Sun card. The days, hours and shares below are worked out by hand, not by the code.

const DAY_S: float = 720.0
## Farm day, hour, share at the middle, 5 s before and after, 10 s before and after.
const PASSES: Array = [
	[4, 14.0, 0.6691, 0.7360, 0.8905],
	[5, 12.0, 0.6666, 0.6940, 0.8660],
	[6, 10.0, 0.6666, 0.6823, 0.8586],
	[10, 13.0, 0.6666, 0.7008, 0.8701],
	[11, 11.0, 0.6801, 0.7488, 0.8978],
]
const LIGHTS: Array[String] = ["light", "sky_energy", "ambient"]
const TEMP: String = "user://test_umbra_pass.cfg"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 4) -> void:
	for i: int in count:
		await _tree().process_frame


## The farm clock `seconds` of the card from the middle of pass `i`.
func _at(i: int, seconds: float = 0.0, days_later: int = 0) -> float:
	return GameClock.elapsed_at_hour(PASSES[i][0] + days_later, PASSES[i][1]) + seconds / DAY_S


func _hour(day: int, hour: float) -> float:
	return GameClock.elapsed_at_hour(day, hour)


## A sun and sky with the look installed as on the farm, outside the tree so no frame moves them.
func _rig() -> Dictionary:
	var scope := Node3D.new()
	var camera := Camera3D.new()
	var world := WorldEnvironment.new()
	var original := Environment.new()
	original.background_energy_multiplier = 0.9
	original.ambient_light_energy = 0.8
	original.sky = Sky.new()
	original.sky.sky_material = ProceduralSkyMaterial.new()
	world.environment = original
	scope.add_child(camera)
	scope.add_child(world)
	var sun := DayNight.new()
	scope.add_child(sun)
	sun.environment_node = world
	sun._ready()
	CuteLook.install(camera)
	return {"scope": scope, "sun": sun, "world": world, "original": original}


func _drop(rig: Dictionary) -> void:
	(rig["scope"] as Node).free()


## What the sun and the live Environment hold at `clock`.
func _drawn(sun: DayNight, world: WorldEnvironment, clock: float) -> Dictionary:
	GameClock.elapsed_days = clock
	sun._process(0.0)
	var env: Environment = world.environment
	return {"light": sun.light_energy, "sky_energy": env.background_energy_multiplier,
		"ambient": env.ambient_light_energy, "color": sun.light_color, "turn": sun.rotation_degrees}


func _of(rig: Dictionary, clock: float) -> Dictionary:
	return _drawn(rig["sun"], rig["world"], clock)


func _sky_colors(world: WorldEnvironment) -> Array:
	var sky := world.environment.sky.sky_material as ProceduralSkyMaterial
	return [sky.sky_top_color, sky.sky_horizon_color, sky.ground_bottom_color, sky.ground_horizon_color]


func test_share_gives_the_table() -> String:
	for i: int in PASSES.size():
		var row: Array = PASSES[i]
		for later: int in [0, 11, 110]:
			for sample: Array in [[0.0, row[2]], [-5.0, row[3]], [5.0, row[3]], [-10.0, row[4]], [10.0, row[4]]]:
				var got: float = UmbraPass.share(_at(i, sample[0], later))
				if absf(got - float(sample[1])) > 0.0005:
					return "Pass %d, %d days later, %s s: %.4f, not %.4f" % [i + 1, later, sample[0], got, sample[1]]
			for seconds: float in [-16.0, 16.0]:
				var clock: float = _at(i, seconds, later)
				if UmbraPass.share(clock) != 1.0 or not UmbraPass.at_card(clock).is_empty():
					return "Pass %d, %d days later, is not whole %s s from its middle" % [i + 1, later, seconds]
	for clock: float in [_hour(1, 9.0), _hour(1, 20.0), NAN, INF, -1.0]:
		if UmbraPass.share(clock) != 1.0:
			return "Clock %s must have the whole light" % clock
	return ""


func test_the_clear_span_hides_nothing() -> String:
	var count: int = 24 * int(DAY_S)
	var want := PackedFloat64Array()
	want.resize(count)
	var dimmed: int = 0
	for i: int in count:
		UmbraPass.forget_span()
		want[i] = UmbraPass.share(i / DAY_S)
		dimmed += int(want[i] < 1.0)
	if dimmed < 200:
		return "Only %d dimmed seconds in 24 days: the sweep sees no passes" % dimmed
	var order: Array = range(count)
	for way: String in ["in order", "backward", "shuffled"]:
		if way == "backward":
			order.reverse()
		elif way == "shuffled":
			seed(562)
			order.shuffle()
			randomize()
		UmbraPass.forget_span()
		for i: int in order:
			if UmbraPass.share(i / DAY_S) != want[i]:
				return "Asked %s, second %d differs from a cleared span" % [way, i]
	for i: int in PASSES.size():
		for side: float in [-1.0, 1.0]:
			UmbraPass.forget_span()
			UmbraPass.share(_at(i, side * 200.0))
			# Before the pass the span ends at it; after the pass the span begins at it.
			var edge: float = UmbraPass._clear_to if side < 0.0 else UmbraPass._clear_from
			if absf(edge - _at(i)) * DAY_S > 60.0:
				return "The span beside pass %d does not reach it" % (i + 1)
			for post: int in UmbraSky.POSTS:
				UmbraPass.forget_span()
				if UmbraPass.share(edge, post) != 1.0:
					return "Post %d is not whole where the span %s at pass %d" % [post, "ends" if side < 0.0 else "begins", i + 1]
	return ""


func test_the_drawn_light() -> String:
	var rig: Dictionary = _rig()
	var world: WorldEnvironment = rig["world"]
	var original: Environment = rig["original"]
	var problem: String = "" if world.environment != original else "The look did not install its own Environment"
	for i: int in PASSES.size():
		var plain: Dictionary = _of(rig, _hour(2, PASSES[i][1]))
		_of(rig, _at(i, -20.0))
		var sky_before: Array = _sky_colors(world)
		var dimmed: Dictionary = _of(rig, _at(i))
		for key: String in LIGHTS:
			if absf(float(dimmed[key]) / float(plain[key]) - float(PASSES[i][2])) > 0.0005:
				problem = "Pass %d: %s is %s of day 2's" % [i + 1, key, float(dimmed[key]) / float(plain[key])]
		if not (dimmed["color"] as Color).is_equal_approx(plain["color"]) or not (dimmed["turn"] as Vector3).is_equal_approx(plain["turn"]):
			problem = "Pass %d changed the sun's colour or angle" % (i + 1)
		if _sky_colors(world) != sky_before:
			problem = "Pass %d changed the sky's colours" % (i + 1)
	if not is_equal_approx(original.background_energy_multiplier, 0.9) or not is_equal_approx(original.ambient_light_energy, 0.8):
		problem = "The Environment from before the install was written to"
	_drop(rig)
	return problem


func _with_farm(check: Callable) -> String:
	GameState.new_farm()
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	_tree().root.add_child(farm)
	var problem: String = await check.call(farm)
	farm.free()
	GameState.new_farm()
	return problem


## The Environment the farm's 3D world is really drawn with.
func _used(viewport: SubViewport) -> Environment:
	var camera: Camera3D = viewport.get_camera_3d()
	if camera != null and camera.environment != null:
		return camera.environment
	return viewport.find_world_3d().environment


func test_the_farm_really_draws_it() -> String:
	return await _with_farm(func(farm: Node) -> String:
		var viewport := farm.get_node("WorldView/WorldViewport") as SubViewport
		var sun := viewport.get_node("World/Sun") as DayNight
		var seen: Array = []
		for clock: float in [_hour(2, 14.0), _at(0)]:
			GameClock.elapsed_days = clock
			sun._process(0.0)
			var env: Environment = _used(viewport)
			if env == null:
				return "The farm's world has no Environment"
			seen.append([sun.light_energy, env.background_energy_multiplier, env.ambient_light_energy])
		for i: int in 3:
			if absf(float(seen[1][i]) / float(seen[0][i]) - float(PASSES[0][2])) > 0.0005:
				return "The farm draws %s of day 2's %s" % [float(seen[1][i]) / float(seen[0][i]), LIGHTS[i]]
		var card := farm.get_node_or_null("UmbraSunCard") as UmbraSunCard
		if card == null or card._camp == null or card._camp != farm.get("_umbra_camp"):
			return "The farm did not make the Sun card for its camp"
		return "")


func test_the_ground_stays_in_daylight() -> String:
	return await _with_farm(func(farm: Node) -> String:
		var world: Node = farm.get_node("WorldView/WorldViewport/World")
		var grounds: Array = world.find_children("*", "Node3D", true, false).filter(
				func(node: Node) -> bool: return node is TerrainGround)
		if grounds.is_empty() or (grounds[0] as Node).get_node_or_null("../Sun") == null:
			return "No ground beside the sun"
		var ground := grounds[0] as TerrainGround
		var material := ShaderMaterial.new()
		for i: int in PASSES.size():
			GameClock.elapsed_days = _at(i)
			(world.get_node("Sun") as DayNight)._process(0.0)
			ground._follow_sun(material)
			if ground.night != 0.0:
				return "Pass %d turns the ground's night to %s" % [i + 1, ground.night]
		return "")


func test_a_whole_day() -> String:
	var rig: Dictionary = _rig()
	var problem: String = ""
	for tenth: int in 240:
		var hour: float = tenth / 10.0
		var plain: Dictionary = _of(rig, _hour(2, hour))
		var seen: Dictionary = _of(rig, _hour(4, hour))
		var from_middle_s: float = absf(hour - 14.0) * 30.0
		var same: bool = LIGHTS.all(func(key: String) -> bool: return is_equal_approx(seen[key], plain[key]))
		if from_middle_s >= 16.0 and not same:
			problem = "Day 4 differs from day 2 at %s" % hour
		if from_middle_s < 14.0 and not float(seen["light"]) < float(plain["light"]):
			problem = "Day 4 is not dimmed at %s" % hour
	_drop(rig)
	return problem


func test_nothing_is_left_behind() -> String:
	var rig: Dictionary = _rig()
	var problem: String = ""
	var noon: Dictionary = _of(rig, _hour(2, 12.0))
	# A pass, a sleep to the next morning, another save's earlier clock, then the pass again.
	for clock: float in [_at(1), _hour(6, 7.0), _hour(2, 9.0), _at(1)]:
		var seen: Dictionary = _of(rig, clock)
		var fresh: Dictionary = _rig()
		UmbraPass.forget_span()
		var alone: Dictionary = _of(fresh, clock)
		_drop(fresh)
		for key: String in LIGHTS:
			if seen[key] != alone[key]:
				problem = "Clock %s: %s depends on what came before" % [clock, key]
	var paused: Dictionary = _of(rig, _at(1))
	if not float(paused["light"]) < float(noon["light"]):
		problem = "The middle of pass 2 is not dimmed"
	var sun: DayNight = rig["sun"]
	var world: WorldEnvironment = rig["world"]
	for i: int in 100:
		sun._process(0.1)
		if sun.light_energy != float(paused["light"]) or world.environment.ambient_light_energy != float(paused["ambient"]):
			problem = "A paused clock must hold the light still"
	_drop(rig)
	return problem


func test_alike_for_everyone() -> String:
	var path_before: String = GameSettings.path
	GameSettings.path = TEMP
	GameSettings.reset()
	var host: Dictionary = _rig()
	var guest: Dictionary = _rig()
	var problem: String = ""
	for i: int in PASSES.size():
		for seconds: float in [0.0, 5.0]:
			var seen: Array = []
			for reduced: bool in [false, true]:
				GameSettings.set_reduced_effects(reduced)
				GameState.world_seed = 11
				seen.append(_of(host, _at(i, seconds)))
				UmbraPass.forget_span()
				GameState.world_seed = 9999
				seen.append(_of(guest, _at(i, seconds)))
			for other: Dictionary in seen:
				if other != seen[0]:
					problem = "Pass %d: the light differs with reduced effects or the seed" % (i + 1)
	_drop(host)
	_drop(guest)
	GameSettings.path = path_before
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	return problem


## What the haze and the dust hold at `clock`, after the sun has drawn it.
func _haze(rig: Dictionary, clock: float) -> Dictionary:
	_of(rig, clock)
	var look: StormLook = rig["look"]
	look._update_fog_energy()
	look._tint_dust(look._daylight_level(), 0.0)
	var env: Environment = (rig["world"] as WorldEnvironment).environment
	return {"level": env.background_energy_multiplier, "color": env.fog_light_color,
		"density": env.fog_density, "energy": env.fog_light_energy, "dust": look._dust.color}


func test_a_storm_keeps_its_colour_in_a_pass() -> String:
	var rig: Dictionary = _rig()
	var look := StormLook.new()
	look.environment_node = rig["world"]
	# The dust moves in world space, so the storm needs the tree; the sun stays out of the frames.
	_tree().root.add_child(rig["scope"])
	(rig["sun"] as DayNight).set_process(false)
	(rig["scope"] as Node).add_child(look)
	rig["look"] = look
	look.apply(true)
	var problem: String = ""
	var noon: Dictionary = _haze(rig, _hour(2, 12.0))
	var sky_before: Array = _sky_colors(rig["world"])
	var dimmed: Dictionary = _haze(rig, _at(1))
	if not (dimmed["color"] as Color).is_equal_approx(noon["color"]) or not is_equal_approx(dimmed["density"], noon["density"]):
		problem = "The pass changed the haze's colour or thickness: %s, not %s" % [dimmed["color"], noon["color"]]
	elif not float(dimmed["energy"]) < float(noon["energy"]) - 0.1:
		problem = "The pass did not dim the haze"
	elif not is_equal_approx((dimmed["dust"] as Color).h, (noon["dust"] as Color).h) or not (dimmed["dust"] as Color).v < (noon["dust"] as Color).v:
		problem = "The dust must keep its hue and lose brightness"
	elif _sky_colors(rig["world"]) != sky_before:
		problem = "The pass wrote the storm's sky colours"

	# Outside a pass, the old formulas to the last digit.
	var old := Environment.new()
	old.fog_mode = Environment.FOG_MODE_DEPTH
	for day: int in [2, 4]:
		for half_hour: int in 48:
			var hour: float = half_hour / 2.0
			if day == 4 and absf(hour - 14.0) < 1.0:
				continue
			var seen: Dictionary = _haze(rig, _hour(day, hour))
			var level: float = seen["level"]
			old.fog_light_color = StormLook.fog_color_for(level)
			old.fog_density = StormLook.fog_density_for(level)
			old.fog_light_energy = StormLook.fog_energy_for(level)
			var tint: Color = StormLook.fog_color_for(level) * lerpf(0.30, 0.85, inverse_lerp(StormLook.FOG_NIGHT_MIN, 1.0, level))
			if seen["color"] != old.fog_light_color or seen["density"] != old.fog_density \
					or seen["energy"] != old.fog_light_energy or seen["dust"] != Color(tint, StormLook.DUST_ALPHA):
				problem = "Day %d, %s: a storm without a pass changed" % [day, hour]
	look.apply(false)

	# A storm that comes or goes in the middle of a pass leaves the clear day as it was.
	var env: Environment = (rig["world"] as WorldEnvironment).environment
	var clear: Array = _fog_values(env)
	for ends_in_pass: bool in [true, false]:
		_of(rig, _hour(5, 9.0) if ends_in_pass else _at(1))
		look.apply(true)
		var after: float = _at(1) if ends_in_pass else _hour(5, 15.0)
		_haze(rig, after)
		look.apply(false)
		var left: Dictionary = _of(rig, after)
		var fresh: Dictionary = _rig()
		var alone: Dictionary = _of(fresh, after)
		_drop(fresh)
		if _fog_values(env) != clear:
			problem = "A storm in a pass left its haze behind"
		for key: String in LIGHTS:
			if left[key] != alone[key]:
				problem = "A storm in a pass left its mark on %s" % key
	_drop(rig)
	return problem


func _fog_values(env: Environment) -> Array:
	return [env.fog_enabled, env.fog_mode, env.fog_light_color, env.fog_density, env.fog_light_energy,
		env.fog_sky_affect, env.adjustment_enabled, env.adjustment_saturation]


## A built camp, a walker and a card of their own.
func _card_rig() -> Dictionary:
	var holder := Node3D.new()
	_tree().root.add_child(holder)
	var camp: UmbraCamp = UmbraCamp.build()
	holder.add_child(camp)
	var walker := Node3D.new()
	holder.add_child(walker)
	var who: Dictionary = {"walker": walker}
	var card := UmbraSunCard.new(camp, func() -> Node3D: return who["walker"])
	holder.add_child(card)
	_stand(walker, 2.9)
	return {"holder": holder, "camp": camp, "walker": walker, "who": who, "card": card}


## Puts the walker `meters` east of the Sun card, well off the ground: only the flat distance counts.
func _stand(walker: Node3D, meters: float) -> void:
	var board: Vector2 = UmbraCamp.CENTER + UmbraCamp.SUN_CARD_AT
	walker.position = Vector3(board.x + meters, 5.0, board.y)


## One step long enough to check again and to finish any fade.
func _shown(card: UmbraSunCard) -> bool:
	card._process(1.0)
	return card._panel.visible


func test_the_card() -> String:
	var path_before: String = GameSettings.path
	GameSettings.path = TEMP
	GameSettings.reset()
	# A farm where no dust is over the passes looked at.
	var seed_before: int = GameState.world_seed
	var days: Array = [2, PASSES[0][0], PASSES[2][0], PASSES[4][0]]
	while days.any(func(day: int) -> bool: return Weather.storm_on(GameState.world_seed, day)):
		GameState.world_seed += 1
	var rig: Dictionary = _card_rig()
	var problem: String = _check_card(rig)
	(rig["holder"] as Node).free()
	GameState.world_seed = seed_before
	GameSettings.path = path_before
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	return problem


func _check_card(rig: Dictionary) -> String:
	var card: UmbraSunCard = rig["card"]
	var walker: Node3D = rig["walker"]
	GameClock.elapsed_days = _hour(2, 12.0)
	if _shown(card):
		return "Seen at a closed camp"
	(rig["camp"] as UmbraCamp).set_open(true)
	if not _shown(card):
		return "Not seen 2.9 m from the card"
	_stand(walker, 3.5)
	if _shown(card):
		return "Seen 3.5 m from the card"
	_stand(walker, 0.0)
	rig["who"]["walker"] = null
	if _shown(card):
		return "Seen with no walker on foot"
	rig["who"]["walker"] = walker
	var page := Control.new()
	page.add_to_group(QuestsUI.MODAL_GROUP)
	(rig["holder"] as Node).add_child(page)
	if _shown(card):
		return "Seen while a page is open"
	# The pause page stops the farm, and the card must still give way.
	page.hide()
	_shown(card)
	page.show()
	_tree().paused = true
	var frozen: bool = not card.can_process()
	_tree().paused = false
	if frozen:
		return "The card stands still over the pause page"
	page.free()

	GameSettings.set_reduced_effects(false)
	rig["who"]["walker"] = null
	_shown(card)
	rig["who"]["walker"] = walker
	card._until_check = 0.0
	card._process(0.05)
	if not card._panel.modulate.a < 1.0:
		return "The card must fade in"
	GameSettings.set_reduced_effects(true)
	card._process(0.001)
	if card._panel.modulate.a != 1.0:
		return "With reduced effects the card comes at once"
	rig["who"]["walker"] = null
	card._until_check = 0.0
	card._process(0.001)
	if card._panel.visible:
		return "With reduced effects the card goes at once"
	rig["who"]["walker"] = walker

	for sample: Array in [[0, -1.0], [4, 1.0]]:
		for side: float in [-1.0, 1.0]:
			GameClock.elapsed_days = _at(sample[0], side * 5.0)
			_shown(card)
			var moon: Vector2 = card._picture.moon
			if not moon.is_finite() or signf(moon.x) != -side or signf(moon.y) != float(sample[1]):
				return "Pass %d, side %s: the moon stands at %s" % [int(sample[0]) + 1, side, moon]
	var dusty: int = 2
	while not Weather.storm_on(GameState.world_seed, dusty):
		dusty += 1
	for sample: Array in [[_hour(2, 12.0), "round"], [_at(0, -10.0), "bite"], [_at(2), "inside"], [_hour(2, 22.0), "night"], [_hour(dusty, 12.0), "storm"]]:
		GameClock.elapsed_days = sample[0]
		_shown(card)
		if card._line.text != card._words(sample[1]) or card._line.text == "":
			return "Wanted the '%s' line, got '%s'" % [sample[1], card._line.text]
	var digit := RegEx.create_from_string("\\d")
	var texts: Array = ["title", "round", "bite", "inside", "night", "storm"].map(func(key: String) -> String: return card._words(key))
	for label: Label in card.find_children("*", "Label", true, false):
		texts.append(label.text)
	for text: String in texts:
		if digit.search(text) != null:
			return "A number in '%s'" % text
	return ""


func _click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	_tree().root.push_input(move, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.global_position = at
	for down: bool in [true, false]:
		press.pressed = down
		_tree().root.push_input(press, true)


func test_the_card_takes_nothing() -> String:
	var rig: Dictionary = _card_rig()
	var card: UmbraSunCard = rig["card"]
	(rig["camp"] as UmbraCamp).set_open(true)
	GameClock.elapsed_days = _at(0)
	var under := CanvasLayer.new()
	var pad := Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	var clicks: Array = []
	pad.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			clicks.append(event))
	under.add_child(pad)
	(rig["holder"] as Node).add_child(under)
	_shown(card)
	await _frames()
	var problem: String = ""
	var rect: Rect2 = card._panel.get_global_rect()
	if not card._panel.visible or not rect.has_area():
		problem = "The card is not on screen"
	else:
		_click(rect.get_center())
		if clicks.is_empty():
			problem = "A click on the card did not reach what lies under it"
	for control: Control in card.find_children("*", "Control", true, false):
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE or control.focus_mode != Control.FOCUS_NONE or control.has_focus():
			problem = "%s takes the mouse or the focus" % control.get_class()
	(rig["holder"] as Node).free()
	return problem


func test_the_card_at_every_text_size() -> String:
	var root: Window = _tree().root
	var path_before: String = GameSettings.path
	var size_before: float = root.content_scale_factor
	var window_before: Vector2i = root.size
	GameSettings.path = TEMP
	DirAccess.remove_absolute(TEMP)
	GameSettings.reset()
	root.size = Vector2i(1536, 864)
	var problem: String = await _with_farm(_check_sizes)
	root.size = window_before
	root.content_scale_factor = size_before
	GameSettings.path = path_before
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	return problem


func _check_sizes(farm: Node) -> String:
	var card := farm.get_node("UmbraSunCard") as UmbraSunCard
	var walker := Node3D.new()
	farm.get_node("WorldView/WorldViewport/World").add_child(walker)
	_stand(walker, 0.0)
	card._own_walker = func() -> Node3D: return walker
	(farm.get("_umbra_camp") as UmbraCamp).set_open(true)
	var phone := farm.get_node("HUDLayer/FieldPhoneHUD") as Control
	var hint := farm.get_node("HUDLayer/HoverHint") as Label
	for size: float in [1.0, 1.15, 1.25]:
		GameSettings.set_text_size(size)
		# The longest line, and the other three in turn.
		for clock: float in [_at(2), _at(0), _hour(2, 12.0), _hour(2, 22.0)]:
			GameClock.elapsed_days = clock
			_shown(card)
			await _frames()
			_shown(card)
			await _frames(2)
			if not card._panel.visible:
				return "At %s the card is not shown" % size
			var rect: Rect2 = card._panel.get_global_rect()
			if not card._panel.get_viewport_rect().grow(0.5).encloses(rect):
				return "At %s the card at %s leaves the screen" % [size, rect]
			if card._line.get_line_count() != 1:
				return "At %s '%s' wraps, so the card would jump in the middle of a pass" % [size, card._line.text]
			for label: Label in card.find_children("*", "Label", true, false):
				if label.get_visible_line_count() < label.get_line_count():
					return "At %s '%s' is cut" % [size, label.text]
				var font: Font = label.get_theme_font(&"font")
				for word: String in label.text.split(" "):
					var wide: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size(&"font_size")).x
					if wide > label.size.x:
						return "At %s the word '%s' is cut" % [size, word]
			if rect.intersects(phone.get_global_rect()):
				return "At %s the card lies over the field phone" % size
			# The hint line grows upward from the foot, here with three lines.
			hint.text = "A hint line\nof three\nlines"
			var hint_rect: Rect2 = hint.get_global_rect()
			var tall: float = hint.get_combined_minimum_size().y
			if rect.intersects(Rect2(hint_rect.position.x, hint_rect.end.y - tall, maxf(hint_rect.size.x, 1.0), tall)):
				return "At %s the card lies over the hint line" % size
	return ""


func test_the_card_yields_to_a_signal_up_and_left() -> String:
	var rig: Dictionary = _card_rig()
	var card: UmbraSunCard = rig.card
	rig.camp.set_open(true)
	var camera := Camera3D.new()
	rig.holder.add_child(camera)
	var pings: PingMarkers = PingMarkers.make(ZonePresence.FARM, 0, camera, Callable())
	rig.holder.add_child(pings)
	card.pings = pings
	await _frames()
	var mark: PingMarkers.Mark = pings._build(GameState.local_player_id, {"made": 1, "kind": CoopPing.HERE})
	pings._shown[GameState.local_player_id] = mark
	var view: Rect2 = pings.view_rect()
	var clear: bool = _shown(card)
	pings._point(mark, camera.project_position(-view.size, 10.0))
	var hidden: bool = mark.arrow.visible and not _shown(card)
	mark.arrow.hide()
	var back: bool = _shown(card)
	rig.holder.free()
	return "" if clear and hidden and back else "The Sun card should give way only while the arrow is there."
