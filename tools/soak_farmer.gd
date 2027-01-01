extends RefCounted
## A farmer that plays by itself. It acts only through FarmCommands, as a screen does; walking and driving
## are done the short way (it is put where it wants to be), and the clock is run on a second at a time.
## The same seed and days play the same farm again.

const CAREFUL: String = "careful"
const FORGETFUL: String = "forgetful"
const RANDOM: String = "random"
const FARMERS: Array[String] = [CAREFUL, FORGETFUL, RANDOM]
## A farmer keeps this much back when it buys something it could do without.
const KEEP_CR: int = 250
const TRAIL: int = 14
## The beds a farmer works, in cells round the middle of the plot.
const BEDS: Vector2i = Vector2i(6, 6)
## Where someone on foot stands to get into the rover, from its middle.
const BESIDE: Array[Vector2] = [Vector2(2.4, 0), Vector2(-2.4, 0), Vector2(0, 2.8), Vector2(0, -2.8)]
const Stories: GDScript = preload("res://tools/soak_stories.gd")
const Late: GDScript = preload("res://tools/soak_late.gd")
## Stories by the first word of their commands, and where on the farm they are played ("dome" for the dome).
var stories: Dictionary = {}

var who: String = ""
## Each day it also asks this many times, on the farm and in the dome, for something it has never got done.
var odd_jobs: int = 0
## A careful farmer who goes by the stickers alone and does nothing extra before an audit.
var due_dates_only: bool = false
## From this day on nothing is calibrated until the farm is offered the way back (the Long Recal). -1: never.
var slides_from: int = -1
var kind: String = CAREFUL
var commands: Node
var words: RefCounted
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Called after each command with (action, arguments, result): the run looks for script errors there.
var after: Callable = Callable()
## Runs the clock on by this many real seconds of play. A guest's does nothing: the host has the clock.
var run_clock: Callable = Callable()
## Puts the player somewhere on the farm on foot. A guest asks the host's side to.
var stand_at: Callable = Callable()
## Says which scene is open, for the beds that ask.
var set_scene: Callable = Callable()
## Called down in a zone, now and then: the run closes the farm there and opens it again.
var down_there: Callable = Callable()
## Command -> [credits it brought, credits it cost].
var books: Dictionary = {}
## Each time the farmer stood on the farm and couldn't get into the rover.
var stuck: Array[String] = []
## What the farmer wrote down for the report, a line each.
var notes: Array[String] = []

## Action -> [times asked, times done, the last refusal].
var tally: Dictionary = {}
## The last commands that did something, newest last.
var trail: Array[String] = []
## Places the farmer was really in: zone and depth, dome, walk areas.
var been: Dictionary = {}


func start(for_player: String, of_kind: String, with_commands: Node, with_words: RefCounted, from_seed: int) -> void:
	who = for_player
	kind = of_kind
	commands = with_commands
	words = with_words
	rng.seed = hash([from_seed, of_kind, for_player])
	stories = {
		"claim_": [ClaimCase.ROZ_AT, ClaimCase.PUDDLE_AT, ClaimCase.BOARD_AT, ClaimCase.POST_AT, ClaimCase.POST_AT + Vector2(9, 30), ClaimCase.CENTER],
		"well_": [], "barrel_": [], "marmalade_": [],
		"river_": [RiverPump.PUMP_AT, RiverPump.METER_AT, DownstreamCase.RILL_AT],
		"downstream_": [DownstreamCase.RILL_AT],
		"plant_": [WaterPlant.FILTER_AT, WaterPlant.PANEL_AT, WaterPlant.TANK_AT],
		"survey_": [],
		"short_": [ShortCase.SPOT],
		"groundfall_": [GroundfallCase.HATCH_AT],
		"ring_": [RingCase.RADIO_AT],
		"vote_": [VoteCase.TABLE_AT],
		"beds_": [], "sticks_": [SticksCase.HATCH_AT, BShift.ID],
		"bridge_": [BridgeCase.TABLE_AT, BridgeCase.MIDDLE_AT],
		"quiet_": [QuietCase.HATCH_AT, QuietHouse.ID],
		"burrow_": [BurrowCase.HATCH_AT, BurrowEnd.ID],
		"cupboard_": [CupboardCrack.FRONT],
		"white_walk_": [SnowBank.FRONT],
		"circus_": [CircusFront.FRONT],
		"umbra_": [UmbraCamp.CENTER + Vector2(0, 1.5)],  # the desk's south side (slice 561)
		"maybe_": [MaybeCase.AREA],
		"door_": [DoorGrease.spot()],
		"walk_in_": [], "on_behalf_": [], "second_": [], "star_": [], "ping_": [PingCase.CASE_AT], "liar_": [LiarCase.BOARD_AT], "nana_": [NanaCase.RADIO_AT], "echo_": [EchoCase.NANA_AT], "hut_": [], "credential_": [],
		"hygro_": ["dome"], "transfer_": ["dome"], "old_std_": ["dome"], "chet_": ["dome"], "certainty_": ["dome"], "recal_": ["dome"],
	}


# --- Asking -----------------------------------------------------------------------

## Asks for `action`. True when the farm did it.
func act(action: StringName, arguments: Array = []) -> bool:
	return did(await ask(action, arguments))


## The farm's own answer.
func ask(action: StringName, arguments: Array = []) -> Variant:
	var had: int = GameState.credits
	var answer: Variant = await commands.request(action, arguments)
	if GameState.credits != had:  # with a friend in the farm, theirs can fall in between
		var book: Array = books.get_or_add(action, [0, 0])
		book[int(GameState.credits < had)] += absi(GameState.credits - had)
	var row: Array = tally.get_or_add(action, [0, 0, ""])
	row[0] += 1
	if did(answer) or action == &"read_farm_board" and str(answer).begins_with("BOARD:"):
		row[1] += 1
		trail.append("%s %s%s" % [GameClock.format_now(), action, var_to_str(arguments).replace("\n", " ")])
		if trail.size() > TRAIL:
			trail.pop_front()
	else:
		row[2] = str(answer).left(160)
	if after.is_valid():
		after.call(action, arguments, answer)
	return answer


## True when an answer means that something was done.
static func did(answer: Variant) -> bool:
	match typeof(answer):
		TYPE_STRING:
			return answer == ""
		TYPE_BOOL:
			return answer
		TYPE_INT:
			return answer > 0
		TYPE_FLOAT:
			return answer >= 0.0
		TYPE_DICTIONARY:
			return not answer.is_empty() and bool(answer.get("ok", true)) and not answer.get("refused", false)
	return false


