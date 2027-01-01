extends RefCounted

const Ground: GDScript = preload("res://tests/test_forage.gd")
const World: GDScript = preload("res://tests/test_claim_world.gd")
const Farm: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
var _ground: Ground = Ground.new()


func test_original_six_for_sixty_days() -> String:
	return await preload("res://tests/helpers/before_circus.gd").run(_original_six_for_sixty_days_before_circus)


func _original_six_for_sixty_days_before_circus() -> String:
	# Slice 707, including slot ids, kinds, order and coordinates. Slice 765 moved only the finds
	# that lay on the two house lots, and the few that those then took the place of.
	# Batch 66 (footpaths, the turned bay and its job board, the moved Badlands sign) closed some spots and opened a few;
	# only finds on those spots, and the few they displaced, moved. Ids and kinds are unchanged.
	# Batch 69 (the sand castle beach) closed the ground by the sand: the same, 53 and 26 finds of 1,200 moved.
	var expected: Dictionary[int, int] = {7: 1127582727, 384: 721090788}
	for world_seed: int in expected:
		var days: Array[Dictionary] = []
		for day: int in range(1, 61):
			days.append_array(Forage.for_day(world_seed, day).slice(0, 20))
			for find: Dictionary in Forage.for_day(world_seed, day):
				for lot: Rect2 in Structures.Lots.footprints().values():
					if lot.has_point(find.at):
						return "%s lies on a house lot on day %d." % [find.id, day]
		if hash(var_to_str(days)) != expected[world_seed]:
			return "An original find moved for seed %d." % world_seed
	return ""


func _slot(farm: Farm, id: String = "list_0") -> Dictionary:
	var finds := Forage.for_day(farm.world_seed, GameClock.get_day_index())
	return ZoneDepth.find_in({"finds": finds}, id)


func _book(farm: Farm) -> String:
	var found: Array = Notebook.sections(Notebook.COLONY, farm, "player_2").filter(func(each: Dictionary) -> bool: return each.title == "SHOPPING LISTS")
	if found.size() != 1:
		return "Missing farm section."
	var section: Dictionary = found[0]
	if section.whose != Notebook.FARMS or section.rows.size() != 16:
		return "Missing farm section."
	for row: Dictionary in section.rows:
		var paper := DataManager.get_record(&"shopping_lists", row.id, "lists")
		if row.id in farm.shopping_lists:
			if not row.found or row.name != paper.title or row.text != paper.text:
				return "The notebook lost %s." % row.id
		elif row.found or row.name != "???" or row.text != "You haven't found this list yet. Look around the farm.":
			return "The notebook spoiled %s." % row.id
	return ""


func test_sixteen_papers_one_door() -> String:
	return _ground._with_farm(func(farm: Farm, _today: Array[Dictionary]) -> String:
		var first := Forage.next_list(farm.world_seed, [])
		if first == Forage.next_list(7, []) or first != Forage.next_list(farm.world_seed, []):
			return "The order must be stable for each seed."
		if _book(farm) != "" or first == "last_word":
			return "Wrong empty notebook or first list."
		var seen: Array[String] = []
		for i: int in 16:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(4 + i, 12.0)
			if DailyOffers.finds_lying(farm, "list") != 1:
				return "Missing paper before pickup %d." % (i + 1)
			var paper := _slot(farm)
			_ground._stand(farm, paper.at)
			if farm.take_forage(paper.id, 4 + i, HOST) != "" or farm.shopping_lists.size() != i + 1:
				return "No paper on pickup %d." % (i + 1)
			var id: String = farm.shopping_lists.back()
			if id in seen or (id == "last_word") != (i == 15) or (i == 0 and id != first):
				return "Skipped or repeated list %s." % id
			seen.append(id)
			if farm.decor_stock(Forage.FRIDGE) != int(i == 15) or farm.skill_xp("scavenging", HOST) != 9 * (i + 1):
				return "Wrong fridge or XP payment after %d lists." % (i + 1)
			if farm.shopping_lists != seen or _book(farm) != "":
				return "Lost the order or a notebook entry."
		if farm.farm_from_dict(farm.farm_to_dict()) != "" or farm.decor_stock(Forage.FRIDGE) != 1:
			return "Reload duplicated the door."
		farm.player_skill_xp.get_or_add(HOST, {})["decorating"] = farm.xp_for_level(40)
		var xp: int = farm.skill_xp("decorating", HOST)
		if farm.place_decor(Forage.FRIDGE, Vector3i.ZERO, 0, HOST) != "" or farm.skill_xp("decorating", HOST) != xp:
			return "The fridge must hang on the wall without paying."
		if farm.remove_decor(Vector3i.ZERO, HOST) != "":
			return "Could not take the door down."
		farm.decor_found.erase(Forage.FRIDGE)
		GameClock.elapsed_days += 1.0
		if farm.farm_from_dict(farm.farm_to_dict()) != "" or farm.decor_stock(Forage.FRIDGE) != 0:
			return "The door came back."
		_ground._stand(farm, _slot(farm).at)
		if DailyOffers.finds_lying(farm, "list") != 0 or farm.take_forage("list_0", 20, HOST) == "" or farm.shopping_lists != seen:
			return "A seventeenth paper was lying out."
		return "")


