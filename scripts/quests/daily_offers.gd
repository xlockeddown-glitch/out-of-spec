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

const CHECKS: Array[String] = ["due_ahead", "feed_for", "animal_gifts", "dishes_ready", "people_to_greet", "own_rover_repair", "deposit_open"]
## Who can be talked to on any day, from the farm: they walk its rounds.
const ALWAYS_ABOUT: Array[String] = ["bram", "lin"]


## One check's reading for `player_id`, 0 for a check that is not here.
static func value(farm: Node, offer: Dictionary, player_id: String) -> int:
	match str(offer.get("check", "")):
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
	return ""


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
		if sensor.last_cal_day >= 0 and today - sensor.last_cal_day < ceili(sensor.cal_interval_days / 2.0):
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


## True for a player on an expedition that does not come home today: nothing on the farm can
## be done from there, so no ask is made (QuestEngine.pick_daily).
static func away_all_day(farm: Node, player_id: String, day: int) -> bool:
	var trip: Variant = farm.shuttle_trips.get(player_id)
	return trip is Dictionary and Shuttle.is_expedition(trip) and floori(float(trip.get("ends_at", 0.0))) + 1 > day
