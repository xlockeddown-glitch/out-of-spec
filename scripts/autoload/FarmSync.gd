class_name FarmSync
extends RefCounted
## The host's farm as bytes, and a guest's copy of it. Nothing here sends them.
##
## The bytes are a save's, in its plain form: the same data, checks, version and hash. Between whole
## farms go parts: only the variables that changed (part(), update_part()). A guest only
## shows its copy: FarmCommands.guest must be true, so its clock and rover leave
## the copy alone and it is never written to a save file.

## A bigger farm is neither sent nor read [ASSUMPTION].
const MAX_BYTES: int = 16 * 1024 * 1024
## A guest's choices: the host's start them, and later ones don't replace them.
const OWN: Array[String] = ["seed_crop_id", "planting_offset_steps"]
const SENDER: String = "The host's farm"
## Logs that only grow: a part brings their new rows. audit_log is not one: old audits are shortened
## (GameState.shorten_old_audits). A log that changed further back goes whole.
const GROWS: Array[String] = ["cal_log", "job_log", "certificate_log"]
## Putting the first reads the others too (GameState.put_farm), so they travel with it.
const TOGETHER: Dictionary = {
	"robots": ["sensors", "tagged_instruments"],
	"well_state": ["barrel_state"],
	"enclosures": ["tank_substrates"],
	"walk_collectibles": ["decor_found"], "decor_found": ["walk_collectibles"],
	"rover_zone": ["trip_on_foot", "_ore_at_entry", "rover_depth", "rover_lent", "rover_lent_from"],
	"rover_lent": ["rover_zone", "rover_depth", "rover_lent_from"], "rover_lent_from": ["rover_zone", "rover_depth", "rover_lent"],
}
## Big variables that GameState.farm_dict_problem() reads by themselves, or only with the others of
## their row. If none of a row came, its check is left out: it passed when they did.
const READ_APART: Array[Array] = [["dug"], ["dug_paid"], ["found_blocks"], ["plantings"], ["action_counts"], ["house_state"],
	["walk_areas"], ["structures"], ["showpieces"], ["npc_moods"], ["npc_bonds"], ["player_quest_state"], ["river_state"], ["quest_state", "beacons_placed", "hullabaloo_state", "breakfast_stage"],
	["fish_log", "fish_bags", "fish_paid", "fish_next_id", "fish_market", "fish_tired"]]
## What a farm holds besides its saved variables.
const BESIDES: Array[String] = ["world_seed", "rng_state", "sensors"]
## update_part(): the part does not fit this copy, so the whole farm is needed.
const LACKS: String = "lacks"
const UNREADABLE: String = "The host sent something this game can't read."
const SUM_BYTES: int = 32