func farm() -> Node:
	return GameState


func money() -> int:
	return GameState.credits


func wait(seconds: float) -> void:
	if run_clock.is_valid():
		run_clock.call(seconds)


# --- Getting about ----------------------------------------------------------------

func place() -> String:
	return GameState.place_of(who)


## Up on the farm, from wherever.
func to_farm() -> bool:
	if CoopWalkers.is_in_area(who):
		CoopWalkers.leave_area(who)
	var here: String = place()
	if Shuttle.is_away_place(here):
		if not await act(&"shuttle_home"):
			while GameState.depth_of(who) > 0 and await act(&"change_belt_depth" if here == Shuttle.BELT else &"report_place", [GameState.depth_of(who) - 1] if here == Shuttle.BELT else [here, GameState.depth_of(who) - 1]):
				pass
			if not await act(&"shuttle_home"):
				set_scene.call(SceneSwitcher.scene_for_zone(here))
				await act(&"call_recovery_flight")
				set_scene.call(SceneSwitcher.scene_for_zone(here))  # the game may have swapped it meanwhile
				await act(&"go_to_bed")  # alone, this is the morning the flight lands
				for i: int in 48 if CoopBeds.in_bed.is_empty() else 0:
					if not Shuttle.is_away_place(place()):
						break
					wait(60.0)
				set_scene.call(SceneSwitcher.FARM_SCENE)
			if Shuttle.is_away_place(place()):
				return false
	elif not here in [ZonePresence.FARM, ZonePresence.DOME]:
		await _up_and_out()
	if place() == ZonePresence.DOME:
		await act(&"use_airlock", [ZonePresence.FARM])
		await act(&"report_place", [ZonePresence.FARM, 0])
	been["farm"] = true
	return place() == ZonePresence.FARM


func to_dome() -> bool:
	if place() == ZonePresence.DOME and not CoopWalkers.is_in_area(who):
		return true
	if not await to_farm():
		return false
	if CoopWalkers.is_out(who):
		await in_rover()
	if not await drive(GameState.dome_door_spot()):
		return false
	await act(&"use_airlock", [ZonePresence.DOME])
	await act(&"report_place", [ZonePresence.DOME, 0])
	been["dome"] = true
	return place() == ZonePresence.DOME


## On foot at `at` on the farm.
func on_foot(at: Vector2) -> bool:
	if not await to_farm():
		return false
	if not CoopWalkers.is_out(who):
		var beside: Vector3 = GameState.parked_rover_transform(GameState.rover_for(who)).origin
		for side: Vector2 in BESIDE:
			if await act(&"get_out_of_rover", [beside.x + side.x, beside.z + side.y]):
				break
	stand_at.call(who, at)
	return true


## In the farmer's own rover, wherever it stands.
func in_rover() -> bool:
	if not CoopWalkers.is_out(who):
		return true
	var parked: Vector3 = GameState.parked_rover_transform(GameState.rover_for(who)).origin
	for side: Vector2 in BESIDE:  # on one side there may be a pit or a wall
		stand_at.call(who, Vector2(parked.x, parked.z) + side)
		if await act(&"get_into_rover"):
			return true
	stuck.append("day %d %s: %s, the rover is in %s; before that: %s" % [GameClock.get_day_index(), GameClock.format_now(), tally[&"get_into_rover"][2],
		GameState.rover_zone if GameState.rover_is_away(GameState.rover_for(who)) else "reach", " > ".join(trail.slice(-8))])
	return false


## Drives the farmer's rover to `at`, wearing it and burning its fuel as the metres do.
func drive(at: Vector2) -> bool:
	if not await to_farm() or not await in_rover():
		return false
	var rover: String = GameState.rover_for(who)
	var from: Vector3 = GameState.parked_rover_transform(rover).origin
	_move_rover_to(rover, Vector3(at.x, 0.05, at.y), Vector2(from.x, from.z).distance_to(at))
	return true


func _move_rover_to(rover: String, at: Vector3, meters: float) -> void:
	if rover == GameState.TUNNEL_ROVER and GameState.trip_on_foot:
		CoopWalkers._put_in_zone(who, ZoneDepth.ZONE, GameState.rover_depth, [at.x, 0.0, at.z, 0.0, 0.0])
		wait(clampf(meters / Walker.SPEED_MPS, 0.0, 30.0))
		return
	CoopRovers._poses.erase(rover)  # where a guest last drove it
	GameState.add_rover_usage(meters, who, rover)
	GameState.park_rover(rover, Transform3D(Basis.IDENTITY, at))
	for speed: float in [3.0, 0.0]:
		GameState.watch_sentinel(rover, at, speed)
		GameState.watch_vents(rover, at, who)
	wait(clampf(meters / 6.0, 0.0, 30.0))


func _up_and_out() -> void:
	var zone: String = place()
	# A real screen follows the rover by itself: to its depth, or home when it has gone.
	if GameState.rover_zone != zone:
		await act(&"use_airlock", [ZonePresence.FARM])
		await act(&"report_place", [ZonePresence.FARM, 0])
		return
	if GameState.rover_depth != GameState.depth_of(who):
		await act(&"report_place", [zone, GameState.rover_depth])
	while GameState.rover_zone == zone and GameState.rover_depth > 0:
		_move_rover_to(GameState.TUNNEL_ROVER, ZoneDepth.ascent_position(), 40.0)
		if not await act(&"change_depth", [GameState.rover_depth - 1]):
			break
		await act(&"report_place", [zone, GameState.rover_depth])
	_move_rover_to(GameState.TUNNEL_ROVER, GameState.TUNNEL_EXIT, 30.0)
	if not await act(&"leave_zone"):
		await act(&"move_rover", [false])


## In a walk area, at its way in.
func in_area(area_id: String) -> bool:
	var area: WalkArea = WalkArea.get_area(area_id)
	if area == null:
		return false
	if not await to_farm():
		return false
	if area_id == BShift.ID and not SticksCase.is_open(GameState) or area_id == QuietHouse.ID and QuietCase.stage_of(GameState) == "" \
			or area_id == BurrowEnd.ID and not BurrowCase.is_open(GameState):
		return false
	await in_rover()
	_stand_in(area, area.spawn_cell)
	been["area " + area_id] = true
	return true


func _stand_in(area: WalkArea, cell: Vector2i) -> void:
	var at: Vector3 = area.cell_to_world(cell)
	CoopWalkers.enter_area(who, area.id, [at.x, at.y, at.z, 0.0, 0.0])


