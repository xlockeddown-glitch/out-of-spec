extends "res://tests/coop_farm.gd"
## Rough gem stones: the data, the draw, every way to find one, the pouch, saves, sales and screens.

const ME := GameState.HOST_PLAYER_ID
const Miner: GDScript = preload("res://tests/helpers/miner.gd")
const SEED: int = 384
const IDS: Array[String] = ["ruby", "star_sapphire", "emerald", "opal", "alexandrite", "watermelon_tourmaline",
	"cats_eye", "peridot", "dustrose", "frostlight", "duskglass", "tidestone", "emberheart", "ringlight"]


func _bare(seed_value: int = SEED) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed_value)
	gs.tools["stone_pickaxe"] = 1
	gs.add_skill_xp(ME, "hand_mining", gs.xp_for_level(99))
	return gs


func _day_with(place: String, spot: String, want: bool = true, from: int = 1, seed_value: int = SEED) -> int:
	for day: int in range(from, from + 400):
		if Gems.roll(seed_value, place, spot, day).is_empty() != want:
			return day
	return -1


func _set_day(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)


func _stone(gem: String, carat_tenths: int = 24, clarity: int = 500) -> Dictionary:
	return {"gem": gem, "carat_tenths": carat_tenths, "clarity": clarity, "place": "mine_crawl", "day": 3}


func _node(area_id: String, kind: String) -> String:
	for row: Dictionary in WalkArea.get_area(area_id).nodes:
		if row.kind == kind:
			return row.id
	return ""


func test_data_is_sound() -> String:
	var gems: Dictionary = Gems.data().gems
	if gems.keys() != IDS:
		return "The fourteen gems are wrong: %s" % [gems.keys()]
	var places: Dictionary = {}
	var art: Dictionary = {}
	var kinds: Dictionary = {}
	for id: String in gems:
		kinds[gems[id].rough] = kinds.get(gems[id].rough, 0) + 1
	for words: String in kinds:
		var shared: String = Gems.data().shared_icons.get(words, "")
		if (kinds[words] > 1) != (shared != ""):
			return "%s must have a shared picture only if several gems use the name." % words
		if shared != "":
			art[shared] = true
			if not load(shared) is Texture2D:
				return "%s has no shared picture." % words
	if not kinds.has_all(Gems.data().shared_icons.keys()):
		return "A shared picture is for a rough name no gem has."
	for id: String in gems:
		for path: String in [gems[id].model, gems[id].icon]:
			if art.has(path) or not ResourceLoader.exists(path):
				return "%s has missing or shared art: %s" % [id, path]
			art[path] = true
		if Gems.picture(id) == null:
			return "%s has no picture." % id
		if gems[id].places.is_empty() or not str(gems[id].rough).begins_with("Rough "):
			return "%s needs a rough name and a place." % id
		for place: String in gems[id].places:
			places.get_or_add(place, []).append(id)
	var wanted: Array[String] = ["lava_tubes", "colony_mine", Gems.POCKET_PLACE, GritSieve.RIVER, IceCrawl.ID,
		MoonDepth.ZONE, BeltDepth.ZONE]
	for area: String in HandMining.NODES:
		if _node(area, "crystal") != "":
			wanted.append(area)
	for place: String in wanted:
		if not places.has(place):
			return "No gems at " + place
	for place: String in places:
		var here: Array = places[place]
		if place not in wanted or here.size() < 3 or here.size() > 5:
			return "%s has a bad list: %s" % [place, here]
		if here.filter(func(id: String) -> bool: return gems[id].rough == "Rough green stone").size() == 1:
			return "Only one green stone at " + place
	return ""


