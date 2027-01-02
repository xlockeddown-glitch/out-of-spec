extends Node
## Who is out of the rover and where they walk. The host says who is out, checks
## where they say they are and tells everyone. Alone it only says whether the
## player is out. Nothing is saved: a loaded farm has everyone in the rover.
## Autoloaded as `CoopWalkers`.
##
## A pose is [x, y, z, yaw, speed in m/s].

## Everyone was put back in without a word: a load, a join or leaving the host's farm.
signal forgotten
signal loan_changed

## Out and in are this near the rover's middle: what the tunnel pad asks of it.
const REACH_M: float = 6.0
## Hips in the tractor's visual frame. The rear passenger looks back over the bed.
const CREW_SEATS: int = 3
const SEAT_OFFSETS: Array[Vector3] = [
	Vector3(1.22, 1.38, -0.54),
	Vector3(-1.22, 1.38, -0.54),
	Vector3(0.0, 1.53, 1.94),
]
## A pose that changed is sent this often, and one that did not this often
## [PLACEHOLDER].
const MOVING_MS: int = 50
const STILL_MS: int = 1000
## A guest may go this far at once, and this fast after that: above the walker's
## 4 m/s, for a late message [PLACEHOLDER]. At once is past the 16 m a dig that
## floods the spot sends a walker (the rover's PIT_SEARCH_M).
const BURST_M: float = 18.0
## PhobosWalker running on Mars with the fastest meal.
const AREA_MAX_MPS: float = Walker.SPEED_MPS * Stamina.RUN_MULT * (1.0 + MealBuffs.MAX_MAGNITUDE)
## A walk pose may claim this far past speed × the time since the last one.
## Anything longer is a snap (a flood, a rescue), not walked distance [PLACEHOLDER].
const WALK_SLACK_M: float = 0.05
## Late-message slack on an area move, and how near the start a guest enters [PLACEHOLDER].
const AREA_SLACK_M: float = 1.0
const AREA_ENTRY_M: float = 3.0
## Room for 400 ms of a guest's lag at the fastest rover speed.
const LAG_SLACK_M: float = 4.0
## Above the farm walker's run with the best meal buff (4.0 * 1.8 * 1.15 = 8.28,
## slice 336), for a late message.
const BURST_MPS: float = 9.0
## A guest farther than this from where the host has it goes there. Below
## BURST_M, so the host can always take what is left [PLACEHOLDER].
const SNAP_M: float = 17.0
## No walker is this far above or below the ground [PLACEHOLDER].
const HEIGHT_M: float = 5.0
## A guest silent this long is back in the rover [PLACEHOLDER].
const SILENT_MS: int = 5000
## Host: while a guest's whole link is quiet for this long, it is the link that is silent and not the
## walker, who stays where they are. Back again, they have half of SILENT_MS to say a word [PLACEHOLDER].
const LINK_QUIET_MS: int = 1500
## A returned traveller's screen has this long to load the farm and say a word before
## the silence clock counts: the host's send, the fade and the load come first
## [PLACEHOLDER].
const ARRIVAL_MS: int = 30000
## A guest's own getting out or in holds this long against older word from the
## host [PLACEHOLDER].
const GRACE_MS: int = 1500
const STOPPED_MPS: float = 0.05
const FARTHEST_M: float = 500.0
## What someone on foot may still ask for [ASSUMPTION].
const ON_FOOT: Array[StringName] = [
	&"dig", &"fill", &"harvest_crop",
	&"skip_first",
	&"buy_wide_treads", &"buy_standard", &"buy_ice_studs", &"service_wheels", &"accept_job",
	&"start_station_project", &"bring_station_project", &"hold_station_project", &"visit_station_project",
	&"take_flat_stone", &"skip_stone", &"read_bottle", &"stamp_castle", &"fetch_throw", &"fetch_catch", &"swing_shoe", &"pitch_shoe", &"stop_pitch",
	&"land_long_jump", &"sit_seesaw", &"push_seesaw", &"leave_seesaw",
	&"gnat_jar", &"let_gnats_go", &"start_kite", &"steer_kite", &"stop_kite", &"land_kite",
	&"snow_start", &"snow_finish", &"snow_cancel", &"snow_remove", &"mug_start", &"egg_start", &"core_start", &"asterisk_start", &"display_start", &"grit_start", &"radio_start", &"rabbit_start", &"tortoise_start", &"dew_start", &"pollen_start", &"pollen_step", &"bath_start", &"bath_rub", &"wash_start", &"wobble_start", &"wobble_step", &"wobble_help", &"puff_start", &"knock_start", &"mug_finish", &"egg_finish", &"frost_start", &"core_finish", &"frost_finish", &"asterisk_finish", &"display_finish", &"grit_finish", &"radio_finish", &"rabbit_finish", &"tortoise_finish", &"dew_finish", &"pollen_finish", &"bath_finish", &"wash_finish", &"wobble_finish", &"puff_finish", &"knock_finish", &"shape_quick", &"shape_start", &"shape_finish", &"mug_cancel", &"egg_cancel", &"core_cancel", &"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"puff_sail", &"puff_help", &"knock_cancel", &"shape_cancel", &"mend_crockery", &"chart_echo", &"climb_slab", &"open_stray_case", &"solve_false_weight", &"patch_suit", &"dig_survey_nail", &"take_forage", &"forage_start", &"forage_finish", &"forage_cancel", &"meet_animal", &"meet_moon_animal", &"grab_drifter", &"setup_tractor", &"overhaul_tractor",
	&"side_step", &"side_read", &"side_answer", &"side_choose",
	&"set_tag_out",
	&"survey_sight", &"survey_look", &"survey_leave_out", &"survey_answer", &"survey_dig",
	&"breakfast_talk", &"breakfast_read", &"breakfast_answer",
	&"second_meet", &"second_ask", &"second_answer", &"star_borrow", &"star_sight", &"star_answer", &"star_picture",
	&"ping_borrow", &"ping_post", &"ping_knob", &"ping_mark", &"ping_look", &"ping_note", &"liar_take", &"liar_count", &"liar_read", &"liar_factor", &"liar_ask", &"liar_choose", &"nana_call", &"nana_choose", &"nana_listen", &"nana_fix", &"nana_aim", &"nana_look", &"echo_enter", &"cupboard_enter", &"pick_sock", &"white_walk_enter", &"nought_enter", &"circus_enter", &"umbra_ride", &"echo_home",
	&"somewhere_talk", &"somewhere_collect", &"somewhere_total", &"somewhere_improve", &"somewhere_stone", &"somewhere_choose",
	&"play_it_back", &"mend_lamps", &"hullabaloo_talk", &"hullabaloo_take", &"hullabaloo_test",
	&"loud_lend", &"loud_correct", &"loud_level", &"loud_power", &"loud_crowd", &"loud_show",
	&"knob_start", &"knob_read", &"knob_predict", &"knob_label", &"knob_log", &"knob_turn", &"knob_choose",
	&"claim_scoop", &"claim_hook", &"claim_weigh", &"claim_plant", &"claim_pull",
	&"well_setup", &"well_bolt", &"well_check", &"well_trim", &"well_valve", &"well_listen", &"well_push", &"well_pipe", &"well_reset", &"well_station", &"well_lean",
	&"river_power", &"river_speed", &"river_listen", &"river_test", &"river_trim", &"river_prove", &"river_set_meter",
	&"plant_filter_check", &"plant_filter_service", &"plant_feed", &"plant_set_range", &"plant_dip", &"plant_zero_level",
	&"plant_balance", &"plant_deliver",
	&"downstream_talk", &"downstream_water", &"downstream_old_one",
	&"pucker_do",
	&"barrel_setup", &"barrel_weight", &"barrel_span", &"barrel_pump", &"barrel_wait", &"barrel_drain", &"barrel_sell",
	&"marmalade_next", &"marmalade_valve", &"marmalade_check", &"marmalade_trim", &"marmalade_listen", &"marmalade_seal", &"marmalade_load", &"marmalade_sell",
	&"door_hold", &"door_grease", &"door_wipe",
	&"coffee_shift", &"coffee_take_order", &"coffee_serve", &"coffee_buy",
	&"read_farm_board",
	&"short_hear", &"short_weigh", &"short_read", &"short_name", &"short_settle",
	&"groundfall_step", &"groundfall_answer", &"sticks_step", &"read_dial",
	&"ring_step", &"ring_answer",
	&"bridge_step", &"bridge_answer", &"bridge_choose",
	&"vote_step", &"vote_choose",
	&"quiet_step", &"quiet_answer",
	&"elevator_call", &"elevator_go", &"elevator_read", &"elevator_answer", &"elevator_look", &"elevator_weigh",
	&"elevator_leave", &"elevator_match", &"elevator_tape", &"elevator_do", &"elevator_doze",
	&"burrow_step",
	&"burrow_probe", &"burrow_bed", &"burrow_settle", &"burrow_walk", &"burrow_round", &"burrow_order", &"burrow_sign",
	&"umbra_view", &"umbra_set", &"umbra_do", &"umbra_answer", &"umbra_match", &"umbra_now", &"umbra_staff", &"umbra_dark",
	&"burrow_probe", &"burrow_bed", &"burrow_settle", &"burrow_walk", &"burrow_round", &"burrow_order", &"burrow_sign", &"burrow_last",
	&"walk_in_step", &"on_behalf_step", &"house_call_step", &"house_call_write", &"lab_visit_step",
	&"put_in_moon_jar", &"take_from_moon_jar", &"sign_moon", &"book_own_moon", &"plant_moon_flag",
	&"maybe_open", &"maybe_hear", &"maybe_hold_bench", &"maybe_read", &"maybe_compare", &"maybe_name_cause", &"maybe_fix", &"maybe_tea", &"maybe_sign_out",
	&"marble_start", &"marble_finish", &"marble_cancel",
	&"cave_core_start", &"cave_core_finish", &"cave_core_cancel",
	&"cave_frost_start", &"cave_frost_finish", &"cave_frost_cancel",
	&"cave_sieve_start", &"cave_sieve_finish", &"cave_sieve_cancel",
	&"mine_start", &"mine_finish", &"mine_cancel", &"cook_cancel", &"sell_fish", &"sell_to_buyer", &"sell_gem", &"fill_gem_order", &"put_in_basket", &"name_gem", &"weigh_gem", &"clean_gem", &"cut_gem", &"gem_case_put", &"gem_case_take", &"forge_tool", &"reforge_tool", &"give_tool", &"scrap_tool", &"test_tool", &"set_gem", &"unset_gem", &"carry_tool", &"fish_cancel", &"pole_start", &"pole_finish", &"pole_cancel", &"pole_color", &"take_spare_pole",
	&"tame_start", &"tame_step", &"tame_finish", &"tame_cancel", &"buy_showpiece", &"buy_pet", &"give_to_station", &"set_active_pet", &"set_pet_help", &"ask_pet_help", &"get_into_rover", &"ride_rover", &"tractor_pick_up", &"tractor_fit", &"tractor_inventory_opened", &"get_up", &"fish_bite", &"fish_reel", &"book_expedition", &"book_long_haul", &"book_shuttle", &"call_recovery_flight", &"check_rover_battery", &"buy_fuel_can", &"check_board_wheel", &"buy_scooter", &"buy_electric_scooter", &"buy_cart", &"build_ride", &"build_digger", &"calibrate_ride", &"calibrate_digger", &"drive_cart", &"pour_fuel", &"dip_fuel_tank", &"calibrate_fuel_gauge", &"stow_fuel_can", &"take_fuel_can", &"order_bulk_fuel", &"pour_into_farm_tank", &"pump_into_tractor", &"pump_into_can", &"prove_pump_meter", &"adjust_pump_meter", &"collect_animal_find", &"collect_animal_gifts", &"feed_animals", &"go_to_bed", &"larder_export", &"larder_seal", &"larder_harvest", &"read_cave_probe", &"read_probe", &"read_station_log", &"report_place", &"set_loadout", &"buy_finish", &"wear_finish", &"shuttle_home", &"take_skill_step", &"return_skill_step", &"spend_xp_certificate", &"set_lab_coat_color", &"set_poncho", &"set_hero", &"npc_conversation", &"npc_prompt", &"talk_to_npc", &"weigh_animal", &"place_structure", &"remove_structure", &"move_structure", &"repair_structure", &"upgrade_structure", &"npc_choose", &"npc_joke", &"npc_gift", &"npc_show", &"buy_substrate", &"accept_mood_quest", &"decline_mood_quest", &"npc_offer_seen",
]
## What someone riding as a passenger may ask for [ASSUMPTION].
const WHILE_RIDING: Array[StringName] = [&"skip_first", &"pole_cancel", &"snow_cancel", &"mug_cancel", &"egg_cancel", &"core_cancel", &"frost_cancel", &"asterisk_cancel", &"display_cancel", &"grit_cancel", &"radio_cancel", &"rabbit_cancel", &"tortoise_cancel", &"dew_cancel", &"pollen_cancel", &"bath_cancel", &"wash_cancel", &"wobble_cancel", &"puff_cancel", &"knock_cancel", &"shape_cancel", &"forage_cancel", &"mine_cancel", &"marble_cancel", &"cave_core_cancel", &"cave_frost_cancel", &"cave_sieve_cancel", &"cook_cancel", &"fish_cancel", &"npc_conversation", &"set_tag_out", &"buy_showpiece", &"buy_pet", &"give_to_station", &"marmalade_sell", &"tame_cancel", &"set_active_pet", &"set_pet_help", &"ask_pet_help", &"hop_off_rover", &"get_up", &"go_to_bed", &"larder_export", &"larder_seal", &"larder_harvest", &"read_cave_probe", &"read_probe", &"check_rover_battery", &"buy_fuel_can", &"check_board_wheel", &"buy_scooter", &"buy_electric_scooter", &"buy_cart", &"build_ride", &"build_digger", &"calibrate_ride", &"calibrate_digger", &"order_bulk_fuel", &"report_place", &"set_loadout", &"buy_finish", &"wear_finish", &"shuttle_home", &"take_skill_step", &"return_skill_step", &"spend_xp_certificate", &"set_lab_coat_color", &"set_poncho", &"set_hero", &"talk_to_npc", &"book_expedition", &"book_long_haul", &"book_shuttle", &"call_recovery_flight", &"npc_choose", &"npc_joke", &"npc_gift", &"npc_show", &"buy_substrate", &"accept_mood_quest", &"decline_mood_quest", &"npc_offer_seen",
	&"put_in_moon_jar", &"take_from_moon_jar", &"sign_moon", &"book_own_moon"]
const REFUSAL: String = "On foot. Get in the rover first."
const RIDING_REFUSAL: String = "Riding as a passenger. Hop off first."
## Zones where a player may walk beside the trip rover (slice 367: the Basalt Tunnels).
## A later zone adds a line.
const TUBE_ACTIONS: Array[StringName] = [
	&"take_find", &"take_find_result", &"place_beacon", &"clear_loose_basalt",
	&"repair_lift", &"use_lift", &"change_depth", &"buy_camp_supplies",
	&"catch_sentinel", &"catch_vent_spider", &"enter_vent", &"leave_zone", &"set_rover_lights",
]
const WALK_ZONES: Array[String] = [ZoneDepth.ZONE, MineDepth.ZONE, AquiferDepth.ZONE, IceDepth.ZONE, VallesDepth.ZONE, OlympusDepth.ZONE, PolarDepth.ZONE]
## What a walker may ask for in each walkable zone, besides ON_FOOT. A new zone adds a line.
const ZONE_ACTIONS: Dictionary = {
	ZoneDepth.ZONE: TUBE_ACTIONS,
	AquiferDepth.ZONE: [
		&"take_find", &"take_find_result", &"repair_lift", &"use_lift", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights", &"buy_pump", &"use_pump", &"shut_valve",
	],
	IceDepth.ZONE: [
		&"take_find", &"take_find_result", &"repair_lift", &"use_lift", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights", &"buy_heater", &"open_test_pod", &"read_cave_probe",
	],
	VallesDepth.ZONE: [
		&"take_find", &"take_find_result", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights",
	],
	OlympusDepth.ZONE: [
		&"take_find", &"take_find_result", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights", &"place_marker",
	],
	PolarDepth.ZONE: [
		&"take_find", &"take_find_result", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights",
	],
	MineDepth.ZONE: [
		&"take_find", &"take_find_result", &"repair_lift", &"use_lift", &"change_depth",
		&"buy_camp_supplies", &"leave_zone", &"set_rover_lights", &"buy_mine_props",
		&"shore_room", &"buy_mine_fan", &"clear_bad_air", &"make_charge_safe", &"unload_mine_cart",
	],
}
## Getting out anywhere off the farm that is not a walkable zone at the rover's depth.
const NOT_HERE: String = "You can't get out here yet."
## The sixth element of a WALK / WALKERS pose for a zone walker: "zone:<zone id>:<depth>",
## with MineCart.TAG after it for someone on a mine cart.
const ZONE_TAG: String = "zone"
const ZONE_BACK: String = ":back"
## WALK carries the last outdoor pose. The host supplies the maze's spawn.
const ICE_ENTRY: String = "zone:ice_caves:hatch"
## A zone walker is this near the level tunnel floor (the pool's hollow is shallower) [PLACEHOLDER].
const ZONE_HEIGHT_M: float = 1.0
## How far a guest may seem to sink into a hall block and still be honest, pressed against it [PLACEHOLDER].
const BLOCK_SLACK_M: float = 0.15

## Player -> pose.
var out: Dictionary = {}
# Cosmetic only. The sixth pose field already carries short place tags.
const FINDER: String = "@finder"
var finders: Dictionary[String, bool] = {}
# The guest may still be waiting for the farm update that says the pack is flat.
const FLAT_GRACE_MS := 4000
var _flat_until: Dictionary[String, int] = {}
## Metres a late message left unused, by player, up to LAG_SLACK_M.
var _walk_spare: Dictionary[String, float] = {}
const RIDE_TAGS := {"@board": FirstWheels.BOARD, "@scooter": FirstWheels.SCOOTER, "@electric": FirstWheels.ELECTRIC, "@trail": FirstWheels.TRAIL, "@atv": FirstWheels.ATV, "@motorcycle": FirstWheels.MOTORCYCLE}
var rolling: Dictionary[String, String] = {}
var last_ride: Dictionary[String, String] = {}
var roads: Dictionary[String, FirstWheels] = {}
signal pick_shown(who: String, room: String, deposit: String, phase: String, mode: int)
var angels: Dictionary[String, Dictionary] = {}
var bath_poses: Dictionary[String, Dictionary] = {}
var gathering: Dictionary[String, Dictionary] = {}
var pollen_shower := -5000
var fetch_streak: Dictionary[String, int] = {}
var scoops: Dictionary[String, Dictionary] = {}
# A reliable pick can arrive before the first cave walker or the cave scene.
var marble_poses: Dictionary[String, String] = {}
var cave_job_poses: Dictionary[String, Dictionary] = {}
var shovels: Dictionary[String, Dictionary] = {}
var pet_poses: Dictionary[String, PetMoment] = {}
var lines: Dictionary[String, Dictionary] = {}  # pose, water point and local start time
## Passenger player id -> farm rover id. Session-only: never saved.
var riding: Dictionary = {}
## A friend can drive a parked tractor until they step out. Ownership never changes.
var borrowed: Dictionary = {}
const ALREADY_DRIVING := "Someone else is driving it."
var suit_lamps: Dictionary = {}
## Players on foot in an on-foot area (WalkArea, slice 320): player -> { "area": String, "pose": Array }.
## Its own pose space: no farm ground checks, and a rover leaving the farm does not clear it.
## WALK and WALKERS carry the area id after the five movement values.
var in_area: Dictionary = {}
## Host: the farm day (GameClock.elapsed_days) on which each player came into the area they are in.
var area_since: Dictionary[String, float] = {}
## Players on foot in a walkable zone (WALK_ZONES), beside the trip rover: player ->
## { "zone": String, "depth": int, "pose": Array }. Apart from `out` and `in_area`, so the
## farm never draws, counts or collides with one. Session-only: never saved. A player is
## never in both `out` and `in_zone`.
var in_zone: Dictionary = {}
## Players who went down a hub hatch on foot: player -> their `in_zone` entry and the "area".
## Session-only: never saved or sent.
var _by_hatch: Dictionary = {}
## Guest: keep the hatch pose while the host still lists us inside.
var _leaving_room: String = ""
var ice_admitted: bool = false
## True while the host is asked, so nobody leaves the farm meanwhile.
var asking: bool = false
## A zone scene's unsaid line for the scene it is rebuilt as: { zone, depth, text }. That
## scene takes it; a load or another session drops it.
var carried_notice: Dictionary = {}
## A paid cup waits at -1 until its buyer is visible. Then it holds the real start time.
const CUP_MS: int = 5000  # [PLACEHOLDER]
## A cup nobody starts is given up after this long. A full shift at the truck's screen is three
## tickets of 90 s, so this leaves time to spare [PLACEHOLDER].
const CUP_WAIT_MS: int = 600000
var _cups: Dictionary[String, int] = {}
## Player -> when the waiting cup was paid for.
var _paid_at: Dictionary[String, int] = {}
## Guest: the walkers were cleared and the host's next word says who still stands.
var _awaits_word: bool = false
## Goes up when this player's own visit to the truck ends, so a late answer pours nothing.
var coffee_visit: int = 0
var coffee_order_visit: int = -1

## Only tests set others.
var session: Node
var farm: Node
var rovers: Node

