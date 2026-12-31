extends RefCounted
## A cut gem from the player's own pouch can be given, and the talk lists only those stones.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const State := preload("res://tests/test_planboard_kestrel_ui.gd")
const Network := preload("res://tests/test_coop_any_peer.gd")
const Pages := preload("res://tests/test_easier_talks.gd")
const Sizes := preload("res://tests/test_text_size.gd")
const FIRST: String = "player_1"
const SECOND: String = "player_2"
const ALREADY: String = "You have already given a gift today."


func _farm() -> GameStateScript:
	var farm: GameStateScript = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(981981)
	farm.local_player_id = FIRST
	return farm


func _cut(gem: String, day: int = 3, tenths: int = 23) -> Dictionary:
	return {
		"gem": gem, "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": day,
		"clean": true, "named": gem, "cut_tenths": tenths, "cut_grade": 80, "density": 400,
	}


func _item(row: Dictionary) -> String:
	return GemGifts.MARK + Gems.stamp(row)


func _friendship(farm: Node, who: String = FIRST) -> int:
	return int(NpcMoods.bond(farm, "bram", who)["friendship"])


func _result(farm: Node) -> Array:
	return [_friendship(farm), farm.npc_mood("bram"), farm.skill_xp("relationships", FIRST), farm.action_count("gift_npc", FIRST)]


func _give(farm: GameStateScript, row: Dictionary, who: String = FIRST) -> String:
	farm.gem_state[who] = {"stones": [row]}
	return farm.npc_gift("bram", _item(row), who)


func test_a_liked_gem_counts_as_a_liked_gift_and_another_is_neutral() -> String:
	var problems: Array[String] = []
	var ruby: Dictionary = _cut("ruby")
	for kind_name: String in ["liked", "neutral"]:
		var gem_farm: GameStateScript = _farm()
		var food_farm: GameStateScript = _farm()
		var row: Dictionary = ruby if kind_name == "liked" else _cut("emerald", 4)
		var food: String = "biscuit_reed" if kind_name == "liked" else "dust_turnip"
		var words: Dictionary = DataManager.get_raw(GemGifts.TABLE)["people"]["bram"]
		var line: String = words["liked"]["ruby"] if kind_name == "liked" else words["neutral"]
		if _give(gem_farm, row) != "" or NpcMoods.gift_reply("bram", _item(row)) != line:
			problems.append("Bram should take the %s gem and say his line." % kind_name)
		if gem_farm.gem_state.has(FIRST):
			problems.append("The last %s stone should leave no pouch entry." % kind_name)
		food_farm.harvest_bin.append({"crop_id": food, "in_spec": true})
		if food_farm.npc_gift("bram", food, FIRST) != "" or _result(gem_farm) != _result(food_farm):
			problems.append("A %s gem should count the same as a %s crop: %s / %s." % [kind_name, food, _result(gem_farm), _result(food_farm)])
		var memory: Array = NpcMoods.bond(gem_farm, "bram", FIRST)["memory"]
		var liked_memory: bool = memory.any(func(entry: Dictionary) -> bool: return entry["kind"] == "gift_liked")
		if liked_memory != (kind_name == "liked") or NpcMoods.gift_kind("bram", _item(row)) != kind_name:
			problems.append("The %s gem was remembered wrong." % kind_name)
		gem_farm.free()
		food_farm.free()
	for npc_id: String in NpcMoods.IDS:
		for gem_id: String in Gems.data().gems:
			var kind_name: String = NpcMoods.gift_kind(npc_id, GemGifts.MARK + gem_id)
			if kind_name != "liked" and kind_name != "neutral":
				problems.append("%s dislikes %s." % [npc_id, gem_id])
	return "\n".join(problems)


