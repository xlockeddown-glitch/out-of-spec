extends RefCounted
## Each made-up gem is most common in its home, and a finished job there can put one stone in the pouch.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Mode := MinigameSettings.Mode
const ME := "player_1"
const GUEST := "player_2"
const SEED := 384
const HOMES: Dictionary = {
	"dustrose": ["farm_pocket"],
	"tidestone": [GritSieve.RIVER],
	"duskglass": ["singing_cave", "lower_gallery", "mine_crawl", AquiferCrawl.ID],
	"frostlight": [IceCrawl.ID, "deep_lockers"],
	"emberheart": ["lava_crawl", "olympus_crawl", "lava_tubes"],
	"ringlight": [MoonDepth.ZONE, BeltDepth.ZONE],
}
const HOME_LINES: Dictionary = {
	"dustrose": "Most of these turn up when you dig on the farm.",
	"tidestone": "Most of these turn up along the river.",
	"duskglass": "Most of these turn up in the caves.",
	"frostlight": "Look for these in the ice caves and the Deep Lockers.",
	"emberheart": "Most of these turn up in the volcano.",
	"ringlight": "Most of these turn up on the outer moons and in the asteroid belt.",
}


func _bare() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.walkers_node = CoopWalkers
	return gs


func _hold() -> Array:
	return [GameClock.elapsed_days, FarmCommands.guest, CoopWalkers.out.duplicate(true),
		CoopWalkers.in_area.duplicate(true), CoopWalkers.in_zone.duplicate(true), CoopWalkers.riding.duplicate(),
		GameState.player_places.duplicate(true)]


func _back(held: Array) -> void:
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	CoopWalkers.out = held[2]
	CoopWalkers.in_area = held[3]
	CoopWalkers.in_zone = held[4]
	CoopWalkers.riding = held[5]
	GameState.player_places = held[6]


func _set_day(day: int) -> void:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)


func _day_with(place: String, spot: String, want: bool = true, from: int = 1) -> int:
	for day: int in range(from, from + 500):
		if Gems.roll(SEED, place, spot, day).is_empty() != want:
			return day
	return -1


func _weight(id: String, place: String) -> int:
	return int(Gems.data().gems[id].places.get(place, 0))


func _total(place: String) -> int:
	var total := 0
	for gem: Dictionary in Gems.data().gems.values():
		total += int(gem.places.get(place, 0))
	return total


func _kept(rolls: Array) -> Array:
	var out: Array = []
	for row: Dictionary in rolls:
		if not row.is_empty():
			out.append(row)
	return out


func test_each_made_up_gem_is_most_common_at_its_home() -> String:
	var gems: Dictionary = Gems.data().gems
	var problems: PackedStringArray = []
	if HOMES.keys() != HOME_LINES.keys():
		return "The home list and the home lines do not match."
	for id: String in gems:
		var made: bool = HOMES.has(id)
		if made != gems[id].has("home") or (made and str(gems[id].home) != str(HOME_LINES[id])):
			problems.append("%s has the wrong home line." % id)
		elif made and (str(gems[id].home).contains("—") or str(gems[id].home).containsn(str(gems[id].name))):
			problems.append("%s home line names the gem or uses a long dash." % id)
	var chances: Dictionary = Gems.data().get("place_chance_pct", {})
	var seam: int = int(Gems.data().seam_chance_pct)
	for place: String in [MoonDepth.ZONE, BeltDepth.ZONE]:
		var listed: Variant = chances.get(place)
		if not (listed is float or listed is int) or int(listed) <= seam:
			problems.append("%s needs a higher chance than a mine seam." % place)
	if chances.has(IceCrawl.ID):
		problems.append("%s should use the seam chance." % IceCrawl.ID)
	# The river makes up for few heaps, but never beats a long trip.
	var river: int = Gems._chance(GritSieve.RIVER)
	if river <= seam or river > mini(int(chances[MoonDepth.ZONE]), int(chances[BeltDepth.ZONE])):
		problems.append("The river's chance is out of line with the mines and the long trips.")
	var mines: Array[String] = []
	for area: String in HandMining.NODES:
		mines.append(area)
	mines.append("colony_mine")
	mines.append("lava_tubes")
	var ring_mine := false
	var ring_home: int = mini(_weight("ringlight", MoonDepth.ZONE), _weight("ringlight", BeltDepth.ZONE))
	for place: String in mines:
		var there: int = _weight("ringlight", place)
		if there > 0:
			ring_mine = true
			if there * 4 > ring_home:
				problems.append("Ringlight at %s is too close to its home weight." % place)
	if not ring_mine:
		problems.append("Ringlight is missing from the mines.")
	if gems.dustrose.places.keys() != ["farm_pocket"]:
		problems.append("Dustrose is found away from the farm.")
	for id: String in HOMES:
		for home: String in HOMES[id]:
			var best: int = _weight(id, home)
			if best <= 0 or _total(home) <= 0:
				problems.append("%s has no weight at %s." % [id, home])
				continue
			for other: String in gems:
				if other != id and _weight(other, home) >= best:
					problems.append("%s is not the most common gem at %s." % [id, home])
			for place: String in gems[id].places:
				if place in HOMES[id] or _weight(id, place) <= 0:
					continue
				if _weight(id, place) * _total(home) >= best * _total(place):
					problems.append("%s is as common at %s as at %s." % [id, place, home])
	return " ".join(problems)