# --- A day ------------------------------------------------------------------------

func play_day(day: int) -> void:
	if GameState.tractor_job < GameState.TRACTOR_JOB_DONE and who == GameState.HOST_PLAYER_ID:
		await earn_tractor()
	if kind == RANDOM:
		await random_day()
		return
	await fields()
	wait(30.0)
	if odd_jobs > 0:
		await try_the_rest()
	if kind == CAREFUL:
		await calibrate_what_is_due()
	await jobs()
	await dome_round()
	wait(60.0)
	await people(day)
	await shopping()
	wait(60.0)
	# The day before an audit a careful farmer stays home and calibrates everything, due or not.
	if kind == CAREFUL and not due_dates_only and (day + 1) % int(GameState._schedule("cadence_days", 5.0)) == 0:
		await fields()
		await calibrate_what_is_due(true)
		return
	if GameState.sentinel_out:
		await below(0)
	elif day % 5 == 3 or Late.errand_moon() != "" and day % 2 == 0:
		await fly()
	elif day % 2 == 0 or Late.errand_zone() != "":
		await below(day)
	elif day % 7 == 3:
		await walk_areas_round()
	await flare_night()
	await stories_round()
	wait(60.0)
	await fields()
	wait(60.0)
	if kind == CAREFUL:
		await calibrate_what_is_due()


## Kestrel sells by the light of a solar flare, so on some nights the farmer stays up for her.
func flare_night() -> void:
	if not GameState.is_flare_day(GameClock.get_day_index()):
		return
	for i: int in 40:
		if GameState.kestrel_present() or GameClock.get_hour() < GameClock.DAY_START_HOUR:
			break
		wait(30.0)
	if not GameState.kestrel_present() or not await to_farm():
		return
	await _chat("kestrel")
	for id: String in GameState.kestrel_catalog():
		if money() > KEEP_CR:
			await act(&"buy_from_kestrel", [id])
	for species: String in GameState.kestrel_spiders():
		if money() > KEEP_CR * 4:
			await act(&"buy_kestrel_spider", [species])
	if await to_dome():
		await act(&"sell_slings")


func to_bed() -> bool:
	if not await to_farm():
		return CoopBeds.in_bed.has(who)
	set_scene.call(SceneSwitcher.FARM_SCENE)
	return await act(&"go_to_bed")


func earn_tractor() -> void:
	var at: Vector3 = CoopWalkers.spot(CoopWalkers.pose_of(who)) if CoopWalkers.is_out(who) else Vector3.ZERO
	for i: int in 12:
		at += Vector3(1.5, 0, 0)
		CoopWalkers.moved(at, 0.0, 5.0, Time.get_ticks_msec())
	var errand: Vector2 = GameState.tractor_errand_at()
	stand_at.call(who, errand - Vector2(2, 0))
	CoopWalkers.moved(Vector3(errand.x, 0, errand.y), 0.0, 5.0, Time.get_ticks_msec())
	await act(&"tractor_pick_up", [errand.x, errand.y])
	await act(&"tractor_inventory_opened")
	var parked: Vector3 = GameState.parked_rover_transform(GameState.ROVER).origin
	stand_at.call(who, Vector2(parked.x + 2.4, parked.z))
	await act(&"tractor_fit", [parked.x + 2.4, parked.z])
	await act(&"get_into_rover")


func fields() -> void:
	if not await in_or_drive(Vector2(0, 0)):
		return
	var room: int = 4 + GameClock.get_day_index()
	for x: int in range(-BEDS.x / 2, BEDS.x / 2):
		for z: int in range(-BEDS.y / 2, BEDS.y / 2):
			var cell := Vector3i(x, 0, z)
			if GameState.is_crop_ready(cell):
				await act(&"harvest_crop", [cell])
			if GameState.plantings.has(cell) or room <= 0:
				continue
			room -= 1
			if not GameState.tilled_cells.has(cell):
				await act(&"till", [cell])
			var crop: String = words.ids["crops"][(x * 7 + z * 3 + GameClock.get_day_index()) % (words.ids["crops"] as Array).size()] if money() > KEEP_CR else "dust_turnip"
			await act(&"plant_crop", [cell, crop, 0, GameState.seed_cost(crop)])
	await act(&"read_probe")
	if not GameState.harvest_bin.is_empty():
		await Late.gift(self, "lin")
		await Late.kitchen(self)
	for group: String in words.ids["animals"]:
		await act(&"feed_animals", [group])
		await act(&"collect_animal_gifts", [group])
		await act(&"collect_animal_find", [group])
		await act(&"weigh_animal", [group])
	if not GameState.harvest_bin.is_empty():
		var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
		await drive(Vector2(bay.x, bay.z))
		await act(&"sell_harvest_to_lin")


func in_or_drive(at: Vector2) -> bool:
	return await drive(at)


func calibrate_what_is_due(all: bool = false) -> void:
	if _sliding() or not await to_dome():
		return
	var today: int = GameClock.get_day_index()
	# Standards first: a unit is only traceable to one in date.
	if GameClock.get_day_index() % 5 == 3:
		await act(&"zero_steering")
	for id: String in GameState.standard_ids() + GameState.sensors.keys().filter(func(id: Variant) -> bool: return GameState.sensors[id].role != "standard"):
		var sensor: DriftingSensor = GameState.get_sensor(id)
		if sensor == null or GameState.at_oirm.has(id) or not (sensor.cal_due_day <= today + 1 or sensor.runs_out_today(today)) and (not all or sensor.role == "standard"):
			continue
		if id in [GameState.PUMP_METER_ID, GameState.FUEL_GAUGE_ID]:
			continue
		if sensor.role == "standard" and (ChetErrands.stage_of(GameState) != "" and await act(&"send_with_chet", [id]) or await act(&"send_to_oirm", [id])):
			continue
		await calibrate_one(id)
	if not GameState.block_in_hand().is_empty() and today % 5 == 1:
		await act(&"check_with_block", [GameState.STEERING_ID])
	for id: Variant in GameState.tagged_instruments.duplicate() if not RecoveryChain.is_running(GameState) else []:
		await act(&"set_tag_out", [str(id), false])
	for id: String in [GameState.PUMP_METER_ID, GameState.FUEL_GAUGE_ID]:
		if all or _is_due(id, today):
			await calibrate_one(id)