func test_refusals_change_nothing() -> String:
	var problems: Array[String] = []
	var rough: Dictionary = {"gem": "ruby", "carat_tenths": 24, "clarity": 500, "place": "mine_crawl", "day": 3}
	var named: Dictionary = rough.duplicate()
	named["named"] = "ruby"
	var clean: Dictionary = named.duplicate()
	clean["clean"] = true
	var stale: Dictionary = _cut("ruby", 8)
	for row: Dictionary in [rough, named, clean, stale]:
		var farm: GameStateScript = _farm()
		var held: Dictionary = row if row != stale else _cut("ruby", 3)
		farm.gem_state[FIRST] = {"stones": [held]}
		var before: Array = Gems.pouch(farm, FIRST).duplicate(true)
		var answer: String = farm.npc_gift("bram", _item(row), FIRST)
		if answer != Gems.STALE_TEXT or Gems.pouch(farm, FIRST) != before or farm.gem_state.has(FIRST) == false:
			problems.append("A stone that cannot be given changed the pouch: %s / %s." % [answer, Gems.stamp(held)])
		if NpcMoods.gifted_today(farm, "bram", FIRST) or farm.action_count("gift_npc", FIRST) != 0:
			problems.append("A refused stone used up the day or paid.")
		farm.free()
	var other: GameStateScript = _farm()
	var stone: Dictionary = _cut("ruby", 5)
	other.gem_state[SECOND] = {"stones": [stone]}
	if other.npc_gift("bram", _item(stone), FIRST) != Gems.STALE_TEXT or Gems.pouch(other, SECOND).size() != 1:
		problems.append("Someone else's stone was taken or the refusal was wrong.")
	other.free()
	var day: GameStateScript = _farm()
	var first: Dictionary = _cut("ruby", 6)
	var second: Dictionary = _cut("emerald", 6)
	day.gem_state[FIRST] = {"stones": [second, first]}
	if day.npc_gift("bram", _item(first), FIRST) != "":
		problems.append("The first gem of the day should be taken.")
	var xp: int = day.skill_xp("relationships", FIRST)
	var friends: int = _friendship(day)
	if day.npc_gift("bram", _item(second), FIRST) != ALREADY or Gems.pouch(day, FIRST) != [second]:
		problems.append("A second gem the same day must be refused and the stone kept.")
	if day.skill_xp("relationships", FIRST) != xp or _friendship(day) != friends:
		problems.append("A second gem the same day paid.")
	day.free()
	var mixed: GameStateScript = _farm()
	mixed.harvest_bin.append({"crop_id": "biscuit_reed", "in_spec": true})
	mixed.gem_state[FIRST] = {"stones": [_cut("ruby", 7)]}
	if mixed.npc_gift("bram", "biscuit_reed", FIRST) != "" or mixed.npc_gift("bram", _item(_cut("ruby", 7)), FIRST) != ALREADY:
		problems.append("A crop and a gem share the one gift for the day.")
	if Gems.pouch(mixed, FIRST).size() != 1:
		problems.append("The gem should still be in the pouch after the crop.")
	mixed.free()
	var plated: GameStateScript = _farm()
	plated.dishes_held = {FIRST: {"reed_loaf": 1}}
	if _give(plated, first) != "" or plated.npc_gift("bram", "reed_loaf", FIRST) != ALREADY:
		problems.append("A gem and a dish share the one gift for the day.")
	if plated.dishes_held[FIRST] != {"reed_loaf": 1}:
		problems.append("The dish should still be held after the gem.")
	plated.free()
	return "\n".join(problems)


func test_two_identical_stones_lose_only_one() -> String:
	var problems: Array[String] = []
	var farm: GameStateScript = _farm()
	var one: Dictionary = _cut("ruby", 2)
	farm.gem_state[FIRST] = {"stones": [one, one.duplicate(true)]}
	if farm.npc_gift("bram", _item(one), FIRST) != "" or Gems.pouch(farm, FIRST).size() != 1:
		problems.append("One of the two matching stones should remain.")
	elif Gems.stamp(Gems.pouch(farm, FIRST)[0]) != Gems.stamp(one):
		problems.append("The remaining stone is not the match that was kept.")
	farm.free()
	var missed: GameStateScript = _farm()
	missed.gem_state[FIRST] = {"stones": [_cut("opal", 2)], "missed": 1}
	if missed.npc_gift("bram", _item(_cut("opal", 2)), FIRST) != "":
		problems.append("A counted miss should still allow the gift.")
	elif not missed.gem_state.has(FIRST) or not Gems.pouch(missed, FIRST).is_empty() or Gems.missed(missed, FIRST) != 1:
		problems.append("An empty pouch with a miss should keep the entry, as a sale does.")
	missed.free()
	return "\n".join(problems)


func test_a_guests_gift_comes_from_the_guests_pouch() -> String:
	var stone: Dictionary = _cut("watermelon_tourmaline", 1000000000, 1000)
	stone["carat_tenths"] = 1000
	stone["clarity"] = 1000
	stone["place"] = "aquifer_crawl"
	var item: String = _item(stone)
	if item.length() <= CoopSession.MAX_TEXT:
		return "The fixture must exceed the normal guest text limit."
	if CoopSession.plain_arguments(["bram", item], CoopSession.MAX_PLAYERS, "npc_show"):
		return "A long stamp must still exceed the limit for other commands."
	var network := Network.new()
	var host: Node = network._host()
	var guest: Node = network._guest(host)
	var farm: Node = host.commands.state
	farm.gem_state[FIRST] = {"stones": [stone.duplicate(true)]}
	farm.gem_state[SECOND] = {"stones": [stone.duplicate(true)]}
	var answer: Array = network._request(guest, &"npc_gift", ["bram", item])
	if not network._until(func() -> bool: return not answer.is_empty()) or answer != [""]:
		return network._finish("The host should take the guest's stone. Got %s." % [answer])
	if Gems.pouch(farm, FIRST) != [stone] or not Gems.pouch(farm, SECOND).is_empty():
		return network._finish("The gift took the wrong pouch.")
	if not NpcMoods.gifted_today(farm, "bram", SECOND) or NpcMoods.gifted_today(farm, "bram", FIRST):
		return network._finish("The day's gift was stamped on the wrong player.")
	return network._finish("")