func test_river_sieve_gives_one_stone_and_a_dry_spot_gives_none() -> String:
	var held := _hold()
	var gs: GameStateScript = _bare()
	var problem := _river(gs)
	gs.free()
	_back(held)
	return problem


func _river(gs: GameStateScript) -> String:
	var river_day := -1
	var river_slots: Array[int] = []
	var dry_day := -1
	var dry_slot := -1
	var pair_day := -1
	var pair: Array[int] = []
	for day: int in range(1, 500):
		var banks: Array[int] = []
		var rolls: Array = []
		for slot: int in GritSieve.COUNT:
			var at := GritSieve.place(gs, slot, day)
			if not at.is_finite() or not GritSieve.by_river(at):
				if at.is_finite() and dry_day < 0 and not Gems.roll(SEED, GritSieve.RIVER, GritSieve.heap_id(at), day).is_empty():
					dry_day = day
					dry_slot = slot
				continue
			banks.append(slot)
			rolls.append(Gems.roll(SEED, GritSieve.RIVER, GritSieve.heap_id(at), day))
		if river_day < 0:
			for i: int in banks.size():
				if not (rolls[i] as Dictionary).is_empty():
					river_day = day
					river_slots = [banks[i]]
					break
		if pair_day < 0 and banks.size() >= 2 and rolls[0] != rolls[1]:
			pair_day = day
			pair = [banks[0], banks[1]]
		if river_day > 0 and dry_day > 0 and pair_day > 0:
			break
	if GritSieve._banks.is_empty() or GritSieve._spoil.is_empty():
		return "The grit survey found no river banks or no spoil."
	for at: Vector2 in GritSieve._banks:
		if GritSieve.by_river(at) != (WestRiver.shore_m(at) < 12.0):
			return "A bank does not follow the shore rule."
		if GritSieve.by_drain(at) != (GritSieve.by_river(at) or at.distance_to(Terrain.WASH_AT) < 18.0):
			return "The drain list drifted from the river and the wash."
	for at: Vector2 in GritSieve._spoil:
		if GritSieve.by_river(at) or GritSieve.by_drain(at):
			return "Spoil is counted as a river bank."
	if river_day < 0 or dry_day < 0 or pair_day < 0:
		return "No river day, dry day, or pair of river heaps turned up."
	var paid := _finish_grit(gs, river_slots[0], river_day)
	if paid != "":
		return paid
	var want: Dictionary = Gems.roll(SEED, GritSieve.RIVER, GritSieve.heap_id(GritSieve.place(gs, river_slots[0], river_day)), river_day)
	if Gems.pouch(gs, ME) != [want]:
		return "The river sieve did not keep its one stone: %s" % [Gems.pouch(gs, ME)]
	var dry := _finish_grit(gs, dry_slot, dry_day)
	if dry != "":
		return dry
	if Gems.pouch(gs, ME) != [want]:
		return "A spot off the river left a stone."
	gs.gem_state = {}
	gs.grit_sieve = {}  # The one-heap day can be the two-heap day.
	var first: Dictionary = Gems.roll(SEED, GritSieve.RIVER, GritSieve.heap_id(GritSieve.place(gs, pair[0], pair_day)), pair_day)
	var second: Dictionary = Gems.roll(SEED, GritSieve.RIVER, GritSieve.heap_id(GritSieve.place(gs, pair[1], pair_day)), pair_day)
	if GritSieve.heap_id(GritSieve.place(gs, pair[0], pair_day)) == GritSieve.heap_id(GritSieve.place(gs, pair[1], pair_day)):
		return "Two river heaps shared a spot id."
	var both := _finish_grit(gs, pair[0], pair_day)
	if both == "":
		both = _finish_grit(gs, pair[1], pair_day)
	if both != "" or Gems.pouch(gs, ME) != _kept([first, second]):
		return "Two river heaps did not keep their own stones: %s %s" % [both, Gems.pouch(gs, ME)]
	return _shared_heap(gs, river_slots[0], river_day)