## One instrument, where it is calibrated: at the bench, at the pump, or beside the rover.
func calibrate_one(id: String) -> void:
	if id == GameState.PUMP_METER_ID:
		await drive(Vector2(GameState.PUMP_SPOT.x + 4.0, GameState.PUMP_SPOT.z))
		await on_foot(Vector2(GameState.PUMP_SPOT.x + 1.0, GameState.PUMP_SPOT.z))
		if GameState.farm_fuel_tank < 20.0:
			await act(&"order_bulk_fuel")
		await act(&"prove_pump_meter")
		await act(&"adjust_pump_meter")
	elif id == GameState.FUEL_GAUGE_ID:
		var rover: String = GameState.rover_for(who)
		var parked: Vector3 = GameState.parked_rover_transform(rover).origin
		await on_foot(Vector2(parked.x + 2.0, parked.z))
		await act(&"dip_fuel_tank", [rover])
		await act(&"calibrate_fuel_gauge", [rover])
	elif await to_dome():
		await act(&"calibrate_at_bench", [id])


## A farmer who lets it slide does so until the way back is open, and only once.
func _sliding() -> bool:
	if slides_from < 0 or GameClock.get_day_index() < slides_from:
		return false
	if RecoveryChain.stage_of(GameState) != "":
		slides_from = -1
		return false
	return true


func _is_due(id: String, today: int) -> bool:
	var sensor: DriftingSensor = GameState.get_sensor(id)
	return sensor != null and GameState.is_in_service(id) and (sensor.cal_due_day <= today + 1 or sensor.runs_out_today(today))


func jobs() -> void:
	if not GameState.has_oirm_account() and money() > KEEP_CR * 4:
		# The first bought standard sent up opens the account that later gear needs.
		for id: String in GameState.standard_ids():
			if GameState.get_sensor(id).tier > 0 and await act(&"send_to_oirm", [id]):
				break
	if GameState.ice_cores_held + GameState.deep_ice_cores_held > 0 and money() > KEEP_CR * 2:
		await act(&"send_ice_core", GameState.ice_core_quote())
	for i: int in range(GameState.job_board.size() - 1, -1, -1):
		if i < GameState.job_board.size():
			await act(&"accept_job", [i, str(GameState.job_board[i].id)])
	if not GameState.active_jobs.is_empty() and await to_dome():
		for id: Variant in GameState.active_jobs.map(func(job: Dictionary) -> Variant: return job["job_id"]):
			await act(&"complete_job", [id])


## The daily spider round: a roach for each that is hungry and will take one, and the tap when the dishes are low.
func spider_round() -> void:
	for tank: String in SpiderCare.hungry(GameState):
		await act(&"feed_spider", [tank])
	if SpiderCare.water_is_due(GameState):
		await act(&"fill_dishes")


func dome_round() -> void:
	if not await to_dome():
		return
	await spider_round()
	await act(&"collect_spool")
	for species: String in GameState.enclosures.keys():
		await act(&"collect_enclosure_spool", [species])
	if GameState.optical_silk_spools > 0 and (not GameState.relay_slotted or GameState.slotted_spool_damaged or GameClock.get_day_index() % 5 == 0):
		await act(&"slot_spool_into_relay")
	await act(&"wrap_steering_filaments")
	await Late.trays(self)
	var larder: Array = GameState.walk_collectibles.keys()
	if not larder.is_empty():
		await act(&"experiment_dish", [[str(_one(larder)), str(_one(larder))]])
	await Late.plates(self)
	for recipe: String in words.ids["fab_recipes"]:
		await act(&"fab_craft", [recipe])
	await Late.workshop(self)
	await Late.trader(self)
	await Late.house(self)
	await Late.robots(self)
	for robot: String in GameState.robots.keys() if GameState.robots.size() > 0 else []:
		if GameState.robot_cards(robot).size() < 3:
			await act(&"add_robot_collect_card", [robot])
	await Stories.home(self, words)
	for proposal: Array in _proposals():
		await act(&"answer_jig_proposal", proposal)
	await act(&"sell_slings")
	await Late.pair_up(self)
	await Late.odds_and_ends(self)


func _proposals() -> Array:
	var out: Array = []
	for robot: Variant in GameState.robot_proposals:
		var offered: Variant = GameState.robot_proposals[robot] if GameState.robot_proposals is Dictionary else null
		if offered is Dictionary:
			out.append([str(robot), int(offered.get("number", 0)), true])
		elif offered is Array:
			for one: Variant in offered:
				if one is Dictionary:
					out.append([str(robot), int(one.get("number", 0)), true])
	return out


func people(day: int) -> void:
	if not await to_farm():
		return
	for npc: String in ["lin", "bram", "odalys", "orin", "vance", "kestrel"]:
		await _chat(npc)
	if day % 3 == 0:
		for spot: Array in [["roz", ClaimCase.ROZ_AT], ["rill", DownstreamCase.RILL_AT]]:
			await on_foot(spot[1])
			await _chat(spot[0])
	await Stories.coffee(self)
	await Late.larder(self)
	if day % 3 == 1:
		await Late.building(self)
	elif day % 3 == 2:
		await Late.cans(self)
	await Late.pets(self)
	await Late.ride(self)
	if not await to_farm():
		return
	await on_foot(_lake_shore() if DownstreamCase.old_one_bites(GameState) else _river_bank())
	for i: int in 3:
		await fish(Fishing.WEST_RIVER)
	await drive(Vector2(NoticeBoard.FARM_POSITION.x + 2.0, NoticeBoard.FARM_POSITION.z + 3.0))
	await act(&"read_farm_board")


## Somewhere at the water's edge.
func _river_bank() -> Vector2:
	for x: int in range(-34, -60, -1):
		for z: float in [20.0, 28.0, 36.0]:
			if Fishing.by_river(Vector2(x, z)):
				return Vector2(x, z)
	return StationLayout.RIVER_BANK_AT


## Somewhere at the lake's edge, where the Old One is.
func _lake_shore() -> Vector2:
	for x: int in range(-140, 141, 4):
		for z: int in range(-140, 141, 4):
			if WestRiver.is_lake(Vector2(x, z)) and Fishing.by_river(Vector2(x, z)):
				return Vector2(x, z)
	return StationLayout.RIVER_BANK_AT


func _chat(npc: String) -> void:
	if not await act(&"talk_to_npc", [npc]):
		return
	await act(&"npc_offer_seen", [npc])
	for choice: Dictionary in NpcMoods.available_choices(GameState, npc, who):
		if await act(&"npc_choose", [npc, str(choice["id"])]):
			break
	var asked: String = str(NpcMoods.offer(GameState, npc, who).get("id", ""))
	if asked != "":
		await act(&"decline_mood_quest" if GameClock.get_day_index() % 4 == 0 else &"accept_mood_quest", [asked])
	if kind != RANDOM:
		await Late.gift(self, npc)


