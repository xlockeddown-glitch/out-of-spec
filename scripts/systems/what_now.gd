class_name WhatNow
extends RefCounted
## A read-only shortlist. The destination may be a walk away. Only the host
## checks distance and takes the action when the player gets there.

static func ideas(farm: Node, player_id: String) -> Array[Dictionary]:
	return shortlist(farm, player_id, [])


## A page already being read keeps its unfinished rows, even if a new
## ask would otherwise push a chosen outing out of the first three.
static func shortlist(farm: Node, player_id: String, keep: Array[String]) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var day: int = GameClock.get_day_index()
	var guided: String = QuestGuide.guided(farm, player_id)
	var goal: Dictionary = {}
	var today: Dictionary = {}
	var best: float = INF
	var home: bool = farm.place_of(player_id) == ZonePresence.FARM
	for row: Dictionary in QuestLog.of(farm, player_id).open:
		var id: String = row.id
		if QuestPin.declined(id):
			continue
		var quest: Dictionary = DataManager.get_record(&"quests", id, "quests")
		var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
		var entry: Dictionary = farm.player_quest_state[player_id][id] if own else farm.quest_state[id]
		var step: Dictionary = QuestLog.open_step(quest, entry)
		var place: String = QuestGuide.place_of(id, step.id)
		var key: String = id + "/" + step.id
		var words: String = QuestLog.step_text(row)
		var daily: bool = QuestEngine.is_daily(quest)
		if daily and entry.accepted != day:
			continue
		if id == RecoveryChain.QUEST:
			var next: Dictionary = RecoveryChain.next_step(farm)
			if next.is_empty() or next.action in ["audit", "wait", "away", "fuel_wait"]:
				continue
			words = next.text
			place = next.place
			key += "/%s/%s" % [next.action, next.instrument]
		elif not _ready_now(farm, player_id, quest, step, maxi(1, row.need - row.have)):
			continue
		if daily and id != guided:
			today = _idea("Today", key, words, "Asked by " + row.giver, place)
			continue
		var left: float = quest.steps.size() - entry.steps_done.size() - float(row.have) / maxi(row.need, 1)
		if id == guided:
			left = -1.0
		elif key in keep:
			left = -0.5
		if left < best:
			best = left
			goal = _idea("Goal", key, words, row.title, place)
	if not goal.is_empty():
		rows.append(goal)
	if home:
		var chore: Dictionary = _farm(farm, player_id)
		if not chore.is_empty():
			rows.append(chore)
	if today.is_empty() and home:
		for job: Dictionary in farm.active_jobs:
			if farm.job_bench_problem(job, player_id) == "":
				today = _idea("Today", "bench/" + job.job_id, "Check " + job.item, job.customer + " is waiting.", "cal_lab")
				break
	if today.is_empty() and home:
		for job: Dictionary in farm.job_board:
			if farm.job_accept_problem(job) == "":
				today = _idea("Today", "job/" + job.id, "Check the job board", job.item + " is still open.")
				break
	if not today.is_empty():
		rows.append(today)
	if home and (rows.size() < 3 or keep.any(func(id: String) -> bool:
			return not rows.any(func(row: Dictionary) -> bool: return row.id == id))):
		var little: Dictionary = _little(farm, player_id, day, keep)
		if rows.size() == 3 and little.get("id") in keep:
			for i: int in range(2, -1, -1):
				if rows[i].id not in keep:
					rows.remove_at(i)
					break
		if rows.size() < 3 and not little.is_empty():
			rows.append(little)
	if rows.is_empty():
		rows.append(_idea("Rest", "rest", "A fine time to rest.", "Nothing pressing here."))
	return rows


static func _idea(kind: String, id: String, words: String, why: String, place: String = "") -> Dictionary:
	return {"id": id, "text": words, "why": why, "place": place, "kind": kind}