## Each signal is emitted when one of these variables changed.
const SHOWN_BY: Dictionary = {
	&"npc_moods_changed": ["npc_moods", "npc_bonds"],
	&"workshop_changed": ["parts", "tools", "gear_condition", "rover_condition", "rover_repairs", "rover_grades", "upgrades_done"],
	&"lab_xp_changed": ["lab_xp"],
	&"quests_changed": ["quest_state", "quest_points", "player_quest_state"],
	&"xp_certificates_changed": ["xp_certificates", "xp_certificates_spent"],
	&"one_use_changed": ["one_use_held"],
	&"molt_changed": ["dome_species_id", "molt_progress", "molt_stage", "exuvia_until_day"],
	&"substrates_changed": ["substrate_stock", "tank_substrates"],
	&"enclosures_changed": ["enclosures", "enclosure_origins"],
	&"pairing_changed": ["pairing_state"],
	&"molts_changed": ["last_molts"],
	&"spider_care_changed": ["spider_care"],
	&"strays_changed": ["strays_caught"],
	&"belt_finds_changed": ["belt_finds_taken"],
	&"bottles_changed": ["bottle_post"],
	&"castles_changed": ["sand_castles"],
	&"skipping_changed": ["skip_day", "skip_records"],
	&"gnats_changed": ["gnat_books", "gnat_total", "gnat_jars"],
	&"project_hold_changed": ["project_hold"],
	&"kites_changed": ["kite_books", "kite_best", "kite_air"],
	&"star_pictures_changed": ["star_finds", "star_night", "star_board"],
	&"snow_play_changed": ["snow_play"],
	&"mug_trays_changed": ["mug_trays"],
	&"bot_baths_changed": ["bot_baths"],
	&"wobble_stacks_changed": ["wobble_stacks"],
	&"puff_boats_changed": ["puff_boats"],
	&"egg_runs_changed": ["egg_runs"],
	&"core_halves_changed": ["core_halves"],
	&"cave_cores_changed": ["cave_cores"],
	&"cave_frost_changed": ["cave_frost"],
	&"cave_sieve_changed": ["cave_sieve"],
	&"frost_zippers_changed": ["frost_zippers"],
	&"asterisk_says_changed": ["asterisk_says"],
	&"lins_display_changed": ["lins_display"],
	&"grit_sieve_changed": ["grit_sieve"],
	&"say_again_chet_changed": ["say_again_chet"],
	&"rabbit_crossings_changed": ["rabbit_crossings"],
	&"tortoise_days_changed": ["tortoise_days"],
	&"dew_trays_changed": ["dew_trays"],
	&"pollen_puffs_changed": ["pollen_puffs"],
	&"wash_lines_changed": ["wash_lines"],
	&"knock_stones_changed": ["knock_stones"],
	&"old_shapes_changed": ["old_shapes"],
	&"crockery_changed": ["crockery"],
	&"skill_picks_changed": ["skill_picks"],
	&"echo_changed": ["echo_charts", "echo_total"],
	&"slab_changed": ["slab_climbs", "slab_total"],
	&"stray_cases_changed": ["stray_cases"],
	&"seesaw_changed": ["seesaw"],
	&"false_weights_changed": ["false_weights"],
	&"suits_changed": ["suit_rows", "suits_mended"],
	&"nails_changed": ["survey_rows", "survey_total"],
	&"forage_changed": ["forage_taken", "shopping_lists"],
	&"meetings_changed": ["animals_met"],
	&"moon_finds_changed": ["moon_finds_taken"],
	&"belt_spider_changed": ["belt_spider_day"],
	&"prestige_changed": ["prestige_cell_owned"],
	&"belt_weigh_changed": ["belt_weigh_day"],
	&"floaters_changed": ["floaters_today"],
	&"debris_judged_changed": ["_debris_judged"],
	&"phobos_finds_changed": ["phobos_finds_taken"],
	&"cooking_changed": ["recipes_known", "dishes_held", "walk_collectibles"],
	&"hydro_changed": ["hydro_trays"],
	&"trade_changed": ["trade_day", "trade_log"],
	&"fish_market_changed": ["fish_market"],
	&"fish_tired_changed": ["fish_tired"],
	&"prospecting_changed": ["prospect_log"],
	&"deimos_cache_changed": ["deimos_cache"],
	&"test_pod_changed": ["test_pod"],
	&"deimos_crates_changed": ["deimos_crates_opened"],
	&"silk_changed": ["optical_silk_spools", "_spool_species", "_spool_damaged"],
	&"relay_changed": ["relay_slotted", "slotted_spool_species", "slotted_spool_damaged", "slotted_spool_fade_pct"],
	&"credits_changed": ["credits"],
	&"drop_pod_changed": ["drop_pod_present"],
	&"ore_changed": ["crystal_ore"],
	&"fissures_changed": ["mined_fissures"],
	&"upgrades_changed": ["has_wide_treads", "has_ice_studs", "owned_standards", "tier1_unlocked", "traceable_lab"],
	&"oirm_changed": ["at_oirm", "oirm_trips", "certificate_log", "suspect_units", "_untraceable_since_cal", "ice_cores_held", "deep_ice_cores_held", "master_audit_passed", "master_audit", "last_interlock_override_day", "intrinsic_standard", "audit_held_day"],
	&"credibility_changed": ["credibility", "_best_band", "contract_state", "contract_run"],
	&"drift_exposure_changed": ["exposure_tier", "exposure_calm_mornings", "tagged_instruments"],
	&"crops_changed": ["plantings", "harvest_bin"],
	&"animals_changed": ["feed_bin", "animal_groups", "survey_weighings", "animal_weighed_day"],
	&"jobs_changed": ["job_board", "active_jobs", "job_log", "_board_day"],
	&"lab_changed": ["lab_size", "lab_areas", "lab_areas_paid", "lab_build", "lab_layout"],
	&"robots_changed": ["robots", "robot_proposals"],
	&"terrain_changed": ["dug"],
	&"pit_seep_changed": ["pit_seep"],
	&"boulders_changed": ["boulder_hits"],
	&"blocks_changed": ["found_blocks"],
	&"pockets_changed": ["found_pockets", "new_pockets", "pocket_pending"],
	&"stone_changed": ["stone", "stone_pieces"],
	&"structures_changed": ["structures", "showpieces"],
	&"station_gifts_changed": ["station_gifts"],
	&"own_moon_changed": ["own_moon"],
	&"hullabaloo_voucher_changed": ["hullabaloo_voucher"],
	&"hullabaloo_changed": ["hullabaloo_state", "bunting_caller"],
	&"chimes_changed": ["chimes"],
	&"lamps_changed": ["lamp_strings"],
	&"curios_changed": ["hullabaloo_finds_taken", "curios", "boasts"],
	&"gem_pouch_changed": ["gem_state"],
	&"house_changed": ["house_state", "decor_found"],
	&"rover_place_changed": ["rover_zone", "rover_depth", "rover_epoch", "trip_on_foot", "rover_lent", "rover_lent_from", "zones_unlocked"],
	&"rovers_changed": ["rover_owners"],
	&"routes_changed": ["rover_routes"],
	&"battery_changed": ["rover_battery"],
	&"fuel_changed": ["rover_fuel", "_fuel_clues", "fuel_in_hand", "rover_cans", "_fuel_kind_day"],
	&"farm_fuel_changed": ["farm_fuel_tank", "farm_fuel_pending", "farm_fuel_book", "farm_fuel_proving"],
	&"sentinel_changed": ["sentinel_out", "sentinel_days_unseen"],
	&"rover_lights_changed": ["rover_lights"],
	&"beacons_changed": ["beacons_placed"],
	&"finds_changed": ["finds_taken"],
	&"lava_changed": ["basalt_cleared", "basalt_knocked"],
	&"pump_changed": ["pump_owned", "pools_drained", "valves_shut"],
	&"marble_days_changed": ["marble_days"],
	&"mine_changed": ["mine_gate_open", "mine_props", "rooms_shored", "mine_fans", "air_cleared", "charges_safe"],
	&"ice_changed": ["cold_since"],
	&"dose_changed": ["dose_state"],
	&"olympus_changed": ["olympus_markers"],
	&"camps_changed": ["camps_open", "camp_supplies"],
	&"lifts_changed": ["lifts_repaired", "deepest_depth"],
	&"lab_sitter_changed": ["lab_sitter"],
	&"pets_changed": ["player_pets"],
	&"pitch_changed": ["pitch_book", "pitch_runs"],
	&"fetch_changed": ["fetch_books", "fetch_runs"],
	&"show_tarantulas_changed": ["show_tarantulas"],
	&"shuttle_license_changed": ["shuttle_licensed"],
	&"shuttle_trips_changed": ["shuttle_trips"],
	&"wheels_changed": ["wheel_meters"],
	&"loadouts_changed": ["player_loadouts"],
	&"larder_changed": ["larder_state"],
	&"maybe_changed": ["maybe_state", "maybe_ending", "maybe_holder"],
	&"hygro_changed": ["hygro_state"],
	&"survey_changed": ["survey_state"],
	&"breakfast_changed": ["breakfast_stage"],
	&"second_changed": ["second_state"],
	&"claim_changed": ["claim_state"],
	&"well_changed": ["well_state", "well_crew"],
	&"river_changed": ["river_state"],
	&"downstream_changed": ["downstream_state"],
	&"pucker_changed": ["pucker_state"],
	&"burrow_end_changed": ["burrow_end_state"],
	&"elevator_changed": ["elevator_state"],
	&"umbra_changed": ["umbra_state"],  # Slice 560
	&"side_changed": ["side_state"],
	&"short_changed": ["short_state"],
	&"old_std_changed": ["old_std_state"],
	&"line_changed": ["line_state"],
	&"chet_changed": ["chet_state"],
	&"hut_changed": ["hut_state", "hut_holder"],
	&"recal_changed": ["recal_state"],
	&"marmalade_changed": ["marmalade_state"],
	&"door_changed": ["door_state"],
	&"transfer_changed": ["transfer_state"],
	&"credential_changed": ["credential_state"],
	&"coffee_book_changed": ["coffee_book"],
	&"groundfall_changed": ["groundfall_state"],
	&"sticks_changed": ["sticks_state"],
	&"dials_changed": ["dial_days"],
	&"socks_changed": ["odd_socks"],
	&"certainty_changed": ["certainty_state"],
	&"quiet_changed": ["quiet_state"],
	&"barrel_changed": ["barrel_state"],
	&"tractor_job_changed": ["tractor_job"],
	&"vent_spider_changed": ["vent_spider_lost_day", "pack_wrapped"],
	&"letters_changed": ["letters"],
	&"rides_changed": ["rides"],
	&"built_rides_changed": ["built_rides"],
	&"diggers_changed": ["diggers"],
	&"ride_charge_changed": ["ride_used"],
	&"carts_changed": ["carts"],
	&"fishing_poles_changed": ["fishing_poles"],
	&"fish_paid_changed": ["fish_paid"],
}
## Shown fields that farm_to_dict() leaves out (just for this visit); update() adds them to "before".
const VISIT_ONLY: Array[String] = ["maybe_holder", "well_crew", "hut_holder", "kite_air", "project_hold", "seesaw", "gnat_jars", "fetch_runs", "pitch_runs", "bunting_caller"]
## These also show the day.
const SHOW_THE_DAY: Array[StringName] = [&"marble_days_changed", &"skipping_changed", &"nails_changed", &"snow_play_changed", &"mug_trays_changed", &"egg_runs_changed", &"core_halves_changed", &"cave_cores_changed", &"cave_frost_changed", &"cave_sieve_changed", &"frost_zippers_changed", &"asterisk_says_changed", &"lins_display_changed", &"grit_sieve_changed", &"say_again_chet_changed", &"rabbit_crossings_changed", &"tortoise_days_changed", &"dew_trays_changed", &"pollen_puffs_changed", &"bot_baths_changed", &"wash_lines_changed", &"wobble_stacks_changed", &"puff_boats_changed", &"knock_stones_changed", &"old_shapes_changed", &"forage_changed", &"meetings_changed", &"npc_moods_changed", &"molt_changed", &"enclosures_changed", &"fissures_changed", &"jobs_changed", &"larder_changed", &"maybe_changed", &"marmalade_changed", &"drift_exposure_changed", &"door_changed", &"groundfall_changed", &"transfer_changed", &"credential_changed", &"sticks_changed", &"certainty_changed", &"quiet_changed", &"recal_changed", &"line_changed", &"star_pictures_changed"]
## The variables some of them carry.
const CARRIES: Dictionary = {
	&"molt_changed": ["molt_progress", "molt_stage"], &"silk_changed": ["optical_silk_spools"],
	&"relay_changed": ["relay_slotted"], &"credits_changed": ["credits"],
	&"drop_pod_changed": ["drop_pod_present"], &"ore_changed": ["crystal_ore"],
	&"credibility_changed": ["credibility"],
}


