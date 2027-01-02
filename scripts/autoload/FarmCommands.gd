extends Node
## The one way a screen changes the farm: a named action with plain arguments.
## Alone, or as the host, it happens at once. In co-op a guest's goes to the host,
## which says who acts; the arguments never do.

## What a screen may ask for. Each is a GameState function; its own types are
## the argument types, and its player argument is filled in here.
const ACTIONS: Array[StringName] = [
	&"check_board_wheel", &"buy_scooter", &"buy_electric_scooter", &"buy_cart", &"drive_cart",
	&"build_ride", &"build_digger", &"calibrate_ride", &"calibrate_digger",
	&"walk_tubes", &"borrow_tractor", &"solve_false_weight",
	&"take_flat_stone", &"skip_stone", &"read_bottle", &"stamp_castle", &"fetch_throw", &"fetch_catch", &"swing_shoe", &"pitch_shoe", &"stop_pitch",
	&"gnat_jar", &"let_gnats_go", &"start_kite", &"steer_kite", &"stop_kite", &"land_kite",
	&"land_long_jump", &"sit_seesaw", &"push_seesaw", &"leave_seesaw",
	&"snow_start", &"snow_finish", &"snow_cancel", &"snow_remove", &"mug_start", &"egg_start", &"core_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"pollen_step", &"bath_start", &"bath_rub", &"wash_start", &"wobble_start", &"wobble_step", &"wobble_help", &"puff_start", &"knock_start", &"mug_finish", &"egg_finish", &"frost_start", &"core_finish", &"frost_finish", &"asterisk_finish", &"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish", &"wash_finish", &"wobble_finish", &"puff_finish", &"knock_finish", &"shape_quick", &"shape_start", &"shape_finish", &"mug_cancel", &"egg_cancel", &"core_cancel", &"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"puff_sail", &"puff_help", &"knock_cancel", &"shape_cancel", &"mend_crockery", &"chart_echo", &"climb_slab", &"open_stray_case", &"patch_suit", &"dig_survey_nail", &"take_forage", &"forage_start", &"forage_finish", &"forage_cancel", &"meet_animal", &"meet_moon_animal", &"grab_drifter", &"overhaul_unit", &"setup_tractor", &"overhaul_tractor", &"setup_robot", &"overhaul_robot",
	&"side_step", &"side_read", &"side_answer", &"side_choose",
	&"survey_sight", &"survey_look", &"survey_leave_out", &"survey_answer", &"survey_dig",
	&"breakfast_talk", &"breakfast_read", &"breakfast_answer",
	&"second_meet", &"second_ask", &"second_answer", &"star_borrow", &"star_sight", &"star_answer", &"star_picture",
	&"ping_borrow", &"ping_post", &"ping_knob", &"ping_mark", &"ping_look", &"ping_note", &"liar_take", &"liar_count", &"liar_read", &"liar_factor", &"liar_ask", &"liar_choose", &"nana_call", &"nana_choose", &"nana_listen", &"nana_fix", &"nana_aim", &"nana_look", &"echo_enter", &"cupboard_enter", &"pick_sock", &"white_walk_enter", &"nought_enter", &"circus_enter", &"umbra_ride", &"echo_listen", &"echo_mark", &"echo_look", &"echo_tea", &"echo_home",
	&"somewhere_talk", &"somewhere_collect", &"somewhere_total", &"somewhere_improve", &"somewhere_stone", &"somewhere_choose",
	&"hygro_open", &"hygro_clue", &"hygro_check", &"hygro_tie", &"hygro_fix", &"hygro_cause", &"hygro_catch",
	&"claim_scoop", &"claim_hook", &"claim_weigh", &"claim_survey", &"claim_plant", &"claim_pull",
	&"well_setup", &"well_bolt", &"well_check", &"well_trim", &"well_valve", &"well_listen", &"well_push", &"well_pipe", &"well_reset", &"well_station", &"well_lean",
	&"river_power", &"river_speed", &"river_listen", &"river_test", &"river_trim", &"river_prove", &"river_set_meter",
	&"plant_filter_check", &"plant_filter_service", &"plant_feed", &"plant_set_range", &"plant_dip", &"plant_zero_level",
	&"plant_balance", &"plant_deliver",
	&"downstream_talk", &"downstream_water", &"downstream_old_one",
	&"pucker_do",
	&"chet_hear", &"chet_guess", &"chet_name", &"chet_use", &"chet_judge", &"chet_measure", &"chet_notch", &"chet_lever",
	&"hut_start", &"hut_leave", &"hut_lever", &"hut_scale", &"hut_odd", &"hut_sum", &"hut_bag", &"hut_fan", &"hut_turn", &"hut_mark", &"hut_door",
	&"old_std_hear", &"old_std_run", &"old_std_call", &"old_std_effect", &"old_std_file",
	&"barrel_setup", &"barrel_weight", &"barrel_span", &"barrel_pump", &"barrel_wait", &"barrel_drain", &"barrel_sell",
	&"marmalade_next", &"marmalade_valve", &"marmalade_check", &"marmalade_trim", &"marmalade_listen", &"marmalade_seal", &"marmalade_load", &"marmalade_sell",
	&"door_hold", &"door_grease", &"door_wipe",
	&"coffee_shift", &"coffee_take_order", &"coffee_serve", &"coffee_buy",
	&"short_hear", &"short_weigh", &"short_read", &"short_name", &"short_settle",
	&"transfer_sign", &"transfer_read", &"transfer_call", &"transfer_kettle", &"transfer_leave_out",
	&"credential_sponsor", &"credential_lock", &"credential_measure", &"credential_submit", &"credential_retake", &"credential_keep",
	&"groundfall_step", &"groundfall_answer", &"sticks_step", &"read_dial",
	&"ring_step", &"ring_answer",
	&"bridge_step", &"bridge_answer", &"bridge_choose",
	&"vote_step", &"vote_choose",
	&"certainty_step",
	&"quiet_step", &"quiet_answer",
	&"elevator_call", &"elevator_go", &"elevator_read", &"elevator_answer", &"elevator_look", &"elevator_weigh",
	&"elevator_leave", &"elevator_match", &"elevator_tape", &"elevator_do", &"elevator_doze",
	&"burrow_step",
	&"burrow_probe", &"burrow_bed", &"burrow_settle", &"burrow_walk", &"burrow_round", &"burrow_order", &"burrow_sign", &"burrow_zone_sign",
	&"umbra_view", &"umbra_set", &"umbra_do", &"umbra_answer", &"umbra_match", &"umbra_now", &"umbra_staff", &"umbra_dark",
	&"burrow_probe", &"burrow_bed", &"burrow_settle", &"burrow_walk", &"burrow_round", &"burrow_order", &"burrow_sign", &"burrow_last", &"burrow_zone_sign",
	&"recal_start", &"recal_send", &"recal_ask", &"recal_stop", &"walk_in_step", &"on_behalf_step", &"house_call_step", &"house_call_write", &"lab_visit_step",
	&"maybe_open", &"maybe_hear", &"maybe_hold_bench", &"maybe_read", &"maybe_compare", &"maybe_name_cause", &"maybe_fix", &"maybe_tea", &"maybe_sign_out",
	&"tame_start", &"tame_step", &"tame_finish", &"tame_cancel", &"set_active_pet", &"set_pet_help", &"ask_pet_help", &"tractor_pick_up", &"tractor_fit", &"tractor_inventory_opened",
	&"buy_substrate", &"lay_substrate", &"buy_kestrel_spider", &"set_tag_out",
	&"start_pairing", &"sell_slings", &"line_measure", &"line_plan", &"line_name",
	&"feed_spider", &"fill_dishes", &"buy_home_piece", &"set_home_piece",
	&"buy_decor", &"place_decor", &"move_decor", &"remove_decor", &"mount_trophy", &"display_dish_at", &"upgrade_house", &"buy_house_room",
	&"fab_craft", &"mech_repair", &"mech_upgrade", &"walk_mine_node", &"mine_start", &"mine_finish", &"mine_cancel",
	&"marble_start", &"marble_finish", &"marble_cancel",
	&"cave_core_start", &"cave_core_finish", &"cave_core_cancel",
	&"cave_frost_start", &"cave_frost_finish", &"cave_frost_cancel",
	&"cave_sieve_start", &"cave_sieve_finish", &"cave_sieve_cancel",
	&"hydro_plant", &"hydro_tend", &"hydro_harvest", &"trade_buy", &"trade_sell", &"trade_barter",
	&"sell_fish", &"sell_to_buyer", &"sell_gem", &"fill_gem_order", &"put_in_basket", &"name_gem", &"weigh_gem", &"clean_gem", &"cut_gem", &"gem_case_put", &"gem_case_take", &"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"test_tool", &"set_gem", &"unset_gem", &"carry_tool", &"fish_cancel", &"pole_start", &"pole_finish", &"pole_cancel", &"pole_color", &"take_spare_pole",
	&"give_dish",
	&"fish_bite", &"fish_reel", &"cook_start", &"cook_finish", &"cook_cancel", &"cook_dish", &"experiment_dish", &"eat_dish", &"loot_walk_cache", &"pull_walk_lever", &"turn_walk_valve", &"step_walk_plate", &"pull_walk_switch", &"use_walk_piece",
	&"throw_walk_breaker", &"enter_walk_keypad", &"pry_walk_bulkhead", &"read_walk_log", &"use_walk_aid", &"lay_brick", &"paint_boots", &"build_brick_piece",
	&"accept_job", &"add_robot_calibrate_card", &"add_robot_card", &"add_robot_collect_card",
	&"answer_jig_proposal", &"set_robot_card_signing",
	&"adjust_pump_meter", &"adjust_setpoint", &"ask_master_audit", &"book_expedition", &"book_lab_sitter", &"book_long_haul", &"book_shuttle", &"build_block_stack", &"build_robot", &"buy_camp_supplies", &"buy_from_kestrel", &"buy_fuel_can", &"buy_heater", &"buy_ice_studs", &"buy_mine_fan", &"buy_mine_props", &"buy_pump", &"buy_standard", &"buy_wide_treads", &"calibrate_fuel_gauge", &"dip_fuel_tank", &"order_bulk_fuel", &"pour_fuel", &"pour_into_farm_tank", &"prove_pump_meter", &"pump_into_can", &"pump_into_tractor", &"stow_fuel_can", &"take_fuel_can",
	&"calibrate_at_bench", &"call_recovery_flight", &"cancel_lab_sitter", &"catch_sentinel", &"catch_stray", &"change_depth", &"check_rover_battery", &"check_with_block", &"clear_lab_area", &"collect_animal_find", &"collect_animal_gifts", &"collect_enclosure_spool", &"collect_spool", &"complete_job", &"dig", &"enter_deimos_deep", &"enter_phobos_deep", &"enter_vent", &"fast_travel", &"feed_animals", &"fill", &"fit_lab_area", &"get_into_rover", &"get_out_of_rover", &"get_up", &"go_to_bed",
	&"harvest_crop", &"hit_boulder", &"hop_off_rover", &"leave_deimos_deep", &"leave_phobos_deep", &"leave_zone", &"mine_fissure", &"move_rover", &"move_rover_aquifer", &"move_rover_ice", &"move_rover_mine", &"move_rover_olympus", &"move_rover_polar", &"move_rover_valles", &"open_cache", &"open_deimos_crate", &"open_test_pod", &"place_beacon", &"place_marker", &"place_stone", &"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure", &"plant_crop", &"read_farm_board", &"read_cave_probe", &"read_probe", &"read_station_log", &"release_robot", &"remove_robot_card", &"repair_lift", &"report_place", &"ride_rover",
	&"sell_harvest_to_lin", &"send_ice_core", &"send_to_oirm", &"send_with_chet", &"service_wheels", &"set_interlock_override", &"set_loadout", &"buy_finish", &"wear_finish", &"set_rover_lights", &"set_rover_route", &"shore_room", &"unload_mine_cart", &"clear_bad_air", &"clear_loose_basalt", &"make_charge_safe", &"shut_valve", &"shuttle_home", &"slot_spool_into_relay", &"take_skill_step", &"return_skill_step", &"spend_xp_certificate", &"npc_conversation", &"npc_prompt", &"talk_to_npc", &"npc_choose", &"npc_joke", &"npc_gift", &"npc_show", &"accept_mood_quest", &"decline_mood_quest", &"skip_first", &"npc_offer_seen",
	&"start_lab_grow", &"start_minigame", &"survey_ore", &"take_find", &"take_find_result", &"take_phobos_find", &"take_belt_find", &"take_moon_find", &"take_prestige_spider", &"take_prestige_cell", &"change_belt_depth", &"miss_belt_catch", &"drop_item", &"fetch_floater", &"buy_zone_gear", &"till", &"use_airlock", &"use_lift", &"use_pump", &"weigh_animal", &"wipe_deimos_dust", &"wipe_phobos_dust", &"wrap_steering_filaments", &"zero_steering", &"set_robot_cosmetic", &"set_lab_coat_color", &"set_poncho", &"set_hero", &"catch_belt_spider", &"weigh_belt_sample", &"log_dose_badge", &"larder_crate", &"larder_dock", &"larder_calibrate", &"larder_release", &"larder_wing_presence", &"larder_harvest", &"larder_export", &"larder_seal",
	&"catch_vent_spider", &"wrap_rover_pack",
	&"buy_showpiece",
	&"buy_pet",
	&"give_to_station",
	&"start_station_project", &"bring_station_project", &"hold_station_project", &"visit_station_project",
	&"put_in_moon_jar", &"take_from_moon_jar", &"sign_moon", &"book_own_moon", &"plant_moon_flag",
	&"play_it_back", &"mend_lamps", &"take_hullabaloo_find", &"test_curio", &"hullabaloo_talk", &"hullabaloo_take", &"hullabaloo_test",
	&"loud_lend", &"loud_correct", &"loud_level", &"loud_power", &"loud_crowd", &"loud_show",
	&"knob_start", &"knob_read", &"knob_predict", &"knob_label", &"knob_log", &"knob_turn", &"knob_choose",
]
## What a player in bed may do and stay in bed: going to bed, paperwork, and
## saying where they are.
const NO_WAKE: Array[StringName] = [&"start_station_project", &"bring_station_project", &"hold_station_project", &"visit_station_project", &"skip_first", &"build_ride", &"build_digger", &"calibrate_ride", &"calibrate_digger", &"snow_start", &"snow_finish", &"snow_cancel", &"snow_remove", &"fetch_throw", &"fetch_catch", &"swing_shoe", &"pitch_shoe", &"stop_pitch", &"mug_start", &"egg_start", &"core_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"pollen_step", &"bath_start", &"bath_rub", &"wash_start", &"wobble_start", &"wobble_step", &"wobble_help", &"puff_start", &"knock_start", &"mug_finish", &"egg_finish", &"frost_start", &"core_finish", &"frost_finish", &"asterisk_finish", &"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish", &"wash_finish", &"wobble_finish", &"puff_finish", &"knock_finish", &"shape_quick", &"shape_start", &"shape_finish", &"mug_cancel", &"egg_cancel", &"core_cancel", &"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"puff_sail", &"puff_help", &"knock_cancel", &"shape_cancel", &"forage_start", &"forage_cancel", &"forage_finish", &"tame_start", &"tame_step", &"tame_finish", &"tame_cancel", &"cook_start", &"cook_finish", &"cook_cancel", &"mine_start", &"mine_cancel", &"mine_finish", &"marble_start", &"marble_cancel", &"marble_finish", &"cave_core_start", &"cave_core_cancel", &"cave_core_finish", &"cave_frost_start", &"cave_frost_cancel", &"cave_frost_finish", &"cave_sieve_start", &"cave_sieve_finish", &"cave_sieve_cancel", &"pole_start", &"pole_finish", &"pole_cancel", &"pole_color", &"take_spare_pole", &"fish_cancel", &"chart_echo", &"play_it_back", &"read_bottle", &"stamp_castle", &"gnat_jar", &"let_gnats_go", &"coffee_shift", &"npc_conversation", &"npc_prompt", &"npc_joke", &"mend_lamps", &"mend_crockery", &"open_stray_case", &"solve_false_weight", &"patch_suit", &"dig_survey_nail", &"setup_tractor", &"overhaul_tractor", &"setup_robot", &"overhaul_robot", &"buy_camp_supplies", &"go_to_bed", &"elevator_doze", &"report_place", &"set_loadout", &"buy_finish", &"wear_finish", &"take_skill_step", &"return_skill_step", &"spend_xp_certificate", &"set_lab_coat_color", &"set_poncho", &"set_hero", &"set_tag_out"]
## What is done only in a zone. A late one from a player already carried out (a command
## in flight at the 02:00 rescue) is refused by the farm and must not wake them from the
## bed they were put in.
const BELOW_ONLY: Array[StringName] = [
	&"elevator_call", &"elevator_go", &"elevator_read", &"elevator_answer", &"elevator_look", &"elevator_weigh",
	&"elevator_leave", &"elevator_match", &"elevator_tape", &"elevator_do", &"elevator_doze",
	&"change_belt_depth", &"catch_belt_spider", &"take_prestige_spider", &"take_prestige_cell", &"weigh_belt_sample", &"log_dose_badge", &"larder_dock", &"larder_calibrate", &"larder_release", &"larder_wing_presence", &"drop_item", &"fetch_floater", &"buy_zone_gear",
	&"buy_camp_supplies", &"buy_heater", &"buy_mine_fan", &"buy_mine_props", &"buy_pump", &"catch_sentinel", &"change_depth", &"enter_vent", &"hit_boulder", &"leave_zone", &"mine_fissure",
	&"open_test_pod", &"place_beacon", &"place_marker", &"read_cave_probe", &"repair_lift", &"set_interlock_override", &"shore_room", &"unload_mine_cart", &"clear_bad_air", &"clear_loose_basalt", &"make_charge_safe", &"shut_valve", &"survey_ore", &"take_find", &"take_find_result", &"use_lift", &"use_pump",
	&"catch_vent_spider", &"wrap_rover_pack",
]
## What is done at a cell of the farm's ground: the cell in front of the rover, or
## under it. The cell's middle is within this far of the rover [PLACEHOLDER]: the
## 2 m it digs ahead, half a cell's corner and what the host's word of the
## rover lags.
const AT_CELL: Array[StringName] = [&"adjust_setpoint", &"dig", &"fill", &"harvest_crop", &"place_stone", &"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure", &"plant_crop", &"till"]
const AT_ANIMALS: Array[StringName] = [&"feed_animals", &"collect_animal_gifts", &"collect_animal_find", &"weigh_animal"]
const CELL_REACH_M: float = 6.0
const SHOVEL_REACH_M: float = 4.0
const FAR_REFUSAL: String = "That spot is too far from the rover."
## A press the host may have acted on though no answer came in time. What only repeats itself (a place
## report, the airlock) keeps ZonePresence.NO_ANSWER, which its sender looks for, and so does a press cut
## off with the connection.
const WAITING_TEXT: String = "Still waiting for the host."
## A walker too far from the board.
const JOB_BOARD_WALK: String = "On foot. Walk to the job board first."
const BASKET_WALK: String = "Walk to Lin's basket by Bram's stall first."
const MAYBE_DONE_TEXT: String = "No answer from the host yet. It may have worked: look before you press again." # [PLACEHOLDER]
const NO_ANSWER_SALE_TEXT: String = "No answer from the host yet. The sale may have gone through: look at your stock and your CR before you sell again." # [PLACEHOLDER]
## Slice 352: the build and edit actions at a farm cell. A guest whose rover is away (the
## tunnels, lent out) has no farm to build on, so these are refused with AWAY_REFUSAL.
const BUILD_AT_CELL: Array[StringName] = [&"place_stone", &"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure"]
const AWAY_REFUSAL: String = "Your rover is away from the farm. Bring it home to build." # [PLACEHOLDER]
## What a player reads when a request fails the argument checks. The technical reason
## (problem()'s text, with the action id) goes to the log only.
const BAD_REQUEST_REFUSAL: String = "That didn't work. Try again." # [PLACEHOLDER]
const BAD_ARGUMENT_REFUSAL: String = "That request was rejected: its %s was not accepted." # [PLACEHOLDER]
## What someone on a moon (or on a long haul) may ask for: the way home (a haul has the recovery flight), saying where they are, and
## paperwork. The farm's work waits at the farm (zones doc section 8.1). Bed and getting
## up are the expedition camp's: GameState refuses a bed to a day-trip traveller.
const ON_A_MOON: Array[StringName] = [&"skip_first", &"hold_station_project", &"visit_station_project", &"open_stray_case", &"solve_false_weight", &"patch_suit", &"set_tag_out", &"call_recovery_flight", &"catch_stray", &"enter_deimos_deep", &"enter_phobos_deep", &"get_up", &"go_to_bed", &"leave_deimos_deep", &"leave_phobos_deep", &"open_cache", &"open_deimos_crate", &"read_station_log", &"report_place", &"set_loadout", &"buy_finish", &"wear_finish", &"shuttle_home", &"take_skill_step", &"return_skill_step", &"spend_xp_certificate", &"take_phobos_find", &"take_belt_find", &"take_moon_find", &"take_prestige_spider", &"take_prestige_cell", &"change_belt_depth", &"miss_belt_catch", &"drop_item", &"fetch_floater", &"buy_zone_gear", &"buy_heater", &"repair_lift", &"wipe_deimos_dust", &"wipe_phobos_dust", &"set_lab_coat_color", &"set_poncho", &"set_hero", &"catch_belt_spider", &"weigh_belt_sample", &"log_dose_badge", &"larder_dock", &"larder_calibrate", &"larder_release", &"larder_wing_presence",
	&"land_long_jump", &"sit_seesaw", &"push_seesaw", &"leave_seesaw",
	&"umbra_staff", &"umbra_dark", &"lab_visit_step", &"climb_slab", &"plant_moon_flag", &"meet_moon_animal", &"grab_drifter", &"play_it_back", &"mend_lamps", &"take_hullabaloo_find", &"test_curio", &"hullabaloo_talk", &"hullabaloo_take", &"hullabaloo_test",
	&"loud_lend", &"loud_correct", &"loud_level", &"loud_power", &"loud_crowd", &"loud_show",
	&"knob_start", &"knob_read", &"knob_predict", &"knob_label", &"knob_log", &"knob_turn", &"knob_choose",
	# Whom one may talk to from there, npc_reach_problem says: only somebody who lives there.
	&"talk_to_npc", &"npc_choose", &"npc_offer_seen", &"npc_gift", &"npc_show"]
