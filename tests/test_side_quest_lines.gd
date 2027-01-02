extends RefCounted
## Each quest gets its own rule script and just the places that use its words.
const ALSO: Dictionary[String, String] = {
	"soup_for_two": "white_air white_walk walk_area_scene",
	"nine_out_of_ten": "fizz_stand hullabaloo_hub",
	"weighing_asterisk": "weigh_plank hullabaloo_hub",
	"the_goat_ate_the_small_print": "goat_boards",
	"eight_months_late": "deep_lockers deep_lockers_room b_shift_room walk_area_scene quest/bridge_case",
	"twelve_hundred_tall": "hullabaloo_hub zip_line",
	"colder_said_the_robot": "lower_gallery lower_gallery_room singing_cave_room quill_ship",
	"nana_says_its_in_tune": "tuning_tubes main_farm",
	"seven_watches": "winter_garden winter_garden_room quiet_house_room walk_area_scene",
	"the_tray_that_stood_still": "ui/maybe_ui",
	"soup_for_a_spider": "ui/maybe_ui",
	"a_small_cloud": "ui/maybe_ui dip_test",
	"the_hill_breathes": "airing_cupboard_props",
	"the_honest_dipstick": "main_farm",
	"geralds_thirty": "main_farm",
	"the_well_that_wandered": "number_nought number_nought_room",
	"penhallow_double_nine": "quest/upshaw_job ui/conversation_ui ui/penhallow_double_nine_section",
	"penhallow_window_jam": "quest/upshaw_job ui/conversation_ui ui/penhallow_window_jam_section",
	"upshaw_stool_mark": "quest/upshaw_job ui/conversation_ui ui/upshaw_stool_mark_section",
	"pims_big_tunnel": "main_farm olympus_hub ui/pim_map_ui",
	"a_hands_width": "polar_hub",
	"thousand_year_glow": "moon_hub frostline_lamps",
	"gerald_underground": "main_farm ui/groundfall_ui olympus_hub",
	"sorry_bolt": "olympus_hub ui/groundfall_ui",
	"which_winter": "polar_hub",
	"warm_for_six_hours": "polar_hub glove_rail",
	"how_thick_is_the_ice": "main_farm ui/breakfast_ui moon_hub ice_map",
	"a_lamp_for_one_pea": "main_farm ui/groundfall_ui moon_hub pea_lamp",
	"nana_was_not_speeding": "main_farm ui/rover_dial",
	"thank_you_bed_114": "ui/groundfall_ui drop_pole",
	"nearest_the_peg": "ui/groundfall_ui beanbag_court",
	"posy_waved_at_a_cloud": "ui/groundfall_ui distance_stick",
	"room_for_everyone": "ui/groundfall_ui supper_blanket",
	"who_pulls_harder": "ui/groundfall_ui field_day_lawn quest/field_day ui/rope_section",
	"nobody_slides": "ui/groundfall_ui field_day_lawn quest/field_day ui/slide_section",
	"how_far_the_snail_went": "ui/groundfall_ui field_day_lawn quest/field_day ui/trail_section",
	"catch_the_stick": "ui/groundfall_ui field_day_lawn quest/field_day ui/stick_section",
	"green_hats": "ui/hat_ui ui/hat_view green_hats fizz_stand",
	"eleven_hooks": "ui/hose_ui ui/hose_view coat_hooks basalt_tunnels",
	"the_tank_that_wasnt_leaking": "ui/groundfall_ui camp_tank",
	"the_soup_is_never_hot": "quiet_house_room ui/hand_pictures",
	"six_minutes_for_the_mail": "mail_ring quiet_house_room main_farm",
	"wendells_ruler": "b_shift_room quest/frostline_clock_quest quest/bridge_case",
	"bird_in_the_wall": "bird_pipe b_shift_room quest/bridge_case",
	"twenty_bricks": "hairbreadth_room",
	"dados_picture_wall": "hairbreadth_room picture_wall",
	"mind_the_net": "circus_tank circus_tank_room main_farm",
	"ten_swings": "circus_tank_room swing_watch",
	"stand_up": "circus_tank_room rope_watch",
	"gus_learns_to_wait": "circus_tank_room gus_watch cut_watch",
	"fifteen_swings": "circus_tank_room lantern_watch rope_cut_watch",
	"opening_night": "circus_opening plank_watch catch_watch",
	"how_many_beetles": "tryout_corner_props brush_beetles quest/tryout_corner",
	"the_flapping_umbrellas": "square_umbrellas ui/umbrella_section",
	"four_times_the_boot_washer": "boot_washer ui/washer_section quest/tryout_corner",
	"how_fast_is_the_river": "river_boat ui/river_hud ui/river_page ui/river_section",
	"one_button_for_everything": "helper_line ui/button_section",
	"sunshine_for_lunch": "nearly_room ui/mirror_section",
	"tea_trolley_falls_over": "nearly_room ui/balance_section",
	"dancing_teacups": "nearly_room ui/teacups_section",
	"who_was_here_last_night": "nearly_room ui/flour_trail_section",
	"the_shelf_that_wont_stay_level": "river_pump_site ui/rick_level_section",
	"how_many_beans": "quiet_house_room ui/bertram_beans_section",
	"one_of_the_nine_is_light": "umbra_camp ui/desmond_tokens_section",
}

