extends RefCounted
## Slice 565: a standing stone as it runs: its own second of light, every walk on its ground, the
## shelf's quick second press, the way back to the farm, and a night spent out there.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const TEMP: String = "user://test_umbra_stone_scene.cfg"
const DAY_S: float = GameClock.DEFAULT_SECONDS_PER_DAY

var _world: RefCounted = ClaimWorld.new()
var _swaps: Array[String] = []


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `check` in the open scene of each stone, and of the flag if asked, with the farm at "blinked" and all put back after.
func _at_each(check: Callable, flag: bool = false) -> String:
	var held: Dictionary = _world._saved()
	var before: Array = [WalkAreaScene.area_id, WalkAreaScene.arrive_cell, GameClock.paused, GameSettings.path,
		ZoneDepth.arrive_at, ZoneDepth.arrive_pending, ZoneDepth.arrive_from]
	GameSettings.path = TEMP
	GameSettings.reset()
	GameClock.paused = true
	GameState.local_player_id = "player_1"
	FarmCommands.guest = false
	var why: String = ""
	for post: int in UmbraStone.ID:
		if post == UmbraSky.FLAG and not flag:
			continue
		var state: Dictionary = UmbraCase.clean()
		state["stage"] = "blinked"
		if post == UmbraSky.FLAG:
			state.merge({"stage": "timed", "flag": 0.5, "flag_pass": 3}, true)
		GameState.umbra_state = state
		GameClock.elapsed_days = _pass() - 0.1
		WalkAreaScene.area_id = UmbraStone.id_of(post)
		WalkAreaScene.arrive_cell = Vector2i(-1, -1)
		_swaps.clear()
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		scene.change_scene = func(path: String) -> void: _swaps.append(path)
		_tree().root.add_child(scene)
		await _frames()
		var got: Variant = await check.call(scene, scene.find_child("UmbraStonePlace", true, false), post)
		if is_instance_valid(scene):
			scene.free()
		CoopWalkers.forget()
		if not got is String:
			got = "The check stopped early."
		if got != "":
			why = "%s: %s" % [UmbraStone.id_of(post), got]
			break
	GameSettings.reset()
	DirAccess.remove_absolute(TEMP)
	WalkAreaScene.area_id = before[0]
	WalkAreaScene.arrive_cell = before[1]
	GameClock.paused = before[2]
	GameSettings.path = before[3]
	ZoneDepth.arrive_at = before[4]
	ZoneDepth.arrive_pending = before[5]
	ZoneDepth.arrive_from = before[6]
	_world._put_back(held)
	CoopWalkers.forget()
	return why


## The camp's middle of a pass with no storm on its day or the next.
func _pass() -> float:
	for k: int in range(7, 400):
		var days: float = UmbraSky.middle_h(k) / GameClock.HOURS_PER_DAY
		if UmbraSky.pass_of(k) == 1 and not Weather.storm_on(GameState.world_seed, int(days) + 1) \
				and not Weather.storm_on(GameState.world_seed, int(days) + 2):
			return days
	return 0.0


## What the open scene really draws at `days`: the sun, the sky, the ambient light.
func _drawn(place: UmbraStonePlace, days: float) -> Array[float]:
	GameClock.elapsed_days = days
	await _frames(2)
	var env: Environment = place._sky.environment
	return [place.sun.light_energy, env.background_energy_multiplier, env.ambient_light_energy]


func _ridge(place: UmbraStonePlace) -> float:
	return float(place.ground_mat.get_shader_parameter(&"ridge"))


## The ground alone, at the stones and at the flag.
func _at_ground(check: Callable) -> String:
	return await _at_each(check, true)


