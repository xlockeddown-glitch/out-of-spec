extends RefCounted
## Slice 1062: pages that open only in their story, each at a real stage of it, can be read and
## pressed in a phone-sized window (844 x 390).

const Phone := preload("res://tests/test_phone_readable.gd")
const World := preload("res://tests/test_claim_world.gd")
const Chart := preload("res://tests/test_river_bottles_chart.gd")
const Homes := preload("res://tests/test_burrow_homes.gd")
const Visits := preload("res://tests/test_burrow_visits.gd")
const Play := preload("res://tests/test_play_it_back.gd")
const Crockery := preload("res://tests/test_crockery_tray.gd")
const Ride := preload("res://tests/test_elevator_ride_ui.gd")
const Robots := preload("res://tests/test_robots_ui.gd")
const Moon := preload("res://tests/test_own_moon_ui.gd")
const Photo := preload("res://tests/test_photo_mode.gd")
const Dark := preload("res://tests/test_umbra_dark.gd")
const Hard := preload("res://tests/test_hardness_tester_ui.gd")
const Gem := preload("res://tests/test_gem_cutting_ui.gd")
const Glass := preload("res://tests/test_refractometer.gd")
const Pucker := preload("res://tests/test_pucker_bench_ui.gd")
const Case := preload("res://tests/test_hygrometer_ui.gd")
const KitePage := preload("res://scripts/ui/kite_ui.gd")
const KiteView := preload("res://scripts/world/kite_view.gd")
const Glow := preload("res://scripts/quest/glow_quest.gd")

## Pages with words that they paint themselves, which `_wrong` cannot measure.
const PAINTED: Array[String] = ["hardness", "gem", "refractometer", "glow", "chimes"]

var _phone := Phone.new()


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


## Shows `page` for a moment, then says what is too small on it or off the screen.
func _look(page: Node, zoom: PhoneZoom, called: String) -> String:
	var until: int = Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < until:
		await _phone._frames(1)
	await _phone._frames(16)
	if not is_instance_valid(page) or not page.is_inside_tree():
		return "%s: it closed" % called
	var wrong: String = await _phone._wrong([page], zoom)
	if called.get_slice("_", 0) in PAINTED and not _root().get_tree().get_nodes_in_group(PhoneZoom.DRAWN).any(page.is_ancestor_of):
		wrong += " its painted words are as small as on a larger window"
	return "" if wrong == "" else "%s: %s" % [called, wrong]


func _bottle(zoom: PhoneZoom) -> String:
	return await Chart.new()._chart_run(func(_world: Object, _farm: Node, chart: Node, _said: Array[String]) -> String:
		chart.open()
		return await _look(chart, zoom, "bottle"))


func _burrow_last(zoom: PhoneZoom) -> String:
	var steps: Array[Dictionary] = []
	Homes.new()._with_farm(func(farm: Node, _walkers: Node) -> String:
		farm.burrow_end_state = Visits.new()._signed()
		steps.assign(BurrowVisits.last_steps(farm))
		return "")
	var said: String = ""
	# The first step is only said, a later one has three answers.
	for i: int in steps.size():
		if i == 0 or steps[i].has("answers"):
			var page := BurrowLastUi.new()
			page.steps = steps.slice(i)
			_root().add_child(page)
			said += await _look(page, zoom, "burrow_last%d" % i)
			page.free()
			if i > 0:
				break
	return said


func _chimes(zoom: PhoneZoom) -> String:
	return await Play.Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		return await _look(Play.new()._open(hub), zoom, "chimes"))


func _crockery(zoom: PhoneZoom) -> String:
	var world := World.new()
	var saved := world._saved()
	GameState.set_world_seed(384)
	var farm: Node = await world._open_farm()
	var page := CrockeryUI.new()
	farm.add_child(page)
	page.set_process(false)  # nobody stands at the table
	var said: String = await _look(page, zoom, "crockery")
	page.free()
	page = Crockery.new()._last_piece(farm)
	page.set_process(false)
	page.attempt()
	said += await _look(page, zoom, "crockery_done")
	if is_instance_valid(page):
		page.free()
	world._end_farm(farm)
	world._put_back(saved)
	return said


