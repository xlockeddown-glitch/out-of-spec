class_name WhatNow
extends RefCounted
## A read-only shortlist. The destination may be a walk away. Only the host
## checks distance and takes the action when the player gets there.

## The asks of the farm that are done somewhere else, by their step's counter. Only places
## with a field phone: the dome has none, so its asks are listed on the farm alone.
const DONE_AT: Dictionary[String, String] = {
	"find:lava_tubes:vent_sample": GameState.TUNNELS_ZONE,
}
## Closer to the middle of the farm than this, a lost thing has no side.
const MIDDLE_M: float = 25.0
## Little games that only mean something once the farm has dug and mined for a few days (WithinReach.ideas_open).
const LATER_GAMES: Array[String] = ["core_halves"]
const BED: String = "bed"


static func ideas(farm: Node, player_id: String) -> Array[Dictionary]:
	return shortlist(farm, player_id, [])


## A page already being read keeps its unfinished rows, even if a new
## ask would otherwise push a chosen outing out of the first three. The `chosen` row
## comes before all others of its kind. An unchosen game only takes a spare last row.
static func shortlist(farm: Node, player_id: String, keep: Array[String], chosen: String = "") -> Array[Dictionary]:
	var wanted: Array[String] = keep.duplicate()
	if chosen != "":
		wanted.erase(chosen)
		wanted.push_front(chosen)
	var rows: Array[Dictionary] = []
	var day: int = GameClock.get_day_index()
	var open_rows: Array = QuestLog.open_of(farm, player_id)
	var guided: String = QuestGuide.guided(farm, player_id, open_rows)
	# The quest that leads with nothing pinned is the goal here too, also with "Show the way" off.
	var lead: String = QuestLead.of(farm, player_id, open_rows) if guided == "" else ""
	var goal: Dictionary = {}
	var asks: Array[Dictionary] = []
	var best: float = INF
	var home: bool = farm.place_of(player_id) == ZonePresence.FARM
	for row: Dictionary in open_rows:
		var id: String = row.id
		if QuestPin.declined(id) or (row.kind == "first" and guided != "" and id != guided):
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
		elif id != lead and not _ready_now(farm, player_id, quest, step, maxi(1, row.need - row.have)):
			# One that was the goal stays chosen when a newer quest takes the lead.
			if key not in wanted or step.has("counter") or daily or QuestLead.waits(farm, player_id, quest):
				continue
		if daily and id != guided:
			asks.push_front(_idea("Today", key, words, "Asked by " + row.giver, place))
			continue
		var left: float = quest.steps.size() - entry.steps_done.size() - float(row.have) / maxi(row.need, 1)
		if key == chosen:
			left = -2.0
		elif id == guided or id == lead:
			left = -1.0
		elif key in keep:
			left = -0.5
		if left < best:
			best = left
			goal = _idea("Goal", key, words, row.title, place)
	if not goal.is_empty():
		rows.append(goal)
	var visit: Dictionary = LabVisits.open_visit(farm)
	if not visit.is_empty():
		var lab: Dictionary = LabVisits.place(visit.place)
		asks.append(_idea("Today", "visit/%d" % visit.n, LabVisits.line("today_words").format(lab), LabVisits.line("today_why").format(lab)))
	if home:
		var chore: Dictionary = _farm(farm, player_id, wanted)
		if not chore.is_empty():
			rows.append(chore)
		_add_jobs(farm, player_id, asks, wanted)
	if not asks.is_empty():
		rows.append(_first(asks, wanted))
	_add_here(farm, player_id, rows, wanted)
	var picked: Dictionary = {}
	if home and chosen.begins_with(TodaySpots.PREFIX):
		if rows.size() == 3:
			return rows
		# Reserve the last button for the chosen game without moving it ahead of a little idea.
		picked = TodaySpots.row(farm, player_id, day, chosen)
		if rows.size() == 2 and not picked.is_empty():
			rows.append(_game_idea(picked, day))
			return rows
	var near_set: Dictionary = _near_set(farm, wanted, day) if home else {}
	if near_set.get("id", "") in wanted:
		if rows.size() == 3:
			var out: int = rows.rfind_custom(func(row: Dictionary) -> bool: return row.id not in wanted)
			if out >= 0 or near_set.id == chosen:
				rows.remove_at(out if out >= 0 else 2)
		if rows.size() < 3:
			rows.append(near_set)
		near_set = {}
	if home and (rows.size() < 3 or wanted.any(func(id: String) -> bool: return not _has(rows, id))):
		var little: Dictionary = _little(farm, player_id, day, wanted, chosen, rows)
		if rows.size() == 3 and little.get("id") in wanted:
			var out: int = rows.rfind_custom(func(row: Dictionary) -> bool: return row.id not in wanted)
			if out >= 0 or little.id == chosen:
				rows.remove_at(out if out >= 0 else 2)
		if rows.size() < 3 and not little.is_empty():
			rows.append(little)
		if rows.size() < 3 and not near_set.is_empty():
			rows.append(near_set)
		if rows.size() < 3:
			var game := _game(farm, player_id, day) if picked.is_empty() else _game_idea(picked, day)
			if not game.is_empty():
				rows.append(game)
	if home and _bedtime(farm, day, rows):
		rows.resize(mini(rows.size(), 2))
		rows.push_front(_idea("Rest", BED, "Today's work is done",
			"Look around, or open the menu (%s) and press %s to go to bed." % [ActionsMenuUI.CHORD_TEXT if Controls.shown_pad() else Controls.key_label(&"open_actions"), EndDayPage.TITLE]))
	if rows.is_empty():
		var soon: Dictionary = NextQuests.lines(farm, player_id)
		rows.append(_idea("Rest", "rest", soon.text, soon.why))
	return rows