## Offer counts are for a whole ask. Check only the work left, and never
## send someone to a night visit just because tonight is still to come.
static func _ready_now(farm: Node, who: String, quest: Dictionary, step: Dictionary, need: int) -> bool:
	var home: bool = farm.place_of(who) == ZonePresence.FARM
	var drive: bool = home and farm.tractor_lock_for(who) == "" and not farm.rover_is_away(farm.rover_for(who))
	match str(step.get("counter", "")):
		"plant_crop":
			return drive and farm.current_seed() != "" and farm.plantings.size() < GameState.PLOT.get_area()
		"crops_sold_in_spec":
			var ready: int = 0
			for crop: Dictionary in farm.harvest_bin:
				if farm.lin_counts_in_spec(crop) and crop.crop_id == step.where.crop_id:
					ready += 1
			return home and ready >= need and BurrowVisits.lin(farm) == ""
		"take_valles_core":
			return farm.place_of(who) == "valles_marineris"
		"read_probe":
			return home and not farm.is_tagged(GameState.SOIL_PROBE_ID)
		"till":
			return drive and farm.untilled_cells() >= need
		"blocks_found", "dig":
			return drive
		"mine_fissure":
			return drive and farm.open_fissures() >= need
		"fish_west_river":
			return home and Fishing.cast_problem(farm, who, Fishing.WEST_RIVER) == ""
		"talk_npc":
			return _person(farm, who) != "" and DailyOffers.value(farm, {"check": "people_to_greet"}, who) >= need
		"mine_stone_seam":
			return drive and _mine(farm, who)
		"pet_feed_hen":
			return home and DailyOffers.feed_for(farm, "dome_hen", who) >= need
		"check_with_block:*", "check_with_block:rover_steering_encoder":
			return drive and not farm.block_in_hand().is_empty() and not farm.is_tagged(GameState.STEERING_ID)
		"meet_night_rabbits", "forage_frost":
			if not farm.forage_night():
				return false
		"meet_*":
			if farm.forage_night():
				return false
	if QuestEngine.is_seat_step(step):
		return home and farm.can_slot_spool()
	if QuestEngine.is_stack_step(step):
		return drive and GaugeStack.pieces_of(farm.gauge_pieces().keys()).size() >= GaugeStack.MIN_BLOCKS
	if QuestEngine.is_service_step(step):
		return drive and farm.wheels_due()
	if step.check == "owns_standard":
		return drive and farm.standard_purchase_problem(step.standard_id, who) == ""
	if QuestEngine.is_daily(quest):
		var zone: String = DailyOffers.landing_zone(quest)
		if (zone != "" and zone != farm.place_of(who)) or (zone == "" and not home):
			return false
		var offer: Dictionary = quest.offer.duplicate()
		if offer.when in ["meetings_left", "finds_lying", "landing_finds", "vent_samples_left"]:
			offer.at_least = need
		return QuestEngine.offer_holds(farm, offer, [who], who)
	if step.get("log") == "cal_log":
		if step.get("where", {}).get("interval_evidence", false):
			return DailyOffers.due_ahead(farm, who) >= need
		return _bench(farm, who, false, QuestEngine.step_instrument(step)) != ""
	if step.check == "side_stage" and farm.side_state.has(quest.id):
		var rule: SideRules = SideCase.rules(quest.id)
		return rule != null and rule.place_problem(farm, who, farm.side_state[quest.id].stage, "step", "talk") == ""
	# A passive milestone (an audit, a level, a delivery) isn't an errand.
	return false


static func _bench(farm: Node, who: String, overdue: bool, only: String = "") -> String:
	for id: String in farm.unit_ids():
		if only != "" and id != only:
			continue
		var sensor: DriftingSensor = farm.get_sensor(id)
		if overdue and not sensor.is_overdue(GameClock.get_day_index()):
			continue
		if farm.standard_problem(sensor.calibrated_by) == "" and farm.bench_problem(id, who) == "":
			return id
	return ""