func shopping() -> void:
	if not await to_farm():
		return
	var bay: Vector3 = RoverAutopilot.stop_position("bram_bay")
	await drive(Vector2(bay.x, bay.z))
	await act(&"service_wheels")
	if GameState.rover_fuel_liters(GameState.rover_for(who)) < 12.0:
		if GameState.farm_fuel_tank < 20.0:
			await act(&"order_bulk_fuel")
		await drive(Vector2(GameState.PUMP_SPOT.x + 1.5, GameState.PUMP_SPOT.z))
		if not await act(&"pump_into_tractor", [GameState.rover_for(who), true]):
			await on_foot(Vector2(bay.x, bay.z))
			await act(&"buy_fuel_can", [GameState.fuel_can_price()])
			var parked: Vector3 = GameState.parked_rover_transform(GameState.rover_for(who)).origin
			stand_at.call(who, Vector2(parked.x + 2.0, parked.z))
			await act(&"dip_fuel_tank", [GameState.rover_for(who)])
			await act(&"calibrate_fuel_gauge", [GameState.rover_for(who)])
			await act(&"pour_fuel", [GameState.rover_for(who)])
			await in_rover()
		await drive(Vector2(bay.x, bay.z))
	if money() > KEEP_CR:
		for id: Variant in words.pool(&"buy_standard", "standard_id", GameState):
			if money() > KEEP_CR and not GameState.owned_standards.has(id):
				await act(&"buy_standard", [str(id)])
	if money() > KEEP_CR * 2:
		for thing: StringName in [&"buy_wide_treads", &"buy_ice_studs", &"start_lab_grow", &"ask_master_audit"]:
			await act(thing)
		for discipline: Variant in words.pool(&"fit_lab_area", "discipline", GameState):
			await act(&"fit_lab_area", [str(discipline)])
	for fissure: StringName in GameState.FISSURES:
		await act(&"mine_fissure", [fissure])
	for boulder: StringName in GameState.BOULDERS:
		if not GameState.is_boulder_broken(boulder) and rng.randf() < 0.3:
			await act(&"hit_boulder", [boulder])
			await act(&"hit_boulder", [boulder])
	for i: int in 4:
		var cell := Vector3i(rng.randi_range(-40, 40), 0, rng.randi_range(-40, 40))
		await act(&"dig", [cell])
		await act(&"place_structure", [Vector3i(rng.randi_range(-30, 30), 0, rng.randi_range(8, 30)), _one(Structures.kinds()), 0])
	for origin: Vector2i in GameState.structures.keys():
		await act(&"repair_structure", [Vector3i(origin.x, 0, origin.y)])


# --- Stories ----------------------------------------------------------------------

func stories_round() -> void:
	# The Long Recal is a race with the due dates, so it comes before everything. A long story eats the
	# evening, so each day starts with another one.
	if RecoveryChain.is_running(GameState) or RecoveryChain.stage_of(GameState) == "offered":
		await story("recal_")
	var order: Array = stories.keys()
	for i: int in order.size():
		var prefix: String = order[(i + GameClock.get_day_index() * 5) % order.size()]
		if GameClock.get_hour() >= 23.0 or GameClock.get_hour() < GameClock.DAY_START_HOUR:
			return
		await story(prefix)


## Tries what the story knows to say, in the order its own tests say it, until nothing more is taken.
func story(prefix: String) -> int:
	var known: Array[StringName] = []
	for action: StringName in commands.ACTIONS:
		if str(action).begins_with(prefix):
			known.append(action)
	var spots: Array = stories[prefix].duplicate()
	if prefix in ["well_", "barrel_", "marmalade_"]:
		var site: Variant = GameState.well_state.get("site", [])
		if site is Array and (site as Array).size() == 2:
			spots.append(Vector2(site[0], site[1]))
		if ClaimCase._is_pair(GameState.claim_state.get("stake", {}).get("at") if GameState.claim_state.get("stake") is Dictionary else null):
			spots.append(ClaimCase._v(GameState.claim_state.stake.at))
	elif prefix == "survey_":
		for use: Dictionary in SurveyCase._uses(GameState.survey_state):
			spots.append(use.at)
	elif prefix == "bridge_":
		spots.append(BridgeCase.spot(GameState))
	elif prefix == "claim_" and bool(GameState.claim_state.weighed) and not ClaimCase.is_good(GameState.claim_state):
		await _claim_lines()
	if prefix == "survey_" and kind != RANDOM:
		return await Stories.survey(self)
	if prefix in Late.STORIES and kind != RANDOM:
		await Late.story(prefix, self)
		return 0
	if prefix == "well_" and kind != RANDOM:
		await Stories.well(self)
	elif prefix == "barrel_" and kind != RANDOM:
		await Stories.barrel(self)
	var known_lines: Array = Stories.lines(prefix, commands, words) if kind != RANDOM else []
	var taken: int = 0
	for spot: Variant in spots:
		if spot is String and spot == "dome":
			if not await to_dome():
				continue
		elif spot is String:
			if not await in_area(spot):
				continue
		elif not await on_foot(spot):
			continue
		if kind != RANDOM and not known_lines.is_empty():
			for row: Array in known_lines:
				taken += int(await act(row[0], row[1]))
			continue
		if kind != RANDOM and prefix in ["well_", "barrel_", "marmalade_"]:
			continue
		for pass_number: int in 2:
			var moved: int = 0
			for action: StringName in known:
				var said: String = ""
				var same: int = 0
				for arguments: Array in _tries(action):
					if await act(action, arguments):
						moved += 1
						continue
					# Told the same thing three times: nothing said here will do.
					same = same + 1 if tally[action][2] == said else 0
					said = tally[action][2]
					if same >= 2:
						break
			taken += moved
			if moved == 0:
				break
	return taken


## Two sight lines from the rover, and the stake where they cross.
func _claim_lines() -> void:
	if int(tally.get(&"claim_plant", [0, 0])[1]) > 0:
		await act(&"zero_steering")  # the lines are only as straight as it is: learnt from the first stake
	var old: Variant = GameState.claim_state.get("stake")
	if old is Dictionary and not old.is_empty():
		await on_foot(ClaimCase._v(old["at"]))
		await act(&"claim_pull")
	for from: Vector2 in [ClaimCase.CENTER + Vector2(14, 0), ClaimCase.CENTER + Vector2(0, 14)]:
		await drive(from)
		await act(&"claim_survey")
	var lines: Array = GameState.claim_state.lines
	if lines.size() == 2 and ClaimCase.crosses(ClaimCase.crossing(lines)):
		await on_foot(ClaimCase.crossing(lines))
		if not await act(&"claim_plant"):
			await act(&"claim_pull")


