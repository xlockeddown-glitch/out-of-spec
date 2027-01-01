extends RefCounted
## Every small game's end card says what you got.

## Finishes that are not a small game's turn: a shop, and a part made at the rod bench.
const NOT_A_GAME: Array[StringName] = [&"buy_finish", &"wear_finish", &"pole_finish"]
## A page whose own card already names the XP and the skill.
const SAYS_ITSELF: Array[String] = ["pollen_puffs_ui.gd"]


func test_every_finish_is_counted() -> String:
	for action: StringName in FarmCommands.ACTIONS:
		if action.ends_with("_finish") and action not in Winnings.FINISHES and action not in NOT_A_GAME:
			return "%s is not in Winnings.FINISHES, so its card cannot say what was given." % action
	for action: StringName in Winnings.FINISHES:
		if action not in FarmCommands.ACTIONS:
			return "%s is not a command." % action
	return ""


func test_every_page_says_what_you_got() -> String:
	var seen := 0
	for file: String in DirAccess.get_files_at("res://scripts/ui"):
		if not file.ends_with(".gd"):
			continue
		var code := FileAccess.get_file_as_string("res://scripts/ui/" + file)
		for action: StringName in Winnings.FINISHES:
			if '&"%s"' % action not in code:
				continue
			seen += 1
			if file not in SAYS_ITSELF and "Winnings." not in code:
				return "%s finishes a game without saying what was given." % file
			break
	return "" if seen >= 25 else "Only %d game pages were looked at." % seen


func test_the_sentences() -> String:
	var stone := TradeRules.good_name("stone")
	var ore := TradeRules.good_name("crystal_ore")
	for case: Array in [
		[null, Winnings.LOST], [{}, Winnings.LOST], [{"ok": true}, Winnings.COUNTED], [{"ok": true, "got": {}}, Winnings.NOTHING],
		[{"got": {"xp": {"scavenging": 13}}}, "You earned 13 Scavenging XP."],
		[{"got": {"goods": {"stone": 3}}}, "3 %s went into the farm stores." % stone],
		[{"got": {"xp": {"husbandry": 8, "robotics": 4}, "goods": {"stone": 1, "crystal_ore": 2}, "credits": {"CR": 20}, "gems": {"gem": 1}}},
			"You earned 8 Husbandry XP and 4 Robotics XP. 1 %s and 2 %s went into the farm stores. You were paid 20 CR. You found a gem stone, and it's in your gem pouch." % [stone, ore]],
	]:
		if Winnings.words(case[0]) != case[1]:
			return "%s said \"%s\"." % [case[0], Winnings.words(case[0])]
	return ""


func test_only_what_went_up_is_counted() -> String:
	GameState.new_farm()
	var who := GameState.local_player_id
	GameState.stone = 5
	var was := Winnings.held(GameState, who)
	GameState.stone += 2
	GameState.credits = maxi(0, GameState.credits - 1)
	var got := Winnings.since(GameState, who, was)
	if got != {"goods": {"stone": 2}}:
		return "Counted %s." % got
	return "" if Winnings.since(GameState, who, Winnings.held(GameState, who)).is_empty() else "Counted something from nothing."
