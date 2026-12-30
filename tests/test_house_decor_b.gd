extends RefCounted
## Placement training, guest snapshots and the dome HOUSE interface.

const Fixtures = preload("res://tests/test_house_decor.gd")
const GameStateScript = Fixtures.GameStateScript
const CommandsScript = preload("res://scripts/autoload/FarmCommands.gd")
const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")
const ME: String = Fixtures.ME
const OTHER: String = Fixtures.OTHER

var _fixtures := Fixtures.new()


func test_guest_storey_uses_the_levels_on_the_host() -> String:
	var net := preload("res://tests/coop_farm.gd").new()
	return net._play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		farm.player_places[who] = [ZonePresence.DOME, 0]
		farm.house_state["tier"] = 2
		farm.credits = House.TIER_PRICES[3]
		_fixtures._level(copy, "building", 55, who)
		_fixtures._level(copy, "decorating", 40, who)
		for levels: Vector2i in [Vector2i(54, 40), Vector2i(55, 39)]:
			_fixtures._level(farm, "building", levels.x, who)
			_fixtures._level(farm, "decorating", levels.y, who)
			var reply: Variant = net._ask(guest, &"upgrade_house", [3])
			if reply != "Needs Building 55 + Decorating 40." or farm.house_state["tier"] != 2 or farm.credits != House.TIER_PRICES[3]:
				return "Guest upgrade at %s changed the house or wallet, or said '%s'." % [levels, reply]
		_fixtures._level(copy, "building", 54, who)
		_fixtures._level(farm, "building", 55, who)
		_fixtures._level(farm, "decorating", 40, who)
		if net._ask(guest, &"upgrade_house", [3]) != "" or farm.house_state["tier"] != 3 or farm.credits != 0:
			return "Building 55 and Decorating 40 on the host should buy the guest a second storey."
		return "")


