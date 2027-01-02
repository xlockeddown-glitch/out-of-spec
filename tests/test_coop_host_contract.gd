extends RefCounted

const Commands := preload("res://scripts/autoload/FarmCommands.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Walkers := preload("res://scripts/autoload/CoopWalkers.gd")
const Session := preload("res://scripts/autoload/CoopSession.gd")
const Rovers := preload("res://scripts/autoload/CoopRovers.gd")
const GUEST: String = "player_2"
const ABSENT: String = "player_9"
const FIELD := Vector3i(3, 0, -4)
const FAR := Vector3(49.0, 0.0, 49.0)
const SEED: int = 424242
const TEST_HOUR: float = 12.0
## The two open lists may only shrink: lower these when a command moves to a proven row.
const NOT_PROVEN_CAP: int = 205
const KNOWN_GAPS_CAP: int = 1

## A control goes through, or gives the one answer listed here: the command's own next check,
## which it only reaches once the host's place or distance check has let the guest past.
const CONTROL_RESULTS: Dictionary = {
	"Your new hoe is finished. Test its hardness to see how it came out.": [&"forge_tool"],
	"Your hoe has been through the forge again. Test its hardness to see how it came out.": [&"reforge_tool"],
	"The tester reads 52.0 HRC. A hoe works best between 50.5 and 53.5 HRC. This one is in range.": [&"test_tool"],
	"Done. PLAYER 1 has your hoe now.": [&"give_tool"],
	"Done. You melted down the hoe and got back 1 stone.": [&"scrap_tool"],
	"The stone is now 1.8 carats. The cut is brilliant.": [
		&"cut_gem"],
	"It ran the whole way, and now it is out of breath. There's something by its feet: Seed Stock.": [
		&"meet_moon_animal"],
	"Take a closer look first.": [
		&"take_forage"],
	"Needs Building 54.": [
		&"upgrade_structure"],
	"That part is already done.": [
		&"transfer_sign", &"transfer_read", &"transfer_call", &"transfer_kettle", &"transfer_leave_out", &"credential_sponsor", &"credential_lock", &"credential_measure", &"credential_submit", &"credential_retake", &"credential_keep"],
	"There is nothing on the tray yet.": [
		&"old_std_hear", &"old_std_run", &"old_std_call", &"old_std_effect", &"old_std_file"],
	"The radio is quiet.": [
		&"chet_hear", &"chet_guess", &"chet_name", &"chet_use", &"chet_judge", &"chet_measure", &"chet_notch", &"chet_lever", &"hut_start", &"hut_lever", &"hut_scale", &"hut_odd", &"hut_sum", &"hut_bag", &"hut_fan", &"hut_turn", &"hut_mark", &"hut_door"],
	"You aren't on shift. Take one from the radio first.": [
		&"hut_leave"],
	"Nobody is calling.": [
		&"certainty_step"],
	"The Long Recal isn't open right now.": [
		&"recal_start"],
	"The Long Recal is not under way.": [
		&"recal_send", &"recal_ask", &"recal_stop"],
	"Rogue mornings: 0 of 5.": [
		&"burrow_zone_sign"],
	"Nutrient solution costs 4 CR.": [
		&"hydro_plant"],
	"Requires Trading 6.": [
		&"trade_buy"],
	"Requires Trading 16.": [
		&"trade_barter"],
	"There's a roach in there already.": [
		&"feed_spider"],
	"The dishes were filled today. They're still full.": [
		&"fill_dishes"],
	"Needs Driving 3": [
		&"buy_scooter"],
	"Try the kick scooter first, Doc.": [
		&"buy_electric_scooter"],
	"Try the electric scooter first, Doc.": [
		&"buy_cart"],
	"That takes 6 crystal ore. You have 0.": [
		&"buy_wide_treads"],
	"Studs cost 60 CR; the farm has 0.": [
		&"buy_ice_studs"],
	"The wheel nuts aren't due yet. You've driven 0 m of 1500 m.": [
		&"service_wheels"],
	"Still short a part, Doc.": [
		&"build_ride", &"build_digger"],
	"Build it first, Doc.": [
		&"calibrate_ride", &"calibrate_digger"],
	"There is already a can on your rover. Pour that in. The free can is for when you have nothing.": [
		&"buy_fuel_can"],
	"You aren't carrying a fuel can.": [
		&"pour_into_farm_tank"],
	"The farm fuel tank is empty.": [
		&"pump_into_can", &"pump_into_tractor"],
	"It needs 10 L in the farm tank.": [
		&"prove_pump_meter"],
	"Prove the pump meter first today.": [
		&"adjust_pump_meter"],
	"The tank is full.": [
		&"pour_fuel"],
	"You have no can in your hands.": [
		&"stow_fuel_can"],
	"DIPSTICK: 20.00 L. The gauge says 20.0 L. They agree.": [
		&"dip_fuel_tank"],
	"Dip the tank first. You set the gauge to match the dipstick.": [
		&"calibrate_fuel_gauge"],
	"Start a swing to mine this deposit.": [
		&"walk_mine_node"],
	"The keypad is dead. No power.": [
		&"enter_walk_keypad"],
	"The gauges have to be compared with a gauge you can trust, the WD-1. Rick will lend you one once you're working on the pump together, and Bram sells them.": [
		&"river_test", &"river_trim"],
	"No water is moving, so there is nothing to catch. Turn the pump on, or turn it up.": [
		&"river_prove"],
	"Run the weighed tank test first.": [
		&"river_set_meter"],
	"The filter gauge has to be compared with a gauge you can trust, the WD-1. Rick will lend you one once you're working on the pump together, and Bram sells them.": [
		&"plant_filter_check"],
	"Check the filter with WD-1 first.": [
		&"plant_filter_service"],
	"Finish the river pump first. Check both gauges, get the water running steadily, and check the meter with the tank.": [
		&"plant_balance"],
	"Dip the tank first.": [
		&"plant_zero_level"],
	"The plant is not running yet. Its filter, panel, tank and balance all have to check out.": [
		&"plant_deliver"],
	"Nobody has asked for a survey here yet.": [
		&"survey_sight", &"survey_look", &"survey_dig", &"survey_leave_out", &"survey_answer"],
	"Nobody has asked you to check the stars yet.": [
		&"star_borrow", &"star_sight"],
	"Nobody has asked you to find a pod yet.": [
		&"ping_borrow", &"ping_look", &"ping_note", &"ping_post", &"ping_knob", &"ping_mark"],
	"Nobody has asked you about Ballast's log yet.": [
		&"liar_take", &"liar_read", &"liar_ask", &"liar_count", &"liar_factor"],
	"Ondine hasn't asked you yet.": [
		&"nana_call", &"nana_listen", &"nana_fix", &"nana_look", &"nana_aim", &"echo_enter", &"echo_tea", &"echo_home", &"echo_listen", &"echo_mark", &"echo_look"],
	"Nobody has asked you about the colony's address yet. Captain Quill's offer will be in your quests.": [
		&"somewhere_talk", &"somewhere_stone", &"somewhere_total"],
	"Bram has nothing on the meter yet. Sell him two drums first.": [
		&"short_hear", &"short_read"],
	"Nobody has asked for a duel yet. Bunting will ask you, some time after Otto's bench quest is done.": [
		&"loud_lend", &"loud_show", &"loud_correct", &"loud_level", &"loud_power", &"loud_crowd"],
	"Not yet. Let's take this one click at a time, and finish this step first.": [
		&"knob_start", &"knob_turn", &"knob_read", &"knob_log", &"knob_predict", &"knob_label", &"knob_choose"],
	"Requires 2 stone.": [
		&"fab_craft"],
	"Already in good shape.": [
		&"mech_repair"],
	"The station deck needs lab level 40 (the lab is level 1).": [
		&"enter_phobos_deep"],
	"The deep stores needs lab level 45 (the lab is level 1).": [
		&"enter_deimos_deep"],
	"The medium lab needs lab level 20 (the lab is level 1).": [
		&"start_lab_grow"],
	"Collect filaments from Orin's tank first.": [
		&"wrap_steering_filaments"],
	"Take the job from the notice board first.": [
		&"place_beacon"],
	"Finish drilling and cap the well first.": [
		&"barrel_setup", &"barrel_weight", &"barrel_span", &"barrel_pump", &"barrel_wait", &"barrel_drain", &"barrel_sell"],
	"Roz needs to buy the first tank.": [
		&"marmalade_next", &"marmalade_valve", &"marmalade_check", &"marmalade_trim", &"marmalade_listen", &"marmalade_seal", &"marmalade_load", &"marmalade_sell"],
	"Bram hasn’t asked about the door yet.": [
		&"door_hold", &"door_grease", &"door_wipe"],
	"Needs TRUSTED credibility.": [
		&"accept_job"],
	"BOARD: First Water. Not offered yet.\nBOARD: Read the Probe. Not offered yet.\nBOARD: First Calibration. Not offered yet.": [
		&"read_farm_board"],
	"You can't go in yet. The lamp is still out.": [
		&"burrow_probe"],
	"Read three depths at the bench first.": [
		&"burrow_bed"],
	"The beds aren't ready yet.": [
		&"burrow_settle"],
	"Nobody lives in that bay yet.": [
		&"burrow_walk"],
	"Wait for the whole line to reach its doors.": [
		&"burrow_round"],
	"No order on the board yet.": [
		&"burrow_order"],
	"The board isn't in use yet.": [
		&"burrow_sign"],
	"The Dealer Agreement is still waiting for a name.": [
		&"burrow_last"],
	"Needs Building 40 + Decorating 20.": [
		&"upgrade_house"],
	"The well gauge has to be compared with a gauge you can trust. Bram sells one, the WD-1. Until you have it, listen to the well.": [
		&"well_check"],
	"Check the gauge against the WD-1 first, at this valve setting.": [
		&"well_trim"],
	"Drill a section before you add pipe.": [
		&"well_pipe"],
	"To start a section together, one of you takes the drill and the other takes the valve.": [
		&"well_lean"],
	"ODALYS: Bring an in-service Dome pressure with a current calibration for the bed gauge.": [
		&"larder_calibrate"],
	"Calibrate all three bed instruments before release.": [
		&"larder_release"],
	"There is no wax to seal with yet. Sell Bram a marmalade drum first.": [
		&"larder_seal"],
	"Odalys has not asked for a colony yet.": [
		&"larder_crate"],
	"You're not cold enough for a heater cartridge yet.": [
		&"buy_heater"],
	"Locked. Kestrel would know who has the proof.": [
		&"open_cache"],
	"You are lab level 1. The shuttle license is Vance's exam, offered at lab level 20.": [
		&"book_shuttle", &"book_expedition", &"book_long_haul"],
	"Bulk fuel costs 270 CR; balance 0 CR.": [
		&"order_bulk_fuel"],
	"That's one moss sock. The other one must be somewhere.": [
		&"pick_sock"],
	"You LANDED! Welcome to Hullabaloo! Take your questions to Otto at the Prove-It Bench!": [
		&"hullabaloo_talk"],
}


## A joined guest with no walking pose is in their rover, so a rover at the spot reaches these.
const ROVER_REACHES: Array[StringName] = [
	&"feed_animals", &"collect_animal_gifts", &"collect_animal_find", &"weigh_animal",
	&"use_airlock", &"check_board_wheel", &"buy_scooter", &"buy_electric_scooter", &"buy_cart",
	&"buy_standard", &"buy_wide_treads", &"buy_ice_studs", &"service_wheels", &"build_ride",
	&"build_digger", &"calibrate_ride", &"calibrate_digger", &"buy_fuel_can",
	&"pump_into_tractor", &"read_farm_board", &"larder_harvest", &"larder_export", &"larder_seal",
	&"book_shuttle", &"book_expedition", &"book_long_haul"
]

const ROWS: Array[Dictionary] = [
	# Rounds and pickups that begin where the guest stands.
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"knock_start"],
		"reason": "Walk a little closer.",
		"poseless": "Walk a little closer.", "absent": "Come back to the farm."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"shape_start"],
		"reason": "Walk a little closer.",
		"poseless": "Walk a little closer.", "absent": "Come back to the farm."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"snow_start"],
		"reason": SnowPlay.NEAR,
		"poseless": SnowPlay.NEAR, "absent": SnowPlay.NEAR},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"pole_start"],
		"reason": "Walk up to the rod bench.",
		"poseless": "Walk up to the rod bench.", "absent": "Walk up to the rod bench."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"take_spare_pole"],
		"reason": "Walk up to the pole rack.",
		"poseless": "Walk up to the pole rack.", "absent": "Walk up to the pole rack."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"forage_start"],
		"reason": "Walk a little closer.",
		"poseless": "Walk over to pick it up.", "absent": "Walk over to pick it up."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"take_forage"],
		"reason": "Walk a little closer.",
		"poseless": "Walk over to pick it up.", "absent": "Walk over to pick it up."},
	{"site": "walk up", "checks": ["far", "nobody"], "args": [], "actions": [&"dig_survey_nail"],
		"reason": "Stand over the nail.",
		"poseless": "Walk over to the nail.", "absent": "Walk over to the nail."},
	{"site": "field", "checks": ["far"], "actions": {
		&"till": [FIELD], &"adjust_setpoint": [FIELD, 1], &"harvest_crop": [FIELD],
		&"plant_crop": [FIELD, "dust_turnip", 0, 0],
	}},
	{"site": "earth", "checks": ["far", "place"], "actions": {
		&"dig": [Vector3i(20, 0, 20), 0, true], &"fill": [Vector3i(20, 0, 20), 0, true],
	}},
	{"site": "build", "checks": ["far", "place"], "actions": {
		&"place_stone": [StonePieces.PAD], &"place_structure": ["fence", 0],
		&"remove_structure": ["fence"], &"move_structure": [0, "fence", 0],
		&"repair_structure": [], &"upgrade_structure": [],
	}},
	{"site": "animals", "checks": ["far", "nobody", "place"], "args": ["dome_hen"], "actions": [
		&"feed_animals", &"collect_animal_gifts", &"collect_animal_find", &"weigh_animal",
	]},
	{"site": "ore", "checks": ["far"], "actions": {
		&"mine_fissure": [&"FissureH"], &"hit_boulder": [&"RockA"],
	}},
	{"site": "airlock", "checks": ["far", "nobody"], "args": [ZonePresence.DOME], "actions": [&"use_airlock"]},
	{"site": "hygrometer", "checks": ["place"], "actions": {
		&"hygro_open": [], &"hygro_clue": ["lin"], &"hygro_check": ["30"], &"hygro_tie": ["door"],
		&"hygro_fix": ["off"], &"hygro_cause": ["high"], &"hygro_catch": ["dry"],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "TransferCase", "actions": {
		&"transfer_sign": [], &"transfer_read": ["ice"], &"transfer_call": ["in"],
		&"transfer_kettle": [], &"transfer_leave_out": [Farm.HYGROMETER_ID],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "FormC1", "actions": {
		&"credential_sponsor": [], &"credential_lock": [], &"credential_measure": [75],
		&"credential_submit": ["small"], &"credential_retake": [], &"credential_keep": [],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "OldStandards", "actions": {
		&"old_std_hear": [], &"old_std_run": ["mass", "a"], &"old_std_call": ["mass", "worn"],
		&"old_std_effect": ["light"], &"old_std_file": [],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "ChetCase", "actions": {
		&"chet_hear": [], &"chet_guess": ["can"], &"chet_name": ["times"], &"chet_use": ["both"],
		&"chet_judge": ["yes"], &"chet_measure": [], &"chet_notch": [], &"chet_lever": [],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "HutCase", "actions": {
		&"hut_start": [], &"hut_leave": [], &"hut_lever": [], &"hut_scale": ["look"], &"hut_odd": [0],
		&"hut_sum": ["scale"], &"hut_bag": [1], &"hut_fan": ["duct"], &"hut_turn": [1],
		&"hut_mark": ["top"], &"hut_door": [],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "CertaintyCase",
		"args": ["hear"], "actions": [&"certainty_step"]},
	{"site": "dome", "checks": ["place"], "dome_line": "RecoveryChain", "actions": {
		&"recal_start": [[Farm.HYGROMETER_ID]], &"recal_send": [], &"recal_ask": [], &"recal_stop": [],
		&"burrow_zone_sign": [true],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Use the hydroponic trays in the dome.", "actions": {
		&"hydro_plant": [0, "hydro_greens", 0], &"hydro_tend": [0, "top_up_solution"], &"hydro_harvest": [0],
	}},
	{"site": "dome", "checks": ["place"], "reason": Refractometer.NOT_HERE,
		"args": [0, "", "ruby", 0], "actions": [&"name_gem"]},
	{"site": "dome", "checks": ["place"], "reason": CaratBalance.NOT_HERE,
		"args": [0, "", 30, 0], "actions": [&"weigh_gem"]},
	{"site": "dome", "checks": ["place"], "reason": GemCutting.CLEAN_NOT_HERE,
		"args": [0, ""], "actions": [&"clean_gem"]},
	{"site": "dome", "checks": ["place"], "reason": GemCutting.NOT_HERE,
		"args": [0, "", "bright", 0, 100], "actions": [&"cut_gem"]},
	{"site": "dome", "checks": ["place"], "reason": Smithing.NOT_HERE, "actions": {
		&"forge_tool": ["hoe", 795, 332, 80], &"reforge_tool": [1, 795, 332, 80],
		&"give_tool": [1, "player_1"], &"scrap_tool": [1],
		&"set_gem": [1, ""], &"unset_gem": [1],
	}},
	{"site": "dome", "checks": ["place"], "reason": Smithing.CARRY_NOT_HERE, "actions": {
		&"carry_tool": [1],
	}},
	{"site": "dome", "checks": ["place"], "reason": Smithing.TEST_NOT_HERE, "actions": {
		&"test_tool": [1],
	}},
	{"site": "dome", "checks": ["place"], "reason": GemCase.NOT_HERE, "actions": {
		&"gem_case_put": [""], &"gem_case_take": ["ruby", ""],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Go to the trader in the dome.", "actions": {
		&"trade_buy": ["buy_stone", 1], &"trade_sell": ["sell_greens", 1], &"trade_barter": ["barter_ore_ice", 1],
	}},
	{"site": "dome", "checks": ["place"], "dome_line": "SpiderCare", "actions": {
		&"feed_spider": ["main"], &"fill_dishes": [],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Go to a tank in the dome to lay substrate.",
		"args": ["main", "rust_sand"], "actions": [&"lay_substrate"]},
	{"site": "dome", "checks": ["place"], "reason": HomeDecor.NOT_HERE, "actions": {
		&"buy_home_piece": ["mushroom"], &"set_home_piece": ["main", "hide", "clay_pot"],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Kestrel takes slings at the dome airlock.",
		"args": [], "actions": [&"sell_slings"]},
	{"site": "bram", "checks": ["far", "nobody", "place"], "actions": {
		&"check_board_wheel": [0], &"buy_scooter": [], &"buy_electric_scooter": [], &"buy_cart": [],
		&"buy_standard": ["gauge_blocks"], &"buy_wide_treads": [], &"buy_ice_studs": [], &"service_wheels": [],
	}},
	{"site": "bram", "checks": ["far", "nobody", "place"], "reason": "Meet me in the bay, Doc.", "actions": {
		&"build_ride": ["trail"], &"build_digger": [], &"calibrate_ride": ["trail", 90], &"calibrate_digger": [90],
	}},
	{"site": "counter", "checks": ["far", "nobody", "place"], "args": [], "actions": [&"sell_gem", &"sell_to_buyer", &"fill_gem_order"]},
	{"site": "cart", "checks": ["far", "nobody", "place"], "reason": "Stand beside your cart.",
		"args": ["cart_player_2", true], "actions": [&"drive_cart"]},
	{"site": "away", "checks": ["place"], "args": [], "actions": [&"sell_fish", &"buy_pet", &"buy_showpiece"]},
	{"site": "bench", "checks": ["far"], "reason": "Use the calibration bench in the dome.",
		"args": [Farm.HYGROMETER_ID], "actions": [&"calibrate_at_bench"]},
	{"site": "beside rover", "checks": ["far"], "reason": "Stand on foot beside the rover.",
		"args": [CoopWatch.ROVER, ""], "actions": [&"start_minigame"]},
	{"site": "bay sale", "checks": ["far", "place"], "reason": "Drive your rover into Bram's bay first.",
		"args": [], "actions": [&"sell_harvest_to_lin"]},
	{"site": "kestrel", "checks": ["place"], "reason": "Kestrel sells at the dome airlock.",
		"args": [], "actions": [&"buy_from_kestrel"]},
	{"site": "bram", "checks": ["far", "nobody", "place"], "reason": "Walk to Bram's bay or park the rover in it before buying a can.",
		"args": [-1], "actions": [&"buy_fuel_can"]},
	{"site": "pump", "checks": ["far", "nobody", "place"], "actions": {
		&"pour_into_farm_tank": [], &"pump_into_can": [true], &"prove_pump_meter": [], &"adjust_pump_meter": [],
		&"pump_into_tractor": [true],
	}},
	{"site": "rover fuel", "checks": ["far", "nobody"], "args": [], "actions": [
		&"pour_fuel", &"stow_fuel_can", &"take_fuel_can", &"dip_fuel_tank", &"calibrate_fuel_gauge",
	]},
	{"site": "area", "checks": ["far", "nobody", "place"], "closed": [&"walk_mine_node"], "actions": {
		&"walk_mine_node": ["nodes"], &"mine_start": ["nodes"], &"loot_walk_cache": ["caches"], &"pull_walk_lever": ["levers"],
		&"turn_walk_valve": ["valves"], &"step_walk_plate": ["plates"], &"pull_walk_switch": ["pair_switches"],
		&"use_walk_piece": ["pieces"], &"throw_walk_breaker": ["breakers"], &"enter_walk_keypad": ["keypads"],
		&"pry_walk_bulkhead": ["bulkheads"], &"read_walk_log": ["logs"], &"use_walk_aid": ["refills"], &"lay_brick": ["tower"],
		&"paint_boots": ["sage"], &"build_brick_piece": ["bench"],
	}},
	{"site": "tunnel lift", "checks": ["place"], "actions": {
		&"repair_lift": [], &"use_lift": [0], &"change_depth": [1],
	}},

	{"site": "river pump", "checks": ["far", "nobody"], "spot": RiverPump.PUMP_AT, "actions": {
		&"river_power": [true], &"river_speed": [13], &"river_listen": [],
		&"river_test": ["before", 75], &"river_trim": ["before"],
	}},
	{"site": "river pump", "checks": ["far", "nobody"], "spot": RiverPump.METER_AT, "actions": {
		&"river_prove": [60.0], &"river_set_meter": [],
	}},
	{"site": "water plant", "checks": ["far", "nobody"], "spot": WaterPlant.FILTER_AT, "args": [], "actions": [
		&"plant_filter_check", &"plant_filter_service",
	]},
	{"site": "water plant", "checks": ["far", "nobody"], "spot": WaterPlant.PANEL_AT, "actions": {
		&"plant_feed": [4], &"plant_set_range": [100], &"plant_balance": [],
	}},
	{"site": "water plant", "checks": ["far", "nobody"], "spot": WaterPlant.TANK_AT, "actions": {
		&"plant_dip": [], &"plant_zero_level": [], &"plant_deliver": ["farm", 1],
	}},
	{"site": "claim", "checks": ["far", "nobody"], "spot": ClaimCase.PUDDLE_AT, "args": [], "actions": [&"claim_scoop"]},
	{"site": "claim", "checks": ["far", "nobody"], "spot": ClaimCase.BOARD_AT, "actions": {
		&"claim_hook": ["empty"], &"claim_weigh": [0],
	}},
	{"site": "away", "checks": ["place"], "args": [], "actions": [
		&"survey_sight", &"survey_look", &"survey_dig",
	]},
	{"site": "away", "checks": ["place"], "actions": {
		&"survey_leave_out": [0, true], &"survey_answer": ["offset"],
	}},
	{"site": "away", "checks": ["place"], "args": [], "actions": [
		&"star_borrow", &"ping_borrow", &"ping_look", &"ping_note", &"liar_take", &"liar_read",
		&"liar_ask", &"nana_call", &"nana_listen", &"nana_fix", &"nana_look",
		&"somewhere_talk", &"somewhere_stone", &"short_hear", &"short_read",
	]},
	{"site": "away", "checks": ["place"], "actions": {
		&"ping_post": [0], &"ping_knob": [0.0], &"ping_mark": [0.0, 0.0],
		&"liar_count": [1], &"liar_factor": [1.0], &"nana_aim": [0, 0],
		&"somewhere_total": [1.0],
	}},
	{"site": "hullabaloo", "checks": ["place"], "actions": {
		&"loud_lend": [], &"loud_show": [], &"knob_start": [], &"knob_turn": [],
		&"loud_correct": [0.0], &"loud_level": [0.0], &"loud_power": [0], &"loud_crowd": [0.0],
		&"knob_read": [0], &"knob_log": [0], &"knob_predict": [0.0], &"knob_label": [0.0],
	}},
	{"site": "away", "checks": ["place"], "args": [], "actions": [
		&"echo_enter", &"cupboard_enter", &"white_walk_enter", &"nought_enter", &"circus_enter",
		&"echo_tea", &"echo_home",
	]},
	{"site": "away", "checks": ["place"], "actions": {
		&"echo_listen": [0], &"echo_mark": [0, 0], &"echo_look": [0], &"umbra_ride": [0], &"pick_sock": [0],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Use the fabrication bench in the dome.", "actions": {
		&"fab_craft": ["service_bracket"], &"mech_repair": ["rover", Farm.ROVER],
	}},
	{"site": "dome", "checks": ["place"], "reason": "Go to the pairing tank in the dome.",
		"args": ["main", 24.0, 70.0], "actions": [&"start_pairing"]},
	{"site": "moon deck", "checks": ["place"], "actions": {
		&"enter_phobos_deep": [Shuttle.PHOBOS, "Station deck 1 is on Phobos."],
		&"wipe_phobos_dust": [Shuttle.PHOBOS, "The wipe stop is on Phobos."],
		&"enter_deimos_deep": [Shuttle.DEIMOS, "Deep stores is on Deimos."],
		&"wipe_deimos_dust": [Shuttle.DEIMOS, "The wipe stop is on Deimos."],
	}},
	{"site": "on foot", "checks": ["place"], "args": [true], "actions": [
		&"move_rover", &"move_rover_aquifer", &"move_rover_mine", &"move_rover_ice",
		&"move_rover_valles", &"move_rover_olympus", &"move_rover_polar",
	]},
	{"site": "on foot", "checks": ["place"], "args": [], "actions": [
		&"survey_ore", &"start_lab_grow", &"wrap_steering_filaments", &"zero_steering", &"wrap_rover_pack",
	]},

	{"site": "tube walker", "checks": ["place"], "actions": {
		&"take_find": [], &"take_find_result": [], &"place_beacon": ["spot_west"],
		&"clear_loose_basalt": [], &"enter_vent": [], &"set_rover_lights": [true],
		&"leave_zone": [], &"buy_camp_supplies": [], &"catch_sentinel": [70.0],
		&"catch_vent_spider": [20.0],
	}},
	{"site": "away", "checks": ["place"], "actions": {
		&"barrel_setup": [], &"barrel_weight": [true, -1.0, 0, false, false],
		&"barrel_span": [1, -1.0, 0, false, false], &"barrel_pump": [true, -1.0, 0, false, false],
		&"barrel_wait": [], &"barrel_drain": [-1.0, 0, false, false], &"barrel_sell": [-1.0, 0, false, false],
	}},
	{"site": "away", "checks": ["place"], "actions": {
		&"marmalade_next": [], &"marmalade_valve": [1, -1, 0], &"marmalade_check": [-1, 0],
		&"marmalade_trim": [-1, 0], &"marmalade_listen": [-1, 0],
		&"marmalade_seal": [-1, -1.0, 0, false, false], &"marmalade_load": [-1], &"marmalade_sell": [-1, ""],
	}},
	{"site": "away", "checks": ["place"], "actions": {
		&"door_hold": [1.0, -1], &"door_grease": [-1], &"door_wipe": [-1],
	}},
	{"site": "away", "checks": ["place"], "args": [], "actions": [
		&"claim_survey",
	]},
	{"site": "job board", "checks": ["far"], "args": [0, "contract-test"], "actions": [&"accept_job"]},
	{"site": "basket", "checks": ["far", "nobody", "place"], "args": [0, 0, ""], "actions": [&"put_in_basket"]},

	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/mug_trays.gd"), "later": MugCall.LATER,
		"start": &"mug_start", "turns": "_mug_turns", "actions": {&"mug_start": [], &"mug_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/egg_runs.gd"), "later": EggRoll.LATER,
		"start": &"egg_start", "turns": "_egg_turns", "actions": {&"egg_start": [], &"egg_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/core_halves.gd"), "later": CoreRoll.LATER,
		"start": &"core_start", "turns": "_core_turns", "actions": {&"core_start": [], &"core_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/frost_zippers.gd"), "later": FrostPeel.LATER,
		"start": &"frost_start", "turns": "_frost_turns", "actions": {&"frost_start": [], &"frost_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/asterisk_says.gd"), "later": GoatSteps.LATER,
		"start": &"asterisk_start", "turns": "_asterisk_turns", "actions": {&"asterisk_start": [], &"asterisk_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/lins_display.gd"), "later": VegBasket.LATER,
		"start": &"display_start", "turns": "_display_turns", "actions": {&"display_start": [], &"display_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/grit_sieve.gd"), "later": SieveRound.LATER,
		"start": &"grit_start", "turns": "_grit_turns", "actions": {&"grit_start": [], &"grit_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/say_again_chet.gd"), "later": RadioTuning.LATER,
		"start": &"radio_start", "turns": "_radio_turns", "actions": {&"radio_start": [], &"radio_finish": [0, 0, 0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/rabbit_crossing.gd"), "later": RabbitBridges.LATER,
		"start": &"rabbit_start", "turns": "_rabbit_turns", "actions": {&"rabbit_start": [], &"rabbit_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/tortoise_spots.gd"), "later": TortoiseSun.LATER,
		"start": &"tortoise_start", "turns": "_tortoise_turns", "actions": {&"tortoise_start": [], &"tortoise_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/dew_trays.gd"), "later": DewTilt.LATER,
		"start": &"dew_start", "turns": "_dew_turns", "actions": {&"dew_start": [], &"dew_finish": [""]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/pollen_puffs.gd"), "later": PollenPuffs.OVER,
		"start": &"pollen_start", "turns": "_pollen_turns", "actions": {&"pollen_start": [], &"pollen_finish": [0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/wash_line.gd"), "later": WashLine.LATER,
		"start": &"wash_start", "turns": "_wash_turns", "actions": {&"wash_start": [], &"wash_finish": [0, 0]}},
	{"site": "round", "checks": ["far", "nobody", "place"], "spots": preload("res://scripts/world/puff_boat.gd"), "later": PuffRun.LATER,
		"start": &"puff_start", "turns": "_puff_turns", "actions": {&"puff_start": [], &"puff_finish": [[]]}},
	{"site": "notice board", "checks": ["far", "nobody", "place"], "args": [], "actions": [&"read_farm_board"]},
	{"site": "burrow room", "checks": ["far", "nobody", "place"], "station": "bench", "actions": {
		&"burrow_probe": ["bury", 0, 10, 0],
	}},
	{"site": "burrow room", "checks": ["far", "nobody", "place"], "station": "bays", "actions": {
		&"burrow_bed": ["curlyhair", 5, 0, 24], &"burrow_settle": ["curlyhair", 3],
		&"burrow_walk": ["curlyhair", false], &"burrow_round": ["curlyhair", 0, 0],
	}},
	{"site": "burrow room", "checks": ["far", "nobody", "place"], "station": "cards", "actions": {
		&"burrow_order": [1, "curlyhair"], &"burrow_sign": [2],
	}},
	{"site": "burrow room", "checks": ["far", "nobody", "place"], "station": "chairs",
		"args": [], "actions": [&"burrow_last"]},
	{"site": "lab visit", "checks": ["far", "nobody", "place"],
		"args": ["take", 1, 0, "left"], "actions": [&"lab_visit_step"]},
	{"site": "side card", "checks": ["far", "nobody", "place"], "actions": {
		&"side_step": ["talk"], &"side_read": [0], &"side_answer": [1.0], &"side_choose": ["four"],
	}},
	{"site": "groundfall", "checks": ["far", "nobody"], "spot": GroundfallCase.HATCH_AT, "actions": {
		&"groundfall_step": ["meet", 0], &"groundfall_answer": ["fit", "gain", 0, 4],
	}},
	{"site": "house", "checks": ["place"], "reason": "Go to your house in the dome to do that.", "actions": {
		&"buy_decor": ["decor_shop_chair"], &"place_decor": ["decor_shop_chair", Vector3i.ZERO, 0],
		&"move_decor": [Vector3i.ZERO, Vector3i(1, 0, 0), 0, "decor_shop_chair"],
		&"remove_decor": [Vector3i.ZERO, "decor_shop_chair"], &"upgrade_house": [1],
		&"buy_house_room": ["sun_room"],
	}},
	{"site": "bath", "checks": ["nobody", "place"], "args": [], "actions": [&"bath_start"]},
	{"site": "curio", "checks": ["place"], "actions": {
		&"hullabaloo_talk": ["bunting"],
	}},
	{"site": "hullabaloo", "checks": ["place"], "args": ["plain", ""], "actions": [&"knob_choose"]},
	{"site": "away", "checks": ["place"], "actions": {
		&"burrow_step": ["enter"], &"star_sight": ["left"],
	}},
	{"site": "house call", "checks": ["far", "nobody"], "actions": {
		&"house_call_step": ["open", 0], &"house_call_write": [1.0, -1.0, 0],
	}},
	{"site": "project board", "checks": ["far", "nobody", "place"], "actions": {
		&"start_station_project": ["footbridge"],
		&"bring_station_project": ["footbridge", 0, "stone", 0],
	}},
	{"site": "project place", "checks": ["far", "nobody", "place"], "actions": {
		&"hold_station_project": ["footbridge", 0],
		&"visit_station_project": ["footbridge", 7],
	}},
	{"site": "well", "checks": ["far", "nobody"], "actions": {
		&"well_bolt": [], &"well_check": [], &"well_trim": [], &"well_valve": [1],
		&"well_listen": [false], &"well_push": [-1, -1, -1, false], &"well_pipe": [],
		&"well_reset": [-1, -1, -1], &"well_station": ["drill"], &"well_lean": [-1, -1, -1], &"well_setup": [],
	}},
	{"site": "larder deck", "checks": ["place"], "wing": false, "actions": {
		&"larder_dock": [], &"larder_wing_presence": [true],
	}},
	{"site": "larder deck", "checks": ["place"], "wing": true, "actions": {
		&"larder_calibrate": ["gauge"], &"larder_release": [],
	}},
	{"site": "larder pad", "checks": ["far", "nobody", "place"], "actions": {
		&"larder_harvest": [], &"larder_export": [], &"larder_seal": ["clear", "untouched"],
	}},
	{"site": "larder crate", "checks": ["place"], "args": [], "actions": [&"larder_crate"]},
	{"site": "zone shop", "checks": ["place"], "place": IceDepth.ZONE,
		"args": [], "actions": [&"buy_heater", &"open_test_pod"]},
	{"site": "zone shop", "checks": ["place"], "place": MineDepth.ZONE,
		"args": [], "actions": [&"buy_mine_fan", &"buy_mine_props"]},
	{"site": "zone shop", "checks": ["place"], "place": AquiferDepth.ZONE,
		"args": [], "actions": [&"buy_pump"]},
	{"site": "place only", "checks": ["place"], "place": Shuttle.DEIMOS,
		"reason": "The smuggler cache is on Deimos.", "args": [], "actions": [&"open_cache"]},
	{"site": "place only", "checks": ["place"], "place": ZonePresence.FARM,
		"reason": "The soil probe is on the farm.", "args": [], "actions": [&"read_probe"]},
	{"site": "place only", "checks": ["place"], "place": Shuttle.PHOBOS,
		"reason": "The old station log is on Phobos.", "args": [], "actions": [&"read_station_log"]},
	{"site": "phobos find", "checks": ["far", "nobody", "place"], "args": [], "actions": [&"take_phobos_find"]},
	{"site": "moon animal", "checks": ["place"], "args": [], "actions": [&"meet_moon_animal"]},
	{"site": "drifting lump", "checks": ["place"], "args": [], "actions": [&"grab_drifter"]},
	{"site": "moon play", "checks": ["far", "nobody", "place"], "args": [], "actions": [&"land_long_jump", &"sit_seesaw", &"push_seesaw"]},
	{"site": "rover boarding", "checks": ["far"], "actions": {
		&"get_out_of_rover": [2.0, 0.0], &"get_into_rover": [], &"ride_rover": [Farm.ROVER],
		&"hop_off_rover": [2.0, 0.0],
	}},

	{"site": "shuttle terminal", "checks": ["far", "nobody", "place"], "actions": {
		&"book_shuttle": [Shuttle.PHOBOS, [GUEST]], &"book_expedition": [Shuttle.DEIMOS, [GUEST]],
		&"book_long_haul": [BeltDepth.ZONE, [GUEST]],
	}},
	{"site": "fuel order", "checks": ["place"], "args": [], "actions": [&"order_bulk_fuel"]},

]

const ANYWHERE: Array[Dictionary] = [
	{"reason": "Cancel your own round or put away your own gear.", "actions": [
		&"stop_pitch", &"pole_cancel", &"snow_cancel", &"mug_cancel", &"egg_cancel", &"core_cancel",
		&"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel",
		&"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel",
		&"wash_cancel", &"wobble_cancel", &"puff_cancel", &"knock_cancel", &"shape_cancel",
		&"forage_cancel", &"tame_cancel", &"mine_cancel", &"marble_cancel", &"cave_core_cancel",
		&"cave_frost_cancel", &"cave_sieve_cancel", &"cook_cancel", &"fish_cancel", &"stop_kite",
	]},
	{"reason": "Choose a loadout, a pet setting, or a skill from a menu.", "actions": [
		&"set_loadout", &"wear_finish", &"set_poncho", &"set_hero", &"set_lab_coat_color", &"set_active_pet", &"set_pet_help",
		&"take_skill_step", &"return_skill_step", &"spend_xp_certificate",
	]},
	{"reason": "Call for recovery from anywhere on your current long haul.", "actions": [&"call_recovery_flight"]},
	{"reason": "Clear your own hatch, ride or bed state when leaving it.", "actions": [
		&"leave_deimos_deep", &"leave_phobos_deep", &"get_up", &"leave_seesaw",
	]},
	{"reason": "Record a menu being seen or a dialogue UI being closed.", "actions": [
		&"tractor_inventory_opened", &"npc_offer_seen",
	]},
	{"reason": "Manage farm orders, lab space and robot cards through panels.", "actions": [
		&"book_lab_sitter", &"cancel_lab_sitter", &"fit_lab_area", &"clear_lab_area",
		&"add_robot_calibrate_card", &"add_robot_card", &"add_robot_collect_card", &"remove_robot_card",
		&"set_robot_card_signing", &"set_robot_cosmetic",
	]},
	{"reason": "Choose equipment and personal finishes from a menu.", "actions": [
		&"buy_finish", &"pole_color",
	]},
]

# Left open on purpose: the host answers whether or not it can draw the walker, who
# drops out after a moment of silence (test_moon_rooms).
const KNOWN_GAPS: Array[Dictionary] = [
	{"action": &"open_deimos_crate", "check": "nobody", "reason": "A guest with deck presence and no walking pose can open a Deep stores crate."},
]

const NOT_PROVEN: Array[Dictionary] = [
	{"reason": "Start or act where the guest stands, at a spot or with gear no fixture sets up yet.", "actions": [
		&"wobble_start", &"tame_start", &"marble_start", &"cave_core_start", &"cave_frost_start",
		&"cave_sieve_start", &"cook_start", &"take_flat_stone", &"read_bottle", &"stamp_castle",
		&"swing_shoe", &"pitch_shoe", &"gnat_jar", &"start_kite", &"fetch_throw", &"shape_quick", &"mend_crockery",
		&"mend_lamps", &"chart_echo", &"climb_slab", &"meet_animal", &"play_it_back", &"take_hullabaloo_find",
	]},
	{"reason": "A later move: needs a turn, line, kite or held thing already in play.", "actions": [
		&"skip_stone", &"fetch_catch", &"let_gnats_go", &"steer_kite", &"land_kite", &"snow_finish",
		&"snow_remove", &"pollen_step", &"bath_rub", &"wobble_step", &"wobble_help", &"bath_finish",
		&"wobble_finish", &"knock_finish", &"shape_finish", &"puff_sail", &"puff_help", &"forage_finish",
		&"tame_step", &"tame_finish", &"mine_finish", &"marble_finish", &"cave_core_finish", &"cave_frost_finish",
		&"cave_sieve_finish", &"pole_finish", &"fish_bite", &"fish_reel", &"cook_finish",
	]},
	{"reason": "Need the quest open at the right step and its actor or object set up.", "actions": [
		&"solve_false_weight", &"open_stray_case", &"patch_suit", &"breakfast_talk", &"breakfast_read",
		&"breakfast_answer", &"second_meet", &"second_ask", &"second_answer", &"star_answer", &"star_picture",
		&"liar_choose", &"nana_choose", &"somewhere_collect", &"somewhere_improve", &"somewhere_choose",
		&"claim_plant", &"claim_pull", &"downstream_talk", &"downstream_water", &"downstream_old_one", &"pucker_do",
		&"coffee_shift", &"coffee_take_order", &"coffee_serve", &"coffee_buy", &"short_weigh", &"short_name",
		&"short_settle", &"sticks_step", &"read_dial", &"ring_step", &"ring_answer", &"bridge_step",
		&"bridge_answer", &"bridge_choose", &"vote_step", &"vote_choose", &"quiet_step", &"quiet_answer",
		&"elevator_call", &"elevator_go", &"elevator_read", &"elevator_answer", &"elevator_look", &"elevator_weigh",
		&"elevator_leave", &"elevator_match", &"elevator_tape", &"elevator_do", &"elevator_doze", &"umbra_view",
		&"umbra_set", &"umbra_do", &"umbra_answer", &"umbra_match", &"umbra_now", &"umbra_staff", &"umbra_dark",
		&"walk_in_step", &"on_behalf_step", &"maybe_open", &"maybe_hear", &"maybe_hold_bench", &"maybe_read",
		&"maybe_compare", &"maybe_name_cause", &"maybe_fix", &"maybe_tea", &"maybe_sign_out", &"line_measure",
		&"line_plan", &"line_name", &"give_to_station", &"put_in_moon_jar", &"take_from_moon_jar", &"sign_moon",
		&"book_own_moon", &"plant_moon_flag", &"test_curio", &"hullabaloo_take", &"hullabaloo_test",
	]},
	{"reason": "Need a live trip with the appropriate rover, landing, deck, or daily find.", "actions": [
		&"walk_tubes", &"fast_travel", &"go_to_bed", &"place_marker", &"read_cave_probe", &"send_ice_core",
		&"shore_room", &"unload_mine_cart", &"clear_bad_air", &"make_charge_safe", &"shut_valve", &"shuttle_home",
		&"take_belt_find", &"take_moon_find", &"take_prestige_spider", &"take_prestige_cell", &"change_belt_depth",
		&"miss_belt_catch", &"fetch_floater", &"buy_zone_gear", &"use_pump", &"catch_belt_spider",
		&"weigh_belt_sample", &"log_dose_badge",
	]},
	{"reason": "Need the NPC, offer, or buyer open for this guest.", "actions": [
		&"buy_kestrel_spider", &"give_dish",
		 &"npc_conversation", &"npc_prompt", &"talk_to_npc", &"npc_choose", &"npc_joke",
		&"npc_gift", &"npc_show", &"accept_mood_quest", &"decline_mood_quest",
	]},
	{"reason": "Need the vehicle, workshop job, or instrument in the right state.", "actions": [
		&"borrow_tractor",
		&"overhaul_unit", &"setup_tractor", &"overhaul_tractor", &"setup_robot", &"overhaul_robot",
		&"tractor_pick_up", &"tractor_fit", &"answer_jig_proposal", &"ask_master_audit", &"build_block_stack",
		&"build_robot", &"check_rover_battery", &"check_with_block", &"collect_enclosure_spool", &"collect_spool",
		&"complete_job", &"release_robot", &"send_to_oirm", &"send_with_chet", &"set_interlock_override",
		&"set_rover_route", &"slot_spool_into_relay",
	]},
	{"reason": "The location rule or a valid target still needs to be established.", "actions": [
		&"ask_pet_help", &"buy_substrate", &"set_tag_out", &"mount_trophy", &"display_dish_at", &"mech_upgrade",
		&"cook_dish", &"experiment_dish", &"eat_dish", &"catch_stray", &"report_place", &"skip_first", &"drop_item",
	]},
]


func _make() -> Commands:
	var commands := Commands.new()
	var farm := Farm.new()
	var walkers := Walkers.new()
	var session := Session.new()
	var rovers := Rovers.new()
	farm.local_player_id = "player_1"
	farm.set_world_seed(SEED)
	farm.build_registry()
	farm.ensure_player_rover(GUEST)
	farm.guest_ids["contract-guest".sha256_text()] = GUEST
	farm.walkers_node = walkers
	session.players.assign(["player_1", GUEST])
	walkers.farm = farm
	walkers.session = session
	rovers.session = session
	rovers.farm = farm
	walkers.rovers = rovers
	farm.rovers_node = rovers
	commands.rovers = rovers
	commands.state = farm
	commands.walkers = walkers
	commands.session = session
	_park(farm, GUEST, FAR)
	return commands


func _free(commands: Commands) -> void:
	commands.walkers.free()
	commands.rovers.free()
	commands.session.free()
	commands.state.free()
	commands.free()


func _park(farm: Node, player: String, at: Vector3) -> void:
	farm.rover_transforms[farm.rover_for(player)] = Transform3D(Basis.IDENTITY, at)


func _saved(farm: Node) -> Dictionary:
	return farm.saved_to_dict(farm.SAVED_FIELDS + farm.SAVED_LATER).duplicate(true)


func _names(row: Dictionary) -> Array:
	var actions: Variant = row.actions
	return actions.keys() if actions is Dictionary else actions


func test_every_command_has_one_row() -> String:
	var seen: Dictionary = {}
	var errors: PackedStringArray = []
	for row: Dictionary in ROWS + ANYWHERE + NOT_PROVEN:
		for action: StringName in _names(row):
			if seen.has(action):
				errors.append("%s is in two rows." % action)
			seen[action] = true
	for gap: Dictionary in KNOWN_GAPS:
		var action: StringName = gap.action
		if seen.has(action):
			errors.append("%s is in two rows." % action)
		seen[action] = true
	for action: StringName in Commands.ACTIONS:
		if not seen.has(action):
			errors.append("%s has no row." % action)
	for action: StringName in seen:
		if action not in Commands.ACTIONS:
			errors.append("%s is no longer a command." % action)
	return "\n".join(errors)


func _at(cell: Vector3i) -> Vector3:
	return (Vector3(cell) + Vector3(0.5, 0.0, 0.5)) * Terrain.CELL_M


func _open_build_cell(farm: Node) -> Vector3i:
	for x: int in range(-30, 30, 3):
		for z: int in range(-30, 30, 3):
			var cell := Vector2i(x, z)
			var next := cell + Vector2i.ONE
			if Structures.problem(cell, "fence", 0, {}, {}, [], farm.dug, SEED, [], 99) == "" \
					and Structures.problem(next, "fence", 0, {}, {}, [], farm.dug, SEED, [], 99) == "":
				return Vector3i(x, 0, z)
	return Vector3i(999, 0, 999)


func _fixture(commands: Commands, row: Dictionary, action: StringName, check: String) -> Dictionary:
	var farm: Node = commands.state
	var args: Array = row.actions[action].duplicate() if row.actions is Dictionary else row.args.duplicate()
	var near := Vector3.ZERO
	var area: Dictionary = {}
	var correct_place: String = ZonePresence.FARM
	var reason: String = row.get("reason", FarmCommands.FAR_REFUSAL)
	match row.site:
		"field":
			near = _at(FIELD)
			if action != &"till":
				farm.till(FIELD, GUEST)
				if action != &"plant_crop":
					farm.plant_crop(FIELD, "dust_turnip", 0, GUEST)
					if not farm.plantings.has(FIELD):
						return {}
					farm.plantings[FIELD]["days_grown"] = 100.0
				else:
					args[3] = farm.seed_cost("dust_turnip")
		"earth":
			farm.diggers[GUEST] = 0
			near = _at(args[0])
			if action == &"fill":
				farm._dig(args[0], GUEST, false)
		"build":
			var cell := _open_build_cell(farm)
			if cell == Vector3i(999, 0, 999):
				return {}
			near = _at(cell + Vector3i(3, 0, 0))
			farm.stone = 99
			farm.credits = 999
			if action not in [&"place_stone", &"place_structure"]:
				farm.structures[Vector2i(cell.x, cell.z)] = {"kind": "fence", "rot": 0, "wear": 5, "day_built": 0}
			if action == &"remove_structure":
				args.push_front(cell)
			elif action == &"move_structure":
				args.push_front(cell + Vector3i(1, 0, 1))
			args.push_front(cell)
		"animals":
			var group: String = args[0]
			if not farm.animal_group_exists(group):
				return {}
			var home: String = farm.animal_group(group).home_kind
			near = WildAnimals.HOME_SPOTS[home]
			if action == &"collect_animal_find":
				near += WildAnimals.FIND_OFFSETS[home]
			farm.feed_bin["bran"] = 1
			farm.animal_groups[group] = {"trust": 4, "gifts": 1, "find_pending": true, "fed_today": false}
			reason = "Move closer to the animals."
		"ore":
			var spot: Vector2 = OreFissure.SPOTS[Farm.FISSURES.find(args[0])] if action == &"mine_fissure" \
					else FarmBoulders.position_of(args[0], SEED)
			near = Vector3(spot.x, 0.0, spot.y)
		"airlock":
			var door: Vector2 = farm.dome_door_spot()
			near = Vector3(door.x, 0, door.y)
			reason = PlaceBearing.line("Dome door", Vector2(FAR.x, FAR.z), door)
		"hygrometer":
			_hygrometer(farm, action)
			reason = HygrometerCase.line("not_here")
		"dome":
			reason = _dome_reason(row, reason)
			if action == &"trade_sell":
				farm.walk_collectibles["hydro_greens"] = 1
				reason += " " + TradeRules.sell_quote(farm, args[0], GUEST)
		"bram":
			near = BramBay.pose().origin
			reason = row.get("reason", "Walk to Bram or park your rover in his bay.")
		"pump":
			near = FarmFuel.PUMP_SPOT
			reason = "Stand on foot beside the pump."
			if action == &"pump_into_tractor":
				args.push_front(farm.rover_for(GUEST))
				reason = "Park the tractor beside the pump."
		"rover fuel":
			near = Vector3.ZERO
			args.append(farm.rover_for(GUEST))
			_park(farm, GUEST, near)
			commands.walkers.stand(GUEST, FAR, 0)
			reason = "Stand on foot beside the rover."
		"area":
			if check == "closed":
				var gallery := WalkArea.get_area(LowerGallery.ID)
				var node := gallery.node_in("ripple_stone")
				area = {"args": [gallery.id, node.id], "near": gallery.cell_to_world(node.cell), "id": gallery.id}
			else:
				area = _area_target(farm, action, args[0])
			if area.is_empty():
				return {}
			args = area.args
			near = area.near
			reason = "Too far."
		"well":
			farm.claim_secret = ClaimCase.draw_secret(SEED)
			var seam: Array = farm.claim_secret.seams[0]
			farm.claim_state.stake = {"good": true, "seam": seam.duplicate()}
			farm.well_secret = {"offset": 18.0}
			near = Vector3(seam[0], 0, seam[1])
			if action != &"well_setup":
				commands.walkers.stand(GUEST, near, 0)
				if not farm.well_setup(GUEST).get("ok", false):
					return {}
				var site: Array = farm.well_state.site
				near = Vector3(site[0], 0, site[1])
				if action != &"well_bolt":
					farm.well_state.stage = "bolted"
			commands.walkers.stand(GUEST, FAR, 0)
			reason = WellRig.line("too_far")
		"house call":
			HouseCall.start(farm, "river_intake", 0)
			var stand: Vector2 = HouseCall.spot(HouseCall.row("river_intake"))
			near = Vector3(stand.x, 0.0, stand.y)
			if action == &"house_call_step":
				args = ["open", HouseCall.seen_of(farm)]
			else:
				commands.walkers.stand(GUEST, near, 0)
				var opened: Dictionary = farm.house_call_step("open", HouseCall.seen_of(farm), GUEST)
				if not opened.ok:
					return {}
				farm.house_call_still_at = 0
				args = [float(farm.house_call_step("look", 0, GUEST).shows), -1.0, int(opened.seen)]
			commands.walkers.stand(GUEST, FAR, 0)
			reason = HouseCall.line("too_far")
		"project board", "project place":
			var finished: bool = action == &"visit_station_project"
			if action != &"start_station_project":
				farm.station_projects = StationProjects.fresh()
				if finished:
					farm.station_projects.done["footbridge"] = 1
					args[1] = GameClock.get_day_index()
				else:
					farm.station_projects.open = "footbridge"
			if action == &"bring_station_project":
				farm.stone = 5
			elif action == &"hold_station_project":
				for need: Dictionary in StationProjects.needs("footbridge", 0):
					farm.station_projects.brought[need.item] = int(need.n)
			var place: Vector2 = StationProjects.board_at() if row.site == "project board" else StationProjects.site_at("footbridge", finished)
			near = Vector3(place.x, 0.0, place.y)
			reason = StationProjects.word("far_board" if row.site == "project board" else "far_site")
		"river pump", "water plant", "claim", "groundfall":
			var spot: Vector2 = row.spot
			near = Vector3(spot.x, 0.0, spot.y)
			commands.walkers.stand(GUEST, FAR, 0)
			if row.site == "claim":
				farm.claim_state.met = true
				farm.claim_state.scooped = action != &"claim_scoop"
				if action == &"claim_weigh":
					farm.claim_state.hook.assign(ClaimCase.HOOKS)
					farm.claim_state.readings = {"empty": 0.0, "full": 8.0}
			elif row.site == "groundfall":
				farm.quest_state[GroundfallCase.QUEST] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
				if action == &"groundfall_answer":
					farm.groundfall_state = {"step": 4, "reads": ["shelter", "zero", "span"], "air": 0, "why": false, "day": -1}
			else:
				farm.river_secret = RiverPump.draw_secret(SEED)
				RiverPump.wake(farm)
			reason = _foot_reason(row.site, "too_far")
		"hullabaloo":
			correct_place = Shuttle.HULLABALOO
			reason = "Returns Mountain and the Prove-It Bench are on Hullabaloo."
		"tube walker":
			var target := _tube_target(farm, action, args)
			if target.is_empty():
				return {}
			args = target.args
			near = target.near
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_depth = target.depth
			correct_place = ZoneDepth.ZONE
			_tube_pose(commands, target.depth + 1, near)
			reason = "On foot. Get in the rover first."
		"job board":
			var offers: Array[Dictionary] = farm._job_templates()
			if offers.is_empty():
				return {}
			farm.job_board.append(offers[0].duplicate(true))
			args[1] = offers[0].id
			near = BramBay.pose() * BramBay.BOARD
			commands.walkers.stand(GUEST, FAR, 0)
			reason = "On foot. Walk to the job board first."
		"basket":
			farm.basket_state = {"first": 0, "n": 0, "filled": 0, "note": 0, "rows": [LinBasket._row("crop", "dust_turnip", 2)],
				"next": {"note": 1, "rows": [LinBasket._row("crop", "lensberry", 2)]}}
			farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
			args[2] = LinBasket.offer(farm, GUEST, 0).seen
			near = BramBay.pose() * BramBay.BASKET
			commands.walkers.stand(GUEST, FAR, 0)
			reason = "Walk to Lin's basket by Bram's stall first."
		"notice board":
			near = NoticeBoard.FARM_POSITION
			commands.walkers.stand(GUEST, FAR, 0)
			reason = "Walk up to the farm notice board."
		"burrow room":
			farm.burrow_end_state = BurrowCase.clean()
			var room := WalkArea.get_area(BurrowEnd.ID)
			near = room.cell_to_world(BurrowEnd.CELLS[row.station])
			_area_pose(commands, BurrowEnd.ID, room.cell_to_world(room.spawn_cell))
			reason = BurrowCase.line("too_far_" + row.station)
		"lab visit":
			farm.lab_visits = LabVisits.begin(20)
			farm.lab_visits.open = {"place": BurrowEnd.ID, "n": 1, "day": 0, "hold": {"left": "", "right": ""},
				"marks": ["", "", "", "", "", "", "", ""], "pair": "", "signed": [], "rev": 0}
			var hall := WalkArea.get_area(BurrowEnd.ID)
			near = hall.cell_to_world(BurrowEnd.CELLS.back_room)
			_area_pose(commands, BurrowEnd.ID, hall.cell_to_world(hall.spawn_cell))
			reason = LabVisits.line("too_far")
		"side card":
			args.push_front(FizzSurvey.ID)
			correct_place = Shuttle.HULLABALOO
			var state: Dictionary = farm.side_state[FizzSurvey.ID]
			state.stage = {&"side_step": "", &"side_read": "asked", &"side_answer": "asked", &"side_choose": "judged"}[action]
			state.found = 1
			farm.quest_state[FizzSurvey.ID] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
			farm.quest_state[GoatPrint.ID] = {"done": 0}
			var spot: Vector2 = TownRounds.pose(Hullabaloo.OTTO, GameClock.elapsed_days).at if action == &"side_step" else FizzSurvey.WALL
			near = HullabalooTown.spot(spot)
			farm.player_places[GUEST] = [correct_place, 0]
			_moon_pose(commands, correct_place, FAR)
			reason = SideCase.words("refused")
		"house":
			correct_place = ZonePresence.DOME
			farm.credits = 10000
			farm.decor_found["decor_shop_chair"] = 1
			if action in [&"move_decor", &"remove_decor"]:
				if farm.place_decor("decor_shop_chair", Vector3i.ZERO, 0, GUEST) != "":
					return {}
		"bath":
			correct_place = ZonePresence.DOME
			args.assign([GameClock.get_day_index(), MinigameSettings.Mode.OFF])
			farm.player_places[GUEST] = [correct_place, 0]
			reason = BotBath.LATER
		"curio":
			correct_place = Shuttle.HULLABALOO
			reason = CurioCase.line("not_here")
		"larder deck":
			correct_place = Shuttle.PHOBOS
			farm.player_places[GUEST] = [correct_place, 0]
			farm.quest_state[Farm.QUEST_LARDER] = {"accepted": 0, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
			farm.larder_state.crate = "at_dock" if row.wing else "sealed"
			farm.larder_state.crate_count = Farm.LARDER_COLONY_SIZE
			if row.wing:
				farm._on_phobos_deck[GUEST] = PhobosDepth.DEPTH
				reason = LarderWing.INSIDE
			else:
				reason = LarderWing.ON_DECK
		"larder pad":
			farm.larder_state.merge({"crate": "consumed", "crate_count": Farm.LARDER_COLONY_SIZE,
				"stage": 5 if action == &"larder_harvest" else 6, "released_day": 0,
				"harvests_taken": 0 if action == &"larder_harvest" else 1}, true)
			if action == &"larder_harvest":
				GameClock.elapsed_days += Farm.LARDER_HARVEST_DAYS
			var spot: Vector2 = LarderWing.PAD_CRATE_AT if action == &"larder_harvest" else Shuttle.TERMINAL_AT
			near = Vector3(spot.x, 0.0, spot.y)
			reason = LarderWing.AT_PAD
		"larder crate":
			farm.player_places[GUEST] = [ZoneDepth.ZONE, 0]
			reason = "Lin seals crates at the farm."
		"zone shop":
			correct_place = row.place
			farm.rover_zone = correct_place
			farm.credits = 1000
			farm.crystal_ore = 100
			match action:
				&"buy_heater":
					near = IceDepth.crate_position()
					reason = "Heater cartridges are sold at the crate in the Ice Caves' hub."
				&"open_test_pod":
					near = IceDepth.pod_position()
					reason = "The test pod is in the Ice Caves."
				&"buy_mine_props":
					near = MineDepth.crate_position()
					reason = "Shoring props are sold at the crate in the Colony Mine's hub."
				&"buy_mine_fan":
					near = MineDepth.fan_crate_position()
					reason = "Fans are sold at the crate in the Colony Mine's hub."
				&"buy_pump":
					near = AquiferDepth.crate_position()
					reason = "The pump is sold at the crate in the Flooded Aquifer's hub."
		"shuttle terminal":
			near = Vector3(Shuttle.TERMINAL_AT.x, 0, Shuttle.TERMINAL_AT.y)
			reason = Shuttle.text("far_text")
			var rate: float = farm.skill_perk("shuttle_fare", GUEST)
			var held: int = farm.free_haul_supplies(GameClock.elapsed_days)
			if action == &"book_expedition":
				args.append(int(Shuttle.expedition_cost(1, held, rate).total))
			elif action == &"book_long_haul":
				args.append(int(Shuttle.haul_cost(args[0], 1, held, rate).total))
		"fuel order":
			farm.player_places[GUEST] = [ZoneDepth.ZONE, 0]
			reason = "Order bulk fuel from the farm."
		"place only":
			correct_place = row.place
			if correct_place == ZonePresence.FARM:
				farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		"moon animal":
			correct_place = MoonMeetings.KINDS.snow_weasel.place
			var day: int = GameClock.get_day_index()
			args.assign(["snow_weasel", day, 0, MoonMeetings.plan(SEED, "snow_weasel", day, 0).answer])
			farm.shuttle_trips[GUEST] = {"moon": correct_place, "ends_at": day + 3.0, "expedition": true}
			reason = DataManager.get_value(&"animals", "meetings/closer")
		"drifting lump":
			correct_place = Shuttle.BELT
			args.assign(["asteroid_belt:0", GameClock.get_day_index()])
			farm.shuttle_trips[GUEST] = {"moon": correct_place, "ends_at": GameClock.get_day_index() + 3.0, "expedition": true}
			reason = DriftFinds.word("closer")
		"moon play":
			var day: int = GameClock.get_day_index()
			if action == &"land_long_jump":
				correct_place = Shuttle.DEIMOS
				var ring: float = MoonPlay.ring_m(farm.world_seed, day)
				args.assign([day, roundi(ring * 100.0), true])
				near = MoonPlay.lane_point(ring)
				reason = MoonPlay.word("jump_away")
			else:
				correct_place = Shuttle.OWN
				var at := MoonPlay.spot("seesaw", "at")
				near = Vector3(at.x + 1.0, 0.0, at.y)
				reason = MoonPlay.word("seesaw_away")
				args.assign([0])
				if action == &"push_seesaw":
					args.assign([1, true])
					farm.seesaw = {"riders": [GUEST, ""], "n": 1, "flyer": 0, "level": 0, "at": Time.get_ticks_msec() - 60000}
			farm.player_places[GUEST] = [correct_place, 0]
			_moon_pose(commands, correct_place, FAR)
		"phobos find":
			correct_place = Shuttle.PHOBOS
			var day: int = GameClock.get_day_index()
			var deck := PhobosDepth.layout(SEED, day)
			var finds: Array = deck.finds
			if finds.is_empty():
				return {}
			args.assign([finds[0].id, day])
			near = PhobosDepth.cell_to_world(finds[0].cell)
			farm.player_places[GUEST] = [correct_place, 0]
			farm._on_phobos_deck[GUEST] = PhobosDepth.DEPTH
			_moon_pose(commands, CoopWalkers.MOON_DECK_1, FAR)
			reason = PhobosDepth.TOO_FAR_TEXT
		"rover boarding":
			near = Vector3.ZERO
			reason = "The rover is too far away."
			if action == &"get_into_rover":
				commands.walkers.stand(GUEST, Vector3(2.0, 0.0, 0.0), 0)
			elif action == &"ride_rover":
				farm.rover_transforms[Farm.ROVER] = Transform3D.IDENTITY
				commands.walkers.stand(GUEST, FAR, 0)
			elif action == &"hop_off_rover":
				farm.rover_transforms[Farm.ROVER] = Transform3D(Basis.IDENTITY, FAR)
				commands.walkers.riding[GUEST] = Farm.ROVER
		"away":
			farm.player_places[GUEST] = [Shuttle.PHOBOS, 0]
			reason = "You are away on the shuttle. Take the return shuttle home first."
			farm.credits = 100000
			match action:
				&"sell_fish":
					_give_fish(farm)
					_give_fish(farm)
					args = ["canal_chub", "", 1]
				&"buy_pet": args = [SpecialPets.ids()[0]]
				&"buy_showpiece": args = [Showpieces.ids()[0]]
		"on foot":
			commands.walkers.stand(GUEST, FAR, 0)
			reason = "On foot. Get in the rover first."
		"counter":
			var spot: Vector2 = Fishing.counter(farm)
			near = Vector3(spot.x, 0.0, spot.y)
			reason = "Walk up to Dot's counter first."
			if action == &"sell_gem":
				farm.gem_state[GUEST] = {"stones": [{"gem": "ruby", "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3}]}
				args = ["diner", 0, Gems.stamp(Gems.pouch(farm, GUEST)[0])]
			elif action == &"fill_gem_order":
				var order: Dictionary = GemOrders.board_for(farm, GameClock.get_day_index())[0]
				var stone := (preload("res://tests/test_gem_orders.gd") as GDScript).stone(order.gem) as Dictionary
				farm.gem_state[GUEST] = {"stones": [stone]}
				args = ["diner", order.id, Gems.stamp(stone)]
			else:
				_give_fish(farm)
				args = ["diner", "fish:canal_chub", 1, 0, GameClock.get_day_index()]
		"bench":
			correct_place = ZonePresence.DOME
		"bay sale":
			near = BramBay.pose().origin
			farm.harvest_bin.append({"crop_id": "dust_turnip", "in_spec": true})
		"kestrel":
			correct_place = ZonePresence.DOME
			args = _kestrel_order(farm)
			if args.is_empty():
				return {}
		"cart":
			near = Vector3(10.0, 0.0, 10.0)
			farm.carts[GUEST] = {"at": Transform3D(Basis.IDENTITY, near)}
		"moon deck":
			reason = args.pop_back()
			correct_place = args.pop_back()
		"walk up":
			var target := _walk_up_target(commands, action)
			if target.is_empty():
				return {}
			args = target.args
			near = target.near
		"round":
			var target := _round_target(commands, row, action, args)
			if target.is_empty():
				return {}
			args = target.args
			near = target.near
			reason = "Walk up to the basket." if row.spots == PuffBoat else "Walk a little closer."
			if action != row.start:
				reason = row.later
		"tunnel lift":
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_depth = ZoneDepth.LIFT_EVERY
			reason = "The lift is below the Lava Tubes." if action == &"repair_lift" else "Only someone with the rover can take it up or down."
	return {"args": args, "near": near, "reason": reason, "area": area, "correct_place": correct_place}


## Something she would sell today, or nothing. Sets the clock; _isolated puts it back.
func _kestrel_order(farm: Node) -> Array:
	GameClock.elapsed_days = GameClock.elapsed_at_hour(10, 21.0)
	farm.credits = 100000
	farm.crystal_ore = 1000
	farm.tier1_unlocked = true
	farm.lab_gates_kept = farm.all_lab_gate_ids()
	# Her meters need an OIRM account: one bought standard sent off for calibration.
	farm.buy_standard("field_meter_dc")
	farm.oirm_calibrate("field_meter_dc", GameClock.get_day_index())
	farm.send_to_oirm("field_meter_dc")
	farm.at_oirm.clear()
	for standard: String in farm.kestrel_catalog():
		if farm.kestrel_purchase_problem(standard) == "":
			return [standard]
	return []


func _give_fish(farm: Node) -> void:
	Fishing.record_catch(farm, GUEST, {"species": "canal_chub", "length_cm": 20.0, "weight_kg": 0.5, "stars": 5})


func _hygrometer(farm: Node, action: StringName) -> void:
	farm.quest_state[HygrometerCase.AFTER] = {"done": 0}
	var state: Dictionary = farm.hygro_state
	state.opened = action != &"hygro_open"
	farm.hygro_secret = HygrometerCase.draw_secret(SEED)
	if action in [&"hygro_open", &"hygro_clue"]:
		return
	for point: String in HygrometerCase.POINTS:
		state.points[point] = HygrometerCase.reads_now(farm.hygro_secret, point)
	if action == &"hygro_check":
		return
	state.lin = true
	state.paper = true
	for hour: int in HygrometerCase.HOURS:
		state.log.append(HygrometerCase.reads_then(farm.hygro_secret, hour))
	state.door.assign([roundi(farm.hygro_secret.night[-1] + farm.hygro_secret.sling), state.log[-1]])
	state.tied = action != &"hygro_tie"
	state.fixed = action in [&"hygro_cause", &"hygro_catch"]
	if action == &"hygro_catch":
		state.cause = "high"


## The spot, and the arguments, for a command that begins where the guest stands.
func _walk_up_target(commands: Commands, action: StringName) -> Dictionary:
	var farm: Node = commands.state
	var day: int = GameClock.get_day_index()
	var off: int = MinigameSettings.Mode.OFF
	var spot := Vector2.INF
	var args: Array = []
	match action:
		&"knock_start":
			for slot: int in KnockStones.COUNT:
				spot = KnockStones.place(farm, slot, day)
				args = [slot, day, off]
				if spot.is_finite():
					break
		&"shape_start":
			spot = OldShapes.sites(SEED, day)[0]
			args = [0, day, off, true]
		&"snow_start":
			spot = SnowPlay.STANDS[0]
			args = [0, day, "Tall/None/Smile/Twigs", off]
		&"pole_start":
			spot = Fishing.BENCH
			args = ["rod"]
			farm.stone = 999
			farm.crystal_ore = 9
		&"take_spare_pole":
			spot = Fishing.RACK
		&"forage_start", &"take_forage":
			var layout: Dictionary = Forage.current(SEED)
			for find: Dictionary in layout.finds:
				if find.kind != "dew" and farm.forage_site_problem(find.id, find, layout, farm.forage_taken_today()) == "":
					spot = find.at
					args = [find.id, day, off, false] if action == &"forage_start" else [find.id, day]
					break
		&"dig_survey_nail":
			spot = SurveyNails.spots(farm, day)[0]
			args = [0, day]
	if not spot.is_finite():
		return {}
	return {"args": args, "near": Vector3(spot.x, 0.0, spot.y)}


func _round_target(commands: Commands, row: Dictionary, action: StringName, args: Array) -> Dictionary:
	var farm: Node = commands.state
	var spots: GDScript = row.spots
	var day: int = GameClock.get_day_index()
	for slot: int in spots.COUNT:
		var spot: Vector2 = spots.place(farm, slot, day)
		if not spot.is_finite():
			continue
		var start_args: Array = [slot, day, MinigameSettings.Mode.OFF]
		var near := Vector3(spot.x, 0.0, spot.y)
		if action == row.start:
			args = start_args
		else:
			commands.walkers.stand(GUEST, near, 0)
			var started: Dictionary = commands.execute(GUEST, row.start, start_args)
			if not started.get("ok", false):
				return {}
			args.push_front(started.ticket)
			if action == &"grit_finish":
				args[1] = farm.get(row.turns)[GUEST].picks
		return {"near": near, "args": args}
	return {}


func _tube_target(farm: Node, action: StringName, args: Array) -> Dictionary:
	var depth: int = 0
	var near: Vector3 = Farm.TUNNEL_EXIT
	var day: int = GameClock.get_day_index()
	match action:
		&"place_beacon":
			near = LavaHub.spot_position(args[0])
		&"take_find", &"take_find_result", &"clear_loose_basalt":
			depth = ZoneDepth.FIRST_DEEP if action == &"clear_loose_basalt" else ZoneDepth.DEPTH
			var layout := ZoneDepth.layout(SEED, ZoneDepth.ZONE, depth, day)
			if action == &"clear_loose_basalt":
				if layout.get("fall", {}).is_empty():
					return {}
				near = TunnelRock.at_in(layout.grid, layout.fall.beside)
			else:
				var finds: Array = layout.finds
				if finds.is_empty():
					return {}
				args.append(finds[0].id)
				near = TunnelRock.at_in(layout.grid, finds[0].cell)
			args.append(day)
		&"enter_vent":
			depth = ZoneDepth.DEPTH
			var vents := ZoneHazards.vents_for(SEED, ZoneDepth.ZONE, depth, day)
			if vents.is_empty():
				return {}
			args.assign([vents[0].id, day])
			near = TunnelRock.at_in(ZoneDepth.layout(SEED, ZoneDepth.ZONE, depth, day).grid, vents[0].cell)
		&"catch_vent_spider":
			depth = VentSpider.DEPTH
		&"buy_camp_supplies":
			farm.camps_open.append(ZoneDepth.ZONE)
			near = Camp.position(ZoneDepth.ZONE)
	return {"depth": depth, "near": near, "args": args}


func _tube_pose(commands: Commands, depth: int, at: Vector3) -> void:
	commands.walkers.in_zone[GUEST] = {
		"zone": ZoneDepth.ZONE, "depth": depth, "pose": [at.x, at.y, at.z, 0.0, 0.0],
	}
	commands.state.player_places[GUEST] = [ZoneDepth.ZONE, depth]


func _foot_reason(site: String, key: String) -> String:
	match site:
		"river pump": return RiverPump.line(key)
		"water plant": return WaterPlant.line(key)
		"groundfall": return GroundfallCase.line(key)
		"well": return WellRig.line(key)
		"house call": return HouseCall.line(key)
	return ClaimCase.line(key)


func _dome_reason(row: Dictionary, fallback: String) -> String:
	match row.get("dome_line", ""):
		"TransferCase": return TransferCase.line("not_here")
		"FormC1": return FormC1.line("not_here")
		"OldStandards": return OldStandards.line("not_here")
		"ChetCase": return ChetCase.line("not_here")
		"HutCase": return HutCase.line("not_here")
		"CertaintyCase": return CertaintyCase.line("not_here")
		"RecoveryChain": return RecoveryChain.line("not_here")
		"SpiderCare": return SpiderCare.line("not_here")
	return fallback


func _area_target(farm: Node, action: StringName, objects: String) -> Dictionary:
	if action == &"lay_brick":
		farm.walk_collectibles[Hairbreadth.BRICK] = 1
		var town := WalkArea.get_area(Hairbreadth.ID)
		return {"args": [town.id, objects], "near": town.cell_to_world(Hairbreadth.CELLS[objects]), "far": town.cell_to_world(town.spawn_cell), "id": town.id}
	if action in [&"paint_boots", &"build_brick_piece"]:
		farm.walk_areas[Hairbreadth.ID] = {"tower": {"laid": BrickTower.wanted(), "day": 1, "today": 1}}
		farm.walk_collectibles[Hairbreadth.BRICK] = TowerTop.cost("bench")
		var top := WalkArea.get_area(TowerTop.ID)
		return {"args": [top.id, objects], "near": top.cell_to_world(TowerTop.CELLS[objects]), "far": top.cell_to_world(top.spawn_cell), "id": top.id}
	for id: String in WalkArea.ids():
		if Meetings.has_room(id):
			continue
		var area := WalkArea.get_area(id)
		var walk: WalkAreaState = farm.walk_area_state(id)
		if id == OlympusCrawl.ID:
			match objects:
				"valves": walk.solved.assign(["d_lever"])
				"plates": walk.solved.assign(["d_lever", "d_steam"])
				"pair_switches": walk.solved.assign(["d_lever", "d_steam", "d_plate"])
			farm.save_walk_area(id, walk)
		var reachable: Dictionary = walk.reachable(area.spawn_cell)
		for target: Dictionary in area.get(objects):
			if not reachable.has(target.cell):
				continue
			# A plate that opens nothing first only clicks back.
			if objects == "plates" and not area.plate_doors.any(func(item: Dictionary) -> bool: return str(item.sequence[0]) == str(target.id)):
				continue
			var near := area.cell_to_world(target.cell as Vector2i)
			for cell: Vector2i in reachable:
				var far := area.cell_to_world(cell)
				if far.distance_to(near) <= WalkAreaScene.REACH_M + CoopWalkers.AREA_SLACK_M:
					continue
				var args: Array = [id, target.id]
				if action == &"enter_walk_keypad":
					args.append(str(target.code))
				elif action == &"use_walk_piece":
					if target.kind != "valve":
						continue
					args.append("")
				elif action == &"mine_start":
					args.append(MinigameSettings.Mode.OFF)
				return {"args": args, "near": near, "far": far, "id": id}
	return {}


func _moon_pose(commands: Commands, place: String, at: Vector3) -> void:
	commands.walkers.on_moon[GUEST] = {"moon": place, "pose": [at.x, at.y, at.z, 0.0, 0.0]}


func _area_pose(commands: Commands, id: String, point: Vector3) -> void:
	commands.walkers.in_area[GUEST] = {"area": id, "pose": [point.x, point.y, point.z, 0.0, 0.0]}


## Every probe and gap check runs on one fixed clock with its signals held, then puts both back.
func _isolated(work: Callable) -> String:
	var clock: float = GameClock.elapsed_days
	var blocked: bool = GameClock.is_blocking_signals()
	GameClock.set_block_signals(true)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(0, TEST_HOUR)
	var commands := _make()
	var error: String = work.call(commands)
	GameClock.elapsed_days = clock
	GameClock.set_block_signals(blocked)
	_free(commands)
	return error


## A fixture with the joined guest standing at the target, everything ready for the command.
func _ready_at_target(commands: Commands, row: Dictionary, action: StringName, check: String) -> Dictionary:
	var farm: Node = commands.state
	var fixture := _fixture(commands, row, action, check)
	if fixture.is_empty():
		return {}
	fixture["was_place"] = farm.player_places.get(GUEST)
	fixture["was_deck"] = farm._on_phobos_deck.get(GUEST)
	_park(farm, GUEST, fixture.near)
	farm.player_places[GUEST] = [fixture.correct_place, 0]
	match row.site:
		"area":
			if check == "closed":
				farm.side_state[GalleryQuests.ID].stage = "asked"
			_area_pose(commands, fixture.area.id, fixture.near)
		"larder deck":
			farm._on_phobos_deck[GUEST] = PhobosDepth.DEPTH + int(row.wing)
		"zone shop":
			farm.rover_transforms[Farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, fixture.near)
		"phobos find":
			farm._on_phobos_deck[GUEST] = PhobosDepth.DEPTH
			_moon_pose(commands, CoopWalkers.MOON_DECK_1, fixture.near)
		"rover boarding":
			if action == &"ride_rover":
				commands.walkers.stand(GUEST, fixture.near, 0)
			elif action == &"hop_off_rover":
				farm.rover_transforms[Farm.ROVER] = Transform3D.IDENTITY
		"side card", "moon play":
			_moon_pose(commands, fixture.correct_place, fixture.near)
		"burrow room", "lab visit":
			_area_pose(commands, BurrowEnd.ID, fixture.near)
		"bath":
			commands.walkers.in_dome[GUEST] = {"pose": [0.0, 0.0, 0.0, 0.0, 0.0], "heard": 0}
		"dome", "hygrometer":
			farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		"build":
			farm.rover_lent = false
			farm.rover_zone = ""
		"pump":
			if action != &"pump_into_tractor":
				commands.walkers.stand(GUEST, fixture.near, 0)
		"tube walker":
			_tube_pose(commands, farm.rover_depth, fixture.near)
		"walk up", "round", "rover fuel", "river pump", "water plant", "claim", "groundfall", "house call", "well", "job board", "basket", "notice board", "counter", "cart", "beside rover", "project board", "project place":
			commands.walkers.stand(GUEST, fixture.near, 0)
		"on foot":
			commands.walkers.out.erase(GUEST)
	if row.site == "tunnel lift":
		farm.player_places[GUEST] = [ZoneDepth.ZONE, farm.rover_depth]
	# Let the quest engine settle the records seeded by the fixture.
	if row.site in ["side card", "groundfall"]:
		var nobody: Array[String] = []
		farm.update_quests(nobody, false)
	_stock(commands, action, fixture)
	return fixture


## What a command needs beyond its spot, so the control gets a real target and a real choice.
func _stock(commands: Commands, action: StringName, fixture: Dictionary) -> void:
	var farm: Node = commands.state
	var args: Array = fixture.args
	match action:
		&"mine_start":
			farm.player_skill_xp[GUEST] = {"hand_mining": 100000000}
			farm.tools[HandMining.PICKAXES[-1]] = 1
		&"buy_standard":
			farm.credits = 100000
			farm.crystal_ore = 1000
			farm.tier1_unlocked = true
			farm.lab_xp = 100000000
			for id: String in farm.bram_catalog():
				if farm.standard_purchase_problem(id, GUEST) == "":
					args[0] = id
		&"check_board_wheel":
			var wheels: Array = FirstWheels.wheels(farm.world_seed, GUEST)
			for wheel: int in wheels.size():
				if FirstWheels.hint(wheels[wheel]) == "":
					args[0] = wheel
		&"sell_slings":
			farm.pairing_state["slings"] = {farm.dome_species_id: 2}
			for day: int in 400:
				if farm.is_flare_day(day):
					GameClock.elapsed_days = farm._flare_start(day) + 0.01
					break
		&"start_pairing":
			args[0] = str(farm.dome_species_id)
			GameClock.elapsed_days = 1.0  # nobody is resting on day one of the test clock
			for id: String in [GameState.HYGROMETER_ID, GameState.THERMOMETER_ID]:
				farm.last_cal_records[id] = {"standard_uncertainty": 0.1, "traceable": true}
				farm.get_sensor(id).cal_due_day = 90
			for pick: Array in [[1, Pairing.TEMPERATURE], [2, Pairing.HUMIDITY]]:
				var open: Array[float] = Pairing.window(Pairing.band_for(args[0], pick[1]), 0.1)
				if not open.is_empty():
					args[pick[0]] = open[0]
		&"buy_home_piece":
			farm.credits = 1000
		&"lay_substrate":
			farm.substrate_stock[args[1]] = 1
		&"name_gem":
			farm.gem_state[GUEST] = {"stones": [{"gem": args[2], "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3}]}
			if not farm.is_in_service(Refractometer.ID):
				farm.credits = 100000
				farm.crystal_ore = 1000
				farm.tier1_unlocked = true
				farm.lab_xp = 100000000
				farm.buy_standard(Refractometer.GLASS_ID)
				farm.calibrate(Refractometer.ID)
			var stone: Dictionary = Gems.pouch(farm, GUEST)[0]
			args[1] = Gems.stamp(stone)
			args[3] = roundi(Refractometer.edge(farm, Refractometer.index_of(stone)))
		&"weigh_gem":
			farm.gem_state[GUEST] = {"stones": [{"gem": "ruby", "carat_tenths": args[2], "clarity": 500, "place": "mine_crawl", "day": 3}]}
			if not farm.is_in_service(CaratBalance.ID):
				farm.credits = 100000
				farm.crystal_ore = 1000
				farm.tier1_unlocked = true
				farm.lab_xp = 100000000
				farm.buy_standard(CaratBalance.WEIGHTS_ID)
				farm.calibrate(CaratBalance.ID)
			var stone: Dictionary = Gems.pouch(farm, GUEST)[0]
			args[1] = Gems.stamp(stone)
			args[3] = roundi(CaratBalance.stone_level(farm, stone))
		&"clean_gem":
			farm.gem_state[GUEST] = {"stones": [{"gem": "ruby", "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3}]}
			args[1] = Gems.stamp(Gems.pouch(farm, GUEST)[0])
		&"gem_case_put", &"gem_case_take":
			var cut := {"gem": "ruby", "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3,
				"clean": true, "named": "ruby", "cut_tenths": 18, "cut_grade": 100}
			args[-1] = Gems.stamp(cut)
			if action == &"gem_case_put":
				farm.gem_state[GUEST] = {"stones": [cut]}
			else:
				farm.gem_state[GemCase.KEY] = {"ruby": cut.merged({"by": GUEST})}
		&"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"test_tool", &"set_gem", &"unset_gem", &"carry_tool":
			farm.credits = 100000.0
			farm.crystal_ore = 1000
			farm.stone = 1000
			farm.tier1_unlocked = true
			farm.lab_xp = 100000000
			farm.player_places[Farm.HOST_PLAYER_ID] = [ZonePresence.DOME, 0]
			if not farm.is_in_service(Smithing.ID):
				farm.buy_standard(Smithing.STANDARD_ID)
				farm.calibrate(Smithing.ID)
			var tool := {"id": 1, "kind": "hoe", "maker": GUEST, "maker_name": "Pal", "day": 0, "hard_tenths": 520, "shape": 80}
			if action == &"set_gem" or action == &"unset_gem":
				var cut := {"gem": "ruby", "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3,
					"clean": true, "named": "ruby", "cut_tenths": 18, "cut_grade": 100}
				if action == &"unset_gem":
					tool["gem"] = cut
				else:
					farm.gem_state[GUEST] = {"stones": [cut]}
					args[1] = Gems.stamp(cut)
			farm.gem_state[Smithing.KEY] = {"next": 2, "reforged": {}, "tools": {GUEST: [tool]}}
			if action == &"test_tool":
				if not farm.is_in_service(Smithing.TESTER_ID):
					farm.buy_standard(Smithing.BLOCK_ID)
				farm.get_sensor(Smithing.TESTER_ID).error = 0.0
		&"cut_gem":
			farm.gem_state[GUEST] = {"stones": [{"gem": "ruby", "carat_tenths": 30, "clarity": 500, "place": "mine_crawl", "day": 3, "clean": true, "named": "ruby"}]}
			if not farm.is_in_service(GemCutting.ID):
				farm.credits = 100000
				farm.crystal_ore = 1000
				farm.tier1_unlocked = true
				farm.lab_xp = 100000000
				farm.buy_standard(GemCutting.BLOCK_ID)
				farm.calibrate(GemCutting.ID)
			var cut_stone: Dictionary = Gems.pouch(farm, GUEST)[0]
			args[1] = Gems.stamp(cut_stone)
			args[2] = "bright"
			args[3] = GemCutting.setting_for("ruby")
			args[4] = 100
		&"hydro_tend", &"hydro_harvest":
			farm.credits = 1000
			farm.player_skill_xp[GUEST] = {"hydroponics": 100000000}
			farm.hydro_plant(0, "hydro_greens", GUEST)
			if action == &"hydro_harvest" and farm.hydro_trays.has("0"):
				GameClock.elapsed_days += 100.0
		&"claim_weigh":
			for hook: String in ClaimCase.HOOKS:
				farm.claim_state.readings[hook] = 0.0 if hook == "empty" else 8.0
			var options := ClaimCase.weigh_options(farm.claim_state, farm.world_seed)
			for index: int in options.size():
				if options[index].kind == ClaimCase.RIGHT_WEIGH:
					args[0] = index
		&"claim_survey":
			farm.claim_secret = ClaimCase.draw_secret(SEED)
			farm.claim_state.met = true
			_stand_rover(farm, fixture, ClaimCase.MARK_AT)
		&"wipe_phobos_dust":
			farm._on_phobos_deck[GUEST] = PhobosDepth.DEPTH
		&"wipe_deimos_dust":
			farm._on_deimos_deck[GUEST] = true
		&"move_rover", &"move_rover_aquifer", &"move_rover_mine", &"move_rover_ice", &"move_rover_valles", &"move_rover_olympus", &"move_rover_polar":
			farm.rover_zone = ""
			farm.mine_gate_open = true
			var zones: Dictionary = {&"move_rover": GameState.TUNNELS_ZONE, &"move_rover_aquifer": AquiferDepth.ZONE,
				&"move_rover_mine": MineDepth.ZONE, &"move_rover_ice": IceDepth.ZONE, &"move_rover_valles": VallesDepth.ZONE,
				&"move_rover_olympus": OlympusDepth.ZONE, &"move_rover_polar": PolarDepth.ZONE}
			fixture.near = farm._mouth_of(zones[action])
			_park(farm, GUEST, fixture.near)
		&"wrap_rover_pack":
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_depth = 0
			farm.rover_lent = true
			farm.optical_silk_spools += 1
			farm._spool_species.append(StringName(VentSpider.SPECIES))
			_drive(commands, fixture, Farm.TUNNEL_EXIT)
		&"repair_lift", &"use_lift", &"change_depth":
			farm.rover_lent = true
			farm.credits = 100000
			farm.crystal_ore = 1000
			_drive(commands, fixture, ZoneDepth.lift_position(farm.rover_depth))
			if action != &"repair_lift":
				farm.lifts_repaired[ZoneDepth.ZONE] = [ZoneDepth.LIFT_EVERY]
			if action == &"change_depth":
				args[0] = ZoneDepth.LIFT_EVERY - 1
				_drive(commands, fixture, ZoneDepth.ascent_position())
		&"clear_loose_basalt":
			farm.lab_xp = 100000000
			farm.crystal_ore = 1000
			farm.lifts_repaired[ZoneDepth.ZONE] = [ZoneDepth.LIFT_EVERY]
			farm.rover_lent = true
		&"catch_sentinel":
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_depth = 0
			farm.rover_lent = true
			farm.sentinel_out = true
			commands.walkers.suit_lamps[GUEST] = false  # the Sentinel runs from a lamp
			# Within the cup's reach, not so close that it bolts.
			_tube_stand(commands, fixture, GameState.SENTINEL_AT + Vector3(GameState.SENTINEL_REACH_M - 0.2, 0.0, 0.0))
		&"catch_vent_spider":
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_depth = VentSpider.DEPTH
			farm.lab_xp = 100000000
			farm.rover_lent = true
			farm.owned_standards[farm.get_sensor(farm.THERMOMETER_ID).calibrated_by] = 0
			for minute: int in 24 * 60:
				if farm.vent_spider_minutes() > 0:
					break
				GameClock.elapsed_days += 1.0 / (24.0 * 60.0)
			var vent: Dictionary = farm.vent_spider_vent()
			for step: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
				var at: Vector3 = vent.get("at", Vector3.ZERO) + step * VentSpider.REACH_M * 0.9
				if VentSpider.reaches(vent, at):
					_tube_stand(commands, fixture, at)
		&"enter_vent", &"buy_camp_supplies":
			farm.rover_lent = true
			farm.credits = 1000
			if action == &"enter_vent":
				var day: int = GameClock.get_day_index()
				var vents := ZoneHazards.vents_for(SEED, ZoneDepth.ZONE, farm.rover_depth, day)
				for minute: int in 120:
					if ZoneHazards.is_hot(vents[0], GameClock.elapsed_days):
						break
					GameClock.elapsed_days += 1.0 / (24.0 * 60.0)
		&"umbra_ride":
			farm.umbra_state.stage = "blinked"
			args[0] = UmbraSky.EAST
			_stand_at(commands, fixture, UmbraStone.stand_spot())
		&"cupboard_enter":
			_open_cupboard(farm)
			_stand_at(commands, fixture, CupboardCrack.MOUTH)
		&"pick_sock":
			_open_cupboard(farm)
			GameClock.elapsed_days += 1.0  # the first sock turns up the day after
			var slot: int = AiringCupboard.slot(farm)
			args[0] = slot
			var room := WalkArea.get_area(AiringCupboard.ID)
			fixture.near = room.cell_to_world(AiringCupboard.SLOTS[slot])
			_area_pose(commands, AiringCupboard.ID, fixture.near)
		&"white_walk_enter":
			farm.hut_state.done = 0
			_stand_at(commands, fixture, SnowBank.MOUTH)
		&"nought_enter":
			farm.side_state[PatchQuests.ID].stage = "open"
			_stand_at(commands, fixture, PatchQuests.HATCH_AT)
		&"circus_enter":
			farm.lab_xp = 100000000
			_stand_at(commands, fixture, CircusFront.FRONT)
		&"burrow_step":
			farm.burrow_end_state.stage = "open"
			_stand_at(commands, fixture, BurrowCase.HATCH_AT)
		&"hullabaloo_talk":
			farm.hullabaloo_state.stage = "landed"


func _open_cupboard(farm: Node) -> void:
	farm.groundfall_state[VoteCase.KEY] = {"step": 0, "quade": true, "dov": true, "choice": "", "who": "", "day": 0, "met": 0}
	farm.side_state = SideCase.filled(farm.side_state)
	farm.side_state[AiringCupboard.QUEST].stage = "open"


func _stand_at(commands: Commands, fixture: Dictionary, spot: Vector2) -> void:
	fixture.near = Vector3(spot.x, 0.0, spot.y)
	_park(commands.state, GUEST, fixture.near)
	commands.walkers.stand(GUEST, fixture.near, 0)


func _stand_rover(farm: Node, fixture: Dictionary, spot: Vector2) -> void:
	fixture.near = Vector3(spot.x, 0.0, spot.y)
	_park(farm, GUEST, fixture.near)


## In the rover, not on foot: the rover is where the guest is.
func _drive(commands: Commands, fixture: Dictionary, at: Vector3) -> void:
	fixture.near = at
	commands.walkers.in_zone.erase(GUEST)
	commands.state.rover_transforms[Farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	commands.state.player_places[GUEST] = [ZoneDepth.ZONE, commands.state.rover_depth]


func _tube_stand(commands: Commands, fixture: Dictionary, at: Vector3) -> void:
	fixture.near = at
	commands.state.rover_transforms[Farm.TUNNEL_ROVER] = Transform3D(Basis.IDENTITY, at)
	_tube_pose(commands, commands.state.rover_depth, at)


## Move only the guest, from the target to somewhere far off.
func _move_away(commands: Commands, row: Dictionary, fixture: Dictionary) -> void:
	var farm: Node = commands.state
	var walkers: Node = commands.walkers
	if row.site == "bench":
		# The dome is the bench's reach: far off is out on the farm, rover and all.
		farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		_park(farm, GUEST, FAR)
	elif row.site == "area":
		_area_pose(commands, fixture.area.id, fixture.area.far)
	elif row.site in ["burrow room", "lab visit"]:
		var room := WalkArea.get_area(BurrowEnd.ID)
		_area_pose(commands, BurrowEnd.ID, room.cell_to_world(room.spawn_cell))
	elif walkers.out.has(GUEST):
		walkers.stand(GUEST, FAR, 0)
	elif walkers.on_moon.has(GUEST):
		_moon_pose(commands, walkers.on_moon[GUEST].moon, FAR)
	elif walkers.riding.has(GUEST):
		farm.rover_transforms[walkers.riding[GUEST]] = Transform3D(Basis.IDENTITY, FAR)
	else:
		_park(farm, GUEST, FAR)


## Change only the place: the guest keeps the pose they had at the target. Returns the line to expect.
func _move_place(commands: Commands, row: Dictionary, action: StringName, fixture: Dictionary, check: String) -> String:
	var farm: Node = commands.state
	var reason: String = fixture.reason
	match row.site:
		"area":
			if check == "place":
				_area_pose(commands, MineCrawl.ID if fixture.area.id != MineCrawl.ID else LavaCrawl.ID, fixture.near)
			else:
				farm.side_state[GalleryQuests.ID].stage = ""
			reason = "You aren't in that area."
		"earth", "animals":
			farm.player_places[GUEST] = [ZonePresence.DOME, 0]
			if row.site == "earth":
				reason = "Dig outside on the farm."
		"build":
			farm.rover_zone = ZoneDepth.ZONE
			farm.rover_lent = true
			farm.rover_lent_from = farm.rover_for(GUEST)
			reason = "Your rover is away from the farm. Bring it home to build."
		"side card", "moon play":
			farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		"bath":
			# Only the place changes: the dome pose stays, so this is the place check alone.
			farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		"burrow room":
			_area_pose(commands, MineCrawl.ID, fixture.near)
			reason = BurrowCase.line("not_inside")
		"lab visit":
			_area_pose(commands, MineCrawl.ID, fixture.near)
		"notice board":
			farm.player_places[GUEST] = [ZonePresence.DOME, 0]
			reason = "The farm notice board is on the farm."
		"round":
			farm.player_places[GUEST] = [Shuttle.PHOBOS if action == row.start else ZonePresence.DOME, 0]
			if action == row.start:
				reason = "You are away on the shuttle. Take the return shuttle home first."
		"phobos find":
			farm._on_phobos_deck.erase(GUEST)
			reason = "Go down to Station deck 1 first."
		"bram", "pump", "larder pad", "shuttle terminal", "cart", "bay sale", "basket", "project board", "project place":
			farm.player_places[GUEST] = [ZonePresence.DOME, 0]
		"counter":
			farm.player_places[GUEST] = [ZonePresence.DOME, 0]
			reason = "Walk up to the counter first."
		"kestrel":
			farm.player_places[GUEST] = [ZonePresence.FARM, 0]
		"tube walker":
			_tube_pose(commands, farm.rover_depth + 1, fixture.near)
		"on foot":
			commands.walkers.stand(GUEST, FAR, 0)
		_:
			if fixture.was_place == null:
				farm.player_places.erase(GUEST)
			else:
				farm.player_places[GUEST] = fixture.was_place
			if fixture.was_deck == null:
				farm._on_phobos_deck.erase(GUEST)
			else:
				farm._on_phobos_deck[GUEST] = fixture.was_deck
	return reason


## The line for a guest who never joined, or who joined and has no walking pose.
func _absent_line(commands: Commands, row: Dictionary, action: StringName, fixture: Dictionary, player: String) -> String:
	if row.site == "walk up":
		return row.absent if player == ABSENT else row.poseless
	var reason: String = fixture.reason
	match row.site:
		"area": reason = "You aren't in that area."
		"notice board": reason = "Drive the rover up to the farm notice board."
		"burrow room": reason = BurrowCase.line("not_inside")
		"river pump", "water plant", "claim", "groundfall", "house call", "well": reason = _foot_reason(row.site, "on_foot")
		"airlock":
			var door: Vector2 = commands.state.dome_door_spot()
			reason = PlaceBearing.line("Dome door", door, door)
		"round":
			if action == row.start and row.spots in [SayAgainChet, WashLine]:
				reason = "Walk up to the radio." if row.spots == SayAgainChet else "Stand on foot by the line."
	if player == ABSENT:
		match row.site:
			"counter": reason = "Only a player at the counter can sell."
			"burrow room": reason = BurrowCase.line("players_only")
			"lab visit": reason = LabVisits.line("players_only")
			"groundfall": reason = GroundfallCase.line("players_only")
			"house call": reason = HouseCall.line("players_only")
			"phobos find": reason = "Finds lie in the Phobos station decks."
			"round":
				if action == row.start:
					reason = "Come back to the farm."
	return reason


func _line_reply(row: Dictionary) -> bool:
	return row.site in ["river pump", "water plant", "claim", "groundfall", "house call", "well", "side card", "burrow room", "lab visit"]


func _answer(row: Dictionary, result: Variant) -> Variant:
	if result is Dictionary:
		if _line_reply(row):
			return result.get("line", "")
		if row.site in ["hullabaloo", "round", "walk up", "bath", "counter"]:
			return result.get("reason", "")
	return result


## "" when `raw` is the refusal `expected`. The right words on a success are not a refusal.
func _wrong_refusal(row: Dictionary, raw: Variant, expected: Variant, player: String) -> String:
	if raw is Dictionary and raw.get("ok", false):
		return "Expected a refusal for %s, got a success: %s." % [player, raw]
	var result: Variant = _answer(row, raw)
	if typeof(result) != typeof(expected) or result != expected:
		return "Expected %s for %s, got %s." % [expected, player, result]
	return ""


func test_a_success_with_the_refusal_words_is_not_a_refusal() -> String:
	var row: Dictionary = {"site": "round"}
	if _wrong_refusal(row, {"ok": false, "reason": "Too far."}, "Too far.", GUEST) != "":
		return "A plain refusal was not taken."
	if _wrong_refusal(row, {"ok": true, "reason": "Too far."}, "Too far.", GUEST) == "":
		return "A success carrying the refusal line passed."
	return ""


func _probe(row: Dictionary, action: StringName, check: String) -> String:
	return _isolated(_refused.bind(row, action, check))


func _refused(commands: Commands, row: Dictionary, action: StringName, check: String) -> String:
	var farm: Node = commands.state
	var fixture := _ready_at_target(commands, row, action, check)
	if fixture.is_empty():
		return "Could not set up its target."
	var args: Array = fixture.args
	var problem: String = commands.problem(action, args)
	if problem != "":
		return problem
	var player: String = GUEST
	var reason: String = fixture.reason
	match check:
		"far":
			_move_away(commands, row, fixture)
		"place", "closed":
			reason = _move_place(commands, row, action, fixture, check)
		"nobody":
			player = ABSENT
			reason = _absent_line(commands, row, action, fixture, player)
		"poseless":
			commands.walkers.out.erase(GUEST)
			commands.walkers.in_area.erase(GUEST)
			commands.walkers.on_moon.erase(GUEST)
			# In the dome tub, the dome record is the pose.
			commands.walkers.in_dome.erase(GUEST)
			reason = _absent_line(commands, row, action, fixture, player)
	var expected: Variant = commands.refusal(action, reason)
	if _line_reply(row) or row.site in ["hullabaloo", "round", "walk up", "bath", "counter"] or action in [&"dip_fuel_tank", &"trade_sell"]:
		expected = reason
	# A swing is answered as HandMining gave it, not as the plain command refusal.
	elif action == &"mine_start":
		expected = {"ok": false, "reason": reason}
	# The sale answers 0 for any refusal, so its words are read from the check itself.
	if row.site == "bay sale":
		var said: String = commands._guest_reach_reason(player, action, args)
		if said != reason:
			return "Expected the sale to say %s, got %s." % [reason, said]
	var before := _saved(farm)
	var turn: Dictionary = farm.get(row.turns).get(GUEST, {}).duplicate(true) if row.has("turns") else {}
	var wrong: String = _wrong_refusal(row, commands.execute(player, action, args), expected, player)
	if wrong != "":
		return wrong
	var after := _saved(farm)
	if after != before:
		var changed: PackedStringArray = []
		for field: String in before:
			if after.get(field) != before[field]:
				changed.append(field)
		return "A refusal changed the saved farm (%s)." % ", ".join(changed)
	# Leaving the spot drops a guest's own turn on purpose (GameState._prune_knocks), so only
	# someone else's request has to leave it alone.
	if check == "nobody" and row.has("turns") and farm.get(row.turns).get(GUEST, {}) != turn:
		return "A refusal changed the guest's active turn."
	return ""


## The same fixture, untouched: the command goes through, or gives the one answer listed for it.
func _control(row: Dictionary, action: StringName, check: String) -> String:
	return _isolated(_accepted.bind(row, action, check))


func _accepted(commands: Commands, row: Dictionary, action: StringName, check: String) -> String:
	var fixture := _ready_at_target(commands, row, action, check)
	if fixture.is_empty():
		return "Could not set up its target."
	var result: Variant = commands.execute(GUEST, action, fixture.args)
	var want: String = ""
	for answer: String in CONTROL_RESULTS:
		if action in CONTROL_RESULTS[answer]:
			want = answer
	var got: String = _said(result)
	if got != want:
		return "%s control: expected '%s', got '%s'." % [action, want, got]
	return ""


## "" for a command that went through, else the line the host answered with.
func _said(result: Variant) -> String:
	if _succeeded(result):
		return ""
	if result is Dictionary:
		for key: String in ["line", "reason", "text"]:
			if result.get(key, "") != "":
				return str(result[key]).strip_edges()
	return str(result).strip_edges()


func _succeeded(result: Variant) -> bool:
	if result is String:
		return result == ""
	if result is bool:
		return result
	if result is int or result is float:
		return result > 0
	if not result is Dictionary:
		return false
	# The ore survey, the steering zero and a harvest answer with what they found, not with "ok".
	return result.get("ok", false) or result.get("found", false) or result.has("as_left") or result.has("crop_id") \
			or result.get("refused") == false


func _cache_farm_footprints() -> void:
	if not LayoutSweep._fixed_cells.is_empty():
		return
	# The site search reads the scene without running the phone's ready method.
	var scene: Node = (load(LandMeasure.SCENE_PATH) as PackedScene).instantiate()
	var world: Node3D = scene.get_node("WorldView/WorldViewport/World")
	LayoutSweep._fixed_cells = LayoutSweep._fixed_obstacles(world)
	LayoutSweep._fixed_seed = GameState.world_seed
	var phone: FieldPhoneHUD = scene.get_node("HUDLayer/FieldPhoneHUD")
	for node: Node in [phone._message, phone._weather_label, phone._attention, phone._shortcuts, phone._readings]:
		if node.get_parent() == null:
			node.free()
	scene.free()


func test_host_refuses_commands_away_from_their_targets() -> String:
	_cache_farm_footprints()
	var players: Array[String] = CoopSession.players.duplicate()
	var notes: Dictionary = CoopSession._noted_at.duplicate()
	var puzzle_visits: Dictionary = WalkPuzzles._visit.duplicate(true)
	CoopSession.players.assign([Farm.HOST_PLAYER_ID, GUEST])
	var errors: PackedStringArray = []
	var proven: int = 0
	for row: Dictionary in ROWS:
		for action: StringName in _names(row):
			var before: int = errors.size()
			var checks: Array = row.checks.duplicate()
			if action in row.get("closed", []):
				checks.append("closed")
			if "nobody" in checks and action not in ROVER_REACHES:
				checks.append("poseless")
			for check: String in checks:
				var error := _probe(row, action, check)
				if error != "":
					errors.append("%s (%s): %s" % [action, check, error])
			var control := _control(row, action, "far")
			if control != "":
				errors.append(control)
			if action in row.get("closed", []):
				control = _control(row, action, "closed")
				if control != "":
					errors.append(control)
			if errors.size() == before:
				proven += 1
	var anywhere: int = 0
	for row: Dictionary in ANYWHERE:
		anywhere += _names(row).size()
	var pending: int = 0
	for row: Dictionary in NOT_PROVEN:
		pending += _names(row).size()
	CoopSession.players.assign(players)
	CoopSession._noted_at.assign(notes)
	WalkPuzzles._visit.assign(puzzle_visits)
	print("Host contract: %d proven, %d anywhere, %d gaps, %d not proven." % [proven, anywhere, KNOWN_GAPS.size(), pending])
	return "\n".join(errors)


func test_open_lists_only_shrink() -> String:
	var pending: int = 0
	for row: Dictionary in NOT_PROVEN:
		pending += _names(row).size()
	if pending > NOT_PROVEN_CAP:
		return "NOT_PROVEN grew to %d (cap %d). Prove the new command, or list it in ANYWHERE with a reason." % [pending, NOT_PROVEN_CAP]
	if KNOWN_GAPS.size() > KNOWN_GAPS_CAP:
		return "KNOWN_GAPS grew to %d (cap %d). Fix the host's rule for the new command." % [KNOWN_GAPS.size(), KNOWN_GAPS_CAP]
	return ""


func test_known_gaps_still_reproduce() -> String:
	var errors: PackedStringArray = []
	for gap: Dictionary in KNOWN_GAPS:
		var error := _isolated(_gap_still_open.bind(gap))
		if error != "":
			errors.append(error)
	return "\n".join(errors)


func _gap_still_open(commands: Commands, gap: Dictionary) -> String:
	var farm: Node = commands.state
	var open: bool = false
	match gap.action:
		&"open_deimos_crate":
			farm.player_places[GUEST] = [Shuttle.DEIMOS, 0]
			farm._on_deimos_deck[GUEST] = true
			var day: int = GameClock.get_day_index()
			for crate: Dictionary in DeimosDepth.layout(SEED, day).crates:
				if crate.locked:
					continue
				var args: Array = [crate.id, day]
				open = commands.problem(gap.action, args) == "" and commands.execute(GUEST, gap.action, args) == "" \
						and crate.id in farm.deimos_crates_opened_today()
				break
	if not open:
		return "%s (%s) no longer reproduces. Move it to the refusal table." % [gap.action, gap.check]
	return ""