func test_the_draw_is_steady_and_near_the_rates() -> String:
	var seen: Dictionary = {}
	var chances: Dictionary = Gems.data().get("place_chance_pct", {})
	for place: String in ["mine_crawl", "lava_crawl", "valles_crawl", "aquifer_crawl", "olympus_crawl", "singing_cave",
			"lower_gallery", "deep_lockers", "lava_tubes", "colony_mine", Gems.POCKET_PLACE, GritSieve.RIVER,
			IceCrawl.ID, MoonDepth.ZONE, BeltDepth.ZONE]:
		var found: int = 0
		for day: int in 3000:
			var row: Dictionary = Gems.roll(SEED, place, "spot", day)
			if row != Gems.roll(SEED, place, "spot", day):
				return "The same question gave two answers."
			if row.is_empty():
				continue
			found += 1
			seen[row.gem] = true
			if row.carat_tenths < 8 or row.carat_tenths > 60 or row.clarity < 0 or row.clarity > 1000:
				return "A stone is out of range: %s" % row
		var listed: Variant = chances.get(place)
		var want: int = int(listed) if listed is float or listed is int else (25 if place == Gems.POCKET_PLACE else 12)
		if absf(found / 30.0 - want) > 2.5:
			return "%s gave %.1f in 100." % [place, found / 30.0]
	if seen.size() != IDS.size():
		return "Some gems never come up: %s" % [seen.keys()]
	var day_a: int = _day_with("mine_crawl", "a")
	if Gems.roll(SEED, "mine_crawl", "a", day_a) == Gems.roll(SEED, "mine_crawl", "a", _day_with("mine_crawl", "a", true, day_a + 1)):
		return "Another day gave the same stone."
	return "Ice gave a stone." if Gems.known_place("ice") or not Gems.roll(SEED, "ice", "a", 1).is_empty() else ""


func test_crawl_seams_give_one_stone_and_ice_none() -> String:
	var held: float = GameClock.elapsed_days
	var spots: Dictionary = CoopWalkers.in_area.duplicate()
	var problem := ""
	var crystal: String = _node("mine_crawl", "crystal")
	var gs := _bare()
	var said: Array[String] = []
	gs.gem_notice.connect(func(words: String) -> void: said.append(words))
	var day: int = _day_with("mine_crawl", crystal)
	_set_day(day)
	var why: String = Miner.mine(gs, "mine_crawl", crystal, ME)
	var want: Dictionary = Gems.roll(SEED, "mine_crawl", crystal, day)
	if why != "" or Gems.pouch(gs, ME) != [want]:
		problem = "A crawl seam gave no stone: '%s' %s" % [why, gs.gem_state]
	elif said != ["You found a %s. It's in your gem pouch." % Gems.rough(want.gem).to_lower()]:
		problem = "The find was not told once: %s" % [said]
	if problem == "":
		Gems.find(gs, "mine_crawl", crystal, ME)
		if Gems.pouch(gs, ME).size() != 1 or said.size() != 1:
			problem = "One seam gave two stones in a day."
	if problem == "":
		Gems.sell(gs, ME, 0, Gems.stamp(want))
		var again: String = Miner.mine(gs, "mine_crawl", crystal, ME)
		if again != Miner.TAKEN or not Gems.pouch(gs, ME).is_empty() or said.size() != 1:
			problem = "A sold stone's seam paid again: '%s' %s" % [again, gs.gem_state]
	if problem == "":
		var ice_area := ""
		for area: String in HandMining.NODES:
			if _node(area, "ice") != "":
				ice_area = area
				break
		var ice: String = _node(ice_area, "ice") if ice_area != "" else ""
		var other := _bare()
		other.tools["ice_pickaxe"] = 1
		var mined: int = 0
		var from: int = 1
		for turn: int in 5:
			# Days on which a crystal seam here would have held a stone.
			var ice_day: int = _day_with(ice_area, ice, true, from)
			from = ice_day + 7
			_set_day(ice_day)
			var had: String = var_to_str([other.walk_collectibles, other.stone, other.crystal_ore])
			if Miner.mine(other, ice_area, ice, ME) == "" and var_to_str([other.walk_collectibles, other.stone, other.crystal_ore]) != had:
				mined += 1
		if mined == 0:
			problem = "No ice seam was mined and paid."
		elif not other.gem_state.is_empty():
			problem = "Ice gave a stone."
		other.free()
	CoopWalkers.in_area = spots
	GameClock.elapsed_days = held
	gs.free()
	return problem