## The first days, once the first jobs are done and no work, ask or game is left in `rows`:
## nothing else tells a new player that the day can end before night.
static func _bedtime(farm: Node, day: int, rows: Array[Dictionary]) -> bool:
	return (day <= FirstDays.length() and QuestEngine.is_done(farm, "first_calibration")
		and not rows.any(func(row: Dictionary) -> bool: return row.kind != "Little" or str(row.id).begins_with(TodaySpots.PREFIX)))


## A set with only a few things missing (FinishedSets). It takes turns with the day's game: every second day.
static func _near_set(farm: Node, wanted: Array[String], day: int) -> Dictionary:
	var ideas: Array[Dictionary] = []
	for row: Array in FinishedSets.nearly(farm):
		ideas.append(_idea("Little", "set/" + row[0], FinishedSets.goal(row), FinishedSets.why(row)))
	var idea: Dictionary = _first(ideas, wanted)
	return idea if day % 2 == 0 or idea.get("id", "") in wanted else {}


static func _has(rows: Array[Dictionary], id: String) -> bool:
	return rows.any(func(row: Dictionary) -> bool: return row.id == id)


## The first of the `wanted` rows that is here, or else the first row, or {}.
static func _first(rows: Array[Dictionary], wanted: Array[String]) -> Dictionary:
	for id: String in wanted:
		for row: Dictionary in rows:
			if row.id == id:
				return row
	return {} if rows.is_empty() else rows[0]


## Whether a chosen idea waits for its player, who is somewhere it can't be done. A quest's
## waits only while that same step is open, the rest until they are done.
static func waits(farm: Node, who: String, choice: Dictionary) -> bool:
	if farm.place_of(who) == ZonePresence.FARM:
		return false
	var id: String = choice.id
	if choice.kind in ["Farm", "Little"] or id.begins_with("bench/") or id.begins_with("job/") or id.begins_with("house_call/") or id.begins_with("visit/"):
		return not _done(farm, who, choice)
	for row: Dictionary in QuestLog.open_of(farm, who):
		if not id.begins_with(row.id + "/"):
			continue
		var quest: Dictionary = DataManager.get_record(&"quests", row.id, "quests")
		var own: bool = quest.get("scope") == QuestEngine.SCOPE_PLAYER
		var entry: Dictionary = farm.player_quest_state[who][row.id] if own else farm.quest_state[row.id]
		if row.id == RecoveryChain.QUEST:
			var next: Dictionary = RecoveryChain.next_step(farm)
			if next.is_empty() or id.get_slice("/", 2) != next.action or id.get_slice("/", 3) != next.instrument:
				return false
		return QuestLog.open_step(quest, entry).id == id.get_slice("/", 1) \
			and (not QuestEngine.is_daily(quest) or entry.accepted == GameClock.get_day_index())
	return false