func test_guest_request_path_and_sync() -> String:
	var host: GameStateScript = _fixtures._state()
	var guest_state: GameStateScript = _fixtures._state()
	guest_state.local_player_id = OTHER
	var good_guest: bool = FarmCommands.guest
	FarmCommands.guest = false
	host.credits = 5000
	host.next_player_number = 3
	host.guest_ids["decor_guest"] = OTHER  # known to the farm: their trophy fish comes back to them
	host.player_places[OTHER] = [ZonePresence.DOME, 0]
	_fixtures._level(host, "decorating", 40, OTHER)
	_fixtures._level(host, "building", 55, OTHER)
	host.dishes_held = {OTHER: {"reed_porridge": 1}}
	var fish_id: String = _fixtures._catch(host, "gilded_koi", OTHER)
	var host_cmd: Node = CommandsScript.new()
	host_cmd.state = host
	var guest_cmd: Node = CommandsScript.new()
	guest_cmd.state = guest_state
	guest_cmd.guest = true
	var routed: Array[StringName] = []
	guest_cmd.remote = func(action: StringName, arguments: Array) -> Variant:
		routed.append(action)
		return host_cmd.execute(OTHER, action, arguments)
	var problems: Array[String] = []
	var guest_updates: Array[bool] = []
	guest_state.house_changed.connect(func() -> void: guest_updates.append(true))
	for step: Array in [
		[&"buy_decor", ["decor_shop_chair"]],
		[&"buy_decor", ["decor_trophy_mount"]],
		[&"buy_decor", ["decor_dish_stand"]],
		[&"upgrade_house", [1]], [&"upgrade_house", [2]], [&"upgrade_house", [3]],
		[&"place_decor", ["decor_shop_chair", Vector3i.ZERO, 0]],
		[&"move_decor", [Vector3i.ZERO, Vector3i(1, 2, 2), 1, "decor_shop_chair"]],
		[&"mount_trophy", [fish_id, "decor_trophy_mount", Vector3i.ZERO, 0]],
		[&"display_dish_at", ["reed_porridge", "decor_dish_stand", Vector3i(3, 1, 0), 0]],
		[&"remove_decor", [Vector3i(1, 2, 2), "decor_shop_chair"]],
		[&"remove_decor", [Vector3i.ZERO, "decor_trophy_mount"]],
	]:
		var answer: Variant = await guest_cmd.request(step[0], step[1])
		if answer != "" or routed.back() != step[0]:
			problems.append("Guest %s failed to reach the host: %s." % [step[0], answer])
		var bytes: PackedByteArray = FarmSync.capture(host)
		FarmCommands.guest = true
		var before_updates: int = guest_updates.size()
		_fixtures._expect(problems, FarmSync.update(bytes, guest_state), "")
		_fixtures._expect(problems, guest_updates.size(), before_updates + 1)
		_fixtures._expect(problems, guest_state.house_state, host.house_state)
		_fixtures._expect(problems, guest_state.decor_found, host.decor_found)
		_fixtures._expect(problems, guest_state.fish_bags, host.fish_bags)
		_fixtures._expect(problems, guest_state.credits, host.credits)
		var direct: Array = step[1].duplicate()
		direct.insert(guest_cmd._player_index(step[0]), OTHER)
		var guest_answer: Variant = guest_state.callv(step[0], direct)
		if not str(guest_answer).begins_with("Only the host"):
			problems.append("Direct guest mutation %s was not refused: %s." % [step[0], guest_answer])
		_fixtures._expect(problems, guest_state.house_state, host.house_state)
		_fixtures._expect(problems, guest_state.decor_found, host.decor_found)
		FarmCommands.guest = false
	_fixtures._expect(problems, guest_updates.size(), routed.size())
	var before: Dictionary = host.house_state.duplicate(true)
	var refused: Variant = await guest_cmd.request(&"move_decor", [Vector3i(3, 1, 0), Vector3i(0, 0, 3), 0, "decor_dish_stand"])
	_fixtures._expect(problems, refused, "That floor is not built yet.")
	_fixtures._expect(problems, host.house_state, before)
	var fish: Array[Dictionary] = Fishing.fish_items(guest_state, OTHER)
	_fixtures._expect(problems, "" if fish.is_empty() else fish[0]["id"], fish_id)
	_fixtures._expect(problems, host.credits, 5000 - 400 - 750 - 1200 - 80 - 65 - int(House.piece("decor_shop_chair")["price"]))
	# The guest picks up a chair. The host replaces it before the guest confirms.
	_fixtures._expect(problems, host.place_decor("decor_shop_chair", Vector3i.ZERO, 0, ME), "")
	_fixtures._expect(problems, host.remove_decor(Vector3i.ZERO, ME), "")
	_fixtures._level(host, "decorating", 3, ME)
	host.decor_found["decor_shop_stool"] = 1
	_fixtures._expect(problems, host.place_decor("decor_shop_stool", Vector3i.ZERO, 0, ME), "")
	before = host.house_state.duplicate(true)
	for step: Array in [
		[&"move_decor", [Vector3i.ZERO, Vector3i(2, 2, 0), 0, "decor_shop_chair"]],
		[&"remove_decor", [Vector3i.ZERO, "decor_shop_chair"]],
	]:
		var answer: Variant = await guest_cmd.request(step[0], step[1])
		if answer == "":
			problems.append("The guest's old %s acted on the stool." % step[0])
		_fixtures._expect(problems, host.house_state, before)
	_fixtures._expect(problems, CoopSession.PROTOCOL, ProtocolPin.EXPECTED)
	FarmCommands.guest = good_guest
	guest_cmd.free()
	host_cmd.free()
	_fixtures._done(guest_state)
	_fixtures._done(host)
	return "\n".join(problems)