## Pattern, function that builds it, and only the values it can take.
const BUILT: Dictionary[String, Array] = {
	"the_shelf_that_wont_stay_level": [
		["tape_%s", "tape_text", ["turn", "marks", "check"]],
		["%s", "card", ["shelf_only", "tool_only", "both"]]],
	"how_many_beans": [["%s", "card", ["small", "large", "full", "empty"]]],
	"soup_for_two": [["ate_%s", "card", ["bread", "lemon", "spoons"]]],
	"the_goat_ate_the_small_print": [
		["claim%d", "card", [0, 1, 2]], ["note%d", "card", [0, 1, 2]], ["scrap%d", "card", [0, 1, 2]]],
	"eight_months_late": [
		["%d", "read", [0, 1, 2]], ["read%d", "card", [0, 1, 2]], ["left/%d", "read", [0, 1, 2, 3, 4, 5]],
		["%s_note", "_use", ["rows", "boiler", "chart"]]],
	"twelve_hundred_tall": [
		["festival/%s", "said", ["bunting", "otto", "right"]], ["plain/%s", "said", ["bunting", "otto", "right"]]],
	"colder_said_the_robot": [["%s_hint", "use", ["snacks", "tubes"]], ["%s", "use", ["go", "stay"]]],
	"seven_watches": [
		["owners/%d", "reading", [0, 1, 2, 3, 4, 5, 6]], ["sources/%d", "reading", [0, 1, 2]],
		["spots/%s", "build", ["crank", "noon", "beds", "radio", "photo"]]],
	"the_tray_that_stood_still": [["spots/%s", "freshen", ["asked", "thrown", "still", "doubled", "named"]]],
	"soup_for_a_spider": [["spots/%s", "freshen", ["asked", "refused", "read", "known", "set", "served"]]],
	"a_small_cloud": [
		["ask/%s", "card", ["timed", "lagged", "baked"]], ["said/%s", "choose", ["yard", "dome"]],
		["spots/%s", "freshen", ["open", "plate", "card", "dip", "stop", "counted"]]],
	"the_hill_breathes": [
		["quade_%s", "step", ["stay", "down"]], ["missing_%d", "missing", [5, 6, 7]], ["take_%d", "barometer_card", [6, 7]]],
	"geralds_thirty": [
		["sown_%s", "choose", ["all", "some"]], ["grown_%s", "card", ["all", "some"]], ["posy_%s", "_peas_target", ["all", "some"]]],
	"the_well_that_wandered": [["see_%s", "build", ["mark", "tip", "shelf", "label", "chalk", "drum", "tank"]]],
	"the_wrong_green_stone": [["buyer_%s", "done_line", ["lin", "bram", "rick", "roz"]]],
	"a_hands_width": [["tied_%s", "card", ["knot", "pompom", "pocket"]],
		["%s", "card", ["knot", "pompom", "pocket"]]],
	"weighing_asterisk": [["mungo_%s", "mungo_card", ["asked", "checked", "laid", "noted"]], ["chosen_%s", "choose", ["front", "middle"]]],
	"thousand_year_glow": [["end_%s", "ending", ["years", "half", "boots"]]],
	"gerald_underground": [["end_%s", "ending", ["geraldine", "second", "other"]]],
	"sorry_bolt": [["end_%s", "card", ["plank", "tractor", "bucket"]],
		["%s", "card", ["plank", "tractor", "bucket"]]],
	"which_winter": [["end_%s", "card", ["read", "sealed", "weekly"]], ["%s", "card", ["read", "sealed", "weekly"]]],
	"warm_for_six_hours": [["end_%s", "choose", ["pocket", "ice", "both"]]],
	"how_thick_is_the_ice": [["end_%s", "ending", ["ice", "fish", "robot"]]],
	"a_lamp_for_one_pea": [["end_%s", "choose", ["dot", "clover", "sunday"]], ["%s", "card", ["dot", "clover", "sunday"]]],
	"nana_was_not_speeding": [["end_%s", "card", ["dial", "card", "frame"]], ["%s", "card", ["dial", "card", "frame"]]],
	"thank_you_bed_114": [["end_%s", "card", ["sheets", "all", "whose"]], ["%s", "card", ["sheets", "all", "whose"]]],
	"room_for_everyone": [["end_%s", "_end", ["names", "thanks"]], ["tag_%s", "_refresh", ["names", "thanks", "seat"]], ["%s", "card", ["names", "thanks", "seat"]],
		["%s_stay", "by_quade", ["sewed", "took", "end_seat", "socks"]], ["%s_down", "by_quade", ["sewed", "took", "end_seat", "socks"]]],
	"posy_waved_at_a_cloud": [["end_%s", "card", ["keep", "trade", "invite"]], ["%s", "card", ["keep", "trade", "invite"]]],
	"nearest_the_peg": [["end_%s", "card_of", ["edge", "middle"]], ["%s", "card_of", ["edge", "middle"]], ["sign_%s", "card_of", ["edge", "middle"]],
		["lay_%s", "card_of", ["ferro_edge", "ferro_middle", "dov_edge", "dov_middle"]], ["read_%s", "judge", ["ferro_edge", "ferro_middle", "dov_edge", "dov_middle"]]],
	"who_pulls_harder": [["end_%s", "card_of", ["bell", "mitten", "pompom"]], ["%s", "card_of", ["bell", "mitten", "pompom"]]],
	"nobody_slides": [["end_%s", "card_of", ["cushions", "sheets", "straw"]], ["%s", "card_of", ["cushions", "sheets", "straw"]],
		["sit_%s", "card_of", ["tray", "blanket", "mat"]]],
	"how_far_the_snail_went": [["end_%s", "card_of", ["comet", "mabel", "express"]], ["%s", "card_of", ["comet", "mabel", "express"]]],
	"catch_the_stick": [["end_%s", "card_of", ["snail_stay", "steward_stay", "hands_stay", "snail_down", "steward_down", "hands_down"]],
		["%s", "card_of", ["snail", "steward", "hands"]], ["%s_stay", "by_quade", ["mine", "won_once"]], ["%s_down", "by_quade", ["mine", "won_once"]]],
	"green_hats": [["end_%s", "card", ["day", "lamp", "both"]], ["pick_%s", "card", ["day", "lamp", "both"]], ["right_%s", "judge", ["lamp", "day", "both"]],
		["mixed_%s", "hint", ["lamp", "day"]], ["walk_%s", "card", ["lamp", "day"]], ["again_%s", "card", ["lamp", "day"]],
		["sign_%s", "_build_shelf", ["lamp", "day"]], ["hats_%s", "show_green_hats", ["day", "lamp", "both"]]],
	"eleven_hooks": [["end_%s", "card", ["names", "rocks", "animals"]], ["%s", "card", ["names", "rocks", "animals"]],
		["grip_%s", "_build", ["near", "hook"]]],
	"the_tank_that_wasnt_leaking": [["end_%s", "card", ["leave", "paint", "badge"]], ["%s", "card", ["leave", "paint", "badge"]]],
	"six_minutes_for_the_mail": [["end_%s", "card", ["ring", "daisy"]], ["mail_%d", "mail_line", [0, 1, 2]]],
	"the_soup_is_never_hot": [["end_%s", "card", ["sorry", "more", "note"]],
		["reply_%s", "card", ["sorry", "more", "note"]], ["%s", "card", ["sorry", "more", "note"]],
		["read_%s", "read", ["bowl", "spoon", "teapot", "crock", "cup"]]],
	"bird_in_the_wall": [["end_%s", "choose", ["pip", "peaches"]], ["%s", "juniper_card", ["pip", "peaches"]], ["name_%s", "pipe_card", ["pip", "peaches"]]],
	"wendells_ruler": [["end_%s", "choose", ["ten", "hang", "give"]], ["%s", "card", ["ten", "hang", "give"]],
		["question_%s", "card", ["looked", "counted", "sum"]]],
	"dados_picture_wall": [["end_%s", "choose", ["sort", "old", "fix"]], ["%s", "card", ["sort", "old", "fix"]],
		["after_%s", "says", ["sort", "old", "fix"]], ["not_%s", "hint", ["closer", "shorter"]],
		["sign_%s", "_dress", ["sort", "old", "fix"]], ["crate_%s", "labels", ["short", "long"]]],
	"twenty_bricks": [["end_%s", "choose", ["mixed", "longest", "trim"]], ["%s", "card", ["mixed", "longest", "trim"]],
		["after_%s", "says", ["mixed", "longest", "trim"]], ["row_%s", "row_line", ["longest", "shortest", "mixed"]],
		["lay_%s", "_worst", ["longest", "shortest"]]],
	"ten_swings": [["so_far_%d", "card", [1, 2]], ["read_%d", "_reading", [1, 2, 3]], ["warm_%s", "card", ["flip", "dell", "bruno"]],
		["job_%s", "job", ["asked", "ten", "heavy", "flip", "dell", "bruno"]], ["chat_%s", "chat", ["ten_0", "ten_1", "ten_2", "heavy_0", "heavy_1", "heavy_2"]],
		["%s", "_hint", ["ones_wrong_1", "ones_wrong_2", "divide_wrong_1", "divide_wrong_2", "why_wrong_1", "why_wrong_2", "both_wrong_1", "both_wrong_2"]],
		["%s", "card", ["ones_pick_0", "ones_pick_1", "ones_pick_2", "why_pick_0", "why_pick_1", "why_pick_2", "both_pick_0", "both_pick_1", "both_pick_2"]]],
	"stand_up": [["job_%s", "job", ["asked", "rope", "done"]], ["chat_%d", "chat", [0, 1, 2]],
		["%s", "_hint", ["why_wrong_1", "why_wrong_2", "rule_wrong_1", "rule_wrong_2", "dream_wrong_1", "dream_wrong_2"]],
		["%s", "card", ["why_pick_0", "why_pick_1", "why_pick_2", "rule_pick_0", "rule_pick_1", "rule_pick_2"]]],
	"gus_learns_to_wait": [["job_%s", "job", ["asked", "cut", "beat", "done"]], ["why_wrong_%d", "_hint", [1, 2]],
		["why_pick_%d", "card", [0, 1, 2]], ["catch_%s", "show_name", ["flip", "dell", "zaza"]]],
	"fifteen_swings": [["asked_wrong_%d", "_hint", [1, 2, 3]], ["why_wrong_%d", "_hint", [1, 2]], ["right_%s", "judge", ["asked", "why"]],
		["last_%s", "_made_text", ["fits", "long", "short"]], ["middle_%s", "_made_text", ["fits", "long", "short", "halfway"]],
		["sign_%s", "_sign", ["three", "two", "line"]], ["job_%s", "job", ["three", "two", "line"]],
		["why_pick_%d", "card", [0, 1, 2]], ["wave_%d", "_comment", [1, 2, 3, 4]]],
	"opening_night": [["asked_wrong_%d", "_hint", [1, 2, 3]], ["bar_wrong_%d", "_hint", [1, 2, 3]], ["right_%s", "judge", ["asked", "bar"]]],
	"how_many_beetles": [["mark_wrong_%d", "judge", [1, 2]], ["mark_pick_%d", "card", [0, 1, 2]], ["%s", "card", ["sweep", "plazas", "rest"]],
		["end_%s", "choose", ["sweep", "plazas", "rest"]], ["full_%s", "_catch", ["first", "second"]],
		["%s", "hint", ["wrong_met", "wrong_sum", "wrong_one_dot", "wrong_three_dots", "wrong_twice", "wrong_part"]]],
	"the_flapping_umbrellas": [["verb_%s", "target", ["strip", "fit"]], ["marks_%s", "said_of", ["right", "never", "early", "flaps", "stuck", "late"]], ["%s", "card", ["square", "market", "lamps"]],
		["end_%s", "choose", ["square", "market", "lamps"]], ["%s", "hint", ["wrong_high", "wrong_low", "wrong_half", "wrong_middle", "wrong_sum"]]],
	"four_times_the_boot_washer": [["verb_%s", "target", ["plug", "fill"]], ["question_%s", "card", ["soap", "water"]], ["unit_%s", "card", ["soap", "water"]], ["%s_right", "judge", ["tiles", "soap", "water"]],
		["%s_other", "hint", ["soap", "water"]], ["%s", "card", ["boots", "wheels", "foam"]], ["end_%s", "choose", ["boots", "wheels", "foam"]],
		["%s", "hint", ["soap_four", "soap_tiles", "soap_roz", "soap_boxes", "soap_six", "water_four", "water_roz", "water_boxes", "water_tiles"]]],
	"how_fast_is_the_river": [["sums_way_%s", "_way", ["down", "up"]], ["right_%s", "judge", ["sums", "why"]], ["why_pick_%d", "card", [0, 1, 2]],
		["%s", "_hint", ["sums_wrong_1", "sums_wrong_2", "why_wrong_1", "why_wrong_2"]], ["take_%s", "wanted", ["boat", "watch"]], ["ready_%s", "_job", ["down", "up"]]],
	"one_button_for_everything": [["%s", "card", ["bell", "lights", "stop"]], ["end_%s", "choose", ["bell", "lights", "stop"]],
		["%s", "hint", ["wrong_double", "wrong_same", "wrong_half", "wrong_all", "wrong_each"]]],
	"sunshine_for_lunch": [["%s", "card", ["bench", "garden", "window"]], ["end_%s", "choose", ["bench", "garden", "window"]], ["why_%s", "card", ["round", "both", "sun"]]],
	"tea_trolley_falls_over": [["%s", "card", ["bell", "flag", "tin"]], ["end_%s", "choose", ["bell", "flag", "tin"]], ["hang_%d", "card", [0, 1]]],
	"dancing_teacups": [["%s", "card", ["chimes", "ribbons", "fish"]], ["end_%s", "choose", ["chimes", "ribbons", "fish"]], ["why_%s", "card", ["wind", "napkin", "rhythm"]]],
	"who_was_here_last_night": [["%s", "card", ["lamp", "duster", "napkins"]], ["end_%s", "choose", ["lamp", "duster", "napkins"]], ["wheel_%d", "read", [0, 1, 2]]],
	"mind_the_net": [["see_%d", "card", [0, 1, 2, 3]], ["try_%d", "read", [0, 1, 2, 3]], ["try_name_%d", "show_name", [0, 1, 2, 3]]],
}


