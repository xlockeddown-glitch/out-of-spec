extends RefCounted
## The walker's view of CurioCase in Ta-Dah.

const TownTest := preload("res://tests/test_hullabaloo_town.gd")
const TextSize := preload("res://tests/test_text_size.gd")

var town := TownTest.new()


func _visit(body: Callable) -> String:
	var original: int = GameState.world_seed
	var problem: String = await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		GameState.world_seed = 429
		GameState.curios = {}
		GameState.hullabaloo_finds_taken = {}
		GameState.curios_changed.emit()
		var wallet: int = GameState.credits
		var said: Variant = await body.call(hub)
		if GameState.credits != wallet:
			return "The wallet changed in town."
		return said if said is String else "The visit did not finish.")
	GameState.world_seed = original
	return problem


func _box_problem(parcel: Node3D, box: Dictionary) -> String:
	if parcel == null or not parcel.has_node(NodePath(box["kind"])):
		return "Missing parcel or emblem for %s." % box["id"]
	var body := parcel.get_node(^"Carton") as MeshInstance3D
	if (body.material_override as StandardMaterial3D).albedo_color != box["color"]:
		return "Wrong paint for %s." % box["id"]
	return ""


func _pile_problem(hub: HullabalooHub) -> String:
	var boxes := CurioCase.pile(GameState.world_seed, GameClock.get_day_index(), GameState.hullabaloo_finds_taken)
	if hub.mountain.find_clicks.size() != 6:
		return "The heap needs six places."
	for row: Dictionary in boxes:
		var click: Clickable = hub.mountain.find_clicks[row["index"]]
		if click.enabled == row["taken"] or click.is_visible_in_tree() != click.enabled:
			return "Wrong visibility for %s." % row["id"]
		if not click.enabled:
			continue
		if click.verb != "Dig out" or not click.hint.contains(row["rarity_name"]) or not click.hint.contains(row["kind_name"]) or not click.hint.contains(row["claim"]):
			return "Wrong label for %s: %s." % [row["id"], click.hint]
		var problem := _box_problem(click.get_parent().get_node_or_null(^"Parcel"), row)
		if problem != "":
			return problem
	return ""


## Check a real ray through each pick point, including all the other click areas,
## and the widest crate's footprint against the town's solid layer.
func _clear(hub: HullabalooHub, click: Clickable) -> String:
	var space := hub.get_world_3d().direct_space_state
	var pixel: Vector2 = hub._pad_pointer.screen_point(click)
	var from: Vector3 = hub.camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(from, from + hub.camera.project_ray_normal(pixel) * hub.camera.far, 8)
	ray.collide_with_areas = true
	if space.intersect_ray(ray).get("collider") != click:
		return "The mouse can't pick %s." % click.name
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = 1
	var stand := click.get_parent().get_node(^"Solid") as StaticBody3D
	ask.exclude = [hub.walker.get_rid(), stand.get_rid()]
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.36, 0.9, 0.98)
	ask.shape = shape
	ask.transform = click.global_transform
	if not space.intersect_shape(ask, 1).is_empty():
		return "%s goes through the town." % click.name
	return ""


func test_six_separate_boxes_and_clear_walks_from_the_pad() -> String:
	return await _visit(func(hub: HullabalooHub) -> String:
		var cells: Dictionary[Vector2, bool] = await town._walkable(hub)
		if not hub.is_inside_tree():
			return "Lost the hub."
		for key: String in ["Bench", "Junk", "Bunting", "BragShelf"]:
			if town._go_to(hub, key, cells) > HullabalooHub.NEAR_M - 1.0:
				return "No way from the pad to %s." % key
		for click: Clickable in hub.mountain.find_clicks:
			if town._go_to(hub, click.name, cells) > 2.0 or not hub._can_prompt(click):
				return "No way to %s." % click.name
			var problem := _clear(hub, click)
			if problem != "":
				return problem
			for other: Clickable in hub.mountain.find_clicks:
				var between: Vector3 = click.global_position - other.global_position
				if other != click and Vector2(between.x, between.z).length() < 1.7:
					return "Two crates could overlap."
		# The same stands must fit all shapes, whatever the seed and day.
		for world: int in [0, 1, 317, 429, 429429, 880088]:
			GameState.world_seed = world
			for day: int in range(1, 17):
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 10.0)
				GameState.curios_changed.emit()
				var problem := _pile_problem(hub)
				if problem != "":
					return problem
		return "")