var _own_changed_at: int = -GRACE_MS
var _own_crew_changed_at: int = -GRACE_MS
var _told_riding_own: bool = false
## The host's word, or a guest's own pose: when it was last sent, and its hash.
var _sent_at: int = -STILL_MS
var _sent_hash: int = 0
var _crew_sent_at: int = -STILL_MS
var _crew_sent_hash: int = 0
var _was_guest: bool = false
## Host: player -> when last heard from.
var _heard_at: Dictionary = {}
## Host: player -> [meters they may still go, when that was].
var _reach: Dictionary = {}
## Host: player -> when their area pose was last accepted.
var _area_at: Dictionary = {}
## Host: player -> [elevator room last heard from or left, when, its doors, where], in memory only
## (slice 531). The doors: room a door leads to -> [the way, when it was last seen open].
var _left_room: Dictionary = {}
## The day `in_zone` was last judged on: the rock map is redrawn each day.
var _zone_day: int = 0
var _grid_key: Array = []
var _blocks: Array[Rect2] = []
var _blocks_key: Array = []
var _grid: PackedStringArray
## Host: who has asked at the hatch and may be down in B Shift, player -> true, until they climb
## out or leave the game (slice 420). A load keeps it: somebody may be standing down there.
var _hatch_pass: Dictionary = {}
## Host: the same for the Quiet House and its front door (slice 422).
var _house_pass: Dictionary = {}
## Host: who walked into The Maybe or the ruin, and so comes out on foot at its door (slice 1237).
var _walked_in: Dictionary = {}
## Host: where a guest on foot was when their farm went quiet, as [spot, ms]. A slow computer can
## take longer than SILENT_MS to open the room behind the door.
var _quiet_at: Dictionary = {}
## And for Burrow End (slice 510).
var _burrow_pass: Dictionary = {}
## And who may go into the singing cave (slice 462).
var _cave_pass: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	start(CoopSession, GameState, CoopRovers)


func _exit_tree() -> void:
	if self == CoopWalkers:  # the game closes; a test's own copy leaves the table alone
		SideRooms.let_go()


func start(with_session: Node, with_farm: Node, with_rovers: Node) -> void:
	session = with_session
	farm = with_farm
	rovers = with_rovers
	session.walked.connect(_on_walked)
	pick_shown.connect(_show_find)
	session.walkers_told.connect(_on_told)
	if session.has_signal(&"pet_told"):
		session.pet_told.connect(_show_pet)
	if session.has_signal(&"pick_told"):
		session.pick_told.connect(pick_shown.emit)
	if session.has_signal(&"line_told"):
		session.line_told.connect(_show_line)
		session.session_closed.connect(_clear_lines)
		session.lost.connect(_clear_lines)
		session.lost.connect(_put_rides_away)
		session.session_closed.connect(_put_rides_away)
	if session.has_signal(&"sip_ready"):
		session.sip_ready.connect(coffee_ready)
		session.sip_told.connect(_sip_told)
		session.session_closed.connect(_clear_cups)
		session.lost.connect(_clear_cups)
	if session.has_signal(&"late_answer"):
		session.late_answer.connect(_on_loan_answer)
		session.late_answer.connect(_on_food_answer.bind(true))
		session._farm_commands().answered.connect(_on_loan_answer)
		session._farm_commands().answered.connect(_on_food_answer)
		session.session_closed.connect(_clear_loans)
	if session.has_signal(&"crew_told"):
		session.crew_told.connect(_on_crew_told)
	if session.has_signal(&"player_joined"):
		session.player_joined.connect(_on_player_joined)
	session.player_left.connect(_on_player_left)
	session.joined.connect(forget.unbind(1))
	farm.farm_loaded.connect(forget)
	farm.shuttle_trips_changed.connect(_on_shuttle_trips_changed)
	farm.phobos_hatch_entered.connect(station_entered)
	farm.ride_charge_changed.connect(_recharged)
	farm.built_rides_changed.connect(_recharged)
	# Slice 336: after the forget above, a farm whose tractor job is unfinished
	# puts its host back on foot beside the parked rover.
	farm.farm_loaded.connect(stand_host_for_tractor)
	_was_lent = farm.rover_lent
	farm.rover_place_changed.connect(_on_rover_place)
	# A load emits rover_place_changed after farm_loaded, which clears walkers:
	# stand the host again after it (never when that rover is away).
	farm.rover_place_changed.connect(stand_host_for_tractor)


func _clear_lines() -> void:
	angels.clear()
	fetch_streak.clear()
	scoops.clear()
	shovels.clear()
	marble_poses.clear()
	cave_job_poses.clear()
	pet_poses.clear()
	lines.clear()
	gathering.clear()
	pollen_shower = -5000
	bath_poses.clear()


func _recharged() -> void:
	for who: String in _flat_until.keys():
		if farm.ride_charge(who, rolling.get(who, "")) == 1.0:
			_flat_until.erase(who)


## A cart driver may use this much unused distance at once, about a second's: a slow link sends steps late.
const CART_BURST_M: float = 12.5
const CORRECT_MS: int = 1000
## The tag of a driver's pose that the driver's own screen must take over.
const CART_BACK: String = "@cart!"

var driving: Dictionary[String, bool] = {}
## Host: when a driver was last told to go back, and who is told so at the next tick.
var _corrected_at: Dictionary[String, int] = {}
var _to_correct: Dictionary[String, bool] = {}
## Host: until when a cart that has just run flat may still be slowing down.
## Only the distance that empties it sets this, so getting off and on earns no more.
var _cart_flat_until: Dictionary[String, int] = {}
## The host can check the actual bodies only while its farm scene is open.
var farm_walkers: FarmWalkers
var cart_nodes: Dictionary[String, GolfCart] = {}
## The figure of each motorcycle's driver on this screen. The sidecar's seat moves with it.
var bike_nodes: Dictionary = {}


func drive_cart(who: String, id: String, aboard: bool) -> String:
	if id != "cart_" + who or not farm.carts.has(who) or not on_farm(who):
		return "Stand beside your cart."
	if driving.has(who) == aboard:
		return ""
	var t: Transform3D = farm.carts[who].at
	if not aboard:
		if absf(out[who][4]) >= 0.5:
			return "Stop the cart first."
		if not GolfCart.exit_at(farm, who).is_finite():
			return "There is no room to get out here."
		park_cart(who)
		return ""
	if spot(out[who]).distance_to(t.origin) > GolfCart.REACH:
		return "Stand beside your cart."
	var why := ride_problem(who)
	if why != "":
		return why
	step_off(who)
	driving[who] = true
	if who == farm.local_player_id:
		_own_changed_at = Time.get_ticks_msec()
	out[who] = [t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y, 0.0]
	_reach[who] = [0.8, Time.get_ticks_msec()]
	return ""


func park_cart(who: String) -> void:
	if not driving.has(who) and not riding.values().has("cart_" + who):
		return
	# The driver needs a close exit. A passenger can look farther afield.
	var had_driver: bool = driving.has(who) and farm.carts.has(who)
	if had_driver:
		_reach.erase(who)
		var at := GolfCart.exit_at(farm, who)
		if at.is_finite() and out.has(who):
			out[who] = [at.x, at.y, at.z, 0.0, 0.0]
	driving.erase(who)
	if not _is_guest():
		drop_passengers("cart_" + who)
		if had_driver:
			farm.carts_changed.emit()


## This screen: the host let the driver out. Not waiting for the next told pose
## keeps one already on its way from putting the driver back in the seat.
func got_out_of_cart() -> void:
	if _is_guest():
		_own_changed_at = Time.get_ticks_msec()
		park_cart(farm.local_player_id)


# The driver stays on the walk channel. Only a command can change seats.
func _cart_step(who: String, pose: Array, now: int) -> void:
	if not on_farm(who) or not farm.carts.has(who) or not is_pose(pose):
		return
	# Refused or not, the driver is still there.
	_heard_at[who] = now
	if pose.size() != 6 or pose[5] != "@cart":
		return  # sent on foot, before sitting down
	var why := _cart_problem(who, pose, now)
	if why == "" or now - _corrected_at.get(who, -CORRECT_MS) < CORRECT_MS:
		return
	_corrected_at[who] = now
	_to_correct[who] = true
	_refuse(who, why, now)


## Host: moves the cart, or says why not.
func _cart_problem(who: String, pose: Array, now: int) -> String:
	var row: Dictionary = farm.carts[who]
	var limit := 4.1 if row.used >= GolfCart.RANGE_M and now >= _cart_flat_until.get(who, 0) else 12.5
	var budget: Array = _reach.get(who, [0.8, now])
	var left := minf(CART_BURST_M, budget[0] + maxf(0, now - budget[1]) * limit / 1000.0)
	var start: Transform3D = row.at
	var end := GolfCart.transform_of(pose)
	var distance := GolfCart.flat(end.origin - start.origin).length()
	var turn := absf(angle_difference(start.basis.get_euler().y, pose[3]))
	if absf(pose[4]) > limit or distance > left or turn > distance * 0.5 + 0.03:
		return "a cart %.1f m away at %.1f m/s, %.1f m allowed" % [distance, pose[4], left]
	if absf(end.origin.y - Terrain.height(GolfCart.flat(end.origin), farm.dug)) > 0.6:
		return "a cart off the ground at %s" % [end.origin]
	var count := maxi(1, ceili(distance / 0.25))
	var cart: GolfCart = cart_nodes.get(who)
	var solids: Array[Rect2] = []
	if not cart:
		solids = GolfCart.solids_for(farm)
	var from := start
	for i: int in range(1, count + 1):
		var t := start.interpolate_with(end, float(i) / count)
		t.origin = GolfCart.ground(farm, GolfCart.flat(t.origin))
		if not GolfCart.clear(farm, who, t, solids, false, from) or (cart and cart.blocked(t, false, from)):
			return "a cart into something at %s" % [t.origin]
		end.origin.y = t.origin.y
		from = t
	_reach[who] = [left - distance, now]
	_save_cart(who, end, pose[4], now)
	return ""


func _save_cart(who: String, t: Transform3D, speed: float, now: int) -> void:
	var row: Dictionary = farm.carts[who]
	var meters := GolfCart.flat(t.origin - row.at.origin).length()
	if row.used < GolfCart.RANGE_M and row.used + meters >= GolfCart.RANGE_M:
		_cart_flat_until[who] = now + FLAT_GRACE_MS
	row.used = minf(GolfCart.RANGE_M, row.used + meters)
	row.at = t
	out[who] = [t.origin.x, t.origin.y, t.origin.z, t.basis.get_euler().y, speed]
	if meters > 0.0:
		farm.carts_changed.emit()


func step_off(who: String) -> void:
	if driving.has(who):
		park_cart(who)
	_empty_sidecar(who)
	_flat_until.erase(who)
	if angels.erase(who) and farm != null and who in farm._snow_turns:
		farm.snow_cancel(farm._snow_turns[who].ticket, who)
	rolling.erase(who)
	roads.erase(who)


## Host: sets the passenger down while the motorcycle's spot is still known.
func _empty_sidecar(who: String) -> void:
	if farm != null and Motorcycle.has_company(self, who) and not _is_guest():
		drop_passengers(Motorcycle.ID + who)


func _set_ride(who: String, kind: String) -> void:
	if kind == "":
		if rolling.has(who):
			step_off(who)
		return
	finders.erase(who)
	if rolling.get(who) != kind:
		_empty_sidecar(who)
		_flat_until.erase(who)
		roads[who] = FirstWheels.new()
		rolling[who] = kind
		if kind != FirstWheels.MINE_CART:  # nobody carries it on their back
			last_ride[who] = kind


func on_farm(who: String) -> bool:
	return is_out_on_farm(who) and not is_riding(who) and not is_in_area(who) and not is_in_zone(who) \
		and not on_moon.has(who) and farm.place_of(who) == ZonePresence.FARM


func hands_busy(who: String, allow_held_turn: bool = false) -> bool:
	return has_coffee(who) or _using_hands(who, allow_held_turn)


func _using_hands(who: String, allow_held_turn: bool = false) -> bool:
	return angels.has(who) or lines.has(who) or (gathering.has(who) and not KnockStones.prize(gathering[who].find)) or pet_poses.has(who) \
		or (not allow_held_turn and farm.holding_turn(who)) or farm._taming.has(who) or farm._foraging.has(who) or farm._mining.has(who) or farm.fuel_can_in_hand(who) > 0.0


func shovel_problem(who: String) -> String:
	if not on_farm(who) or driving.has(who) or rolling.has(who):
		return "Stand on foot outside on the farm."
	# A knock or a mug keeps its find up through the cheer, after its turn is over.
	if _using_hands(who) or gathering.has(who) or finders.has(who) or farm._fish_bites.has(who):
		return "Finish what you're doing first."
	return ""


func ride_problem(who: String, kind: String = "") -> String:
	if kind == FirstWheels.MINE_CART:
		if farm.is_camping(who):
			return "Get up first."
		var why: String = MineCart.place_problem(self, who)
		return "Finish what you're doing first." if why == "" and (finders.has(who) or hands_busy(who)) else why
	if not on_farm(who):
		return "Walk outside on the farm."
	if finders.has(who) or hands_busy(who):
		return "Finish what you're doing first."
	var at: Vector3 = spot(out[who])
	return "Step out of the water." if Footbridge.wades(Vector2(at.x, at.z)) else ""


func toggle_ride(who: String, kind: String) -> void:
	if rolling.has(who):
		step_off(who)
	elif FirstWheels.owns(farm.rides, who, kind) and ride_problem(who, kind) == "":
		_set_ride(who, kind)


func take_finder(who: String) -> void:
	step_off(who)
	finders[who] = true


func _tagged(who: String, pose: Array) -> Array:
	if driving.has(who):
		return pose + ["@cart"]
	if finders.has(who):
		return pose + [FINDER]
	return pose + ["@" + rolling[who]] if rolling.has(who) else pose


func _show_find(who: String, room: String, id: String, phase: String, mode: int) -> void:
	if id == DripMarbles.ID and room in DripMarbles.AREAS:
		if phase == "roll":
			marble_poses[who] = room
		else:
			marble_poses.erase(who)
		return
	if CaveJobs.show_pose(self, who, room, id, phase, mode):
		return
	if room == "digger":
		scoops[who] = {"phase": phase, "start": Time.get_ticks_msec()}
		return
	if room == "shovel":
		shovels.erase(who)
		if phase != "":
			var cell := Vector2i(id.get_slice(",", 0).to_int(), id.get_slice(",", 1).to_int())
			shovels[who] = {"cell": cell, "phase": phase, "start": Time.get_ticks_msec(), "age": 0.0}
		return
	if room == "bath":
		if phase.is_empty():
			bath_poses.erase(who)
		else:
			bath_poses[who] = {"phase": phase, "clean": id.to_int(), "start": Time.get_ticks_msec()}
		return
	if phase != "":
		step_off(who)
	if room == "core":
		CoreHalves.pose(self, who, id, phase, mode)
		return
	if room == "frost":
		FrostZippers.pose(self, who, id, phase, mode)
		return
	if room == "asterisk":
		AsteriskSays.pose(self, who, id, phase, mode)
		return
	if room == "display":
		LinsDisplay.pose(self, who, id, phase, mode)
		return
	if room == "grit":
		KnockStones.queue_pose(self, who, phase, mode, {"at": Forage._candidate(id.to_int() / 10, 0, false), "grit": id.to_int() % 10})
		return
	if room == "radio":
		var at := Forage._candidate(id.to_int() / 10, 0, false)
		KnockStones.queue_pose(self, who, phase, mode, {"at": at, "radio": true})
		return
	if room == "rabbit":
		RabbitCrossing.pose(self, who, id, phase, mode)
		return
	if room == "tortoise":
		KnockStones.queue_pose(self, who, phase, mode, {"at": Forage._candidate(id.to_int(), 0, false), "tortoise": true})
		return
	if room == "pollen":
		PollenPuffs.pose(self, who, id, phase, mode)
		return
	if room == "wash":
		WashLine.pose(self, who, id, phase, mode)
		return
	if room == "wobble":
		gathering.erase(who)
		if phase == "":
			return
		var stack := WobbleStack.decode(id)
		if stack.is_empty():
			return
		stack.at = WobbleStack.place(farm.world_seed, stack.day, stack.wobble)
		if stack.at.is_finite():
			gathering[who] = {"phase": phase, "mode": mode, "start": Time.get_ticks_msec(), "find": stack,
				"ms": 190000 if phase == "stack" else (2600 if phase == "cheer" else 1100)}
		return
	if room == "puff":
		PuffBoat.pose(self, who, id, phase, mode)
		return
	if room in ["knock", "mug", "egg", "dew"]:
		var game: GDScript = KnockStones if room == "knock" else EggRuns if room == "egg" else DewTrays if room == "dew" else MugTrays
		game.pose(self, who, id, phase, mode)
		return
	if room not in ["forage", "shape"]:
		return
	gathering.erase(who)
	if phase == "":
		return
	var find: Dictionary
	if room == "shape":
		var sites := OldShapes.sites(farm.world_seed, GameClock.get_day_index())
		if sites.size() != 3:
			return
		find = {"at": sites[id.to_int() % 3], "shape": id.to_int() / 3}
	else:
		find = ZoneDepth.find_in(Forage.current(farm.world_seed), id)
	if find.is_empty():
		return
	var ms: int = {"pick": 760, "cheer": 2300}.get(phase, 19500 if room == "shape" else ForageBar.deadline(phase, mode))
	gathering[who] = {"phase": phase, "find": find, "mode": mode, "start": Time.get_ticks_msec(), "ms": ms}


func _show_pet(who: String, species: String, phase: String, mode: int, rich: bool, elapsed_ms: int = 0) -> void:
	if phase == "":
		pet_poses.erase(who)
	else:
		step_off(who)
		pet_poses[who] = PetMoment.new(who, species, phase, mode, rich, elapsed_ms)


func pet_pose(who: String, species: String, phase: String, mode: int = 0, rich: bool = false) -> void:
	_show_pet(who, species, phase, mode, rich)
	if session != null and session.has_method(&"tell_pet"):
		session.tell_pet(who, species, phase, mode, rich)


func snow_pose(who: String, at: Vector2, down: bool) -> void:
	var phase := "snow" if down else "rise"
	var point := Vector3(at.x, 0, at.y)
	_show_line(who, phase, point)
	if session != null and session.has_method(&"tell_line"):
		session.tell_line(who, phase, point)

func _show_line(who: String, phase: String, water: Vector3) -> void:
	if phase == "snow":
		angels[who] = {"at": Vector2(water.x, water.z), "start": Time.get_ticks_msec() - roundi(water.y * 1000)}
		return
	if phase == "rise":
		angels.erase(who)
		return
	if phase == "":
		lines.erase(who)
	else:
		step_off(who)
		lines[who] = {"phase": phase, "water": water, "start": Time.get_ticks_msec()}


func mining_pose(who: String, room: String, deposit: String, phase: String, mode: int = 0) -> void:
	pick_shown.emit(who, room, deposit, phase, mode)
	if session != null and session.has_method(&"tell_pick"):
		session.tell_pick(who, room, deposit, phase, mode)


func fishing_pose(who: String, phase: String, water: Vector3 = Vector3.ZERO) -> void:
	if phase.trim_prefix("hot_") not in ["cast", "strike"]:
		if not lines.has(who):
			return
		water = lines[who].water
	_show_line(who, phase, water)
	if session != null and session.has_method(&"tell_line"):
		session.tell_line(who, phase, water)


## The kitchen can be gone even before the timeout. The coffee counter handles its own on-time sale.
func _on_food_answer(action: StringName, args: Array, answer: Variant, late: bool = false) -> void:
	if action == &"eat_dish" and _is_guest() and answer is String and answer == "":
		MealBuffs.apply_dish(farm.local_player_id, args[0])
	elif late and action == &"coffee_buy" and _is_guest() and CoffeeTruckUI.sold(answer, farm.local_player_id):
		if coffee_order_visit == coffee_visit:
			coffee_paid(farm.local_player_id)


func _clear_cups() -> void:
	coffee_visit += 1
	_cups.clear()
	_paid_at.clear()
	_awaits_word = false


## After the farm's walkers changed: whoever is no longer standing there gives up the cup. A
## guest leaves its friends' cups until the host has said where they are.
func _drop_seated_cups() -> void:
	for who: String in _cups.keys():
		if not out.has(who) and not (_awaits_word and who != farm.local_player_id):
			drop_cup(who)
	if not out.has(farm.local_player_id):
		coffee_visit += 1


func has_coffee(who: String) -> bool:
	return _cups.has(who)


func drop_cup(who: String) -> void:
	_cups.erase(who)
	_paid_at.erase(who)


## When this player's sips started, or -1 without any.
func sips_started(who: String) -> int:
	return _cups.get(who, -1)


func _can_drink(who: String) -> bool:
	var stands: bool = out.has(who) or (_awaits_word and who != farm.local_player_id)
	return stands and not riding.has(who) and (who == farm.local_player_id or who in session.players) \
		and farm.place_of(who) == ZonePresence.FARM and farm.fuel_can_in_hand(who) <= 0.0


## On the host after payment, and on the buyer's machine after a successful answer.
func coffee_paid(who: String) -> void:
	if _can_drink(who):
		step_off(who)
		_cups[who] = -1
		_paid_at[who] = Time.get_ticks_msec()


## Only the host has a pending sale for another player. Spend it once.
func coffee_ready(who: String) -> void:
	if _cups.get(who, -2) != -1 or not _can_drink(who):
		return
	_cups[who] = Time.get_ticks_msec()
	if _is_guest():
		session.ready_to_sip()
	else:
		session.tell_sip(who)


## One event, never part of a snapshot. The buyer already started on closing.
func _sip_told(who: String) -> void:
	if _is_guest() and who != farm.local_player_id and _can_drink(who):
		step_off(who)
		_cups[who] = Time.get_ticks_msec()


func cup_age(who: String, now: int) -> int:
	if not _cups.has(who):
		return -1
	var waiting: bool = _cups[who] < 0
	var since: int = _paid_at.get(who, now) if waiting else _cups[who]
	if not _can_drink(who) or now - since >= (CUP_WAIT_MS if waiting else CUP_MS):
		drop_cup(who)
		return -1
	return -1 if waiting else maxi(0, now - _cups[who])


func _process(delta: float) -> void:
	if not farm.fetch_runs.is_empty() and not get_tree().paused:
		PetFetch.advance(farm, delta)
	if not farm.pitch_runs.is_empty() and not get_tree().paused: GameState.Shoes.advance(farm, delta)
	tick(Time.get_ticks_msec())