## On the host: the farm for a guest. Empty means only that it is over MAX_BYTES,
## which the caller must say: the farm still saves, but can't be shared. Not from
## inside a GameState or GameClock signal, where a change may be half made.
static func capture(farm: Node = GameState) -> PackedByteArray:
	return whole(snapshot(farm), farm)


## A snapshot() as bytes for a guest, as capture() gives them.
static func whole(taken: Dictionary, farm: Node = GameState) -> PackedByteArray:
	var bytes: PackedByteArray = SaveGame.to_bytes({ "clock": clock(farm), "farm": taken })
	return bytes if bytes.size() <= MAX_BYTES else PackedByteArray()


## On the host: all of the farm that a guest may have, as plain data. Every farm and part is made
## from this, so what is taken out here never travels. It is for reading at once: the logs in it are the
## farm's own. When to call it: see capture().
static func snapshot(farm: Node = GameState, borrow: bool = false) -> Dictionary:
	SaveGame.saving.emit()  # rovers say where they are
	var taken: Dictionary = farm.saved_to_dict((farm.SAVED_FIELDS + farm.SAVED_LATER).filter(func(field: String) -> bool: return not field in GROWS), borrow)
	for log: String in GROWS:
		taken[log] = farm.get(log)  # the longest, so not copied
	# Guests need only the existing standing pose to stop predicting steps.
	for talk: Dictionary in farm._talks.values():
		if taken.npc_rounds.has(talk.id):
			taken.npc_rounds[talk.id].held = 1.0
	taken["maybe_holder"] = farm.maybe_holder  # Guests only, never a save (slice 376).
	taken["hut_holder"] = farm.hut_holder
	taken["bunting_caller"] = farm.bunting_caller
	taken["gnat_jars"] = farm.gnat_jars.duplicate(true)
	taken["pitch_runs"] = farm.pitch_runs.duplicate(true)
	taken["fetch_runs"] = farm.fetch_runs.duplicate(true)
	taken["kite_air"] = farm.kite_air.duplicate(true)
	taken["project_hold"] = farm.project_hold.duplicate()
	taken["seesaw"] = farm.seesaw.duplicate(true)
	taken["well_crew"] = (farm.well_crew as Dictionary).duplicate()  # The same: who is on the drill rig.
	# Where Roz's seams are is the host's alone, for the join and every update (slice 381).
	taken.erase("claim_secret")
	taken.erase("hygro_secret")  # What the old hygrometer hides is the host's alone.
	taken.erase("survey_secret")  # Where Orin's pins really are is host-only (slice 406).
	taken.erase("second_secret")  # The ship clock's true error and each tick's scatter are host-only (slice 408). So is what a house call's gauges show (slice 1190).
	taken.erase("well_secret")  # The well gauge's offset is the host's alone too (slice 384).
	taken.erase("river_secret")  # River gauge and meter errors are host-only (slice 389).
	taken.erase("marmalade_secret")
	taken.erase("old_std_secret")  # The old standards' true errors are the host's alone.
	taken.erase("line_secret")  # Each spider's true thread is the host's alone (slice 459).
	taken.erase("chet_secret")  # How far off Chet's eye is, and what is in his drum, are the host's alone.
	taken.erase("credential_secret")  # What Sora-7's torque capsule really is (slice 448).
	taken.erase("hut_secret")  # So is everything in his hut that nobody has measured yet.
	taken.erase("door_secret")  # The dome door's true leak is the host's alone (slice 405).
	taken.erase("barrel_secret")  # Only the host knows the span error and true mass (slice 385).
	return taken