## The arguments worth trying for a story's command today: at most ten.
func _tries(action: StringName) -> Array:
	var plain: Variant = words.fit(commands, action, [])
	var out: Array = [plain] if plain is Array else []
	var said: Array = words.lines[action].duplicate()
	while out.size() < 10 and not said.is_empty():
		out.append(said.pop_front() if kind == CAREFUL else said.pop_at(rng.randi_range(0, said.size() - 1)))
	return out


# --- Away from the farm -----------------------------------------------------------

const ZONES: Array[String] = ["lava_tubes", "flooded_aquifer", "colony_mine", "ice_caves", "valles_marineris", "olympus_caves", "polar_caps"]


## Down into one zone and as deep as it lets the farmer, then home.
func below(day: int) -> void:
	var zone: String = Late.errand_zone() if day > 0 and Late.errand_zone() != "" else ZONES[(day / 2) % ZONES.size()]
	if GameState.zones_unlocked.has(zone) and await to_dome() and await act(&"fast_travel", [zone]):
		pass
	else:
		var mouth: Vector3 = GameState._mouth_of(zone)
		await drive(Vector2(mouth.x, mouth.z))
		var into: Dictionary = { "lava_tubes": &"walk_tubes", "flooded_aquifer": &"move_rover_aquifer", "colony_mine": &"move_rover_mine", "ice_caves": &"move_rover_ice",
			"valles_marineris": &"move_rover_valles", "olympus_caves": &"move_rover_olympus", "polar_caps": &"move_rover_polar" }
		if not await act(into[zone], [] if zone == ZoneDepth.ZONE else [true]):
			return
	await act(&"report_place", [zone, 0])
	been["%s 0" % zone] = true
	await zone_floor(zone, 0)
	var lift: int = GameState.repaired_lift_depth(zone)
	if lift > 0 and day % 4 == 0:
		_move_rover_to(GameState.TUNNEL_ROVER, ZoneDepth.lift_position(0), 20.0)
		if await act(&"use_lift", [lift]):
			await act(&"use_lift", [0])
	for depth: int in range(1, ZoneDepth.max_depth_of(zone) + 1):
		if TunnelRecall.closed(GameClock.elapsed_days) or GameClock.get_hour() > 23.0:
			break
		_move_rover_to(GameState.TUNNEL_ROVER, _way_down(zone, depth - 1), 40.0)
		if not await act(&"change_depth", [depth]):
			break
		await act(&"report_place", [zone, depth])
		been["%s %d" % [zone, depth]] = true
		await zone_floor(zone, depth)
		if zone == ZoneDepth.ZONE and depth == VentSpider.DEPTH:
			await Late.vent_spider(self)
		if depth == 1 and day % 4 == 0 and down_there.is_valid():
			down_there.call(zone)
	if day % 6 == 0 and GameState.camp_supplies > 0:
		await camp_night(zone)
	await to_farm()


## A night at the zone's camp instead of the way home, where the camp is open.
func camp_night(zone: String) -> void:
	while GameState.rover_depth > 0:
		_move_rover_to(GameState.TUNNEL_ROVER, ZoneDepth.ascent_position(), 40.0)
		if not await act(&"change_depth", [GameState.rover_depth - 1]):
			return
		await act(&"report_place", [zone, GameState.rover_depth])
	_move_rover_to(GameState.TUNNEL_ROVER, Camp.position(zone), 10.0)
	set_scene.call(SceneSwitcher.scene_for_zone(zone))
	if await act(&"go_to_bed"):
		been["camp " + zone] = true
	set_scene.call(SceneSwitcher.FARM_SCENE)


func _way_down(zone: String, from_depth: int) -> Vector3:
	if from_depth > 0:
		return ZoneDepth.descent_position(from_depth, zone)
	match zone:
		"flooded_aquifer": return AquiferDepth.hatch_position()
		"colony_mine": return MineDepth.hatch_position()
		"ice_caves": return IceDepth.hatch_position()
		"valles_marineris": return VallesDepth.hatch_position()
		"olympus_caves": return OlympusDepth.hatch_position()
		"polar_caps": return PolarDepth.hatch_position()
	return ZoneDepth.descent_position(0, zone)


func _layout(zone: String, depth: int) -> Dictionary:
	var day: int = GameClock.get_day_index()
	var world: int = GameState.world_seed
	match zone:
		"flooded_aquifer": return AquiferDepth.layout_today(world, depth, day)
		"colony_mine": return MineDepth.layout_today(world, depth, day)
		"ice_caves": return IceDepth.layout(world, depth, day)
		"valles_marineris": return VallesDepth.layout(world, depth, day)
		"olympus_caves": return OlympusDepth.layout(world, depth, day)
		"polar_caps": return PolarDepth.layout(world, depth, day)
		"lava_tubes":
			var out: Dictionary = ZoneDepth.layout(world, zone, depth, day, ZoneDepth.basalt_cleared_today(GameState.basalt_cleared, day, depth))
			if not out.is_empty():
				out["finds"] = out["finds"] + ZoneHazards.samples_for(world, zone, depth, day)
				out["vents"] = ZoneHazards.vents_for(world, zone, depth, day)
			return out
	return {}


