extends RefCounted
## The town of Ta-Dah (HullabalooHub): everything in it can be walked up to and used with a pad, Bunting turns
## and talks, the ink comes and goes with the place, and the words fit. The rules are in test_hullabaloo_trip.gd.

const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Wide: GDScript = preload("res://tests/test_wide_screens.gd")
const Comic: GDScript = preload("res://tests/test_comic_look.gd")
const ME: String = "player_1"
const FRIEND: String = "player_2"
const HOUR: float = 1.0 / 24.0
const CELL_M: float = 0.5


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 2) -> void:
	for i: int in count:
		await _tree().process_frame


## Runs `body(hub, left)` with this player's trip on; `left` lists the scenes it wanted to go to.
func _on(body: Callable, trip: bool = true) -> String:
	var picking: bool = _tree().root.physics_object_picking
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var tethered: bool = PhobosWalker.tethered
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 10.0)
		GameState.shuttle_trips = {}
		GameState.player_places.erase(ME)
		if trip:
			GameState.shuttle_trips = { ME: { "moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 6.0 * HOUR } }
			GameState.player_places[ME] = [Shuttle.HULLABALOO, 0]
		var hub := (load(SceneSwitcher.HULLABALOO_SCENE) as PackedScene).instantiate() as HullabalooHub
		var left: Array[String] = []
		hub.change_scene = func(path: String) -> void: left.append(path)
		_tree().root.add_child(hub)
		var said: Variant = await body.call(hub, left)
		hub.free()
		return said if said is String else "The check did not finish.")
	GameState.shuttle_trips = trips
	GameState.player_places.erase(ME)
	CoopWalkers.out.erase(ME)
	PhobosWalker.tethered = tethered
	_tree().root.physics_object_picking = picking
	return problem


## Every half meter of town one can walk to from the shuttle, as Vector2(right, away) -> true.
func _walkable(hub: HullabalooHub, footnotes: bool = false) -> Dictionary[Vector2, bool]:
	await _tree().physics_frame
	await _tree().physics_frame
	var space: PhysicsDirectSpaceState3D = hub.get_world_3d().direct_space_state
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.4
	ask.shape = ball
	ask.exclude = [hub.walker.get_rid()]
	var start: Vector2 = (HullabalooHub.ARRIVE_FLAT / CELL_M).round() * CELL_M
	var seen: Dictionary[Vector2, bool] = { start: true }
	var open: Array[Vector2] = [start]
	while not open.is_empty():
		var at: Vector2 = open.pop_back()
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var next: Vector2 = at + way * CELL_M
			if seen.has(next) or (next.length() > HullabalooTown.WALK_M
					and not (footnotes and next.distance_to(Footnotes.MIDDLE) <= Footnotes.RADIUS_M)):
				continue
			ask.transform = Transform3D(Basis.IDENTITY, HullabalooTown.spot(next, 0.7))
			if space.intersect_shape(ask, 1).is_empty():
				seen[next] = true
				open.append(next)
	return seen


## Stands the walker on the nearest free ground to `key`, and returns how far that is, m.
func _go_to(hub: HullabalooHub, key: String, cells: Dictionary[Vector2, bool]) -> float:
	var best: Vector2 = HullabalooHub.ARRIVE_FLAT
	var want: Vector3 = hub._spots()[key]
	var near_m: float = INF
	for at: Vector2 in cells:
		var off_m: float = HullabalooTown.spot(at).distance_to(want)
		if off_m < near_m and off_m >= 0.9:
			near_m = off_m
			best = at
	hub.walker.global_position = HullabalooTown.spot(best, 0.05)
	hub.camera.global_position = hub.camera._desired_position()
	return near_m


func _clicks(hub: HullabalooHub) -> Dictionary[String, Clickable]:
	var all: Dictionary[String, Clickable] = { "Console": hub.console_click, "Board": hub.board_click, "Bunting": hub.bunting_click }
	all.merge(hub.place_clicks)
	all["BragShelf"] = hub.mountain.shelf_click
	for click: Clickable in hub.mountain.find_clicks:
		if click.enabled:
			all[click.name] = click
	return all


# --- Walking ------------------------------------------------------------------------------------

func test_one_can_walk_up_to_everything_and_out_to_the_rim() -> String:
	return await _on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var cells: Dictionary[Vector2, bool] = await _walkable(hub)
		for key: String in _clicks(hub):
			var near_m: float = _go_to(hub, key, cells)
			if near_m > HullabalooHub.NEAR_M - 0.6 or not hub._in_reach(key):
				return "%s can't be walked up to: %.1f m." % [key, near_m]
		# Outside the wall on all four sides, by the two gates.
		for rim: Vector2 in [Vector2(28.0, 8.0), Vector2(-28.0, 3.0), Vector2(0.0, 28.0), Vector2(3.0, -28.0)]:
			if not cells.keys().any(func(at: Vector2) -> bool: return at.distance_to(rim) < 2.0):
				return "The rim at %s can't be reached." % rim
		if cells.size() < 6000:
			return "There is too little room to walk: %d cells." % cells.size()
		var room: Dictionary = CoopWalkers.moon_rooms()[Shuttle.HULLABALOO]
		var whole: Dictionary[Vector2, bool] = await _walkable(hub, true)
		for at: Vector2 in Footnotes.SPOTS.values() + Footnotes.READ + [Footnotes.LANDING, Footnotes.LAUNCH, Footnotes.BY_POLE]:
			if not whole.has(at) or not CoopWalkers._in_moon_walls(HullabalooTown.spot(at), room):
				return "A host and a friend must both reach %s." % at
		return "")