## Two players can sift the same river heap, but only the first of them finds its stone.
func _shared_heap(gs: GameStateScript, slot: int, day: int) -> String:
	gs.gem_state = {}
	gs.grit_sieve = {}
	var names: Dictionary = gs.guest_ids.duplicate()
	gs.guest_ids["gem_test"] = GUEST
	var here: Array[String] = CoopSession.players.duplicate()
	CoopSession.players.append(GUEST)
	gs.player_places[GUEST] = [ZonePresence.FARM, 0]
	var problem := _finish_grit(gs, slot, day)
	if problem == "" and Gems.pouch(gs, ME).size() != 1:
		problem = "The first player did not find the heap's stone."
	gs.gem_state = {}
	if problem == "":
		problem = _finish_grit(gs, slot, day, GUEST)
	if problem == "" and not gs.gem_state.is_empty():
		problem = "A second player found the same stone in the heap: %s" % gs.gem_state
	CoopSession.players.assign(here)
	CoopWalkers.out.erase(GUEST)
	gs.guest_ids.assign(names)
	gs.player_places.erase(GUEST)
	return problem


## Pays one grit scoop. A wrong answer first must leave the pouch as it was.
func _finish_grit(gs: GameStateScript, slot: int, day: int, who: String = ME) -> String:
	_set_day(day)
	var at := GritSieve.place(gs, slot, day)
	CoopWalkers.in_area.erase(who)
	CoopWalkers.stand(who, ForageView._ground(at))
	var before: int = Gems.pouch(gs, who).size()
	var started: Dictionary = gs.grit_start(slot, day, Mode.OFF, who)
	if not started.ok:
		return "The sieve did not start: %s" % started
	var turn: Dictionary = gs._grit_turns[who]
	turn.from = 0
	var wrong: Dictionary = gs.grit_finish(started.ticket, int(turn.picks) + 1, who)
	if wrong.ok or Gems.pouch(gs, who).size() != before or not gs._grit_turns.has(who):
		return "A wrong sift paid or dropped the scoop."
	var result: Dictionary = gs.grit_finish(started.ticket, int(turn.picks), who)
	if not result.ok or str(result.get("good", "")) == "":
		return "The sift did not pay: %s" % result
	var paid: Array = Gems.pouch(gs, who).duplicate(true)
	var again: Dictionary = gs.grit_finish(started.ticket, int(turn.picks), who)
	if again != result or Gems.pouch(gs, who) != paid:
		return "Finishing the same sift again gave another stone."
	return ""


func test_cave_job_gives_a_stone_per_spot() -> String:
	var held := _hold()
	var gs: GameStateScript = _bare()
	var problem := _caves(gs)
	gs.free()
	_back(held)
	return problem