func test_a_gem_gift_is_saved_and_an_old_save_still_loads() -> String:
	var problems: Array[String] = []
	var farm: GameStateScript = _farm()
	var loaded: GameStateScript = _farm()
	var old: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	old["npc_bonds"] = {FIRST: {"bram": {"friendship": 12, "day": 0, "gained": 5,
		"fired": {"gift": 0, "6": 0}, "memory": [{"day": 0, "kind": "gift_liked"}], "offer": {}, "declined": {}}}}
	var why: String = loaded.farm_from_dict(old)
	if why != "" or _friendship(loaded) != 12 or NpcMoods.gift_known(loaded, "bram", _item(_cut("ruby")), FIRST) != "":
		problems.append("The old gift save did not load correctly. " + why)
	var row: Dictionary = _cut("ruby", 4)
	if _give(farm, row) != "":
		problems.append("The ruby should be given before the save.")
	var saved: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
	why = loaded.farm_from_dict(saved)
	var later: Dictionary = _cut("ruby", 15)
	if why != "" or NpcMoods.gift_known(loaded, "bram", _item(later), FIRST) != "liked":
		problems.append("The farm did not load the gem gift. " + why)
	var fired: Dictionary = NpcMoods.bond(loaded, "bram", FIRST)["fired"]
	if not fired.has(NpcMoods.GAVE + "gem:ruby"):
		problems.append("The save should remember gave:gem:ruby.")
	for key: String in fired:
		if key.contains("|"):
			problems.append("A stamp was saved: " + key)
	farm.free()
	loaded.free()
	return "\n".join(problems)


func test_a_broken_gift_table_is_refused() -> String:
	var live: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_gifts.json"))
	if GemGifts.problem(live) != "" or GemGifts.problem(DataManager.get_raw(GemGifts.TABLE)) != "":
		return "The shipped table was refused: " + GemGifts.problem(live)
	var problems: Array[String] = []
	var edits: Dictionary = {
		"a missing person": func(table: Dictionary) -> void: table.people.erase("lin"),
		"an unknown person": func(table: Dictionary) -> void: table.people["doc"] = table.people.bram.duplicate(true),
		"an unknown gem": func(table: Dictionary) -> void: table.people.bram.liked["glass"] = "Hello.",
		"one liker": func(table: Dictionary) -> void: table.people.kestrel.liked.erase("star_sapphire"),
		"an empty neutral line": func(table: Dictionary) -> void: table.people.bram.neutral = " ",
		"a list of likes": func(table: Dictionary) -> void: table.people.bram.liked = ["ruby"],
		"an unknown key": func(table: Dictionary) -> void: table.people.bram["extra"] = "no",
	}
	for what: String in edits:
		var broken: Dictionary = (live as Dictionary).duplicate(true)
		edits[what].call(broken)
		if GemGifts.problem(broken) == "":
			problems.append("Accepted %s." % what)
	return "\n".join(problems)


func test_the_talk_lists_only_cut_stones_at_both_sizes() -> String:
	return await State.new()._with_state(func() -> String: return await _talk_screens())