## The light is this post's own, not the camp's, and the ridge has it a second sooner.
func test_the_scene_draws_its_own_posts_pass() -> String:
	return await _at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		if place._sky != scene.get_node("Sky"):
			return "The light is not the scene's sky."
		var own: float = _pass() + UmbraSky.nearest_s(post) / DAY_S
		var apart: float = 0.0
		for seconds: float in [-16.0, -11.0, -5.0, 0.0, 5.0, 11.0, 16.0]:
			var days: float = own + seconds / DAY_S
			if UmbraPass.share(days + 1.0, post) != 1.0:
				return "The day after must be clear, or it says nothing."
			# The same hour a day later has the same Sun with nothing before it.
			var clear: Array[float] = await _drawn(place, days + 1.0)
			var now: Array[float] = await _drawn(place, days)
			var share: float = UmbraPass.share(days, post)
			apart = maxf(apart, absf(share - UmbraPass.share(days)))
			for i: int in 3:
				if absf(now[i] / clear[i] - share) > 0.005:
					return "Light %d at %s s is %.3f of a clear day's, not %.3f." % [i, seconds, now[i] / clear[i], share]
			var sooner: float = UmbraPass.share(days + 1.0 / DAY_S, post)
			if absf(_ridge(place) * share - sooner) > 0.001:
				return "The ridge at %s s has %.3f, not %.3f." % [seconds, _ridge(place) * share, sooner]
			if seconds == -11.0 and _ridge(place) > 0.99:
				return "The ridge must be darker than the ground as the shadow comes: %.3f." % _ridge(place)
			GameSettings.set_reduced_effects(true)
			await _frames(2)
			var together: float = _ridge(place)
			GameSettings.set_reduced_effects(false)
			if together != 1.0:
				return "With reduced effects the ridge dims with the ground."
		return "" if apart > 0.02 else "The camp has the same light then: nothing was tested.")


## The player's own capsule over the bent ground, there and back, from the landing to every cell.
func test_every_walk_on_the_ground() -> String:
	return await _at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		for i: int in 3:
			await _tree().physics_frame
		var body: PhobosWalker = scene.walker
		var area: WalkArea = scene.area
		var lift := func(at: Vector3) -> Vector3:
			return Vector3(at.x, UmbraStonePlace.height(Vector2(at.x, at.z), post) + 0.12, at.z)
		var todo: Array[Vector2i] = [UmbraStone.LAND]
		var reached: Dictionary[Vector2i, bool] = { UmbraStone.LAND: true }
		while not todo.is_empty():
			var cell: Vector2i = todo.pop_back()
			var a: Vector3 = lift.call(area.cell_to_world(cell))
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT]:
				var next: Vector2i = cell + step
				if reached.has(next) or area.is_solid(next):
					continue
				var b: Vector3 = lift.call(area.cell_to_world(next))
				if not body.test_move(Transform3D(Basis.IDENTITY, a), b - a) and not body.test_move(Transform3D(Basis.IDENTITY, b), a - b):
					reached[next] = true
					todo.append(next)
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				# The rover stands on its own cell: it is used from the one beside it.
				if cell != UmbraStone.ROVER and not area.is_solid(cell) and not reached.has(cell):
					return "No walk to %s." % cell
				# The drawn ground is the solid one, so this is also a check that every cell has ground.
				if not area.is_solid(cell) and not body.test_move(Transform3D(Basis.IDENTITY, lift.call(area.cell_to_world(cell))), Vector3.DOWN * 0.4):
					return "No ground under %s." % cell
		# Nobody can walk off the edge of the ground: each way out of the floor is shut.
		for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var from: Vector3 = lift.call(area.cell_to_world(UmbraStone.LAND if way != Vector2.UP else Vector2i(7, 1)))
			from.y += 0.5
			if not body.test_move(Transform3D(Basis.IDENTITY, from), Vector3(way.x, 0, way.y) * 40.0):
				return "Nothing stops a walk toward %s." % way
		var chasm: Node = scene.find_child("*hasm*", true, false)
		return "" if chasm == null else "A chasm under open ground.")


## Everything that asks for E: one line, its own words, and it fits at the biggest text.
func test_hints_name_the_nearest_and_fit() -> String:
	return await _at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		for out: bool in [false, true]:
			GameState.umbra_state["out"] = 1 << post if out else 0
			GameState.umbra_changed.emit()
			var letter: String = UmbraStone.word(post, "meter")
			for row: Array in [[UmbraStone.SHELF, UmbraStone.line("take" if out else "put").format({ "letter": letter })],
					[UmbraStone.CARD, "NOW"],
					[UmbraStone.LAND, UmbraStone.line("back")]]:
				scene.walker.position = scene.area.cell_to_world(row[0])
				scene._hint_dirty = true
				scene._toast_left = 0.0
				scene._update_hint(10.0)
				var said: String = scene._hint.text
				if not said.contains(row[1]):
					return "At %s the hint says '%s'." % [row[0], said]
				var width: float = scene._hint.get_theme_font(&"font").get_string_size(said, HORIZONTAL_ALIGNMENT_LEFT, -1,
					scene._hint.get_theme_font_size(&"font_size")).x
				if width > 1600.0 / 1.25 - 32.0:
					return "'%s' is %d wide." % [said, width]
			if place._meter.visible != out:
				return "The shelf shows the wrong thing."
		return "")