func _caves(gs: GameStateScript) -> String:
	var place := MineCrawl.ID
	var pair := -1
	for day: int in range(1, 500):
		if CaveCores.place(gs, 0, day) == CaveCores.NONE or CaveCores.place(gs, 1, day) == CaveCores.NONE:
			continue
		if Gems.roll(SEED, place, "0", day) != Gems.roll(SEED, place, "1", day):
			pair = day
			break
	var empty := _day_with(place, "0", false)
	if pair < 0 or empty < 0:
		return "No cave day with two different rolls, or none without a stone."
	var quiet := _finish_cave(gs, 0, empty)
	if quiet != "" or not Gems.pouch(gs, ME).is_empty():
		return "A cave day with no stone still filled the pouch: %s" % quiet
	gs.cave_cores = {}  # The empty day can be the two-core day.
	var first: Dictionary = Gems.roll(SEED, place, "0", pair)
	var second: Dictionary = Gems.roll(SEED, place, "1", pair)
	var problem := _finish_cave(gs, 0, pair)
	if problem == "":
		problem = _finish_cave(gs, 1, pair)
	if problem != "" or Gems.pouch(gs, ME) != _kept([first, second]):
		return "The two cores did not keep their own stones: %s %s" % [problem, Gems.pouch(gs, ME)]
	return ""


func _finish_cave(gs: GameStateScript, slot: int, day: int) -> String:
	_set_day(day)
	gs.player_places[ME] = [ZonePresence.FARM, 0]
	var cell := CaveCores.place(gs, slot, day)
	_stand_cave(gs, cell)
	var before: int = Gems.pouch(gs, ME).size()
	var started: Dictionary = gs.cave_core_start(slot, day, Mode.OFF, ME)
	if not started.ok:
		return "The core did not start: %s" % started
	gs._cave_core_turns[ME].from = 0
	var wrong: Dictionary = gs.cave_core_finish(started.ticket, 1, ME)
	if wrong.ok or not gs._cave_core_turns.has(ME) or Gems.pouch(gs, ME).size() != before:
		return "A wrong core paid or dropped the turn."
	var result: Dictionary = gs.cave_core_finish(started.ticket, 0, ME)
	if not result.ok:
		return "The core did not pay: %s" % result
	var paid: Array = Gems.pouch(gs, ME).duplicate(true)
	var again: Dictionary = gs.cave_core_finish(started.ticket, 0, ME)
	if not again.ok or Gems.pouch(gs, ME) != paid:
		return "Finishing the same core again gave another stone."
	return ""


