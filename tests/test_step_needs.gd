extends RefCounted
## A quest step that names a button or an hour is checked against the game. A player who reads it
## must find that button, and must not meet a shut door at that hour.

## Names and buttons in capitals that are not rows of the actions menu. SEND WITH CHET and
## SEAL LARDER CRATE are at the bench, ZERO STEERING is on the phone, and YOUR LINE opens its page.
const OTHER_CAPITALS: Array[String] = ["BIG LOUD", "SEND WITH CHET", "SEAL LARDER CRATE", "ZERO STEERING", "YOUR LINE"]
## The things that are only done with a row of the actions menu: quest/step -> the row's action.
const ROWS: Dictionary[String, StringName] = {
	"missing_blocks/check": &"check_block", "missing_blocks/stack": &"block_stack",
	"a_clean_line/seat": &"install_spool", "masa_silk_in_the_uplink/seat": &"install_spool",
	"gossamer_link/seat_silk": &"install_spool", "intrinsic_silk/seat_spinner": &"install_spool",
}


static func _steps() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for quest: Dictionary in DataManager.get_value(&"quests", "quests"):
		for row: Dictionary in quest.steps:
			out["%s/%s" % [quest.id, row.id]] = row.text
	return out


static func _labels() -> Dictionary[StringName, String]:
	var out: Dictionary[StringName, String] = {}
	for entry: Dictionary in ActionsMenuUI.ENTRIES:
		out[entry.action] = str(entry.label).get_slice(" (", 0)
	return out


## What is wrong with the capitals and keys in one line. "" when every one is a real button.
static func _problem(text: String, labels: Array) -> String:
	if RegEx.create_from_string("\\([A-Z]\\)").search(text) != null:
		return "names a key. Keys can be changed, and a phone has none."
	for found: RegExMatch in RegEx.create_from_string("\\b[A-Z]{2,}(?: [A-Z]+)+\\b|\\b[A-Z]+(?: [A-Z]+)* [A-Z]{2,}\\b").search_all(text):
		if found.get_string() not in labels and found.get_string() not in OTHER_CAPITALS:
			return "names %s, which is no row of the actions menu." % found.get_string()
	return ""


func test_a_step_names_real_buttons() -> String:
	var steps: Dictionary[String, String] = _steps()
	var labels: Dictionary[StringName, String] = _labels()
	var wrong: Array[String] = []
	for step: String in steps:
		var problem: String = _problem(steps[step], labels.values())
		if problem != "":
			wrong.append("%s %s" % [step, problem])
	for step: String in ROWS:
		if not str(steps.get(step, "")).contains(labels[ROWS[step]]):
			wrong.append("%s does not name its row, %s." % [step, labels[ROWS[step]]])
	# The check itself must catch a key and a row that does not exist.
	for old: String in ["Build a block stack (J) at the length Orin names.", "Choose FIT THE SPOOL in the actions menu."]:
		if _problem(old, labels.values()) == "":
			wrong.append("The test let \"%s\" through." % old)
	return "\n".join(wrong)


func test_pim_is_home_at_the_hours_his_steps_give() -> String:
	var row: Dictionary = GameState.side_state[GalleryQuests.ID]
	var stage: String = row.stage
	var days: float = GameClock.elapsed_days
	row.stage = "found"
	var steps: Dictionary[String, String] = _steps()
	var hours := RegEx.create_from_string("before (\\d\\d):00 or after (\\d\\d):00")
	var wrong: String = ""
	for step: String in ["pims_big_tunnel/asked", "how_thick_is_the_ice/asked"]:
		var found: RegExMatch = hours.search(steps[step])
		if found == null:
			wrong = "%s does not say when Pim is home." % step
			break
		for half: int in 48:
			var hour: float = half * 0.5 + 0.25
			GameClock.elapsed_days = GameClock.elapsed_at_hour(9, hour)
			var home: bool = hour < float(found.get_string(1)) or hour > float(found.get_string(2))
			if home == GalleryQuests.pim_in_gallery(GameState):
				wrong = "%s is wrong about Pim at %.2f." % [step, hour]
	row.stage = stage
	GameClock.elapsed_days = days
	return wrong


func test_merritts_hours_apply_to_every_lobby_step() -> String:
	var steps := _steps()
	var state := {"stage": "top", "tea_day": 1}
	for id: String in UpshawStoolMark.new().stages():
		var words: String = steps[UpshawStoolMark.ID + "/" + id]
		if not words.contains("lobby") or not words.contains("upstairs from 04:00 to 10:00"):
			return "Merritt's hours are missing at " + id
	for hour: int in 24:
		if ElevatorTop.merritt_up(state, hour) != (hour >= 4 and hour < 10):
			return "Merritt's steps are wrong at hour %d." % hour
	return ""


func test_the_first_trip_gives_the_shuttle_hours() -> String:
	var cycle: Array[float] = Shuttle.cycle(Shuttle.HULLABALOO)
	var opens: float = GameClock.DAY_START_HOUR + cycle[2]
	var words: String = "from %02d:00 to %02d:00" % [int(opens), int(opens + cycle[1])]
	return "" if _steps()["free_trip/landed"].contains(words) else "free_trip/landed should say \"%s\"." % words


func test_hesters_last_step_names_the_actions_on_her_page() -> String:
	var id: String = UmbraBlanketQuest.ID
	var step: String = _steps()[id + "/done"].to_lower()
	var row := SideCase.EMPTY.merged({"stage": "leak", "found": 6}, true)
	var find: Dictionary = UmbraBlanketQuest.card(row)
	row.found |= UmbraBlanketQuest.GAP
	var peg: Dictionary = UmbraBlanketQuest.card(row)
	if not find.choices.has(UmbraBlanketQuest.LOOK) or not peg.choices.has(UmbraBlanketQuest.PEG):
		return "The blanket page should let the player find and peg the gap."
	return "" if step.contains("pole") and step.contains(str(peg.choices[UmbraBlanketQuest.PEG]).to_lower()) else "The step should tell the player where to look and which action follows."