func test_depth_seams_give_a_stone() -> String:
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		gs.rover_zone = ZoneDepth.ZONE
		gs.rover_depth = 1
		gs.trip_on_foot = true
		gs.player_places[ME] = [ZoneDepth.ZONE, 1]
		gs.tools["stone_pickaxe"] = 1
		gs.tools["crystal_pickaxe"] = 1
		gs.add_skill_xp(ME, "hand_mining", gs.xp_for_level(99))
		for day: int in range(1, 600):
			for seam: Dictionary in HandMining.zone_seams(ZoneDepth.ZONE, gs.world_seed, 1, day):
				if seam.node.kind != "crystal" or Gems.roll(gs.world_seed, "lava_tubes", seam.id, day).is_empty():
					continue
				_set_day(day)
				var layout: Dictionary = ZoneDepth.layout(gs.world_seed, ZoneDepth.ZONE, 1, day)
				var at: Vector3 = TunnelRock.at_in(layout.grid, seam.cell)
				_host_end.commands.walkers._put_in_zone(ME, ZoneDepth.ZONE, 1, [at.x, at.y, at.z, 0.0, 0.0])
				var result: Dictionary = gs.take_find_result(seam.id, day, ME)
				if Gems.pouch(gs, ME) != [Gems.roll(gs.world_seed, "lava_tubes", seam.id, day)]:
					return "A depth seam gave no stone: %s" % [result]
				return ""
		return "No day had a crystal seam with a stone.")


func test_colony_mine_seams_give_a_stone() -> String:
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		gs.rover_zone = MineDepth.ZONE
		gs.trip_on_foot = true
		gs.tools["stone_pickaxe"] = 1
		gs.tools["crystal_pickaxe"] = 1
		gs.add_skill_xp(ME, "hand_mining", gs.xp_for_level(99))
		for day: int in range(1, 600):
			_set_day(day)
			for depth: int in range(1, MineDepth.MAX_DEPTH + 1):
				for seam: Dictionary in HandMining.zone_seams(MineDepth.ZONE, gs.world_seed, depth, day):
					if seam.node.kind != "crystal" or Gems.roll(gs.world_seed, "colony_mine", seam.id, day).is_empty():
						continue
					var layout: Dictionary = MineDepth.layout(gs.world_seed, depth, day)
					var at: Vector3 = TunnelRock.at_in(layout.grid, seam.cell)
					gs.rover_depth = depth
					gs.player_places[ME] = [MineDepth.ZONE, depth]
					gs.rover_transforms[GameState.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
					_host_end.commands.walkers._put_in_zone(ME, MineDepth.ZONE, depth, [at.x, at.y, at.z, 0.0, 0.0])
					var result: Dictionary = gs.take_find_result(seam.id, day, ME)
					if Gems.pouch(gs, ME) != [Gems.roll(gs.world_seed, "colony_mine", seam.id, day)]:
						return "A Colony Mine seam gave no stone: %s" % [result]
					return ""
		return "No day had a Colony Mine crystal seam with a stone.")


func test_ore_pockets_give_a_stone_and_the_river_does_not() -> String:
	var held: float = GameClock.elapsed_days
	var gs := _bare()
	var problem := "No pocket could be dug."
	for at: Vector2i in OrePocket.cells(SEED):
		var spot: String = "%d,%d" % [at.x, at.y]
		if gs.dig_problem(at) != "":
			continue
		var day: int = _day_with(Gems.POCKET_PLACE, spot)
		_set_day(day)
		var why: String = gs.dig(Vector3i(at.x, 0, at.y), ME)
		problem = "" if why == "" and Gems.pouch(gs, ME) == [Gems.roll(SEED, Gems.POCKET_PLACE, spot, day)] else "A pocket gave no stone: '%s'" % why
		break
	if problem == "":
		# The river and pump settling counts a pocket on ground dug to the bottom as found.
		var before: Dictionary = gs.gem_state.duplicate(true)
		var buried: Vector2i = OrePocket.NONE
		for at: Vector2i in OrePocket.cells(SEED):
			if not gs.found_pockets.has(at):
				buried = at
				break
		gs.dug[buried] = Terrain.MAX_DIG_STEPS
		_set_day(_day_with(Gems.POCKET_PLACE, "%d,%d" % [buried.x, buried.y]))
		RiverSave.settle(gs)
		if not gs.found_pockets.has(buried):
			problem = "The river path did not count the pocket as found."
		elif gs.gem_state != before:
			problem = "A found pocket with no dig gave a stone."
	GameClock.elapsed_days = held
	gs.free()
	return problem