## Whether a farm row was done while its player was away, by them or a friend. One that is
## only blocked for now is not done.
static func _done(farm: Node, who: String, choice: Dictionary) -> bool:
	var id: String = choice.id
	var day: int = GameClock.get_day_index()
	var name: String = id.get_slice("/", 1)
	var head: String = id.get_slice("/", 0)
	if head == BuiltWheels.DIGGER or head in BuiltWheels.RIDES:
		if (who in farm.diggers if head == BuiltWheels.DIGGER else FirstWheels.owns(farm.rides, who, head)):
			return true
		for part: Dictionary in BuiltWheels.plan(head).parts:
			if part.id == name:
				return BuiltWheels.count(farm, who, part.source) >= part.count
		return false
	match head:
		"here":
			return not AwayThings.rows(farm, who).any(func(row: Dictionary) -> bool: return row.id == id)
		"today":
			return choice.get("day", day) != day or TodaySpots.row(farm, who, day, id).is_empty()
		"set":
			return FinishedSets.is_done(farm, name) or FinishedSets.left(farm, name) == 0
		"crop":
			return not farm.plantings.keys().any(farm.is_crop_ready)
		"sell":
			return farm.harvest_bin.is_empty()
		"fuel":
			return not farm.is_tagged(GameState.FUEL_GAUGE_ID) and not _fuel_low(farm, farm.rover_for(who))
		"feed":
			return farm.animal_fed_today(name)
		"gift":
			return farm.animal_gifts_waiting(name) == 0
		"cal":
			var sensor: DriftingSensor = farm.get_sensor(name)
			return sensor == null or not sensor.is_overdue(day)
		"send":
			return name not in StandardsDue.to_send(farm, day)
		"water":
			return farm.cistern_liters > 0
		"bench":
			return not farm.active_jobs.any(func(job: Dictionary) -> bool: return job.job_id == name)
		"job":
			return not farm.job_board.any(func(job: Dictionary) -> bool: return job.id == name)
		"house_call":
			return not HouseCall.is_open(farm) or HouseCall.call_of(farm).id != name
		"visit":
			return LabVisits.open_visit(farm).get("n", 0) != name.to_int()
		"talk":
			return farm.talked_today(name, who)
		"fish":
			return _caught_today(farm, who)
		"mine":
			var mine: WalkAreaState = farm.walk_area_state(MineCrawl.ID)
			return mine != null and not HandMining.available(mine, mine.area.node_in("stone_seam"), floori(GameClock.elapsed_days))
		"gnats":
			return GameState.Gnats.done(farm, who, day) != 0
		"sand":
			return farm.sand_castles.get("players", {}).get(who, [-1])[0] == day
		"fetch":
			return farm.fetch_books.get(who, {}).get("day") == day
	return choice.kind == "Little" and id in farm.forage_taken_today()


## By the gauge alone. The phone shows no reading while the gauge is tagged out, so neither does a row.
static func _fuel_low(farm: Node, rover: String) -> bool:
	return not farm.is_tagged(GameState.FUEL_GAUGE_ID) and RoverFuel.band(farm.rover_fuel_reading(rover)) == RoverFuel.FAIL


## What is still to do where this player stands, away from the farm. A wanted one comes first.
static func _add_here(farm: Node, who: String, rows: Array[Dictionary], wanted: Array[String]) -> void:
	var here: Array[Dictionary] = AwayThings.rows(farm, who)
	for id: String in wanted:
		var at: int = here.find_custom(func(row: Dictionary) -> bool: return row.id == id)
		if at >= 0:
			here.push_front(here.pop_at(at))
	var most: int = int(DataManager.get_number(&"within_reach", "away/most", 2))
	for i: int in mini(most, mini(here.size(), 3 - rows.size())):
		rows.append(here[i])