func test_dig_and_refusal_and_the_last_box_goes_to_a_friend() -> String:
	return await _visit(func(hub: HullabalooHub) -> String:
		var mountain: ReturnsMountain = hub.mountain
		var sounds := hub.get_node(^"PlaceSounds") as PlaceSounds
		sounds._hush_s = 0.0
		var day: int = GameClock.get_day_index()
		var boxes := CurioCase.pile(GameState.world_seed, day)
		hub.place_clicks["Junk"].activate()
		if hub._hint.text != Shuttle.text("hub_too_far"):
			return "Read the sign from the landing pad."
		for i: int in CurioCase.carry_limit():
			var click: Clickable = mountain.find_clicks[i]
			hub.walker.global_position = click.global_position
			click.activate()
			if click.enabled or click.is_visible_in_tree() or not sounds._wanted.has(&"take"):
				return "The box stayed or was silent."
			if not hub._hint.text.contains(boxes[i]["kind_name"]) or not hub._hint.text.contains(SP811.number(i + 1, 0)):
				return "No receipt: %s." % hub._hint.text
		var next: Clickable = mountain.find_clicks[CurioCase.carry_limit()]
		hub.walker.global_position = next.global_position
		sounds._wanted.clear()
		next.activate()
		if hub._hint.text != CurioCase.line("hands_full") % SP811.number(CurioCase.carry_limit(), 0) or not next.enabled or sounds._wanted.has(&"take"):
			return "A refused dig must leave the box and give the host's reason."
		hub.place_clicks["Junk"].activate()
		if hub._hint.text != str(Hullabaloo.place("Junk")["says"]) % "3" + " " + Hullabaloo.line("carrying") % ["3", "3"]:
			return "Bad count: %s." % hub._hint.text
		GameState.player_places[TownTest.FRIEND] = [Shuttle.HULLABALOO, 0]
		for i: int in range(CurioCase.carry_limit(), boxes.size()):
			var why: String = GameState.take_hullabaloo_find(boxes[i]["find"], day, TownTest.FRIEND)
			if why != "" or mountain.find_clicks[i].enabled:
				return "The other player's box is still here: %s." % why
		hub.place_clicks["Junk"].activate()
		return _pile_problem(hub) if hub._hint.text.contains(Hullabaloo.line("empty_pile")) else "No empty sign.")


func test_both_clocks_replace_yesterdays_boxes() -> String:
	return await _visit(func(hub: HullabalooHub) -> String:
		for guest: bool in [false, true]:
			var day := GameClock.get_day_index()
			var why := GameState.take_hullabaloo_find(CurioCase.find_id(0), day)
			if why != "" or hub.mountain.find_clicks[0].enabled:
				return "The old pile did not lose its box: %s." % why
			GameClock.elapsed_days += 1.0
			GameState.shuttle_trips[TownTest.ME]["ends_at"] = GameClock.elapsed_days + TownTest.HOUR
			if guest:
				FarmCommands.guest = true
				GameClock.guest_time_shown.emit()
				FarmCommands.guest = false
			else:
				GameClock.day_started.emit(GameClock.get_day_index())
			var problem := _pile_problem(hub)
			if problem != "" or not hub.mountain.find_clicks[0].enabled:
				return "Yesterday's pile (guest %s): %s." % [guest, problem]
		return "")


func test_guest_asks_once_and_shows_the_reply_before_sync() -> String:
	return await _visit(func(hub: HullabalooHub) -> String:
		var click: Clickable = hub.mountain.find_clicks[0]
		hub.walker.global_position = click.global_position
		var asks: Array = []
		var remote: Callable = FarmCommands.remote
		FarmCommands.remote = func(action: StringName, args: Array) -> String:
			asks.append([action, args])
			return ""
		FarmCommands.guest = true
		click.activate()
		click.activate()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		if asks != [[&"take_hullabaloo_find", [CurioCase.find_id(0), GameClock.get_day_index()]]]:
			return "Guest request: %s." % [asks]
		if click.enabled or not GameState.curios.is_empty() or not GameState.hullabaloo_finds_taken.is_empty():
			return "The guest must put the box away without touching the farm."
		return "")