func test_a_full_pouch_says_so_and_the_ore_still_pays() -> String:
	var held: float = GameClock.elapsed_days
	var spots: Dictionary = CoopWalkers.in_area.duplicate()
	var crystal: String = _node("mine_crawl", "crystal")
	var gs := _bare()
	var said: Array[String] = []
	gs.gem_notice.connect(func(words: String) -> void: said.append(words))
	for i: int in Gems.limit():
		gs.gem_state.get_or_add(ME, {}).get_or_add("stones", []).append(_stone("ruby", 8 + i))
	Gems.saw(gs)
	_set_day(_day_with("mine_crawl", crystal))
	var ore: int = gs.crystal_ore
	var why: String = Miner.mine(gs, "mine_crawl", crystal, ME)
	var problem := ""
	if why != "" or gs.crystal_ore <= ore:
		problem = "The ore did not pay: '%s'" % why
	elif Gems.pouch(gs, ME).size() != Gems.limit() or said != [Gems.FULL_TEXT]:
		problem = "A full pouch was not told: %s" % [said]
	CoopWalkers.in_area = spots
	GameClock.elapsed_days = held
	gs.free()
	return problem


func test_finds_count_each_kind_of_stone() -> String:
	var gs := _bare()
	gs.gem_state = {ME: {"stones": [_stone("emerald"), _stone("emerald", 30)]}}
	var rows: Array = Notebook.held(gs, ME).filter(func(item: Dictionary) -> bool: return item.id.begins_with("gem:"))
	var problem := ""
	if rows.size() != 1 or rows[0].count != "2":
		problem = "Two stones of one kind are not one row of two: %s" % [rows]
	gs.gem_state = {ME: {"stones": [_stone("emerald"), _stone("peridot")]}}
	rows = Notebook.held(gs, ME).filter(func(item: Dictionary) -> bool: return item.id.begins_with("gem:"))
	if problem == "" and (rows.size() != 1 or rows[0].count != "2"):
		problem = "Two rough green stones must be one row, or the rows say they are different gems: %s" % [rows]
	gs.gem_state = {ME: {"stones": [_stone("emerald"), _stone("ruby")]}}
	rows = Notebook.held(gs, ME).filter(func(item: Dictionary) -> bool: return item.id.begins_with("gem:"))
	if problem == "" and rows.size() != 2:
		problem = "A green stone and a red stone must be two rows: %s" % [rows]
	if problem == "" and (str(rows).containsn("emerald") or str(rows).containsn("ruby")):
		problem = "A row shows a gem's real name: %s" % [rows]
	gs.free()
	return problem


func test_a_crowded_farm_still_loads_and_sold_out_players_leave_the_list() -> String:
	var held: float = GameClock.elapsed_days
	var spots: Dictionary = CoopWalkers.in_area.duplicate()
	var crystal: String = _node("mine_crawl", "crystal")
	var gs := _bare()
	for i: int in Cooking.MAX_PLAYERS_SAVED:
		gs.gem_state["player_%d" % (i + 100)] = {"stones": [_stone("ruby")]}
	_set_day(_day_with("mine_crawl", crystal))
	var why: String = Miner.mine(gs, "mine_crawl", crystal, ME)
	var problem := ""
	if why != "" or gs.gem_state.size() != Cooking.MAX_PLAYERS_SAVED:
		problem = "A player was added past the save's cap: '%s' %d" % [why, gs.gem_state.size()]
	if problem == "":
		var other := _bare()
		problem = other.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))
		other.free()
	if problem == "":
		Gems.sell(gs, "player_100", 0, Gems.stamp(_stone("ruby")))
		gs.gem_state["player_101"]["missed"] = 1
		Gems.sell(gs, "player_101", 0, Gems.stamp(_stone("ruby")))
		if gs.gem_state.has("player_100") or gs.gem_state.get("player_101") != {"stones": [], "missed": 1}:
			problem = "Only an entry with nothing to remember is dropped."
	CoopWalkers.in_area = spots
	GameClock.elapsed_days = held
	gs.free()
	return problem