func _talk_screens() -> String:
	var pages := Pages.new()
	var state := State.new()
	var root: Window = state._tree().root
	var size_before: Vector2i = root.size
	var scale_before: Vector2i = root.content_scale_size
	var errors: Array[String] = []
	pages._stage()
	var who: String = GameState.local_player_id
	var ruby: Dictionary = _cut("ruby", 3)
	var stones: Array = [ruby, ruby.duplicate(true)]
	var day: int = 4
	for gem: String in ["emerald", "opal", "peridot", "dustrose", "frostlight"]:
		stones.append(_cut(gem, day))
		day += 1
	var rough: Dictionary = {"gem": "ruby", "carat_tenths": 24, "clarity": 400, "place": "mine_crawl", "day": 20}
	var named: Dictionary = _cut("opal", 21)
	named.erase("clean")
	named.erase("cut_tenths")
	named.erase("cut_grade")
	var clean: Dictionary = _cut("emerald", 22)
	clean.erase("cut_tenths")
	clean.erase("cut_grade")
	stones.append_array([rough, named, clean])
	var hidden: Array[String] = [_item(rough), _item(named), _item(clean)]
	GameState.harvest_bin.assign([{"crop_id": "lensberry", "in_spec": true}])
	GameState.dishes_held = {who: {"reed_loaf": 1}}
	GameState.gem_state[who] = {"stones": stones}
	var fired: Dictionary = NpcMoods.bond(GameState, "bram", who, true)["fired"]
	fired[NpcMoods.GAVE + "gem:ruby"] = 0
	fired[NpcMoods.GAVE + "gem:emerald"] = 0
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		root.size = dim
		root.content_scale_size = GameSettings.units_for(dim)
		var talk: ConversationUI = pages._talk("bram")
		talk._path.assign([ConversationUI.GIFT])
		talk._return_to = ConversationUI.BACK
		talk._refresh()
		await Sizes.new()._frames()
		var seen: Array[String] = []
		var guard: int = 0
		while talk._picking_gift and guard < 6:
			guard += 1
			if talk._actions.columns != 4 or talk._choices.size() > 5:
				errors.append("%s crowded the list (%d)." % [dim, talk._choices.size()])
			var outside: String = Sizes.new()._outside(talk)
			if outside != "":
				errors.append("%s %s" % [dim, outside])
			for key: Button in talk._choices:
				if talk._scroll.is_ancestor_of(key) or key.get_global_rect().intersects(talk._scroll.get_global_rect()):
					errors.append("%s put a tile in the scrolling text." % dim)
				if not key.has_meta(&"item"):
					continue
				if key.get_theme_color(&"font_focus_color") != Color.TRANSPARENT:
					errors.append("%s tinted focused text." % dim)
				var id: String = str(key.get_meta(&"item"))
				if id in seen:
					errors.append("Repeated %s." % id)
				seen.append(id)
				if not id.begins_with(GemGifts.MARK):
					continue
				var row: Dictionary = key.get_meta(&"row")
				var line: String = "%s, %s, in your gem pouch" % [Gems.label(row), Gems.carats(row)]
				var note: String = {"ruby": "they liked this", "emerald": "they were polite about this"}.get(row.gem, "")
				if note != "":
					line += " (%s)" % note
				if str(key.get_meta(&"stop")) != line or str(key.get_meta(&"detail")) != line:
					errors.append("Tile line: " + str(key.get_meta(&"stop")))
				var art := key.get_child(0) as TextureRect
				if art == null or art.texture != Gems.picture_of(row) or art.texture == null:
					errors.append("Missing cut picture for " + str(row.gem))
				if int(key.get_meta(&"count")) != (2 if row.gem == "ruby" and row.day == 3 else 1):
					errors.append("Wrong count for " + str(row.gem))
			for device: String in ["keyboard", "controller", "mouse"]:
				var missed: String = _reach(talk, device)
				if missed != "":
					errors.append("%s %s %s" % [dim, device, missed])
			var more: Button = state._find_button(talk, ConversationUI.MORE)
			if more == null:
				break
			var pressed: String = await state._press(more)
			if pressed != "":
				errors.append(pressed)
				break
		if seen.size() < 2 or seen[0] != "lensberry" or seen[1] != "reed_loaf":
			errors.append("%s should list the crop and the dish first: %s." % [dim, seen])
		var gems: Array[String] = []
		for id: String in seen:
			if id.begins_with(GemGifts.MARK):
				gems.append(id)
		if gems.size() != 6 or gems[0] != _item(ruby):
			errors.append("%s listed %d gems, wanted the six cut stones." % [dim, gems.size()])
		for id: String in hidden:
			if id in seen:
				errors.append("%s listed a stone that is not cut." % dim)
		talk._reply = "A long answer. ".repeat(80)
		talk._refresh()
		await Sizes.new()._frames()
		var at: int = talk._scroll.scroll_vertical
		var down := InputEventKey.new()
		down.keycode = KEY_PAGEDOWN
		down.pressed = true
		talk._input(down)
		if talk._scroll.scroll_vertical <= at:
			errors.append("%s did not scroll the long answer." % dim)
		talk.free()
	var giver: ConversationUI = pages._talk("bram")
	giver._path.assign([ConversationUI.GIFT])
	giver._refresh()
	await Sizes.new()._frames()
	var ruby_key: Button = null
	for key: Button in giver._choices:
		if str(key.get_meta(&"item", "")).begins_with(GemGifts.MARK + "ruby|"):
			ruby_key = key
	if ruby_key == null:
		errors.append("The ruby tile was not on the first page.")
	else:
		var before_count: int = Gems.pouch(GameState, who).size()
		var gave: String = await state._press(ruby_key)
		if gave != "" or giver._reply != NpcMoods.gift_reply("bram", _item(ruby)) or Gems.pouch(GameState, who).size() != before_count - 1:
			errors.append("Pressing the ruby should give one stone and say Bram's line. %s" % giver._reply)
	giver.free()
	root.size = size_before
	root.content_scale_size = scale_before
	return "\n".join(errors)