func test_all_decorating_training_sources_pay_at_their_unlock() -> String:
	var cases: Dictionary = {
		"decor_place_furniture": "decor_shop_chair",
		"decor_hang_wall": "decor_crew_photo",
		"decor_lay_floor": "decor_shop_rug",
		"decor_light_room": "decor_shop_lamp",
		"decor_place_plant": "decor_shop_plant",
		"decor_place_keepsake": "decor_basalt_bookend",
		"decor_place_shop": "decor_shop_chair",
		"decor_mount_trophy": "tilapia",
		"decor_display_dish": "reed_porridge",
		"decor_place_pet_bed": "decor_pet_bed",
		"decor_place_loot": "decor_gauge_block_set",
		"decor_place_ruin": "decor_mission_plaque",
		"decor_room_set": "",
		"decor_trophy_five_star": "tilapia",
		"decor_place_crafted_1": "decor_basalt_bookend",
		"decor_display_rare_dish": "reed_stew",
		"decor_trophy_rare": "lantern_koi",
		"decor_place_crafted_2": "decor_plant_cactus",
		"decor_decorate_bigger": "",
		"decor_decorate_loft": "",
		"decor_place_large": "decor_shop_wardrobe",
		"decor_fill_room": "",
		"decor_trophy_legendary": "gilded_koi",
		"decor_place_crafted_3": "decor_stone_hearth",
		"decor_decorate_storey": "",
		"decor_place_quest": "decor_quest_case",
		"decor_three_themes": "",
		"decor_all_floors": "",
		"decor_masterpiece": "decor_master_mosaic",
	}
	var problems: Array[String] = []
	_fixtures._expect(problems, cases.size(), House.training().size())
	for row: Dictionary in House.training():
		var source: String = row["source"]
		if not cases.has(source):
			problems.append("Missing placement for %s." % source)
			continue
		var gs: GameStateScript = _fixtures._state()
		var level: int = int(row["min_level"])
		_fixtures._level(gs, "decorating", level)
		_fixtures._level(gs, "building", 55)
		gs.credits = 12000
		var before: int = gs.skill_xp("decorating", ME)
		var refusal: String = _train(gs, source, cases[source])
		var paid: Array = gs.house_state["xp"].get(ME, {}).get("paid", [])
		if refusal != "" or not source in paid:
			problems.append("%s at level %d: %s. Paid %s." % [source, level, refusal, paid])
		var counts: Dictionary = gs.action_counts.get(ME, {})
		var expected_xp: int = 0
		for award: Dictionary in House.training():
			if not award["source"] in paid:
				continue
			if int(award["min_level"]) > level:
				problems.append("%s paid above the starting level for %s." % [award["source"], source])
			expected_xp += int(award["xp"])
			_fixtures._expect(problems, counts.get(award["source"], {}), {"count": 1, "xp": int(award["xp"])})
		_fixtures._expect(problems, gs.skill_xp("decorating", ME) - before, expected_xp)
		_fixtures._done(gs)
	return "\n".join(problems)


func _train(gs: GameStateScript, source: String, id: String) -> String:
	var tier: int = {
		"decor_decorate_bigger": 1, "decor_decorate_loft": 2, "decor_decorate_storey": 3,
		"decor_all_floors": 3, "decor_fill_room": 1,
	}.get(source, 0)
	for next_tier: int in range(1, tier + 1):
		var refusal: String = gs.upgrade_house(next_tier, ME)
		if refusal != "":
			return refusal
	match source:
		"decor_mount_trophy", "decor_trophy_five_star", "decor_trophy_rare", "decor_trophy_legendary":
			var refusal: String = gs.buy_decor("decor_trophy_mount", ME)
			if refusal != "":
				return refusal
			return gs.mount_trophy(_fixtures._catch(gs, id), "decor_trophy_mount", Vector3i.ZERO, 0, ME)
		"decor_display_dish", "decor_display_rare_dish":
			var refusal: String = gs.buy_decor("decor_dish_stand", ME)
			if refusal != "":
				return refusal
			var recipe: Dictionary = Cooking.recipe(id)
			_fixtures._level(gs, "cooking", int(recipe["min_level"]))
			for crop: String in recipe["ingredients"]:
				for i: int in int(recipe["ingredients"][crop]):
					gs.harvest_bin.append({"crop_id": crop, "in_spec": true})
			var result: Dictionary = preload("res://tests/helpers/cook.gd").cook(gs, id, ME)
			if not result.get("ok", false):
				return str(result)
			return gs.display_dish_at(id, "decor_dish_stand", Vector3i.ZERO, 0, ME)
		"decor_fill_room":
			for i: int in 13:
				var refusal: String = _place(gs, "decor_shop_wardrobe", Vector3i((i % 4) * 2, i / 4, 0))
				if refusal != "":
					return refusal
		"decor_room_set":
			for x: int in 3:
				var refusal: String = _place(gs, "decor_shop_chair", Vector3i(x, 0, 0))
				if refusal != "":
					return refusal
		"decor_three_themes":
			var ids: Array[String] = ["decor_shop_chair", "decor_shop_plant", "decor_basalt_bookend"]
			for x: int in ids.size():
				var refusal: String = _place(gs, ids[x], Vector3i(x, 0, 0))
				if refusal != "":
					return refusal
		"decor_all_floors":
			for floor_idx: int in 3:
				var refusal: String = _place(gs, "decor_shop_chair", Vector3i(0, 0, floor_idx))
				if refusal != "":
					return refusal
		"decor_decorate_bigger", "decor_decorate_loft", "decor_decorate_storey":
			return _place(gs, "decor_shop_chair", Vector3i(0, 0, tier - 1))
		_:
			return _place(gs, id, Vector3i.ZERO)
	return ""


