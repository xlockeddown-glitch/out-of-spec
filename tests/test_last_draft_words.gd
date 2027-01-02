extends RefCounted
## Slice 682: the finished words of the last nine data files that had draft lines: the shuttle and its notice boards,
## the wax seal, the elevator's last rooms, Kestrel's Long List, two rats, a tortoise and a robot vacuum. The files are
## read raw, because DataManager takes the draft tag off as it loads them.

const FILES: Array[String] = ["economy", "orange_seal", "elevator", "showpieces", "zones", "show_tarantulas", "pets", "quest_places", "props"]
## Keys that are notes, which no script shows: every key that starts with "_", and these five about tuning the belt and the
## ice moons. A note may keep the tag for numbers that are still being tuned.
const NOTES: Array[String] = ["belt_depth_notes", "belt_hazard_notes", "moon_depth_notes", "moon_deep_notes", "long_haul_note"]
## Text that may keep the tag, by its path, and why. Nothing else may. ZoneData reads these to check the table, and no
## screen shows them.
const MAY_KEEP_TAG: Dictionary[String, String] = {
	"zones/zones/6/notes": "design note: wind and thin air are being tuned",
	"zones/zones/7/notes": "design note: heat and getting lost are being tuned",
	"zones/zones/8/notes": "design note: cold, white-out and ice cores are being tuned",
	"zones/zones/9/notes": "design note: the deep gate's lab level is being tuned",
	"zones/zones/10/tarantula_hook": "design note: an idea, not built",
	"zones/zones/10/notes": "design note: the deep gate's lab level and the quests are being tuned",
	"zones/zones/12/entrance": "design note: the opening hours are being tuned",
	"zones/zones/12/notes": "design note: what comes later",
}
## This one is put behind the end of another message, so it starts with its own space.
const JOINED: String = "orange_seal/keepsake"
## The {fields} and percent marks of each line, in order. The scripts fill them in. A line that isn't here has none. A
## new value in a script has to be added here too.
const MARKS: Dictionary[String, String] = {
	"economy/jobs/instruments/masa_catch_hygrometer/unit": "%",
	"economy/jobs/instruments/odalys_radio_hygrometer/unit": "%",
	"economy/jobs/instruments/tibby_chamber_hygrometer/unit": "%",
	"economy/jobs/instruments/tamsin_laundry_hygrometer/unit": "%",
	"economy/jobs/instruments/aurelia_book_hygrometer/unit": "%",
	"economy/jobs/instruments/zaza_rigging_wrench/why": "%",
	"economy/jobs/instruments/merritt_rail_wrench/why": "%",
	"economy/jobs/instruments/rick_river_gauge/why": "%",
	"economy/jobs/instruments/aggie_drill_wrench/why": "%",
	"economy/tunnel_recall/warn_text": "%s %s %s",
	"economy/tunnel_recall/rescue_text": "%s",
	"economy/tunnel_recall/cost_text": "%s %s %s",
	"economy/tunnel_recall/cost_none_text": "%s",
	"economy/tunnel_recall/rode_out_text": "%s",
	"economy/tunnel_recall/cost_waived_text": "%s",
	"economy/lab_sitter/offer_text": "%s %s %s",
	"economy/lab_sitter/days_one": "%s",
	"economy/lab_sitter/days_many": "%s %s",
	"economy/lab_sitter/total_text": "%s",
	"economy/lab_sitter/per_day_text": "%s",
	"economy/lab_sitter/cancel_text": "%s %s",
	"economy/lab_sitter/refund_text": "%s",
	"economy/lab_sitter/bad_days": "%s",
	"economy/lab_sitter/fee_text": "%s",
	"economy/lab_sitter/row_booked": "%s %s %s",
	"economy/lab_sitter/booked_text": "%s %s %s %s",
	"economy/lab_sitter/report_text": "%s %s %s %s",
	"economy/lab_sitter/fed_text": "%s %s",
	"economy/lab_sitter/unfed_text": "%s %s",
	"economy/lab_sitter/short": "%s %s",
	"economy/shuttle/not_yet_text": "%s %s",
	"economy/shuttle/late_short_text": "%s %s %s",
	"economy/shuttle/granted_text": "%s",
	"economy/shuttle/booked_text": "%s %s %s %s %s",
	"economy/shuttle/moon_down_text": "%s",
	"economy/shuttle/short_text": "%s %s %s %s %s",
	"economy/shuttle/recall_text": "%s %s %s",
	"economy/shuttle/no_hub_text": "%s",
	"economy/shuttle/bad_party_text": "%s",
	"economy/shuttle/home_text": "%s",
	"economy/shuttle/trip_over_text": "%s",
	"economy/shuttle/hub_console_back": "%s",
	"economy/shuttle/hub_board_today": "%s",
	"economy/shuttle/deimos_board_window": "%s",
	"economy/shuttle/belt_hint_console": "%s %s",
	"economy/shuttle/hub_low_gravity": "%s %s %s",
	"economy/shuttle/crowd_text": "%s",
	"economy/shuttle/terminal_fare": "%s",
	"economy/shuttle/terminal_party": "%s %s",
	"economy/shuttle/terminal_total": "%s",
	"economy/shuttle/terminal_book": "%s",
	"economy/shuttle/expedition_no_permit_text": "%s %s",
	"economy/shuttle/expedition_window_text": "%s %s %s %s %s",
	"economy/shuttle/expedition_short_text": "%s %s %s %s %s %s %s %s",
	"economy/shuttle/expedition_changed_text": "%s",
	"economy/shuttle/expedition_booked_text": "%s %s %s %s %s %s %s",
	"economy/shuttle/expedition_over_text": "%s",
	"economy/shuttle/home_named_text": "%s %s",
	"economy/shuttle/expedition_abandoned_text": "%s",
	"economy/shuttle/expedition_flown_text": "%s %s",
	"economy/shuttle/expedition_flown_named": "%s %s %s",
	"economy/shuttle/terminal_exp_plan": "%s %s %s",
	"economy/shuttle/terminal_exp_cost": "%s %s %s %s %s %s %s",
	"economy/shuttle/terminal_exp_book": "%s",
	"economy/shuttle/belt_claim_title": "%s %s",
	"economy/shuttle/belt_claim_reward": "%s",
	"economy/shuttle/belt_claim_hold": "%s",
	"economy/shuttle/belt_claim_controls": "%s %s",
	"economy/shuttle/belt_claim_controls_pad": "%s %s %s",
	"economy/shuttle/belt_deep_level": "%s",
	"economy/shuttle/belt_board_return": "%s %s",
	"economy/shuttle/belt_gear_hint": "%s %s %s",
	"economy/shuttle/belt_gear_bought": "%s %s",
	"economy/shuttle/belt_gear_named": "%s %s %s",
	"economy/shuttle/belt_weigh_ok": "%s",
	"economy/shuttle/belt_float_hint": "%s",
	"economy/shuttle/belt_debris_hit": "%s",
	"economy/shuttle/belt_air_out": "%s",
	"economy/shuttle/belt_station_hint": "%s %s",
	"economy/shuttle/belt_station_short": "%s %s",
	"economy/shuttle/moon_cold_out": "%s",
	"economy/shuttle/moon_shelter_reading": "%s %%",
	"economy/shuttle/moon_depth_title": "%s %s %s",
	"economy/shuttle/moon_find_reward": "%s",
	"economy/shuttle/moon_find_slid": "%s",
	"economy/shuttle/moon_heater_hint": "%s",
	"economy/shuttle/moon_heater_bought": "%s",
	"economy/shuttle/moon_heater_named": "%s %s",
	"economy/shuttle/moon_deep_level": "%s",
	"economy/shuttle/moon_lift_hint": "%s %s",
	"economy/shuttle/moon_lift_short": "%s %s",
	"economy/shuttle/moon_badge_ok": "%s %% %s %%",
	"economy/shuttle/terminal_haul_title": "%s",
	"economy/shuttle/terminal_haul_cost": "%s %s %s %s %s %s %s",
	"economy/shuttle/terminal_haul_book": "%s",
	"economy/shuttle/haul_sitter_text": "%s %s",
	"economy/shuttle/phobos_open_text": "%s %s",
	"economy/shuttle/phobos_next_text": "%s %s",
	"economy/shuttle/phobos_late_text": "%s %s",
	"economy/shuttle/hullabaloo_open_text": "%s %s",
	"economy/shuttle/hullabaloo_next_text": "%s %s",
	"economy/shuttle/hullabaloo_late_text": "%s %s",
	"economy/shuttle/deimos_late_text": "%s %s %s",
	"economy/shuttle/deimos_open_text": "%s",
	"economy/shuttle/deimos_next_text": "%s %s %s",
	"economy/shuttle/haul_open_text": "%s %s",
	"economy/shuttle/haul_next_text": "%s %s %s %s",
	"economy/shuttle/book_closed_text": "%s",
	"economy/shuttle/haul_no_permit_text": "%s %s %s",
	"economy/shuttle/haul_short_text": "%s %s %s %s %s %s %s %s",
	"economy/shuttle/haul_plan_text": "%s %s %s",
	"economy/shuttle/recovery_text": "%s %s %s %s",
	"economy/shuttle/recovery_waived_text": "%s %s",
	"economy/shuttle/haul_booked_text": "%s %s %s %s %s %s %s",
	"economy/shuttle/recovery_again_text": "%s %s",
	"economy/shuttle/recovery_booked_text": "%s %s %s %s",
	"economy/shuttle/recovery_named_text": "%s %s %s %s %s",
	"economy/shuttle/audit_held_text": "%s",
	"orange_seal/keepsake": "%s",
	"elevator/site/ride/enter": "%s",
	"elevator/site/ride/call": "%s",
	"elevator/site/ride/lever": "%s",
	"elevator/site/lasts/trunk": "{left}",
	"elevator/site/lasts/left": "{left}",
	"elevator/site/reading/second_held": "{who}",
	"elevator/site/reading/line_off": "{minutes}",
	"elevator/site/reading/first_held": "{who}",
	"elevator/site/reading/swap_held": "{who}",
	"elevator/site/prompts/port": "%s",
	"elevator/site/prompts/gauge": "%s",
	"elevator/site/prompts/card": "%s",
	"elevator/site/pages/day": "{day}",
	"elevator/site/pages/minute": "{n}",
	"elevator/site/pages/minutes": "{n}",
	"elevator/site/pages/held_by": "{who}",
	"elevator/site/pages/pair": "{floor} {lobby} {minutes}",
	"elevator/site/pages/desk_no_top": "{top}",
	"elevator/site/pages/desk_no_bottom": "{bottom}",
	"elevator/site/pages/desk_paid": "{height} {hint}",
	"elevator/site/pages/apart": "{floor} {minutes}",
	"elevator/site/pages/missing_top": "{floor}",
	"elevator/site/pages/missing_bottom": "{floor}",
	"elevator/site/pages/missing_both": "{floor}",
	"elevator/site/pages/share": "{share}",
	"elevator/site/pages/strip": "{height}",
	"elevator/site/pages/hung": "{floors}",
	"elevator/site/pages/misses": "{n}",
	"elevator/site/missing/cable": "{height}",
	"elevator/site/missing/found_left": "{height}",
	"elevator/site/missing/found_stop": "{height}",
	"elevator/site/missing/excuse_row": "{reason} {most}",
	"elevator/site/missing/tally": "{given} {missing}",
	"elevator/site/missing/why_gap": "{total}",
	"elevator/site/rack/total": "{kg}",
	"elevator/site/top/asleep": "%s",
	"elevator/site/top/written": "{height}",
	"elevator/hints/order/late": "{minutes}",
	"elevator/hints/order/missing": "{floor}",
	"elevator/hints/order/order": "{floor}",
	"elevator/hints/sheet/late": "{minutes}",
	"elevator/hints/sheet/missing": "{floor}",
	"elevator/hints/sheet/no_height": "{floor}",
	"elevator/hints/sheet/off": "{floor} {way}",
	"showpieces/seller/bought": "%s %s",
	"showpieces/seller/short": "%s %s",
	"showpieces/pieces/0/press": "%s",
	"showpieces/pieces/2/press": "%s %s",
	"showpieces/pieces/2/longer": "%s",
	"showpieces/pieces/2/shorter": "%s",
	"zones/warning/line": "%s %s %s",
	"zones/warning/hard": "%s",
	"show_tarantulas/lines/bought_companion": "%s %s",
	"show_tarantulas/lines/bought_tarantula": "%s %s",
	"show_tarantulas/lines/short": "%s %s",
}
## Words that places share on purpose, and the lines that say them. Nowhere else may.
const MAY_REPEAT: Dictionary[String, Array] = {
	"soil moisture": ["economy/jobs/templates/1/discipline", "economy/jobs/templates/8/discipline", "economy/jobs/templates/17/discipline", "economy/jobs/templates/25/discipline", "economy/jobs/recovery/1/discipline"],
	"Dr. Tibby Overton": ["economy/jobs/templates/6/customer", "economy/jobs/templates/18/customer"],
	"Rick Stewart": ["economy/jobs/templates/8/customer", "economy/jobs/templates/15/customer"],
	"Odalys Brandt": ["economy/jobs/templates/12/customer", "economy/jobs/templates/19/customer"],
	"Old Orin": ["economy/jobs/templates/13/customer", "economy/jobs/templates/14/customer"],
	"Dana Pike": ["economy/jobs/templates/17/customer", "economy/lab_sitter/name"],
	"capacitive relative humidity probe": ["economy/jobs/instruments/masa_catch_hygrometer/kind", "economy/jobs/instruments/odalys_radio_hygrometer/kind", "economy/jobs/instruments/tibby_chamber_hygrometer/kind", "economy/jobs/instruments/tamsin_laundry_hygrometer/kind", "economy/jobs/instruments/aurelia_book_hygrometer/kind"],
	"% relative humidity": ["economy/jobs/instruments/masa_catch_hygrometer/unit", "economy/jobs/instruments/odalys_radio_hygrometer/unit", "economy/jobs/instruments/tibby_chamber_hygrometer/unit", "economy/jobs/instruments/tamsin_laundry_hygrometer/unit", "economy/jobs/instruments/aurelia_book_hygrometer/unit"],
	"capacitance soil moisture probe": ["economy/jobs/instruments/rick_bank_probe/kind", "economy/jobs/instruments/dana_pocket_probe/kind", "economy/jobs/instruments/posy_pea_probe/kind"],
	"percentage points of volumetric water content": ["economy/jobs/instruments/rick_bank_probe/unit", "economy/jobs/instruments/dana_pocket_probe/unit", "economy/jobs/instruments/posy_pea_probe/unit"],
	"electronic inclinometer": ["economy/jobs/instruments/roz_mast_inclinometer/kind", "economy/jobs/instruments/hester_scope_inclinometer/kind"],
	"Pt100 thermometer with a 0 V to 10 V output for 0 °C to 50 °C": ["economy/jobs/instruments/bram_workshop_thermometer/kind", "economy/jobs/instruments/leopold_bell_thermometer/kind"],
	"digital voltmeter": ["economy/jobs/instruments/ferro_cell_voltmeter/kind", "economy/jobs/instruments/otto_bench_voltmeter/kind"],
	"parts per million": ["economy/jobs/instruments/winifred_beacon_oscillator/unit", "economy/jobs/instruments/ondine_ship_oscillator/unit"],
	"Outpost notice board": ["economy/shuttle/deimos_hint_board", "economy/shuttle/belt_hint_board"],
	"The fare is %s CR (%s CR a person, %s going). Supplies are %s CR (%s needed, you have %s to spare). You pay %s CR from the shared wallet.": ["economy/shuttle/terminal_exp_cost", "economy/shuttle/terminal_haul_cost"],
	"The repair costs %s CR and %s crystal ore. The farm doesn't have enough yet.": ["economy/shuttle/belt_station_short", "economy/shuttle/moon_lift_short"],
	"Floor 3, Mrs. Bell's case": ["elevator/site/meeting/f3/title", "elevator/site/meeting/bell/title"],
	"That's the air in the room, dear, the air we pay for. Use the tap by the door. It reads the air outside.": ["elevator/hints/order/room", "elevator/hints/sheet/room"],
	"Your bottom reading and your top one are {minutes} minutes apart. The air outside changed in between. Take them closer together.": ["elevator/hints/order/late", "elevator/hints/sheet/late"],
	"That costs %s CR. You have %s CR.": ["showpieces/seller/short", "show_tarantulas/lines/short"],
	"Lava Tubes": ["zones/zones/0/name", "quest_places/places/tunnel_pad/name"],
	"Flooded Aquifer": ["zones/zones/1/name", "quest_places/places/aquifer_pad/name"],
	"Polar Ice Caves": ["zones/zones/3/name", "quest_places/places/ice_pad/name"],
	"Shuttle from the pad; needs the shuttle license.": ["zones/zones/4/entrance", "zones/zones/5/entrance"],
	"Buried ore.": ["quest_places/finds/masa_below_the_shelf/mine", "quest_places/finds/daily_bram_ore/mine", "quest_places/finds/brams_ore_run/mine"],
}
## [line, the words with the number, the number, what it is called in _facts()].
const FACT_WORDS: Array[Array] = [
	["showpieces/pieces/2/blurb", "Seven steel gauge blocks", 7.0, "blocks"],
	["showpieces/pieces/2/blurb", "3 m", 3.0, "stack"],
	["showpieces/pieces/2/blurb", "20 °C", 20.0, "reference"],
	["showpieces/pieces/2/press", "3 m", 3.0, "stack"],
	["showpieces/pieces/2/press", "20 °C", 20.0, "reference"],
	["showpieces/pieces/4/blurb", "three leg spans", 3.0, "leg spans"],
	["elevator/site/lasts/tea/3", "sixth notch", 6.0, "notches"],
	["elevator/site/top/lever", "sixth notch", 6.0, "notches"],
	["elevator/site/top/said/4", "Floor 6", 6.0, "notches"],
	["elevator/site/lasts/stool", "Floor 4", 4.0, "music floor"],
	["economy/shuttle/hullabaloo_board_notice", "eleven people", 11.0, "townspeople"],
	["economy/shuttle/asteroid_belt/warn_extra", "three nights", 3.0, "belt nights"],
	["economy/shuttle/outer_moons/warn_extra", "four nights", 4.0, "moon nights"],
	["economy/shuttle/outer_moons/warn_extra", "every 15 days", 15.0, "moon window"],
	["economy/shuttle/belt_deep_station", "third claim", 3.0, "tether station"],
	["economy/shuttle/moon_deep_lift", "depth 3", 3.0, "moon lift"],
	["economy/shuttle/moon_lift_hint", "Depth 3", 3.0, "moon lift"],
	["economy/shuttle/moon_lift_done", "depth 3", 3.0, "moon lift"],
	["economy/shuttle/moon_lift_wrong", "depth 3", 3.0, "moon lift"],
	["economy/shuttle/recovery_text", "twice the fare", 2.0, "early flight"],
	["economy/shuttle/expedition_closed_text", "between 02:00 and 06:00", 2.0, "recall hour"],
	["economy/shuttle/expedition_closed_text", "between 02:00 and 06:00", 6.0, "first hour"],
	["economy/shuttle/expedition_warn_text", "before 02:00", 2.0, "recall hour"],
	["economy/shuttle/expedition_bedded_text", "02:00", 2.0, "recall hour"],
	["economy/shuttle/expedition_camped_text", "02:00", 2.0, "recall hour"],
	["economy/shuttle/expedition_flown_text", "02:00", 2.0, "recall hour"],
	["economy/shuttle/expedition_flown_named", "02:00", 2.0, "recall hour"],
	["economy/shuttle/belt_drop_hint", "06:00", 6.0, "first hour"],
	["economy/shuttle/belt_claim_stale", "06:00", 6.0, "first hour"],
	["economy/shuttle/moon_find_stale", "06:00", 6.0, "first hour"],
]
## The words for a number. A line with one of them has to be looked at.
const NUMBER_WORDS: String = ("zero|one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen"
		+ "|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety|hundred|thousand"
		+ "|million|billion|dozen|half|quarter|once|twice|both|first|second|third|fourth|fifth|sixth|seventh|eighth"
		+ "|ninth|tenth|eleventh|twelfth|thirteenth|\\w+teenth|twentieth|\\d+(?:st|nd|rd|th)|double|doubles|triple|couple|pair")