## What tells whether a variable of a snapshot() changed: its hash, and before that a growing log's length.
static func marks_of(taken: Dictionary, log_marks: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {}
	for field: String in taken:
		if field == "built_rides":
			# Keep exact meters in saves and joins. Send parts at badge changes and refill.
			var badges: Array = []
			for who: String in taken[field]:
				for kind: String in taken[field][who]:
					var pair: Array = taken[field][who][kind]
					var capacity: float = maxf(1.0, BuiltWheels.RIDES[kind].ranges[pair[0]])  # the mine cart has none
					badges.append([who, kind, pair[0], floori(10.0 * pair[1] / capacity)])
			out[field] = [hash(badges)]
			continue
		if field == "walk_areas":
			var areas: Dictionary = {}
			for id: String in taken[field]:
				areas[id] = hash(taken[field][id])
			out[field] = areas
		elif field in GROWS:
			var size: int = taken[field].size()
			if not log_marks.has(field) or log_marks[field][0] != size:
				log_marks[field] = [size, hash(taken[field])]
			out[field] = log_marks[field]
		else:
			out[field] = [hash(taken[field])]
	return out


## On the host: what changed in a snapshot() since `had`, as bytes. `now` is its marks_of(), and `had`
## that of the one the guest was last sent. `again`: variables to send though they are the same.
static func part(taken: Dictionary, now: Dictionary, had: Dictionary, again: Array[String] = [], farm: Node = GameState) -> PackedByteArray:
	var fields: Dictionary = {}
	var grown: Dictionary = {}
	var areas: Dictionary = {}
	for field: String in now:
		var same: bool = now[field] == had.get(field)
		if field == "walk_areas" and not same and had.has(field) and now[field].has_all(had[field].keys()):
			# A deletion or a periodic check still sends a complete table.
			for id: String in now[field]:
				if now[field][id] != had[field].get(id):
					areas[id] = taken[field][id]
		elif field in GROWS and had.has(field):
			var log: Array = taken[field]
			var start: int = had[field][0]
			if not same and hash(log.slice(0, start)) != had[field][1]:
				fields[field] = log  # it changed further back
			elif not same or field in again:
				grown[field] = [start, log.slice(start)]  # no new rows: its length is checked
		elif not same or field in again:
			fields[field] = taken[field]
	for field: String in fields.keys():
		for other: String in TOGETHER.get(field, []):
			fields[other] = taken[other]
	var data: Dictionary = { "clock": clock(farm), "fields": fields, "grown": grown }
	if not areas.is_empty():
		data["areas"] = areas
	var bytes: PackedByteArray = var_to_bytes(data)
	return _sum(bytes) + bytes


static func _sum(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


## On the host: its clock alone, small enough to send often.
static func clock(farm: Node = GameState) -> Dictionary:
	return {
		"elapsed_days": GameClock.elapsed_days,
		"seconds_per_day": GameClock.seconds_per_day,
		"paused": GameClock.paused,
		"in_bed": Array(CoopBeds.in_bed, TYPE_NIL, &"", null),
		"camp_paid": farm._campers.keys(),
		"console_arrivals": farm._console_arrivals.keys(),
		"phobos_wiped": farm._phobos_wiped.keys(),
		"deimos_wiped": farm._deimos_wiped.keys(),
		"places": farm.player_places.duplicate(true),
		"bad_air_until": farm.bad_air_until.duplicate(true),
	}


## On a guest: takes the host's clock(). Returns "" or why not.
static func follow_clock(data: Dictionary, farm: Node = GameState) -> String:
	if not FarmCommands.guest:
		return "Only a guest follows the host's clock."
	var problem: String = _clock_problem(data)
	if problem == "" and _follow(data, farm):
		for shown: StringName in SHOW_THE_DAY:
			_emit(farm, shown)
	return problem


## True if the day changed.
static func _follow(data: Dictionary, farm: Node = GameState) -> bool:
	var day: int = GameClock.get_day_index()
	GameClock.follow(data["elapsed_days"], data["seconds_per_day"], data["paused"])
	CoopBeds.in_bed.assign(data["in_bed"])
	_follow_places(data, farm)
	farm.bad_air_until = (data["bad_air_until"] as Dictionary).duplicate(true) if data.has("bad_air_until") else {}
	return GameClock.get_day_index() != day


## Where everyone is, as the host has it (an older clock has none).
static func _follow_places(data: Dictionary, farm: Node) -> void:
	farm.player_places = (data["places"] as Dictionary).duplicate(true) if data.has("places") else {}
	farm._campers.clear()
	for who: String in data.get("camp_paid", []):
		farm._campers[who] = true
	farm._console_arrivals.clear()
	for who: String in data.get("console_arrivals", []):
		farm._console_arrivals[who] = true
	# The command's farm update arrives before the receipt, even after a missed wipe reply.
	farm._phobos_wiped.clear()
	for who: String in data.get("phobos_wiped", []):
		farm._phobos_wiped[who] = true
	farm._deimos_wiped.clear()
	for who: String in data.get("deimos_wiped", []):
		farm._deimos_wiped[who] = true


## On a guest, joining: takes the whole farm, as a load would. Scenes must
## reload afterward. Returns "" or why not; on a problem nothing changes.
static func join(bytes: PackedByteArray, farm: Node = GameState) -> String:
	var got: Dictionary = _read(bytes)
	if got.has("problem"):
		return got["problem"]
	# The farm this machine had open is no longer the one in memory, so it must
	# not be saved over, even after leaving.
	SaveGame.farm_open = false
	var incoming: Dictionary = got["data"]["farm"]
	var incoming_day: float = float(got["data"]["clock"]["elapsed_days"])
	var incoming_seed: int = int(incoming.get("world_seed", 0))
	var incoming_guests: Variant = incoming.get("guest_ids", {})
	var kept_buffs: Dictionary = MealBuffs.keep_on_rejoin(incoming_seed, farm.local_player_id, incoming_guests, incoming_day)
	GameClock.elapsed_days = incoming_day
	_follow(got["data"]["clock"], farm)
	farm.restore_checked_farm(incoming)
	MealBuffs.note_join(incoming_seed, farm.local_player_id, incoming_guests, incoming_day, kept_buffs)
	# Loading a farm forgets everyone's place; the host's word comes back.
	_follow_places(got["data"]["clock"], farm)
	# Loading a farm clears the lockout stamps too (they are not saved); the host's come back.
	var clock_data: Dictionary = got["data"]["clock"]
	farm.bad_air_until = (clock_data["bad_air_until"] as Dictionary).duplicate(true) if clock_data.has("bad_air_until") else {}
	_renew_relay_certificates(farm)
	return ""


## On a guest, playing: takes the farm's changes and shows only them. Lines and
## results new since the last one are shown once; nothing is run. Returns "" or
## why not; on a problem nothing changes.
static func update(bytes: PackedByteArray, farm: Node = GameState) -> String:
	var got: Dictionary = _read(bytes)
	if got.has("problem"):
		return got["problem"]
	var before: Dictionary = farm.farm_to_dict()
	before["maybe_holder"] = farm.maybe_holder
	before["hut_holder"] = farm.hut_holder
	before["bunting_caller"] = farm.bunting_caller
	before["gnat_jars"] = farm.gnat_jars.duplicate(true)
	before["pitch_runs"] = farm.pitch_runs.duplicate(true)
	before["fetch_runs"] = farm.fetch_runs.duplicate(true)
	before["kite_air"] = farm.kite_air.duplicate(true)
	before["project_hold"] = farm.project_hold.duplicate()
	before["seesaw"] = farm.seesaw.duplicate(true)
	before["well_crew"] = (farm.well_crew as Dictionary).duplicate()
	# Compare the guest's live table even if a clock packet already advanced its day.
	before["_debris_judged"] = farm.get("_debris_judged")
	var bad_air_before: Dictionary = farm.bad_air_until.duplicate(true)
	var levels: Dictionary = _levels(farm)
	# What this player will plant next is their own.
	for field: String in OWN:
		got["data"]["farm"][field] = farm.get(field)
	# The clock first, so listeners see the host's day.
	var new_day: bool = _follow(got["data"]["clock"], farm)
	farm.put_farm(got["data"]["farm"])
	_renew_relay_certificates(farm)
	Gems.saw(farm)  # a whole farm is a resync: nothing in it is a new find
	_show_changes(farm, before, new_day)
	if farm.bad_air_until != bad_air_before and not _mine_saved_changed(farm, before):
		farm.mine_changed.emit()
	_show_news(farm, before, levels)
	return ""


## On a guest, playing: update() with a part(). Checks, puts and shows only what came: a variable that
## didn't come is the same, not empty. Returns "", LACKS (ask for the whole farm) or why the host
## can't be followed. Only on "" does anything change.
static func update_part(bytes: PackedByteArray, farm: Node = GameState) -> String:
	var got: Dictionary = _read_part(bytes, farm)
	if got.has("problem"):
		return got["problem"]
	var came: Dictionary = got["came"]
	var before: Dictionary = _before(farm, came)
	var bad_air_before: Dictionary = farm.bad_air_until.duplicate(true)
	var levels: Dictionary = _levels(farm) if "player_skill_xp" in came or "farm_skill_xp" in came else {}
	var new_day: bool = _follow(got["clock"], farm)
	if not came.is_empty():
		farm.put_farm(got["farm"], came)
		if "sensors" in came or "certificate_log" in came:
			_renew_relay_certificates(farm)
	_show_changes(farm, before, new_day)
	if farm.bad_air_until != bad_air_before and not _mine_saved_changed(farm, before):
		farm.mine_changed.emit()
	_show_news(farm, before, levels)
	return ""


## update()'s "before", of the variables that came alone. A log's rows aren't copied: put_farm() makes new ones.
static func _before(farm: Node, came: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var saved: Array = came.keys().filter(func(field: String) -> bool: return not (field in GROWS or field in BESIDES or field in VISIT_ONLY))
	var copies: Dictionary = farm.saved_to_dict(saved) if not saved.is_empty() else {}
	for field: String in saved:
		out[field] = copies[field]
	for field: String in came:
		if field in GROWS or field in VISIT_ONLY:
			var mine: Variant = farm.get(field)
			out[field] = mine.duplicate() if mine is Array or mine is Dictionary else mine
	if "_debris_judged" in saved:
		out["_debris_judged"] = farm.get("_debris_judged")  # as update() does
	return out


## { came (variable -> how many of its rows this copy has already), clock, farm: this copy with what came
## in it }, or { problem }. Changes nothing.
static func _read_part(bytes: PackedByteArray, farm: Node) -> Dictionary:
	if not FarmCommands.guest:
		return { "problem": "Only a guest takes the host's farm." }
	if bytes.size() <= SUM_BYTES or bytes.size() > MAX_BYTES or _sum(bytes.slice(SUM_BYTES)) != bytes.slice(0, SUM_BYTES):
		return { "problem": UNREADABLE }
	var data: Variant = bytes_to_var(bytes.slice(SUM_BYTES))
	if not data is Dictionary or data.size() != (4 if data.has("areas") else 3) or not data.get("clock") is Dictionary or not data.get("fields") is Dictionary \
			or not data.get("grown") is Dictionary:
		return { "problem": UNREADABLE }
	var problem: String = _clock_problem(data["clock"])
	if problem != "":
		return { "problem": problem }
	var fields: Dictionary = data["fields"]
	if data.has("areas"):
		if not data.areas is Dictionary or fields.has("walk_areas"):
			return { "problem": UNREADABLE }
		# Validate the combined table below before touching the guest's copy.
		fields["walk_areas"] = (farm.walk_areas as Dictionary).merged(data.areas, true)
	for field: Variant in fields:
		if not field is String or field.ends_with("_secret") \
				or not (field in farm.SAVED_FIELDS or field in farm.SAVED_LATER or field in BESIDES or field in VISIT_ONLY):
			return { "problem": UNREADABLE }
	var came: Dictionary = {}
	for log: Variant in data["grown"]:
		var rows: Variant = data["grown"][log]
		if not log is String or not log in GROWS or fields.has(log) or not rows is Array or rows.size() != 2 or not rows[0] is int or not rows[1] is Array:
			return { "problem": UNREADABLE }
		if rows[0] != (farm.get(log) as Array).size():
			return { "problem": LACKS }
		if not rows[1].is_empty():
			came[log] = rows[0]
			fields[log] = Array(farm.get(log), TYPE_NIL, &"", null) + Array(rows[1], TYPE_NIL, &"", null)
	for field: String in OWN:
		fields.erase(field)
	if fields.get("skill_curve", GameState.SKILL_CURVE) != GameState.SKILL_CURVE:
		return { "problem": CoopSession.REASONS["version"] }
	if fields.is_empty():
		return { "came": {}, "clock": data["clock"], "farm": {} }
	# What came beside this copy's own, for the checks that look at two together. Not copied: only read.
	var joined: Dictionary = { "world_seed": farm.world_seed, "rng_state": farm.rng.state, "sensors": farm.sensors_to_dict() }
	for list: Array in [farm.SAVED_FIELDS, farm.SAVED_LATER, VISIT_ONLY]:
		for field: String in list:
			joined[field] = farm.get(field)
	joined.merge(fields, true)
	for field: String in fields:
		came[field] = came.get(field, 0)
	if not joined["maybe_holder"] is String or not joined["hut_holder"] is String or not joined["bunting_caller"] is String:
		return { "problem": LACKS }
	if not GameState.Gnats.valid(joined.gnat_jars, 0, joined.guest_ids, true) or not Kites.valid_air(joined.kite_air) \
			or StationProjects.hold_problem(joined.project_hold) != "" or MoonPlay.seesaw_problem(joined.seesaw) != "":
		return {"problem": LACKS}
	problem = WellRig.crew_problem(joined["well_crew"])
	if problem == "":
		var to_check: Dictionary = joined.duplicate()
		for row: Array in READ_APART:
			if not row.any(func(field: String) -> bool: return field in came):
				for field: String in row:
					to_check.erase(field)
					if field in farm.SAVED_FIELDS:  # must be there
						to_check[field] = {}
		problem = farm.farm_dict_problem(to_check, came, data["clock"]["elapsed_days"])  # slice 560
	if problem == "" and absi(int(joined["audit_held_day"])) > floori(data["clock"]["elapsed_days"]) + 1:  # as SaveGame.data_problem()
		problem = "The audit hold is dated after the day."
	# If the host's farm itself is bad, the whole farm says so, in the words for it.
	return { "came": came, "clock": data["clock"], "farm": joined } if problem == "" else { "problem": LACKS }


## { data }, or { problem }. Changes nothing.
static func _read(bytes: PackedByteArray) -> Dictionary:
	if not FarmCommands.guest:
		return { "problem": "Only a guest takes the host's farm." }
	if bytes.size() > MAX_BYTES:
		return { "problem": "%s is too big (%d bytes)." % [SENDER, bytes.size()] }
	var got: Dictionary = SaveGame.from_bytes(bytes, SENDER)
	if got.has("problem"):
		return got
	# The guest converts nothing (GameState.put_farm), so a farm on another skill
	# curve would be read wrongly. The protocol number stops this first.
	if (got["data"]["farm"] as Dictionary).get("skill_curve") != GameState.SKILL_CURVE:
		return { "problem": CoopSession.REASONS["version"] }
	if not got["data"]["farm"].get("maybe_holder", "") is String:
		return { "problem": "The host sent a bad bench holder." }  # [PLACEHOLDER]
	if not got["data"]["farm"].get("hut_holder", "") is String:
		return { "problem": "The host sent a bad hut shift." }  # [PLACEHOLDER]
	if not got["data"]["farm"].get("bunting_caller", "") is String:
		return { "problem": UNREADABLE }
	if not GameState.Gnats.valid(got.data.farm.get("gnat_jars", {}), 0, got.data.farm.get("guest_ids", {}), true):
		return {"problem": UNREADABLE}
	if not Kites.valid_air(got.data.farm.get("kite_air", {})) or StationProjects.hold_problem(got.data.farm.get("project_hold", {})) != "" \
			or MoonPlay.seesaw_problem(got.data.farm.get("seesaw", {})) != "":
		return {"problem": UNREADABLE}
	var problem: String = _clock_problem(got["data"]["clock"])
	if problem == "":
		problem = WellRig.crew_problem(got["data"]["farm"].get("well_crew", {}))
	return got if problem == "" else { "problem": problem }


static func _clock_problem(data: Dictionary) -> String:
	for key: String in ["elapsed_days", "seconds_per_day"]:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_FLOAT or not is_finite(value) or value < 0.0:
			return "The host's clock has a bad '%s'." % key
	for key: String in ["in_bed", "camp_paid", "console_arrivals", "phobos_wiped", "deimos_wiped"]:
		var players: Variant = data.get(key, null if key == "in_bed" else [])
		if not players is Array or (players as Array).any(func(id: Variant) -> bool: return not id is String):
			return "The host's clock has a bad '%s'." % key
	if data.has("places") and ZonePresence.table_problem(data["places"]) != "":
		return "The host's clock has bad 'places'."
	if data.has("bad_air_until"):
		var air: Variant = data["bad_air_until"]
		if not air is Dictionary:
			return "The host's clock has bad 'bad_air_until'."
		for who: Variant in air:
			var stamp: Variant = air[who]
			if not who is String or not (stamp is float or stamp is int) or not is_finite(float(stamp)) or float(stamp) < 0.0:
				return "The host's clock has bad 'bad_air_until'."
	return "" if data.get("paused") is bool else "The host's clock has a bad 'paused'."


## The relay renews these without a new certificate, so the log a guest rebuilds
## them from has the old date. The sensor has the new one.
static func _renew_relay_certificates(farm: Node) -> void:
	for id: String in farm.standard_ids():
		var sensor: DriftingSensor = farm.sensors[id]
		if sensor.relay_disciplined and farm.certificates.has(id):
			# A copy: the certificate log keeps the one that was issued.
			farm.certificates[id] = farm.certificates[id].duplicate()
			farm.certificates[id]["due_day"] = sensor.cal_due_day


## Whether a variable is not as it was. One that is not in `before` did not come, so it is.
static func _changed(farm: Node, before: Dictionary, field: String) -> bool:
	if field == "pitch_runs" and before.has(field):
		return GameState.Shoes.timeless(farm.pitch_runs) != GameState.Shoes.timeless(before.pitch_runs)
	if field == "fetch_runs" and before.has(field):
		return PetFetch.timeless(farm.get(field)) != PetFetch.timeless(before[field])
	return before.has(field) and farm.get(field) != before[field]


static func _show_changes(farm: Node, before: Dictionary, new_day: bool) -> void:
	for cell: Variant in farm.tilled_cells if before.has("tilled_cells") else {}:
		if cell is Vector3i and not before["tilled_cells"].has(cell):
			farm.soil_tilled.emit(cell)
	if before.has("walk_areas"):
		var had_areas: Dictionary = before["walk_areas"]
		var area_ids: Array = farm.walk_areas.keys()
		for id: Variant in had_areas:
			if id not in area_ids:
				area_ids.append(id)
		area_ids.sort()
		for id: Variant in area_ids:
			if id is String and farm.walk_areas.get(id) != had_areas.get(id):
				farm.walk_areas_changed.emit(id)
	var levels_moved: bool = _levels_moved(farm, before)
	for shown: StringName in SHOWN_BY:
		var changed: bool = (new_day and shown in SHOW_THE_DAY) or (levels_moved and shown == &"terrain_changed")
		for field: String in SHOWN_BY[shown]:
			changed = changed or _changed(farm, before, field)
		if changed:
			if shown == &"rover_place_changed":
				farm.rover_place_scope = _place_scope(farm, before)  # as the host's own emit says it
				_emit(farm, shown)
				farm.rover_place_scope = ""
			else:
				_emit(farm, shown)


## Which rover a rover_place_changed is about, worked out from what moved: the farm
## rover going out or coming home touches every rover (""); a zone's field rover
## starting, going or changing depth touches the zone's alone; only a new unlock
## touches none (a name no rover has).
static func _place_scope(farm: Node, before: Dictionary) -> String:
	if _changed(farm, before, "rover_lent") or _changed(farm, before, "rover_lent_from"):
		return ""
	for field: String in ["rover_zone", "rover_depth", "rover_epoch"]:
		if _changed(farm, before, field):
			return farm.TUNNEL_ROVER
	return "unlock"


## True if the pads level the ground differently than they did: the ground is not
## a saved variable, it is worked out from the pieces and the digging, so a guest
## is told "the terrain changed" when a pad came or went.
static func _levels_moved(farm: Node, before: Dictionary) -> bool:
	if not _changed(farm, before, "stone_pieces") and not _changed(farm, before, "dug"):
		return false
	return _pad_levels(farm.stone_pieces, farm.dug) != _pad_levels(before.get("stone_pieces", farm.stone_pieces), before.get("dug", farm.dug))


static func _pad_levels(pieces: Dictionary, dug: Dictionary) -> Dictionary[Vector2i, float]:
	var typed_pieces: Dictionary[Vector2i, int] = {}
	typed_pieces.assign(pieces)
	var typed_dug: Dictionary[Vector2i, int] = {}
	typed_dug.assign(dug)
	return Terrain.pad_levels(StonePieces.pad_cells(typed_pieces), typed_dug)


static func _mine_saved_changed(farm: Node, before: Dictionary) -> bool:
	for field: String in SHOWN_BY[&"mine_changed"]:
		if _changed(farm, before, field):
			return true
	return false


static func _emit(farm: Node, shown: StringName) -> void:
	var carried: Array = CARRIES.get(shown, []).map(func(field: String) -> Variant: return farm.get(field))
	farm.callv(&"emit_signal", [shown] + carried)


static func _show_news(farm: Node, before: Dictionary, levels: Dictionary) -> void:
	for record: Dictionary in farm.cal_log.slice(before["cal_log"].size()) if before.has("cal_log") else []:
		farm.calibration_recorded.emit(record)
	# In the host's order: a line posted after an audit is shown after it. The
	# phone keeps only its last lines.
	var number: int = farm.phone_count - mini(farm.phone_log.size(), maxi(farm.phone_count - before.get("phone_count", farm.phone_count), 0))
	var reports: Array = farm.audit_log.slice(before["audit_log"].size()) if before.has("audit_log") else []
	while number < farm.phone_count or not reports.is_empty():
		if not reports.is_empty() and reports[0].get("phone_count", 0) <= number:
			farm.audit_completed.emit(reports.pop_front())
		elif number < farm.phone_count:
			farm.phone_deliver(farm.phone_log[number - farm.phone_count], number + 1)
			number += 1
		else:
			farm.audit_completed.emit(reports.pop_front())
	var now: Dictionary = _levels(farm) if not levels.is_empty() else {}
	for owned: Array in now:
		var was: Array = levels.get(owned, [0, 1])
		if now[owned][0] != was[0]:
			farm.skill_xp_changed.emit(owned[0], owned[1])
		# A friend seen for the first time has their levels already: that is not news. The host was
		# there from the start, so without XP until now they were at level 1.
		if now[owned][1] > was[1] and (owned in levels or owned[0] in ["", farm.local_player_id, farm.HOST_PLAYER_ID]):
			farm.announce_skill_level(owned[0], owned[1], was[1], now[owned][1])


## [player id, or "" for the farm, skill id] -> [XP, level].
static func _levels(farm: Node) -> Dictionary:
	var out: Dictionary = {}
	for skill: String in farm.skill_ids():
		var owners: Array = [""] if farm.is_farm_skill(skill) else farm.player_skill_xp.keys()
		for player: String in owners:
			out[[player, skill]] = [farm.skill_xp(skill, player), farm.skill_level(skill, player)]
	return out
