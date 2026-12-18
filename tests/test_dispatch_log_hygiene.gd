extends RefCounted
## Slice 346: the dispatch log says a thing once. A quest offer states its
## objective once, Masa's sign-off is its own line, a scene change does not
## paint quest or job notices again, the coupling fit is one line, "press E"
## and LOS lines are rate-limited, and long notices remain readable by scrolling.
## Every GameState and HUD made here is freed.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const RESTATED: Array[String] = ["first_water", "read_the_probe", "first_calibration", "masa_as_found", "masa_sticky_catch"]
const SIGN_OFF: String = "- Desk 4, MASA"


func _shipped(id: String) -> Dictionary:
	for quest: Dictionary in QuestEngine.quests():
		if str(quest["id"]) == id:
			return quest
	return {}


## The offer line the phone gets for a shipped quest's first step.
func _offer(id: String) -> String:
	var quest: Dictionary = _shipped(id)
	if quest.is_empty():
		return ""
	var said: String = QuestEngine.phone_line(str(quest.get("offer_line", "")))
	var step: String = QuestEngine.step_text((quest["steps"] as Array)[0])
	return QuestEngine.new_quest_line(QuestEngine.giver_name(quest), str(quest["title"]), said, step)


func _hud() -> FieldPhoneHUD:
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func _count(lines: PackedStringArray, part: String) -> int:
	var count: int = 0
	for line: String in lines:
		if line.contains(part):
			count += 1
	return count


# --- 1. The objective is said once ----------------------------------------------

func test_the_five_offers_state_the_objective_once() -> String:
	for id: String in RESTATED:
		var quest: Dictionary = _shipped(id)
		if quest.is_empty():
			return "%s must ship." % id
		var said: String = QuestEngine.phone_line(str(quest.get("offer_line", "")))
		var step: String = QuestEngine.step_text((quest["steps"] as Array)[0])
		var line: String = _offer(id)
		if said == "" or step == "":
			return "%s needs an offer line and a first step." % id
		if line.count(step) != 1:
			return "%s says its step after an offer that already says it: %s" % [id, line]
		var body: String = said.trim_suffix(" " + SIGN_OFF).strip_edges()
		if line.count(body) != 1:
			return "%s keeps the giver's own words, once: %s" % [id, line]
		if not line.begins_with("%s: New quest, %s. " % [QuestEngine.giver_name(quest), str(quest["title"])]):
			return "%s still opens with the giver and the title: %s" % [id, line]
	return ""


func test_an_offer_that_does_not_say_the_step_still_gets_it() -> String:
	var line: String = QuestEngine.new_quest_line("LIN", "A Title", "Good morning.", "Till a cell of the plot.")
	if line != "LIN: New quest, A Title. Good morning. Till a cell of the plot.":
		return "Offer, then step: %s" % line
	line = QuestEngine.new_quest_line("LIN", "A Title", "", "Till a cell of the plot.")
	if line != "LIN: New quest, A Title. Till a cell of the plot.":
		return "No offer line, the step alone: %s" % line
	# A different objective still gets appended.
	line = QuestEngine.new_quest_line("LIN", "First Water", "Good morning.", "Till a cell of the plot.")
	return "" if line.ends_with("Till a cell of the plot.") else "A step the offer did not say is still said: %s" % line


func test_a_new_farm_is_offered_first_water_without_the_step_twice() -> String:
	var saved_day: float = GameClock.elapsed_days
	GameClock.elapsed_days = 0.0
	var gs: GameStateScript = GameStateScript.new()
	gs.lab_gates_kept = gs.all_lab_gate_ids()
	gs.build_registry()
	gs.set_world_seed(77)
	gs.update_quests()
	var offers: int = _count(gs.phone_log, "LIN: New quest, First Water.")
	var objective_count: int = 0
	for line: String in gs.phone_log:
		if line.begins_with("LIN: New quest, First Water."):
			objective_count += line.count("Till a cell of the plot")
	var log: String = str(gs.phone_log)
	gs.free()
	GameClock.elapsed_days = saved_day
	if offers != 1:
		return "A new farm is offered First Water once: %s" % log
	return "" if objective_count == 1 else "The offer already says to till and plant: %s" % log


# --- 2. Masa's sign-off, Odalys's title ------------------------------------------

func test_masa_signs_off_on_its_own_line() -> String:
	for id: String in ["masa_as_found", "masa_sticky_catch"]:
		var rows: PackedStringArray = _offer(id).split("\n")
		if rows.size() != 2 or rows[1] != SIGN_OFF:
			return "%s: the sign-off is the last line, alone: %s" % [id, rows]
		if rows[0].contains("Desk 4") or not rows[0].ends_with("."):
			return "%s: the first line ends with the offer, not the sign-off: %s" % [id, rows[0]]
	# A sign-off with a step still to say: the step comes before it.
	var line: String = QuestEngine.new_quest_line("MASA", "T", "Hello. " + SIGN_OFF, "Do the thing.")
	return "" if line == "MASA: New quest, T. Hello. Do the thing.\n" + SIGN_OFF else "Step, then sign-off: %s" % line