func _stock_shelf() -> void:
	for i: int in CurioCase.shelf_size():
		var day: int = 1 + floori(float(i) / CurioCase.finds_per_day())
		var id: String = CurioCase.curio_id(day, i % CurioCase.finds_per_day())
		GameState.curios = CurioCase.with_shelved(GameState.curios, GameState.world_seed, id)[0]
	GameState.curios_changed.emit()


func test_one_button_reads_the_empty_and_full_shelf_in_order() -> String:
	return await _visit(func(hub: HullabalooHub) -> String:
		var shelf: Clickable = hub.mountain.shelf_click
		var cells: Dictionary[Vector2, bool] = await town._walkable(hub)
		if not hub.is_inside_tree():
			return "Lost the hub."
		town._go_to(hub, "BragShelf", cells)
		if hub.mountain._slots.size() != 12 or not shelf in hub._pad_pointer.usable_clickables():
			return "Missing shelf or places."
		hub._pad_pointer.set_selection(shelf)
		var button := InputEventJoypadButton.new()
		button.button_index = JOY_BUTTON_A
		button.pressed = true
		hub._unhandled_input(button)
		if hub._hint.text != Hullabaloo.line("empty_shelf"):
			return "No empty shelf line."
		for slot: Node3D in hub.mountain._slots:
			if slot.has_node(^"Parcel"):
				return "A box on an empty shelf."
		_stock_shelf()
		var rows := CurioCase.shelf(GameState.curios, GameState.world_seed)
		var stamps: Dictionary = {}
		for i: int in rows.size() + 1:
			var index: int = i % rows.size()
			var box: Dictionary = rows[index]
			var parcel := hub.mountain._slots[index].get_node_or_null(^"Parcel") as Node3D
			var problem := _box_problem(parcel, box)
			if problem != "":
				return problem
			if parcel.has_node(^"Truth") != box["lives_up"] or parcel.has_node(^"OutOfSpec") == box["lives_up"]:
				return "Wrong stamp on %s." % box["id"]
			stamps[box["stamp"]] = true
			hub._unhandled_input(button)
			if not hub._hint.text.contains(box["text"]):
				return "Wrong verdict at %s: %s." % [i, hub._hint.text]
		return "" if stamps.size() == 2 else "Both stamps should have been seen.")


func test_keyboard_and_long_lines_fit_at_all_text_sizes() -> String:
	for size: float in [1.0, 1.15, 1.25]:
		var problem: String = await TextSize.new()._at(size, func() -> String:
			return await _visit(func(hub: HullabalooHub) -> String:
				_stock_shelf()
				hub.walker.global_position = hub.mountain.shelf_click.global_position + HullabalooTown.spot(Vector2.DOWN)
				hub.camera.global_position = hub.camera._desired_position()
				var key := InputEventKey.new()
				key.physical_keycode = KEY_E
				key.pressed = true
				hub._unhandled_input(key)
				if not hub._hint.text.contains(hub.mountain._shelf[0]["text"]):
					return "The keyboard did not read the shelf."
				var long_id := ""
				for day: int in range(1, 100):
					for box: Dictionary in CurioCase.pile(GameState.world_seed, day):
						if box["rarity"] == "preposterous":
							long_id = box["id"]
							break
					if long_id != "":
						break
				if long_id == "":
					return "Missing long verdict fixture."
				var long_box := CurioCase.box(GameState.world_seed, long_id)
				for line: String in [Hullabaloo.line("box") % [long_box["rarity_name"], long_box["kind_name"], long_box["claim"]],
						Hullabaloo.line("shelf_piece") % ["12", "12", long_box["rarity_name"], long_box["kind_name"], CurioCase.verdict_text(GameState.world_seed, long_id)]]:
					hub._toast(line)
					await town._frames()
					if not hub.is_inside_tree():
						return "Lost the hub."
					var outside: String = TextSize.new()._outside(hub)
					if outside != "" or hub._hint.get_line_count() > hub._hint.get_visible_line_count():
						return "Words cut off at %s: %s." % [size, outside]
				return ""))
		if problem != "":
			return problem
	return ""