func _place(gs: GameStateScript, id: String, cell: Vector3i) -> String:
	var answer: String
	match House.piece(id).get("source"):
		"shop":
			answer = gs.buy_decor(id, ME)
		"craft":
			answer = _fixtures._craft(gs, DataManager.get_record(&"fab_recipes", id, "recipes"))
		"quest":
			answer = _fixtures._complete_quest(gs)
		"ruin":
			answer = _loot_ruin(gs)
		"loot":
			var ice: WalkAreaState = gs.walk_area_state(IceCrawl.ID)
			ice.carrying = true
			answer = ice.thaw("d_frost")
			gs.walk_areas[IceCrawl.ID] = ice.to_dict()
			if answer == "":
				answer = gs.loot_walk_cache(IceCrawl.ID, "c0", ME)
		_:
			return "No acquisition for %s." % id
	if answer != "":
		return answer
	return gs.place_decor(id, cell, 0, ME)


func _loot_ruin(gs: GameStateScript) -> String:
	for step: Array in [[ColonyRuin.ID, "hab"], [ColonyRuin.ID, "lab"], [ColonyRuin.UPPER_ID, "greenhouse"], [ColonyRuin.UPPER_ID, "command"]]:
		var answer: String = gs.throw_walk_breaker(step[0], step[1], ME)
		if answer != "":
			return answer
	var keypad: String = gs.enter_walk_keypad(ColonyRuin.UPPER_ID, "kp_command", ColonyRuin.KEYPAD_CODE, ME)
	if keypad != "":
		return keypad
	for press: int in ColonyRuin.BULKHEAD_PRESSES:
		var answer: String = gs.pry_walk_bulkhead(ColonyRuin.ID, "bh_store", ME)
		if answer != "":
			return answer
	var changes: Array[bool] = []
	var listener: Callable = func() -> void: changes.append(true)
	gs.house_changed.connect(listener)
	var caches: Array = [[ColonyRuin.ID, "c_store"], [ColonyRuin.UPPER_ID, "c_command"], [ColonyRuin.UPPER_ID, "c_greenhouse"]]
	for cache: Array in caches:
		var answer: String = gs.loot_walk_cache(cache[0], cache[1], ME)
		if answer != "":
			return answer
	gs.house_changed.disconnect(listener)
	if changes.size() != caches.size():
		return "Ruin stock changes must notify the house."
	for id: String in ColonyRuin.DECOR_ITEMS:
		if gs.decor_stock(id) != 1 or gs.colony_item_count(id) != 0:
			return "%s went to the wrong inventory." % id
	return ""


func test_one_slot_rug_does_not_pay_large_piece_xp() -> String:
	var gs: GameStateScript = _fixtures._state()
	_fixtures._level(gs, "decorating", 62)
	gs.credits = 500
	var problems: Array[String] = []
	_fixtures._expect(problems, _place(gs, "decor_shop_rug", Vector3i.ZERO), "")
	_fixtures._expect(problems, gs.house_state["xp"].get(ME, {}).get("paid"), ["decor_lay_floor", "decor_place_shop"])
	_fixtures._done(gs)
	return "\n".join(problems)