## Friends' walkers are taken in a square round the middle: the whole rim is inside it.
func test_friends_are_seen_on_all_of_it() -> String:
	var half: Vector2 = CoopWalkers.moon_rooms()[Shuttle.HULLABALOO]["half"]
	for step: int in 72:
		var at: Vector3 = HullabalooTown.spot(Vector2.from_angle(TAU * step / 72.0) * HullabalooTown.WALK_M)
		if absf(at.x) > half.x or absf(at.z) > half.y:
			return "%s is out of what the host takes." % at
		var field: Vector2 = Footnotes.MIDDLE + Vector2.from_angle(TAU * step / 72.0) * Footnotes.RADIUS_M
		if not CoopWalkers._in_moon_walls(HullabalooTown.spot(field), CoopWalkers.moon_rooms()[Shuttle.HULLABALOO]):
			return "%s in the field is out of what the host takes." % field
	return ""


# --- The pad --------------------------------------------------------------------------------------

func test_the_pad_reads_and_uses_everything() -> String:
	return await _on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var cells: Dictionary[Vector2, bool] = await _walkable(hub)
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		button.pressed = true
		var clicks: Dictionary[String, Clickable] = _clicks(hub)
		for key: String in clicks:
			_go_to(hub, key, cells)
			await _frames()
			# From whatever is picked, by steps of the stick alone.
			var usable: Array[Clickable] = hub._pad_pointer.usable_clickables()
			if not clicks[key] in usable:
				return "%s: the pad does not find it." % key
			hub._pad_pointer.clear_selection()
			var seen: Array[Clickable] = []
			var open: Array[Clickable] = []
			hub._pad_pointer.step(Vector2.RIGHT)
			open.append(hub._pad_pointer.active_selection())
			while not open.is_empty() and not clicks[key] in seen:
				var from: Clickable = open.pop_front()
				if from == null or from in seen:
					continue
				seen.append(from)
				for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					hub._pad_pointer.set_selection(from)
					hub._pad_pointer.step(way)
					open.append(hub._pad_pointer.active_selection())
			if not clicks[key] in seen:
				return "%s: the stick never gets to it." % key
			hub._pad_pointer.set_selection(clicks[key])
			hub._process(0.0)
			if not hub._verb_prompt.visible or not hub._verb_prompt.text.contains(clicks[key].verb):
				return "%s: the prompt says '%s'." % [key, hub._verb_prompt.text]
			if hub.place_clicks.has(key):
				if key == "Bench":
					if clicks[key].verb != "Test a box":
						return "The bench needs its own prompt."
					continue  # The bench opens its own panel (test_curio_bench_ui.gd).
				hub._unhandled_input(button)
				var says: String = hub.mountain.notice() if key == "Junk" else PlayerText.clean(str(Hullabaloo.place(key)["says"]))
				if hub._hint.text != says or says.length() < 20:
					return "%s says '%s'." % [key, hub._hint.text]
		return "")