## After the asks: the bench, then the house call, then the board. A later one is only looked at when it is wanted.
static func _add_jobs(farm: Node, who: String, asks: Array[Dictionary], wanted: Array[String]) -> void:
	for job: Dictionary in farm.active_jobs:
		var id: String = "bench/" + job.job_id
		if (asks.is_empty() or id in wanted) and farm.job_bench_problem(job, who) == "":
			asks.append(_idea("Today", id, "Check " + job.item, job.customer + " is waiting.", "cal_lab"))
	var place: Dictionary = HouseCall.row_of(farm)
	if HouseCall.is_open(farm) and not place.is_empty():
		var id: String = "house_call/" + place.id
		if asks.is_empty() or id in wanted:
			asks.append(_idea("Today", id, HouseCall.job_line(farm), HouseCall.line("why").format(HouseCall.words(farm)), place.place))
	for job: Dictionary in farm.job_board:
		var id: String = "job/" + job.id
		if (asks.is_empty() or id in wanted) and farm.job_accept_problem(job) == "":
			asks.append(_idea("Today", id, "Check the job board", job.item + " is still open."))


static func _idea(kind: String, id: String, words: String, why: String, place: String = "") -> Dictionary:
	return {"id": id, "text": words, "why": why, "place": place, "kind": kind}


static func _can_plant(farm: Node) -> bool:
	if farm.current_seed() == "":
		return false
	var free: int = GameState.FIELD.get_area()
	for cell: Vector3i in farm.plantings:
		if farm.field_problem(cell) == "":
			free -= 1
	return free > 0


## Offer counts are for a whole ask. Check only the work left, and never
## send someone to a night visit just because tonight is still to come.
static func _ready_now(farm: Node, who: String, quest: Dictionary, step: Dictionary, need: int) -> bool:
	var home: bool = farm.place_of(who) == ZonePresence.FARM
	var drive: bool = home and farm.tractor_lock_for(who) == "" and not farm.rover_is_away(farm.rover_for(who))
	match str(step.get("counter", "")):
		"plant_crop":
			return drive and _can_plant(farm)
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
			return drive and (farm.untilled_cells() >= need or _can_plant(farm))
		"blocks_found", "dig":
			return home
		"mine_fissure":
			return drive and farm.open_fissures() >= need
		"fish_west_river":
			return home and Fishing.cast_problem(farm, who, Fishing.WEST_RIVER) == ""
		"talk_npc":
			return _person(farm, who) != "" and DailyOffers.value(farm, {"check": "people_to_greet"}, who) >= need
		"mine_stone_seam", "mine_crawl_stone_seam":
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
		var there: bool = DONE_AT.get(str(step.get("counter", "")), ZonePresence.FARM) == farm.place_of(who)
		if (zone != "" and zone != farm.place_of(who)) or (zone == "" and not home and not there):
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


## The row for a ripe crop, or {}. The phone's NEXT uses it too (QuestGuide).
static func ripe_crop(farm: Node, who: String) -> Dictionary:
	if farm.tractor_lock_for(who) != "" or farm.rover_is_away(farm.rover_for(who)):
		return {}
	for cell: Vector3i in farm.plantings:
		if farm.is_crop_ready(cell):
			return _idea("Farm", "crop", "Harvest the plot", farm.crop_name(farm.plantings[cell].crop_id) + " is ripe.", "farm")
	return {}