## Five numbers: what the sender must get right, or be dropped.
func is_shape(pose: Variant) -> bool:
	if not pose is Array or pose.size() not in [5, 6]:
		return false
	if pose.size() == 6 and (not pose[5] is String or pose[5].length() > CoopSession.MAX_TEXT):
		return false
	for part: Variant in pose.slice(0, 5):
		if typeof(part) != TYPE_FLOAT:
			return false
	return true


## Numbers that are real and on the map.
func is_pose(pose: Variant) -> bool:
	if not is_shape(pose):
		return false
	for part: float in pose.slice(0, 5):
		if not is_finite(part) or absf(part) > FARTHEST_M:
			return false
	return true


## Host: a guest's pose that it may say, which is a pose that does not claim to
## go faster than it can. A pose that is not is refused, not the guest.
func is_sane(pose: Array, limit: float = BURST_MPS) -> bool:
	return pose.size() == 5 and is_pose(pose) and absf(pose[4]) <= limit


## A valid farm rover id in a CREW message (non-empty short string, never the tunnel rover).
func is_rider_rover(value: Variant) -> bool:
	return value is String and value != "" and value.length() <= CoopSession.MAX_TEXT and value != GameState.TUNNEL_ROVER


func spot(pose: Array) -> Vector3:
	return Vector3(pose[0], pose[1], pose[2])


## On foot: on the farm or in a walkable zone. What a command, a drive or a rover asks.
func is_out(player_id: String) -> bool:
	return out.has(player_id) or in_zone.has(player_id)


## On foot on the farm: the only walkers `out` may be indexed for.
func is_out_on_farm(player_id: String) -> bool:
	return out.has(player_id)


func is_in_zone(player_id: String, zone: String = "") -> bool:
	return in_zone.has(player_id) and (zone == "" or str((in_zone[player_id] as Dictionary)["zone"]) == zone)


## Player -> pose of everyone on foot in `zone` at `depth`.
func zone_poses(zone: String, depth: int) -> Dictionary:
	var found: Dictionary = {}
	for player_id: Variant in in_zone:
		var entry: Dictionary = in_zone[player_id]
		if str(entry["zone"]) == zone and int(entry["depth"]) == depth:
			found[player_id] = entry["pose"]
	return found


## A walker's pose on the farm or in a zone, or [] for one in the rover.
func pose_of(player_id: String) -> Array:
	if out.has(player_id):
		return out[player_id]
	if in_zone.has(player_id):
		return (in_zone[player_id] as Dictionary)["pose"]
	return []


func _zone_tag_for(player_id: String) -> String:
	var entry: Dictionary = in_zone[player_id]
	return MineCart.tagged(zone_tag(entry["zone"], entry["depth"]), MineCart.riding(self, player_id))


static func zone_tag(zone: String, depth: int) -> String:
	return "%s:%s:%d" % [ZONE_TAG, zone, depth]


## True for anything that claims to be a zone tag, junk too: it never reaches a WalkArea.
func is_zone_tag(tag: Variant) -> bool:
	return tag is String and (tag as String).begins_with(ZONE_TAG + ":")


## [zone, depth] of a zone tag, or [] for anything else: an unknown zone, a depth that is
## not a plain whole number from 0 to the zone's deepest, or junk around it.
func zone_of_tag(tag: Variant) -> Array:
	if not tag is String:
		return []
	var parts: PackedStringArray = (tag as String).split(":")
	if parts.size() != 3 or parts[0] != ZONE_TAG or not parts[1] in WALK_ZONES:
		return []
	if not parts[2].is_valid_int() or parts[2] != str(int(parts[2])):
		return []
	var depth: int = int(parts[2])
	if depth < 0 or depth > ZoneDepth.max_depth_of(parts[1]):
		return []
	return [parts[1], depth]


func is_riding(player_id: String) -> bool:
	return riding.has(player_id)


func riding_rover(player_id: String) -> String:
	return str(riding.get(player_id, ""))


## Sorted passenger player ids currently riding `rover_id`.
func passengers_of(rover_id: String) -> Array[String]:
	var found: Array[String] = []
	for player_id: Variant in riding:
		if str(riding[player_id]) == rover_id:
			found.append(str(player_id))
	found.sort()
	return found


func vehicle(id: String, lookup: Callable = Callable()) -> Dictionary:
	if id.begins_with(Motorcycle.ID):
		var rider := id.trim_prefix(Motorcycle.ID)
		var pose: Array = out.get(rider, [])
		var figure: Variant = bike_nodes.get(rider)
		return {"cart": true, "word": "motorcycle", "owner": rider, "node": figure if is_instance_valid(figure) else null,
			"seats": 1 if farm.ride_charge(rider, FirstWheels.MOTORCYCLE) > 0.0 else 0, "seat": Motorcycle.SIDECAR_SEAT,
			"here": Motorcycle.here(self, rider), "at": Transform3D.IDENTITY if pose.is_empty() else GolfCart.transform_of(pose),
			"speed": 0.0 if pose.is_empty() else pose[4]}
	if id.begins_with(GolfCart.ID):
		var who := id.trim_prefix(GolfCart.ID)
		var live := driving.has(who) and out.has(who)
		var cart: Dictionary = farm.carts.get(who, {})
		return {"cart": true, "word": "cart", "owner": who, "seats": 1, "seat": GolfCart.SEAT, "node": cart_nodes.get(who),
			"here": not cart.is_empty(), "at": GolfCart.transform_of(out[who]) if live else cart.get("at", Transform3D.IDENTITY),
			"speed": out[who][4] if live else 0.0}
	var here: bool = id != "" and rovers != null and not farm.rover_is_away(id) and rovers.has_place(id)
	return {"cart": false, "owner": farm.owner_of_rover(id), "seats": CREW_SEATS, "here": here,
		"at": rovers.place(id) if here else Transform3D.IDENTITY, "speed": rovers.speed(id) if here else 0.0,
		"node": lookup.call(id) if lookup.is_valid() else null}


func free_seats(rover_id: String) -> int:
	return maxi(0, vehicle(rover_id).seats - passengers_of(rover_id).size())


func seat_index(player_id: String) -> int:
	if not is_riding(player_id):
		return -1
	return passenger_slot(player_id, riding_rover(player_id))


## Reserve places for the whole roster, even while somebody is walking.
## A returning guest may have a high number. Break ties in shared join order.
func passenger_slot(player_id: String, rover_id: String) -> int:
	var ride_info := vehicle(rover_id)
	if ride_info.cart:
		return 0
	var owner: String = ride_info.owner
	var used: int = 0
	for who: String in session.players:
		if who == owner:
			continue
		var number: int = who.to_int()
		var place: int = posmod(number - (2 if number > owner.to_int() else 1), CREW_SEATS)
		for attempt: int in CREW_SEATS:
			if (used & (1 << place)) == 0:
				break
			place = (place + 1) % CREW_SEATS
		if who == player_id:
			return place
		used |= 1 << place
	# A crew update may arrive before the roster.
	return maxi(0, passengers_of(rover_id).find(player_id))


func seat_offset(index: int) -> Vector3:
	if SEAT_OFFSETS.is_empty():
		return Vector3.ZERO
	return SEAT_OFFSETS[posmod(index, SEAT_OFFSETS.size())]


## World position of a riding passenger (rover transform * seat offset), or null.
func rider_world_pos(player_id: String) -> Variant:
	if not is_riding(player_id):
		return null
	var rover_id: String = str(riding[player_id])
	var ride_info := vehicle(rover_id)
	if not ride_info.here:
		return null
	if ride_info.cart:
		return ride_info.at * ride_info.seat
	var slot: int = seat_index(player_id)
	if is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(GameState.LIVE_ROVER_GROUP):
			if node is RoverController and node.rover_id == rover_id:
				return node.passenger_place(slot).origin
	return rovers.place(rover_id) * seat_offset(slot)


## This screen's player is out, or about to be.
func on_foot() -> bool:
	return asking or is_out(farm.local_player_id)


## True when this screen's player is not in their own rover (on foot or riding another rover).
func away_from_own_rover() -> bool:
	return on_foot() or is_riding(farm.local_player_id)


## Host: "" or why not.
func get_out(player_id: String, x: float, z: float, now: int = Time.get_ticks_msec()) -> String:
	prune_zone()
	var rover_id: String = driven_rover(player_id)
	if is_out(player_id):
		return "You are already out."
	if is_riding(player_id):
		return "Hop off first."
	var place: String = farm.place_of(player_id)
	if place != ZonePresence.FARM:
		return _get_out_in_zone(player_id, place, x, z, now)
	if farm.rover_is_away(rover_id) or not farm.rover_transforms.has(rover_id):
		return "The rover is not on the farm."
	if not rovers.driver(rover_id) in ["", player_id]:
		return "Someone else is driving the rover."
	if absf(rovers.speed(rover_id)) >= STOPPED_MPS or farm.is_autopilot_moving(rover_id):
		return "Stop the rover first."
	var at := Vector3(x, 0.0, z)
	if not at.is_finite() or not _on_land(at):
		return "There is no room to get out here."
	at.y = Terrain.height(Vector2(x, z), farm.dug)
	if not _near_rover_id(rover_id, at):
		return "The rover is too far away."
	stand(player_id, at, now)
	return ""


## Host: out of the trip rover in a walkable zone, at the rover's depth. "" or why not.
func _get_out_in_zone(player_id: String, place: String, x: float, z: float, now: int) -> String:
	if farm.trip_on_foot or not _with_zone_rover(player_id, place):
		return NOT_HERE
	var rover_id: String = farm.TUNNEL_ROVER
	if not rovers.driver(rover_id) in ["", player_id]:
		return "Someone else is driving the rover."
	if absf(rovers.speed(rover_id)) >= STOPPED_MPS:
		return "Stop the rover first."
	var at := Vector3(x, 0.0, z)
	if not at.is_finite() or absf(x) > FARTHEST_M or absf(z) > FARTHEST_M or not _zone_floor(at, Walker.RADIUS_M):
		return "There is no room to get out here."
	if not _near_zone_rover(at):
		return "The rover is too far away."
	_put_in_zone(player_id, place, farm.rover_depth, [at.x, 0.0, at.z, 0.0, 0.0])
	_heard_at[player_id] = now
	_reach.erase(player_id)
	return ""


## True if `player_id` is in the walkable zone `place` with the trip rover, at its depth.
func _with_zone_rover(player_id: String, place: String) -> bool:
	return place in WALK_ZONES and place == farm.rover_zone and farm.depth_of(player_id) == farm.rover_depth


## True if `player_id` is on foot beside the trip rover: its zone is walkable, and they
## walk in that zone at its depth.
func beside_rover(player_id: String) -> bool:
	return farm.rover_zone in WALK_ZONES and is_in_zone(player_id, farm.rover_zone) and in_zone[player_id]["depth"] == farm.rover_depth


## Remembers that `player_id` goes into `area_id` on their own feet, or forgets it if they
## are not on foot. A trip without a tractor keeps its own way back (arrive_below).
func note_hatch(player_id: String, area_id: String) -> void:
	if not in_zone.has(player_id) or farm.trip_on_foot:
		_by_hatch.erase(player_id)
		return
	var entry: Dictionary = (in_zone[player_id] as Dictionary).duplicate(true)
	entry["area"] = area_id
	_by_hatch[player_id] = entry


## The way out took this player home instead of back through the hatch.
func forget_hatch(player_id: String) -> void:
	_by_hatch.erase(player_id)


## Back up a hatch: on foot where they went in, if the trip rover is still on that level
## and they are too. Otherwise they are aboard, as anyone is.
func back_from_hatch(player_id: String, now: int = Time.get_ticks_msec()) -> void:
	if not _by_hatch.has(player_id) or is_in_area(player_id):
		return
	var entry: Dictionary = _by_hatch[player_id]
	_by_hatch.erase(player_id)
	if farm.rover_zone != entry["zone"] or farm.rover_depth != entry["depth"]:
		return
	if not _is_guest() and farm.place_of(player_id) != entry["zone"]:
		return
	# This also runs between two elevator rooms: keep the doors and the stay's air for the next one.
	var left: Variant = _left_room.get(player_id)
	var air: Variant = null if _is_guest() else farm._air_stay.get(player_id)
	_put_in_zone(player_id, entry["zone"], entry["depth"], entry["pose"])
	if left != null:
		_left_room[player_id] = left
	if air != null:
		farm._air_stay[player_id] = air
	_heard_at[player_id] = now + ARRIVAL_MS
	_reach.erase(player_id)


## True if `at` is floor on today's map of the rover's zone and depth (the map
## CoopRovers._on_driven holds the rover to). With a radius the whole body is clear of
## rock, and of the hub's deep sump.
func _zone_floor(at: Vector3, radius_m: float) -> bool:
	var map: PackedStringArray = _zone_grid()
	if not TunnelRock.holds_in(map, at):
		return false
	# The disk can overlap a rock cell even when its centre and cardinal points are clear.
	var cell_m: float = TunnelRock.CELL_M
	var half: float = cell_m * 0.5
	var centre := Vector2(at.x, at.z)
	var offset := Vector2(map[0].length() - 1, map.size() - 1) * 0.5
	var first := Vector2i((centre / cell_m + offset - Vector2.ONE * (radius_m / cell_m + 0.5)).ceil())
	var last := Vector2i((centre / cell_m + offset + Vector2.ONE * (radius_m / cell_m + 0.5)).floor())
	for x: int in range(first.x, last.x + 1):
		for z: int in range(first.y, last.y + 1):
			var middle: Vector3 = TunnelRock.at_in(map, Vector2i(x, z))
			var nearest: Vector2 = centre.clamp(Vector2(middle.x, middle.z) - Vector2.ONE * half, Vector2(middle.x, middle.z) + Vector2.ONE * half)
			if nearest.distance_to(centre) <= radius_m and not TunnelRock.holds_in(map, middle):
				return false
	return not _in_pool(at) and not _in_block(at, radius_m - BLOCK_SLACK_M)


## True in the deep of the hub's pool. The middle of the body counts, as on the walker's
## own screen (TunnelWalker.clear_on_floor).
func _in_pool(at: Vector3, edge_m: float = TunnelRock.DEEP_EDGE_M) -> bool:
	return farm.rover_zone == ZoneDepth.ZONE and farm.rover_depth == 0 and TunnelRock.in_deep(at, edge_m)


## True within `clear_m` of one of the Olympus hall's fallen blocks, which stand off the grid.
func _in_block(at: Vector3, clear_m: float) -> bool:
	return farm.rover_zone == OlympusDepth.ZONE and farm.rover_depth == 0 and OlympusLook.in_hub_block(farm.world_seed, at, clear_m)


## A pump opens floor without a change of day or depth. Use this host's farm even
## when its own screen is elsewhere.
func _zone_grid() -> PackedStringArray:
	var day: int = GameClock.get_day_index()
	var aquifer: bool = farm.rover_zone == AquiferDepth.ZONE and farm.rover_depth > 0
	var changes: Array = AquiferDepth.drained_today(farm.pools_drained, day) if aquifer else [ZoneDepth.basalt_cleared_today(farm.basalt_cleared, day, farm.rover_depth)]
	var key: Array = [farm.rover_zone, farm.world_seed, day, farm.rover_depth, changes]
	if key != _grid_key:
		_grid_key = key
		if aquifer:
			_grid = AquiferDepth.layout(farm.world_seed, farm.rover_depth, day, changes, AquiferDepth.shut_today(farm.valves_shut, day))["grid"]
		else:
			_grid = ZoneDepth.grid_for(farm.rover_depth, farm.world_seed, day, farm.rover_zone, farm.basalt_cleared)
	return _grid


## A cart's body, not only its middle, has to pass the rock and everything solid on the way.
func _cart_path_clear(from: Vector3, to: Vector3, riding: bool) -> bool:
	if riding:
		var steps: int = ceili(from.distance_to(to) / MineCart.SWEEP_STEP_M)
		for step: int in range(1, steps):
			if not _zone_floor(from.lerp(to, float(step) / steps), MineCart.SWEEP_RADIUS_M):
				return false
	return MineCart.clear_of(_mine_blocks(), from, to, MineCart.RADIUS_M - BLOCK_SLACK_M, riding) \
			and _cart_passes_rover(from, to, riding)


## A parked rover is solid to the cart too. It moves, so it is not one of the cached blocks.
func _cart_passes_rover(from: Vector3, to: Vector3, riding: bool) -> bool:
	var rover_id: String = farm.TUNNEL_ROVER
	if rovers.driver(rover_id) != "" or not rovers.has_place(rover_id):
		return true
	# In the rover's own frame its turned hull is a plain rect.
	var into: Transform3D = rovers.place(rover_id).affine_inverse()
	return MineCart.clear_of([MineCart.ROVER_HULL], into * from, into * to, MineCart.RADIUS_M - BLOCK_SLACK_M, riding)


## The mine floor's solid dressing on the depth below, from this host's farm.
func _mine_blocks() -> Array[Rect2]:
	var day: int = GameClock.get_day_index()
	var depth: int = farm.rover_depth
	var shored: Array = MineDepth.shored_today(farm.rooms_shored, day, depth)
	var aired: Array = MineDepth.air_cleared_today(farm.air_cleared, day, depth)
	var camp: bool = farm.camps_open.has(MineDepth.ZONE)
	var lift: bool = farm.is_lift_repaired(MineDepth.ZONE, farm.repaired_lift_depth(MineDepth.ZONE) if depth == 0 else depth)
	var key: Array = [farm.world_seed, day, depth, shored.duplicate(), aired.duplicate(), camp, lift]
	if key != _blocks_key:
		_blocks_key = key
		var layout: Dictionary = MineDepth.layout(farm.world_seed, depth, day, shored, aired) if depth > 0 else {}
		_blocks = MineCart.floor_blocks(depth, layout, camp, lift)
	return _blocks


## A burst may span several cells. Check the intervening floor as well as the endpoint.
## Between two honest poses the straight line may clip the corner of the pool or of a hall
## block that the walker went round, so only there each is a body's radius smaller.
func _zone_step_clear(from: Vector3, to: Vector3) -> bool:
	var map: PackedStringArray = _zone_grid()
	var steps: int = maxi(1, ceili(from.distance_to(to) / Walker.RADIUS_M))
	for step: int in range(1, steps + 1):
		var at: Vector3 = to if step == steps else from.lerp(to, float(step) / steps)
		var edge_m: float = TunnelRock.DEEP_EDGE_M - (0.0 if step == steps else Walker.RADIUS_M)
		var clear_m: float = Walker.RADIUS_M - BLOCK_SLACK_M - (0.0 if step == steps else Walker.RADIUS_M)
		if not TunnelRock.holds_in(map, at) or _in_pool(at, edge_m) or _in_block(at, clear_m):
			return false
	return true


func _near_zone_rover(at: Vector3) -> bool:
	return rovers.has_place(farm.TUNNEL_ROVER) and zone_rover_in_reach(at, rovers.place(farm.TUNNEL_ROVER).origin)


## The prompt uses the live positions. The host checks the same path with its own poses.
func zone_rover_in_reach(at: Vector3, rover_at: Vector3) -> bool:
	return at.distance_to(rover_at) <= REACH_M and _zone_step_clear(at, rover_at)


## Puts a player on foot in a zone: judged against today first, and never also in `out`.
func _put_in_zone(player_id: String, zone: String, depth: int, pose: Array) -> void:
	in_dome.erase(player_id)
	park_cart(player_id)
	step_off(player_id)
	prune_zone()
	_zone_day = GameClock.get_day_index()
	drop_cup(player_id)
	out.erase(player_id)
	if is_in_area(player_id):
		leave_area(player_id)
	if zone == VallesDepth.ZONE and not _is_guest():
		forget_room(player_id)
	in_zone[player_id] = { "zone": zone, "depth": depth, "pose": pose }


## Puts back in the rover every zone walker whose place is no longer the one they got out
## in: the rover changed zone or depth or left, the player left (a recall, the 02:00
## rescue, a tow, a trip's end), or the day changed (the rock map is redrawn). Each tick
## and on every rover_place_changed, on every screen. A guest judges by the rover and the
## day and its own place; where the others are is the host's word (WALKERS).
func arrive_below(who: String) -> void:
	if not farm.trip_on_foot or is_in_area(who):
		return
	step_off(who)
	var at: Vector3 = farm.parked_rover_transform(GameState.TUNNEL_ROVER, GameState.TUNNEL_START).origin
	out.erase(who)
	in_zone[who] = {"zone": ZoneDepth.ZONE, "depth": farm.rover_depth, "pose": [at.x, 0.0, at.z, 0.0, 0.0]}
	_zone_day = GameClock.get_day_index()
	_heard_at[who] = Time.get_ticks_msec() + ARRIVAL_MS
	_reach.erase(who)