func _elevator(zoom: PhoneZoom) -> String:
	var ride := Ride.new()
	return await ride._in_car(func(scene: WalkAreaScene) -> String:
		var page: ElevatorCarUI = await ride._lever(scene)
		return await _look(page, zoom, "elevator"))


func _jig(zoom: PhoneZoom) -> String:
	var panel: RefCounted = Robots.new()
	var kept: Dictionary = SaveGame.snapshot()
	var held: Dictionary = panel._globals()
	var said: String = panel._make_released_robot()
	var ui: RobotsUI = null
	if said == "":
		for id: String in GameState.robot_sensor_ids("TR-1") + GameState.standard_ids():
			GameState.get_sensor(id).error = 0.0
		panel._set_skill("robotics", 15)
		panel._set_skill("calibration", 10)
		GameState.get_sensor("rover_tire_pressure").error = 0.4 * GameState.get_sensor("rover_tire_pressure").mpe
		said = GameState.add_robot_calibrate_card("TR-1", "rover_tire_pressure")
		GameState.robot_cards("TR-1")[0]["ask"] = true
	if said == "":
		said = JigProposal.read(GameState, "TR-1", "rover_tire_pressure", "player_1")
	if said == "":
		ui = panel._open_ui(true)
		said = await _look(ui, zoom, "jig")
		if said == "" and ui.find_children("*", "PanelContainer", true, false).all(func(it: Node) -> bool: return not it is JigCardUI):
			said = "jig: no card"
	if ui != null:
		ui.free()
	panel._put_back(held)
	SaveGame.restore(kept)
	return said


func _kite(zoom: PhoneZoom) -> String:
	var page: CanvasLayer = KitePage.new()
	var view: Node3D = KiteView.new()
	page.view = view
	_root().add_child(page)
	page.set_process(false)  # nobody stands at the rack
	var said: String = await _look(page, zoom, "kite")
	page.free()
	view.rack.free()
	view.ribbon.free()
	view.free()
	return said


func _own_moon(zoom: PhoneZoom) -> String:
	var card := OwnMoonCard.new()
	_root().add_child(card)
	card.show_for(Moon.SIGNED)
	var said: String = await _look(card, zoom, "own_moon")
	card.free()
	return said


func _photo(zoom: PhoneZoom) -> String:
	var photo := Photo.new()
	return await photo._in_scene(Photo.FARM, func(scene: Node) -> String:
		var mode: PhotoMode = PhotoMode.open_from(photo._menu(scene))
		if mode == null:
			return "photo: it did not open"
		var said: String = await _look(mode, zoom, "photo_frame")
		var bar: Rect2 = mode._bar.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, mode._bar.size)
		if _root().get_visible_rect().size.y - bar.end.y > 30.0:
			said += " photo: the bar stands over the picture, %d units above the bottom" % int(_root().get_visible_rect().size.y - bar.end.y)
		mode._show_page(PhotoMode.Page.ALBUM)
		said += await _look(mode, zoom, "photo_album")
		mode._show_kept(ImageTexture.create_from_image(photo._image(Vector2i(1200, 800))), "")
		said += await _look(mode, zoom, "photo_card")
		mode.close()
		return said)


func _two_screens(zoom: PhoneZoom) -> String:
	var page := TwoScreensUI.new()
	_root().add_child(page)
	page.ask("Press a button on the controller that the second player will use.")
	var said: String = await _look(page, zoom, "two_screens")
	page.free()
	return said


func _umbra_dark(zoom: PhoneZoom) -> String:
	var dark := Dark.new()
	return await dark._at_offer(func(room: WalkAreaScene) -> String:
		return await _look(room.ledge.performance.panel, zoom, "umbra_dark"))