func test_the_console_flies_home() -> String:
	return await _on(func(hub: HullabalooHub, left: Array[String]) -> String:
		hub._process(0.0)
		if not hub._clock.text.contains("Hullabaloo"):
			return "The place is named at the top: '%s'." % hub._clock.text
		_go_to(hub, "Console", { HullabalooHub.ARRIVE_FLAT: true })
		hub.console_click.clicked.emit()
		await _frames()
		return "" if left == [SceneSwitcher.FARM_SCENE] and not GameState.shuttle_trips.has(ME) else "The console flies home: %s." % [left])


# --- Bunting -----------------------------------------------------------------------------------------

func test_bunting_turns_to_you_and_talks() -> String:
	return await _on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var cells: Dictionary[Vector2, bool] = await _walkable(hub)
		if hub.bunting.npc_id != Hullabaloo.BUNTING or hub.bunting_click.verb != NpcTalk.verb(Hullabaloo.BUNTING):
			return "Bunting stands there, with a verb."
		_go_to(hub, "FreeB", cells)
		hub.bunting_click.clicked.emit()
		if hub._hint.text != Shuttle.text("hub_too_far"):
			return "Not from the rim: '%s'." % hub._hint.text
		hub.walker.global_position = HullabalooTown.spot(HullabalooHub.BUNTING_AT + Vector2(0.0, -2.0))
		for i: int in 120:
			hub._process(0.05)
		var facing: Vector3 = -hub._stand.global_basis.z
		var to: Vector3 = (hub.walker.global_position - hub._stand.global_position).normalized()
		if Vector2(facing.x, facing.z).normalized().dot(Vector2(to.x, to.z).normalized()) < 0.95:
			return "They turn to who comes: %s and %s." % [facing, to]
		if not hub._can_prompt(hub.bunting_click):
			return "Beside them the prompt shows."
		hub.bunting_click.clicked.emit()
		await _frames(3)
		var screens: Array[Node] = _tree().get_nodes_in_group(ConversationUI.GROUP)
		var with_whom: String = (screens[0] as ConversationUI).npc_id if screens.size() == 1 else ""
		for screen: Node in screens:
			screen.free()
		return "" if with_whom == Hullabaloo.BUNTING else "Beside them they talk: %d screens." % screens.size())


## The town's voice has one volume, in every mood.
func test_every_line_of_buntings_ends_loud() -> String:
	var many: int = 0
	var moods: Dictionary = NpcMoods.definition(Hullabaloo.BUNTING)["moods"]
	for mood: String in moods:
		for line: String in moods[mood]["lines"] + moods[mood]["friend_lines"]:
			many += 1
			if not line.strip_edges().ends_with("!"):
				return "Too quiet: '%s'." % line
	return "" if many >= 12 else "They have only %d lines." % many


# --- The ink ------------------------------------------------------------------------------------------

## The number of comic looks in the whole game.
func _inked() -> int:
	return _tree().root.find_children("*", "ComicLook", true, false).size()


func test_the_ink_comes_on_arrival_and_goes_with_the_place() -> String:
	return await Comic.new()._with_settings(func() -> String:
		var shown: Array[bool] = []
		var problem: String = await _on(func(hub: HullabalooHub, left: Array[String]) -> String:
			if hub.look == null or ComicLook.on_camera(hub.camera) != hub.look or _inked() != 1 or ComicLook.level() != ComicLook.Level.LIGHT:
				return "It starts on Light, once."
			for level: int in [ComicLook.Level.OFF, ComicLook.Level.FULL, ComicLook.Level.LIGHT]:
				GameSettings.set_comic_look(level)
				if ComicLook.level() != level or hub.look._on != (level != ComicLook.Level.OFF):
					return "The settings switch it to %s at once." % level
			# A night slept on the farm goes by up here as well: one look, still on.
			GameClock.elapsed_days += 1.0
			GameState.shuttle_trips[ME]["ends_at"] = GameClock.elapsed_days + HOUR
			GameClock.guest_time_shown.emit()
			await _frames()
			if _inked() != 1 or not hub.look._on or not left.is_empty():
				return "A new day changes nothing about it."
			# The recall: the trip ends while one stands in town.
			GameState.shuttle_trips.erase(ME)
			GameState.shuttle_trips_changed.emit()
			await _frames()
			shown.append(left == [SceneSwitcher.FARM_SCENE])
			return "")
		if problem != "":
			return problem
		if shown != [true]:
			return "The recall opens the farm."
		var farm: Node = (load(SceneSwitcher.FARM_SCENE) as PackedScene).instantiate()
		_tree().root.add_child(farm)
		await _frames(3)
		var many: int = _inked()
		farm.free()
		return "" if many == 0 else "The ink comes home from the town.")