func at_mouth(who: String) -> void:
	for offset: Vector3 in [Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
		var at: Vector3 = GameState.TUNNEL_PAD + offset * 3.0
		if _on_land(at) and not farm.farm_rover_ids().any(func(id: String) -> bool: return farm.parked_rover_transform(id).origin.distance_to(at) < 2.0):
			at.y = Terrain.height(Vector2(at.x, at.z), farm.dug)
			stand(who, at, Time.get_ticks_msec() + ARRIVAL_MS)
			return
	stand(who, GameState.TUNNEL_PAD, Time.get_ticks_msec() + ARRIVAL_MS)


func prune_zone() -> void:
	_prune_zone()
	for player_id: String in rolling.keys():
		if MineCart.riding(self, player_id) and not MineCart.here(self, player_id):
			step_off(player_id)


func _prune_zone() -> void:
	if in_zone.is_empty():
		return
	var today: int = GameClock.get_day_index()
	var new_day: bool = today != _zone_day
	_zone_day = today
	var guest: bool = _is_guest()
	for player_id: String in in_zone.keys():
		var entry: Dictionary = in_zone[player_id]
		var keep: bool = entry["zone"] in WALK_ZONES and farm.rover_zone == entry["zone"] and farm.rover_depth == entry["depth"]
		# A new morning at a hub camp leaves a walker standing, if that is still open floor.
		if keep and new_day:
			keep = not farm.trip_on_foot and entry["depth"] == 0 and _zone_floor(spot(entry["pose"]), Walker.RADIUS_M)
		if keep and (not guest or player_id == farm.local_player_id):
			var where: Array = _player_place(player_id)
			keep = where == [entry["zone"], entry["depth"]]
		if not keep and farm.trip_on_foot and entry.zone == ZoneDepth.ZONE and (guest or farm.place_of(player_id) == entry.zone):
			if new_day or entry.depth != farm.rover_depth:
				arrive_below(player_id)
			continue
		if not keep:
			_go_in(player_id)
			_sent_at = -STILL_MS


## The host keeps the place table. A guest knows its own place from its current scene.
func _player_place(player_id: String) -> Array:
	if _is_guest() and player_id == farm.local_player_id and is_inside_tree():
		var scene: Node = get_tree().current_scene
		if scene != null:
			return ZonePresence.for_scene(scene.scene_file_path)
	return [farm.place_of(player_id), farm.depth_of(player_id)]


## Host: puts a player on foot at `at`, as the shuttle's return does (the pad, not the
## rover's side). The caller has judged the place.
func stand(player_id: String, at: Vector3, now: int = Time.get_ticks_msec()) -> void:
	in_dome.erase(player_id)
	end_loan(player_id)
	if riding.erase(player_id):
		_broadcast_crew()
	in_zone.erase(player_id)
	out[player_id] = [at.x, at.y, at.z, 0.0, 0.0]
	_heard_at[player_id] = now
	_reach.erase(player_id)


## Host: someone who walked into the dome is not on foot on the farm while they are inside.
## GameState.dome_on_foot keeps that they come out at its door.
func went_into_dome(player_id: String) -> void:
	_go_in(player_id)


## Host: a player's first word on the farm after a return: the silence clock starts now.
func heard(player_id: String, now: int = Time.get_ticks_msec()) -> void:
	if is_out(player_id) and _heard_at.get(player_id, 0) > now:
		_heard_at[player_id] = now


func driven_rover(player_id: String) -> String:
	return borrowed.get(player_id, farm.rover_for(player_id))


func driver_of(id: String) -> String:
	var who: Variant = borrowed.find_key(id)
	return who if who != null else farm.owner_of_rover(id)


## Keep the answer even if the farm scene has gone away while we waited.
func _on_loan_answer(action: StringName, args: Array, answer: Variant) -> void:
	if not answer is String or answer != "":
		return
	var own: String = farm.local_player_id
	if action == &"borrow_tractor":
		went_in()
		borrowed[own] = args[0]
		loan_changed.emit()
	elif action == &"get_out_of_rover" and borrowed.has(own):
		went_out(args[0], args[1])
	elif action == &"walk_tubes":
		end_loan(own)


## A friend may have booked for us. Follow our synced trip even without a booking reply.
func _on_shuttle_trips_changed() -> void:
	if _is_guest() and farm.shuttle_trips.has(farm.local_player_id):
		end_loan(farm.local_player_id)


func end_loan(who: String) -> void:
	if borrowed.erase(who) and who == farm.local_player_id:
		loan_changed.emit()


## Host: a driver leaves by shuttle or disconnects. A loan can outlast the owner's visit.
func stop_driving(player_id: String) -> void:
	var rover_id := driven_rover(player_id)
	var drove := driver_of(rover_id) == player_id
	end_loan(player_id)
	if drove and rover_id != "":
		drop_passengers(rover_id)


func _clear_loans() -> void:
	var mine := borrowed.has(farm.local_player_id)
	borrowed.clear()
	if mine:
		loan_changed.emit()


func offer_borrow(id: String) -> bool:
	return can_borrow(id) and not id in borrowed.values() and rovers.driver(id) == ""


func can_borrow(id: String) -> bool:
	return farm.trip_on_foot and id != GameState.TUNNEL_ROVER and is_in_zone(farm.owner_of_rover(id), ZoneDepth.ZONE) and not farm.tractor_locked(id)


func get_in(player_id: String) -> String:
	if borrowed.values().has(farm.rover_for(player_id)):
		return "A friend is driving it."
	if farm.trip_on_foot and farm.place_of(player_id) == ZoneDepth.ZONE:
		return "The tractor stayed on the farm."
	if is_riding(player_id):
		return "Hop off first."
	# A zone walker gets into the trip rover: the farm's tractor job is not theirs. One
	# whose rover is no longer at their zone and depth just goes in (prune_zone).
	if is_in_zone(player_id):
		prune_zone()
		if not is_in_zone(player_id):
			return ""
		if not _near_zone_rover(spot(pose_of(player_id))):
			return "The rover is too far away."
		_go_in(player_id)
		return ""
	if farm.has_method(&"tractor_lock_for"):
		var locked: String = farm.tractor_lock_for(player_id)
		if locked != "":
			return locked
	if is_out_on_farm(player_id) and not _near_rover(player_id, spot(out[player_id])):
		return "The rover is too far away."
	_go_in(player_id)
	if farm.has_method(&"tractor_boarded"):
		farm.tractor_boarded(player_id)
	return ""


## Host: "" or why not. Boards another player's farm rover as a passenger.
func ride(player_id: String, rover_id: String) -> String:
	if is_riding(player_id):
		return "You are already riding."
	if not is_out(player_id):
		return "Get out on foot first."
	if is_in_zone(player_id) or rover_id == "" or rover_id == farm.TUNNEL_ROVER:
		return "You cannot ride that rover."
	if farm.has_method(&"tractor_board_refusal"):
		var locked: String = farm.tractor_board_refusal(player_id, rover_id)
		if locked != "":
			return locked
	var info := vehicle(rover_id)
	if info.cart and (info.owner == player_id or not on_farm(player_id) or absf(info.speed) >= 0.5):
		return "Stand beside a stopped %s." % info.word
	if rover_id == farm.rover_for(player_id):
		return "That is your own rover. Get in instead."
	if not info.here:
		return "The rover is not on the farm."
	if not _near_rover_id(rover_id, spot(out[player_id])):
		return "The rover is too far away."
	if farm.holding_turn(player_id):
		return "Finish what you're doing first."
	if free_seats(rover_id) == 0:
		return "No free seat."
	_go_in(player_id)
	riding[player_id] = rover_id
	_broadcast_crew()
	_sent_at = -STILL_MS
	return ""


## Host: "" or why not. Steps off a stopped rover onto clear land beside it.
func hop_off(player_id: String, x: float, z: float, now: int = Time.get_ticks_msec()) -> String:
	if not is_riding(player_id):
		return "You are not riding."
	var rover_id: String = str(riding[player_id])
	var info := vehicle(rover_id)
	if not info.here:
		return "The rover is not on the farm."
	if absf(info.speed) >= (0.5 if info.cart else STOPPED_MPS):
		return "Stop the %s first." % info.word if info.cart else "Stop the rover first."
	var at: Vector3 = _seat_exit(rover_id, info) if info.cart else Vector3(x, 0.0, z)
	if not at.is_finite() or not _on_land(at):
		return "There is no room to get out here."
	at.y = Terrain.height(GolfCart.flat(at), farm.dug)
	if not _near_rover_id(rover_id, at):
		return "The rover is too far away."
	riding.erase(player_id)
	out[player_id] = [at.x, at.y, at.z, 0.0, 0.0]
	_heard_at[player_id] = now
	_reach.erase(player_id)
	_broadcast_crew()
	_sent_at = -STILL_MS
	return ""


## Host: removes a player from riding without standing them on foot (disconnect, shuttle).
func leave_riding(player_id: String) -> void:
	if riding.erase(player_id):
		_broadcast_crew()


## Host: puts every passenger of `rover_id` (or every riding passenger when "")
## on foot beside their rover on clear land. Returns dropped player ids.
func drop_passengers(rover_id: String = "", now: int = Time.get_ticks_msec()) -> Array[String]:
	var victims: Array[String] = []
	for pid: Variant in riding.keys():
		var p: String = str(pid)
		var rid: String = str(riding[pid])
		if rover_id == "" or rid == rover_id:
			victims.append(p)
	if victims.is_empty():
		return victims
	victims.sort()
	for p: String in victims:
		var rid: String = str(riding[p])
		var slot: int = seat_index(p)
		var at: Vector3 = _clear_side_spot(rid, slot, p)
		riding.erase(p)
		out[p] = [at.x, at.y, at.z, 0.0, 0.0]
		_heard_at[p] = now
		_reach.erase(p)
	_broadcast_crew()
	_sent_at = -STILL_MS
	return victims


## Guest: the host said yes.
func went_out(x: float, z: float) -> void:
	in_dome.erase(farm.local_player_id)
	_own_changed_at = Time.get_ticks_msec()
	var own: String = farm.local_player_id
	var where: Array = _player_place(own)
	if not where.is_empty() and where[0] in WALK_ZONES:
		if where == [farm.rover_zone, farm.rover_depth]:
			_put_in_zone(own, where[0], where[1], [x, 0.0, z, 0.0, 0.0])
		return
	in_zone.erase(own)
	out[own] = [x, Terrain.height(Vector2(x, z), farm.dug), z, 0.0, 0.0]
	end_loan(own)


func went_in() -> void:
	in_dome.erase(farm.local_player_id)
	gathering.erase(farm.local_player_id)
	_own_changed_at = Time.get_ticks_msec()
	step_off(farm.local_player_id)
	finders.erase(farm.local_player_id)
	drop_cup(farm.local_player_id)
	out.erase(farm.local_player_id)
	in_zone.erase(farm.local_player_id)


func went_riding(rover_id: String) -> void:
	in_dome.erase(farm.local_player_id)
	gathering.erase(farm.local_player_id)
	var now: int = Time.get_ticks_msec()
	_own_changed_at = now
	_own_crew_changed_at = now
	_told_riding_own = false
	step_off(farm.local_player_id)
	finders.erase(farm.local_player_id)
	drop_cup(farm.local_player_id)
	out.erase(farm.local_player_id)
	in_zone.erase(farm.local_player_id)
	riding[farm.local_player_id] = rover_id


func went_hopped_off(x: float, z: float) -> void:
	var now: int = Time.get_ticks_msec()
	_own_changed_at = now
	_own_crew_changed_at = now
	_told_riding_own = false
	riding.erase(farm.local_player_id)
	in_zone.erase(farm.local_player_id)
	out[farm.local_player_id] = [x, Terrain.height(Vector2(x, z), farm.dug), z, 0.0, 0.0]


## Where this screen's walker is now. Each tick.
func moved(at: Vector3, yaw: float, speed_mps: float, now: int = Time.get_ticks_msec()) -> void:
	# The walker has a tick left after its player got in.
	if not is_out(farm.local_player_id):
		return
	var pose: Array = [at.x, at.y, at.z, yaw, speed_mps]
	if driving.has(farm.local_player_id):
		if not _is_guest():
			_save_cart(farm.local_player_id, GolfCart.transform_of(pose), speed_mps, now)
			return
		out[farm.local_player_id] = pose
		if _is_due(pose, now):
			session.walk(pose + ["@cart"])
		return
	if is_in_zone(farm.local_player_id):
		# A zone walker: Stamina as on the farm, never the farm's tractor job.
		var entry: Dictionary = in_zone[farm.local_player_id]
		if not _is_guest() and speed_mps > 0.0:
			_count_walk(farm.local_player_id, spot(entry["pose"]), at)
		entry["pose"] = pose
		if not _is_guest():
			_zone_moved(farm.local_player_id, at)
		var wire_pose: Array = pose + [_zone_tag_for(farm.local_player_id)]
		if _is_guest() and entry.zone == ZoneDepth.ZONE:
			var crossing: Dictionary = entry.get_or_add("pass", {})
			var cell: Vector2i = ZoneHazards.cell_of(at)
			if crossing.get("last", cell) != cell:
				crossing["from"] = crossing.last
			crossing["last"] = cell
		if _is_guest() and _is_due(wire_pose, now):
			session.walk(wire_pose)
		return
	if not _is_guest() and speed_mps > 0.0:
		_count_walk(farm.local_player_id, spot(out[farm.local_player_id]), at)
		if farm.has_method(&"tractor_note_move"):
			farm.tractor_note_move(farm.local_player_id, spot(out[farm.local_player_id]), at)
	out[farm.local_player_id] = pose
	if _is_guest():
		var sent: Array = _tagged(farm.local_player_id, pose)
		if _is_due(sent, now):
			session.walk(sent)


## Host: says who is out and where.
func tick(now: int) -> void:
	for who: String in shovels.keys():
		var play: Dictionary = shovels[who]
		if shovel_problem(who) != "":
			shovels.erase(who)
		elif play.phase != "hold":
			play.age = maxf(0.0, (now - int(play.start)) * 0.001)
			if play.age >= FarmShovel.DURATION:
				play.phase = "hold"
				play.age = 0.0
	for who: String in angels.keys():
		var pose: Dictionary = angels[who]
		var there: bool = is_out_on_farm(who) and ClaimCase.foot_of(farm, who).distance_to(pose.at) <= 0.08
		# The word that a friend lay down can pass the word of where they walked. So a guest
		# waits to see a friend there once before their place counts against them.
		if there:
			pose.seen = true
		var known: bool = not _is_guest() or who == farm.local_player_id or pose.has("seen")
		if is_riding(who) or Time.get_ticks_msec() - pose.start > 6000 or (known and not there):
			step_off(who)
	for who: String in bath_poses.keys():
		var pose: Dictionary = bath_poses[who]
		if pose.phase == "cheer" and Time.get_ticks_msec() - int(pose.start) >= 2700:
			bath_poses.erase(who)
	for who: String in gathering.keys():
		var pose: Dictionary = gathering[who]
		# The host can send a friend's sieve before the first list of walkers.
		var waiting: bool = _awaits_word and who != farm.local_player_id and (pose.find.has("grit") or pose.find.has("tortoise"))
		# A late joiner's first paddle can arrive just before its first walkers.
		if pose.find.has("wobble"):
			# A late joiner's reliable pick can precede the first walker packet.
			if Time.get_ticks_msec() - pose.start > pose.ms or is_out_on_farm(who) or is_riding(who):
				gathering.erase(who)
			continue
		if pose.get("find", {}).has("wash") and not is_out_on_farm(who) and Time.get_ticks_msec() - pose.start < 5000 and _is_guest():
			continue
		if pose.find.has("pollen") and not out.has(who) and _is_guest() and Time.get_ticks_msec() - pose.start < 2000:
			continue
		if is_out_on_farm(who):
			pose.seen = true
		var known: bool = not _is_guest() or who == farm.local_player_id or pose.has("seen")
		if (known and not waiting and not is_out_on_farm(who)) or is_riding(who) or Time.get_ticks_msec() - pose.start > pose.ms:
			gathering.erase(who)
			if pose.has("next") and is_out_on_farm(who) and not is_riding(who):
				pose.next.start = Time.get_ticks_msec()
				gathering[who] = pose.next
	if not pet_poses.is_empty():
		for who: String in pet_poses.keys():
			if is_riding(who) or pet_poses[who].over() or farm.place_of(who) not in [ZonePresence.FARM, ZonePresence.DOME]:
				pet_poses.erase(who)
	for who: String in _cups.keys():
		cup_age(who, now)
	var guest: bool = _is_guest()
	if _was_guest and not guest:
		farm.gnat_jars.clear()
		farm.pitch_runs.clear()
		farm.fetch_runs.clear()
		farm.kite_air.clear()
		farm.project_hold = {}
		farm.seesaw = {}
		forget()  # left the host's farm
	_was_guest = guest
	if not in_dome.is_empty():
		for who: String in in_dome.keys():
			if not _in_dome(who) or (who != farm.local_player_id and now - int(in_dome[who].heard) > MOON_SILENT_MS):
				in_dome.erase(who)
	for who: String in _dome_hidden.keys():
		if not _in_dome(who):
			_dome_hidden.erase(who)
	prune_zone()
	if guest:
		return
	farm.prune_forage()
	farm.prune_snow()
	farm.prune_shapes()
	for who: String in farm._taming.keys():
		var turn: Dictionary = farm._taming[who]
		if TamingBar.expired(turn) or not TamingBar.here(farm, who, turn):
			farm.tame_cancel(who)
	DripMarbles.prune(farm)
	CaveJobs.prune(farm)
	for who: String in farm._mining.keys():
		var play: Dictionary = farm._mining[who]
		if not is_in_area(who, play.area) or Time.get_ticks_msec() - play.started > 10000 or (
				spot(in_area[who].pose).distance_to(play.at) > WalkAreaScene.REACH_M + AREA_SLACK_M):
			farm.mine_cancel(who)
	# A guest can move or leave before the reply to a cast arrives.
	for who: String in farm._pole_steps.keys():
		# A step past its limit stays, so pole_finish can say why it was not saved.
		if not Fishing.at_bench(farm, who):
			farm.pole_cancel(who)
	for who: String in farm._fish_bites.keys():
		var bite: Dictionary = farm._fish_bites[who]
		if Time.get_ticks_msec() - int(bite.t) > FishingBar.deadline(bite) or not Fishing.at_spot(farm, who, bite.spot):
			farm.fish_cancel(who)
	for who: String in farm._angling:
		var memory: Dictionary = farm._angling[who]
		if not farm._fish_bites.has(who) and (memory.get("streak", 0) > 0 or lines.has(who)) and not Fishing.at_spot(farm, who, memory.get("spot", "")):
			farm.fish_cancel(who)
	for who: String in lines.keys():
		if not is_out_on_farm(who) or farm.place_of(who) != ZonePresence.FARM:
			fishing_pose(who, "")
	for who: String in farm.gnat_jars.keys():
		if not GameState.Gnats.present(farm, who, farm.gnat_jars[who].day):
			farm.return_jar(who)
	for who: String in farm.kite_air.keys():
		if not Kites.allowed(farm, who) or now - farm.kite_air[who].start > 45000:
			farm.stop_kite(who)
	if not guest:
		StationProjects.tidy(farm, now)
	MoonPlay.tidy(farm)
	_hold_for_quiet_links(now)
	for player_id: String in out.keys() + in_zone.keys():
		if player_id == farm.local_player_id:
			continue
		if not player_id in session.players or (now - _heard_at.get(player_id, 0) > SILENT_MS and not (is_in_zone(player_id) and farm.trip_on_foot)):
			if not guest and is_out_on_farm(player_id) and player_id in session.players:
				_quiet_at[player_id] = [spot(out[player_id]), now]
			# A last outdoor pose can go quiet while the player is already at the tub.
			_go_in(player_id, player_id in farm._bath_turns and _in_dome(player_id))
	for player_id: String in in_area.keys():
		if player_id != farm.local_player_id and (not player_id in session.players or now - _heard_at.get(player_id, 0) > SILENT_MS):
			leave_area(player_id)
	BirdWallQuest.spring_back(farm)
	MailDropQuest.clear_watch(farm)
	_prune_moons(now)
	var crew_changed: bool = false
	for player_id: String in riding.keys():
		if player_id != farm.local_player_id and not player_id in session.players:
			riding.erase(player_id)
			crew_changed = true
	# Whatever took the motorcycle away or ran it flat, nobody stays in its sidecar.
	if not _is_guest():
		for bike_id: String in riding.values():
			if bike_id.begins_with(Motorcycle.ID):
				var bike := vehicle(bike_id)
				if not bike.here or bike.seats == 0:
					drop_passengers(bike_id, now)
	if riding.has(farm.local_player_id):
		var rover_id := riding_rover(farm.local_player_id)
		var driver: String = vehicle(rover_id).owner if GolfCart.owner_of(rover_id) != "" else driver_of(rover_id)
		if driver != "" and driver != farm.local_player_id and not driver in session.players:
			drop_passengers(rover_id, now)
			crew_changed = false
	if crew_changed:
		_broadcast_crew()
	if session.is_hosting() and session.players.size() > 1:
		var poses := out.duplicate()
		for who: String in out:
			poses[who] = out[who] + [CART_BACK] if _to_correct.has(who) and driving.has(who) else _tagged(who, out[who])
		for player_id: String in in_area:
			var entry: Dictionary = in_area[player_id]
			poses[player_id] = entry.pose + [entry.area]
		for player_id: String in in_zone:
			var entry: Dictionary = in_zone[player_id]
			var tag: String = _zone_tag_for(player_id)
			poses[player_id] = (entry["pose"] as Array) + [tag + ZONE_BACK if _to_correct.has(player_id) else tag]
		for player_id: String in on_moon:
			poses[player_id] = (on_moon[player_id]["pose"] as Array) + [moon_tag(on_moon[player_id]["moon"])]
		for player_id: String in in_dome:
			poses[player_id] = (in_dome[player_id].pose as Array) + [DOME_TAG]
		if _is_due(poses, now):
			session.tell_walkers(poses)
			_to_correct.clear()
		if _is_crew_due([riding, borrowed], now):
			_send_crew(false)


## Host: see LINK_QUIET_MS.
func _hold_for_quiet_links(now: int) -> void:
	if not session.has_method(&"is_quiet"):
		return
	for player_id: String in _heard_at:
		if session.is_quiet(player_id, LINK_QUIET_MS):
			@warning_ignore("integer_division")
			_heard_at[player_id] = maxi(_heard_at[player_id], now - SILENT_MS / 2)


## A return is also unscoped. Remember the loan on each screen so neither crossing
## resets people who stayed on the farm.
var _was_lent: bool = false


func _on_rover_place() -> void:
	prune_zone()
	var only: Variant = farm.get("rover_place_scope")
	if only is String and only != "":
		return
	var returning: bool = _was_lent and not farm.rover_lent
	_was_lent = farm.rover_lent
	if returning:
		return
	if farm.rover_lent:
		var tractor: String = farm.lent_rover()
		var driver := driver_of(tractor)
		if out.has(driver):
			_go_in(driver)
		if _is_guest():
			for who: String in passengers_of(tractor):
				riding.erase(who)
				if who == farm.local_player_id:
					_own_crew_changed_at = -GRACE_MS
					_told_riding_own = false
		else:
			drop_passengers(tractor)
		return
	# Full placement after a load.
	for who: String in driving.keys():
		park_cart(who)
	# Slice 336: a host on foot earning the tractor stays where they stand
	# (a guest's zone change or a depth change is not theirs).
	var host_id: String = GameState.HOST_PLAYER_ID
	var keep_host: bool = _tractor_job_open() and is_out_on_farm(host_id)
	var host_pose: Variant = out[host_id] if keep_host else null
	var host_heard: Variant = _heard_at.get(host_id) if keep_host else null
	for who: String in rolling:
		_empty_sidecar(who)
	for player_id: String in out:
		_heard_at.erase(player_id)
		_reach.erase(player_id)  # not a zone walker's
	out.clear()
	if keep_host:
		out[host_id] = host_pose
		if host_heard != null:
			_heard_at[host_id] = host_heard
	for player_id: String in rolling.keys():
		if not out.has(player_id):
			step_off(player_id)
	for player_id: String in finders.keys():
		if not out.has(player_id):
			finders.erase(player_id)
	_awaits_word = _is_guest()
	_drop_seated_cups()
	asking = false
	_own_changed_at = -GRACE_MS
	if _is_guest():
		riding.clear()
		_own_crew_changed_at = -GRACE_MS
		_told_riding_own = false


## Slice 336: on the host, a loaded farm with an unfinished tractor job starts
## on foot beside the host rover. A finished job (and every old save) does not.
## BOARD is still the job: boarding is what finishes it. A host already on foot
## is left where they stand.
func stand_host_for_tractor() -> void:
	if not _tractor_job_open() or is_out(GameState.HOST_PLAYER_ID) or farm.place_of(GameState.HOST_PLAYER_ID) in WALK_ZONES:
		return
	if farm.get("rover_place_scope") == GameState.TUNNEL_ROVER or is_riding(GameState.HOST_PLAYER_ID):
		return
	stand(GameState.HOST_PLAYER_ID, _clear_side_spot(GameState.ROVER, -1))


## Host: the tractor job is unfinished and the host rover is at the farm.
func _tractor_job_open() -> bool:
	if farm == null or _is_guest():
		return false
	if not farm.get("tractor_job") is int or int(farm.tractor_job) >= GameState.TRACTOR_JOB_DONE:
		return false
	return farm.rover_transforms.has(GameState.ROVER) and not farm.rover_is_away(GameState.ROVER)


func _put_rides_away() -> void:
	for who: String in driving.keys():
		park_cart(who)
	for who: String in rolling.keys():
		step_off(who)
	last_ride.clear()


func forget() -> void:
	_was_lent = farm != null and farm.rover_lent
	_by_hatch.clear()
	_leaving_room = ""
	ice_admitted = false
	_clear_lines()
	_put_rides_away()
	finders.clear()
	_clear_cups()
	borrowed.clear()
	suit_lamps.clear()
	in_zone.clear()
	on_moon.clear()
	my_room = {}
	_station_last.clear()
	in_dome.clear()
	_dome_hidden.clear()
	_sent_at = -STILL_MS
	for player_id: String in in_area:
		_release_bench(player_id)
	in_area.clear()
	area_since.clear()
	_left_room.clear()
	_area_at.clear()
	_walked_in.clear()
	_quiet_at.clear()
	_side_passes.clear()
	_side_ready.clear()
	_side_left.clear()
	_side_refused.clear()
	_side_unseen_at = -1
	_side_shut_out = false
	_side_told_room = ""
	SideRooms.clear_arrival()
	out.clear()
	riding.clear()
	bike_nodes.clear()
	_heard_at.clear()
	_reach.clear()
	_corrected_at.clear()
	_to_correct.clear()
	_cart_flat_until.clear()
	asking = false
	_own_changed_at = -GRACE_MS
	_own_crew_changed_at = -GRACE_MS
	_told_riding_own = false
	_crew_sent_at = -STILL_MS
	_crew_sent_hash = 0
	carried_notice = {}
	forgotten.emit()


## Puts a player on foot in the walk area `area_id` at `pose`.
func enter_area(player_id: String, area_id: String, pose: Array = [0.0, 0.0, 0.0, 0.0, 0.0]) -> void:
	if player_id == farm.local_player_id:
		_leaving_room = ""
		_side_passes.erase(player_id)  # They are in. Only a guest's pass waits for their next pose.
	in_dome.erase(player_id)
	if not _is_guest() and not is_in_area(player_id):
		if _walker_spot(player_id).is_finite():
			_walked_in[player_id] = true
		else:
			_walked_in.erase(player_id)
	_quiet_at.erase(player_id)
	park_cart(player_id)
	step_off(player_id)
	finders.erase(player_id)
	if not _is_guest() and not is_in_area(player_id, area_id):
		_release_bench(player_id)
		WalkPuzzles.forget_player(player_id)
		farm.visit_walk_area(area_id, player_id)
		if area_id == MaybeShed.ID and farm.get("maybe_invited") == false:
			MaybeCase.invite(farm)  # a parked rover rings for this too (CoopRovers._sample_biome)
	drop_cup(player_id)
	out.erase(player_id)
	if in_zone.has(player_id):
		note_hatch(player_id, area_id)
	in_zone.erase(player_id)
	if (_left_room.get(player_id, [area_id]) as Array)[0] != area_id:
		_left_room.erase(player_id)
	_move_area(player_id, area_id, func() -> void: in_area[player_id] = { "area": area_id, "pose": pose })

	# A visit is personal, like the other once-only fishing records.
	if farm != null and not _is_guest() and Fishing.AREA_SPOT_CELLS.has(area_id) and not farm.fish_paid.get(player_id, {}).has("deep_seen") and Fishing.by_local_pool(area_id, spot(pose)):
		farm.fish_paid.get_or_add(player_id, {})["deep_seen"] = true
		farm.fish_paid_changed.emit()


## Changes where `player_id` walks, by `move`. On the host, going into or out of the elevator
## also stops or starts the canyon's suit clock (slice 531).
func _move_area(player_id: String, to: String, move: Callable) -> void:
	var from: String = _area_of(player_id)
	if from != to and not _is_guest():
		area_since[player_id] = GameClock.elapsed_days
	if from != to and farm != null and player_id in farm._marble_turns:
		farm.cancel_turn(player_id)
	if from != to and farm != null:
		CaveJobs.left_area(farm, player_id)
	if from != to and farm != null and farm._mining.has(player_id):
		farm.mine_cancel(player_id)
	if from != to and Fishing.AREA_SPOT_CELLS.has(from) and not _is_guest():
		farm.fish_cancel(player_id)
	if _is_guest() or from == to or not (ElevatorRooms.has(from) or ElevatorRooms.has(to)):
		move.call()
	else:
		farm.move_through_air(player_id, move)
		# Out of the car is out of its bed: dawn takes up only who is still in it.
		if from == ElevatorRooms.CAR_ID:
			farm.forget_car_bed(player_id)


func _area_of(player_id: String) -> String:
	return str((in_area.get(player_id, {}) as Dictionary).get("area", ""))


## The player left the elevator for good, including a ride back to bed.
func forget_room(player_id: String) -> void:
	in_dome.erase(player_id)
	if ElevatorRooms.has(_area_of(player_id)):
		leave_area(player_id)
	if farm != null and not _is_guest():
		farm._air_stay.erase(player_id)
	_left_room.erase(player_id)


func leave_area(player_id: String, now: int = Time.get_ticks_msec()) -> void:
	WalkPuzzles.forget_player(player_id)
	var from_b_shift: bool = is_in_area(player_id, BShift.ID)
	var from_quiet_house: bool = is_in_area(player_id, QuietHouse.ID)
	var from_burrow_end: bool = is_in_area(player_id, BurrowEnd.ID)
	var from_cave: bool = is_in_area(player_id, SingingCave.ID)
	if in_area.has(player_id):
		var room: String = _area_of(player_id)
		var last_at: Vector3 = spot(in_area[player_id].pose)
		if not _is_guest() and ElevatorRooms.has(room):
			_note_doors(player_id, room, last_at, now)
		_move_area(player_id, "", func() -> void: in_area.erase(player_id))
		if not _is_guest() and (room == ElevatorRooms.LOBBY_ID or (farm != null and farm.elevator_state["second_at"] == player_id)):
			ElevatorBottom.check_hold(farm)
		_release_bench(player_id)
		_heard_at.erase(player_id)
		if room == LavaCrawl.ID and farm.trip_on_foot and farm.place_of(player_id) == ZoneDepth.ZONE:
			farm._set_place(player_id, ZoneDepth.ZONE, farm.rover_depth)
			arrive_below(player_id)
			if farm.rover_depth == 0:
				var mouth: Vector3 = LavaCrawl.hub_position()
				in_zone[player_id].pose = [mouth.x, 0.0, mouth.z, 0.0, 0.0]
		# A guest's own screen does this once the zone's scene is back (BasaltTunnels).
		if not _is_guest():
			back_from_hatch(player_id, now)
		var left_by_side_farm: bool = false
		if not _is_guest():
			left_by_side_farm = _note_side_doors(player_id, room, last_at, now)
		if not left_by_side_farm:
			if from_b_shift:
				_up_the_ladder(player_id)
			if from_quiet_house:
				_out_of_the_house(player_id)
			if from_burrow_end:
				_out_of_burrow_end(player_id)
			if from_cave:
				_out_of_the_cave(player_id)
			if _walked_in.has(player_id):
				_out_by_the_door(player_id, room)
		_walked_in.erase(player_id)
		if player_id == farm.local_player_id and _is_guest():
			# Refused in a room below a hatch, they come out in the hub: the room the host still has
			# them in is the one to leave. On the farm their first pose does it (_side_back_on_farm).
			var held: bool = _side_shut_out and _side_told_room != "" and SideRooms.place_of(room) != ZonePresence.FARM
			var leaving: String = _side_told_room if held else room
			_side_unseen_at = -1
			_side_shut_out = false
			_side_told_room = ""
			tell_left(leaving)


func tell_left(room: String) -> void:
	_leaving_room = room
	session.walk([0.0, 0.0, 0.0, 0.0, 0.0, SIDE_LEFT_TAG + room])


## Guest: wait for the previous climb out to be acknowledged before asking again.
func ask_ice_entry() -> void:
	if _leaving_room != IceCrawl.ID and is_in_zone(farm.local_player_id, IceDepth.ZONE):
		session.walk(pose_of(farm.local_player_id) + [ICE_ENTRY])


## Host: a guest who climbs out of B Shift stands by the hatch, on foot. Their own screen does
## the same. The long clock covers their farm scene loading.
func _up_the_ladder(player_id: String) -> void:
	if _is_guest() or player_id == farm.local_player_id or player_id not in farm.players_present():
		return
	if farm.place_of(player_id) == ZonePresence.FARM:
		stand(player_id, BShift.door_spot(farm.dug), Time.get_ticks_msec() + ARRIVAL_MS)


## Host: `player_id` asked at the hatch and may climb down to B Shift. Their first word from the
## room comes once their screen has changed.
func open_hatch(player_id: String) -> void:
	_hatch_pass[player_id] = true


## Host: B Shift is entered on foot, so unlike the other areas the walker may still be out on
## the farm by the hatch. Any floor cell will do: a guest dropped for silence down there
## comes back where they stand, and there is nothing in the room to skip.
func _may_enter_b_shift(player_id: String, area: WalkArea, at: Vector3) -> bool:
	return _hatch_pass.has(player_id) and SticksCase.is_open(farm) \
		and farm.place_of(player_id) == ZonePresence.FARM and BShift.on_floor(area, at)


## Host: a guest who leaves the Quiet House stands in front of its door, on foot, in the same
## way (slice 422).
func _out_of_the_house(player_id: String) -> void:
	if _is_guest() or player_id == farm.local_player_id or player_id not in farm.players_present():
		return
	if farm.place_of(player_id) == ZonePresence.FARM:
		stand(player_id, QuietHouse.door_spot(farm.dug), Time.get_ticks_msec() + ARRIVAL_MS)


## Host: a guest who walked into The Maybe or the ruin stands in front of its door again.
func _out_by_the_door(player_id: String, room: String) -> void:
	if _is_guest() or player_id == farm.local_player_id or player_id not in farm.players_present():
		return
	if FootDoor.step_of(room).is_finite() and farm.place_of(player_id) == ZonePresence.FARM:
		stand(player_id, FootDoor.spot_of(room, farm.dug), Time.get_ticks_msec() + ARRIVAL_MS)


## Host: where `player_id` is on foot on the farm, or was when they went quiet a moment ago.
func _walker_spot(player_id: String, now: int = Time.get_ticks_msec()) -> Vector3:
	if is_out_on_farm(player_id):
		return spot(out[player_id])
	var quiet: Array = _quiet_at.get(player_id, [])
	return quiet[0] if not quiet.is_empty() and now - int(quiet[1]) <= ARRIVAL_MS else Vector3.INF


## Host: whether a guest on foot may start in `area` at `at`: from its doorstep, at its entry.
func _may_walk_in(player_id: String, area: WalkArea, at: Vector3, now: int) -> bool:
	var step: Vector2 = FootDoor.step_of(area.id)
	if not step.is_finite() or farm.place_of(player_id) != ZonePresence.FARM or is_riding(player_id) or driving.has(player_id):
		return false
	var from: Vector3 = _walker_spot(player_id, now)
	if not from.is_finite() or Vector2(from.x, from.z).distance_to(step) > FootDoor.HOST_REACH_M:
		return false
	var cells: Array[Vector2i] = _entry_cells(area)
	if area.id == MaybeShed.ID:
		cells = [area.spawn_cell]
		if area.world_to_cell(at) != area.spawn_cell:
			return false
	return cells.any(func(cell: Vector2i) -> bool: return at.distance_to(area.cell_to_world(cell)) <= AREA_ENTRY_M)


## Host: `player_id` asked at the front door and may go into the Quiet House.
func open_quiet_door(player_id: String) -> void:
	_house_pass[player_id] = true


## Host: the Quiet House is entered on foot, and any floor cell will do, as in B Shift.
func _may_enter_quiet_house(player_id: String, area: WalkArea, at: Vector3) -> bool:
	return _house_pass.has(player_id) and QuietCase.stage_of(farm) != "" \
		and farm.place_of(player_id) == ZonePresence.FARM and QuietHouse.on_floor(area, at)


## Host: a guest who leaves Burrow End stands in front of its door, on foot, in the same way
## (slice 510).
func _out_of_burrow_end(player_id: String) -> void:
	if _is_guest() or player_id == farm.local_player_id or player_id not in farm.players_present():
		return
	if farm.place_of(player_id) == ZonePresence.FARM:
		stand(player_id, BurrowEnd.door_spot(farm.dug), Time.get_ticks_msec() + ARRIVAL_MS)


## Host: `player_id` asked at the door and may go into Burrow End.
func open_burrow_door(player_id: String) -> void:
	_burrow_pass[player_id] = true


## Host: Burrow End is entered on foot, and any floor cell will do, as in B Shift.
func _may_enter_burrow_end(player_id: String, area: WalkArea, at: Vector3) -> bool:
	return _burrow_pass.has(player_id) and BurrowCase.is_open(farm) \
		and farm.place_of(player_id) == ZonePresence.FARM and BurrowEnd.on_floor(area, at)


## Host: a guest who leaves the singing cave stands at its mouth, on foot, in the same way
## (slice 462).
func _out_of_the_cave(player_id: String) -> void:
	if _is_guest() or player_id == farm.local_player_id or player_id not in farm.players_present():
		return
	var mouth: Vector2 = EchoCase.mouth(farm.second_state)
	if farm.place_of(player_id) == ZonePresence.FARM and mouth.is_finite():
		stand(player_id, SingingCave.door_spot(farm.dug, mouth), Time.get_ticks_msec() + ARRIVAL_MS)


## Host: `player_id` asked at the cave's mouth and may go in.
func open_cave_door(player_id: String) -> void:
	_cave_pass[player_id] = true


## Host: the singing cave is entered on foot, and any floor cell will do, as in B Shift.
func _may_enter_cave(player_id: String, area: WalkArea, at: Vector3) -> bool:
	return _cave_pass.has(player_id) and EchoCase.open(farm) \
		and farm.place_of(player_id) == ZonePresence.FARM and SingingCave.on_floor(area, at)


## The bench end goes back to Tibby when its holder leaves (slice 376).
func _release_bench(player_id: String) -> void:
	if farm != null and farm.get("maybe_holder") == player_id and not _is_guest():
		farm.maybe_holder = ""
		farm.maybe_changed.emit()


func is_in_area(player_id: String, area_id: String = "") -> bool:
	return in_area.has(player_id) and (area_id == "" or str((in_area[player_id] as Dictionary)["area"]) == area_id)


## Player -> pose of everyone in `area_id`.
func area_poses(area_id: String) -> Dictionary:
	var found: Dictionary = {}
	for player_id: Variant in in_area:
		var entry: Dictionary = in_area[player_id]
		if str(entry["area"]) == area_id:
			found[player_id] = entry["pose"]
	return found


## A return to spawn from a ledge (or the last step before it) is not a walk.
func _fall_return(area: WalkArea, last: Vector3, at: Vector3) -> bool:
	if area == null or not area.has_hazard("falls") or at.distance_to(area.cell_to_world(area.spawn_cell)) > AREA_ENTRY_M:
		return false
	var cell := area.world_to_cell(last)
	for offset: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if area.char_at(cell + offset) == WalkArea.LEDGE:
			return true
	return false


## This screen's walker in an area: its pose is kept for the others, and sent as any walk pose.
func area_moved(area_id: String, at: Vector3, yaw: float, speed_mps: float, now: int = Time.get_ticks_msec()) -> void:
	var pose: Array = [at.x, at.y, at.z, yaw, speed_mps]
	# The host's own walker earns Stamina here; a guest's is counted by the host (area_walked).
	if not _is_guest() and speed_mps > 0.0 and is_in_area(farm.local_player_id, area_id):
		var last := spot(in_area[farm.local_player_id].pose)
		if not _fall_return(WalkArea.get_area(area_id), last, at):
			_count_walk(farm.local_player_id, last, at)
	enter_area(farm.local_player_id, area_id, pose)
	if not _is_guest() and (area_id == ElevatorRooms.LOBBY_ID or (farm != null and farm.elevator_state["second_at"] == farm.local_player_id)):
		ElevatorBottom.check_hold(farm)
	if _is_guest():
		var wire_pose := pose + [area_id]
		if _is_due(wire_pose, now):
			session.walk(wire_pose)


func area_walked(player_id: String, pose: Array, now: int) -> void:
	if not is_pose(pose) or absf(pose[4]) > AREA_MAX_MPS + 0.001:  # velocity rounding
		return
	var area_id: String = pose[5]
	if area_id == "" or area_id.begins_with(SIDE_LEFT_TAG):
		var room: String = area_id.trim_prefix(SIDE_LEFT_TAG)
		if room != "" and not is_in_area(player_id, room):
			return  # A repeated exit must keep the pass to the next room.
		_wipe_passes(player_id)
		leave_area(player_id, now)
		return
	var area: WalkArea = WalkArea.get_area(area_id)
	if area == null or is_riding(player_id):
		return
	var at: Vector3 = spot(pose)
	if is_in_area(player_id, area_id):
		# Already in: no faster than the area allows from the last accepted spot.
		var elapsed_s: float = maxf(0.0, (now - int(_area_at.get(player_id, now))) / 1000.0)
		var last: Vector3 = spot(in_area[player_id].pose)
		if area_id == WhiteWalk.ID and WhiteWalk.crosses_ridge(last, at):
			_refuse(player_id, "crossed a snow ridge", now)
			return
		var falling := _fall_return(area, last, at)
		if not falling and not area.is_ladder_jump(last, at) and last.distance_to(at) > AREA_MAX_MPS * elapsed_s + AREA_SLACK_M:
			_refuse(player_id, "an area walker %.1f m away in %.2f s" % [last.distance_to(at), elapsed_s], now)
			return
		# A lost approach or reset pose can hide a fall. Keep the speed check above,
		# but do not pay for a long jump back to the start even after a long silence.
		var reset := area.has_hazard("falls") and last.distance_to(at) > AREA_ENTRY_M \
				and at.distance_to(area.cell_to_world(area.spawn_cell)) <= AREA_ENTRY_M
		if falling or reset:
			_walk_spare.erase(player_id)
		elif absf(float(pose[4])) > STOPPED_MPS:
			# The 1 m of slack is for the check above. It is not walked metres.
			# Messages that bunch after a late one draw on what it did not use.
			# Only time banks metres: the per-message tolerance is never carried over.
			var earned_m: float = float(_walk_spare.get(player_id, 0.0)) + absf(float(pose[4])) * elapsed_s
			_walk_spare[player_id] = clampf(earned_m - Vector2(at.x - last.x, at.z - last.z).length(), 0.0, LAG_SLACK_M)
			_count_walk(player_id, last, at, earned_m + WALK_SLACK_M)
	elif not _may_enter_area(player_id, area, at, now):
		_refuse(player_id, "an area entry at %s" % [at], now)
		if not SideRooms.doors_of(area_id).is_empty():
			_side_refused[player_id] = [area_id, now]
		return
	_side_refused.erase(player_id)
	if not is_in_area(player_id, area_id):
		_walk_spare.erase(player_id)
	WalkAreaXp.walked(farm, player_id, area, at, not is_in_area(player_id, area_id), now)
	enter_area(player_id, area_id, pose.slice(0, 5))
	_side_ready[player_id] = _side_doors_near(area, at, [])
	if ElevatorRooms.has(area_id):
		# Walk messages can get lost, the one that says they left too.
		_note_doors(player_id, area_id, at, now)
	if area_id == ElevatorRooms.LOBBY_ID or (farm != null and farm.elevator_state["second_at"] == player_id):
		ElevatorBottom.check_hold(farm)
	_area_at[player_id] = now
	_heard_at[player_id] = now


## Host: counts a walker's step toward Stamina XP (GameState.add_walk_distance).
## `max_m` < 0 counts any step. A positive max drops a longer one: a flood or
## another snap. The caller still keeps the pose. `drained`: the ride's battery has paid already.
func _count_walk(player_id: String, from: Vector3, to: Vector3, max_m: float = -1.0, drained: bool = false) -> void:
	var step: float = Vector2(to.x - from.x, to.z - from.z).length()
	if step <= 0.0:
		return
	# A step longer than walking allows (a flood, a rescue, or a pose that came in early)
	# counts only what walking could cover, so jitter loses a little, never the whole step.
	if max_m >= 0.0:
		step = minf(step, max_m)
	if MineCart.riding(self, player_id):
		return  # neither walking nor road riding
	if rolling.has(player_id):
		if FirstWheels.powered(rolling[player_id]) and not drained:
			farm.drain_ride(player_id, step, rolling[player_id])
		var road: FirstWheels = roads[player_id]
		road.sample(Vector2(to.x, to.z), farm.stone_pieces, Time.get_ticks_msec())
		if road.sampled:
			farm.add_ride_distance(step, player_id)
	else:
		farm.add_walk_distance(step, player_id)


## Where each hub-hatch on-foot area is entered from: area id -> [the zone it hangs off, a Callable
## taking the rover's spot and saying whether it is parked at that hub's hatch]. One more line for a new area.
func _area_entries() -> Dictionary:
	return {
		MineCrawl.ID: [MineDepth.ZONE, MineCrawl.near_hub_hatch],
		OlympusCrawl.ID: [OlympusDepth.ZONE, OlympusCrawl.near_hub_hatch],
		LavaCrawl.ID: [LavaHub.ZONE, LavaCrawl.near_hub_hatch],
		AquiferCrawl.ID: [AquiferDepth.ZONE, AquiferCrawl.near_hub_hatch],
		VentMaze.ID: [MineDepth.ZONE, VentMaze.near_hub_hatch],
		IceCrawl.ID: [IceDepth.ZONE, IceCrawl.near_hub_hatch],
		VallesCrawl.ID: [VallesDepth.ZONE, VallesCrawl.near_hub_hatch],
		PolarCrawl.ID: [PolarDepth.ZONE, PolarCrawl.near_hub_hatch],
	}


## Host: the ways out of an elevator room. A guest's clock may run a little ahead, so a car that is
## about to arrive counts as there.
func _open_doors(room: String) -> Array[Dictionary]:
	var now: float = GameClock.elapsed_days
	var doors: Array[Dictionary] = ElevatorCar.ways(farm.elevator_state, room, now)
	for way: Dictionary in ElevatorCar.ways(farm.elevator_state, room, now + GameClock.MAX_AHEAD_DAYS):
		if way not in doors:
			doors.append(way)
	return doors


## Host: `player_id` was heard from in `room`, or left it. The gate may shut while their word is on
## its way, so a door counts for a moment after it was last seen open, however many poses follow.
func _note_doors(player_id: String, room: String, at: Vector3, now: int) -> void:
	var doors: Dictionary = {}
	var heard: Array = _left_room.get(player_id, [])
	if not heard.is_empty() and heard[0] == room:
		for to: String in heard[2]:
			if now - int(heard[2][to][1]) <= 2 * STILL_MS:
				doors[to] = heard[2][to]
	for way: Dictionary in _open_doors(room):
		doors[way.to_area] = [way, now]
	_left_room[player_id] = [room, now, doors, at]


## A walker can be between scenes when the car leaves. Honor the door they stepped through.
func _came_down_stairs(player_id: String, area: WalkArea, at: Vector3, now: int) -> bool:
	if farm.place_of(player_id) != VallesDepth.ZONE or farm.depth_of(player_id) != 0:
		return false
	var from: String = _area_of(player_id)
	var left: Array = _left_room.get(player_id, [])
	var ways: Array[Dictionary] = []
	if from != "":
		ways = ElevatorCar.ways(farm.elevator_state, from, GameClock.elapsed_days)
	if not left.is_empty() and now - int(left[1]) <= ARRIVAL_MS:
		for door: Array in left[2].values():
			ways.append(door[0])
		# Their screen could not open the next room, so they are still where they were. In the lobby
		# only by the gate: its other way out is the canyon.
		if from == "" and left[0] == area.id and at.distance_to(left[3]) <= AREA_ENTRY_M \
				and (area.id != ElevatorRooms.LOBBY_ID or at.distance_to(area.cell_to_world(ElevatorRooms.gate_cell(area.id))) <= AREA_ENTRY_M):
			return true
	# The door is reached on foot, or in the parked rover.
	var there: Variant = farm.tunnel_actor(player_id) if is_in_zone(player_id) else (rovers.place(GameState.TUNNEL_ROVER).origin if rovers != null else null)
	if from == "" and area.id == ElevatorRooms.LOBBY_ID and there != null and ElevatorDoor.near_hub(there):
		ways.append_array(ElevatorCar.ways(farm.elevator_state, VallesDepth.ZONE, GameClock.elapsed_days))
	for way: Dictionary in ways:
		if way.to_area == area.id and at.distance_to(area.cell_to_world(way.to_cell)) <= AREA_ENTRY_M:
			return true
	return false


## Host: a guest may start in an area only from the place it leads from, and at one of the
## area's own ways in. A hub crawl (mine, Olympus): the host has the guest in the zone with the
## trip rover parked at the hub hatch, and the entry is at the start. The colony ruin (slice 324):
## the guest is on the farm with their own rover parked at the ruin's entrance (the guest's
## screen checks that it stopped; the host checks the place only, see below); the
## entry is at the airlock start or where a stair from the other floor lands.
func _may_enter_area(player_id: String, area: WalkArea, at: Vector3, now: int = Time.get_ticks_msec()) -> bool:
	if _may_enter_side_room(player_id, area, at, now):
		return true
	if area.id == BShift.ID:  # slice 420
		return _may_enter_b_shift(player_id, area, at)
	if area.id == QuietHouse.ID:  # slice 422
		return _may_enter_quiet_house(player_id, area, at)
	if area.id == BurrowEnd.ID:  # slice 510
		return _may_enter_burrow_end(player_id, area, at)
	if area.id == SingingCave.ID:  # slice 462
		return _may_enter_cave(player_id, area, at)
	if _may_walk_in(player_id, area, at, now):  # slice 1237
		return true
	if is_in_zone(player_id) and _area_entries().has(area.id):
		# A walker goes in from their own place; where the tractor stands does not matter.
		var hatch: Array = _area_entries()[area.id]
		var origin: Variant = farm.tunnel_actor(player_id)
		return beside_rover(player_id) and hatch[0] == farm.rover_zone and farm.rover_depth == 0 and origin != null \
				and (hatch[1] as Callable).call(origin) and at.distance_to(area.cell_to_world(area.spawn_cell)) <= AREA_ENTRY_M
	if ElevatorRooms.has(area.id) and is_in_zone(player_id):
		return beside_rover(player_id) and _came_down_stairs(player_id, area, at, now)
	if is_out(player_id):
		return false
	if ElevatorRooms.has(area.id):
		return _came_down_stairs(player_id, area, at, now)
	var entry: Array = _area_entries().get(area.id, [])
	if not entry.is_empty():
		if farm.place_of(player_id) != entry[0] or farm.depth_of(player_id) != 0:
			return false
		if not (entry[1] as Callable).call(rovers.place(GameState.TUNNEL_ROVER).origin):
			return false
		return at.distance_to(area.cell_to_world(area.spawn_cell)) <= AREA_ENTRY_M
	if area.id == MaybeShed.ID:  # slice 376: like the ruin, only the driver knows the stop is fresh
		var parked: Vector3 = rovers.place(driven_rover(player_id)).origin
		return farm.place_of(player_id) == ZonePresence.FARM and MaybeShed.parked_at_entrance(parked, 0.0) \
			and area.world_to_cell(at) == area.spawn_cell and at.distance_to(area.cell_to_world(area.spawn_cell)) <= AREA_ENTRY_M
	if ColonyRuin.is_ruin(area.id):
		if farm.place_of(player_id) != ZonePresence.FARM:
			return false
		var rover_id: String = driven_rover(player_id)
		# The place only: the guest's farm scene is gone once inside, so the last streamed pose is
		# never refreshed and its speed may predate the stop (the guest's own screen checks that).
		# Someone who walked in takes the stairs without one.
		var on_foot: bool = _walked_in.has(player_id) and ColonyRuin.is_ruin(_area_of(player_id))
		if not on_foot and not ColonyRuin.parked_at_entrance(rovers.place(rover_id).origin, 0.0):
			return false
		for cell: Vector2i in _entry_cells(area):
			if at.distance_to(area.cell_to_world(cell)) <= AREA_ENTRY_M:
				return true
	return false


## Where a walker may first appear in `area`: its start, when it has a hatch of its own, and
## every cell a stair from another area lands on.
static func _entry_cells(area: WalkArea) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if area.has_exit():
		out.append(area.spawn_cell)
	for other_id: String in WalkArea.ids():
		for stair: Dictionary in WalkArea.get_area(other_id).stairs:
			if str(stair["to_area"]) == area.id:
				out.append(stair["to_cell"])
	return out


## Host: a guest's battery pays for the whole step the host took, whatever speed the pose reported.
func _drain_guest(who: String, kind: String, from: Vector3, to: Vector3, now: int) -> void:
	if farm.ride_charge(who, kind) == 0.0:
		return
	farm.drain_ride(who, Vector2(to.x - from.x, to.z - from.z).length(), kind)
	if rolling.get(who) == kind and farm.ride_charge(who, kind) == 0.0:
		_flat_until[who] = now + FLAT_GRACE_MS


func _ride_limit(who: String, kind: String, now: int) -> float:
	if kind == "":
		return BURST_MPS
	if kind == MineCart.ID:
		return MineCart.top_mps(farm, who) + MineCart.SPEED_SLACK_MPS
	if FirstWheels.powered(kind) and farm.ride_charge(who, kind) == 0.0 and (rolling.get(who) != kind or now >= _flat_until.get(who, 0)):
		return BURST_MPS
	return FirstWheels.SPEEDS[kind].limit


## Host: a guest says where it walks.
func _on_walked(player_id: String, pose: Array, now: int = Time.get_ticks_msec()) -> void:
	# Even a late indoor pose must never go through the cart or farm checks.
	if pose.size() == 6 and pose[5] in [DOME_TAG, HOUSE_TAG]:
		if not _is_guest():
			_dome_walked(player_id, pose, now)
		return
	if driving.has(player_id) and not _is_guest():
		_cart_step(player_id, pose, now)
		return
	if pose.size() == 6 and pose[5] == "@cart":
		return
	var holding: bool = pose.size() == 6 and pose[5] == FINDER
	var kind: String = RIDE_TAGS.get(pose[5], "") if pose.size() == 6 else ""
	if holding or kind != "":
		pose = pose.slice(0, 5)
	if pose.size() == 6 and not _is_guest():
		# A zone tag, junk or not, never reaches a WalkArea.
		if moon_of_tag(pose[5]) != "":
			_moon_walked(player_id, pose, now)
		elif is_zone_tag(pose[5]):
			_zone_walked(player_id, pose, now)
		else:
			area_walked(player_id, pose, now)
		return
	if _is_guest() or not (is_out_on_farm(player_id) or _side_back_on_farm(player_id, pose, now)):
		return
	var heard: int = int(_heard_at.get(player_id, now))
	_heard_at[player_id] = now
	if kind != "" and (not on_farm(player_id) or not FirstWheels.owns(farm.rides, player_id, kind)
			or hands_busy(player_id) or not is_pose(pose) or Footbridge.wades(Vector2(pose[0], pose[2]))):
		kind = ""
	var limit: float = _ride_limit(player_id, kind, now)
	if pose.size() != 5 or not is_pose(pose) or absf(pose[4]) > limit:
		_refuse(player_id, "a walker at %s" % [pose], now)
		return
	var to: Vector3 = spot(pose)
	var reach: Array = _reach.get(player_id, [BURST_M, now])
	# Only the time after a believed tag can earn the faster refill.
	var refill: float = _ride_limit(player_id, rolling.get(player_id, ""), now)
	var previous: String = reach[2] if reach.size() > 2 else rolling.get(player_id, "")
	var powered: bool = FirstWheels.powered(kind)
	var swapping: bool = powered and FirstWheels.powered(previous) and previous != kind
	var on_foot: Array = reach.slice(-2)
	if swapping and rolling.get(player_id) == previous:
		# The incoming ride pays for this whole step, including a delayed packet.
		refill = limit
	var left: float = minf(BURST_M, reach[0] + (now - reach[1]) * refill / 1000.0)
	if swapping:
		left = minf(left, on_foot[0] + (now - on_foot[1]) * limit / 1000.0)
	var distance: float = spot(out[player_id]).distance_to(to)
	if distance > left:
		_refuse(player_id, "a walker %.1f m away, %.1f m allowed" % [distance, left], now)
		return
	if not _on_land(to) or absf(to.y - Terrain.height(Vector2(to.x, to.z), farm.dug)) > HEIGHT_M:
		_refuse(player_id, "a walker off the ground at %s" % [to], now)
		return
	var from: Vector3 = spot(out[player_id])
	# Remember the paying ride even if a command stepped the rider off between poses.
	var drained: bool = powered or FirstWheels.powered(previous)
	_set_ride(player_id, kind)
	if drained:
		_drain_guest(player_id, kind if powered else previous, from, to, now)
	# A still pose is a snap (leave_deep_water sends speed 0). A step longer than
	# walking at the reported speed since the last pose is a flood or a rescue.
	var speed: float = absf(float(pose[4]))
	var elapsed_s: float = maxf(0.0, (now - heard) / 1000.0)
	if speed > STOPPED_MPS:
		_count_walk(player_id, from, to, speed * elapsed_s + WALK_SLACK_M, drained)
		if farm.has_method(&"tractor_note_move"):
			farm.tractor_note_move(player_id, from, to)
	left -= distance
	if swapping or (drained and not powered):
		# Start the next ride from here so a second swap cannot reuse the first wait.
		on_foot = [minf(left, on_foot[0] + (now - on_foot[1]) * BURST_MPS / 1000.0), now]
		if not powered:
			left = on_foot[0]
	_reach[player_id] = [left, now] + ([kind] + on_foot if powered else [])
	out[player_id] = pose
	if holding:
		finders[player_id] = true
	else:
		finders.erase(player_id)
	_side_walks_outside(player_id)


## Host: a guest says where it walks in a zone. Only one the host already has on foot
## there, at that zone and depth: a pose never puts anyone out. Then as on the farm: the silence
## clock, the reach budget, the speed and Stamina; the place must be floor on today's map.
func _zone_walked(player_id: String, pose: Array, now: int) -> void:
	prune_zone()
	if not is_in_zone(player_id):
		return  # a late pose after getting in, as on the farm
	var tagged: bool = MineCart.is_tag(pose[5])
	if tagged:
		pose = pose.slice(0, 5) + [MineCart.plain(pose[5])]
	var entering: bool = pose[5] == ICE_ENTRY
	var where: Array = [IceDepth.ZONE, 0] if entering else zone_of_tag(pose[5])
	if where.is_empty():
		_refuse(player_id, "a zone pose with a junk tag", now)
		return
	var entry: Dictionary = in_zone[player_id]
	if entry["zone"] != where[0] or entry["depth"] != where[1]:
		_refuse(player_id, "a zone pose at the wrong depth or zone", now)
		return
	var heard: int = int(_heard_at.get(player_id, now))
	_heard_at[player_id] = now
	var said: Array = pose.slice(0, 5)
	var kind: String = MineCart.ID if tagged else ""
	if tagged and (not FirstWheels.owns(farm.rides, player_id, kind) or ride_problem(player_id, kind) != ""):
		step_off(player_id)
		_to_correct[player_id] = true
		_refuse(player_id, "a mine cart this walker cannot ride", now)
		return
	if not is_sane(said, _ride_limit(player_id, kind, now)):
		if tagged and is_pose(said):
			_to_correct[player_id] = true
		_refuse(player_id, "a zone walker at %s" % [said], now)
		return
	var from: Vector3 = spot(entry["pose"])
	var to: Vector3 = spot(said)
	var reach: Array = _reach.get(player_id, [BURST_M, now])
	# Only the time after a believed tag earns the cart's speed, as on the farm.
	var refill: float = _ride_limit(player_id, rolling.get(player_id, ""), now)
	var left: float = minf(BURST_M, reach[0] + (now - reach[1]) * refill / 1000.0)
	var distance: float = from.distance_to(to)
	if distance > left:
		_to_correct[player_id] = true
		_refuse(player_id, "a zone walker %.1f m away, %.1f m allowed" % [distance, left], now)
		return
	if absf(to.y) > ZONE_HEIGHT_M or (tagged and not _zone_floor(to, MineCart.RADIUS_M - BLOCK_SLACK_M)) or not _zone_step_clear(from, Vector3(to.x, 0.0, to.z)) \
			or (tagged and not _cart_path_clear(from, to, MineCart.riding(self, player_id))):
		_to_correct[player_id] = true
		_refuse(player_id, "a zone walker in the rock or the pool at %s" % [to], now)
		return
	said[1] = 0.0  # the floor is level
	_set_ride(player_id, kind)
	var speed: float = absf(float(said[4]))
	if speed > STOPPED_MPS:
		_count_walk(player_id, from, to, speed * maxf(0.0, (now - heard) / 1000.0) + WALK_SLACK_M)
	_reach[player_id] = [left - distance, now]
	entry["pose"] = said
	_to_correct.erase(player_id)
	_side_walks_outside(player_id)
	_zone_moved(player_id, to)
	if entering:
		var area: WalkArea = WalkArea.get_area(IceCrawl.ID)
		var start: Vector3 = area.cell_to_world(area.spawn_cell)
		area_walked(player_id, [start.x, start.y, start.z, 0.0, 0.0, area.id], now)


## Host only, after accepting the step. Getting up keeps the paid night.
func _zone_moved(player_id: String, at: Vector3) -> void:
	# Walking in the hub confirms the lobby exit was not a move between elevator rooms.
	if farm.rover_zone == VallesDepth.ZONE and farm.rover_depth == 0:
		farm._air_stay.erase(player_id)
	if farm.is_camping(player_id) and not Camp.near(farm.rover_zone, at):
		farm.get_up(player_id)
	farm.watch_tube_walker(player_id)


## Host: keeps the guest where it was (so everyone else sees it there), logs it
## now and then, and tells the guest at the next tick. The guest's own screen
## keeps nearby predictions unless the host marked a correction.
func _refuse(player_id: String, what: String, now: int) -> void:
	session.note_refusal(player_id, "refused " + what, now)
	_sent_at = -STILL_MS


## Guest: the host says who is out and where.
func _on_told(poses: Dictionary, now: int = Time.get_ticks_msec()) -> void:
	if not _is_guest():
		return
	prune_zone()
	var own: String = farm.local_player_id
	var mine: Array = pose_of(own)
	var was_driving := driving.has(own)
	var sent_back := false
	driving.clear()
	var mine_zone: Variant = in_zone.get(own)
	var own_pose: Array = poses.get(own, [])
	var own_tag: String = own_pose[5] if own_pose.size() == 6 else ""
	ice_admitted = own_tag == IceCrawl.ID and _leaving_room != IceCrawl.ID
	if _leaving_room != "":
		if own_tag == _leaving_room:
			tell_left(_leaving_room)
		else:
			_leaving_room = ""
	out = {}
	in_zone = {}
	on_moon = {}
	in_dome.clear()
	_zone_day = GameClock.get_day_index()
	for player_id: String in in_area.keys():
		if player_id != own:
			in_area.erase(player_id)
	for player_id: String in rolling.keys():
		if player_id != own and not poses.has(player_id):
			step_off(player_id)
			last_ride.erase(player_id)
	for player_id: String in finders.keys():
		if player_id != own and not poses.has(player_id):
			finders.erase(player_id)
	for player_id: String in poses:
		var pose: Array = poses[player_id]
		if pose.size() == 6 and pose[5] == DOME_TAG:
			if player_id != own and _in_dome(player_id):
				in_dome[player_id] = {"pose": pose.slice(0, 5), "heard": now}
			continue
		if pose.size() == 6 and pose[5] in ["@cart", CART_BACK]:
			driving[player_id] = true
			sent_back = sent_back or (player_id == own and pose[5] == CART_BACK)
			pose = pose.slice(0, 5)
		var holding: bool = pose.size() == 6 and pose[5] == FINDER
		var kind: String = RIDE_TAGS.get(pose[5], "") if pose.size() == 6 else ""
		if holding or kind != "":
			pose = pose.slice(0, 5)
		elif pose.size() == 6 and MineCart.is_tag(pose[5]):
			var plain: String = MineCart.plain(pose[5])
			if zone_of_tag(plain.trim_suffix(ZONE_BACK)).is_empty():
				step_off(player_id)
				continue
			kind = MineCart.ID
			pose = pose.slice(0, 5) + [plain]
		elif player_id == own and own_tag.ends_with(ZONE_BACK) and MineCart.riding(self, own):
			step_off(own)  # the host sent this walker back and doesn't have it on the cart
		if driving.has(player_id):
			rolling.erase(player_id)
			finders.erase(player_id)
		elif player_id != own:
			_set_ride(player_id, kind)
			if holding:
				finders[player_id] = true
			else:
				finders.erase(player_id)
		if pose.size() == 6:
			var where: Array = zone_of_tag(pose[5].trim_suffix(ZONE_BACK))
			if moon_of_tag(pose[5]) != "":
				if player_id != own:
					on_moon[player_id] = { "moon": moon_of_tag(pose[5]), "pose": pose.slice(0, 5) }
			elif not where.is_empty():
				if player_id != own or not is_in_area(own):
					in_zone[player_id] = { "zone": where[0], "depth": where[1], "pose": pose.slice(0, 5) }
			elif is_zone_tag(pose[5]):
				pass  # junk: nobody
			elif player_id != own and WalkArea.get_area(pose[5]) != null:
				enter_area(player_id, pose[5], pose.slice(0, 5))
		elif player_id != own or not is_in_area(own):
			out[player_id] = pose
	_side_told(poses.get(own, []), now)
	_awaits_word = false
	# A missing walker loses the cup even during the grace period for our own pose.
	for who: String in _cups.keys():
		if not out.has(who):
			drop_cup(who)
	if was_driving != driving.has(own):
		if not asking and now - _own_changed_at > GRACE_MS:
			return
		# Said before the host heard that this screen sat down or got up.
		if was_driving:
			driving[own] = true
		else:
			driving.erase(own)
	elif sent_back:
		out[own][4] = 0.0
		return
	var told: bool = is_out(own)
	if told != mine.is_empty():
		# Both say the same. The host may not have taken where this walker went. In a zone
		# the host's zone and depth stand: only the pose is this screen's.
		if told and spot(mine).distance_to(spot(pose_of(own))) <= SNAP_M:
			if out.has(own) and mine_zone == null:
				out[own] = mine
			elif in_zone.has(own) and mine_zone != null and not own_tag.ends_with(ZONE_BACK) and in_zone[own]["zone"] == mine_zone["zone"] and in_zone[own]["depth"] == mine_zone["depth"]:
				in_zone[own] = mine_zone
	elif asking or _leaving_room != "" or now - _own_changed_at <= GRACE_MS:
		out.erase(own)
		in_zone.erase(own)
		if mine_zone != null:
			in_zone[own] = mine_zone
		elif not mine.is_empty():
			out[own] = mine
	prune_zone()


## Guest: the host says who is riding in which rover.
func _on_crew_told(riders: Dictionary, loans: Dictionary, now: int = Time.get_ticks_msec()) -> void:
	if not _is_guest():
		return
	var own: String = farm.local_player_id
	var mine: String = str(riding.get(own, ""))
	var was_told: bool = _told_riding_own
	# Crew updates can overtake replies. Keep our own loan until an answer or a return on foot.
	loans = loans.duplicate()
	loans.erase(own)
	if borrowed.has(own):
		loans[own] = borrowed[own]
	borrowed = loans
	riding = riders.duplicate()
	var told: bool = riding.has(own)
	_told_riding_own = told
	if told != (mine != ""):
		if was_told and not told:
			return
		if asking or now - _own_crew_changed_at <= GRACE_MS:
			riding.erase(own)
			if mine != "":
				riding[own] = mine
	for who: String in riding:
		step_off(who)


func _on_player_left(player_id: String) -> void:
	scoops.erase(player_id)
	shovels.erase(player_id)
	marble_poses.erase(player_id)
	farm._marble_answers.erase(player_id)
	farm._knock_answers.erase(player_id)
	farm._mug_answers.erase(player_id)
	bath_poses.erase(player_id)
	farm._bath_answers.erase(player_id)
	farm._egg_answers.erase(player_id)
	farm._core_answers.erase(player_id)
	farm._frost_answers.erase(player_id)
	farm._asterisk_answers.erase(player_id)
	farm._display_answers.erase(player_id)
	farm._grit_answers.erase(player_id)
	farm._radio_answers.erase(player_id)
	farm._rabbit_answers.erase(player_id)
	farm._tortoise_answers.erase(player_id)
	farm._dew_answers.erase(player_id)
	farm._pollen_answers.erase(player_id)
	farm._wash_answers.erase(player_id)
	farm._stack_answers.erase(player_id)
	farm._puff_answers.erase(player_id)
	cave_job_poses.erase(player_id)
	CaveJobs.forget_answers(farm, player_id)
	last_ride.erase(player_id)
	farm.return_jar(player_id)
	StationProjects.let_go(farm, player_id)
	suit_lamps.erase(player_id)
	if farm.kite_air.erase(player_id):
		farm.kites_changed.emit()
	MoonPlay.get_off(farm, player_id)
	_hatch_pass.erase(player_id)
	_cave_pass.erase(player_id)
	_house_pass.erase(player_id)
	_burrow_pass.erase(player_id)
	leave_area(player_id)
	forget_room(player_id)
	_side_ready.erase(player_id)
	_side_passes.erase(player_id)
	_side_left.erase(player_id)
	_side_refused.erase(player_id)
	on_moon.erase(player_id)
	_station_last.erase(player_id)
	_go_in(player_id)
	if riding.erase(player_id):
		_broadcast_crew()
	if _is_guest():
		end_loan(player_id)
	else:
		UmbraQuests.left(farm, player_id)
		stop_driving(player_id)
		if farm.get("well_crew"):
			WellRig.tidy(farm)
		if farm.get("hut_holder") == player_id:
			HutCase.free_seat(farm)
		if farm != null and farm.elevator_state["second_at"] == player_id:
			ElevatorBottom.check_hold(farm)


func _on_player_joined(player_id: String) -> void:
	if session != null and session.is_hosting():
		for who: String in scoops:
			if Time.get_ticks_msec() - scoops[who].start < 500:
				session.tell_pick(who, "digger", "", scoops[who].phase, 0, player_id)
		for who: String in shovels:
			session.tell_pick(who, "shovel", "0,0", "hold", 0, player_id)
		for who: String in farm._foraging:
			var round: Dictionary = farm._foraging[who]
			if round.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, "forage", round.id, round.style, round.mode, player_id)
		KnockStones.tell_joiner(self, player_id)
		MugTrays.tell_joiner(self, player_id)
		EggRuns.tell_joiner(self, player_id)
		CoreHalves.tell_joiner(self, player_id)
		FrostZippers.tell_joiner(self, player_id)
		AsteriskSays.tell_joiner(self, player_id)
		LinsDisplay.tell_joiner(self, player_id)
		for who: String in farm._grit_turns:
			var turn: Dictionary = farm._grit_turns[who]
			if turn.answer.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, "grit", KnockStones.pose_id(turn.at), "rock", turn.answer.mode, player_id)
		for who: String in farm._radio_turns:
			var turn: Dictionary = farm._radio_turns[who]
			if turn.answer.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, "radio", KnockStones.pose_id(turn.at), "tune", turn.answer.mode, player_id)
		RabbitCrossing.tell_joiner(self, player_id)
		TortoiseSpots.tell_joiner(self, player_id)
		DewTrays.tell_joiner(self, player_id)
		PollenPuffs.tell_joiner(self, player_id)
		for who: String in farm._bath_turns:
			var answer: Dictionary = farm._bath_turns[who].answer
			if answer.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, "bath", str(answer.clean), "rub", answer.mode, player_id)
		WashLine.tell_joiner(self, player_id)
		for who: String in farm._stack_turns:
			var stack: Dictionary = farm._stack_turns[who]
			if stack.answer.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, "wobble", WobbleStack.pose_id(stack), "stack", stack.answer.mode, player_id)
		PuffBoat.tell_joiner(self, player_id)
		for who: String in farm._brushing:
			var turn: Dictionary = farm._brushing[who]
			if not turn.off:
				session.tell_pick(who, "shape", str(turn.slot), "brush", turn.mode, player_id)
		for who: String in pet_poses:
			var pet: PetMoment = pet_poses[who]
			var elapsed_ms := Time.get_ticks_msec() - pet.started
			if not pet.over():
				session.tell_pet(who, pet.species, pet.phase, pet.mode, pet.rich, player_id, elapsed_ms)
		DripMarbles.tell_joiner(self, player_id)
		CaveJobs.tell_joiner(self, player_id)
		for who: String in farm._mining:
			var play: Dictionary = farm._mining[who]
			if play.style in MiningBar.STYLES and play.mode != MinigameSettings.Mode.OFF:
				session.tell_pick(who, play.area, play.id, play.style, play.mode, player_id)
		for who: String in angels:
			var pose: Dictionary = angels[who]
			session.tell_line(who, "snow", Vector3(pose.at.x, (Time.get_ticks_msec() - pose.start) * 0.001, pose.at.y), player_id)
		for who: String in lines:
			session.tell_line(who, lines[who].phase, lines[who].water, player_id)
	if session != null and session.is_hosting() and (not riding.is_empty() or not borrowed.is_empty()):
		_broadcast_crew()