## The host has its answer in the same frame, so a double press would take the meter in again.
func test_a_quick_second_press_leaves_the_meter_out() -> String:
	return await _at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		scene.walker.position = scene.area.cell_to_world(UmbraStone.SHELF)
		CoopWalkers.area_moved(scene.area.id, scene.walker.position, 0.0, 0.0)
		for want: bool in [true, false]:
			for press: int in 4:
				scene.use_nearest()
				if press == 2:
					await _frames(1)
				if place.is_out() != want:
					return "After quick press %d the meter should be %s." % [press + 1, "out" if want else "in"]
			OS.delay_msec(UmbraPage.HOLD_MS + 20)
		return "")


## A night out there: nobody is moved at 02:00 or at dawn, and the rover still goes back to the farm,
## where the host believes the walker is out and beside it.
func test_a_night_at_the_stone_and_the_way_back() -> String:
	return await _at_each(func(scene: WalkAreaScene, _place: UmbraStonePlace, post: int) -> String:
		var who: String = GameState.local_player_id
		var room: String = UmbraStone.id_of(post)
		var parked := Transform3D(Basis.IDENTITY, Vector3(40.0, 1.0, 30.0))
		ZoneDepth.arrive_at = parked
		for hour: float in [1.99, 2.0, 2.5, 5.99, 6.0, 9.0]:
			GameClock.elapsed_days = TunnelRecall.at_hour(9 if hour < 6.0 else 10, hour)
			GameState._tick_recall()
			await _frames(2)
			if not CoopWalkers.is_in_area(who, room) or not _swaps.is_empty() or scene._leaving:
				return "Moved at %s: %s." % [hour, _swaps]
		return await _home(scene, post))


## The rover takes the host home from `scene`: beside it on the farm, and free to ride out again.
func _home(scene: WalkAreaScene, post: int) -> String:
	var who: String = GameState.local_player_id
	scene.walker.position = scene.area.cell_to_world(UmbraStone.LAND)
	CoopWalkers.area_moved(UmbraStone.id_of(post), scene.walker.position, 0.0, 0.0)
	scene.use_nearest()
	scene.use_nearest()
	if _swaps != [SceneSwitcher.FARM_SCENE]:
		return "The way back swapped to %s." % [_swaps]
	scene.free()
	await _frames(1)
	var farm: Node = (load(SceneSwitcher.FARM_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(farm)
	await _frames()
	var why: String = ""
	if not CoopWalkers.is_out_on_farm(who) or CoopWalkers.is_in_area(who):
		why = "The host doesn't believe they are out on the farm."
	elif ClaimCase.foot_of(GameState, who).distance_to(UmbraStone.stand_spot()) > 0.3:
		why = "They stand at %s." % ClaimCase.foot_of(GameState, who)
	elif not GameState.umbra_ride(post).ok:
		why = "They can't ride out again."
	farm.get_parent().remove_child(farm)
	farm.free()
	return why


func test_now_at_the_card_only() -> String:
	return await _at_each(func(scene: WalkAreaScene, place: UmbraStonePlace, post: int) -> String:
		scene.walker.position = scene.area.cell_to_world(UmbraStone.CARD)
		CoopWalkers.area_moved(scene.area.id, scene.walker.position, 0.0, 0.0)
		Controls.pad_present_override = true
		for device: Controls.Device in [Controls.Device.PAD, Controls.Device.KEY]:
			Controls.last_device = device
			await _frames()
			var hint: String = scene.nearest_target().get("hint", "")
			if hint != "[%s] %s" % [Controls.prompt(&"interact"), UmbraQuests.line("card")]:
				return "Stale Sun card prompt after switching device: " + hint
		GameClock.elapsed_days = _pass()
		scene.use_nearest()
		await _frames()
		var page := _tree().get_first_node_in_group(UmbraPage.GROUP) as UmbraPage
		if page == null or page._buttons.has("match") or place.card._wants_to_show():
			return "Card didn't yield to NOW."
		page._hold_until = 0
		page._buttons.now.pressed.emit()
		if GameState.umbra_state.now[2 * post] == UmbraCase.EMPTY:
			return "No down here."
		scene.walker.position = scene.area.cell_to_world(UmbraStone.SHELF)
		CoopWalkers.area_moved(scene.area.id, scene.walker.position, 0.0, 0.0)
		await _frames()
		return "Still timing at the shelf." if is_instance_valid(page) else "")