static func _farm(farm: Node, who: String, wanted: Array[String]) -> Dictionary:
	var rows: Array[Dictionary] = []
	var rover: String = farm.rover_for(who)
	# The pod leaves in the evening, so a standard that needs it comes before a crop that can wait.
	if farm.drop_pod_present:
		_add_standards(farm, rows, wanted)
	if farm.tractor_lock_for(who) == "" and not farm.rover_is_away(rover):
		var crop: Dictionary = ripe_crop(farm, who)
		if not crop.is_empty():
			rows.append(crop)
		if _fuel_low(farm, rover) and farm.fuel_can_at(who, rover).get("action") == &"pour_fuel":
			rows.append(_idea("Farm", "fuel", "Pour in a fuel can", "Your tank is low.", "tractor"))
	for group: String in farm.animal_group_ids():
		if not farm.animal_fed_today(group) and farm.feed_bin_total() > 0:
			rows.append(_idea("Farm", "feed/" + group, "Feed the " + str(farm.animal_group(group).name).to_lower(), "No meal yet today."))
		if farm.animal_gifts_waiting(group) > 0:
			rows.append(_idea("Farm", "gift/" + group, "Visit the " + str(farm.animal_group(group).name).to_lower(), "A gift is waiting."))
	var tools: Array[String] = []
	if rows.is_empty():
		tools.append("")
	for id: String in wanted:
		if id.begins_with("cal/"):
			tools.append(id.trim_prefix("cal/"))
	for only: String in tools:
		var tool: String = _bench(farm, who, true, only)
		if tool != "" and not _has(rows, "cal/" + tool):
			rows.append(_idea("Farm", "cal/" + tool, "Check " + farm.instrument_name(tool), "It is overdue at the dome bench, so its readings may be wrong.", "cal_lab"))
	# Last: whether the plant's tank holds any is for its own screen to say.
	if (rows.is_empty() or "water" in wanted) and farm.cistern_liters <= 0 and not farm.plantings.is_empty() \
			and WaterPlant.legal(farm).plant_deliver_farm and farm._tank_refused != tank_mark(farm):
		rows.append(_idea("Farm", "water", "Check the clean tank", "The cistern is dry.", "plant_tank"))
	# A full bin can wait, so selling comes after everything that can't.
	if (rows.is_empty() or "sell" in wanted) and not farm.harvest_bin.is_empty() \
			and farm.tractor_lock_for(who) == "" and not farm.rover_is_away(rover):
		var crops: bool = farm.harvest_bin.any(func(entry: Dictionary) -> bool: return not entry.has("gift_id"))
		rows.append(_idea("Farm", "sell", "Sell your crops to Lin" if crops else "Sell the gifts to Lin", "Drive the rover into Bram's bay.", "bram_bay"))
	# Without a pod the trip costs more, and many will wait for the next one.
	if not farm.drop_pod_present:
		_add_standards(farm, rows, wanted)
	return _first(rows, wanted)


## The next standard to send to OIRM, if the farm can pay for the trip. Another one only when it is wanted.
static func _add_standards(farm: Node, rows: Array[Dictionary], wanted: Array[String]) -> void:
	if farm.credits < farm.oirm_trip_fee():
		return
	var day: int = GameClock.get_day_index()
	for id: String in StandardsDue.to_send(farm, day):
		if rows.is_empty() or "send/" + id in wanted:
			rows.append(_idea("Farm", "send/" + id, StandardsDue.row_words(farm, id), StandardsDue.row_why(farm, id, day), "cal_lab"))


## All a player can see of the water plant today. A refusal is remembered with it, so the
## tank is not suggested again until something they can see has changed.
static func tank_mark(farm: Node) -> int:
	return [GameClock.get_day_index(), WaterPlant.view(farm)].hash()


static func _person(farm: Node, who: String, only: String = "") -> String:
	for id: String in ["kestrel", "lin", "bram"]:
		if only != "" and id != only:
			continue
		if farm.npc_present(id) and not farm.talked_today(id, who) and farm.npc_reach_problem(id, who) == "":
			if id != "lin" or BurrowVisits.lin(farm) == "":
				return id
	return ""


static func _mine(farm: Node, who: String) -> bool:
	if not farm.mine_gate_open:
		return false
	var state: WalkAreaState = farm.walk_area_state(MineCrawl.ID)
	return state != null and HandMining._check(farm, state, state.area.node_in("stone_seam"), who) == ""


## Which part of the farm a lost thing is in: enough to go and look, never the spot.
static func _side(find: Dictionary) -> String:
	if find.at.length() < MIDDLE_M:
		return "Try the middle of the farm."
	const SIDES: Array[String] = ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
	var side: String = SIDES[PlaceBearing.WORDS.find(PlaceBearing.bearing_word(Vector2.ZERO, find.at))]
	return "Try the farm’s %s %s." % [side, "edge" if Forage.KINDS[find.kind].ring else "side"]