func _go_in(player_id: String, keep_bath: bool = false) -> void:
	if not keep_bath:
		in_dome.erase(player_id)
	park_cart(player_id)
	step_off(player_id)
	if farm != null and farm._taming.has(player_id):
		farm.tame_cancel(player_id)
	if pet_poses.has(player_id):
		pet_pose(player_id, pet_poses[player_id].species, "")
	if farm != null:
		farm.pole_cancel(player_id)
	gathering.erase(player_id)
	if farm != null and farm._foraging.has(player_id):
		farm.forage_cancel(player_id)
	if farm != null and farm._snow_turns.has(player_id):
		farm.snow_cancel(farm._snow_turns[player_id].ticket, player_id)
	if farm != null and not keep_bath:
		farm.cancel_turn(player_id)
	if farm != null and farm._brushing.has(player_id):
		farm.shape_cancel(player_id)
	if farm != null and (farm._fish_bites.has(player_id) or farm._angling.has(player_id)):
		farm.fish_cancel(player_id)
	else:
		fishing_pose(player_id, "")
	finders.erase(player_id)
	if farm != null and not _is_guest():
		GameState.Shoes.cancel(farm, player_id)
		PetFetch.cancel(farm, player_id)
		farm.return_jar(player_id)
	drop_cup(player_id)
	bike_nodes.erase(player_id)
	out.erase(player_id)
	in_zone.erase(player_id)
	_heard_at.erase(player_id)
	_reach.erase(player_id)


