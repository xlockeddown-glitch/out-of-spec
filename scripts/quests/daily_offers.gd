class_name DailyOffers
extends RefCounted
## What the daily asks look at before they ask (data/quests.json, kind "daily"): each check
## reads a number a player can use up today, so an ask is made only when it can be done.
## They are `offer` checks (QuestEngine.offer_holds), beside the ones QuestEngine reads
## itself. Host only, and reading only: nothing here changes the farm.
##
## Nothing here reads an instrument's hidden error. An ask that came, or stayed away,
## because a gauge is out would give its drift away: `due_ahead` goes by due days,
## certificates and what the bench would answer.

const CHECKS: Array[String] = ["due_ahead", "feed_for", "animal_gifts", "dishes_ready", "people_to_greet", "own_rover_repair", "deposit_open", "strays_loose", "landing_finds", "cache_shut",
	"meetings_left", "finds_lying", "job_open", "reeds_ready", "valles_cores_left"]
const JOBS: Array[String] = ["featured_box", "count_doors", "log_urn"]
## Who can be talked to on any day, from the farm: they walk its rounds.
const ALWAYS_ABOUT: Array[String] = ["bram", "lin"]


## One check's reading for `player_id`, 0 for a check that is not here.
static func value(farm: Node, offer: Dictionary, player_id: String) -> int:
	match str(offer.get("check", "")):
		"reeds_ready":
			return reeds_ready(farm)
		"valles_cores_left":
			return valles_cores_left(farm, player_id)
		"due_ahead":
			return due_ahead(farm, player_id)
		"feed_for":
			return feed_for(farm, str(offer.get("group", "")), player_id)
		"animal_gifts":
			var waiting: int = 0
			for group_id: String in farm.animal_group_ids():
				waiting += int(int(farm.animal_state(group_id).get("gifts", 0)) > 0)
			return waiting
		"dishes_ready":
			return dishes_ready(farm, player_id)
		"people_to_greet":
			return ALWAYS_ABOUT.filter(func(id: String) -> bool: return not farm.talked_today(id, player_id)).size()
		"own_rover_repair":
			return int(own_rover_repair(farm, player_id))
		"deposit_open":
			return int(deposit_open(farm, str(offer.get("area", "")), str(offer.get("deposit", "")), player_id))
		"meetings_left":
			return meetings_left(farm, str(offer.get("kind", "")), player_id)
		"finds_lying":
			return finds_lying(farm, str(offer.get("kind", "")))
		"job_open":
			return int(job_open(farm, str(offer.get("job", "")), player_id))
		"strays_loose":
			var caught: Array[int] = farm.strays_caught_today()
			return PhobosServiceTunnel.stray_indices_for_day(GameClock.get_day_index()).filter(func(index: int) -> bool: return not index in caught).size()
		"landing_finds":
			return landing_finds(farm, str(offer.get("zone", "")), str(offer.get("kind", "")), player_id)
		"cache_shut":
			return int(farm.has_kestrel_proof(player_id) and not farm.deimos_cache_opened_today())
	return 0


## "" or what is wrong with an offer that uses one of these checks.
static func problem(offer: Dictionary) -> String:
	match str(offer.get("when", "")):
		"feed_for":
			if Pets.for_animal(str(offer.get("group", ""))) == "":
				return "its offer looks at feed for a group no feeding counts for."
		"deposit_open":
			var nodes: Array[Dictionary] = HandMining.nodes_for(str(offer.get("area", "")))
			if not nodes.any(func(node: Dictionary) -> bool: return node["id"] == offer.get("deposit")):
				return "its offer looks at a deposit there is none of."
		"meetings_left":
			if offer.has("kind") and offer.kind not in Meetings.KINDS and offer.kind not in Meetings.CAVES:
				return "its offer looks for a kind of animal nobody can meet."
		"finds_lying":
			if offer.has("kind") and offer.kind not in Forage.KINDS:
				return "its offer looks for a kind of find the ground does not have."
		"job_open":
			if str(offer.get("job", "")) not in JOBS:
				return "its offer looks for a daily job there is none of."
		"landing_finds":
			if not str(offer.get("zone", "")) in [PhobosDepth.ZONE, DeimosDepth.ZONE, BeltDepth.ZONE]:
				return "its offer looks for finds at a landing that has none."
			if str(offer.get("zone", "")) == PhobosDepth.ZONE and not str(offer.get("kind", "")) in PhobosDepth.KINDS:
				return "its offer looks for a kind of find the station decks do not have."
	return ""