func _reach(talk: ConversationUI, device: String) -> String:
	if device == "mouse":
		for key: Button in talk._choices:
			var move := InputEventMouseMotion.new()
			move.position = key.get_global_rect().get_center()
			move.global_position = move.position
			talk.get_viewport().push_input(move, true)
			if not key.is_hovered() or key.disabled:
				return "missed " + key.text
		return ""
	var reached: Array[Control] = []
	for i: int in talk._stops.size():
		if device == "controller":
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_DPAD_DOWN
			pad.pressed = true
			talk._input(pad)
		else:
			var key := InputEventKey.new()
			key.keycode = KEY_TAB
			key.pressed = true
			talk.get_viewport().push_input(key)
		reached.append(talk.get_viewport().gui_get_focus_owner())
	for key: Button in talk._choices:
		if key not in reached or key.disabled:
			return "missed " + key.text
	return ""


func test_only_a_stone_stamp_may_be_long() -> String:
	var problems: Array[String] = []
	var most: int = CoopSession.MAX_GEM_TEXT
	var long_stamp: String = "x".repeat(most)
	var calls: Dictionary[String, Array] = {
		"sell_gem": ["gemlight", 0, long_stamp], "fill_gem_order": ["diner", "0/0", long_stamp],
		"name_gem": [0, long_stamp, "ruby", 1],
		"weigh_gem": [0, long_stamp, 10, 0], "clean_gem": [0, long_stamp],
		"cut_gem": [0, long_stamp, "bright", 400, 100],
		"gem_case_put": [long_stamp], "gem_case_take": ["ruby", long_stamp],
		"set_gem": [1, long_stamp],
		"npc_gift": ["bram", GemGifts.MARK + "x".repeat(most - GemGifts.MARK.length())],
	}
	for action: String in calls:
		var arguments: Array = calls[action]
		var at: int = {"sell_gem": 2, "fill_gem_order": 2, "gem_case_put": 0}.get(action, 1)
		if not CoopSession.plain_arguments(arguments, CoopSession.MAX_PLAYERS, action):
			problems.append("%s should take a stamp of %d letters." % [action, most])
		var longer: Array = arguments.duplicate()
		longer[at] = str(arguments[at]) + "x"
		if CoopSession.plain_arguments(longer, CoopSession.MAX_PLAYERS, action):
			problems.append("%s should refuse a stamp over %d letters." % [action, most])
		var misplaced: Array = ["ruby"] + arguments if at == 0 else arguments.duplicate()
		misplaced[1 if at == 0 else 0] = arguments[at]
		if CoopSession.plain_arguments(misplaced, CoopSession.MAX_PLAYERS, action):
			problems.append("%s should refuse a long text anywhere but the stamp." % action)
	return "\n".join(problems)


func test_a_guest_can_clean_a_stone_with_a_long_stamp() -> String:
	var stone: Dictionary = _cut("watermelon_tourmaline", 10, 100)
	stone["place"] = "aquifer_crawl"
	for key: String in ["clean", "cut_tenths", "cut_grade"]:
		stone.erase(key)
	var seen: String = Gems.stamp(stone)
	if seen.length() <= CoopSession.MAX_TEXT:
		return "The fixture must exceed the normal guest text limit, got %d." % seen.length()
	var network := Network.new()
	var host: Node = network._host()
	var guest: Node = network._guest(host)
	var farm: Node = host.commands.state
	farm.gem_state[SECOND] = {"stones": [stone]}
	farm.player_places[SECOND] = [ZonePresence.DOME, 0]
	var answer: Array = network._request(guest, &"clean_gem", [0, seen])
	if not network._until(func() -> bool: return not answer.is_empty()):
		return network._finish("The host dropped the guest instead of answering.")
	if answer != [""]:
		return network._finish("The host refused to clean the stone: %s" % [answer])
	if not farm.gem_state[SECOND].stones[0].get("clean", false):
		return network._finish("The guest's stone is not clean on the host.")
	return network._finish("")