func test_a_rejoin_and_a_resync_keep_the_pouch_and_tell_nothing() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var stones: Array = [_stone("ruby"), _stone("opal", 30)]
		gs.gem_state[who] = {"stones": stones.duplicate(true), "missed": 1}
		gs.gem_pouch_changed.emit()
		if not _sent(guest.commands.state, gs):
			return "The stones did not reach the guest."
		var back := _session()
		back.profile._key = guest.profile.card().key
		guest.leave()
		_stopped.clear()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "Guest did not leave."
		var farm: GameStateScript = back.commands.state
		var said: Array[String] = []
		farm.gem_notice.connect(func(words: String) -> void: said.append(words))
		var sync := _watch(back)
		back.join(LOCAL, _host_end.port())
		if not _both(func() -> bool: return sync.has_farm()) or farm.local_player_id != who:
			return "Guest could not rejoin."
		if Gems.pouch(farm, who) != stones or farm._gem_seen != Vector2i(2, 1) or not said.is_empty():
			return "A rejoin lost or told the pouch: %s %s %s" % [farm.gem_state, farm._gem_seen, said]
		# A copy that fell behind gets the whole farm again.
		farm.gem_state = {}
		farm._gem_seen = Vector2i.ZERO
		var bytes: PackedByteArray = FarmSync.capture(gs)
		FarmCommands.guest = true
		var why: String = FarmSync.update(bytes, farm)
		FarmCommands.guest = false
		if why != "" or Gems.pouch(farm, who) != stones or not said.is_empty():
			return "A resync lost or told the pouch: '%s' %s %s" % [why, farm.gem_state, said]
		return "")


func test_save_load_old_and_bad_saves() -> String:
	var gs := _bare()
	gs.gem_state = {ME: {"stones": [_stone("ruby")], "missed": 2}, "player_2": {"stones": [_stone("opal", 60, 1000)]}}
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other := _bare()
	var said: Array[String] = []
	other.gem_notice.connect(func(words: String) -> void: said.append(words))
	var problems: Array[String] = []
	if other.farm_from_dict(saved) != "" or other.gem_state != gs.gem_state:
		problems.append("A save lost the pouch.")
	var old: Dictionary = saved.duplicate(true)
	old.erase("gem_state")
	if other.farm_from_dict(old) != "" or not other.gem_state.is_empty():
		problems.append("An old save must load with an empty pouch.")
	var rows: Array = []
	for change: Array in [["gem", "glass"], ["gem", 3], ["place", "moon"], ["carat_tenths", 0], ["carat_tenths", 2.5],
			["clarity", 1001], ["clarity", -1], ["day", -1], ["day", INF], ["extra", 1]]:
		var row: Dictionary = _stone("ruby")
		row[change[0]] = change[1]
		rows.append({ME: {"stones": [row]}})
	var long_list: Array = []
	long_list.resize(Gems.MAX_SAVED_ROWS + 1)
	long_list.fill(_stone("ruby"))
	var crowd: Dictionary = {}
	for i: int in Cooking.MAX_PLAYERS_SAVED + 1:
		crowd["player_%d" % i] = {}
	rows.append_array([{ME: {"stones": long_list}}, crowd, {ME: {"stones": "ruby"}}, {ME: {"stones": [7]}}, {ME: []},
			{3: {}}, {"": {}}, [], {ME: {"missed": -1}}, {ME: {"missed": 1.5}}, {ME: {"polish": 1}}])
	for bad: Variant in rows:
		var data: Dictionary = saved.duplicate(true)
		data["gem_state"] = bad
		if other.farm_from_dict(data) == "":
			problems.append("A bad pouch loaded: %s" % str(bad).left(90))
	if not said.is_empty():
		problems.append("Loading told a find: %s" % [said])
	gs.free()
	other.free()
	return "\n".join(problems)