func test_odalys_quest_has_a_title_of_its_own() -> String:
	var quest: Dictionary = _shipped("warmly_dispatch")
	if quest.is_empty():
		return "Odalys's first quest must ship."
	var title: String = str(quest["title"])
	if title.strip_edges() == "" or title.contains("Warmly") or title.contains("Dispatch"):
		return "The title is not her sign-off: %s" % title
	return ""


# --- 3. A scene change -----------------------------------------------------------

func test_a_scene_change_does_not_replay_quest_or_job_notices() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var quest: Dictionary = _shipped("first_water")
	var ending: String = "LIN: " + QuestEngine.phone_line(str(quest["rewards"]["phone"]))
	var notices: Array[String] = [
		ending,
		GameStateScript.TRACTOR_JOB_LINE,
		GameStateScript.TRACTOR_FITTED_LINE,
		"LIN: New quest, First Water. Till a cell and plant a seed.",
		"ODALYS: The steering check. Today's ask: Check the steering.",
		"QUEST First Water: step done. Next: Plant.",
		"QUEST DONE: First Water. Reward: 25 CR.",
		"JOB BOARD: 3 new calibration jobs from the domes and rover crews. Accept one on the phone.",
		"JOB-0004 is yours, not the board's: a gauge for Chet. Calibrate it at the bench by day 4 with a traceable standard for 100 CR.",
	]
	var original: FieldPhoneHUD = _hud()
	gs.phone_message.connect(original.push_log)
	gs.post_phone("SYS: one")
	for notice: String in notices:
		gs.post_phone(notice)
	gs.post_phone("OIRM: two")
	var replay: PackedStringArray = gs.phone_replay_lines(6)
	var kept: PackedStringArray = gs.phone_log.duplicate()
	original.free()
	gs.free()
	for notice: String in notices:
		if replay.has(notice):
			return "A new scene must not post this again: %s" % notice
		if not kept.has(notice):
			return "The saved phone log still holds it: %s" % notice
	if replay != PackedStringArray(["SYS: one", "OIRM: two"]):
		return "Other lines replay, oldest first: %s" % [replay]
	# Both scenes that rebuild the phone use the filtered replay.
	for path: String in ["res://scripts/main_farm.gd", "res://scripts/basalt_tunnels.gd"]:
		var source: String = FileAccess.get_file_as_string(path)
		if source.contains("phone_log.slice(") or not source.contains("phone_replay_lines("):
			return "%s must replay through phone_replay_lines." % path
	return ""


func test_an_undelivered_new_farm_notice_is_shown_once() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var notice: String = _offer("first_water")
	gs.post_phone(notice)
	var first: PackedStringArray = gs.phone_replay_lines(6)
	var second: PackedStringArray = gs.phone_replay_lines(6)
	gs.free()
	return "" if first.has(notice) and not second.has(notice) else "An unheard offer must appear on the first HUD only."


func test_a_rebuilt_tunnel_hud_does_not_repost_notices() -> String:
	var scene: PackedScene = load("res://scenes/basalt_tunnels.tscn")
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var saved_log: Array[String] = GameState.phone_log.duplicate()
	var saved_count: int = GameState.phone_count
	var saved_unheard: Dictionary = GameState._unheard_phone.duplicate()
	var saved_zone: String = GameState.rover_zone
	var saved_depth: int = GameState.rover_depth
	var saved_heat: bool = GameState.zone_heat_trip
	var saved_lent: bool = GameState.rover_lent
	var saved_lent_from: String = GameState.rover_lent_from
	GameState.rover_zone = ZoneDepth.ZONE
	var first: Node = scene.instantiate()
	root.add_child(first)
	var first_hud: FieldPhoneHUD = first.get_node("HUDLayer/FieldPhoneHUD")
	var offer: String = _offer("first_water")
	var job: String = "JOB BOARD: 3 new calibration jobs."
	GameState.post_phone(offer)
	GameState.post_phone(job)
	var problem: String = ""
	if not first_hud._log_lines.has(offer) or not first_hud._log_lines.has(job):
		problem = "The original scene must receive the notices live."
	first.free()
	var second: Node = scene.instantiate()
	root.add_child(second)
	var second_hud: FieldPhoneHUD = second.get_node("HUDLayer/FieldPhoneHUD")
	if problem == "" and (second_hud._log_lines.has(offer) or second_hud._log_lines.has(job)):
		problem = "The rebuilt scene replayed a quest or job notice."
	second.free()
	GameState.phone_log = saved_log
	GameState.phone_count = saved_count
	GameState._unheard_phone = saved_unheard
	GameState.rover_zone = saved_zone
	GameState.rover_depth = saved_depth
	GameState.zone_heat_trip = saved_heat
	GameState.rover_lent_from = saved_lent_from
	GameState.rover_lent = saved_lent
	return problem


# --- 4. The coupling fit ----------------------------------------------------------