func _near_rover(player_id: String, at: Vector3) -> bool:
	return _near_rover_id(farm.rover_for(player_id), at)


func _near_rover_id(rover_id: String, at: Vector3) -> bool:
	var info := vehicle(rover_id)
	return info.here and info.at.origin.distance_to(at) <= (GolfCart.REACH if info.cart else REACH_M)


## Clear ground beside a cart or a sidecar, for its passenger.
func _seat_exit(id: String, info: Dictionary) -> Vector3:
	return GolfCart.exit_beside(farm, info.at) if id.begins_with(Motorcycle.ID) else GolfCart.exit_at(farm, info.owner, true)


func _clear_side_spot(rover_id: String, slot: int, passenger: String = "") -> Vector3:
	# Use the same capsule and ray as a normal hop off, while the seat is still known.
	if passenger != "" and is_instance_valid(farm_walkers) and farm_walkers.is_inside_tree():
		var rover := farm_walkers._rover_node(rover_id)
		if rover != null and rover.is_inside_tree() and not farm.rover_is_away(rover_id):
			var spot_on_farm := farm_walkers._ground_spot(rover, passenger)
			if spot_on_farm.is_finite() and _clear_drop(spot_on_farm, []):
				return spot_on_farm
	var t: Transform3D = Transform3D.IDENTITY
	var info := vehicle(rover_id)
	if info.cart and info.here:
		var side := _seat_exit(rover_id, info)
		if side.is_finite():
			return side
		t = info.at
	elif rover_id.begins_with(Motorcycle.ID):
		# A sidecar with no pose at all has no place of its own, so the passenger goes to the pad.
		t = info.at if out.has(info.owner) else Transform3D(Basis.IDENTITY, farm._pad_spot())
	elif rovers != null and rovers.has_place(rover_id):
		t = rovers.place(rover_id)
	elif farm != null and farm.rover_transforms.has(rover_id):
		t = farm.parked_rover_transform(rover_id)
	var yaw: float = t.basis.get_euler().y
	# With the host elsewhere, use the farm's solid footprints instead.
	var solids := GolfCart.solids_for(farm)
	for offset: Vector3 in FarmWalkers.seat_spots(slot) if slot >= 0 else FarmWalkers.spots_for(0):
		var at: Vector3 = t.origin + offset.rotated(Vector3.UP, yaw)
		if _clear_drop(at, solids) and not _bike_drop_blocked(rover_id, at):
			return GolfCart.ground(farm, GolfCart.flat(at))
	# Keep looking past a boxed-in rover. Try more spots on the wider rings.
	for ring: int in range(1, Terrain.HALF_M * 2):
		var radius := 0.5 + 1.5 * ring
		var steps := maxi(8, ring * 4)
		for step: int in steps:
			var angle: float = TAU * float(step) / steps
			var at := Vector3(t.origin.x + cos(angle) * radius, 0.0, t.origin.z + sin(angle) * radius)
			if _clear_drop(at, solids) and not _bike_drop_blocked(rover_id, at):
				return GolfCart.ground(farm, GolfCart.flat(at))
	return GolfCart.ground(farm, GolfCart.flat(t.origin))