func test_reduced_effects_have_no_ramp_and_no_full() -> String:
	return await Comic.new()._with_settings(func() -> String:
		GameSettings.set_reduced_effects(true)
		GameSettings.set_comic_look(ComicLook.Level.FULL)
		return await _on(func(hub: HullabalooHub, _left: Array[String]) -> String:
			if ComicLook.level() != ComicLook.Level.LIGHT:
				return "Full counts as Light."
			return "" if hub.look._on and hub.look._ramp == null and is_equal_approx(hub.look._amount, 1.0) else "It is there at once: %s." % hub.look._amount))


## A friend is up there and this player is not: this screen has no ink, whatever the setting says.
func test_the_farm_has_no_ink_while_a_friend_is_there() -> String:
	return await Comic.new()._with_settings(func() -> String:
		GameSettings.set_comic_look(ComicLook.Level.FULL)
		return await StateHelper.new()._with_state(func() -> String:
			var trips: Dictionary = GameState.shuttle_trips
			GameState.shuttle_trips = { FRIEND: { "moon": Shuttle.HULLABALOO, "ends_at": GameClock.elapsed_days + 0.25 } }
			GameState.shuttle_trips_changed.emit()
			var farm: Node = (load(SceneSwitcher.FARM_SCENE) as PackedScene).instantiate()
			_tree().root.add_child(farm)
			await _frames(3)
			var many: int = _inked()
			farm.free()
			GameState.shuttle_trips = trips
			return "" if many == 0 else "The farm is drawn in ink."))


## Nobody stays without a trip: a guest whose trip never comes, or a save past its end, goes home.
func test_nobody_stays_without_a_trip() -> String:
	return await _on(func(hub: HullabalooHub, left: Array[String]) -> String:
		hub._process(HullabalooHub.GRACE_S + 0.1)
		await _frames()
		return "" if left == [SceneSwitcher.FARM_SCENE] else "Home it is: %s." % [left], false)


# --- Words and shapes -------------------------------------------------------------------------------------

func _words_fit(hub: HullabalooHub) -> String:
	for key: String in hub.place_clicks:
		hub._toast(hub.mountain.notice() if key == "Junk" else PlayerText.clean(str(Hullabaloo.place(key)["says"])))
		await _frames()
		var problem: String = TextSize.new()._outside(hub)
		if problem != "":
			return "%s: %s" % [key, problem]
	hub._toast(hub._board_text())
	await _frames()
	return TextSize.new()._outside(hub)


func test_the_words_fit_at_the_largest_text_and_on_every_shape() -> String:
	var body: Callable = func() -> String: return await _on(func(hub: HullabalooHub, _left: Array[String]) -> String: return await _words_fit(hub))
	var problem: String = await TextSize.new()._at(1.25, body)
	if problem != "":
		return "At 1.25: %s" % problem
	for size: Vector2i in [Vector2i(1280, 800), Vector2i(2560, 1080)]:
		problem = await Wide.new()._shaped(size, body)
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


## With its models, and just as well when every one of them is missing.
func test_it_opens_with_and_without_its_models() -> String:
	var before: String = HullabalooTown.model_path
	var used: Array[Array] = []
	for path: String in [before, "res://assets/voxels_cute/nobody_%s.glb"]:
		HullabalooTown.model_path = path
		var problem: String = await _on(func(hub: HullabalooHub, _left: Array[String]) -> String:
			await _frames()
			if hub.shuttle == null or hub.get_node_or_null("Sun") == null or hub.get_node_or_null("Town") == null:
				return "The town is not there."
			var road := hub.get_node_or_null("Town/Road") as MeshInstance3D
			var found: Dictionary = HullabalooTown.model("ground")
			if road == null or found.is_empty() != (path != before) or (not found.is_empty() and road.mesh != found["road"]["mesh"]):
				return "The road is not the one it should have."
			used.append(_clicks(hub).keys())
			return "")
		HullabalooTown.model_path = before
		if problem != "":
			return "%s: %s" % ["whole" if path == before else "without models", problem]
	return "" if used[0].size() >= 8 and used[0] == used[1] else "What can be used changes with the models: %s." % [used]