static func _built_ride(farm: Node, who: String, shown: Array[Dictionary]) -> Dictionary:
	for kind: String in BuiltWheels.RIDES:
		if FirstWheels.owns(farm.rides, who, kind) or not BuiltWheels.unlocked(farm, who, kind):
			continue
		if kind == BuiltWheels.TRAIL:
			return _trail(farm, who, shown)
		var ride: Dictionary = BuiltWheels.RIDES[kind]
		var have: Dictionary = BuiltWheels.progress(farm, who, kind)
		if BuiltWheels.earned(have, kind) == ride.parts.size():
			return _idea("Little", kind + "/build", "Build your " + BuiltWheels.label(kind), "Free at Bram's workbench.", "bram_bay")
		for part: Dictionary in ride.parts:
			if have[part.id] < part.count:
				var why := "%s: %s %d of %d" % [ride.name, part.name, have[part.id], part.count]
				return _idea("Little", kind + "/" + part.id, BuiltWheels.hint(farm, who, part), why, "")
	return {}


static func _digger(farm: Node, who: String) -> Dictionary:
	if who in farm.diggers:
		return {}
	var have := BuiltWheels.progress(farm, who, BuiltWheels.DIGGER)
	for part: Dictionary in BuiltWheels.TOOLS[BuiltWheels.DIGGER].parts:
		if have[part.id] < part.count:
			var why := "Digger: %s %d of %d" % [part.name, have[part.id], part.count]
			var words: String = "Dig new ground with your shovel" if part.id == "bucket" else part.hint
			return _idea("Little", "digger/" + part.id, words, why, {"arm": "tractor", "hoses": "bram_bay"}.get(part.id, ""))
	return _idea("Little", "digger/build", "Build your rover digger", "At Bram's workbench.", "bram_bay")


static func _trail(farm: Node, who: String, shown: Array[Dictionary]) -> Dictionary:
	if FirstWheels.owns(farm.rides, who, BuiltWheels.TRAIL):
		return {}
	for row: Dictionary in shown:
		if row.id.get_slice("/", 0) in ["brams_ore_run", "to_the_click"]:
			return {}
	var have: Dictionary = BuiltWheels.progress(farm, who)
	if BuiltWheels.earned(have) == BuiltWheels.RIDES[BuiltWheels.TRAIL].parts.size():
		return _idea("Little", "trail/build", "Build your trail board", "Free at Bram's workbench.", "bram_bay")
	var quest: Dictionary = BuiltWheels.ore_run()
	if quest.is_empty():
		return {}
	# Fissures are finds. Lead to the tractor that drills them, never to buried ore.
	var drill: bool = _ready_now(farm, who, quest, quest.steps[0], 1)
	if not have.deck and not QuestPin.declined(quest.id):
		if farm.player_quest_state.get(who, {}).has(quest.id):
			if drill:
				return _idea("Little", "trail/deck", "Mine a fissure for Bram's Ore Run", "Earn the trail board deck.", "tractor")
		elif QuestEngine.is_offered(farm, quest, [who], who) and farm.npc_present("bram") and farm.npc_reach_problem("bram", who) == "":
			return _idea("Little", "trail/deck", "Take Bram's Ore Run", "Earn the trail board deck.", "bram")
	if not have.motor and farm.wheels_due() and farm.tractor_lock_for(who) == "" and not farm.rover_is_away(farm.rover_for(who)):
		return _idea("Little", "trail/motor", "Park at Bram's for the wheel nuts", "Earn the hub motor for everyone.", "bram_bay")
	for part: Dictionary in BuiltWheels.RIDES[BuiltWheels.TRAIL].parts:
		if have[part.id] >= part.count or part.source not in ["mine_fissure", "finds"]:
			continue
		var why := "Trail board: %s %d of %d" % [part.name, have[part.id], part.count]
		if drill:
			return _idea("Little", "trail/" + part.id, "Mine a crystal fissure", why, "tractor")
		if part.source == "finds" and _ready_now(farm, who, {}, {"counter": "mine_stone_seam"}, 1):
			return _idea("Little", "trail/tires", "Mine the Stone Seam", why, "mine_pad")
	return {}


static func _caught_today(farm: Node, who: String) -> bool:
	return Fishing.landed_today(farm, who, Fishing.WEST_RIVER) > 0 or Fishing.landed_today(farm, who, "west_river_lake") > 0