## A sidecar's wider search must not come back to a spot a body on the farm already refused.
func _bike_drop_blocked(id: String, at: Vector3) -> bool:
	return id.begins_with(Motorcycle.ID) and GolfCart.body_at(self, GolfCart.ground(farm, GolfCart.flat(at)))


func spot_taken(at: Vector3, skip: String = "") -> bool:
	for player: String in out:
		if player != skip and GolfCart.flat(spot(out[player]) - at).length() < 2.0 * Walker.RADIUS_M:
			return true
	return false


func _clear_drop(at: Vector3, solids: Array[Rect2]) -> bool:
	return _on_land(at) and not spot_taken(at) and GolfCart.clear(farm, "", Transform3D(Basis.IDENTITY, at), solids, true)


func _broadcast_crew() -> void:
	_crew_sent_at = -STILL_MS
	if session != null and session.is_hosting() and session.players.size() > 1:
		_send_crew(true)
		_crew_sent_at = Time.get_ticks_msec()
		_crew_sent_hash = hash([riding, borrowed])


func _send_crew(reliable: bool) -> void:
	if session != null and session.has_method(&"tell_crew"):
		session.tell_crew(riding, borrowed, reliable)


func _on_land(at: Vector3) -> bool:
	return maxf(absf(at.x), absf(at.z)) <= Terrain.HALF_M and not Footbridge.is_deep(Vector2(at.x, at.z))


## True if `what` changed and MOVING_MS went by, or STILL_MS did. Who is in the first talk at
## Burrow End goes along with the steps, so a change in that counts too.
func _is_due(what: Variant, now: int) -> bool:
	var mark: int = hash([what, session.burrow_reading, session.burrow_readers])
	if now - _sent_at < (STILL_MS if mark == _sent_hash else MOVING_MS):
		return false
	_sent_at = now
	_sent_hash = mark
	return true


func _is_crew_due(what: Variant, now: int) -> bool:
	if now - _crew_sent_at < (STILL_MS if hash(what) == _crew_sent_hash else MOVING_MS):
		return false
	_crew_sent_at = now
	_crew_sent_hash = hash(what)
	return true


func _is_guest() -> bool:
	return session._farm_commands().guest


# --- Side rooms (slice 601) ------------------------------------------------------
# A guest starts in a room only at the landing of a door they used a moment ago (SideRooms).

## "I left", with the room's name behind it.
const SIDE_LEFT_TAG: String = "left:"

## Host: player -> [{ "door", "area", "lands", "at", "from" }], one for each door they may have gone
## through. "from" is the room they left by it, "" for a door opened on the farm.
var _side_passes: Dictionary = {}
## Host: player -> ids of the doors open and in reach at their last accepted pose, so a door
## that shuts a moment later still lets them through.
var _side_ready: Dictionary = {}
## Host: player -> [room, spot, time] they left. If their screen could not open the next
## room, they are still there.
var _side_left: Dictionary = {}
## Host: player -> [room, time] of the last side room they were refused in.
var _side_refused: Dictionary = {}
## Guest: since when the host has not had this player in the side room they are in, or -1.
var _side_unseen_at: int = -1
var _side_shut_out: bool = false
## Guest: the room the host has this player in, or "".
var _side_told_room: String = ""


## Host: `player_id` opened a door on the farm and may go in at its landing. The command that
## calls this has checked that they stand at the door.
func open_side_door(player_id: String, door_id: String, now: int = Time.get_ticks_msec()) -> void:
	var entry: Dictionary = SideRooms.door(door_id)
	if SideRooms.end_in(entry, "").is_empty() or not SideRooms.is_open(entry, farm):
		return
	var other: Dictionary = SideRooms.other_end(entry, "")
	_side_left.erase(player_id)
	_side_passes[player_id] = [{ "door": door_id, "area": other["area"], "lands": SideRooms.lands(other, farm), "at": now, "from": "" }]


## Host: somebody is in `area_id`, or went through a side door to it a moment ago.
func is_bound_for(area_id: String, now: int = Time.get_ticks_msec()) -> bool:
	return in_area.keys().any(func(who: String) -> bool: return is_in_area(who, area_id)) or _side_passes.values().any(
		func(passes: Array) -> bool: return passes.any(func(one: Dictionary) -> bool: return one["area"] == area_id and now - int(one["at"]) <= ARRIVAL_MS))


## Guest: the host does not have this player in the room their screen shows.
func is_shut_out() -> bool:
	return _side_shut_out


func _wipe_passes(player_id: String) -> void:
	_hatch_pass.erase(player_id)
	_house_pass.erase(player_id)
	_burrow_pass.erase(player_id)
	_cave_pass.erase(player_id)
	_side_passes.erase(player_id)


## Ids of the side doors of `area` in reach of `at` that are open now or named in `ready`.
func _side_doors_near(area: WalkArea, at: Vector3, ready: Array) -> Array[String]:
	var found: Array[String] = []
	for entry: Dictionary in SideRooms.doors_of(area.id):
		var id: String = entry["id"]
		var door_at: Vector3 = area.cell_to_world(SideRooms.end_in(entry, area.id)["cell"])
		if at.distance_to(door_at) <= WalkArea.REACH_M + AREA_SLACK_M \
				and (id in ready or SideRooms.is_open_from(entry, area.id, farm)):
			found.append(id)
	return found


## Host: a guest is out of `room`, last seen at `at`. Notes a pass for each door in reach there.
## Says true when they came out on the farm by a side door, and stands them at it.
func _note_side_doors(player_id: String, room: String, at: Vector3, now: int, gone: bool = true) -> bool:
	var ready: Array = _side_ready.get(player_id, [])
	_side_ready.erase(player_id)
	if player_id == farm.local_player_id or SideRooms.doors_of(room).is_empty():
		return false
	var area: WalkArea = WalkArea.get_area(room)
	var passes: Array[Dictionary] = []
	var farm_door: String = ""
	var nearest: float = at.distance_to(area.cell_to_world(area.hatch_cell)) if area.has_exit() else INF
	for id: String in _side_doors_near(area, at, ready):
		var entry: Dictionary = SideRooms.door(id)
		var other: Dictionary = SideRooms.other_end(entry, room)
		if other["area"] != "":
			passes.append({ "door": id, "area": other["area"], "lands": SideRooms.lands(other, farm), "at": now, "from": room })
			continue
		var distance: float = at.distance_to(area.cell_to_world(SideRooms.end_in(entry, room)["cell"]))
		if distance <= nearest:
			nearest = distance
			farm_door = id
	_side_passes[player_id] = passes
	if not gone:
		return false
	_side_left[player_id] = [room, at, now]
	if farm_door == "" and passes.is_empty() and area.no_hatch and area.stairs.is_empty():
		farm_door = SideRooms.way_to_farm(room)  # out of air: their own screen puts them there too
	if farm_door == "":
		return false
	var there: Vector3 = SideRooms.farm_spot(farm_door, farm)
	if there.is_finite() and player_id in session.players and farm.place_of(player_id) == ZonePresence.FARM:
		stand(player_id, there, now + ARRIVAL_MS)
	return true


## Host: whether a noted pass lets `player_id` start in `area` at `at`. False says nothing about
## the older ways in, which are asked next.
func _may_enter_side_room(player_id: String, area: WalkArea, at: Vector3, now: int) -> bool:
	if SideRooms.doors_of(area.id).is_empty() or farm.place_of(player_id) != SideRooms.place_of(area.id):
		return false
	var from: String = _area_of(player_id)
	if from != "" and not SideRooms.doors_of(from).is_empty():
		# The word that they left got lost: go by where they were last seen.
		_note_side_doors(player_id, from, spot(in_area[player_id].pose), int(_heard_at.get(player_id, now)), false)
	var ok: bool = false
	var left: Array = _side_left.get(player_id, [])
	if from == "" and not left.is_empty() and left[0] == area.id:
		ok = now - int(left[2]) <= ARRIVAL_MS and at.distance_to(left[1]) <= AREA_ENTRY_M
	for noted: Dictionary in _side_passes.get(player_id, []):
		if noted["area"] != area.id or now - int(noted["at"]) > ARRIVAL_MS:
			continue
		# As it was at the door, and as it is now: a friend may have moved the story on in between.
		var end: Dictionary = SideRooms.other_end(SideRooms.door(noted["door"]), noted["from"])
		for land: Vector2i in noted["lands"] + SideRooms.lands(end, farm):
			ok = ok or at.distance_to(area.cell_to_world(land)) <= AREA_ENTRY_M
	if ok:
		_wipe_passes(player_id)
		_side_left.erase(player_id)
	return ok


## Host: a guest refused in a side room gives up and comes out at one of its farm doors
## (WalkAreaScene). Here they are still in the room before it, or nowhere, so that first pose on
## the farm puts them at the door. No other pose puts anyone out.
func _side_back_on_farm(player_id: String, pose: Array, now: int) -> bool:
	var refused: Array = _side_refused.get(player_id, [])
	if refused.is_empty() or now - int(refused[1]) > ARRIVAL_MS or not is_sane(pose) or not player_id in session.players \
			or farm.place_of(player_id) != ZonePresence.FARM or is_riding(player_id) or on_moon.has(player_id):
		return false
	for entry: Dictionary in SideRooms.doors_of(refused[0]):
		var there: Vector3 = SideRooms.farm_spot(entry["id"], farm)
		if there.is_finite() and Vector2(there.x, there.z).distance_to(Vector2(pose[0], pose[2])) <= AREA_ENTRY_M:
			leave_area(player_id, now)
			_wipe_passes(player_id)
			stand(player_id, there, now)
			return true
	return false


## Host: a guest walks on the farm or in a hub, so they are through with the room they left. A door
## they just opened on the farm still counts.
func _side_walks_outside(player_id: String) -> void:
	_side_left.erase(player_id)
	_side_refused.erase(player_id)
	var passes: Array = _side_passes.get(player_id, [])
	if not passes.is_empty() and passes[0]["from"] != "":
		_side_passes.erase(player_id)