## Every thing with an id on today's floor: the rover goes to it and tries what the zone's commands do.
func zone_floor(zone: String, depth: int) -> void:
	var day: int = GameClock.get_day_index()
	await act(&"set_rover_lights", [depth > 0 or zone != ZoneDepth.ZONE])  # the Sentinel bolts from lights
	await act(&"read_cave_probe")
	await act(&"survey_ore")
	if zone == ZoneDepth.ZONE and depth == 0:
		_move_rover_to(GameState.TUNNEL_ROVER, GameState.SENTINEL_AT + Vector3(3, 0, 0), 20.0)
		await act(&"catch_sentinel", [clampf(GameState.hygrometer.error + GameState._species_number(GameState.SENTINEL, "ideal_humidity_pct"), 0.0, 100.0)])
		for spot: String in LavaHub.SPOTS:
			_move_rover_to(GameState.TUNNEL_ROVER, LavaHub.spot_position(spot), 15.0)
			await act(&"place_beacon", [spot])
	for thing: StringName in [&"place_marker", &"open_test_pod", &"wrap_rover_pack"]:
		await act(thing)
	if depth == 0 and money() > KEEP_CR * 2:
		var crates: Dictionary = { "flooded_aquifer": [[&"buy_pump", AquiferDepth.crate_position()]], "ice_caves": [[&"buy_heater", IceDepth.crate_position()]],
			"colony_mine": [[&"buy_mine_props", MineDepth.crate_position()], [&"buy_mine_fan", MineDepth.fan_crate_position()]] }
		for crate: Array in crates.get(zone, []):
			_move_rover_to(GameState.TUNNEL_ROVER, crate[1], 10.0)
			await act(crate[0])
		_move_rover_to(GameState.TUNNEL_ROVER, Camp.position(zone), 10.0)
		if GameState.camp_supplies < 3:
			await act(&"buy_camp_supplies")
	if ZoneDepth.is_lift_depth(depth, zone):
		_move_rover_to(GameState.TUNNEL_ROVER, ZoneDepth.lift_position(depth), 20.0)
		await act(&"repair_lift")
	var today: Dictionary = _layout(zone, depth) if depth > 0 else {}
	# What a floor of each zone asks for, before its finds.
	for pool: Dictionary in today.get("pools", []):
		_move_rover_to(GameState.TUNNEL_ROVER, _beside_pool(pool), 12.0)
		await act(&"use_pump", [pool["id"], day])
	for fall: Dictionary in today.get("rockfalls", []):
		_move_rover_to(GameState.TUNNEL_ROVER, MineDepth.rockfall_position(fall), 12.0)
		await act(&"shore_room", [fall["id"], day])
	var also: Array = { "lava_tubes": [&"clear_loose_basalt", &"enter_vent"], "colony_mine": [&"clear_bad_air", &"make_charge_safe"], "flooded_aquifer": [&"shut_valve"] }.get(zone, [])
	for thing: Array in things_in(today):
		if today.has("grid") and thing[1] is Vector2i:
			_move_rover_to(GameState.TUNNEL_ROVER, TunnelRock.at_in(today["grid"], thing[1]), 12.0)
		for action: StringName in also + [&"take_find" if day % 4 != 2 else &"take_find_result"]:
			if await act(action, [day] if action == &"clear_loose_basalt" else [thing[0], day]):
				break


## The shallow end of a pool, where the pump reaches.
static func _beside_pool(pool: Dictionary) -> Vector3:
	var box: Rect2 = AquiferDepth.pool_metres(pool)
	return Vector3(box.position.x - 1.0, 0, box.get_center().y)


## [id, cell] of every row with both, anywhere in a floor's layout.
static func things_in(value: Variant, depth: int = 0) -> Array:
	var out: Array = []
	if value is Dictionary:
		if value.has("id"):
			out.append([str(value["id"]), value.get("cell", value.get("beside"))])
		if depth < 3:
			for key: Variant in value:
				if value[key] is Array or value[key] is Dictionary:
					out.append_array(things_in(value[key], depth + 1))
	elif value is Array and depth < 3:
		for entry: Variant in value:
			if entry is Dictionary:
				out.append_array(things_in(entry, depth + 1))
	return out


func fly() -> void:
	var moons: Array[String] = ["phobos", "deimos", "asteroid_belt", "outer_moons"]
	var wanted: String = Late.errand_moon()
	await drive(Shuttle.TERMINAL_AT + Vector2(0, 2))
	var party: Array = [who]
	var moon: String = ""
	for i: int in 4:
		var next: String = wanted if i == 0 and wanted != "" else moons[(GameClock.get_day_index() / 5 + i) % 4]
		var flown: bool = false
		if Shuttle.is_long_haul(next):
			flown = await act(&"book_long_haul", [next, party, int(Shuttle.haul_cost(next, 1, GameState.camp_supplies).get("total", 0))])
		else:
			flown = next == "deimos" and await act(&"book_expedition", [next, party, int(GameState.expedition_cost(1).get("total", 0))]) or await act(&"book_shuttle", [next, party])
		for half_hour: int in 24 if next == wanted and not flown else 0:  # an errand waits for its window
			if GameClock.get_hour() >= 21.0:
				break
			wait(30.0)
			flown = await act(&"book_shuttle", [next, party])
			if flown:
				break
		if flown:
			moon = next
			break
	if moon == "":
		return
	been["moon " + moon] = true
	await moon_visit(moon)
	await to_farm()


func moon_visit(moon: String) -> void:
	var day: int = GameClock.get_day_index()
	var world: int = GameState.world_seed
	await act(&"report_place", [moon, 0])  # as the hub's own screen does, and then its people ask for something
	for action: StringName in [&"read_station_log", &"open_cache", &"repair_lift", &"catch_belt_spider"]:
		await act(action)
	match moon:
		"phobos":
			await act(&"enter_phobos_deep")
			await act(&"wipe_phobos_dust")
			for thing: Array in things_in(PhobosDepth.layout(world, day)) + things_in(PhobosDepth2.layout(world, day)):
				await act(&"take_phobos_find", [thing[0], day])
			for i: int in 3:
				await act(&"catch_stray", [i, day])
			await Late.larder_wing(self)
			await act(&"leave_phobos_deep")
		"deimos":
			await act(&"enter_deimos_deep")
			await act(&"wipe_deimos_dust")
			for thing: Array in things_in(DeimosDepth.layout(world, day)):
				await act(&"open_deimos_crate", [thing[0], day])
			await act(&"leave_deimos_deep")
		"asteroid_belt":
			for balance: String in ["inertial_balance", "field_hanging_scale"]:
				await act(&"weigh_belt_sample", [balance])
			for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
				if not await act(&"change_belt_depth", [depth]):
					break
				been["moon %s %d" % [moon, depth]] = true
				for thing: Array in things_in(BeltDepth.layout(world, depth, day)):
					await act(&"take_belt_find", [thing[0], day])
				await act(&"repair_lift")
				await Late.belt_drift(self)
			while GameState.depth_of(who) > 0 and await act(&"change_belt_depth", [GameState.depth_of(who) - 1]):
				pass
		"outer_moons":
			for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
				if not await act(&"report_place", [moon, depth]):
					break
				been["moon %s %d" % [moon, depth]] = true
				await act(&"repair_lift")
				if depth == MoonDepth.MAX_DEPTH:
					await act(&"take_prestige_spider")
					await act(&"take_prestige_cell")
				for thing: Array in things_in(MoonDepth.layout(world, depth, day)):
					await act(&"take_moon_find", [thing[0], day])
			while GameState.depth_of(who) > 0 and await act(&"report_place", [moon, GameState.depth_of(who) - 1]):
				pass
			await act(&"log_dose_badge")
			await act(&"buy_heater")
	await Late.hub_shop(self)