## Start at the same game all day. Crossing off a different one can't move the pick.
static func _game(farm: Node, who: String, day: int) -> Dictionary:
	var books := TodaySpots.GAMES.keys()
	var start := posmod(who.hash() + day, books.size())
	var pick: Dictionary = {}
	var best := books.size()
	for row: Dictionary in TodaySpots.read(farm, who, day).rows:
		if not WithinReach.ideas_open(farm, who) and row.id.trim_prefix(TodaySpots.PREFIX) in LATER_GAMES:
			continue
		var rank := posmod(books.find(row.id.trim_prefix(TodaySpots.PREFIX)) - start, books.size())
		if rank < best:
			best = rank
			pick = row
	if pick.is_empty():
		return {}
	return _game_idea(pick, day)


static func _game_idea(pick: Dictionary, day: int) -> Dictionary:
	var idea := _idea("Little", pick.id, pick.name, pick.line, pick.id)
	idea.day = day
	return idea


## `chosen` may be under way: a jar in hand, a ball in the air or a drive there is no reason to drop it.
static func _little(farm: Node, who: String, day: int, wanted: Array[String], chosen: String, shown: Array[Dictionary] = []) -> Dictionary:
	var picks: Array[Dictionary] = []
	var layout: Dictionary = Forage.current(farm.world_seed)
	var taken: Array[String] = farm.forage_taken_today()
	for find: Dictionary in layout.finds:
		if find.kind not in ["stone", "packet", "pebble", "tin"] or not (picks.is_empty() or find.id in wanted):
			continue
		# The chosen find stays while someone is picking it up, but never without room for it.
		var room: String = TradeRules.room_problem(farm, Forage.good(find.kind), Forage.KINDS[find.kind].count) if find.id == chosen \
			else farm.forage_room_problem(find, who)
		if room == "" and farm.forage_site_problem(find.id, find, layout, taken) == "":
			picks.append(_idea("Little", find.id, "Look for a " + find.kind, "%s. %s" % [Forage.KINDS[find.kind].name, _side(find)]))
	var people: Array[String] = [_person(farm, who)]
	for id: String in wanted:
		if id.begins_with("talk/"):
			people.append(_person(farm, who, id.trim_prefix("talk/")))
	for person: String in people:
		if person != "" and not _has(picks, "talk/" + person):
			picks.append(_idea("Little", "talk/" + person, "Talk to " + NpcFigure.NAMES[person], "You haven't talked today.", person))
	if Fishing.cast_problem(farm, who, Fishing.WEST_RIVER) == "" and not _caught_today(farm, who):
		picks.append(_idea("Little", "fish", "Fish the West River", "Your pole is ready.", "river_bank"))
	if farm.tractor_lock_for(who) == "" and not farm.rover_is_away(farm.rover_for(who)) and _mine(farm, who):
		picks.append(_idea("Little", "mine", "Mine the Stone Seam", "The crawlspace has stone.", "mine_pad"))
	if farm.forage_night() and GameState.Gnats.done(farm, who, day) == 0 \
			and (chosen == "gnats" or (GameState.Gnats.outside(farm, who) and farm.gnat_jars.get(who, {}).get("mask", 0) == 0)):
		picks.append(_idea("Little", "gnats", "Look for glow gnats", "Jars are by the tree.", "gnats"))
	var sand: Dictionary = farm.sand_castles
	if (chosen == "sand" or not sand.get("players", {}).is_empty() or WithinReach.ideas_open(farm, who)) and sand.get("plots", {}).size() < 4 and sand.get("players", {}).get(who, [-1])[0] != day and GameState.Castles.site(farm).is_finite():
		picks.append(_idea("Little", "sand", "Build a sandcastle", "A bucket is waiting.", "sand"))
	var pet: String = farm.active_pet(who)
	if farm.fetch_books.get(who, {}).get("day") != day and (PetFetch.ready(farm, who, pet) or (chosen == "fetch" and pet != "")):
		picks.append(_idea("Little", "fetch", "Play fetch", "Your pet is here."))
	# The digger is no part of any ride, so each has its own say once the Trail board is built.
	if FirstWheels.owns(farm.rides, who, BuiltWheels.TRAIL):
		var digger: Dictionary = _digger(farm, who)
		if not digger.is_empty():
			picks.append(digger)
	var ride: Dictionary = _built_ride(farm, who, shown)
	if not ride.is_empty():
		picks.append(ride)
	for id: String in wanted:
		if _has(picks, id):
			return _first(picks, [id])
	return {} if picks.is_empty() else picks[posmod(day - 1, picks.size())]