static func _farm(farm: Node, who: String) -> Dictionary:
	var rover: String = farm.rover_for(who)
	if farm.tractor_lock_for(who) == "" and not farm.rover_is_away(rover):
		for cell: Vector3i in farm.plantings:
			if farm.is_crop_ready(cell):
				return _idea("Farm", "crop/%s" % cell, "Harvest the plot", farm.crop_name(farm.plantings[cell].crop_id) + " is ripe.", "farm")
		if RoverFuel.band(farm.rover_fuel_liters(rover)) == RoverFuel.FAIL and farm.fuel_can_at(who, rover).get("action") == &"pour_fuel":
			return _idea("Farm", "fuel", "Pour in a fuel can", "Your tank is low.", "tractor")
	if farm.cistern_liters <= 0 and not farm.plantings.is_empty() and WaterPlant.legal(farm).plant_deliver_farm:
		return _idea("Farm", "water", "Check the clean tank", "The cistern is dry.", "plant_tank")
	for group: String in farm.animal_group_ids():
		if not farm.animal_fed_today(group) and farm.feed_bin_total() > 0:
			return _idea("Farm", "feed/" + group, "Feed the " + str(farm.animal_group(group).name).to_lower(), "No meal yet today.")
		if farm.animal_gifts_waiting(group) > 0:
			return _idea("Farm", "gift/" + group, "Visit the " + str(farm.animal_group(group).name).to_lower(), "A gift is waiting.")
	var tool: String = _bench(farm, who, true)
	if tool != "":
		return _idea("Farm", "cal/" + tool, "Check " + farm.instrument_name(tool), "Past its due date.", "cal_lab")
	return {}


static func _person(farm: Node, who: String) -> String:
	for id: String in ["kestrel", "lin", "bram"]:
		if farm.npc_present(id) and not farm.talked_today(id, who) and farm.npc_reach_problem(id, who) == "":
			if id != "lin" or BurrowVisits.lin(farm) == "":
				return id
	return ""


static func _mine(farm: Node, who: String) -> bool:
	if not farm.mine_gate_open:
		return false
	var state: WalkAreaState = farm.walk_area_state(MineCrawl.ID)
	return state != null and HandMining._check(farm, state, state.area.node_in("stone_seam"), who) == ""


static func _little(farm: Node, who: String, day: int, keep: Array[String]) -> Dictionary:
	var picks: Array[Dictionary] = []
	var layout: Dictionary = Forage.current(farm.world_seed)
	var taken: Array[String] = farm.forage_taken_today()
	for find: Dictionary in layout.finds:
		if find.kind not in ["stone", "packet", "pebble", "tin"]:
			continue
		if farm.forage_site_problem(find.id, find, layout, taken) == "" and farm.forage_room_problem(find, who) == "":
			var name: String = Forage.KINDS[find.kind].name
			picks.append(_idea("Little", find.id, "Pick up a " + find.kind, name + " on the ground.", "forage/" + find.id))
			break
	var person: String = _person(farm, who)
	if person != "":
		picks.append(_idea("Little", "talk/" + person, "Talk to " + NpcFigure.NAMES[person], "No hello yet today.", person))
	if Fishing.cast_problem(farm, who, Fishing.WEST_RIVER) == "" and farm._angling.get(who, {}).get("caught_day") != day:
		picks.append(_idea("Little", "fish", "Fish the West River", "Your pole is ready.", "river_bank"))
	if farm.tractor_lock_for(who) == "" and not farm.rover_is_away(farm.rover_for(who)) and _mine(farm, who):
		picks.append(_idea("Little", "mine", "Mine the Stone Seam", "The crawlspace has stone.", "mine_pad"))
	if farm.forage_night() and GameState.Gnats.outside(farm, who) and GameState.Gnats.done(farm, who, day) == 0 and farm.gnat_jars.get(who, {}).get("mask", 0) == 0:
		picks.append(_idea("Little", "gnats", "Look for glow gnats", "Jars are by the tree.", "gnats"))
	var sand: Dictionary = farm.sand_castles
	if sand.get("plots", {}).size() < 4 and sand.get("players", {}).get(who, [-1])[0] != day and GameState.Castles.site(farm).is_finite():
		picks.append(_idea("Little", "sand", "Build on the red sand", "A plot is free.", "sand"))
	if farm.fetch_books.get(who, {}).get("day") != day and PetFetch.ready(farm, who, farm.active_pet(who)):
		picks.append(_idea("Little", "fetch", "Play fetch", "Your pet is here."))
	for pick: Dictionary in picks:
		if pick.id in keep:
			return pick
	return {} if picks.is_empty() else picks[posmod(day - 1, picks.size())]