## Lin takes the whole bin. Ripe reeds must still be in spec when picked.
static func reeds_ready(farm: Node) -> int:
	var count: int = 0
	for entry: Dictionary in farm.harvest_bin:
		if entry.get("crop_id") == "biscuit_reed" and farm.lin_counts_in_spec(entry):
			count += 1
	for cell: Vector3i in farm.plantings:
		var plant: Dictionary = farm.plantings[cell]
		if plant.crop_id != "biscuit_reed" or not farm.is_crop_ready(cell):
			continue
		if int(plant.out_of_band_days) == 0 and not plant.get("out_today", false) \
				and not Glitches.is_square(farm, cell, GameClock.get_day_index()):
			count += 1
	return count


## The trip is personal, but the cores are shared until tomorrow.
static func valles_cores_left(farm: Node, player_id: String) -> int:
	if farm.action_count(farm.REACHED_PREFIX + VallesDepth.ZONE, player_id) == 0:
		return 0
	var day: int = GameClock.get_day_index()
	var taken: Array = ZoneDepth.taken_today(farm.finds_taken, VallesDepth.ZONE, day)
	var left: int = 0
	for depth: int in range(1, VallesDepth.MAX_DEPTH + 1):
		if farm.valles_depth_problem(depth) != "":
			break
		for find: Dictionary in VallesDepth.layout(farm.world_seed, depth, day).finds:
			if VallesDepth.is_core(find.kind) and find.id not in taken:
				left += 1
	return left


## How many instruments can be calibrated today ahead of their due day so that it counts as
## evidence for the interval (GameState.calibrate, `interval_evidence`): half the interval or
## more has run, not overdue, a traceable standard, and the bench would take it.
static func due_ahead(farm: Node, player_id: String) -> int:
	var today: int = GameClock.get_day_index()
	var count: int = 0
	for id: String in farm.unit_ids():
		var sensor: DriftingSensor = farm.get_sensor(id)
		# After an untraceable zero the next calibration is no evidence.
		if sensor.is_overdue(today) or farm._untraceable_since_cal.has(id):
			continue
		# One never calibrated here has its whole interval behind it, as calibrate() counts it.
		if sensor.last_cal_day >= 0 and not sensor.has_run_half(today - sensor.last_cal_day):
			continue
		if farm.standard_problem(sensor.calibrated_by) == "" and farm.bench_problem(id, player_id) == "":
			count += 1
	return count


## The feed in the shared bin while `group_id` is not fed today, else 0. 0 too for a player
## whose Taming is too low for the feeding to count.
static func feed_for(farm: Node, group_id: String, player_id: String) -> int:
	var pet: String = Pets.for_animal(group_id)
	if pet == "" or farm.animal_fed_today(group_id) or farm.skill_level("taming", player_id) < Pets.training_level(Pets.source("feed", pet)):
		return 0
	return farm.feed_bin_total()


## How many dishes the player knows and has everything for.
static func dishes_ready(farm: Node, player_id: String) -> int:
	return Cooking.recipe_ids().filter(func(id: String) -> bool:
		return Cooking.status(farm, player_id, id) == "known" and not Cooking.plan(farm, player_id, Cooking.recipe(id)).is_empty()).size()


## True when the bench would repair the player's own farm rover now, parts and credits in hand.
static func own_rover_repair(farm: Node, player_id: String) -> bool:
	var rover: String = farm.rover_for(player_id)
	return rover in farm.farm_rover_ids() and MechRules.problem(farm, MechRules.service(farm, MechRules.ROVER_TARGET, player_id, rover), player_id, true, rover) == ""


## True when a deposit of a crawlspace has grown back and the player can work it.
static func deposit_open(farm: Node, area_id: String, deposit_id: String, player_id: String) -> bool:
	var state: WalkAreaState = farm.walk_area_state(area_id)
	if state == null:
		return false
	var node: Dictionary = state.area.node_in(deposit_id)
	return not node.is_empty() and state.reachable(state.area.spawn_cell).has(node["cell"]) \
		and HandMining.available(state, node, floori(GameClock.elapsed_days)) \
		and farm.skill_level("hand_mining", player_id) >= int(node["min_level"]) \
		and (str(node["tool"]) == "" or HandMining.has_pickaxe(farm.tools, node["tool"]))


