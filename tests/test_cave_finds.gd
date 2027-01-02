extends "res://tests/moon_animal_play.gd"
## The daily finds on the floor of the far caves (CaveFinds, slice 1266): what a day deals, what the host gives and to
## whom, saves, and opening them with the key, the pad and a click. Guests are in test_cave_finds_coop.gd.

const Yard: GDScript = preload("res://tests/test_maybe_yard.gd")
const State: GDScript = preload("res://scripts/autoload/GameState.gd")
const PAL: String = "player_2"
## The day index of the time these run at: the clock counts from 1.
const TODAY: int = DAY + 1
const LAVA: String = "lava_crawl"
const PLACES: Array[String] = ["lava_crawl", "valles_crawl", "olympus_crawl", "polar_crawl", AquiferCrawl.ID, IceCrawl.ID]


func _farm(place: String) -> State:
	var farm: State = State.new()
	farm.build_registry()
	farm.world_seed = 77
	farm.walkers_node = preload("res://scripts/autoload/CoopWalkers.gd").new()
	farm.add_child(farm.walkers_node)
	for who: String in [ME, PAL]:
		farm.player_places[who] = [WalkArea.get_area(place).hub_place, 0]
	return farm


func _stand(farm: State, who: String, place: String, at: Vector3) -> void:
	farm.walkers_node.in_area[who] = {"area": place, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _with_day(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	GameClock.elapsed_days = DAY + 0.2
	var said: Variant = body.call()
	GameClock.elapsed_days = held
	return said if said is String else "The test stopped early."


# --- What a day deals -------------------------------------------------------------

func test_every_day_deals_five_and_the_first_are_close() -> String:
	return _with_day(func() -> String:
		for place: String in PLACES:
			var area := WalkArea.get_area(place)
			var farm := _farm(place)
			var ground: Dictionary = farm.walk_area_state(place).reachable(area.spawn_cell)
			var kinds: Dictionary = {}
			var spots: Dictionary = {}
			var days: Dictionary = {}
			for day: int in 60:
				var deal := CaveFinds.deal(77, place, day)
				if deal.size() != 5 or deal.size() != int(CaveFinds.of(place).per_day):
					return "%s has %d finds on day %d." % [place, deal.size(), day]
				days[str(deal)] = true
				var same: Dictionary = {}
				var minimum := 1 if place in [VallesCrawl.ID, AquiferCrawl.ID, IceCrawl.ID] else 2
				if deal.filter(func(one: Dictionary) -> bool: return ground.has(one.cell)).size() < minimum:
					return "Nobody gets to one in %s on day %d without solving anything." % [place, day]
				for one: Dictionary in deal:
					kinds[one.kind] = true
					spots[one.cell] = true
					same[one.kind] = same.get(one.kind, 0) + 1
					if area.char_at(one.cell) != WalkArea.FLOOR or one.at != area.cell_to_world(one.cell):
						return "%s is not on the floor of %s." % [one, place]
					for other: Dictionary in deal:
						if other.id != one.id and Vector2(other.cell - one.cell).length() < CaveFinds.APART:
							return "Two finds on top of each other in %s on day %d." % [place, day]
				if same.values().max() > int(CaveFinds.of(place).same_a_day):
					return "Too much of one kind in %s on day %d: %s" % [place, day, same]
			if kinds.size() != CaveFinds.of(place).kinds.size() or spots.size() < 10 or days.size() < 55:
				return "%s is too much the same: %d kinds, %d spots, %d days." % [place, kinds.size(), spots.size(), days.size()]
			farm.free()
		return "")


func test_windows_and_buckets_leave_the_other_sites_clear() -> String:
	for place: String in [AquiferCrawl.ID, IceCrawl.ID]:
		var area := WalkArea.get_area(place)
		var sites := CaveFinds.cells(place, true)
		for part: Dictionary in area.nodes + area.pieces + area.fishing_spots:
			if part.cell in sites:
				return "A find covers %s." % part.id
		for cell: Vector2i in sites:
			for animal: Dictionary in Meetings.CAVES.values():
				if animal.area == place and cell in animal.cells:
					return "A find covers the rabbits in %s." % place
			for visit: Array in DataManager.get_value(&"chance_talks", "places/" + place + "/cells"):
				if cell.distance_to(Vector2i(visit[0], visit[1])) * WalkArea.CELL_M <= WalkArea.REACH_M:
					return "A find is within reach of a visitor in %s." % place
			if place == IceCrawl.ID:
				if cell in CaveFrost.FIRST + CaveFrost.SECOND + CaveFrost.DEEP:
					return "A window covers a frost strip."
			elif cell in CaveSieve.WEST + CaveSieve.EAST + [CaveSieve.NORTH] or cell in DripMarbles.SITES[DripMarbles.AREAS.find(place)]:
				return "A bucket covers wet grit or a bowl."
	return ""


## The pinned number is what the game dealt before Nearly (slice 1265) put a side passage on the cleft of Valles.
## Floor that is added to a cave must not move what an old farm finds there.
func test_the_side_passage_moved_no_find_and_nothing_else() -> String:
	var dealt: Array = []
	for world: int in [1, 7, 646464, 99, 2026]:
		for day: int in range(1, 61):
			for one: Dictionary in CaveFinds.deal(world, VallesCrawl.ID, day):
				dealt.append([one.kind, one.cell, one.at])
	if hash(var_to_str(dealt)) != 1780392222:
		return "The finds of Valles moved: %d" % hash(var_to_str(dealt))
	var area := WalkArea.get_area(VallesCrawl.ID)
	for x: int in area.width():
		for y: int in area.height():
			if area.world_to_cell(area.cell_to_world(Vector2i(x, y))) != Vector2i(x, y):
				return "A place in the cleft is not in its own cell: %d, %d" % [x, y]
	var corner := area.cell_to_world(Vector2i.ZERO)
	return "" if corner.is_equal_approx(Vector3(-20, 0, -9)) else "The cleft moved: its corner is at %s." % corner


func test_the_words_the_goods_and_the_looks_are_there() -> String:
	var lines: Dictionary = {}
	var root := Node3D.new()
	for place: String in PLACES:
		var own := CaveFinds.of(place)
		if own.verb.length() > 36 or own.again.length() > 36 or own.verb.ends_with(".") or own.teach.length() > 140:
			return "The words of %s are too long." % place
		for kind: String in own.kinds:
			var spec := CaveFinds.spec(kind)
			var line := CaveFinds.line(kind, true)
			if lines.has(spec.line) or line.length() > 160 or "{" in line or "—" in line:
				return "Mend the line of %s: %s" % [kind, line]
			lines[spec.line] = true
			if DataManager.get_record(&"skills", CaveFinds.SOURCE + kind, "xp_sources").is_empty():
				return "%s gives no XP." % kind
			var look: Node3D = CaveFindsView.Models.find(root, kind)
			if (look as MeshInstance3D).mesh.get_surface_count() == 0 if look is MeshInstance3D else look.get_child_count() == 0:
				return "%s has no look." % kind
	root.free()
	return "" if lines.size() == 30 else "%d kinds, not thirty." % lines.size()


# --- The host ---------------------------------------------------------------------

func test_the_host_gives_each_find_once() -> String:
	return _with_day(func() -> String:
		for place: String in PLACES:
			var farm := _farm(place)
			var deal := CaveFinds.deal(77, place, TODAY)
			var first: Dictionary = deal[0]
			_stand(farm, ME, place, first.at)
			for bad: Array in [[first.id, TODAY - 1], [first.id, TODAY + 1], [place + ":9", TODAY], [place + ":-1", TODAY], [place, TODAY]]:
				if farm.grab_drifter(bad[0], bad[1], ME) != CaveFinds.word("moved"):
					return "%s was there to open." % [bad]
			var far: Vector3 = deal[1].at
			for away: Callable in [func() -> void: farm.player_places[ME] = ["farm", 0], func() -> void: farm.walkers_node.in_area.erase(ME),
					func() -> void: _stand(farm, ME, place, far), func() -> void: _stand(farm, ME, IceCrawl.ID if place == LAVA else LAVA, first.at)]:
				away.call()
				if farm.grab_drifter(first.id, TODAY, ME) != CaveFinds.word("closer"):
					return "Opened from somewhere else in %s." % place
				farm.player_places[ME] = [WalkArea.get_area(place).hub_place, 0]
				_stand(farm, ME, place, first.at)
			if not farm.belt_finds_taken.is_empty() or farm.skill_xp("scavenging", ME) != 0:
				return "A refusal left something behind."
			var xp: int = 0
			var ground: Dictionary = farm.walk_area_state(place).reachable(WalkArea.get_area(place).spawn_cell)
			var opened: int = 0
			for i: int in deal.size():
				if not ground.has(deal[i].cell):
					# Behind a door that is still closed.
					_stand(farm, ME, place, deal[i].at)
					if farm.grab_drifter(deal[i].id, TODAY, ME) != CaveFinds.word("closer"):
						return "Find %d of %s was given through a door." % [i, place]
					continue
				opened += 1
				var good: String = CaveFinds.spec(deal[i].kind).good
				var stock := TradeRules.stock(farm, good)
				var who: String = ME if opened % 2 == 1 else PAL
				for both: String in [ME, PAL]:
					_stand(farm, both, place, deal[i].at)
				if farm.grab_drifter(deal[i].id, TODAY, who) != "" or TradeRules.stock(farm, good) != stock + 1:
					return "Find %d of %s was not given." % [i, place]
				if who == ME:
					xp += int(DataManager.get_record(&"skills", CaveFinds.SOURCE + deal[i].kind, "xp_sources").xp)
				for other: String in [ME, PAL]:
					if farm.grab_drifter(deal[i].id, TODAY, other) != CaveFinds.word("gone"):
						return "Find %d of %s was given twice." % [i, place]
				if CaveFinds.left(farm, place).size() != deal.size() - opened or not CaveFinds.has_found(farm, deal[i].kind, who):
					return "Find %d of %s is not written down." % [i, place]
			if xp == 0 or farm.skill_xp("scavenging", ME) != xp or not CaveFinds.is_known(farm, place, ME):
				return "%d XP in %s, not %d." % [farm.skill_xp("scavenging", ME), place, xp]
			farm.free()
		return "")


func test_it_saves_and_an_old_save_loads() -> String:
	return _with_day(func() -> String:
		var farm := _farm(LAVA)
		var one: Dictionary = CaveFinds.deal(77, LAVA, TODAY)[1]
		_stand(farm, ME, LAVA, one.at)
		farm.belt_finds_taken = {"day": TODAY, "ids": ["asteroid_belt:3"]}
		farm.grab_drifter(one.id, TODAY, ME)
		var book := farm.farm_to_dict()
		if book.belt_finds_taken != {"day": TODAY, "ids": ["asteroid_belt:3", one.id]} or farm.farm_from_dict(book) != "" \
				or CaveFinds.left(farm, LAVA).size() != 4 or not CaveFinds.has_found(farm, one.kind, ME):
			return "It does not come back: %s" % [farm.belt_finds_taken]
		var old := book.duplicate(true)
		old.belt_finds_taken = {"day": TODAY, "ids": ["lava_crawl:40"]}
		if not farm.farm_from_dict(old).contains("belt_finds_taken"):
			return "Loaded a find that cannot be."
		old.erase("belt_finds_taken")
		if farm.farm_from_dict(old) != "" or CaveFinds.left(farm, LAVA).size() != 5:
			return "An old save does not load."
		farm.farm_from_dict(book)
		GameClock.elapsed_days = DAY + 1.2
		if CaveFinds.left(farm, LAVA).size() != 5:
			return "The next day has no new ones."
		farm.free()
		return "")


func test_what_now_names_them_until_the_last_is_open() -> String:
	return _with_day(func() -> String:
		for place: String in PLACES:
			var farm := _farm(place)
			_stand(farm, ME, place, WalkArea.get_area(place).cell_to_world(WalkArea.get_area(place).spawn_cell))
			var mine := func() -> Array:
				return AwayThings.rows(farm, ME).filter(func(row: Dictionary) -> bool: return row.id == AwayThings.PREFIX + "cave/" + place)
			if mine.call().size() != 1:
				return "%s should name its finds: %s" % [place, AwayThings.rows(farm, ME)]
			var ids: Array = CaveFinds.deal(77, place, TODAY).map(func(one: Dictionary) -> String: return one.id)
			farm.belt_finds_taken = {"day": TODAY, "ids": ids}
			if not mine.call().is_empty():
				return "%s names finds that are gone." % place
			farm.free()
		return "")


# --- In the cave ------------------------------------------------------------------

## Runs `body(scene, view)` in the cave `place`.
func _in_cave(place: String, body: Callable) -> String:
	var yard: RefCounted = Yard.new()
	var held := [GameState.belt_finds_taken.duplicate(true), GameState.action_counts.duplicate(true), FarmCommands.guest, MinigameSettings.mode(),
		GameState.player_places.duplicate(true), GameState.world_seed]
	var problem: String = await yard._held(func() -> String:
		return await StateHelper.new()._with_state(func() -> String:
			GameState.local_player_id = ME
			GameState.world_seed = 77
			GameState.belt_finds_taken = {}
			GameState.action_counts = {}
			GameState.player_places[ME] = [WalkArea.get_area(place).hub_place, 0]
			GameClock.elapsed_days = DAY + 0.4
			MinigameSettings.set_mode(MinigameSettings.Mode.STANDARD)
			var scene: WalkAreaScene = yard._scene(place)
			await _tree().physics_frame
			await _tree().physics_frame
			var said := "There are no finds in %s." % place
			for job: Node3D in scene.cave_jobs:
				if job is CaveFindsView:
					job.set_process(false)
					said = await body.call(scene, job)
			scene.free()
			return said))
	GameState.belt_finds_taken = held[0]
	GameState.action_counts = held[1]
	FarmCommands.guest = held[2]
	MinigameSettings.set_mode(held[3])
	GameState.player_places = held[4]
	GameState.world_seed = held[5]
	return problem


func _walk_to(scene: WalkAreaScene, at: Vector3) -> void:
	scene.walker.global_position = Vector3(at.x, scene.walker.global_position.y, at.z)
	scene.walker.velocity = Vector3.ZERO
	scene._hint_dirty = true
	CoopWalkers.in_area[ME] = {"area": scene.area.id, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


## The cover of `find` at the small end of its move, or at the big one.
func _turn(view: CaveFindsView, find: CaveFindsView.Find, big: bool) -> void:
	var period := maxf(float(CaveFinds.of(view.place).period_s), 0.1)
	view._life = fposmod((0.25 if big else 0.75) - view.finds.find(find) * 0.37, 1.0) * period


func test_they_open_with_the_key_the_pad_and_a_click() -> String:
	for place: String in PLACES:
		var why: String = await _in_cave(place, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
			for i: int in 3:
				var way: String = ["key", "pad", "click"][i]
				# The first find of each day is where one gets to without solving anything.
				GameClock.elapsed_days = DAY + i + 0.4
				view._process(0.05)
				var find := view.finds[0]
				_walk_to(scene, find.at)
				if scene.nearest_target().get("hint", "") != "[%s] %s" % [Controls.prompt(&"interact"), CaveFinds.of(place).verb]:
					return "The %s says: %s" % [way, scene.nearest_target()]
				for press: int in int(CaveFinds.of(place).presses):
					_turn(view, find, false)
					if find.mine or find.gone:
						return "Open after %d presses with the %s." % [press, way]
					if way == "click":
						find.click.clicked.emit()
					else:
						_press(way == "pad")
					await _tree().process_frame
					if find.done != press + 1:
						return "Press %d with the %s counts as %d." % [press + 1, way, find.done]
					# One that comes too soon after it is let go.
					view.press(find)
					if find.done != press + 1:
						return "One press counted twice."
					view._process(0.31)
				if not find.mine or find.id not in GameState.belt_finds_taken.get("ids", []) or find.thing == null:
					return "The %s opens nothing." % way
				if not scene.nearest_target().is_empty() and scene.nearest_target().get("at") == find.at:
					return "An open one still asks for the key."
				view._process(CaveFindsView.SHOW_S + 0.1)
				if not find.gone or find.root.visible:
					return "It stays after it was shown."
			return "")
		if why != "":
			return "%s: %s" % [place, why]
	return ""


func test_the_key_reaches_each_bucket_and_window() -> String:
	for place: String in [AquiferCrawl.ID, IceCrawl.ID]:
		var why: String = await _in_cave(place, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
			var sites := view.finds.duplicate()
			if view._empty != null:
				sites.append(view._empty)
			for find: CaveFindsView.Find in sites:
				_walk_to(scene, find.at)
				var target := scene.nearest_target()
				if target.get("at") != find.at or target.get("hint") != "[%s] %s" % [Controls.prompt(&"interact"), CaveFinds.of(place).verb]:
					return "At %s in %s the key gives %s." % [scene.area.world_to_cell(find.at), place, target]
			return "")
		if why != "":
			return why
	return ""


func test_hear_the_bucket_before_lifting_it() -> String:
	return await _in_cave(AquiferCrawl.ID, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
		var sounds := scene.get_node("PlaceSounds") as PlaceSounds
		sounds._hush_s = 0.0
		var find := view.finds[0]
		_walk_to(scene, find.at)
		view.press(find)
		if not sounds._wanted.has(&"thump") or not sounds._table.has(&"chip") or find.click.verb != "Lift the bucket" or not GameState.belt_finds_taken.is_empty():
			return "A tap should sound but give nothing yet."
		view._process(0.31)
		view.press(find)
		view._process(0.2)
		if not find.mine or find.id not in GameState.belt_finds_taken.ids:
			return "The bucket did not lift."
		if not GameSettings.reduced_effects() and find.cover.position.y <= 0.0:
			return "The bucket stayed on the ground."
		view._process(CaveFindsView.SHOW_S)
		for day: int in range(TODAY, TODAY + 20):
			if view._empty != null:
				_walk_to(scene, view._empty.at)
				view.press(view._empty)
				return "" if view._empty == null and GameState.belt_finds_taken.ids == [find.id] else "An empty bucket paid out."
			GameClock.elapsed_days = GameClock.elapsed_at_hour(day + 1, 10.0)
			view.layout()
		return "No hollow bucket to compare the sound with.")


func test_a_circle_clears_more_frost_and_a_friend_can_finish_first() -> String:
	return await _in_cave(IceCrawl.ID, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
		var find := view.finds[0]
		_walk_to(scene, find.at)
		var before := find.frost.mesh
		view.press(find)
		view._process(0.31)
		if find.thing == null or find.frost.mesh == before or find.mine:
			return "The first wipe should show a little of the find."
		var center := scene.camera.unproject_position(find.frost.global_position)
		var last := center + Vector2.RIGHT * 15.0
		for i: int in range(1, 18):
			var next := center + Vector2.from_angle(i * TAU / 16.0) * 15.0
			var drag := InputEventScreenDrag.new()
			drag.position = next
			drag.relative = next - last
			view._unhandled_input(drag)
			last = next
		if find.done != 2 or not GameState.belt_finds_taken.is_empty():
			return "A circle did not clear the second layer."
		GameState.belt_finds_taken = {"day": view.day, "ids": [find.id]}
		GameState.belt_finds_changed.emit()
		view._process(0.31)
		view.press(find)
		if find.root.visible or find.click.enabled or find.done != 2 or view._rubbing != null:
			return "A friend opened it but it stayed."
		# A guest sees the new day through the host clock, without day_started.
		var previous := [GameClock._host_days, GameClock._host_limit]
		FarmCommands.guest = true
		GameClock.follow(GameClock.elapsed_days + 1.0, GameClock.seconds_per_day, true)
		GameClock._run_as_guest(0.0)
		GameClock._host_days = previous[0]
		GameClock._host_limit = previous[1]
		if view.day != TODAY + 1 or view.finds.size() != 5 or view.finds[0].done != 0 or view._rubbing != null:
			return "The next day's windows were not fresh."
		return "")


## On 60 days, also beside the fishing pool: whoever stands at a slab is asked to tip it, and nothing else.
func test_every_slab_of_valles_gets_the_key() -> String:
	var tried: Array[int] = [0, 0]
	var why: String = await _in_cave(VallesCrawl.ID, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
		var pool: Vector2i = Fishing.AREA_SPOT_CELLS[VallesCrawl.ID][1]
		for day: int in 60:
			GameClock.elapsed_days = DAY + day + 0.4
			view._process(0.05)
			for find: CaveFindsView.Find in view.finds:
				_walk_to(scene, find.at)
				if not view.can_reach(find):
					continue
				tried[0] += 1
				if Vector2(scene.area.world_to_cell(find.at) - pool).length() < 2.0:
					tried[1] += 1
				if scene.nearest_target().get("at") != find.at:
					return "On day %d the slab at %s gives: %s" % [day, scene.area.world_to_cell(find.at), scene.nearest_target()]
		return "")
	return why if why != "" or (tried[0] > 100 and tried[1] > 0) else "Too few slabs were met: %s" % [tried]


func test_the_right_moment_and_the_games_setting_save_presses() -> String:
	for place: String in PLACES:
		var why: String = await _in_cave(place, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
			_walk_to(scene, view.finds[0].at)
			_turn(view, view.finds[0], true)
			view.press(view.finds[0])
			if view.finds[0].mine != (float(CaveFinds.of(place).sweet) > 0.0):
				return "At the right moment it opens: %s" % view.finds[0].mine
			MinigameSettings.set_mode(MinigameSettings.Mode.OFF)
			GameClock.elapsed_days = DAY + 1.4
			view._process(0.05)
			_walk_to(scene, view.finds[0].at)
			_turn(view, view.finds[0], false)
			view.press(view.finds[0])
			return "" if view.finds[0].mine else "With the games off one press is not enough.")
		if why != "":
			return "%s: %s" % [place, why]
	var at: float = 1.0 - float(CaveFinds.of(LAVA).sweet) * 1.2
	if CaveFinds.is_sweet(LAVA, at, MinigameSettings.Mode.STANDARD) or not CaveFinds.is_sweet(LAVA, at, MinigameSettings.Mode.RELAXED):
		return "The relaxed games leave no more time."
	return ""


func test_the_cave_says_how_it_goes_only_until_one_is_open() -> String:
	return await _in_cave(LAVA, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
		var said: Array[String] = []
		for known: bool in [false, true]:
			view._taught = false
			scene._toast_left = 0.0
			scene._toast("-")
			scene._toast_left = 0.0
			if known:
				GameState.action_counts = {ME: {CaveFinds.SOURCE + "glass_cat": 1}}
			_walk_to(scene, view.finds[0].at)
			view._process(0.05)
			said.append("yes" if scene._toast_left > 0.0 else "no")
		return "" if said == ["yes", "no"] else "New and known: %s" % [said])


func test_what_a_friend_opens_goes_away_here_too() -> String:
	return await _in_cave(LAVA, func(scene: WalkAreaScene, view: CaveFindsView) -> String:
		var find := view.finds[1]
		_walk_to(scene, find.at)
		GameState.belt_finds_taken = {"day": TODAY, "ids": [find.id]}
		GameState.belt_finds_changed.emit()
		if not find.gone or find.root.visible or find.click.enabled or view.nearest() == find:
			return "It is still there."
		view.press(find)
		if find.done != 0:
			return "One can still knock on it."
		# The host says no: it closes again, and a later press asks once more.
		var other := view.finds[0]
		_walk_to(scene, other.at)
		CoopWalkers.in_area.erase(ME)
		other.done = 2
		view.press(other)
		if other.mine or other.gone or other.done != 2 or other.thing != null:
			return "A refusal opens it all the same."
		GameClock.elapsed_days = DAY + 1.4
		view._process(0.05)
		return "" if view.finds.size() == 5 and not view.finds.any(func(one: CaveFindsView.Find) -> bool: return one.gone) else "The next day has no new ones.")