func test_a_guest_finds_sees_and_sells_only_their_own() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		var mine_said: Array[String] = []
		var theirs_said: Array[String] = []
		gs.gem_notice.connect(func(words: String) -> void: mine_said.append(words))
		copy.gem_notice.connect(func(words: String) -> void: theirs_said.append(words))
		var crystal: String = _node("mine_crawl", "crystal")
		gs.add_skill_xp(friend, "hand_mining", gs.xp_for_level(99))
		gs.tools["stone_pickaxe"] = 1
		_set_day(_day_with("mine_crawl", crystal, true, 7, gs.world_seed))
		var spots: Dictionary = CoopWalkers.in_area.duplicate()
		var why: String = Miner.mine(gs, "mine_crawl", crystal, friend)
		CoopWalkers.in_area = spots
		if why != "" or Gems.pouch(gs, friend).size() != 1:
			return "The guest found no stone: '%s'" % why
		if not _sent(copy, gs):
			return "The stone did not reach the guest."
		if theirs_said.size() != 1 or not mine_said.is_empty():
			return "Only the finder is told: %s %s" % [mine_said, theirs_said]
		gs.gem_state[ME] = {"stones": [_stone("ruby", 30)]}
		gs.gem_pouch_changed.emit()
		var row: String = Gems.stamp(Gems.pouch(gs, friend)[0])
		var value: int = Gems.price(Gems.pouch(gs, friend)[0])
		_walk(friend, Vector2.ZERO)
		if _works(guest, &"sell_gem", ["diner", 0, row]) == "":
			return "A guest sold from afar."
		_walk(friend, Fishing.DINER + Vector2.LEFT * 1.5)
		if _works(guest, &"sell_gem", ["diner", 0, Gems.stamp(Gems.pouch(gs, ME)[0])]) == "" or Gems.pouch(gs, ME).size() != 1:
			return "A guest sold the host's stone."
		var credits: int = gs.credits
		var said: String = _works(guest, &"sell_gem", ["diner", 0, row])
		if said != "" or gs.credits != credits + value or not Gems.pouch(gs, friend).is_empty():
			return "The sale failed: '%s'" % said
		gs.gem_state[friend] = {"stones": [_stone("opal", 11)]}
		if _ask(guest, &"sell_gem", ["diner", 0, row]).get("reason") != Gems.STALE_TEXT or _ask(guest, &"sell_gem", ["diner", 3, row]).get("reason") != Gems.STALE_TEXT:
			return "A stale sale was not refused plainly."
		if gs.credits != credits + value or Gems.pouch(gs, friend).size() != 1:
			return "A stale sale changed something."
		var late: Node = _join()
		if late == null:
			return "Nobody could join late."
		var late_farm: GameStateScript = late.commands.state
		var late_said: Array[String] = []
		late_farm.gem_notice.connect(func(words: String) -> void: late_said.append(words))
		var told: int = theirs_said.size()
		gs.gem_pouch_changed.emit()
		if not _sent(late_farm, gs) or not late_said.is_empty() or theirs_said.size() != told:
			return "A late joiner was told an old find: %s %s" % [late_said, theirs_said]
		return "")


func _sent(copy: GameStateScript, farm: GameStateScript) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.gem_state == farm.gem_state)