## Lin's three answers about the seal, word for word: a new wording has to be read for what it claims.
const SEAL_SAYS: Dictionary[String, String] = {
	"wrong": "LIN: Oh, nearly. A whole seal tells you nobody opened the crate. It cannot see inside. Which paper says whether the silk is in tolerance? Have another go.",
	"sealed_clear": "LIN: Pressed and set. If anyone checks later, a whole seal is evidence that nobody opened the crate. For the silk itself, there is the certificate.",
	"sealed_cloudy": "LIN: Pressed and set. It is a little cloudy, but the wax only has to show the crate stayed shut. The certificate is the proof about the silk.",
}
## Where the lines of this slice stand, by the start of their path: their numbers have to be listed.
const COUNTED: Array[String] = ["orange_seal/", "showpieces/", "elevator/site/things/", "elevator/site/says/", "elevator/site/lasts/", "elevator/site/top/", "show_tarantulas/lines/", "pets/species/", "economy/shuttle/", "quest_places/places/", "props/spinner_tank/"]
## Every number such a line names, in digits or words. A new or changed one has to be looked at here.
const NUMBERS: Dictionary[String, String] = {
	"economy/shuttle/asteroid_belt/warn_extra": "three",
	"economy/shuttle/outer_moons/warn_extra": "four 15",
	"economy/shuttle/bad_party_text": "1",
	"economy/shuttle/exam_first_text": "first",
	"economy/shuttle/phobos_board_news/0": "twice",
	"economy/shuttle/phobos_board_news/1": "one",
	"economy/shuttle/deimos_board_news/1": "one",
	"economy/shuttle/deimos_board_news/5": "one",
	"economy/shuttle/hullabaloo_board_notice": "eleven",
	"economy/shuttle/hullabaloo_board_news/3": "one 4",
	"economy/shuttle/hullabaloo_board_news/4": "four five",
	"economy/shuttle/terminal_party_alone": "1",
	"economy/shuttle/expedition_no_quest_text": "first",
	"economy/shuttle/expedition_window_text": "first",
	"economy/shuttle/expedition_closed_text": "02 00 06 00",
	"economy/shuttle/expedition_warn_text": "02 00",
	"economy/shuttle/expedition_bedded_text": "02 00",
	"economy/shuttle/expedition_camped_text": "02 00 one",
	"economy/shuttle/expedition_flown_text": "02 00",
	"economy/shuttle/expedition_flown_named": "02 00",
	"economy/shuttle/belt_claim_reach": "first",
	"economy/shuttle/belt_deep_station": "first third",
	"economy/shuttle/belt_claim_stale": "06 00",
	"economy/shuttle/belt_board_news/0": "one",
	"economy/shuttle/belt_board_news/3": "one pair",
	"economy/shuttle/belt_gear_anchor_line_text": "one",
	"economy/shuttle/belt_can_taken": "one",
	"economy/shuttle/belt_weigh_balance_off": "first",
	"economy/shuttle/belt_weigh_timebase_off": "first",
	"economy/shuttle/belt_float_exempt": "one",
	"economy/shuttle/belt_drop_hint": "06 00",
	"economy/shuttle/moon_board_news/4": "one",
	"economy/shuttle/moon_find_stale": "06 00",
	"economy/shuttle/prestige_cell_taken": "triple 0.01",
	"economy/shuttle/prestige_cell_plaque": "triple 0.01",
	"economy/shuttle/moon_deep_lift": "3 first",
	"economy/shuttle/moon_lift_hint": "3",
	"economy/shuttle/moon_lift_done": "3",
	"economy/shuttle/moon_lift_wrong": "3",
	"economy/shuttle/moon_badge_off": "first",
	"economy/shuttle/phobos_late_text": "one",
	"economy/shuttle/hullabaloo_late_text": "one",
	"economy/shuttle/recovery_text": "twice",
	"economy/shuttle/audit_held_text": "first",
	"orange_seal/told": "twice",
	"orange_seal/ui_title": "first",
	"orange_seal/need_silk": "first",
	"orange_seal/need_wax": "first",
	"elevator/site/says/card": "one one one",
	"elevator/site/says/keys": "two",
	"elevator/site/lasts/stool": "4",
	"elevator/site/lasts/tea/1": "first",
	"elevator/site/lasts/tea/3": "sixth",
	"elevator/site/lasts/tea/4": "two one one",
	"elevator/site/lasts/tea/9": "one",
	"elevator/site/top/lever": "sixth",
	"elevator/site/top/said/1": "one thirty nine",
	"elevator/site/top/said/2": "eight hundred",
	"elevator/site/top/said/3": "second two thousand six hundred third",
	"elevator/site/top/said/4": "6",
	"elevator/site/top/read_first": "first",
	"elevator/site/top/write_first": "first",
	"elevator/site/top/tea": "one",
	"showpieces/seller/owned": "one",
	"showpieces/seller/not_owned": "one",
	"showpieces/pieces/2/blurb": "seven 3 20",
	"showpieces/pieces/2/press": "3 20",
	"showpieces/pieces/4/blurb": "three",
	"show_tarantulas/lines/intro": "one",
	"show_tarantulas/lines/owned_companion": "one",
	"show_tarantulas/lines/not_tamed": "one",
	"pets/species/3/speech/0": "eight one",
	"pets/species/6/name": "two",
	"pets/species/6/blurb": "pair",
	"pets/species/6/speech/2": "one",
	"pets/species/7/speech/3": "once",
}