func _keys(value: Variant, prefix: String = "") -> Array[String]:
	var keys: Array[String] = []
	if value is String:
		keys.append(prefix.trim_suffix("/"))
	elif value is Array:
		for i: int in value.size():
			keys.append_array(_keys(value[i], prefix + str(i) + "/"))
	else:
		for part: String in value:
			if part != "_note":
				keys.append_array(_keys(value[part], prefix + part + "/"))
	return keys


func _source(quest: String) -> String:
	var source: String = SideCase.RULES[quest].source_code
	var others: String = ALSO.get(quest, "")
	for file: String in others.split(" ", false):
		var path: String = file if "/" in file or file in ["main_farm", "basalt_tunnels"] else "world/" + file
		source += FileAccess.get_file_as_string("res://scripts/%s.gd" % path)
	var code: PackedStringArray = []
	for line: String in source.split("\n"):
		code.append(line.get_slice("#", 0))
	return "\n".join(code)


func test_every_quest_line_has_a_caller() -> String:
	var quests: Dictionary = DataManager.get_value(&"side_quests", "quests")
	if quests.size() != SideCase.KEYS.size() or not quests.has_all(SideCase.KEYS):
		return "The side quests in quests.json and SideCase.KEYS differ."
	if not quests.has_all(BUILT.keys()):
		return "A line pattern names a quest that no longer exists."
	for quest: String in quests:
		var source: String = _source(quest)
		var keys: Array[String] = _keys(quests[quest])
		var generated: Array[String] = []
		for row: Array in BUILT.get(quest, []):
			if row[2].is_empty() or ("func %s(" % row[1]) not in source:
				return "%s no longer builds %s in %s" % [quest, row[0], row[1]]
			for arg: Variant in row[2]:
				var key: String = row[0] % arg
				if key not in keys:
					return "%s/%s is missing for %s in %s" % [quest, key, row[0], row[1]]
				generated.append(key)
		for key: String in keys:
			if key not in generated and ('"%s"' % key) not in source:
				return "%s/%s has no caller" % [quest, key]
	return ""