func test_screens_never_name_the_gem_and_the_tab_fits() -> String:
	var kept: Dictionary = GameState.gem_state.duplicate(true)
	var who: String = GameState.local_player_id
	var rows: Array = []
	for i: int in Gems.limit():
		rows.append(_stone(IDS[i % IDS.size()], 24))
	GameState.gem_state = {who: {"stones": rows}}
	var problems: Array[String] = []
	var shown: String = str(Notebook.held(GameState, who))
	var tree := Engine.get_main_loop() as SceneTree
	for device: String in ["keyboard", "controller"]:
		var page := preload("res://scripts/ui/buyer_page.gd").new()
		page.buyer = "diner"
		tree.root.add_child(page)
		if not await _open_gems(page, device):
			problems.append("The Gems tab did not open by " + device)
			page._turn(false, 0, true)
		for label: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
			shown += " " + label.text
		var sheet: Control = page.find_children("*", "PanelContainer", true, false)[0]
		# Wrapped text has no width until the page is laid out.
		for frame: int in 3:
			await tree.process_frame
		var size: Vector2 = sheet.get_combined_minimum_size()
		if size.x > 1280 or size.y > 720:
			problems.append("The tab is too big: %s" % size)
		page.free()
	for gem: Dictionary in Gems.data().gems.values():
		if shown.containsn(gem.name):
			problems.append("A screen names " + gem.name)
	var prices: Dictionary = {}
	for row: Dictionary in rows:
		prices[Gems.price(row)] = true
	if prices.size() != 1:
		problems.append("Price differs by gem.")
	if not shown.contains("about 2 carats") or shown.contains("2.4 carats") or not shown.contains("Rough green stone"):
		problems.append("The stones are not listed.")
	GameState.gem_state = kept
	return "\n".join(problems)


func test_the_gem_tab_pages_and_sells_by_keyboard_and_controller_at_both_sizes() -> String:
	var kept: Dictionary = GameState.gem_state.duplicate(true)
	var seen: Vector2i = GameState._gem_seen
	var credits: int = GameState.credits
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var who: String = GameState.local_player_id
	var tree := Engine.get_main_loop() as SceneTree
	var root: Window = tree.root
	var window_before: Vector2i = root.size
	var scale_before: Vector2i = root.content_scale_size
	var at: Vector2 = Fishing.counter(GameState) + Vector2.LEFT * 1.5
	CoopWalkers.out[who] = [at.x, 0.0, at.y, 0.0, 0.0]
	var problem := ""
	for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
		for device: String in ["keyboard", "controller"]:
			var rows: Array = []
			for i: int in Gems.limit():
				rows.append(_stone(IDS[i % IDS.size()], 8 + i))
			GameState.gem_state = {who: {"stones": rows}}
			root.size = dim
			root.content_scale_size = GameSettings.units_for(dim)
			var page := preload("res://scripts/ui/buyer_page.gd").new()
			page.buyer = "diner"
			root.add_child(page)
			if not await _open_gems(page, device):
				problem = "The Gems tab did not open."
			for turn: int in 3:
				if problem != "":
					break
				for frame: int in 4:
					await tree.process_frame
				var next: Button = _key_named(page, "Next")
				if next == null:
					problem = "No Next button on page %d." % turn
					break
				if not await _reach(next, device):
					problem = "Next can't be reached on page %d." % turn
					break
				_press(next, device)
			for frame: int in 4:
				await tree.process_frame
			if problem == "" and page._page != 3:
				problem = "Next reached page %d." % page._page
			var sell: Button = _key_named(page, "Sell ")
			if problem == "" and sell == null:
				problem = "No Sell button."
			if problem == "" and not await _reach(sell, device):
				problem = "Sell can't be reached."
			if problem == "":
				var sheet: Control = page.find_children("*", "PanelContainer", true, false)[0]
				var view: Rect2 = sheet.get_viewport_rect()
				var box: Rect2 = sheet.get_global_transform() * Rect2(Vector2.ZERO, sheet.size)
				var pixels: float = root.get_stretch_transform().get_scale().y
				var tall: float = sell.size.y * sell.get_global_transform().get_scale().y * pixels
				var room: float = minf(view.size.x / (sheet.size.x + 12), view.size.y / (sheet.size.y + 12))
				if absf(pixels - float(dim.y) / root.content_scale_size.y) > 0.02:
					problem = "The window did not take the size %s." % dim
				elif not view.grow(1.0).encloses(box):
					problem = "The sheet leaves the window: %s in %s" % [box, view]
				elif tall < 48.0 and room * sell.size.y * pixels >= 48.0:
					problem = "A Sell button is %.1f px where 48 would fit." % tall
			if problem == "":
				var before: int = GameState.credits
				_press(sell, device)
				for frame: int in 4:
					await tree.process_frame
				if Gems.pouch(GameState, who).size() != Gems.limit() - 1 or GameState.credits <= before:
					problem = "Sell did nothing: %s" % page._message.text
				else:
					# The next stone's Sell button is now under the same finger.
					var after: int = GameState.credits
					_send(root, KEY_ENTER if device == "keyboard" else JOY_BUTTON_A, device)
					for frame: int in 4:
						await tree.process_frame
					if GameState.credits != after or Gems.pouch(GameState, who).size() != Gems.limit() - 1:
						problem = "A second quick press sold the next stone."
			page.free()
			if problem != "":
				problem = "%s at %s: %s" % [device, dim, problem]
				break
		if problem != "":
			break
	root.size = window_before
	root.content_scale_size = scale_before
	CoopWalkers.out.assign(out)
	GameState.credits = credits
	GameState.gem_state = kept
	GameState._gem_seen = seen
	return problem