## Every on-foot place, each thing in it tried from where it can be reached.
func walk_areas_round() -> void:
	for area_id: String in WalkArea.ids():
		if GameClock.get_hour() >= 23.0 or GameClock.get_hour() < GameClock.DAY_START_HOUR:
			break
		if await in_area(area_id):
			await area_floor(WalkArea.get_area(area_id))
			wait(8.0)
	await to_farm()


func area_floor(area: WalkArea) -> void:
	var sets: Dictionary = { &"throw_walk_breaker": area.breakers, &"enter_walk_keypad": area.keypads, &"pry_walk_bulkhead": area.bulkheads, &"pull_walk_lever": area.levers,
		&"turn_walk_valve": area.valves, &"step_walk_plate": area.plates, &"pull_walk_switch": area.pair_switches, &"use_walk_piece": area.pieces,
		&"walk_mine_node": area.nodes, &"loot_walk_cache": area.caches, &"read_walk_log": area.logs }
	for pass_number: int in 3:
		var done: int = 0
		for action: StringName in sets:
			for thing: Dictionary in sets[action]:
				if not thing.has("id"):
					continue
				_stand_in(area, _cell_by(area, thing))
				var arguments: Array = [area.id, str(thing["id"])]
				match action:
					&"enter_walk_keypad": arguments.append(str(thing.get("code", "")))
					&"use_walk_piece": arguments.append(_one(["", "turn", "0", "1", "2", "left", "right"]))
				if action == &"walk_mine_node" and thing["kind"] != "green":
					done += int(await mine(arguments))
					continue
				done += int(await act(action, arguments))
		if done == 0:
			break
	for air: Vector2i in area.air_refills.slice(0, 1):
		_stand_in(area, air)
		await act(&"use_walk_aid", [area.id, WalkAreaXp.tank_id(air)])
	for spot: Dictionary in area.fishing_spots:
		await fish(str(spot.get("id", "")))


## A cell that can be walked to from the way in, as near the thing as there is.
func _cell_by(area: WalkArea, thing: Dictionary) -> Vector2i:
	var target: Vector2i = thing.get("cell", area.spawn_cell)
	var best: Vector2i = area.spawn_cell
	for cell: Vector2i in GameState.walk_area_state(area.id).reachable(area.spawn_cell):
		if Vector2(cell).distance_squared_to(Vector2(target)) < Vector2(best).distance_squared_to(Vector2(target)):
			best = cell
	return best


func mine(arguments: Array) -> bool:
	if not await act(&"mine_start", arguments + [MinigameSettings.Mode.STANDARD]):
		return false
	# The round is in real seconds; the farmer takes it as played.
	var play: Dictionary = GameState._mining.get(who, {})
	var plain: bool = play.get("style", "plain") == "plain"
	if not plain:
		play["started"] -= 5300
	return await act(&"mine_finish", [0 if plain else rng.randi_range(0, 1000)])


func fish(spot_id: String) -> void:
	# The bite's own waits are in real seconds; the farmer takes them as waited.
	GameState._fish_last_bite.erase(who)
	if await act(&"fish_bite", [spot_id]):
		if GameState._fish_bites.has(who):
			GameState._fish_bites[who]["t"] = -100000
		await act(&"fish_reel", [rng.randi_range(200, 1000)])


# --- Anything, in any order -------------------------------------------------------

func random_day() -> void:
	for i: int in 260:
		if i % 20 == 0:
			await wander()
			wait(20.0)
		var action: StringName = commands.ACTIONS[rng.randi_range(0, commands.ACTIONS.size() - 1)]
		if action == &"go_to_bed" and i < 200:
			continue
		var day: int = GameClock.get_day_index()
		await act(action, random_arguments(action))
		if GameClock.get_day_index() != day:
			return


## What this farmer never got done so far, with the random farmer's words: twice for each, here and in the dome.
func try_the_rest() -> void:
	for here: int in 2:
		if here == 1 and not await to_dome():
			return
		for i: int in odd_jobs:
			var action: StringName = _one(commands.ACTIONS)
			if int(tally.get(action, [0, 0])[1]) == 0 and not action in [&"book_shuttle", &"book_expedition", &"book_long_haul", &"go_to_bed"]:
				await act(action, random_arguments(action))


func wander() -> void:
	match rng.randi_range(0, 9):
		0, 1: await to_dome()
		2, 3: await on_foot(Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)))
		4: await story(_one(stories.keys()))
		5: await in_area(_one(WalkArea.ids()))
		6: await below(rng.randi_range(0, 13))
		7: await fields()
		8: await fly()
		_: await drive(Vector2(rng.randf_range(-60, 60), rng.randf_range(-60, 60)))


## Words from the tests, or for each argument a value the farm holds now, or something close to it.
func random_arguments(action: StringName) -> Array:
	var said: Array = words.lines[action]
	if not said.is_empty() and rng.randf() < 0.5:
		return said[rng.randi_range(0, said.size() - 1)].duplicate(true)
	var record: Dictionary = commands._method(action)
	var out: Array = []
	for i: int in commands._own_count(action):
		var argument: Dictionary = record["args"][i]
		var fitting: Array = words.pool(action, str(argument["name"]), GameState).filter(func(value: Variant) -> bool: return typeof(value) == argument["type"] or value is StringName and argument["type"] == TYPE_STRING)
		var value: Variant = _one(fitting) if not fitting.is_empty() else null
		if value == null:
			match argument["type"]:
				TYPE_BOOL: value = rng.randf() < 0.5
				TYPE_INT: value = rng.randi_range(-1, 6)
				TYPE_FLOAT: value = rng.randf_range(-5.0, 100.0)
				TYPE_VECTOR3I: value = Vector3i(rng.randi_range(-8, 8), 0, rng.randi_range(-8, 8))
				TYPE_ARRAY: value = [who]
				TYPE_STRING_NAME: value = &""
				_: value = ""
		if argument["type"] == TYPE_STRING:
			value = str(value)
		out.append(value)
	return out


func _one(from: Array) -> Variant:
	return from[rng.randi_range(0, from.size() - 1)]