func test_star_tin_and_the_general_ask() -> String:
	return _ground._with_farm(func(farm: Farm, _today: Array[Dictionary]) -> String:
		var star := _slot(farm, "star_0")
		_ground._stand(farm, star.at)
		var ore: int = farm.crystal_ore
		if farm.take_forage(star.id, 3, HOST) != "It has gone out." or farm.crystal_ore != ore or not farm.forage_taken.is_empty():
			return "A star survived dawn or said the wrong thing."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 22.0)
		if DailyOffers.finds_lying(farm, "") != 20 or farm.take_forage(star.id, 3, HOST) != "" or farm.crystal_ore != ore + 1:
			return "Wrong night count or no ore."
		for id: String in ["list_0", "tin_0"]:
			_ground._stand(farm, _slot(farm, id).at)
			if farm.take_forage(id, 3, HOST) != "":
				return "Missing %s." % id
		if QuestEngine._action_count(farm, "forage_*", HOST) != 3 or farm.walk_collectibles.get("nutrient_pack") != 1:
			return "Star, list and tin should all count."
		farm.stone = StonePieces.MAX_STONE - 1
		farm.walk_collectibles.nutrient_pack = WalkAreaState.COUNT_MAX
		if DailyOffers.finds_lying(farm, "") != 5 or DailyOffers.finds_lying(farm, "pebble") != 1:
			return "Expected a print plus one stone, two packets and a chip."
		farm.walk_collectibles.clear()
		for i: int in WalkAreaState.COLLECTIBLES_MAX - 1:
			farm.walk_collectibles[str(i)] = 1
		if DailyOffers.finds_lying(farm, "") != 5:
			return "Promised two new kinds with one slot free."
		return "")


func test_old_and_damaged_books() -> String:
	return _ground._with_farm(func(farm: Farm, _today: Array[Dictionary]) -> String:
		GameClock.elapsed_days = 0.0
		farm.shopping_lists.assign(["cat", "bread"])
		var book: Dictionary = str_to_var(var_to_str(farm.farm_to_dict()))
		farm.shopping_lists.clear()
		if farm.farm_from_dict(book) != "" or farm.shopping_lists != ["cat", "bread"]:
			return "Day zero lost the farm's papers."
		for bad: Variant in ["bread", [2], ["cat", "cat"], ["last_word", "cat"], ["sand"]]:
			book.shopping_lists = bad
			if not farm.farm_from_dict(book).contains("shopping_lists") or farm.shopping_lists != ["cat", "bread"]:
				return "Accepted bad shopping lists %s." % [bad]
		book.erase("shopping_lists")
		return "" if farm.farm_from_dict(book) == "" and farm.shopping_lists.is_empty() else "Old book inherited a list.")


func test_read_and_close_by_keys_at_both_sizes() -> String:
	var world: World = World.new()
	var root: Window = world._tree().root
	var saved: Dictionary = world._saved()
	var scale: float = root.content_scale_factor
	var paused: bool = GameClock.paused
	GameClock.paused = true
	GameState.shopping_lists.clear()
	GameState.forage_taken = {}
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12.0)
	var farm: Node = await world._open_farm()
	var problem := await _cards(world, root, farm)
	world._end_farm(farm)
	world._put_back(saved)
	root.content_scale_factor = scale
	GameClock.paused = paused
	return problem