## Walks to the Gems tab and presses it.
func _open_gems(page: Node, device: String) -> bool:
	for frame: int in 4:
		await page.get_tree().process_frame
	var tab: Button = _key_named(page, "Gems")
	if tab == null or not await _reach(tab, device):
		return false
	_press(tab, device)
	return page._gems


func _key_named(page: Node, start: String) -> Button:
	for key: Button in page.find_children("*", "Button", true, false):
		if key.text.begins_with(start) and not key.is_queued_for_deletion():
			return key
	return null


## Walks the focus to `key` the way a player does: Tab, or the controller's direction pad.
func _reach(key: Button, device: String) -> bool:
	var view: Viewport = key.get_viewport()
	for step: int in 60:
		var on: Control = view.gui_get_focus_owner()
		if on == key:
			return true
		var tries: Array = [KEY_TAB]
		if device == "controller":
			var gap: Vector2 = key.get_global_rect().get_center() - on.get_global_rect().get_center() if on != null else Vector2.DOWN
			var side: int = JOY_BUTTON_DPAD_RIGHT if gap.x > 0.0 else JOY_BUTTON_DPAD_LEFT
			var along: int = JOY_BUTTON_DPAD_DOWN if gap.y > 0.0 else JOY_BUTTON_DPAD_UP
			tries = [along, side] if absf(gap.y) > 4.0 else [side, along]
		for button: int in tries:
			_send(view, button, device)
			await key.get_tree().process_frame
			if view.gui_get_focus_owner() != on:
				break
	return false


func _press(key: Button, device: String) -> void:
	_send(key.get_viewport(), KEY_ENTER if device == "keyboard" else JOY_BUTTON_A, device)


func _send(view: Viewport, button: int, device: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent
		if device == "keyboard":
			event = InputEventKey.new()
			event.keycode = button
		else:
			event = InputEventJoypadButton.new()
			event.button_index = button
		event.pressed = down
		view.push_input(event)


func test_one_update_with_a_find_and_a_full_pouch_tells_the_full_pouch() -> String:
	var gs: Node = load("res://scripts/autoload/GameState.gd").new()
	var said: Array[String] = []
	gs.gem_notice.connect(func(words: String) -> void: said.append(words))
	Gems.saw(gs)
	gs.gem_state = {gs.local_player_id: {"stones": [_stone(IDS[0], 10)], "missed": 1}}
	Gems.tell(gs)
	gs.free()
	return "" if said == [Gems.FULL_TEXT] else "Said %s" % [said]


func test_a_guest_the_farm_forgets_leaves_no_stones_behind() -> String:
	var farm := _bare()
	farm.guest_ids["old"] = "player_2"
	farm.gem_state = {ME: {"stones": [_stone("ruby")]}, "player_2": {"stones": [_stone("opal")]}}
	farm._forget_a_guest([ME] as Array[String])
	var left: Array = farm.gem_state.keys()
	farm.free()
	return "" if left == [ME] else "The pouches left are %s, not only the host's." % [left]
