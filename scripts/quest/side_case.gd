class_name SideCase
extends RefCounted
## Register a SideRules script in RULES. In data/quests.json use "side": true, "queue": false,
## rewards of 0 credits, 60 to 100 lab_xp and 1 quest_points. Add the quest's places to
## data/quest_places.json and a case to tests/test_load_offers.gd.

const LotQuest := preload("res://scripts/quest/lot_quest.gd")
static var KEYS: Array[String] = [
	"twelve_hundred_tall", "the_goat_ate_the_small_print", "nine_out_of_ten", "the_hill_breathes",
	"geralds_thirty", "eight_months_late", "seven_watches", "a_small_cloud", "the_tray_that_stood_still",
	"soup_for_a_spider", "the_well_that_wandered", "the_honest_dipstick", "colder_said_the_robot",
	"nana_says_its_in_tune", "soup_for_two", "the_wrong_green_stone",
	"penhallow_double_nine",
	"penhallow_window_jam",
	"upshaw_stool_mark",
	"pims_big_tunnel",
	"the_frostline_clock",
	"a_hands_width",
	"thousand_year_glow",
	"weighing_asterisk",
	"gerald_underground",
	"sorry_bolt",
	"which_winter",
	"warm_for_six_hours",
	"how_thick_is_the_ice",
	"a_lamp_for_one_pea",
	"nana_was_not_speeding",
	"the_tank_that_wasnt_leaking",
	"the_soup_is_never_hot",
	"six_minutes_for_the_mail",
	"wendells_ruler",
	"bird_in_the_wall",
	"twenty_bricks",
	"dados_picture_wall",
	"mind_the_net",
	"ten_swings",
	"stand_up",
	"gus_learns_to_wait",
	"fifteen_swings",
	"thank_you_bed_114",
	"opening_night",
	"how_many_beetles",
	"nearest_the_peg",
	"posy_waved_at_a_cloud",
	"room_for_everyone",
	"the_flapping_umbrellas",
	"four_times_the_boot_washer",
	"how_fast_is_the_river",
	"eleven_hooks",
	"one_button_for_everything",
	"green_hats",
	"who_pulls_harder",
	"nobody_slides",
	"how_far_the_snail_went",
	"catch_the_stick",
	"sunshine_for_lunch",
	"tea_trolley_falls_over",
	"dancing_teacups",
	"who_was_here_last_night",
	"the_shelf_that_wont_stay_level",
	"how_many_beans",
	"one_of_the_nine_is_light",
]
static var RULES: Dictionary = {
	"soup_for_two": preload("res://scripts/quest/supper_quest.gd"),
	"the_wrong_green_stone": preload("res://scripts/quest/wrong_stone_quest.gd"),
	"the_frostline_clock": preload("res://scripts/quest/frostline_clock_quest.gd"),
	"twelve_hundred_tall": preload("res://scripts/quest/footnote_quests.gd"),
	"the_hill_breathes": preload("res://scripts/quest/hill_quests.gd"),
	"geralds_thirty": preload("res://scripts/quest/peas_quest.gd"),
	"eight_months_late": preload("res://scripts/quest/birthday_quest.gd"),
	"the_goat_ate_the_small_print": preload("res://scripts/quest/goat_print.gd"),
	"nine_out_of_ten": preload("res://scripts/quest/fizz_survey.gd"),
	"the_well_that_wandered": preload("res://scripts/quest/patch_quests.gd"),
	"the_honest_dipstick": preload("res://scripts/quest/dipstick_quest.gd"),
	"the_tray_that_stood_still": preload("res://scripts/quest/tray_quest.gd"),
	"soup_for_a_spider": preload("res://scripts/quest/soup_quest.gd"),
	"a_small_cloud": preload("res://scripts/quest/yard_quests.gd"),
	"seven_watches": preload("res://scripts/quest/watches_quest.gd"),
	"colder_said_the_robot": preload("res://scripts/quest/gallery_quests.gd"),
	"nana_says_its_in_tune": preload("res://scripts/quest/tune_quest.gd"),
	"penhallow_double_nine": preload("res://scripts/quest/penhallow_double_nine_quest.gd"),
	"penhallow_window_jam": preload("res://scripts/quest/penhallow_window_jam_quest.gd"),
	"upshaw_stool_mark": preload("res://scripts/quest/upshaw_stool_mark_quest.gd"),
	"pims_big_tunnel": preload("res://scripts/quest/pim_map_quest.gd"),
	"a_hands_width": preload("res://scripts/quest/flag_rope_quest.gd"),
	"thousand_year_glow": preload("res://scripts/quest/glow_quest.gd"),
	"weighing_asterisk": preload("res://scripts/quest/weigh_goat_quest.gd"),
	"gerald_underground": preload("res://scripts/quest/gerald_quest.gd"),
	"sorry_bolt": preload("res://scripts/quest/sorry_bolt_quest.gd"),
	"which_winter": preload("res://scripts/quest/which_winter_quest.gd"),
	"warm_for_six_hours": preload("res://scripts/quest/warmer_quest.gd"),
	"how_thick_is_the_ice": preload("res://scripts/quest/ice_echo_quest.gd"),
	"a_lamp_for_one_pea": preload("res://scripts/quest/pea_lamp_quest.gd"),
	"nana_was_not_speeding": preload("res://scripts/quest/speeding_quest.gd"),
	"the_tank_that_wasnt_leaking": preload("res://scripts/quest/tank_quest.gd"),
	"the_soup_is_never_hot": preload("res://scripts/quest/silver_bowl_quest.gd"),
	"six_minutes_for_the_mail": preload("res://scripts/quest/mail_drop_quest.gd"),
	"wendells_ruler": preload("res://scripts/quest/ruler_quest.gd"),
	"bird_in_the_wall": preload("res://scripts/quest/bird_wall_quest.gd"),
	"twenty_bricks": preload("res://scripts/quest/brick_row_quest.gd"),
	"dados_picture_wall": preload("res://scripts/quest/picture_wall_quest.gd"),
	"mind_the_net": preload("res://scripts/quest/mind_the_net_quest.gd"),
	"ten_swings": preload("res://scripts/quest/ten_swings_quest.gd"),
	"stand_up": preload("res://scripts/quest/stand_up_quest.gd"),
	"gus_learns_to_wait": preload("res://scripts/quest/gus_quest.gd"),
	"fifteen_swings": preload("res://scripts/quest/fifteen_swings_quest.gd"),
	"thank_you_bed_114": preload("res://scripts/quest/bed_114_quest.gd"),
	"opening_night": preload("res://scripts/quest/opening_night_quest.gd"),
	"how_many_beetles": preload("res://scripts/quest/beetle_quest.gd"),
	"nearest_the_peg": preload("res://scripts/quest/beanbag_quest.gd"),
	"posy_waved_at_a_cloud": preload("res://scripts/quest/cloud_quest.gd"),
	"room_for_everyone": preload("res://scripts/quest/blanket_quest.gd"),
	"the_flapping_umbrellas": preload("res://scripts/quest/umbrella_quest.gd"),
	"four_times_the_boot_washer": preload("res://scripts/quest/washer_quest.gd"),
	"how_fast_is_the_river": preload("res://scripts/quest/river_speed_quest.gd"),
	"eleven_hooks": preload("res://scripts/quest/eleven_hooks_quest.gd"),
	"one_button_for_everything": preload("res://scripts/quest/button_quest.gd"),
	"green_hats": preload("res://scripts/quest/green_hats_quest.gd"),
	"who_pulls_harder": preload("res://scripts/quest/rope_scale_quest.gd"),
	"nobody_slides": preload("res://scripts/quest/slide_quest.gd"),
	"how_far_the_snail_went": preload("res://scripts/quest/snail_trail_quest.gd"),
	"catch_the_stick": preload("res://scripts/quest/catch_stick_quest.gd"),
	"sunshine_for_lunch": preload("res://scripts/quest/sunshine_quest.gd"),
	"tea_trolley_falls_over": preload("res://scripts/quest/trolley_quest.gd"),
	"dancing_teacups": preload("res://scripts/quest/teacups_quest.gd"),
	"who_was_here_last_night": preload("res://scripts/quest/night_visitor_quest.gd"),
	"the_shelf_that_wont_stay_level": preload("res://scripts/quest/rick_level_quest.gd"),
	"how_many_beans": preload("res://scripts/quest/bertram_beans_quest.gd"),
	"one_of_the_nine_is_light": preload("res://scripts/quest/desmond_tokens_quest.gd"),
}
static var test_rules: Dictionary = {}
const EMPTY: Dictionary = {"stage": "", "found": 0, "pick": "", "value": 0.0, "wait_until": 0.0, "by": ""}
const ANY_STAGE: String = "*"  # For a caller that has no page open. "" is the stage of a quest nobody began.
const THINGS: int = 10
const MAX_FOUND: int = (1 << THINGS) - 1
const MAX_VALUE: float = 1000000.0
const MAX_WAIT: float = 122.0
const MAX_DAY: float = 9007199254740991.0  # Last day before doubles skip whole days.
const MAX_ID: int = 64
const WRONG_DAYS: float = 1.0 / GameClock.HOURS_PER_DAY