## Layouts worked out once while one pick runs (begin_pick / end_pick), keyed by what they
## are drawn from. Nothing is kept outside a pick, so nothing old can be served.
static var _layouts: Dictionary = {}
static var _picking: bool = false


## Starts a pick: the ground, meeting and cave layouts of a day are drawn once for all asks
## and players looked at until end_pick(). They hold the seed, the day and the ground only,
## and nothing is changed in between.
static func begin_pick() -> void:
	_layouts = {}
	_picking = true


static func end_pick() -> void:
	_layouts = {}
	_picking = false


static func _layout(what: String, farm: Node, day: int) -> Array[Dictionary]:
	var key: String = "%s/%d/%d" % [what, int(farm.world_seed), day]
	if what == "forage":
		key += "/%d" % Forage.dew_morning()
	if _picking and _layouts.has(key):
		return _layouts[key]
	var made: Array[Dictionary]
	match what:
		"cave":
			made = Meetings.cave_for_day(farm.world_seed, day)
		"meet":
			made = Meetings.for_day(farm.world_seed, day)
		_:
			made = Forage.current(farm.world_seed).finds
	if _picking:
		_layouts[key] = made
	return made


## True while a night thing can still happen before the ask's day turns (at the morning, 06:00):
## it is night now, or the evening is still to come. From dawn to the turn it is not.
static func night_left(farm: Node) -> bool:
	return farm.forage_night() or GameClock.get_hour() >= GameClock.DAY_START_HOUR


## True while a daytime thing can still happen before the turn: it is day now, or the dawn
## comes before the turn (Meetings and Forage allow day things from dawn on).
static func day_left(farm: Node) -> bool:
	return not farm.forage_night() or DataManager.get_number(&"day_night", "dawn_hour", 4.5) < GameClock.DAY_START_HOUR


## A named visit can wait until dark. Only the farm has buildings over the sites. Night
## animals are asked after only while a night is left today, the others while a day is.
static func meetings_left(farm: Node, kind: String, player_id: String) -> int:
	var day: int = GameClock.get_day_index()
	var cave: bool = kind in Meetings.CAVES
	var visits: Array[Dictionary] = _layout("cave" if cave else "meet", farm, day)
	var left: int = 0
	for visit: Dictionary in visits:
		if (kind != "" and visit.kind != kind) or (kind == "" and Meetings.KINDS[visit.kind].night):
			continue
		# A cave has no night or day.
		if not cave and not (night_left(farm) if Meetings.KINDS[visit.kind].night else day_left(farm)):
			continue
		if not farm.met_today(visit.id, player_id) and (cave or not farm.meeting_covered(visit.at)):
			left += 1
	return left


## True until the last hour before the ask's end: the dew drying at 08:00 or the turn of the day.
## Compared as elapsed days from the clock so an exact 07:00 or 05:00 cannot round across.
static func _hour_left(day: int, drying: bool) -> bool:
	var limit: float = GameClock.elapsed_at_hour(day, Forage.DRY_HOUR - 1.0) if drying else GameClock.elapsed_at_hour(day, GameClock.DAY_START_HOUR - 1.0)
	return GameClock.elapsed_days <= limit


## Finds of a kind: frost cannot be picked up once the last night of the day is over.
static func finds_lying(farm: Node, kind: String) -> int:
	# Leave an hour to find the trail or two leaves before the ask expires.
	var day: int = GameClock.get_day_index()
	var morning: int = Forage.dew_morning()
	if kind in ["heap", "dew"] and not _hour_left(day, kind == "dew" and morning == day):
		return 0
	# Pockets counts dew only while the hour is there to pick it.
	var dew_in_time: bool = kind != "" or _hour_left(day, morning == day)
	var taken: Array[String] = farm.forage_taken_today()
	var finds := _layout("forage", farm, day)
	var next: String = Forage.next_track(farm, finds, taken)
	var left: int = 0
	var counts: Dictionary[String, int] = {}
	for find: Dictionary in finds:
		if not Forage.available(find.kind, farm.shopping_lists):
			continue
		if (kind != "" and find.kind != kind) or (kind == "" and Forage.KINDS[find.kind].night):
			continue
		if find.kind == "dew" and (morning < 0 or not dew_in_time):
			continue
		# A named heap can still be reached. Pockets only counts the next step.
		if kind != "heap" and find.id in Forage.TRAIL and find.id != next:
			continue
		if Forage.KINDS[find.kind].night and not night_left(farm):
			continue
		if find.id in taken or farm.forage_covered(find.at):
			continue
		var good := Forage.good(find.kind)
		counts[good] = counts.get(good, 0) + 1
	# Stones and pebbles share storage. A new kind of packet needs a free slot.
	var new_stacks: Array[int] = []
	for good: String in counts:
		var count: int = counts[good]
		while count > 0 and TradeRules.room_problem(farm, good, count) != "":
			count -= 1
		if good.begins_with(FabRules.COLLECTIBLE_INPUT) and not farm.walk_collectibles.has(good.trim_prefix(FabRules.COLLECTIBLE_INPUT)):
			new_stacks.append(count)
		else:
			left += count
	new_stacks.sort()
	for i: int in mini(new_stacks.size(), WalkAreaState.COLLECTIBLES_MAX - farm.walk_collectibles.size()):
		left += new_stacks[-1 - i]
	return left