# --- The terminal -------------------------------------------------------------------------------------------

func _terminal(reached: bool, voucher: String, credits: int, body: Callable) -> String:
	var trips: Dictionary = GameState.shuttle_trips.duplicate(true)
	var problem: String = await StateHelper.new()._with_state(func() -> String:
		GameState.local_player_id = ME
		GameState.shuttle_licensed = true
		GameState.credits = credits
		GameState.hullabaloo_voucher = voucher
		GameState.action_counts.clear()
		if reached:
			GameState._count_quest_action(ME, GameState.REACHED_PREFIX + Shuttle.PHOBOS)
		GameState.shuttle_trips = {}
		GameState.player_places.clear()
		GameState.rover_transforms[GameState.ROVER] = Transform3D(Basis.IDENTITY, Vector3(Shuttle.TERMINAL_AT.x, 0.5, Shuttle.TERMINAL_AT.y))
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 10.0)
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


func test_the_terminal_shows_it_once_somebody_has_been_to_phobos() -> String:
	var problem: String = await _terminal(false, Hullabaloo.NONE, 500, func(ui: ShuttleUI, _seen: Array[String]) -> String:
		return "No row yet." if ui._moon_cards[Shuttle.HULLABALOO].book.is_visible_in_tree() else "")
	if problem != "":
		return problem
	return await _terminal(true, Hullabaloo.HELD, 0, func(ui: ShuttleUI, seen: Array[String]) -> String:
		var card: ShuttleUI.PlaceCard = ui._moon_cards[Shuttle.HULLABALOO]
		if not card.book.is_visible_in_tree() or card.book.disabled or card.price.text != "0 CR":
			return "The voucher makes it free, with an empty wallet: '%s', '%s'." % [card.price.text, card.why.text]
		var free: String = Hullabaloo.line("voucher_total") % SP811.integer(0)
		var paid: String = Shuttle.text("terminal_total") % SP811.integer(Shuttle.fare())
		var said: Array[String] = ShuttleUI.party_lines(true, [])
		if not said.has(free) or not said.has(paid) or not ui._lines.get_children().any(func(line: Node) -> bool: return line is Label and (line as Label).text == PlayerText.clean(free)):
			return "The totals follow the voucher, and the other moons cost what they did: %s." % [said]
		GameState.hullabaloo_voucher = Hullabaloo.USED
		said = ShuttleUI.party_lines(true, [])
		GameState.hullabaloo_voucher = Hullabaloo.HELD
		if said.has(free) or not said.has(paid):
			return "Spent, it is gone from the totals: %s." % [said]
		card.book.pressed.emit()
		await _frames()
		if seen != [SceneSwitcher.HULLABALOO_SCENE] or GameState.hullabaloo_voucher != Hullabaloo.USED or GameState.credits != 0:
			return "Pressed, it flies: %s, '%s'." % [seen, ui._status.text]
		return "")


## What they like and what they don't is something the farm can bring: every id is a crop or a dish of the game.
func test_buntings_gifts_and_dishes_are_real() -> String:
	var gifts: Dictionary = NpcMoods.definition(Hullabaloo.BUNTING).get("gifts", {})
	for kind: String in ["liked", "disliked"]:
		var crops: Array = gifts.get(kind, [])
		var dishes: Dictionary = (gifts.get("dishes", {}) as Dictionary).get(kind, {})
		if crops.is_empty() or dishes.is_empty():
			return "They have something %s of both sorts." % kind
		for id: String in crops:
			if not id in GameState.crop_ids():
				return "'%s' is no crop." % id
		for id: String in dishes:
			if Cooking.recipe(id).is_empty():
				return "'%s' is no dish." % id
	return ""