## A page's title. When the page asks a question, it also warns that a wrong answer takes an hour. A page that
## says for itself whether it has a `cost` is believed.
static func titled(title: String, page: Dictionary) -> String:
	var asks: bool = page.get("cost", page.has("unit") \
		or (page.get("action") == &"side_answer" and not page.get("choices", {}).is_empty()))
	return PlayerText.glue(title + ("    " + words("cost") if asks else ""))

static func _static_init() -> void:
	for id: String in LotQuest.Lots.ROWS:
		KEYS.append(id)
		RULES[id] = LotQuest

static func rules(quest: String) -> SideRules:
	var script: Variant = test_rules.get(quest, RULES.get(quest))
	var rule: SideRules = script.new() if script != null else null
	if rule is LotQuest:
		rule.id = quest
	return rule

## The stage a quest is in, or "" for one that is not in the book.
static func stage_of(farm: Node, quest: String) -> String:
	return str(farm.side_state.get(quest, EMPTY).stage)

static func words(key: String) -> String:
	return str(DataManager.get_value(&"side_quests", "card/" + key))

static func seeded(farm: Node, quest: String, thing: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:side:%s:%d" % [farm.world_seed, quest, thing])
	return rng

# A loaded book cannot be racing an answer from the previous one.
static func forget_races(farm: Node) -> void:
	for script: GDScript in RULES.values():
		if script.get("_last_farm") == farm.get_instance_id():
			script.set("_last_farm", 0)
			script.set("_last_ms", 0)

static func clean() -> Dictionary:
	return filled({})

## Only after validation. JSON brings whole numbers back as floats.
static func filled(raw: Dictionary) -> Dictionary:
	var book: Dictionary = {}
	for quest: String in KEYS:
		var row: Dictionary = EMPTY.merged(raw.get(quest, {}), true)
		row.found = int(row.found)
		if row.stage != "":
			rules(quest).mended(row)
		book[quest] = row
	return book

static func problem(raw: Variant, now: Variant) -> String:
	if not UmbraCase._only_from(raw, KEYS):
		return "Unknown side quest or invalid book."
	for quest: String in raw:
		if not raw[quest] is Dictionary or not raw[quest].keys().all(func(key: Variant) -> bool: return key is String):
			return "Missing row for " + quest
		var row: Dictionary = EMPTY.merged(raw[quest], true)
		if row.size() != EMPTY.size() or not (row.stage is String and row.pick is String and row.by is String):
			return "Invalid fields for " + quest
		if row.by.length() > MAX_ID or not UmbraCase._int_in(row.found, 0, MAX_FOUND):
			return "Invalid player or readings for " + quest
		if not UmbraCase._float_in(row.value, -MAX_VALUE, MAX_VALUE) or not UmbraCase._float_in(row.wait_until, 0.0, MAX_DAY):
			return "Invalid number for " + quest
		if row.wait_until > 0.0 and now != null and row.wait_until > now + MAX_WAIT:
			return "Too long a wait for " + quest
		if row.stage == "":
			if row.pick != "" or row.found != 0 or row.value != 0.0 or row.wait_until != 0.0 or row.by != "":
				return "Unstarted quest has progress for " + quest
			continue
		var rule: SideRules = rules(quest)
		if rule is LotQuest and not rule.valid(row):
			return "Invalid lot record for " + quest
		if rule == null or row.stage not in rule.stages() or (row.pick != "" and row.pick not in rule.picks(row.stage)):
			return "Unknown stage or choice for " + quest
	return ""

static func valid_check(check: Dictionary) -> bool:
	var quest: Variant = check.get("quest")
	var wanted: Variant = check.get("is")
	if not quest is String or quest not in KEYS or not wanted is Array or wanted.is_empty():
		return false
	var rule: SideRules = rules(quest)
	for stage: Variant in wanted:
		if not stage is String or (rule != null and stage != "" and stage not in rule.stages()):
			return false
	return true

static func act(farm: Node, who: String, quest: String, action: String, arg: Variant, shown: String = ANY_STAGE) -> Dictionary:
	var refused: Dictionary = {"ok": false, "line": words("refused")}
	if FarmCommands.guest or who == farm.MANAGER_ID or farm.robots.has(who) or who not in farm.players_present():
		return refused
	if quest not in KEYS or (action == "read" and (arg < 0 or arg >= THINGS)) \
			or (action == "answer" and not UmbraCase._float_in(arg, -MAX_VALUE, MAX_VALUE)) \
			or (action == "step" and arg not in ["talk", "open", "serve", "play"]):
		return refused
	var rule: SideRules = rules(quest)
	if rule == null:
		return refused
	var old: Dictionary = farm.side_state[quest]
	var why: String = rule.place_problem(farm, who, old.stage, action, arg)
	# The sender's page was still showing an earlier stage: nothing it asks may touch this one. A line of the
	# quest's own, such as the result of the solved question, says more than the plain one.
	if shown not in [ANY_STAGE, old.stage] and why in ["", refused.line]:
		why = words("moved_on")
	if why != "":
		return {"ok": false, "line": why}
	var row: Dictionary = old.duplicate()
	var result: Dictionary = {}
	var wrong: bool = false
	match action:
		"step":
			result = rule.step(farm, row, arg)
		"read":
			row.found |= 1 << arg
			result = rule.read(farm, row, arg)
			if old.found & (1 << arg) and result.has("line"):
				return {"ok": true, "line": result.line}
		"answer":
			if rule.costs(arg) and GameClock.waits_within(WRONG_DAYS):
				return {"ok": false, "line": GameState.NO_TIME_TONIGHT}
			result = rule.judge(farm, row, arg)
			if not result.has("right"):
				return refused
			wrong = not result.right
			row = old.duplicate()
			row.value = result.get("value", arg)
			row.found = result.get("found", old.found)
			row.wait_until = result.get("wait_until", old.wait_until)
			if wrong:
				row.found |= int(result.get("hint_bit", 0))
				row.stage = result.get("retry_stage", old.stage)
			else:
				row.stage = result.stage
			result = result.merged({"row": row}, true)
		"choose":
			if not arg is String or arg == "" or arg not in rule.picks(old.stage):
				return refused
			if old.pick != "" and GameClock.elapsed_days >= old.wait_until:
				return {"ok": false, "line": words("late")}
			result = rule.choose(farm, row, arg)
			if result.has("row"):
				result.row.pick = arg
				result.row.wait_until = float(GameClock.get_day_index()) if old.pick == "" else old.wait_until
	if not result.has("row"):
		return refused
	row = result.row
	if action == "read":
		row.found = old.found | (1 << arg)
	# A response can keep the player doing the work when a friend calls out.
	row.by = result.get("by", who)
	if row.size() != EMPTY.size() or problem({quest: row}, GameClock.elapsed_days) != "":
		return refused
	farm.side_state[quest] = row
	farm.side_changed.emit()
	farm.give_lab_xp(result.get("lab_xp", 0))
	if row.stage != old.stage:
		farm.side_quests()
	if wrong:
		GameClock.advance(WRONG_DAYS)
		return {"ok": false, "line": ("%s %s" % [result.line, result.get("hint", "")]).strip_edges()}
	return {"ok": true, "line": result.line}