const MOON_REFUSAL: String = "You are away on the shuttle. Take the return shuttle home first."
const PLAYER_ARGUMENTS: Array[String] = ["player_id", "performed_by"]
## Panels append the standard, piece or card kind they showed. Direct callers such as the
## soak tools can still act on the current state without an open panel.
const PANEL_TARGETS: Array[StringName] = [&"complete_job", &"move_decor", &"remove_decor", &"remove_robot_card", &"set_robot_card_signing"]
## Actions that may carry a mini-game's score (and optional helper id) after
## their own arguments: a whole number, then an optional String helper id (""
## when none). The host cuts the score to what it allows (MinigameScore.allowed,
## or seat_allowed for the relay, or service_allowed for the wheel nuts) and
## pays only the helper validated and recorded when the round started via
## start_minigame (MinigameHelper.host_allows).
const SCORED: Array[StringName] = [&"calibrate_at_bench", &"slot_spool_into_relay", &"service_wheels", &"setup_tractor", &"setup_robot", &"calibrate_ride", &"calibrate_digger"]

## Side quest presses. After the usual arguments, a guest's carries the stage in its synced side_state, so a press
## that was on its way when somebody else moved the quest on is not judged as an answer to the next question.
const STAGED: Array[StringName] = [&"side_step", &"side_read", &"side_answer", &"side_choose"]