func test_dome_house_first_open_camera_removal_and_pet_swap() -> String:
	var previous: Dictionary = {}
	var farm: GameStateScript = GameState
	for prop: String in ["house_state", "decor_found", "player_skill_xp", "player_places",
			"player_pets", "fish_bags", "fish_log", "fish_next_id", "dishes_held", "action_counts", "credits"]:
		previous[prop] = farm.get(prop)
	farm.house_state = House.default_state()
	farm.house_state["tier"] = 3
	farm.decor_found = {}
	farm.player_skill_xp = {}
	farm.action_counts = {}
	farm.player_places = {farm.local_player_id: [ZonePresence.DOME, 0]}
	farm.player_pets = {}
	farm.fish_bags = {}
	farm.fish_log = {}
	farm.fish_next_id = 0
	farm.dishes_held = {farm.local_player_id: {"reed_porridge": 1}}
	farm.credits = 1000
	var who: String = farm.local_player_id
	_fixtures._level(farm, "decorating", 5, who)
	var problems: Array[String] = []
	_fixtures._expect(problems, farm.grant_pet("hen", "taming", who), true)
	_fixtures._expect(problems, farm.grant_pet("rabbit", "taming", who), true)
	_fixtures._expect(problems, farm.set_active_pet("hen", who), "")
	_fixtures._expect(problems, farm.buy_decor("decor_shop_chair", who), "")
	_fixtures._expect(problems, farm.place_decor("decor_shop_chair", Vector3i.ZERO, 0, who), "")
	_fixtures._expect(problems, not _fixtures._catch(farm, "tilapia", who).is_empty(), true)

	var tree: SceneTree = Engine.get_main_loop()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.own_world_3d = true
	tree.root.add_child(viewport)
	var dome: Node3D = (load("res://scenes/dome_interior.tscn") as PackedScene).instantiate()
	viewport.add_child(dome)
	var panel: HouseUI = dome.get_node("UI/HouseUI")
	var wing: HouseWing = dome.get_node("HouseWing")
	var dome_camera: Camera3D = viewport.get_camera_3d()
	wing.opened.emit()
	await tree.process_frame
	await tree.process_frame
	var camera: Camera3D = viewport.get_camera_3d()
	_fixtures._expect(problems, panel.visible, true)
	_fixtures._expect(problems, camera != dome_camera, true)
	var chair: Node3D = wing.get_node("Pieces/Piece_decor_shop_chair")
	_fixtures._expect(problems, chair.find_children("*", "Label3D", true, false), [])
	wing._name_piece(chair)
	_fixtures._expect(problems, wing._tag.visible, true)
	_fixtures._expect(problems, wing._tag.text, "Chair")
	# The name lies in the camera's plane, so it is neither slanted nor mirrored.
	_fixtures._expect(problems, wing._tag.global_basis.is_equal_approx(camera.global_basis), true)
	for section: Array in [[HouseUI.TAB_ROOMS, "Loft"], [HouseUI.TAB_BUY, "Bunk"], [HouseUI.TAB_PLACED, "Chair"],
			[HouseUI.TAB_FISH, "Tilapia"], [HouseUI.TAB_DISHES, "Reed Porridge"]]:
		panel._show_tab(section[0])
		await tree.process_frame
		if not _has_label(panel._rows, section[1]):
			problems.append("%s missed %s." % [HouseUI.TAB_NAMES[section[0]], section[1]])
		for row: Node in panel._rows.get_children():
			var words: Control = row.get_node_or_null(^"Words")
			if words != null and (words.size.x < 280 or words.size.x > panel._rows.size.x):
				problems.append("A row of %s has width %s." % [HouseUI.TAB_NAMES[section[0]], words.size.x])
	var floor_label: Label = panel._floor_pick.get_parent().get_child(0)
	_fixtures._expect(problems, floor_label.autowrap_mode, TextServer.AUTOWRAP_OFF)
	_fixtures._expect(problems, floor_label.size.x >= floor_label.get_minimum_size().x, true)
	for floor_idx: int in 3:
		panel._floor_pick.select(floor_idx)
		panel._floor_pick.item_selected.emit(floor_idx)
		var room: Dictionary = House.rooms(3)[floor_idx]
		for y: int in int(room["h"]):
			for x: int in int(room["w"]):
				var mid := Vector3(x + 0.5, 0.0, y + 0.5) * HouseWing.CELL_M
				mid.y = floor_idx * HouseWing.STOREY_M
				var screen: Vector2 = camera.unproject_position(wing.to_global(mid))
				if not viewport.get_visible_rect().has_point(screen) or screen.x < HouseUI.PANEL_WIDTH + HouseUI.PANEL_MARGIN 						or wing.cell_at_screen(screen) != Vector2i(x, y):
					problems.append("Floor %d cell %d,%d is out of reach at %s." % [floor_idx, x, y, screen])
		for slab: Node3D in wing.get_node("Rooms").get_children():
			if slab.name.begins_with("Floor"):
				_fixtures._expect(problems, slab.visible, int(slab.get_meta(&"floor")) == floor_idx)
	panel._show_tab(HouseUI.TAB_PETS)
	_fixtures._expect(problems, _button(panel, "Place a pet bed first").disabled, true)
	_fixtures._expect(problems, farm.decor_found, {})
	panel._show_tab(HouseUI.TAB_PLACED)
	var remove: Button = _button(panel, "REMOVE")
	if remove == null:
		problems.append("The last placed piece must offer a REMOVE action.")
	else:
		remove.pressed.emit()
	_fixtures._expect(problems, farm.decor_stock("decor_shop_chair"), 1)
	_fixtures._expect(problems, farm.house_state["pieces"], [])
	_fixtures._expect(problems, farm.buy_decor("decor_pet_bed", who), "")
	_fixtures._expect(problems, farm.place_decor("decor_pet_bed", Vector3i.ZERO, 0, who), "")
	panel._show_tab(HouseUI.TAB_PETS)
	var swap: Button = _button(panel, "Swap pet")
	if swap == null:
		problems.append("A placed bed must add the Swap pet action.")
	else:
		var picker: OptionButton = swap.get_parent().get_child(0)
		for i: int in picker.item_count:
			if picker.get_item_metadata(i) == "rabbit":
				picker.select(i)
		swap.pressed.emit()
	_fixtures._expect(problems, farm.active_pet(who), "rabbit")
	_fixtures._expect(problems, farm.remove_decor(Vector3i.ZERO, who), "")
	_fixtures._expect(problems, farm.set_active_pet("hen", who), "")
	_fixtures._expect(problems, farm.active_pet(who), "hen")
	panel._close_button.pressed.emit()
	_fixtures._expect(problems, viewport.get_camera_3d(), dome_camera)

	wing.start_placement("decor_shop_chair", 2)
	_fixtures._expect(problems, viewport.get_camera_3d(), camera)
	# Another player can use the last chair while this placement is open.
	_fixtures._expect(problems, farm.place_decor("decor_shop_chair", Vector3i.ZERO, 0, who), "")
	var at: Vector2 = camera.unproject_position(wing.to_global(Vector3(7.5 * HouseWing.CELL_M, 2 * HouseWing.STOREY_M, 3.5 * HouseWing.CELL_M)))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	wing._update_ghost(at)
	_fixtures._expect(problems, wing._ghost_material.albedo_color, HouseWing.GHOST_BAD)
	viewport.push_input(click, true)
	_fixtures._expect(problems, wing.words(), "You have no Chair in stock.")
	_fixtures._expect(problems, wing.placing(), true)
	_fixtures._expect(problems, farm.remove_decor(Vector3i.ZERO, who), "")
	viewport.push_input(click, true)
	var placed: Array = farm.house_state["pieces"]
	if placed.size() != 1 or placed[0]["cell"] != Vector2i(7, 3) or placed[0]["floor"] != 2:
		problems.append("Clicking the far corner should place there: %s." % [placed])
	_fixtures._expect(problems, viewport.get_camera_3d(), dome_camera)
	if placed.size() == 1:
		wing.start_move("decor_shop_chair", Vector3i(7, 3, 2), 1, 0)
		_fixtures._expect(problems, viewport.get_camera_3d(), camera)
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		viewport.push_input(escape, true)
		_fixtures._expect(problems, viewport.get_camera_3d(), dome_camera)
	_fixtures._expect(problems, farm.buy_decor("decor_shop_rug", who), "")
	_fixtures._expect(problems, farm.place_decor("decor_shop_rug", Vector3i.ZERO, 0, who), "")
	wing.start_placement("decor_shop_rug", 0)
	_fixtures._expect(problems, is_equal_approx((wing._ghost.mesh as BoxMesh).size.y, DecorLook.height("decor_shop_rug")), true)
	_fixtures._expect(problems, DecorLook.height("decor_shop_rug") < 0.1, true)
	var sign: Label3D = wing.get_node("HouseDoor/Title")
	_fixtures._expect(problems, sign.billboard, BaseMaterial3D.BILLBOARD_ENABLED)
	viewport.free()
	for prop: String in previous:
		farm.set(prop, previous[prop])
	return "\n".join(problems)


func _has_label(rows: Node, needle: String) -> bool:
	for child: Node in rows.get_children():
		if child is Label and child.text.contains(needle):
			return true
		if _has_label(child, needle):
			return true
	return false


func _button(panel: HouseUI, title: String) -> Button:
	for row: Node in panel._rows.get_children():
		for child: Node in row.get_children():
			if child is Button and child.text == title:
				return child
	return null