func _raw(file: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	return raw if raw is Dictionary else {}


## Every text under `value`, as "path" -> text, without the notes.
func _walk(value: Variant, path: String, out: Dictionary[String, String]) -> void:
	if value is String:
		out[path] = value
	elif value is Array:
		for i: int in (value as Array).size():
			_walk(value[i], "%s/%d" % [path, i], out)
	elif value is Dictionary:
		for key: String in value:
			if not key.begins_with("_") and not key in NOTES:
				_walk(value[key], "%s/%s" % [path, key], out)


## Every text in the files; ids and single words too.
func _texts() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for file: String in FILES:
		_walk(_raw(file), file, out)
	for path: String in out.keys():
		if path.begins_with("quest_places/waits/"):  # rules for the code, not words for the player
			out.erase(path)
	return out


## The texts of more than one word.
func _lines() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = _texts()
	for path: String in out.keys():
		if not " " in out[path]:
			out.erase(path)
	return out


## The numbers in the lines, as the scripts and the tables have them.
func _facts() -> Dictionary[String, float]:
	var stack: Dictionary = {}
	for piece: Dictionary in _raw("showpieces")["pieces"]:
		if piece["id"] == Showpieces.STACK:
			stack = piece
	var shuttle: Dictionary = _raw("economy")["shuttle"]
	return {
		"blocks": float(ShowpieceModel.BLOCKS_MM.size()),
		"stack": float(stack["length_m"]),
		"reference": float(stack["reference_c"]),
		"leg spans": float(TankRoom.SPANS),
		"notches": float(ElevatorCase.FLOORS.size() + 1),
		"music floor": float(ElevatorCase.FLOORS.find("f4") + 1),
		"townspeople": 11.0 if _whole("Eleven people live here").search(FileAccess.get_file_as_string("res://data/hullabaloo.json")) != null else 0.0,
		"belt nights": float(shuttle["asteroid_belt"]["stay_nights"]),
		"moon nights": float(shuttle["outer_moons"]["stay_nights"]),
		"moon window": float(shuttle["outer_moons"]["period_days"]),
		"tether station": float(BeltHazards.STATION_DEPTH),
		"moon lift": float(MoonDepth.LIFT_DEPTH),
		"early flight": float(shuttle["recovery_times"]),
		"recall hour": TunnelRecall.number("rescue_hour", -1.0),
		"first hour": fposmod(24.0 - TunnelRecall.at_hour(1, 0.0) * 24.0, 24.0),  # a day starts at this hour
	}


## `words` as a whole number: "five" isn't found in "twenty-five", "fifteen" or "five hundred", nor "5" in "15" or "5.2".
func _whole(words: String) -> RegEx:
	var before: String = "(?<![\\w-])(?<!\\d[.,\u202f ])(?<!(?i:hundred|thousand|hundred and|thousand and) )"
	var after: String = "(?![\\w-])(?![.,\u202f]\\d)(?!(?i:([^\\w\\n]+and([^\\w\\n]+an?)?)?[^\\w\\n.!?…·]+(\\d|(%s)\\b)))" % NUMBER_WORDS
	return RegEx.create_from_string(before + words.replace(".", "\\.") + after)


func test_no_line_still_has_the_draft_tag() -> String:
	var texts: Dictionary[String, String] = _texts()
	if _lines().size() < 1064:
		return "Only %d lines were read." % _lines().size()
	for path: String in MAY_KEEP_TAG:
		if not PlayerText.TAG in texts.get(path, ""):
			return "%s has no tag any more: take it off the list." % path
	for path: String in texts:
		if PlayerText.TAG in texts[path] and not path in MAY_KEEP_TAG:
			return "%s is still a draft: %s" % [path, texts[path]]
		if texts[path] != texts[path].strip_edges() and path != JOINED:
			return "%s has a space at an end: '%s'" % [path, texts[path]]
	return ""


func test_every_line_has_the_fields_and_marks_the_code_fills_in() -> String:
	var lines: Dictionary[String, String] = _texts()
	var marks: RegEx = RegEx.create_from_string("\\{\\w*\\}|%[sd%]|[%{}]")
	for path: String in MARKS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		var found: PackedStringArray = []
		for hit: RegExMatch in marks.search_all(lines[path]):
			found.append(hit.get_string())
		if " ".join(found) != MARKS.get(path, ""):
			return "%s has the marks '%s', not '%s': %s" % [path, " ".join(found), MARKS.get(path, ""), lines[path]]
	return ""


func test_no_two_lines_are_the_same() -> String:
	var said: Dictionary[String, String] = {}
	var lines: Dictionary[String, String] = _lines()
	for path: String in lines:
		var text: String = lines[path]
		if text in said and not (path in MAY_REPEAT.get(text, []) and said[text] in MAY_REPEAT[text]):
			return "%s and %s are the same line: %s" % [said[text], path, text]
		said[text] = path
	return ""


func test_every_number_in_a_line_is_the_games_number() -> String:
	var lines: Dictionary[String, String] = _lines()
	var facts: Dictionary[String, float] = _facts()
	for row: Array in FACT_WORDS:
		if _whole(row[1]).search(lines.get(row[0], "")) == null:
			return "%s no longer says '%s': %s" % [row[0], row[1], lines.get(row[0], "")]
		if not is_equal_approx(facts[row[3]], row[2]):
			return "%s says '%s', but %s is %s." % [row[0], row[1], row[3], facts[row[3]]]
	return ""


## A line of this slice can't name a number that this test doesn't know, in digits or in words.
func test_every_number_is_listed() -> String:
	var numbers: RegEx = RegEx.create_from_string("(?i)(?<![{\\w])(\\d+(\\.\\d+)?|%s)(?!\\w)" % NUMBER_WORDS)
	var lines: Dictionary[String, String] = _lines()
	for path: String in NUMBERS:
		if not path in lines:
			return "%s is gone." % path
	for path: String in lines:
		if not COUNTED.any(func(start: String) -> bool: return path.begins_with(start)):
			continue
		var found: PackedStringArray = []
		for hit: RegExMatch in numbers.search_all(lines[path]):
			found.append(hit.get_string().to_lower())
		if " ".join(found) != NUMBERS.get(path, ""):
			return "%s has the numbers '%s', not '%s': %s" % [path, " ".join(found), NUMBERS.get(path, ""), lines[path]]
	return ""


## The seal shows that nobody opened the crate. No line may say it shows that the silk is good.
func test_the_seal_never_vouches_for_the_silk() -> String:
	var lines: Dictionary[String, String] = _lines()
	for key: String in SEAL_SAYS:
		if lines["orange_seal/" + key] != SEAL_SAYS[key]:
			return "%s changed. Check that it doesn't say the seal proves the silk: %s" % [key, lines["orange_seal/" + key]]
	return ""