func _umbra_ride(zoom: PhoneZoom) -> String:
	var world := World.new()
	var saved: Dictionary = world._saved()
	var state: Dictionary = UmbraCase.clean()
	state["stage"] = "blinked"
	state["out"] = 1 << UmbraSky.EAST
	var held: Dictionary = GameState.umbra_state
	GameState.umbra_state = state
	await world._stand(UmbraStone.stand_spot())
	var said: String = "umbra_ride: it did not open"
	if UmbraRideUI.open_for(_root(), func(_post: int) -> void: pass):
		var page: Node = _root().get_tree().get_first_node_in_group(UmbraPage.GROUP)
		said = await _look(page, zoom, "umbra_ride")
		page.free()
	world._put_back(saved)
	GameState.umbra_state = held
	return said


func _hardness(zoom: PhoneZoom) -> String:
	var hard := Hard.new()
	return await hard._run(func() -> String:
		hard._start()
		hard._raise()
		return await _look(hard._page, zoom, "hardness"))


func _gem(zoom: PhoneZoom) -> String:
	var gem := Gem.new()
	var said: String = ""
	var stones: Array = [gem._stone("ruby"), gem._ready_stone("ruby"), gem._ready_stone("ruby", {"cut_tenths": 18, "cut_grade": 90})]
	for i: int in stones.size():
		said += await gem._page([stones[i]], func(page: GemCuttingUI, root: Window) -> String:
			return await _look(page, zoom, "gem%d" % i) if root.size == Phone.PHONE else "")
	return said


func _refractometer(zoom: PhoneZoom) -> String:
	var glass := Glass.new()
	return await glass._screens(func(root: Window, who: String, device: String) -> String:
		if root.size != Phone.PHONE or device != "keyboard":
			return ""
		GameState.gem_state = {who: {"stones": [glass._stone("ruby")]}}
		var page: RefractometerUI = glass._open()
		if page == null:
			return "refractometer: it did not open"
		var said: String = await _look(page, zoom, "refractometer")
		page.free()
		return said)


func _pucker(zoom: PhoneZoom) -> String:
	var pucker := Pucker.new()
	var said: Array[String] = [""]
	var other: String = await pucker._run(func() -> void:
		pucker._open_opening_quest()
		for mark: String in ["fished", "jars"]:
			pucker._at(mark)
			pucker._open()
			said[0] += await _look(pucker._screen, zoom, "pucker_" + mark))
	return said[0] + other


func _hygrometer(zoom: PhoneZoom) -> String:
	var case := Case.new()
	var said: Array[String] = [""]
	var other: String = await case._run(func() -> void:
		GameState.hygro_state.opened = true
		for page: String in HygrometerCaseUI.PAGES:
			case._screen.page = page
			case._screen._refresh()
			said[0] += await _look(case._screen, zoom, "hygrometer_" + page))
	return said[0] + other


func _glow(zoom: PhoneZoom) -> String:
	var held: Dictionary = GameState.side_state.duplicate(true)
	GameState.side_state[Glow.ID] = SideCase.EMPTY.merged({"stage": "halved", "found": Glow.READINGS | Glow.HINT, "value": 12.0}, true)
	var yard := Node.new()
	_root().add_child(yard)
	Glow.open(yard, true)
	var said: String = await _look(yard.get_child(-1), zoom, "glow")
	yard.free()
	GameState.side_state = held
	return said


func test_story_pages_can_be_read_and_pressed() -> String:
	var openers: Dictionary[String, Callable] = {"bottle": _bottle, "burrow_last": _burrow_last, "chimes": _chimes, "crockery": _crockery,
		"elevator": _elevator, "jig": _jig, "kite": _kite, "own_moon": _own_moon, "photo": _photo, "two_screens": _two_screens,
		"umbra_dark": _umbra_dark, "umbra_ride": _umbra_ride, "hardness": _hardness, "gem": _gem, "refractometer": _refractometer,
		"pucker": _pucker, "hygrometer": _hygrometer, "glow": _glow}
	var said: PackedStringArray = []
	for called: String in openers:
		var wrong: Variant = await _phone._on_a_phone(openers[called])
		if not wrong is String or wrong != "":
			said.append(str(wrong))
	return "\n".join(said)