static func job_open(farm: Node, job: String, player_id: String) -> bool:
	var day: int = GameClock.get_day_index()
	match job:
		"count_doors":
			return BurrowBook.doors_open(farm, day)
		"log_urn":
			return SticksCase.log_problem(farm, day) == ""
		"featured_box":
			if not CurioCase.featured_open(farm.boasts, day, CurioCase.featured(farm.world_seed, day)):
				return false
			if farm.place_of(player_id) == Shuttle.HULLABALOO:
				return true
			# The bench is public. A morning ask can wait for today's flight.
			var flight: float = Shuttle.next_bookable(Shuttle.HULLABALOO, GameClock.elapsed_days)
			return flight >= 0.0 and flight < day and farm.shuttle_licensed and farm.has_reached(Shuttle.PHOBOS) \
				and (farm.hullabaloo_voucher == Hullabaloo.HELD or farm.credits >= Shuttle.fare(farm.skill_perk("shuttle_fare", player_id)))
	return false


## True for a player on an expedition that does not come home today: nothing on the farm can
## be done from there, so only the people where they are ask (QuestEngine.pick_daily).
static func away_all_day(farm: Node, player_id: String, day: int) -> bool:
	var trip: Variant = farm.shuttle_trips.get(player_id)
	return trip is Dictionary and Shuttle.is_expedition(trip) and floori(float(trip.get("ends_at", 0.0))) + 1 > day


# --- Asks given on landing (QuestEngine.landed) -----------------------------------

## The moon or outpost whose people give `quest` to whoever lands there, or "" for an ask of
## the farm's: a daily ask with a `zone` the shuttle flies to.
static func landing_zone(quest: Dictionary) -> String:
	var zone: String = str(quest.get("zone", ""))
	return zone if Shuttle.is_away_place(zone) else ""


## How many of today's finds the player can still take at a landing: those of `kind` on the
## Phobos station decks, the crates of Deimos' Deep stores they have the proof to open, the metal
## samples of the belt claims they may enter. Finds are shared, so what a friend took is gone;
## a hatch the lab level keeps shut counts none.
static func landing_finds(farm: Node, zone: String, kind: String, player_id: String) -> int:
	var day: int = GameClock.get_day_index()
	var left: int = 0
	match zone:
		PhobosDepth.ZONE:
			if farm.phobos_deep_problem() != "":
				return 0
			var taken: Array[String] = farm.phobos_finds_taken_today()
			for deck: Dictionary in [PhobosDepth.layout(farm.world_seed, day), PhobosDepth2.layout(farm.world_seed, day)]:
				for find: Dictionary in deck["finds"]:
					left += int(str(find["kind"]) == kind and not str(find["id"]) in taken)
		DeimosDepth.ZONE:
			if farm.deimos_deep_problem() != "":
				return 0
			var opened: Array[String] = farm.deimos_crates_opened_today()
			for crate: Dictionary in DeimosDepth.layout(farm.world_seed, day)["crates"]:
				left += int(not str(crate["id"]) in opened and (not bool(crate["locked"]) or farm.has_kestrel_proof(player_id)))
		BeltDepth.ZONE:
			var gone: Array[String] = farm.belt_finds_taken_today()
			for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
				if BeltDepth.deep_gate_problem(depth, farm.lab_level(), farm.is_lift_repaired(BeltDepth.ZONE, BeltHazards.STATION_DEPTH)) != "":
					break
				for find: Dictionary in BeltDepth.layout(farm.world_seed, depth, day)["finds"]:
					left += int(not str(find["id"]) in gone)
	return left