func test_card_waits_for_the_resynced_list() -> String:
	var saved: Array[String] = GameState.shopping_lists.duplicate()
	GameState.shopping_lists.clear()
	var view := ForageView.new()
	var shown: Array[int] = [0]
	view.list_found.connect(func() -> void: shown[0] += 1)
	view._wait_for_list(0)
	GameState.forage_changed.emit()
	GameState.farm_loaded.emit()
	var early: int = shown[0]
	GameState.shopping_lists.append("cat")
	GameState.forage_changed.emit()
	GameState.farm_loaded.emit()
	var late: int = shown[0]
	var left: int = GameState.forage_changed.get_connections().size() + GameState.farm_loaded.get_connections().size()
	var gone := ForageView.new()
	gone._wait_for_list(1)
	gone._exit_tree()
	var after: int = GameState.forage_changed.get_connections().size() + GameState.farm_loaded.get_connections().size()
	GameState.shopping_lists.assign(saved)
	view.free()
	gone.free()
	if early != 0 or late != 1:
		return "Card opened before the list came, or not exactly once (%d, %d)." % [early, late]
	return "" if after == left else "A leftover connection after leaving the farm."


func test_a_number_in_the_book_is_a_problem_not_a_crash() -> String:
	return "" if Forage.lists_problem([2]) != "" else "A number in the book was not reported."


func _cards(world: World, root: Window, farm: Node) -> String:
	for scale: float in [GameSettings.TEXT_SIZES.front(), GameSettings.TEXT_SIZES.back()]:
		root.content_scale_factor = scale
		GameClock.elapsed_days += 1.0
		var view: ForageView = farm._forage
		view.refresh()
		var spots: Array[Dictionary] = view._spots
		var paper: Dictionary = ZoneDepth.find_in({"finds": view.left}, "list_0")
		await world._stand(paper.at + Vector2.RIGHT)
		if not is_same(view._spots, spots) or view.target().get("forage") != paper:
			return "Walking rerolled the draw or lost the paper."
		root.push_input(world._press(KEY_E))
		await world._frames(4)
		var cards := farm.find_children("*", "SideCardUI", false, false)
		if cards.size() != 1 or not RoverController.input_blocked or GameState.shopping_lists.is_empty():
			return "E did not open one card."
		var card: SideCardUI = cards[0]
		if card._shell.title.autowrap_mode == TextServer.AUTOWRAP_OFF or not root.size_changed.is_connected(card._fit):
			return "The list card does not wrap its title or fit the window."
		var tap := InputEventAction.new()
		tap.action = &"ui_accept"
		tap.pressed = true
		root.push_input(tap)
		await world._frames()
		if not is_instance_valid(card) or card.is_queued_for_deletion():
			return "A second tap closed the list card at once."
		var row := DataManager.get_record(&"shopping_lists", GameState.shopping_lists.back(), "lists")
		var body: Label = card._scroll.get_child(0).get_child(0)
		if body.text != row.text or card._shell.title.text != row.title or card._shell.note.text != "List %d of 16" % GameState.shopping_lists.size():
			return "Wrong words on the paper."
		if card._close.text != "Close":  # the pad badge names the button, and says B on a pad
			return "The close key says '%s'." % card._close.text
		if not root.get_visible_rect().encloses(card._shell.panel.get_global_rect()) or card._scroll.get_v_scroll_bar().visible or not card._close.has_focus():
			return "Card does not fit at %s." % scale
		root.push_input(world._press(KEY_ESCAPE))
		await world._frames()
		if is_instance_valid(card) or RoverController.input_blocked or QuestsUI.other_panel_open(world._tree()):
			return "Esc did not return control."
		for entry: Dictionary in DataManager.get_records(&"shopping_lists", "lists"):
			if entry.id != "last_word" and entry.id not in GameState.shopping_lists:
				GameState.shopping_lists.append(entry.id)
	GameClock.elapsed_days += 1.0
	farm._forage.refresh()
	return "" if farm._forage._groups.list.visible_instance_count == 0 else "A list was still drawn."