func test_the_coupling_fit_is_logged_once() -> String:
	var farm: GDScript = load("res://scripts/main_farm.gd") as GDScript
	if farm == null:
		return "main_farm.gd must load."
	var gs: GameStateScript = GameStateScript.new()
	var hud: FieldPhoneHUD = _hud()
	gs.phone_message.connect(hud.push_log)
	# What a successful fit does: GameState posts the line, then the farm logs its result.
	gs.post_phone(GameStateScript.TRACTOR_FITTED_LINE)
	var own: String = str(farm.call(&"tractor_result_line", false, ""))
	if own != "":
		hud.push_log(own)
	var fitted: int = _count(hud._log_lines, "Drive coupling fitted")
	var pickup: String = str(farm.call(&"tractor_result_line", true, ""))
	var refusal: String = str(farm.call(&"tractor_result_line", false, "Too far."))
	hud.free()
	gs.free()
	if fitted != 1:
		return "The fit is one line on the phone, not %d." % fitted
	if not pickup.begins_with("TRACTOR: Picked up") or refusal != "TRACTOR: Too far.":
		return "Pickup and a refusal still log: '%s' '%s'" % [pickup, refusal]
	return ""


# --- 5. Prompts -------------------------------------------------------------------

func test_a_repeated_prompt_is_logged_once_in_its_cooldown() -> String:
	var hud: FieldPhoneHUD = _hud()
	var lift: String = "LIFT: press E to ride it up to the hub."
	var spot: String = "BEACON SPOT: press E to set a beacon down."
	for i: int in 4:
		hud.push_log(lift)
		hud.push_log(spot)
		hud.push_log("SYS: LOS lost; uplink lag rising")
	var problem: String = ""
	if _count(hud._log_lines, lift) != 1 or _count(hud._log_lines, spot) != 1 or _count(hud._log_lines, "SYS: LOS lost") != 1:
		problem = "Each prompt once while it is fresh: %s" % [hud._log_lines]
	else:
		# Other lines are not rate-limited, apart from the old same-as-previous rule.
		hud.push_log("SYS: a")
		hud.push_log("SYS: b")
		hud.push_log("SYS: a")
		if _count(hud._log_lines, "SYS: a") != 2:
			problem = "A plain line may come back: %s" % [hud._log_lines]
	if problem == "":
		# Once the cooldown has run out the prompt may be said again.
		hud._prompt_at[lift] = Time.get_ticks_msec() - FieldPhoneHUD.PROMPT_COOLDOWN_MSEC - 1
		hud.push_log(lift)
		if _count(hud._log_lines, lift) != 2:
			problem = "After the cooldown the prompt is said again: %s" % [hud._log_lines]
	if problem == "" and FieldPhoneHUD.PROMPT_COOLDOWN_MSEC < 3000:
		problem = "The cooldown is several seconds."
	hud.free()
	return problem


func test_a_flapping_los_logs_nothing_and_a_held_loss_logs_once() -> String:
	var hud: FieldPhoneHUD = _hud()
	var problem: String = ""
	for i: int in 6:
		hud.note_los(i % 2 == 1)
		hud._commit_los()
	if _count(hud._log_lines, "SYS: LOS") != 0:
		problem = "A flap inside the hold time logs nothing: %s" % [hud._log_lines]
	if problem == "":
		hud.note_los(false)
		hud._los_want_at = Time.get_ticks_msec() - FieldPhoneHUD.LOS_HOLD_MSEC - 1
		hud._commit_los()
		hud._commit_los()
		if _count(hud._log_lines, "SYS: LOS lost") != 1:
			problem = "A loss that holds is logged once: %s" % [hud._log_lines]
	if problem == "":
		hud.note_los(true)
		hud._los_want_at = Time.get_ticks_msec() - FieldPhoneHUD.LOS_HOLD_MSEC - 1
		hud._commit_los()
		if _count(hud._log_lines, "SYS: LOS restored") != 1:
			problem = "Contact that holds is logged once: %s" % [hud._log_lines]
	hud.free()
	return problem


# --- 6. Long notices ---------------------------------------------------------------

func test_long_notices_are_readable_by_scrolling() -> String:
	var hud: FieldPhoneHUD = _hud()
	var notice: String = _offer("masa_as_found")
	var long: String = notice + " The reading was 4.5 kPa and Dr. Lin signed for it at the bench.".repeat(40)
	hud.push_log("SYS: short")
	hud.push_log(long)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for i: int in 4:
		await tree.process_frame
	var problem: String = ""
	if hud._log_label.text != long + "\nSYS: short":
		problem = "Every notice must retain its full text."
	elif hud._log_label.clip_text or hud._log_label.get_visible_line_count() != hud._log_label.get_line_count():
		problem = "The log label must show every wrapped line."
	elif hud._log_scroll.get_v_scroll_bar().max_value <= hud._log_scroll.get_v_scroll_bar().page:
		problem = "Long notices must be scrollable."
	hud.free()
	return problem