## Guest: `pose` is where the host has this player. A room it goes on refusing is left
## (WalkAreaScene), or the friends would never see them.
func _side_told(pose: Array, now: int) -> void:
	var room: String = _area_of(farm.local_player_id)
	_side_told_room = str(pose[5]) if pose.size() == 6 and WalkArea.get_area(str(pose[5])) != null else ""
	if room == "" or SideRooms.doors_of(room).is_empty() or (pose.size() == 6 and pose[5] == room):
		_side_unseen_at = -1
		_side_shut_out = false
	elif _side_unseen_at < 0:
		_side_unseen_at = now
	elif now - _side_unseen_at > SILENT_MS:
		_side_shut_out = true


# --- On a moon, on the deck and below it (MoonWalkers) ----------------------------------
# Who walks in which room of a moon, so friends there see each other: a hub's open deck,
# the Phobos ledge, service tunnel and station decks, the Deimos stores, the outer moon's caves and
# the Belt's claims. A table of its own, never `out` or `in_zone`: is_out() is false for a
# moon walker, so the console, the finds, the hatches and the camp still answer them
# (FarmCommands holds a walker to ON_FOOT). The suit rail checks the deck pose directly.
#
# A room has an id: a deck's is its moon's ("phobos"), and a room below adds its name, or
# its depth where the place table has one ("phobos:tunnel", "asteroid_belt:3"). On the wire
# it is a zone walker's pose with the room in the tag: "zone:phobos:0", "zone:phobos:tunnel".
# No new message: a build from before this finds no such zone in WALK_ZONES and drops the
# pose (host: _zone_walked, guest: _on_told), so it only never sees who is in the room.

const MOON_DECKS: Array[String] = [Shuttle.PHOBOS, Shuttle.DEIMOS, Shuttle.BELT, Shuttle.OUTER_MOONS, Shuttle.OWN, Shuttle.HULLABALOO]
const MOON_TUNNEL: String = Shuttle.PHOBOS + ":tunnel"
const MOON_DECK_1: String = Shuttle.PHOBOS + ":deck_1"
const MOON_DECK_2: String = Shuttle.PHOBOS + ":deck_2"
const MOON_STORES: String = Shuttle.DEIMOS + ":stores"
## Said in a tag's place by a guest whose walker left its room. Silence would take them off
## too, only later. The host never sends it on.
const MOON_GONE: String = "gone"
## A moon walker is this fast at most, up and along together: above the walk with the best
## meal buff (4.6 m/s) in a jump (2.2 m/s) [PLACEHOLDER].
const MOON_MPS: float = 7.0
## Who floats in a claim is this fast at most: above the hardest push-off (5 m/s) [PLACEHOLDER].
const MOON_DRIFT_MPS: float = 6.0
## Both may be this much farther at once, for late messages [PLACEHOLDER].
const MOON_BURST_M: float = 3.0
## How far past a room's walls (a deck's edge) and its height a pose may be, and how far under
## the floor. There is no floor check, as walkers leave the ground [PLACEHOLDER].
const MOON_EDGE_SLACK_M: float = 0.5
const MOON_LOW_M: float = 0.5
## Over an open deck: a jump from the top of a crate or a wing [PLACEHOLDER].
const MOON_HIGH_M: float = 8.0
## In a cave: as high as its walls, as nobody jumps there [PLACEHOLDER].
const MOON_CAVE_HIGH_M: float = 2.0
## This near a room's start a pose is taken from anywhere in the room: at 06:00 the scenes
## redraw it and put the walker back there. A claim's first hold is up to 2 m off its middle
## [PLACEHOLDER].
const MOON_START_M: float = 2.5
## A guest silent this long is off the moon: a still one speaks every STILL_MS [PLACEHOLDER].
const MOON_SILENT_MS: int = 3500

## Player -> { "moon": String (the room's id), "pose": Array }, and on the host for a guest
## also "at" (ms, when the pose was taken), "heard" (ms) and "left" (m, of the burst). A
## guest's own screen is not in its own table. Session-only: never saved.
var on_moon: Dictionary = {}
## This screen's own walker in such a room: { "moon", "pose" }, or {}. Session-only: never saved.
var my_room: Dictionary = {}

static var _moon_rooms: Dictionary[String, Dictionary] = {}
## Tag -> room id, or MOON_GONE.
static var _moon_tags: Dictionary[String, String] = {}


## Room id -> { "moon", "depth" (as the place table has them), "half" (m along x and z, from
## the middle), "high" (m), "mps", "burst" (m), "start" (where a new day puts the walker, or not finite),
## "flag" (what the host sets while a player is in there, or "") }.
static func moon_rooms() -> Dictionary[String, Dictionary]:
	if _moon_rooms.is_empty():
		for moon: String in MOON_DECKS:
			_add_moon_room(moon, moon, 0, Vector2.ONE * PhobosWalker.EDGE_M, MOON_HIGH_M)
		_moon_rooms[Shuttle.HULLABALOO]["field"] = Footnotes.center_xz()
		# Clear of a jump from the top of the ledge's highest solid, the measuring staff (2.4 m).
		_add_moon_room(UmbraLedge.ROOM, Shuttle.PHOBOS, 0, UmbraLedge.LIMIT, 5.0, UmbraLedge.START)
		_add_moon_room(MOON_TUNNEL, Shuttle.PHOBOS, 0, Vector2(PhobosServiceTunnel.HALF_LENGTH_M, PhobosServiceTunnel.HALF_WIDTH_M), PhobosServiceTunnel.WALL_HEIGHT_M)
		_add_moon_room(MOON_DECK_1, Shuttle.PHOBOS, 0, Vector2(PhobosDepth.WIDTH, PhobosDepth.HEIGHT) * PhobosDepth.CELL_M * 0.5, PhobosDepth.WALL_HEIGHT_M, PhobosDepth.cell_to_world(PhobosDepth.START_CELL), &"_on_phobos_deck")
		# Both decks share the trip flag. Only the lift leads to deck 2.
		_add_moon_room(MOON_DECK_2, Shuttle.PHOBOS, 0, Vector2(PhobosDepth2.WIDTH, PhobosDepth2.HEIGHT) * PhobosDepth2.CELL_M * 0.5, PhobosDepth2.WALL_HEIGHT_M, PhobosDepth2.cell_to_world(PhobosDepth2.START_CELL), &"_on_phobos_deck")
		_add_moon_room(MOON_STORES, Shuttle.DEIMOS, 0, Vector2(DeimosDepth.WIDTH, DeimosDepth.HEIGHT) * DeimosDepth.CELL_M * 0.5, DeimosDepth.WALL_HEIGHT_M, DeimosDepth.cell_to_world(DeimosDepth.START_CELL), &"_on_deimos_deck")
		for depth: int in range(1, MoonDepth.MAX_DEPTH + 1):
			_add_moon_room(moon_room(MoonDepth.ZONE, depth), MoonDepth.ZONE, depth, Vector2(MoonCave.HALF_X, MoonCave.HALF_Z), MOON_CAVE_HIGH_M)
		for depth: int in range(1, BeltDepth.MAX_DEPTH + 1):
			# The first hold is the farthest one along z. Its row is the same on any day, and
			# the tether lets a walker this far off any hold.
			var far_m: float = (BeltDepth.layout(0, depth, 0)["holds"][0] as Vector3).z
			var room: String = moon_room(BeltDepth.ZONE, depth)
			_add_moon_room(room, BeltDepth.ZONE, depth, Vector2(MOON_START_M, far_m) + Vector2.ONE * DriftMotion.TETHER_LEN_M, MOON_LOW_M, Vector3(0.0, 0.0, far_m))
			_moon_rooms[room]["mps"] = MOON_DRIFT_MPS
			# A miss at the row's far end is pulled back to the tether's length at once.
			_moon_rooms[room]["burst"] += maxf(far_m * 2.0 - DriftMotion.TETHER_LEN_M, 0.0)
	return _moon_rooms


static func _add_moon_room(room: String, moon: String, depth: int, half: Vector2, high: float, start: Vector3 = Vector3.INF, flag: StringName = &"") -> void:
	_moon_rooms[room] = { "moon": moon, "depth": depth, "half": half, "high": high, "mps": MOON_MPS, "burst": MOON_BURST_M, "start": start, "flag": flag }


## The room of a moon at a depth the place table has: its deck, a cave or a claim.
static func moon_room(moon: String, depth: int) -> String:
	return moon if depth == 0 else "%s:%d" % [moon, depth]


static func moon_tag(room: String) -> String:
	return zone_tag(room, 0) if room in MOON_DECKS else "%s:%s" % [ZONE_TAG, room]


## The room of a moon walker's tag, MOON_GONE for one who left theirs, or "" for anything else.
func moon_of_tag(tag: Variant) -> String:
	if not tag is String:
		return ""
	if _moon_tags.is_empty():
		for room: String in moon_rooms():
			_moon_tags[moon_tag(room)] = room
		_moon_tags[moon_tag(MOON_GONE)] = MOON_GONE
	return _moon_tags.get(tag, "")


## Player -> pose of everyone in `room`, as far as this screen knows.
func moon_poses(room: String) -> Dictionary:
	var found: Dictionary = {}
	for player_id: String in on_moon:
		if on_moon[player_id].has("day") and on_moon[player_id].day != GameClock.get_day_index():
			continue
		if on_moon[player_id]["moon"] == room:
			found[player_id] = on_moon[player_id]["pose"]
	return found


## Where this screen's walker is in `room`. Each tick.
func moon_moved(room: String, at: Vector3, yaw: float, speed_mps: float, now: int = Time.get_ticks_msec()) -> void:
	step_off(farm.local_player_id)
	var pose: Array = [at.x, at.y, at.z, yaw, clampf(speed_mps, 0.0, moon_rooms()[room]["mps"])]
	my_room = { "moon": room, "pose": pose }
	if _is_guest():
		_send_room_pose(pose, moon_tag(room), now)
	elif _is_in_moon_room(farm.local_player_id, room):
		on_moon[farm.local_player_id] = { "moon": room, "pose": pose }


## This screen's walker left its room, for another or for home: the others hear it at once.
func moon_left() -> void:
	my_room = {}
	on_moon.erase(farm.local_player_id)
	if _is_guest():
		session.walk([0.0, 0.0, 0.0, 0.0, 0.0, moon_tag(MOON_GONE)])
		_sent_at = -STILL_MS


## Host: as far as it knows, they are in this room. The place table has the caves and the
## claims by depth; the rooms under Phobos and Deimos are all depth 0 there. Deck 1 and the
## stores have a flag. It can stay on after the climb back up, so it is asked only of who
## says they are down there: elsewhere the pose's own tag decides.
func _is_in_moon_room(player_id: String, room: String) -> bool:
	var facts: Dictionary = moon_rooms()[room]
	if farm.place_of(player_id) != facts["moon"] or farm.depth_of(player_id) != facts["depth"]:
		return false
	return facts["flag"] == &"" or (farm.get(facts["flag"]) as Dictionary).has(player_id)


## Keep one layout per deck, shared by all the poses checked there this day.
var _station_decks: Dictionary = {}
## Host: the hatch admission or last station step, even while silence or MOON_GONE hides the guest.
var _station_last: Dictionary[String, Dictionary] = {}


func station_entered(player_id: String, now: int = Time.get_ticks_msec()) -> void:
	on_moon.erase(player_id)
	_station_last[player_id] = { "moon": MOON_DECK_1, "at": now, "day": GameClock.get_day_index(), "left": MOON_BURST_M }


func _prune_station(player_id: String) -> void:
	if _station_last.has(player_id) and (player_id not in session.players or not _is_in_moon_room(player_id, _station_last[player_id].moon)):
		_station_last.erase(player_id)


func _station_deck(room: String, day: int) -> Dictionary:
	var deck: Dictionary = _station_decks.get(room, {})
	if deck.get("day") != day or deck.get("seed") != farm.world_seed:
		deck = PhobosDepth.layout(farm.world_seed, day) if room == MOON_DECK_1 else PhobosDepth2.layout(farm.world_seed, day)
		deck["seed"] = farm.world_seed
		_station_decks[room] = deck
	return deck


func _station_reach(room: String, entry: Dictionary, at: Vector3, day: int, now: int) -> float:
	if entry.is_empty() and room == MOON_DECK_2:
		return -1.0
	var facts: Dictionary = moon_rooms()[room]
	var deck := _station_deck(room, day)
	var changing_decks: bool = not entry.is_empty() and entry.moon != room
	var continuing: bool = not changing_decks and entry.has("pose") and entry.day == day
	var last: Vector3 = facts.start
	if continuing:
		last = spot(entry.pose)
	elif changing_decks and room == MOON_DECK_1:
		# A lift from deck 2 opens here, even if dawn broke during the ride.
		last = PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) + PhobosDeep.LIFT_ARRIVE_OFFSET
	var origin := PhobosDepth.cell_to_world(Vector2i.ZERO)
	var from := (last - origin) / PhobosDepth.CELL_M
	var to := (at - origin) / PhobosDepth.CELL_M
	var clear := HandMining.clear_segment(deck.grid, from, to)
	var distance := last.distance_to(at)
	if continuing:
		if not clear:
			distance = _station_path_m(deck, from, to)
	elif not clear or distance > MOON_START_M:
		return -1.0
	elif not changing_decks:
		return facts.burst
	else:
		# Missing poses can cover the walk to the lift. Allow three late updates,
		# since a full burst alone would cover the whole walk from the hatch.
		var walk := maxf(0.0, _walk_to_lift(entry) - 3 * MOVING_MS * MOON_MPS / 1000.0)
		if walk > (now - int(entry.at)) * MOON_MPS / 1000.0:
			return -1.0
		distance += walk
	return _room_reach(entry, distance, facts.mps, now)


func _walk_to_lift(entry: Dictionary) -> float:
	var down: bool = entry.moon == MOON_DECK_1
	var lift := PhobosDepth.cell_to_world(PhobosDepth.LIFT_DOWN_CELL) if down else PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL)
	var reach := PhobosDepth.REACH_M if down else PhobosDepth2.REACH_M
	var at: Vector3 = spot(entry.pose) if entry.has("pose") else moon_rooms()[MOON_DECK_1].start
	at.y = 0.0  # Both lift buttons check horizontal reach.
	var distance := at.distance_to(lift)
	if distance <= reach:
		return 0.0
	var deck := _station_deck(entry.moon, entry.day)
	var origin := PhobosDepth.cell_to_world(Vector2i.ZERO)
	var from := (at - origin) / PhobosDepth.CELL_M
	var to := (lift - origin) / PhobosDepth.CELL_M
	if not HandMining.clear_segment(deck.grid, from, to):
		distance = _station_path_m(deck, from, to)
	return distance - reach


## Poses can go missing around a corner. Charge the walk around the wall, including
## the actual ends of the walk and any change in height. Never cut a blocked corner.
static func _station_path_m(deck: Dictionary, from: Vector3, to: Vector3) -> float:
	if not HandMining.clear_segment(deck.grid, to, to):
		return INF
	if not deck.has("paths"):
		var paths := AStarGrid2D.new()
		paths.region = Rect2i(0, 0, deck.grid[0].length(), deck.grid.size())
		paths.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		paths.update()
		for y: int in deck.grid.size():
			for x: int in deck.grid[y].length():
				if deck.grid[y][x] != ".":
					paths.set_point_solid(Vector2i(x, y))
		deck["paths"] = paths
	var start := Vector2(from.x, from.z)
	var end := Vector2(to.x, to.z)
	var path: PackedVector2Array = deck.paths.get_point_path(Vector2i(start.round()), Vector2i(end.round()))
	if path.size() < 2:
		return INF
	path[0] = start
	path[-1] = end
	var length := 0.0
	for i: int in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return Vector2(length, to.y - from.y).length() * PhobosDepth.CELL_M


## Host: a guest says where it walks on a moon. The trip put it there; a pose never does.
func _moon_walked(player_id: String, pose: Array, now: int) -> void:
	var room: String = moon_of_tag(pose[5])
	var station := room in [MOON_DECK_1, MOON_DECK_2]
	if not station:
		_prune_station(player_id)
	if room == MOON_GONE:
		on_moon.erase(player_id)
		return
	var facts: Dictionary = moon_rooms()[room]
	var place: String = farm.place_of(player_id)
	if not place in MOON_DECKS or (place == facts["moon"] and not _is_in_moon_room(player_id, room)):
		return  # a late pose after the flight home or a hatch
	var entry: Dictionary = on_moon.get(player_id, {})
	if not entry.is_empty() and entry.moon not in [MOON_DECK_1, MOON_DECK_2]:
		entry["heard"] = now
	var said: Array = pose.slice(0, 5)
	var problem: String = ""
	var left: float = facts["burst"]
	var day := GameClock.get_day_index()
	if place != facts["moon"]:
		problem = "a walker on another moon"
	elif not is_sane(said) or absf(float(said[4])) > facts["mps"]:
		problem = "a moon walker at %s" % [said]
	elif not _in_moon_walls(spot(said), facts):
		problem = "a moon walker outside %s at %s" % [room, spot(said)]
	elif station:
		left = _station_reach(room, _station_last.get(player_id, {}), spot(said), day, now)
		if left < 0.0:
			problem = "a station walker outside the entry or beyond walking reach"
	elif entry.get("moon") == room and spot(said).distance_to(facts["start"]) > MOON_START_M:
		# Counted from the last pose taken, with no top: the host never moves a moon walker, so
		# one refused must be taken again once it had the time to walk there.
		left = _room_reach(entry, spot(entry.pose).distance_to(spot(said)), facts["mps"], now)
		if left < 0.0:
			problem = "a moon walker %.1f m too far" % -left
	if problem != "":
		session.note_refusal(player_id, "refused " + problem, now)
		return
	step_off(player_id)
	on_moon[player_id] = { "moon": room, "pose": said, "at": now, "heard": now, "left": minf(left, facts["burst"]) }
	if station:
		on_moon[player_id]["day"] = day
		_station_last[player_id] = on_moon[player_id]


## The field shares the deck's height limits.
static func _in_moon_walls(at: Vector3, facts: Dictionary) -> bool:
	var half: Vector2 = facts["half"] + Vector2.ONE * MOON_EDGE_SLACK_M
	var flat := Vector2(at.x, at.z)
	var deck := absf(at.x) <= half.x and absf(at.z) <= half.y and flat.length() <= PhobosWalker.EDGE_M + MOON_EDGE_SLACK_M
	var field := facts.has("field") and flat.distance_to(facts["field"]) <= Footnotes.RADIUS_M + MOON_EDGE_SLACK_M
	return (deck or field) and at.y >= -MOON_LOW_M and at.y <= facts["high"]


## Host: takes off the moon whoever flew home, changed rooms, dropped out or fell silent.
func _prune_moons(now: int) -> void:
	for player_id: String in _station_last.keys():
		_prune_station(player_id)
	for player_id: String in on_moon.keys():
		var entry: Dictionary = on_moon[player_id]
		var guest: bool = player_id != farm.local_player_id
		if not _is_in_moon_room(player_id, entry.moon) or (guest and player_id not in session.players):
			on_moon.erase(player_id)
		elif guest and now - int(entry.heard) > MOON_SILENT_MS:
			on_moon.erase(player_id)


# --- Inside the dome -------------------------------------------------------------------------

const DOME_TAG: String = ZONE_TAG + ":dome:0"
const HOUSE_TAG: String = ZONE_TAG + ":dome:house"
## As on a moon, only the host keeps the guest's distance budget.
var in_dome: Dictionary[String, Dictionary] = {}
## Host: the last entry of a guest looking at the house, so coming back is no free move.
var _dome_hidden: Dictionary[String, Dictionary] = {}


func _send_room_pose(pose: Array, tag: String, now: int) -> void:
	var wire_pose: Array = pose + [tag]
	if _is_due(wire_pose, now):
		session.walk(wire_pose)


func _room_reach(entry: Dictionary, distance: float, speed: float, now: int) -> float:
	var available: float = float(entry.left) + (now - int(entry.at)) * speed / 1000.0
	return available - distance


func _in_dome(who: String) -> bool:
	return farm.place_of(who) == ZonePresence.DOME and who in session.players \
		and who not in CoopBeds.in_bed and not farm._in_transit.has(who) \
		and not is_riding(who) and not driving.has(who) and not is_in_area(who)


func dome_moved(at: Vector3, yaw: float, speed_mps: float, now: int = Time.get_ticks_msec()) -> void:
	var own: String = farm.local_player_id
	if session.players.size() < 2 or not _in_dome(own):
		in_dome.erase(own)
		return
	var pose: Array = [at.x, at.y, at.z, yaw, clampf(speed_mps, 0.0, BURST_MPS)]
	if _is_guest():
		_send_room_pose(pose, DOME_TAG, now)
	else:
		in_dome[own] = {"pose": pose}


## The house camera takes over without a place change. Repeat like a still pose
## so losing the first message never leaves someone standing at the hatch.
func dome_left(now: int = Time.get_ticks_msec()) -> void:
	var own: String = farm.local_player_id
	in_dome.erase(own)
	if session.players.size() > 1 and _is_guest() and _in_dome(own):
		_send_room_pose([0.0, 0.0, 0.0, 0.0, 0.0], HOUSE_TAG, now)


func _dome_walked(who: String, pose: Array, now: int) -> void:
	if not _in_dome(who):
		return
	var said: Array = pose.slice(0, 5)
	if not is_sane(said) or said[4] < 0.0 or said[1] != 0.0:
		return
	if not DomeWalk.FLOOR.grow(0.1).has_point(Vector2(said[0], said[2])):
		return
	if pose[5] == HOUSE_TAG:
		if in_dome.has(who):
			_dome_hidden[who] = in_dome[who]
			in_dome.erase(who)
		return
	var left: float = MOON_BURST_M
	var last: Dictionary = in_dome.get(who, _dome_hidden.get(who, {}))
	if not last.is_empty():
		left = minf(left, _room_reach(last, spot(last.pose).distance_to(spot(said)), BURST_MPS, now))
		if left < 0.0:
			return
	_dome_hidden.erase(who)
	in_dome[who] = {"pose": said, "at": now, "heard": now, "left": left}
