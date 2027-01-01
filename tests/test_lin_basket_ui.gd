extends RefCounted
## Slice 1181: the basket at the end of Bram's stall and the paper with its list.

const Panels: GDScript = preload("res://tests/test_panel_pad.gd")
const Stall: GDScript = preload("res://tests/test_bram_stall.gd")
const Rules: GDScript = preload("res://tests/test_lin_basket.gd")


func _setup(holder: Node) -> BramBay:
	var bay := BramBay.new()
	bay.position = RoverAutopilot.stop_position("bram_bay")
	holder.add_child(bay)
	var who: String = GameState.local_player_id
	GameState.player_places[who] = [ZonePresence.FARM, 0]
	var at: Vector3 = bay.basket.global_position
	CoopWalkers.out.clear()
	CoopWalkers.out[who] = [at.x + 0.9, 0.0, at.z, 0.0, 0.0]
	GameState.crops_sold_in_spec = {"dust_turnip": int(LinBasket.data.start_after)}
	GameState.basket_state = {}
	LinBasket.dawn(GameState, GameClock.get_day_index())
	return bay


func _texts(ui: OfferSheet) -> String:
	var out: PackedStringArray = [ui.message.text]
	for label: Label in ui.rows.find_children("*", "Label", true, false):
		out.append(label.text)
	return "\n".join(out)


func test_put_in_and_see_it_fill() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var bay: BramBay = _setup(holder)
		var ui := LinBasketUI.new()
		holder.add_child(ui)
		GameState.basket_state.rows = [LinBasket._row("crop", "suncatch_squash", 4), LinBasket._row("dish", "turnip_soup", 2)]
		GameState.harvest_bin = Rules.picked("suncatch_squash", 3)
		GameState.gem_pouch_changed.emit()
		if not ui.open() or not ui.message.has_focus():
			return "The list must open on safe focus."
		var id: String = "%d/0" % GameState.basket_state.n
		if not _texts(ui).contains("Suncatch Squash, 0 of 4") or not _texts(ui).contains(LinBasket.note_text(GameState.basket_state)) or not _texts(ui).contains("On the next list"):
			return "The list misses something: %s" % _texts(ui)
		if bay.basket.pile.any(func(food: Node3D) -> bool: return food.visible):
			return "An empty basket shows food."
		var credits: int = GameState.credits
		if Stall.new()._press(ui, "%d/1" % GameState.basket_state.n) or not Stall.new()._press(ui, id):
			return "Only what you have can go in."
		if GameState.credits <= credits or not ui.message.text.contains("Lin paid %s CR" % SP811.integer(GameState.credits - credits)) or not _texts(ui).contains("Suncatch Squash, 3 of 4"):
			return "The press went wrong: %s" % _texts(ui)
		var some: int = bay.basket.pile.filter(func(food: Node3D) -> bool: return food.visible).size()
		for row: Dictionary in GameState.basket_state.rows:
			row.by = {"player_1": row.need}
		GameState.gem_pouch_changed.emit()
		if some < 1 or some >= bay.basket.pile.size() or not bay.basket.pile.all(func(food: Node3D) -> bool: return food.visible):
			return "The basket does not fill up: %d" % some
		ui.hint = ""
		ui.refresh()
		if not ui.message.text.begins_with("The basket is full.") or not ui.rows.find_children("*", "Button", true, false).is_empty():
			return "A full basket still asks: %s" % _texts(ui)
		GameState.basket_state = {}
		GameState.crops_sold_in_spec = {"dust_turnip": 12}
		ui.refresh()
		if not ui.message.text.contains("12"):
			return "Before it starts, the paper must say how far the farm is: %s" % ui.message.text
		CoopWalkers.out[GameState.local_player_id][0] += 30.0
		ui._process(0.3)
		return "The list came along." if ui.visible else "")


func test_list_fits_and_refresh_keeps_place() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		_setup(holder)
		GameState.basket_state.rows = [LinBasket._row("crop", "suncatch_squash", 14), LinBasket._row("crop", "lensberry", 8), LinBasket._row("dish", "harvest_feast", 2), LinBasket._row("gem", "watermelon_tourmaline", 1)]
		GameState.basket_state.rows[0].by = {"player_1": 3, "player_2": 4}
		GameState.harvest_bin = Rules.picked("suncatch_squash", 9)
		var ui := LinBasketUI.new()
		holder.add_child(ui)
		if not ui.open():
			return "The list did not open."
		return await Stall.new().check_layout(ui))


func test_basket_stands_clear() -> String:
	return await Panels.new()._on_a_farm(func(holder: Node) -> String:
		var bay: BramBay = _setup(holder)
		var at := Vector2(bay.basket.global_position.x, bay.basket.global_position.z)
		for i: int in 16:
			var edge: Vector2 = at + Vector2.from_angle(TAU * i / 16.0) * (LinBasketProp.RADIUS_M + 0.1)
			if DrawnPaths.on_drawn_path(edge, 0.1) or absf(Terrain.height(edge, GameState.dug) - bay.basket.global_position.y) > 0.1 or HonestyTin.FOOTPRINT.has_point(edge):
				return "The basket is in the way or off the ground at %s." % edge
			for id: String in NpcRounds.ids():
				var route: Array[Dictionary] = NpcRounds.route_points(id)
				for j: int in range(1, route.size()):
					if route[j].zone == "farm" and route[j - 1].zone == "farm" and edge.distance_to(
							Geometry2D.get_closest_point_to_segment(edge, route[j - 1].at, route[j].at)) < 0.35:
						return "The basket blocks %s at %s." % [id, edge]
		return "")


func test_interact_opens_the_basket() -> String:
	var prior: Dictionary = CoopWalkers.out.duplicate(true)
	var result: String = await preload("res://tests/test_photo_mode.gd").new()._in_scene(SceneSwitcher.FARM_SCENE, func(farm: Node) -> String:
		var at: Vector3 = farm._bram_bay.basket.global_position
		CoopWalkers.out.clear()
		CoopWalkers.out[GameState.local_player_id] = [at.x + 0.9, 0.0, at.z + 0.3, 0.0, 0.0]
		var press := InputEventAction.new()
		press.action = &"interact"
		press.pressed = true
		var target: Dictionary = farm.verb_target()
		farm._unhandled_input(press)
		if target.get("sheet") != farm._basket or not farm._basket.visible:
			return "Interact at the basket gave %s." % target
		farm._basket.close()
		return "")
	CoopWalkers.out = prior
	return result