## Commands with their own checks or arguments before calling the farm.
const DONE_HERE: Array[StringName] = [&"use_walk_aid", &"remove_structure", &"move_structure", &"plant_crop", &"hydro_plant"]

## What the game answered a request of the player at this screen, a refusal from it too
## (one that never left a guest's screen is not said). For what only listens: the sounds.
signal answered(action: StringName, arguments: Array, answer: Variant)

## True while a guest: nothing is done here, only asked for.
var guest: bool = false
## Per action: the host gave no usable reply to its last request (other
## requests, like a place report, must not touch another action's entry).
var _no_answer: Dictionary = {}
## Per action: the newest request's number, so a stale reply writes nothing.
var _newest: Dictionary = {}
var _request_count: int = 0
## A guest's way to the host: called with (action, arguments), it returns the
## host's answer, maybe later.
var remote: Callable
## The farm acted on. Only tests set another.
var state: Node
## Only tests set others: where the host checks a mini-game helper.
var session: Node
var walkers: Node
var rovers: Node
var watch: Node

var _waiting: bool = false
## Bumped whenever a wait starts or is cancelled on timeout, so a late reply from
## a timed-out request never clears a newer request's wait flag.
var _waiting_id: int = 0
## Commands sent on their own, not by a press: the automatic place report, and
## the once-a-day talk to an NPC that goes with opening a shop or a bay, and the word that
## air or a map was used in a cave (the guest has it already). Each has
## a wait flag of its own (_waiting_side), so it never blocks a gameplay command
## (a trade) and a gameplay command never blocks it.
## hut_leave goes with closing the hut's screen, also while a job there is still being answered. It is
## never held back, not even by another one: the host takes commands in the order they were sent, so
## it can't pass the take it follows, and it does nothing for a player who has no seat.
const SIDE_ACTIONS: Array[StringName] = [&"stop_pitch", &"pole_cancel", &"snow_cancel", &"mug_cancel", &"egg_cancel", &"core_cancel", &"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"puff_sail", &"puff_help", &"knock_cancel", &"shape_cancel", &"forage_cancel", &"tame_step", &"tame_cancel", &"mine_cancel", &"marble_cancel", &"cave_core_cancel", &"cave_frost_cancel", &"cave_sieve_cancel", &"cook_cancel", &"fish_cancel", &"coffee_shift", &"npc_conversation", &"npc_prompt", &"stop_kite", &"steer_kite", &"report_place", &"talk_to_npc", &"npc_choose", &"npc_offer_seen", &"use_walk_aid", &"hut_leave"]
var _waiting_side: Dictionary = {}
## Host-side validated helper recorded when a real mini-game round starts,
## keyed by "player_id|place". Consumed when the round's command arrives.
var _round_helpers: Dictionary = {}


## The functions of each script a farm or this node has had: script instance id to
## { name: the engine's record of it }. By script, because tests give other farms, and by
## id, so that no script is kept alive. The records are read-only: every command shares them.
static var _method_tables: Dictionary = {}
## How many tables were built; only the tests read it.
static var _tables_built: int = 0


func _ready() -> void:
	# While the game starts, so that the first press doesn't wait for them.
	_methods_of(get_script() as GDScript)
	_methods_of(_farm().get_script() as GDScript)
	CoopSession.player_left.connect(clear_round_helpers)
	GameState.farm_loaded.connect(clear_round_helpers.bind(""))
	GameState.farm_loaded.connect(cancel_wait)


## Does `action` for the player at this screen and returns GameState's own answer,
## or a refusal of the same type. Await it: the host's answer takes time.
func request(action: StringName, arguments: Array = []) -> Variant:
	if not guest:
		var done: Variant = execute(_farm().local_player_id, action, arguments)
		answered.emit(action, arguments, done)
		return done
	var local: String = local_refusal(action, arguments)
	if local != "":
		_no_answer[action] = false
		return refusal(action, local)
	_leave_mine_cart(_farm().local_player_id, action)
	# Only a request that reaches the host counts: a refused press is not the newest.
	_request_count += 1
	var number: int = _request_count
	_newest[action] = number
	_no_answer[action] = false
	var presence: bool = action in SIDE_ACTIONS
	var my_id: int = 0
	if presence:
		_waiting_side[_side_key(action, arguments)] = true
	else:
		_waiting = true
		_waiting_id += 1
		my_id = _waiting_id
	var answer: Variant = await remote.call(action, with_stage(action, arguments))
	if presence:
		_waiting_side.erase(_side_key(action, arguments))
	elif _waiting_id == my_id:
		_waiting = false
	elif action in CoopWalkers.TUBE_ACTIONS:
		# The wait was cut off after the press went out: the host may have done it, and paid for it.
		return refusal(action, MAYBE_DONE_TEXT)
	# A tank dip returns both readings on success and plain text on refusal.
	var valid: bool = typeof(answer) == _method(action)["return"]["type"]
	if action == &"dip_fuel_tank":
		valid = answer is Dictionary or answer is String
	if not valid:
		if _newest.get(action, 0) == number:
			_no_answer[action] = true
		return refusal(action, ZonePresence.NO_ANSWER if asks_again(action) or not remote.is_valid() else MAYBE_DONE_TEXT)
	answered.emit(action, arguments, answer)
	return answer


## A page tells the host its player is still on it, by sending its start again.
## Nothing waits for the answer, so this never holds up the next command.
func hold_turn(action: StringName, arguments: Array) -> void:
	if not guest:
		request(action, arguments)
	elif remote.is_valid():
		remote.call(action, with_stage(action, arguments))


## `arguments` as they go to the host: a side quest's also name the stage this screen shows, and a press in
## LatePress the page it was pressed on.
func with_stage(action: StringName, arguments: Array) -> Array:
	if arguments.size() == LatePress.TAKES.get(action, -1):
		return arguments + [LatePress.key(_farm(), action, arguments)]
	if action not in STAGED or arguments.size() != 2:
		return arguments
	return arguments + [SideCase.stage_of(_farm(), arguments[0])]


## Work that needs hands or feet gets its player off the mine cart first.
func _leave_mine_cart(player_id: String, action: StringName) -> void:
	if MineCart.riding(_walkers(), player_id) and MineCart.needs_hands(action):
		_walkers().step_off(player_id)


## What has its own way on from no answer: a place is said again until the host takes it, and the airlock
## says where its player still is (SceneSwitcher). A cast is a new cast each time: a late reply to an
## old one may describe a bite the host has cancelled. Any other press is not sent twice (CoopSession._ask).
## A quick brush pays once a day for each patch, however often it is sent. A brush round's finish stays out,
## so that its late reply is still told: its ticket is new each round, and the host takes a ticket once.
static func asks_again(action: StringName) -> bool:
	return action in SIDE_ACTIONS or CaveJobs.is_action(action, "start") or CaveJobs.is_action(action, "finish") or action in [&"drive_cart", &"ride_rover", &"hop_off_rover", &"use_airlock", &"open_stray_case", &"pole_start", &"fish_bite", &"mine_start", &"mine_finish", &"marble_start", &"marble_finish", &"cook_start", &"forage_start", &"snow_start", &"mug_start", &"egg_start", &"frost_start", &"core_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"pollen_step", &"bath_start", &"bath_rub", &"wash_start", &"wobble_start", &"wobble_step", &"wobble_help", &"puff_start", &"knock_start", &"mug_finish", &"egg_finish", &"frost_finish", &"core_finish", &"asterisk_finish", &"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish", &"wash_finish", &"wobble_finish", &"puff_finish", &"knock_finish", &"shape_start", &"shape_quick", &"tame_start", &"tame_finish"]


## Why a guest's request would be refused here, before it reaches the host ("" if
## it would be sent). A host's own answer never comes through this.
func local_refusal(action: StringName, arguments: Array = []) -> String:
	var checked: String = problem(action, arguments)
	if checked != "":
		return _bad_request(action, checked)
	if not remote.is_valid():
		return "Not connected to the host."
	if CaveJobs.is_action(action, "cancel") or action in [&"stop_pitch", &"stop_kite", &"hut_leave", &"coffee_shift", &"npc_conversation", &"npc_prompt", &"pole_cancel", &"fish_cancel", &"mine_cancel", &"marble_cancel", &"cook_cancel", &"snow_cancel", &"mug_cancel", &"egg_cancel", &"frost_cancel", &"core_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"knock_cancel", &"shape_cancel", &"forage_cancel", &"tame_step", &"tame_cancel"]:
		return ""
	# Closing a lab visit puts the clipboard down, also while the answer that brings it is on its way.
	if action == &"lab_visit_step" and arguments[0] == "leave":
		return ""
	# A second press before the answer must not act twice.
	if _waiting_side.has(_side_key(action, arguments)) if action in SIDE_ACTIONS else _waiting:
		return WAITING_TEXT
	return ""


## What a side request waits on: its action, and for a walk aid also which one, so a second air
## station used before the first answer returns still reaches the host.
func _side_key(action: StringName, arguments: Array) -> StringName:
	if action == &"use_walk_aid" and arguments.size() > 1:
		return StringName("%s:%s" % [action, arguments[1]])
	return action


## What a guest is told when a sale answer is 0 (the host's reason is not sent).
## Only says what is true whatever the reason: it does not claim the bin is empty.
func nothing_sold_text(local_reason: String, player_id: String) -> String:
	if local_reason != "":
		return "No sale confirmed. " + local_reason
	if _no_answer.get(&"sell_harvest_to_lin", false):
		return NO_ANSWER_SALE_TEXT
	var pays: int = GameState.lin_pays({ "crop_id": "dust_turnip", "in_spec": true }, player_id)
	return "No sale confirmed. Lin pays %s CR for a Dust Turnip (in spec)." % SP811.integer(pays)


## What to say when no spool went into the relay. `local_reason` is local_refusal()'s, from before the
## request. With no answer, or one the host did not explain, it does not claim the stock is empty.
func no_spool_text(local_reason: String) -> String:
	if local_reason != "":
		return local_reason
	if guest and _no_answer.get(&"slot_spool_into_relay", false):
		return MAYBE_DONE_TEXT
	if GameState.can_slot_spool():
		return "The spool was not installed."
	if GameState.optical_silk_spools > 0:
		return "Your spools are no better than the one in the relay."
	return "No silk spool to install."


## Clears the command wait flag when a caller gives up on a reply (e.g. airlock
## timeout), so the player can act again without waiting for the link to expire.
func cancel_wait() -> void:
	_waiting = false
	_waiting_id += 1


## What each player's last finished round of each small game gave, so that a repeated answer still says it.
var _got: Dictionary = {}


## On the host: does `action` as `player_id`, who must come from the connection.
func execute(player_id: String, action: StringName, arguments: Array) -> Variant:
	var result: Variant = _execute(player_id, action, arguments)
	var kept: Array = _got.get("%s/%s" % [player_id, action], [])
	if result is Dictionary and result.get("ok", false) and not kept.is_empty() and kept[0] == arguments:
		result = (result as Dictionary).duplicate()
		result.got = kept[1]
	return result


func _execute(player_id: String, action: StringName, arguments: Array) -> Variant:
	var sent_as: Array = arguments.duplicate()
	# GameState would take no name as the host's own.
	var reason: String = "No player is named." if player_id == "" else problem(action, arguments)
	if reason != "" and player_id != "":
		reason = _bad_request(action, reason)
	if reason == "" and action == &"marble_finish" and _farm()._marble_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().marble_finish(arguments[0], arguments[1], player_id)
	if reason == "" and LatePress.has_key(action, arguments):
		if arguments[-1] != LatePress.key(_farm(), action, arguments):
			return refusal(action, LatePress.words())
		arguments = arguments.slice(0, -1)
	# How often the player asked to see the goat's moves again comes last, if they did.
	if reason == "" and action == &"asterisk_finish" and arguments.size() == 3:
		var turn: Dictionary = _farm()._asterisk_turns.get(player_id, {})
		if turn.get("ticket") == arguments[0]:
			turn.looks = arguments[2]
		arguments = arguments.slice(0, 2)
	# A refused request may not carry a ticket and picks to read.
	var cave_replay: Variant = CaveJobs.replay_answer(_farm(), player_id, action, arguments) if reason == "" else null
	if cave_replay != null:
		return cave_replay
	if reason == "" and action == &"knock_finish" and _farm()._knock_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().knock_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"mug_finish" and _farm()._mug_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().mug_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"bath_finish" and _farm()._bath_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().bath_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"wash_finish" and _farm()._wash_answers.get(player_id, {}).get("press") == arguments:
		return _farm().wash_finish(arguments[0], arguments[1], arguments[2], player_id)
	if reason == "" and action == &"wobble_finish" and _farm()._stack_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().wobble_finish(arguments[0], player_id)
	if reason == "" and action == &"puff_finish" and _farm()._puff_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().puff_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"egg_finish" and _farm()._egg_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().egg_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"core_finish" and _farm()._core_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().core_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"frost_finish" and _farm()._frost_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().frost_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"asterisk_finish" and _farm()._asterisk_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().asterisk_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"display_finish" and _farm()._display_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().display_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"grit_finish" and _farm()._grit_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().grit_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"radio_finish" and _farm()._radio_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().radio_finish(arguments[0], arguments[1], arguments[2], arguments[3], player_id)
	if reason == "" and action == &"rabbit_finish" and _farm()._rabbit_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().rabbit_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"tortoise_finish" and _farm()._tortoise_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().tortoise_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"dew_finish" and _farm()._dew_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().dew_finish(arguments[0], arguments[1], player_id)
	if reason == "" and action == &"pollen_finish" and _farm()._pollen_answers.get(player_id, {}).get("ticket") == arguments[0]:
		return _farm().pollen_finish(arguments[0], arguments[1], player_id)
	if reason == "" and _walkers().driving.has(player_id) and action not in GolfCart.ALLOWED:
		return refusal(action, GolfCart.OUT)
	if reason == "" and action == &"accept_job" and arguments.size() == 2 and arguments[1] == "":
		return "That offer has changed. Check the job board again."
	if reason == "" and str(action).begins_with("hygro_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, HygrometerCase.line("not_here"))
	if reason == "" and action in [&"fab_craft", &"mech_repair", &"mech_upgrade"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Use the fabrication bench in the dome."
	if reason == "" and action in [&"hydro_plant", &"hydro_tend", &"hydro_harvest"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Use the hydroponic trays in the dome."
	if reason == "" and action == &"name_gem" and _farm().place_of(player_id) != ZonePresence.DOME:
		return Refractometer.NOT_HERE
	if reason == "" and action == &"weigh_gem" and _farm().place_of(player_id) != ZonePresence.DOME:
		return CaratBalance.NOT_HERE
	if reason == "" and action == &"clean_gem" and _farm().place_of(player_id) != ZonePresence.DOME:
		return GemCutting.CLEAN_NOT_HERE
	if reason == "" and action == &"cut_gem" and _farm().place_of(player_id) != ZonePresence.DOME:
		return GemCutting.NOT_HERE
	if reason == "" and action in [&"gem_case_put", &"gem_case_take"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return GemCase.NOT_HERE
	if reason == "" and action in [&"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"set_gem", &"unset_gem"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return Smithing.NOT_HERE
	if reason == "" and action == &"test_tool" and _farm().place_of(player_id) != ZonePresence.DOME:
		return Smithing.TEST_NOT_HERE
	if reason == "" and action == &"carry_tool" and _farm().place_of(player_id) != ZonePresence.DOME:
		return Smithing.CARRY_NOT_HERE
	if reason == "" and str(action).begins_with("transfer_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, TransferCase.line("not_here"))
	if reason == "" and str(action).begins_with("credential_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, FormC1.line("not_here"))
	if reason == "" and str(action).begins_with("old_std_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, OldStandards.line("not_here"))
	if reason == "" and str(action).begins_with("line_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, SpiderLine.line("not_here"))
	if reason == "" and str(action).begins_with("chet_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, ChetCase.line("not_here"))
	if reason == "" and str(action).begins_with("hut_") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, HutCase.line("not_here"))
	if reason == "" and action == &"certainty_step" and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, CertaintyCase.line("not_here"))
	if reason == "" and (str(action).begins_with("recal_") or action == &"burrow_zone_sign") and _farm().place_of(player_id) != ZonePresence.DOME:
		return refusal(action, RecoveryChain.line("not_here"))
	if reason == "" and action in [&"buy_home_piece", &"set_home_piece"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return HomeDecor.NOT_HERE
	if reason == "" and action == &"lay_substrate" and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Go to a tank in the dome to lay substrate."
	if reason == "" and action == &"start_pairing" and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Go to the pairing tank in the dome."
	if reason == "" and action == &"sell_slings" and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Kestrel takes slings at the dome airlock."
	if reason == "" and action in [&"feed_spider", &"fill_dishes"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return SpiderCare.line("not_here")
	if reason == "" and action in [&"buy_decor", &"place_decor", &"move_decor", &"remove_decor", &"mount_trophy", &"display_dish_at", &"upgrade_house", &"buy_house_room"] and _farm().place_of(player_id) != ZonePresence.DOME:
		return "Go to your house in the dome to do that."
	if reason == "" and action in [&"trade_buy", &"trade_sell", &"trade_barter"] and _farm().place_of(player_id) != ZonePresence.DOME:
		var quote := TradeRules.sell_quote(_farm(), arguments[0], player_id) if action == &"trade_sell" else ""
		return ("Go to the trader in the dome. " + quote).strip_edges()
	if reason == "" and (action in WalkPuzzles.AREA_ACTIONS or action == &"use_walk_aid"):
		var area: WalkArea = WalkArea.get_area(arguments[0])
		if area == null or not _walkers().is_in_area(player_id, area.id):
			return "You aren't in that area."
		if action == &"walk_mine_node" and Meetings.has_room(area.id):
			if _farm().place_of(player_id) != ZonePresence.FARM or not Meetings.room_open(_farm(), area.id):
				return "You aren't in that area."
		var target := WalkAreaXp.aid(area, arguments[1]) if action == &"use_walk_aid" else WalkPuzzles.target(area, action, arguments[1])
		var walk: WalkAreaState = _farm().walk_area_state(area.id)
		if target.is_empty():
			return "There's nothing here to use."
		var pose: Array = _walkers().in_area[player_id].pose
		var cell: Vector2i = walk.piece_cell(target) if action == &"use_walk_piece" else target.cell
		if not walk.reachable(area.spawn_cell).has(area.world_to_cell(_walkers().spot(pose))):
			return "The path is blocked."
		if action in [&"loot_walk_cache", &"walk_mine_node"] and not walk.reachable(area.world_to_cell(_walkers().spot(pose))).has(cell):
			return "The path is blocked."
		# A guest's last step may arrive after the pick. The prompt keeps the plain reach.
		var slack: float = CoopWalkers.AREA_SLACK_M if action in [&"walk_mine_node", &"lay_brick", &"paint_boots", &"build_brick_piece"] else 0.0
		if _walkers().spot(pose).distance_to(area.cell_to_world(cell)) > WalkAreaScene.REACH_M + slack:
			return "Too far."
	var starts_at_rover: bool = reason == "" and action == &"start_minigame" and (arguments[0] == CoopWatch.ROVER or (
		arguments[0] == CoopWatch.BRAM_BAY and _farm().fuel_at_bram_bay(player_id)))
	# The farm's dome door takes a walker standing at it; use_airlock checks the reach itself.
	var at_dome_door: bool = action == &"use_airlock" and arguments.size() > 0 and arguments[0] == ZonePresence.DOME \
			and _farm().place_of(player_id) == ZonePresence.FARM and _walkers().is_out_on_farm(player_id)
	if reason == "" and _walkers().is_out(player_id) and not action in CoopWalkers.ON_FOOT and not starts_at_rover and not at_dome_door \
			and not (action in [&"walk_tubes", &"borrow_tractor"] and _walkers().is_out_on_farm(player_id)) \
			and not (_walkers().beside_rover(player_id) and action in CoopWalkers.ZONE_ACTIONS[_farm().rover_zone] and _farm().place_of(player_id) == _farm().rover_zone):
		reason = on_foot_line(action, arguments, player_id)
	if reason == "" and action in [&"pour_fuel", &"stow_fuel_can", &"take_fuel_can", &"dip_fuel_tank", &"calibrate_fuel_gauge"] and not _farm().fuel_actor_near(player_id, str(arguments[0])):
		reason = "Stand on foot beside the rover."
	# A driver's phone still takes jobs anywhere. A walker reads the board in person.
	if reason == "" and action == &"accept_job" and (_walkers().is_out(player_id) or _walkers().is_in_area(player_id)) and not _farm().at_job_board(player_id):
		reason = JOB_BOARD_WALK
	if reason == "" and action == &"put_in_basket" and not _farm().at_basket(player_id):
		reason = BASKET_WALK
	if reason == "" and action in [&"buy_standard", &"buy_wide_treads", &"buy_ice_studs", &"service_wheels"]:
		if not _farm().fuel_at_bram_bay(player_id):
			if _walkers().is_out(player_id):
				reason = on_foot_line(action, arguments, player_id)
			elif action == &"service_wheels" and _farm().rover_is_away(_farm().rover_for(player_id)):
				reason = "The rover is %s. Bram's bay is up on the farm." % _farm().rover_place_phrase()
			else:
				reason = "Walk to Bram or park your rover in his bay."
		elif action != &"buy_standard" and not _farm().bram_rover_parked(player_id):
			reason = GameState.BRAM_PARK
	if reason == "" and action in [&"check_board_wheel", &"buy_scooter", &"buy_electric_scooter", &"buy_cart"] and not _farm().fuel_at_bram_bay(player_id):
		reason = "Walk to Bram or park your rover in his bay."
	if reason == "" and action == &"buy_fuel_can" and not _farm().fuel_at_bram_bay(player_id):
		reason = "Walk to Bram's bay or park the rover in it before buying a can."
	if reason == "" and action in [&"pour_into_farm_tank", &"pump_into_can", &"prove_pump_meter", &"adjust_pump_meter"] and not _farm().farm_fuel_actor_near_pump(player_id):
		reason = "Stand on foot beside the pump."
	if reason == "" and action == &"pump_into_tractor" and not _farm().farm_fuel_tractor_near_pump(str(arguments[0]), player_id):
		reason = "Park the tractor beside the pump."
	if reason == "" and _walkers().is_riding(player_id) and not action in CoopWalkers.WHILE_RIDING:
		reason = CoopWalkers.RIDING_REFUSAL
	var shovel: bool = action in [&"dig", &"fill"] and _walkers().is_out(player_id)
	if reason == "" and action in [&"dig", &"fill"]:
		if _walkers().is_in_area(player_id) or _farm().place_of(player_id) != ZonePresence.FARM:
			reason = "Dig outside on the farm."
		elif shovel:
			reason = _walkers().shovel_problem(player_id) if arguments.size() == 1 else BAD_REQUEST_REFUSAL
			if reason == "" and not is_within_reach(action, arguments, player_id):
				reason = "Too far for the shovel."
		elif player_id not in _farm().diggers or _walkers().borrowed.has(player_id):
			reason = BuiltWheels.NO_DIGGER
		elif arguments.size() < 2 or (arguments.size() == 2 and player_id != GameState.HOST_PLAYER_ID):
			reason = BAD_REQUEST_REFUSAL
	# Slice 336: rover work (at a cell, or moving a rover) does not run for a
	# locked host rover. Other work (the bench, the board) is not the rover's.
	if reason == "" and (action in AT_CELL or action.begins_with(&"move_rover")) and _farm().has_method(&"tractor_locked") and _farm().tractor_locked(GameState.ROVER) and player_id == GameState.HOST_PLAYER_ID and _farm().rover_for(player_id) == GameState.ROVER and not _walkers().is_out(player_id) and not _walkers().is_riding(player_id):
		reason = GameState.TRACTOR_LOCK_TEXT
	if reason == "" and Shuttle.is_away_place(_farm().place_of(player_id)) and not action in ON_A_MOON \
			and not action.begins_with(&"side_"):  # Each quest checks the sender's walker.
		reason = MOON_REFUSAL
	if reason == "" and not shovel and (action in AT_ANIMALS or player_id != _farm().local_player_id) and not is_within_reach(action, arguments, player_id):
		if action in AT_ANIMALS:
			reason = "Move closer to the animals."
		elif _builds_while_away(action, player_id):
			reason = AWAY_REFUSAL
			CoopSession.note_refusal(player_id, "refused %s: the rover is away from the farm" % action)
		else:
			reason = FAR_REFUSAL
			CoopSession.note_refusal(player_id, "refused %s: too far from the rover" % action)
	if reason == "":
		reason = _guest_reach_reason(player_id, action, arguments)
	if reason != "":
		return refusal(action, reason)
	# Scripts may still collect the base find directly. A client must play an odd find.
	if action == &"take_forage" and arguments[1] == GameClock.get_day_index() and ForageBar.lucky(_farm().world_seed, arguments[1], arguments[0], Forage.early_dew()):
		var why: String = _farm()._forage_problem(arguments[0], arguments[1], player_id)
		return why if why != "" else "Take a closer look first."
	# A flight does not wake a bed. A landing that paid may move a quest on; a refusal never does.
	if action in [&"start_kite", &"steer_kite", &"stop_kite", &"land_kite"]:
		var was_up: bool = _farm().kite_air.has(player_id)
		var kite_result: Variant = _farm().callv(action, arguments + [player_id])
		if action == &"land_kite" and was_up and not _farm().kite_air.has(player_id):
			var nobody: Array[String] = []
			_farm().update_quests(nobody, false)
		return kite_result
	var passed: Array = arguments.duplicate()
	# Fetch has no quest steps and never wakes a sleeper.
	if action in [&"fetch_throw", &"fetch_catch", &"swing_shoe", &"pitch_shoe", &"stop_pitch"]:
		return _farm().callv(action, passed + [player_id])
	# Naming, weighing, cleaning or cutting a stone moves no quest. A refusal changes nothing,
	# except a cut under the wrong name, which only takes that name off.
	if action in [&"name_gem", &"weigh_gem", &"clean_gem", &"cut_gem", &"gem_case_put", &"gem_case_take"]:
		var answered: String = _farm().callv(action, passed + [player_id])
		if GemCutting.worked(answered):
			CoopBeds.get_up(player_id)
		return answered
	if action in [&"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"test_tool"]:
		var smithed: String = _farm().callv(action, passed + [player_id])
		if Smithing.worked(smithed):
			CoopBeds.get_up(player_id)
		return smithed
	# Setting, unsetting and carrying a gem cost nothing and pay no practice.
	if action in [&"set_gem", &"unset_gem", &"carry_tool"]:
		var fitted: String = _farm().callv(action, passed + [player_id])
		if fitted == "":
			CoopBeds.get_up(player_id)
		return fitted
	# A sale changes credits. A refused one pays nothing, wakes nobody and updates no quest, but a gem
	# sold under the wrong name loses that name.
	if action in [&"sell_to_buyer", &"sell_gem", &"fill_gem_order"]:
		var sale: Dictionary = _farm().callv(action, passed + [player_id])
		if sale.ok:
			CoopBeds.get_up(player_id)
			var nobody: Array[String] = []
			_farm().update_quests(nobody, false)
		return sale
	if action == &"put_in_basket":
		var put: String = _farm().callv(action, passed + [player_id])
		if put == "":
			CoopBeds.get_up(player_id)
			var nobody: Array[String] = []
			_farm().update_quests(nobody, false)
		return put
	# A refused beach action must never wake a player or update quests.
	if action in [&"take_flat_stone", &"skip_stone", &"read_bottle", &"stamp_castle"]:
		passed.append(player_id)
		var thrown: String = _farm().callv(action, passed)
		if action in [&"skip_stone", &"read_bottle", &"stamp_castle"] and thrown == "":
			var nobody: Array[String] = []
			_farm().update_quests(nobody, false)
		return thrown
	# The box can be old. It is the test on the bench that must be fresh.
	if action == &"test_curio":
		var test_id: String = passed[1].get_slice("@", 0)
		if test_id.is_empty() or passed[1] != "%s@%d" % [test_id, GameClock.get_day_index()]:
			return refusal(action, CurioCase.line("fresh"))
		passed[1] = test_id
	# Whoever does something is up, but for what can be done from bed.
	var stale: bool = action in BELOW_ONLY and _farm().place_of(player_id) in [ZonePresence.FARM, ZonePresence.DOME]
	if not action in NO_WAKE and not stale:
		CoopBeds.get_up(player_id)
		if action != &"get_up" and _farm().has_method(&"forget_car_bed"):
			_farm().forget_car_bed(player_id)
	if action == &"start_minigame":
		var start_place: String = str(passed[0])
		var claimed: String = str(passed[1])
		if not start_place in CoopWatch.PLACES:
			return refusal(action, "Unknown mini-game station.")
		var recorded: String = ""
		if claimed != "" and MinigameHelper.host_allows(player_id, claimed, start_place, _session(), _farm(), _walkers(), _rovers(), _watch()):
			recorded = claimed
		_record_round_helper(player_id, start_place, recorded)
		return { "ok": true, "helper": recorded }
	var scored: bool = action in SCORED
	# The bench's score works on the instrument's next calibration; the relay's
	# is handed to the farm with the seat, and the wheel nuts' with the service.
	var bench: bool = action == &"calibrate_at_bench"
	var seat: bool = action == &"slot_spool_into_relay"
	var service: bool = action == &"service_wheels"
	var setup: bool = action in [&"setup_tractor", &"setup_robot", &"calibrate_ride", &"calibrate_digger"]
	var own_count: int = _own_count(action)
	if scored and passed.size() == own_count + 2:
		passed.pop_back()
	elif action == &"build_block_stack" and passed.size() == own_count + 1:
		passed.pop_back()
	var given_score: int = MinigameScore.SKIPPED
	var score: int = MinigameScore.SKIPPED
	var sent: bool = scored and passed.size() > own_count
	if sent:
		# Never the sender's number as it came: the host's cut of it.
		# problem() has let only a whole number through. If this is ever reached
		# without that check, anything else is no score at all.
		var last: Variant = passed.pop_back()
		if last is int or last is float:
			given_score = int(last)
			if bench:
				score = MinigameScore.allowed(_farm(), str(passed[0]), player_id, given_score)
			elif seat:
				score = MinigameScore.seat_allowed(_farm(), player_id, given_score) if given_score >= 0 else MinigameScore.SKIPPED
			elif setup:
				score = clampi(given_score, MinigameScore.SKIPPED, MinigameScore.MAX_SCORE)
			elif service:
				score = MinigameScore.service_allowed(_farm(), player_id, given_score) if given_score >= 0 else MinigameScore.SKIPPED
	if action == &"build_block_stack" and not QuestEngine.has_minigame_step(_farm(), MinigameScore.WRING_THE_BLOCKS, "", player_id):
		# Wring the Blocks' score is the sender's own number: the host does not
		# play the game again, and does not see the blocks picked on the screen
		# (it builds the length from the pieces it holds). So it is taken only
		# where it can count, for a player with an open step that carries the
		# game. Anywhere else the build is a skip, whatever was sent.
		passed[1] = MinigameScore.SKIPPED
	var place: String = MinigameHelper.place_for_action(action)
	var verified_helper: String = ""
	var before_xp: Dictionary = {}
	if place != "":
		var recorded_helper: String = _take_round_helper(player_id, place)
		if recorded_helper != "" and recorded_helper != player_id and MinigameHelper.in_session(_session()) and recorded_helper in _session().players:
			verified_helper = recorded_helper
			before_xp = (_farm().player_skill_xp.get(player_id, {}) as Dictionary).duplicate()
	var player_index: int = _player_index(action)
	if player_index >= 0:
		# A cancel ID or the ID shown on a panel can follow the host-supplied player.
		passed.insert(player_index, player_id)
	if seat or service or setup:
		# Thread the Spool and Torque to Spec: SKIPPED unless this player has an
		# open step that carries the game (MinigameScore.seat_allowed,
		# service_allowed).
		passed.append(score)
	if bench:
		MinigameScore.arm(_farm(), str(passed[0]), score)
	var walk_before: Dictionary = WalkAreaXp.before(_farm(), player_id, action, arguments)
	_leave_mine_cart(player_id, action)
	var result: Variant
	if not shovel and action in [&"dig", &"fill"]:
		var off: bool = arguments[2] if arguments.size() == 3 else MinigameSettings.mode() == MinigameSettings.Mode.OFF
		result = _farm().digger_pass(arguments[0], arguments[1], action == &"dig", player_id, off)
		if result == "":
			_walkers().mining_pose(player_id, "digger", "", str(action))
	elif shovel and action == &"dig":
		result = _farm()._dig(arguments[0], player_id, false)
	else:
		# A new round has its own winnings. The goat's start is also sent to hold a turn, and her tickets are never dealt twice.
		if str(action).ends_with("_start") and action != &"asterisk_start":
			_got.erase("%s/%s" % [player_id, str(action).replace("_start", "_finish")])
		var held: Dictionary = Winnings.held(_farm(), player_id) if action in Winnings.FINISHES else {}
		result = (self if action in DONE_HERE else _farm()).callv(action, passed)
		# Counted before the quests look: what they pay is theirs to tell.
		if not held.is_empty() and result is Dictionary and result.get("ok", false):
			var key: String = "%s/%s" % [player_id, action]
			var more: Dictionary = Winnings.since(_farm(), player_id, held)
			var before: Array = _got.get(key, [])
			# A finish asked again is answered from the farm's receipt and pays nothing more,
			# so what the first answer gave still stands.
			if not more.is_empty() or before.is_empty() or before[0] != sent_as:
				_got[key] = [sent_as, more]
	if action == &"skip_first":
		return result
	if action in [&"npc_joke", &"snow_start", &"snow_cancel", &"snow_remove", &"drive_cart", &"buy_cart", &"mug_start", &"egg_start", &"frost_start", &"core_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"pollen_step", &"bath_start", &"bath_rub", &"wash_start", &"wobble_start", &"wobble_step", &"wobble_help", &"puff_start", &"knock_start", &"shape_start", &"mug_cancel", &"egg_cancel", &"frost_cancel", &"core_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"puff_sail", &"puff_help", &"knock_cancel", &"shape_cancel", &"forage_start", &"forage_cancel", &"mine_start", &"mine_cancel", &"marble_start", &"marble_cancel", &"marble_finish", &"cook_start", &"cook_cancel", &"tame_start", &"tame_step", &"tame_cancel"] or (action in [&"forage_finish", &"mine_finish", &"cook_finish", &"tame_finish"] and not result.ok):
		return result
	if action in [&"pole_start", &"pole_finish", &"pole_cancel", &"pole_color", &"take_spare_pole", &"fish_cancel", &"gnat_jar"] or (action == &"let_gnats_go" and result != ""):
		return result
	if action == &"star_picture" and result != "":
		return result  # A refused picture cannot advance a quest.
	if action == &"wash_finish" and not result.get("paid", false):
		return result
	if action in [&"snow_finish", &"mend_crockery", &"mug_finish", &"egg_finish", &"frost_finish", &"core_finish", &"asterisk_finish", &"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish", &"wash_finish", &"wobble_finish", &"puff_finish", &"knock_finish", &"shape_finish", &"shape_quick"]:
		# A mend may move a quest on; a refusal never does.
		if result["ok"]:
			var nobody: Array[String] = []
			_farm().update_quests(nobody, false)
		return result
	if action == &"patch_suit":
		if result == "":
			# A level may have come from the suit's skill.
			var none_here: Array[String] = []
			_farm().update_quests(none_here, false, {})
		return result
	if setup or action in [&"build_ride", &"build_digger", &"open_stray_case", &"overhaul_tractor", &"overhaul_robot", &"play_it_back", &"mend_lamps"] or (action in [&"npc_show", &"dig_survey_nail"] and result != ""):
		return result
	if action == &"burrow_last":
		if result["ok"]:
			_walkers().session.invite_burrow(_walkers().area_poses(BurrowEnd.ID).keys(), player_id)
		return result
	WalkAreaXp.pay(_farm(), player_id, action, arguments, walk_before, result)
	if action == &"solve_false_weight":
		return result
	if action in [&"take_skill_step", &"return_skill_step", &"coffee_shift", &"npc_conversation", &"npc_prompt", &"report_place", &"use_airlock", &"climb_slab", &"chart_echo", &"land_long_jump", &"sit_seesaw", &"push_seesaw", &"leave_seesaw"]:
		# Travel, talks, slab practice, echo charts, the long jump and the seesaw have no quest steps.
		return result
	if bench:
		# A refusal zeroes nothing, so the factor is taken back here.
		MinigameScore.disarm(_farm(), str(passed[0]))
		if sent and result is Dictionary and result.has("as_left"):
			# What the host counted, for the sender's screen. A copy: the farm's
			# own record is kept as it is, with no new field.
			result = (result as Dictionary).duplicate()
			result[MinigameScore.RECORD_KEY] = score
	# The quests only watch: after anything a player did, they look again. New
	# ones are offered in the morning, not on top of this command's own line.
	# A graded bench round already checked the quests before advancing the clock.
	# A skipped round (given_score < 0) never counts for quest grades or helper XP.
	var bench_round: bool = bench and given_score >= 0 and score != MinigameScore.SKIPPED and result is Dictionary and result.has("as_left")
	var played: Dictionary = {}
	# Wring the Blocks: the stack's score is the action's own argument, and the
	# farm's answer holds it cut to 0 to 100, or as a skip where the player has
	# no open step for it (above) or played another length than today's. A skip
	# (or a refusal) tells nothing.
	if action == &"build_block_stack" and result is Dictionary and int(result.get("score", MinigameScore.SKIPPED)) >= 0:
		played = QuestEngine.played_game(MinigameScore.WRING_THE_BLOCKS, "", player_id, int(result["score"]))
	# Thread the Spool: a score the host counted, for a spool that went in.
	if seat and given_score >= 0 and score != MinigameScore.SKIPPED and result is bool and result:
		played = QuestEngine.played_game(MinigameScore.THREAD_THE_SPOOL, "", player_id, score)
	# Torque to Spec: a score the host counted, for a service that was done
	# (the farm's answer is "" then, and why not otherwise).
	if service and given_score >= 0 and score != MinigameScore.SKIPPED and result is String and result == "":
		played = QuestEngine.played_game(MinigameScore.TORQUE_TO_SPEC, "", player_id, score)
	var round_counted: bool = bench_round or not played.is_empty()
	var none: Array[String] = []
	if not bench_round or not MinigameScore.is_graded(score):
		_farm().update_quests(none, false, played)
	if verified_helper != "" and round_counted:
		MinigameHelper.award_helper_xp(_farm(), player_id, verified_helper, before_xp, MinigameHelper.skills_for_action(action))
	return result


## Keep the cell for reach, even when it was the far end of a building.
func remove_structure(cell: Vector3i, expected_origin: Vector3i, expected_kind: String, player_id: String) -> String:
	if cell.y != 0:
		return "Nothing is built here."
	var farm := _farm()
	var origin := Structures.find_origin(Vector2i(cell.x, cell.z), farm.structures)
	if origin == Structures.NO_ORIGIN:
		return "Nothing is built here."
	if expected_origin != Vector3i(origin.x, 0, origin.y) or farm.structures[origin].kind != expected_kind:
		return "The building changed. Try again."
	return farm.remove_structure(cell, player_id)


## The source of a carry is its origin. Another piece may cover it by the time we hear.
func move_structure(from_cell: Vector3i, to_cell: Vector3i, rot: int, expected_kind: String, day_built: int, player_id: String) -> String:
	if from_cell.y != 0 or to_cell.y != 0:
		return "Nothing can be built here."
	var farm := _farm()
	var record: Dictionary = farm.structures.get(Vector2i(from_cell.x, from_cell.z), {})
	if record.is_empty() or record.kind != expected_kind or record.get("day_built", 0) != day_built:
		return "The building changed. Try again."
	return farm.move_structure(from_cell, to_cell, rot, player_id)


## The price at the press is only a check. The farm still works out what to take.
func plant_crop(cell: Vector3i, crop_id: String, offset_steps: int, shown_cost: int, player_id: String) -> String:
	var farm := _farm()
	if crop_id == "":
		crop_id = farm.current_seed()
	if shown_cost != farm.seed_cost(crop_id):
		return "The seed price changed. Try again."
	return farm.plant_crop(cell, crop_id, offset_steps, player_id)


## Only the Seed Stock count changes, when the last spice runs out or a new one arrives.
func hydro_plant(slot: int, crop_id: String, shown_seeds: int, player_id: String) -> String:
	var farm := _farm()
	var crop: Dictionary = DataManager.get_record(&"hydro_crops", crop_id, "crops")
	if not crop.is_empty() and shown_seeds != int(HydroRules.needs(farm, crop).get(HydroRules.SEED, 0)):
		return "The seed count changed. Try again."
	return farm.hydro_plant(slot, crop_id, player_id)


## Host: a guest used an air station, an air tank or the vent map (WalkAreaXp.aid). The air and the
## map are the guest's own screen's; this only pays, once a visit for each. execute() has checked
## that they stand by it. "" also when it was paid before: there is nothing to tell them.
func use_walk_aid(area_id: String, object_id: String, player_id: String) -> String:
	WalkAreaXp.aid_used(_farm(), player_id, WalkArea.get_area(area_id), object_id, Time.get_ticks_msec())
	return ""


func _near_animals(action: StringName, group_id: String, player_id: String) -> bool:
	var farm := _farm()
	if farm.place_of(player_id) != ZonePresence.FARM or not farm.in_transit_of(player_id).is_empty() \
			or _walkers().is_in_area(player_id) or not farm.animal_group_exists(group_id):
		return false
	var at: Variant = farm.standing_at(player_id)
	if not at is Vector3:
		return false
	var home: String = farm.animal_group(group_id).home_kind
	var spot: Vector3 = WildAnimals.HOME_SPOTS[home]
	if action == &"collect_animal_find":
		spot += WildAnimals.FIND_OFFSETS[home]
	return Vector2(at.x - spot.x, at.z - spot.z).length() <= WildAnimals.INTERACT_REACH_M


## Where a guest has to be for what only their own screen used to check. The host
## is left out: its screen is the check.
func _guest_reach_reason(player_id: String, action: StringName, arguments: Array) -> String:
	return "" if player_id == _farm().local_player_id else reach_reason(player_id, action, arguments)


## The same check for any player. A guest's own copy asks it to explain an answer that came
## back without a reason.
func reach_reason(player_id: String, action: StringName, arguments: Array) -> String:
	match action:
		&"calibrate_at_bench":
			# The dome and tunnel benches, the phone's Loom, or the rover on the field pad.
			if _farm().place_of(player_id) != ZonePresence.FARM or _farm().phone_loom_problem() == "":
				return ""
			if str(arguments[0]) in _farm().FIELD_CAL_IDS and _farm().rover_parked_within(player_id,
					Vector3(StationLayout.FIELD_CAL_PAD.x, 0.0, StationLayout.FIELD_CAL_PAD.y), RoverFuel.BAY_REACH_M):
				return ""
			return "Use the calibration bench in the dome."
		&"start_minigame":
			if arguments[0] == CoopWatch.ROVER and _walkers().is_out(player_id) and not _farm().beside_any_rover(player_id):
				return "Stand on foot beside the rover."
		&"sell_harvest_to_lin":
			if _farm().place_of(player_id) != ZonePresence.FARM \
					or not _farm().rover_parked_within(player_id, BramBay.pose().origin, RoverFuel.BAY_REACH_M):
				return "Drive your rover into Bram's bay first."
		&"buy_from_kestrel":
			if _farm().place_of(player_id) != ZonePresence.DOME:
				return "Kestrel sells at the dome airlock."
	return ""


## Animal chores need a known position by the group. For cell actions, true unless
## `action` acts at a cell farther from the player's farm rover than a
## player in it reaches. Where the rover is not known or is in the tunnels, there is
## no reach to hold to: a player on foot acts where they stand (CoopWalkers), so it is allowed.
func is_within_reach(action: StringName, arguments: Array, player_id: String = "") -> bool:
	if action in AT_ANIMALS:
		return arguments.size() == 1 and arguments[0] is String \
				and _near_animals(action, arguments[0], player_id if player_id != "" else _farm().local_player_id)
	if action in [&"mine_fissure", &"hit_boulder"]:
		return arguments.size() != 1 or _near_ore(action, StringName(str(arguments[0])), player_id)
	var moving := action == &"move_structure"
	var placing := action == &"place_structure"
	if (moving or placing) and (problem(action, arguments) != "" or (placing and arguments[1] == "")):
		return false
	if not action in AT_CELL or arguments.is_empty() or not arguments[0] is Vector3i:
		return true
	if _walkers().is_in_zone(player_id):
		return false
	var farm: Node = _farm()
	var origin := Structures.NO_ORIGIN
	var kind: String = ""
	var source_rot: int = 0
	if moving:
		var source: Vector3i = arguments[0]
		origin = Structures.find_origin(Vector2i(source.x, source.z), farm.structures)
		if origin == Structures.NO_ORIGIN:
			return false
		var record: Dictionary = farm.structures[origin]
		if not record.get("kind") is String or record["kind"] == "":
			return false
		kind = record["kind"]
		source_rot = int(record.get("rot", 0))
	elif placing:
		kind = arguments[1]
	var stand := Vector2(INF, INF)
	if action in CoopWalkers.ON_FOOT and _walkers().is_out_on_farm(player_id):
		var pose: Variant = _walkers().out.get(player_id, [])
		if not pose is Array or (pose as Array).size() < 3:
			return action not in [&"dig", &"fill"]
		stand = Vector2((pose as Array)[0], (pose as Array)[2])
		if action in [&"dig", &"fill"]:
			var cell: Vector3i = arguments[0]
			return Terrain.cell_at(stand) != Vector2i(cell.x, cell.z) and _near_cell(cell, stand, SHOVEL_REACH_M)
	else:
		var who: String = player_id if player_id != "" else farm.local_player_id
		var rover_id: String = _walkers().borrowed.get(who, farm.rover_for(who))
		# Slice 343: a guest whose rover is away (the tunnels, lent out) has no farm to build on;
		# other cell actions are judged elsewhere, and a rover not yet placed has no reach to hold to.
		if farm.rover_is_away(rover_id):
			return not action in BUILD_AT_CELL  # slice 352: every build/edit, not only place/move
		if not farm.rover_transforms.has(rover_id):
			return true
		var rover: Vector3 = farm.parked_rover_transform(rover_id).origin
		stand = Vector2(rover.x, rover.z)
	if moving and not _near_footprint(origin, kind, source_rot, stand):
		return false
	if moving or placing:
		var target: Vector3i = arguments[1] if moving else arguments[0]
		return _near_footprint(Vector2i(target.x, target.z), kind, arguments[2], stand)
	return _near_cell(arguments[0], stand)


## The farm's fissure or boulder `id` is as near the player's rover as a cell must be, with room
## for lag. An unknown name is left to the farm's own refusal; a rover not yet placed has no reach
## to hold to.
func _near_ore(action: StringName, id: StringName, player_id: String) -> bool:
	var farm: Node = _farm()
	if not id in (GameState.FISSURES if action == &"mine_fissure" else GameState.BOULDERS):
		return true
	var who: String = player_id if player_id != "" else farm.local_player_id
	var rover_id: String = _walkers().borrowed.get(who, farm.rover_for(who))
	if farm.rover_is_away(rover_id):
		return false
	if not farm.rover_transforms.has(rover_id):
		return true
	var rover: Vector3 = farm.parked_rover_transform(rover_id).origin
	var stand := Vector2(rover.x, rover.z)
	var reach: float = CELL_REACH_M + CoopWalkers.LAG_SLACK_M
	if action == &"mine_fissure":
		return stand.distance_to(OreFissure.SPOTS[GameState.FISSURES.find(id)]) <= reach
	var gap: Vector2 = (stand - FarmBoulders.position_of(id, farm.world_seed)).abs() - FarmBoulders.half_size(id)
	return gap.max(Vector2.ZERO).length() <= reach


## True when is_within_reach refused `action` because the player's rover is away, not far:
## a build at a cell, judged by the rover (not on foot), with that rover away.
func _builds_while_away(action: StringName, player_id: String) -> bool:
	if not action in BUILD_AT_CELL or _walkers().is_out_on_farm(player_id):
		return false
	var rover_id: String = _walkers().borrowed.get(player_id, _farm().rover_for(player_id))
	return _walkers().is_in_zone(player_id) or _farm().rover_is_away(rover_id)


## The footprint's near edge can be in reach while its origin is farther away.
func _near_footprint(origin: Vector2i, kind: String, rot: int, stand: Vector2) -> bool:
	for cell: Vector2i in Structures.footprint(origin, kind, rot):
		if _near_cell(Vector3i(cell.x, 0, cell.y), stand):
			return true
	return false


func _near_cell(cell: Vector3i, stand: Vector2, reach: float = CELL_REACH_M) -> bool:
	var middle := Vector2((cell.x + 0.5) * Terrain.CELL_M, (cell.z + 0.5) * Terrain.CELL_M)
	return middle.distance_to(stand) <= reach


## The player's line for a request that failed problem(): it names the argument that was
## rejected when problem() did. The technical reason (with the action id) is only printed.
func _bad_request(action: StringName, technical: String) -> String:
	print("FarmCommands: refused %s: %s" % [action, technical])
	var named: RegEx = RegEx.create_from_string("has a bad (\\w+)\\.")
	var found: RegExMatch = named.search(technical)
	return bad_argument_text(found.get_string(1)) if found != null else BAD_REQUEST_REFUSAL


## "That request was rejected: its units were not accepted." for the argument `argument`.
func bad_argument_text(argument: String) -> String:
	return BAD_ARGUMENT_REFUSAL % argument.replace("_", " ")


## What someone on foot reads for `action` when the farm does not take it from them. The pump
## and Bram's standards say what is needed and the price; the rest use the on-foot line,
## or the tractor's errand while the host's tractor is still locked. The farm's keys ask here
## too: E with nothing in reach needs no tractor.
func on_foot_line(action: StringName, arguments: Array, player_id: String) -> String:
	if _walkers().is_in_zone(player_id):
		return CoopWalkers.REFUSAL
	var errand: String = _farm().tractor_errand_line(player_id)
	var need: String = errand if errand != "" else "Get in the rover first."
	match action:
		&"buy_pump":
			return "On foot. The pump costs %d CR, bought with the rover at the aquifer crate. %s" % [AquiferDepth.PUMP_COST_CREDITS, need]
		&"buy_standard":
			# Only what Bram's panel offers has a price to quote; anything else would read "0 CR".
			var id: String = str(arguments[0]) if not arguments.is_empty() else ""
			var price: String = _farm().standard_price_text(id, player_id) if _farm().bram_catalog().has(id) else ""
			return "On foot. Bram's standard%s is sold at his stall. Walk to Bram's bay.%s" % [" (%s)" % price if price != "" else "", " " + errand if errand != "" else ""]
		&"interact":
			return "There is nothing to use here. Walk up to a person, a board or a machine."  # [PLACEHOLDER]
	return "On foot. " + errand if errand != "" else CoopWalkers.REFUSAL


## Why these can't be asked for, or "". The values are GameState's to judge.
func problem(action: StringName, arguments: Array) -> String:
	if not action in ACTIONS:
		return "'%s' is not a farm command." % action
	var expected: Array = _method(action)["args"]
	var given: int = arguments.size()
	var player_index: int = _player_index(action)
	if action in PANEL_TARGETS:
		if player_index >= 0:
			expected = expected.duplicate()
			expected.remove_at(player_index)
		if given == expected.size() - 1:
			expected = expected.slice(0, given)
		elif given == expected.size() and arguments[-1] is String and arguments[-1] == "":
			return "'%s' needs the ID shown on the panel." % action
	elif player_index >= 0:
		expected = expected.slice(0, player_index)
	if action in [&"dig", &"fill"] and given in [2, 3]:
		if not arguments[1] is int or arguments[1] < 0 or arguments[1] > 3 or (given == 3 and not arguments[2] is bool):
			return "Invalid digger heading or mode."
		given = 1
	if action == &"asterisk_finish" and given == 3:
		if typeof(arguments[2]) != TYPE_INT or arguments[2] < 1:
			return "'asterisk_finish' has a bad count."
		given = 2
	if action == &"calibrate_digger" and (given == 0 or not arguments[0] is int or arguments[0] < 0 or arguments[0] > MinigameScore.MAX_SCORE):
		return "'calibrate_digger' has a bad score."
	if action == &"calibrate_ride" and arguments.size() >= 2 and arguments[0] == MineCart.ID:
		if not arguments[1] is int or arguments[1] < MinigameScore.SKIPPED or arguments[1] > MinigameScore.MAX_SCORE:
			return "'calibrate_ride' has a bad score."
	if action in SCORED:
		if given == expected.size() + 2:
			if typeof(arguments[-1]) != TYPE_STRING:
				return "'%s' has a bad helper." % action
			if typeof(arguments[-2]) != TYPE_INT:
				return "'%s' has a bad score." % action
			given -= 2
		elif given == expected.size() + 1:
			if typeof(arguments[-1]) != TYPE_INT:
				return "'%s' has a bad score." % action
			given -= 1
	elif (CaveJobs.is_action(action, "start") or action in [&"marble_start", &"knock_start", &"mug_start", &"egg_start", &"core_start", &"frost_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"bath_start", &"wash_start", &"wobble_start", &"puff_start"]) and given == expected.size() + 1:
		if typeof(arguments[-1]) != TYPE_INT or arguments[-1] >= 0:
			return "'%s' has a bad page." % action
		given -= 1
	elif (action in STAGED or LatePress.has_key(action, arguments)) and given == expected.size() + 1:
		if typeof(arguments[-1]) != TYPE_STRING:
			return "'%s' has a bad stage." % action
		given -= 1
	elif action == &"build_block_stack" and given == expected.size() + 1:
		if typeof(arguments[-1]) != TYPE_STRING:
			return "'%s' has a bad helper." % action
		given -= 1
	if given != expected.size():
		return "'%s' takes %d arguments, not %d." % [action, expected.size(), arguments.size()]
	for i: int in expected.size():
		if typeof(arguments[i]) != expected[i]["type"]:
			return "'%s' has a bad %s." % [action, expected[i]["name"]]
	return ""


## `reason`, shaped as the action's own answer. "no_answer" tells a screen
## that this is not GameState's answer, so it may try again.
func refusal(action: StringName, reason: String) -> Variant:
	match (_method(action)["return"]["type"] as int) if action in ACTIONS else TYPE_STRING:
		TYPE_BOOL:
			return false
		TYPE_INT:
			return 0
		TYPE_FLOAT:
			return -1.0
		TYPE_DICTIONARY:
			return { "ok": false, "refused": true, "no_answer": true, "reason": reason }
	return reason


## What a rover reports every tick. The host measures the rovers it simulates, so
## these are not actions: a guest can't send them, and its own rover changes nothing.
func rover_drove(meters: float, rover_id: String = "") -> void:
	if not guest:
		_farm().add_rover_usage(meters, _farm().local_player_id, rover_id)


func rover_uplink(rover_id: String, has_los: bool) -> void:
	if not guest:
		_farm().set_rover_uplink(rover_id, has_los)


func rover_parked(rover_id: String, at: Transform3D) -> void:
	if not guest:
		_farm().park_rover(rover_id, at)


func rover_at(rover_id: String, at: Vector3, speed_mps: float) -> void:
	if not guest:
		_farm().watch_sentinel(rover_id, at, speed_mps)
		_farm().watch_vents(rover_id, at, _farm().local_player_id)


## Where the host puts the player among the action's arguments, or -1.
func _player_index(action: StringName) -> int:
	var args: Array = _method(action)["args"]
	for i: int in args.size():
		if args[i]["name"] in PLAYER_ARGUMENTS:
			return i
	return -1


## How many arguments of its own the action takes, the player's left out.
func _own_count(action: StringName) -> int:
	return _player_index(action) if _player_index(action) >= 0 else (_method(action)["args"] as Array).size()


func _method(action: StringName) -> Dictionary:
	var doer: Node = self if action in DONE_HERE else _farm()
	return _methods_of(doer.get_script() as GDScript).get(action, {})


## `script`'s own functions by name. The engine builds a new list of them each time it is
## asked, and GameState's is long, so every script is asked once.
static func _methods_of(script: GDScript) -> Dictionary:
	var id: int = script.get_instance_id()
	if not _method_tables.has(id):
		_tables_built += 1
		var table: Dictionary = {}
		for method: Dictionary in script.get_script_method_list():
			var called := StringName(method["name"])
			if not table.has(called): # the first is the script's own, before its parents'
				(method["args"] as Array).make_read_only()
				method.make_read_only()
				table[called] = method
		_method_tables[id] = table
	return _method_tables[id]


func _farm() -> Node:
	return state if state != null else GameState


func _session() -> Node:
	return session if session != null else CoopSession


func _walkers() -> Node:
	return walkers if walkers != null else CoopWalkers


func _rovers() -> Node:
	return rovers if rovers != null else CoopRovers


func _watch() -> Node:
	return watch if watch != null else CoopWatch


## Clears host-side recorded round helpers (for one player, or everyone when "").
func clear_round_helpers(player_id: String = "") -> void:
	if player_id == "":
		_round_helpers.clear()
		return
	var prefix: String = player_id + "|"
	for key: Variant in _round_helpers.keys():
		var k: String = str(key)
		if k.begins_with(prefix) or str(_round_helpers[key]) == player_id:
			_round_helpers.erase(key)


func _record_round_helper(player_id: String, place: String, helper_id: String) -> void:
	var key: String = "%s|%s" % [player_id, place]
	if helper_id == "":
		_round_helpers.erase(key)
	else:
		_round_helpers[key] = helper_id


func _take_round_helper(player_id: String, place: String) -> String:
	var key: String = "%s|%s" % [player_id, place]
	var recorded: String = str(_round_helpers.get(key, ""))
	_round_helpers.erase(key)
	return recorded