func _stand_cave(gs: GameStateScript, cell: Vector2i) -> void:
	var area := WalkArea.get_area(CaveCores.AREA)
	var at := area.cell_to_world(cell)
	gs._walkers().in_area[ME] = {"area": CaveCores.AREA, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func test_moon_finds_give_a_stone_and_a_slide_gives_none() -> String:
	var held := _hold()
	var problem := _moons()
	_back(held)
	return problem


func _moons() -> String:
	var place := MoonDepth.ZONE
	var pair := -1
	for day: int in range(1, 500):
		if Gems.roll(SEED, place, "d1_f0", day) != Gems.roll(SEED, place, "d1_f1", day):
			pair = day
			break
	var empty := _day_with(place, "d1_f0", false)
	var slick := _day_with(place, "d1_f1")
	if pair < 0 or empty < 0 or slick < 0:
		return "No moon day for a pair, an empty find, or a slick stone."
	var gs: GameStateScript = _bare()
	_set_day(empty)
	_board(gs, ME, place)
	var before: int = gs.credits
	if gs.take_moon_find("d1_f0", empty, ME) != "" or not Gems.pouch(gs, ME).is_empty() \
			or gs.credits != before + MoonDepth.reward_credits(1):
		gs.free()
		return "An empty moon find did not pay with an empty pouch."
	gs.free()
	gs = _bare()
	_set_day(slick)
	_board(gs, ME, place)
	before = gs.credits
	var slid: String = gs.take_moon_find("d1_f1", slick, ME)
	var want_slid := Shuttle.text("moon_find_slid") % SP811.integer(MoonDepth.slide_cost_min())
	if slid != want_slid or not Gems.pouch(gs, ME).is_empty() or gs.credits != before \
			or "d1_f1" in gs.moon_finds_taken_today() or GameClock.get_day_index() != slick:
		gs.free()
		return "A slide on slick ice gave a stone or left the day: %s" % slid
	gs.player_loadouts[ME] = {"name": "", "parts": {}, "gear": [BeltHazards.ICE_CLEATS]}
	gs.cold_since[ME] = GameClock.elapsed_days
	gs.dose_state[ME] = DoseRules.shelter_reset(GameClock.elapsed_days)
	var stone: Dictionary = Gems.roll(SEED, place, "d1_f1", slick)
	if gs.take_moon_find("d1_f1", slick, ME) != "" or Gems.pouch(gs, ME) != [stone]:
		gs.free()
		return "Cleats on that same ice did not keep the stone."
	gs.free()
	gs = _bare()
	_set_day(pair)
	_board(gs, ME, place)
	gs.player_loadouts[ME] = {"name": "", "parts": {}, "gear": [BeltHazards.ICE_CLEATS]}
	var first: Dictionary = Gems.roll(SEED, place, "d1_f0", pair)
	var second: Dictionary = Gems.roll(SEED, place, "d1_f1", pair)
	if gs.take_moon_find("d1_f0", pair, ME) != "" or gs.take_moon_find("d1_f1", pair, ME) != "":
		gs.free()
		return "The two moon finds did not both pay."
	if Gems.pouch(gs, ME) != _kept([first, second]):
		var got := str(Gems.pouch(gs, ME))
		gs.free()
		return "The two moon finds shared a roll: %s" % got
	var size: int = Gems.pouch(gs, ME).size()
	if gs.take_moon_find("d1_f0", pair, ME) == "" or Gems.pouch(gs, ME).size() != size:
		gs.free()
		return "Taking a moon find again gave another stone."
	gs.free()
	return ""


func test_belt_finds_give_a_stone_per_spot() -> String:
	var held := _hold()
	var problem := _belt()
	_back(held)
	return problem


func _belt() -> String:
	var place := BeltDepth.ZONE
	var pair := -1
	for day: int in range(1, 500):
		if Gems.roll(SEED, place, "d1_f0", day) != Gems.roll(SEED, place, "d1_f1", day):
			pair = day
			break
	var empty := _day_with(place, "d1_f0", false)
	if pair < 0 or empty < 0:
		return "No belt day for a pair or an empty find."
	var gs: GameStateScript = _bare()
	_set_day(empty)
	_board(gs, ME, place)
	var before: int = gs.credits
	if gs.take_belt_find("d1_f0", empty, ME) != "" or not Gems.pouch(gs, ME).is_empty() \
			or gs.credits != before + BeltDepth.reward_credits(1):
		gs.free()
		return "An empty belt find did not pay with an empty pouch."
	gs.free()
	gs = _bare()
	_set_day(pair)
	_board(gs, ME, place)
	var first: Dictionary = Gems.roll(SEED, place, "d1_f0", pair)
	var second: Dictionary = Gems.roll(SEED, place, "d1_f1", pair)
	if gs.take_belt_find("d1_f0", pair, ME) != "" or gs.take_belt_find("d1_f1", pair, ME) != "":
		gs.free()
		return "The two belt finds did not both pay."
	if Gems.pouch(gs, ME) != _kept([first, second]):
		var got := str(Gems.pouch(gs, ME))
		gs.free()
		return "The two belt finds shared a roll: %s" % got
	if gs.take_belt_find("d1_f0", pair, ME) == "" or Gems.pouch(gs, ME).size() != _kept([first, second]).size():
		gs.free()
		return "Taking a belt find again gave another stone."
	gs.free()
	return ""


func _board(gs: GameStateScript, who: String, place: String) -> void:
	gs.shuttle_trips[who] = {"moon": place, "ends_at": 1.0e9, "expedition": true}
	gs.player_places[who] = [place, 1]
	gs.cold_since[who] = GameClock.elapsed_days
	gs.dose_state[who] = DoseRules.shelter_reset(GameClock.elapsed_days)


func test_a_guest_moon_stone_goes_to_their_pouch() -> String:
	var held := _hold()
	var gs: GameStateScript = _bare()
	var place := MoonDepth.ZONE
	var day := _day_with(place, "d1_f0")
	var later := _day_with(place, "d1_f0", false, day + 1)
	var problem := ""
	if day < 0 or later < 0:
		problem = "No moon day with a stone and a later day without one."
	else:
		_set_day(day)
		_board(gs, GUEST, place)
		var stone: Dictionary = Gems.roll(SEED, place, "d1_f0", day)
		if gs.take_moon_find("d1_f0", day, GUEST) != "" or Gems.pouch(gs, GUEST) != [stone] or not Gems.pouch(gs, ME).is_empty():
			problem = "The guest's moon stone landed in the wrong pouch."
		elif gs.take_moon_find("d1_f0", day, GUEST) == "" or Gems.pouch(gs, GUEST).size() != 1:
			problem = "The guest's find gave a second stone."
		else:
			_set_day(later)
			_board(gs, GUEST, place)
			if gs.take_moon_find("d1_f0", later, GUEST) != "" or Gems.pouch(gs, GUEST) != [stone]:
				problem = "A moon day with no stone still grew the guest's pouch."
	gs.free()
	_back(held)
	return problem


func test_old_stone_from_a_dropped_place_still_loads() -> String:
	var gs: GameStateScript = _bare()
	var old := {"gem": "ringlight", "carat_tenths": 24, "clarity": 500, "place": "singing_cave", "day": 3}
	var tide := {"gem": "tidestone", "carat_tenths": 30, "clarity": 200, "place": GritSieve.RIVER, "day": 4}
	var named: Dictionary = tide.duplicate()
	named["named"] = "tidestone"
	if Gems.data().gems.ringlight.places.has("singing_cave") or not Gems.known_place("singing_cave"):
		gs.free()
		return "The old Ringlight fixture no longer sits in a place another gem lists."
	var pouch := {ME: {"stones": [old, tide, named]}}
	if Gems.state_problem(pouch) != "":
		gs.free()
		return "An old stone from a dropped place was refused."
	var moon: Dictionary = old.duplicate()
	moon["place"] = "moon"
	if Gems.state_problem({ME: {"stones": [moon]}}) == "":
		gs.free()
		return "A stone from nowhere still loaded."
	gs.gem_state = pouch.duplicate(true)
	var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	var other: GameStateScript = _bare()
	var problem := ""
	if other.farm_from_dict(saved) != "" or other.gem_state != gs.gem_state:
		problem = "A save lost a stone whose gem no longer lists its place."
	else:
		var bad: Dictionary = saved.duplicate(true)
		bad["gem_state"] = {ME: {"stones": [moon]}}
		if other.farm_from_dict(bad) == "":
			problem = "A stone from nowhere loaded from a save."
	gs.free()
	other.free()
	return problem


func test_home_line_shows_only_on_a_named_stone() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var root: Window = tree.root
	var who := GameState.local_player_id
	var kept: Array = [root.size, root.content_scale_size, GameState.gem_state.duplicate(true),
		GameState.owned_standards.duplicate(true), GameState.player_places.duplicate(true), RoverController.input_blocked]
	GameState.owned_standards[Refractometer.GLASS_ID] = GameClock.get_day_index()
	GameState.player_places[who] = [ZonePresence.DOME, 0]
	var unnamed := {"gem": "tidestone", "carat_tenths": 24, "clarity": 400, "place": GritSieve.RIVER, "day": 4}
	var named := {"gem": "ringlight", "carat_tenths": 30, "clarity": 500, "place": MoonDepth.ZONE, "day": 5, "named": "ringlight"}
	var lied: Dictionary = unnamed.duplicate()
	lied["named"] = "peridot"
	if Gems.home_line(unnamed) != "" or Gems.home_line(named) != str(HOME_LINES.ringlight) \
			or Gems.home_line(lied) != "" or Gems.home_line({"gem": "ruby", "named": "ruby"}) != "":
		_screen_back(root, kept)
		return "The home line does not follow the name the player gave the stone."
	GameState.gem_state = {who: {"stones": [lied]}}
	var problem := await _wrong_name_card(tree, root)
	if problem == "":
		GameState.gem_state = {who: {"stones": [unnamed, named]}}
		for dim: Vector2i in [Vector2i(1280, 720), Vector2i(844, 390)]:
			for device: String in ["keyboard", "controller"]:
				for kind: String in ["wheel", "glass"]:
					if problem != "":
						break
					root.size = dim
					root.content_scale_size = GameSettings.units_for(dim)
					problem = await _two_cards(tree, root, kind, device)
					if problem != "":
						problem = "%s on the %s at %s: %s" % [device, kind, dim, problem]
	_screen_back(root, kept)
	return problem


func _screen_back(root: Window, kept: Array) -> void:
	root.size = kept[0]
	root.content_scale_size = kept[1]
	GameState.gem_state = kept[2]
	GameState.owned_standards.assign(kept[3])
	GameState.player_places = kept[4]
	RoverController.input_blocked = kept[5]


func _open(tree: SceneTree, kind: String) -> GemScreen:
	var from: Node = tree.root.get_child(0)
	if kind == "wheel":
		if not GemCuttingUI.open_for(from):
			return null
		return tree.get_first_node_in_group(GemCuttingUI.GROUP) as GemScreen
	if not RefractometerUI.open_for(from):
		return null
	return tree.get_first_node_in_group(RefractometerUI.GROUP) as GemScreen


func _wrong_name_card(tree: SceneTree, root: Window) -> String:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = GameSettings.units_for(root.size)
	var page := _open(tree, "wheel")
	if page == null:
		return "The screen did not open."
	await _frames(3)
	var words := _plain(page._stones[0].text)
	page.free()
	await _frames(1)
	var home := str(HOME_LINES.tidestone)
	if words.contains(home) or words.containsn("Tidestone") or words.contains("Most of these"):
		return "A wrong name told the stone's real home: " + words
	if not words.contains("Peridot"):
		return "The name the player gave was not on the card."
	return ""


func _two_cards(tree: SceneTree, root: Window, kind: String, device: String) -> String:
	var page := _open(tree, kind)
	if page == null:
		return "The screen did not open."
	await _frames(3)
	var need := page._panel.get_combined_minimum_size()
	if need.x > GemScreen.SHEET.x or need.y > GemScreen.SHEET.y:
		page.free()
		return "The sheet needs %s." % need
	if page._stones.size() != 2:
		page.free()
		return "The pouch did not list both stones."
	var rough := _plain(page._stones[0].text)
	var told := _plain(page._stones[1].text)
	var problem := ""
	if rough.contains("Most of these") or rough.containsn("Tidestone") or rough.containsn("Ringlight"):
		problem = "A rough stone told its name or its home."
	elif not told.contains(str(HOME_LINES.ringlight)) or not told.contains("Ringlight"):
		problem = "A named stone did not say where to look."
	elif not _on_sheet(page, page._stones[0]):
		problem = "The first stone card leaves the sheet."
	elif not await _reach(root, page._stones[1], device):
		problem = "The second stone can't be reached."
	elif not _on_sheet(page, page._stones[1]) or not _plain(page._stones[1].text).contains(str(HOME_LINES.ringlight)):
		problem = "The second stone card leaves the sheet or drops its home line."
	page.free()
	await _frames(1)
	return problem


func _on_sheet(page: GemScreen, stop: Control) -> bool:
	var sheet := Rect2(page._panel.position, page._panel.size * page._panel.scale)
	var rect := stop.get_global_transform() * Rect2(Vector2.ZERO, stop.size)
	return sheet.grow(2.0).encloses(rect)


func _plain(words: String) -> String:
	return words.replace("\u00a0", " ")


func _frames(count: int) -> void:
	for _i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _reach(root: Window, to: Control, device: String) -> bool:
	for step: int in 40:
		var on: Control = root.gui_get_focus_owner()
		if on == to:
			return true
		var gap := Vector2.DOWN
		if on != null:
			gap = to.get_global_rect().get_center() - on.get_global_rect().get_center()
		var across: Array = [KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT] if gap.x > 0.0 else [KEY_LEFT, JOY_BUTTON_DPAD_LEFT]
		var along: Array = [KEY_DOWN, JOY_BUTTON_DPAD_DOWN] if gap.y > 0.0 else [KEY_UP, JOY_BUTTON_DPAD_UP]
		for push: Array in [along, across]:
			_tap(root, push[0], push[1], device)
			await _frames(1)
			if root.gui_get_focus_owner() != on:
				break
	return root.gui_get_focus_owner() == to


func _tap(root: Window, key: int, pad: int, device: String) -> void:
	for down: bool in [true, false]:
		var event: InputEvent = InputEventKey.new() if device == "keyboard" else InputEventJoypadButton.new()
		if event is InputEventKey:
			event.keycode = key
		else:
			event.button_index = pad
		event.pressed = down
		root.push_input(event)
