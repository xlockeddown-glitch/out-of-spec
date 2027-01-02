extends RefCounted
## Slice 346: the dispatch log says a thing once. A quest offer states its
## objective once, Masa's sign-off is its own line, a scene change does not
## paint quest or job notices again, the coupling fit is one line, "press E"
## lines are rate-limited, LOS is logged only when it holds, and long notices
## remain readable by scrolling. Page Up, Page Down and the right stick scroll
## a log that is taller than the card, and a burst keeps a reader's place.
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
	preload("res://tests/test_phone_scope.gd").mount_open((Engine.get_main_loop() as SceneTree).root, hud)
	return hud


## What main_farm.gd and basalt_tunnels.gd do with a live line: log it, mark it shown.
func _listen(gs: GameStateScript, hud: FieldPhoneHUD) -> void:
	gs.phone_message.connect(func(text: String) -> void:
		hud.push_log(text)
		gs.phone_mark_shown())


func _frames(count: int = 6) -> void:
	for _i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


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


## The two lines survive the real path: the saved phone log (PlayerText.clean) and the HUD.
func test_masa_two_line_offer_survives_the_phone() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var hud: FieldPhoneHUD = _hud()
	_listen(gs, hud)
	var ask: String = QuestEngine.daily_ask_line("MASA", "Count the spares. " + SIGN_OFF, "Count 3 spares.")
	gs.post_phone(_offer("masa_as_found"))
	gs.post_phone(ask)
	var problem: String = ""
	var both: Array[String] = gs.phone_log.duplicate()
	for shown: String in hud._log_lines:
		both.append(shown)
	for line: String in both:
		var rows: PackedStringArray = line.split("\n")
		if rows.size() != 2 or rows[1] != SIGN_OFF or rows[0].contains("Desk 4"):
			problem = "The sign-off stays its own last line: %s" % [rows]
	if problem == "" and (both.size() != 4 or PlayerText.clean(ask) != ask):
		problem = "Both lines reach the saved log and the phone whole: %s" % [both]
	if problem == "" and ask != "MASA: Count the spares. Today's ask: Count 3 spares.\n" + SIGN_OFF:
		problem = "A daily ask signs off after what counts: %s" % ask
	if problem == "" and (QuestEngine.daily_ask_line("LIN", "Morning.", "Till.") != "LIN: Morning. Today's ask: Till." \
			or QuestEngine.daily_ask_line("LIN", "", "Till.") != "LIN: Today's ask: Till."):
		problem = "An unsigned ask is one line, as before."
	if problem == "" and not hud._log_label.text.ends_with(SIGN_OFF + "\n" + _offer("masa_as_found")):
		problem = "The phone shows both lines of each: %s" % hud._log_label.text
	hud.free()
	gs.free()
	return problem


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
	_listen(gs, original)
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
		if source.contains("phone_message.connect(_hud.push_log)") or not source.contains("GameState.phone_mark_shown()"):
			return "%s must mark a live line shown." % path
		if not source.contains("phone_line_waits.connect(_log_phone_line"):
			return "%s must list a line that rings later." % path
	return ""


## The thanks that slice 800 made shorter, as a farm saved before it has them in its log.
const THANKS_BEFORE_800: Array[String] = [
	"ODALYS: Your first audit is on file. The form says warning, so that is what I filed. Someone sat up with your paperwork so that it would say no more than that, and left a mug on your bench. I am told the ring comes out. I would not hurry. Warmly, Dispatch.",
	"CHET: The customer says it reads right, and on the day, and the paperwork goes all the way up. I checked. I did not know it could do that. The whole envelope is yours, and I owe you one. Tell nobody.",
	"CHET: Well, it is back. Not when I said it would be, or not with paperwork I can show anyone, and I had to eyeball an excuse for the customer. Half the envelope is yours. We are square.",
	"BRAM: Two rooms wedged tight and the depth 3 lift running again. That roof will outlast the both of us now. Dana Pike has a day on my tab whenever you book her at the console.",
	"ORIN: Nobody moves a colony for the length of a greenhouse. The maps get a correction in the morning. My name on it, spelled properly. Then I may sit down for a while.",
	"ONDINE QUILL: A log I can plan by, and a robot that says its errors out loud. Wide rings, then, and an honest search. Ballast says it knows how fast Mother's rover left, to a real number. I think we had better hear it.",
	"ONDINE QUILL: That's five chairs at our table, counting yours, and nobody is missing. I've checked twice. The ship is nearly ready to go somewhere. Or to stay. I'll need to think about that one.",
	"VANCE: Core certified and logged. The layers are in order, and so is the list of everyone who touched it. Here is the lab credit, and a certificate for your own ledger.",
	"ODALYS: Gossamer link is up on my board. Your rover uplink lag drops an extra 20 % while that Silk-Spinner spool stays whole in the dish. Swap it out or damage it and the link stutters until one is seated again. Warmly, Dispatch.",
	"ODALYS: Project Sunsetting is canceled. The memo says “paused for learnings”, which is how BNH spells it. Lin sealed the silk and Kestrel has the export crew manifest. That was the last item on my list. I have started a nicer list. Warmly, Dispatch.",
	"ODALYS: I listened in. I am sorry, and I would do it again. She said the safe number out loud and nobody argued with it. I have started a form for seventy. Warmly, Dispatch.",
	"ODALYS: I have moved seventy people from one column to another and left the light on. There is a small box for you. I waved, at my desk. It is a large desk. Warmly, Dispatch.",
	"VANCE: The wind log is complete: every gust of the night with its hour beside it, and one line near dawn that says only 'quiet'. I would normally query that. I have let it stand.",
	"BRAM: So you lay on your back under a hole in a volcano and counted until you lost count. That is the best use anyone has made of that tube. Worth the climb, then. I will take your word for it.",
	"ODALYS: I looked up B Shift. BNH has them down as “due back shortly”. That was twenty-six years ago. I have asked who signs Form 12. Nobody has said “not me” yet, but I can hear them thinking it. Warmly, Dispatch.",
	"ODALYS: Form 12 has come in, signed. B Shift is off duty. There is a note pinned to it asking who warms the bar house on Sundays. Eleven people have volunteered. Warmly, Dispatch.",
	"ODALYS: Form 12 has come in, signed. B Shift is off duty. It came with a card that says ASK HOW COLD IT IS. I asked. It was fine. I have kept the card. Warmly, Dispatch.",
	"ODALYS: Two hundred and twelve letters. I run a post office of sorts, and I have had to sit down. Nobody is to post them yet. They should be handed over properly, by a person. Warmly, Dispatch.",
	"ODALYS: I heard the bell from here. That can’t be true, but I am leaving it in. A meter that never rings is only a clock with nothing on it. Thank you for asking it the hard question. Warmly, Dispatch.",
	"ODALYS: A small card has reached me by post. It says EVERYONE IS HERE. IT IS COLD. IT IS GOOD. I have put it where I can see it. I asked the first hard question on my list today, and I didn’t offer anyone tea. Warmly, Dispatch.",
	"ODALYS: I rang the Quiet House this morning. It said the number, and then hello. I found that I didn’t mind the order. I have written 41 on my pad, and I am leaving it there. Warmly, Dispatch.",
]


## The thanks that slice 953 made plainer, the same way.
const THANKS_BEFORE_953: Array[String] = [
	"LIN: Your probe is lying to you. Was. Better.",
	"LIN: Soil in, seed in, water on its way. The part that is yours is knowing how wet it really is.",
	"LIN: Nothing planted yet? Look again after you plant. Even a very sure probe can be wrong.",
	"LIN: That is what it says. Whether it is right is a different question.",
	"LIN: One calibration on file. I will send The Thirsty Probe one morning after you plant your first seed.",
	"LIN: I checked your zero against my own scale. Twice. I found nothing to complain about. I did look.",
	"LIN: Three. In spec. I weighed them anyway.",
	"LIN: Fed. They have stopped staring at me. I have stopped staring back.",
	"BRAM: Two ore or stone seams on the books. So you were out that way.",
	"BRAM: Five nuts, and the wheel is still on. I have seen worse from people with certificates.",
	"BRAM: Every one of them right on the click. I checked. I always check. You can keep the wrench.",
	"BRAM: Two fissures, clean. Here is the key. The gate on the plateau road is open. The roof in there is old, so bring shoring.",
	"BRAM: Bigger walls, same bad coffee. Go on, put a bench in the new space. The next refit is on me.",
	"BRAM: Five fissures, and you only complained twice. Ten percent off your next standard. The ore goes in the farm's pile, so we both won.",
	"BRAM: All five tight. You and the wheels may go on seeing each other.",
	"BRAM: Three less things lying about.",
	"ODALYS: Two pebbles. They do not match. I am fine with it.",
	"ODALYS: It is in the log. Now it happened.",
	"ODALYS: Your line is on my board and it is holding. I have filed the old static under weather. Warmly, Dispatch.",
	"ODALYS: That went in dead center. I heard the line clear from here, and I am four hundred kilometers up. Warmly, Dispatch.",
	"ORIN: A straight row. The beacon has something to look at now.",
	"ORIN: That is a length, and it holds. The case is yours. It has been empty long enough.",
	"ORIN: You wrung that like someone who has done it ten thousand times. I have. I know the look of it.",
	"ORIN: Three little lights where there were none. You can find your way home now. So can I, if I ever come down.",
	"VANCE: One audit with nothing to write down. The stickers on your bench mean something now. Keep them that way.",
]


## The thanks that slice 954 made plainer, the same way.
const THANKS_BEFORE_954: Array[String] = [
	"BRAM: Two rooms wedged tight and the depth 3 lift running. That roof will outlast the both of us. Dana Pike has a day on my tab. Book her at the console.",
	"BRAM: Three cases pried open, and good steel back on a bench instead of under rubble. Keep the empty cedar box. The latch still works.",
	"BRAM: Three kinds of vein, three clean samples. The lab credit is yours. Good rock, too, and I do not say that to every rock.",
	"BRAM: Less loss, and by more than your doubt. That is a better door. I have not said perfect. Keep the jar. The next one is for the first silk crate out of here.",
	"BRAM: A night in the yard and a find from the drifts. It has been a long time since anybody said good morning to that yard. Good work, Doc.",
	"BRAM: So you lay under a hole in a volcano and counted until you lost count. Best use anyone has made of that tube. Worth the climb, then. I'll take your word.",
	"ODALYS: BNH has B Shift down as “due back shortly”. That was twenty-six years ago. I asked who signs Form 12. I can hear them all thinking “not me”. Warmly, Dispatch.",
	"ODALYS: I have a bridge on file, and nobody to blame for it. The form has a box for blame. I have drawn a small bridge in it. Warmly, Dispatch.",
	"ODALYS: I heard the bell from here. That can’t be true, but I am leaving it in. A meter that never rings is only a clock with nothing on it. Warmly, Dispatch.",
	"ODALYS: The storm has gone by, and everybody is having breakfast. I have closed the file. I opened it again, to look at the number. Thank you. Warmly, Dispatch.",
	"ODALYS: I have thirty-five days on file, give or take. I did not round it up. I wanted to. Warmly, Dispatch.",
	"ODALYS: I have moved seventy people to another column and left the light on. There is a small box for you. I waved, at my desk. It is a large desk. Warmly, Dispatch.",
	"ODALYS: I have closed Evenkeel’s file and opened two hundred and forty. There is a small box for you. The lamp is entered under “still on”. Warmly, Dispatch.",
	"ODALYS: Gossamer link is up. Your rover uplink lag drops an extra 20 % while that Silk-Spinner spool stays whole in the dish. Swap it and it stutters. Warmly, Dispatch.",
	"ORIN: Put it in the log. My name, spelled properly.",
	"ORIN: So it isn't her clock. Two maps and now a ship, and still 40 m between them. I would like a third opinion that does not come from me.",
	"ORIN: Nobody moves a colony for the length of a greenhouse. The maps get a correction. My name on it, spelled properly. Then I may sit down for a while.",
	"ORIN: One night, two sunsets, and you are still in one piece. The rock was kinder than I thought. Mind the supplies next time.",
	"ORIN: Twice through, and the drift is no worse than the driving. I used to count the breaths out loud. You just waited. That is the better way.",
	"ORIN: Three jars of bad air. Thank you. I will open them outside.",
	"ORIN: Same as yesterday, I hope. That is the best kind of number.",
	"ORIN: You woke warm, which is more than I managed. So the ice talks all night. I thought it only did that with me.",
	"ORIN: One night on the cap. So it is quiet out there until the wind remembers something. I will put that on the list.",
	"LIN: A burrow. I have put it down as occupied.",
	"LIN: Good. They were there. I have written \"there\".",
	"LIN: You went in, and you came out again. Good. I had a cup of tea ready, in case. I drank it.",
	"VANCE: One core from under the cap, still cold in its layers. It was keeping records long before anyone thought to ask for them. The lab credit is yours.",
	"VANCE: Another core logged. OIRM has asked how long the book is. I have told them it is a canyon.",
	"VANCE: A gauge calibrated in the field, and in time for the window. The window will not thank you. I do.",
	"VANCE: Done early, and on the record. I had a red pen ready. I have put it away.",
	"KESTREL: Two. And you sold them nothing. I could learn from that.",
	"RICK: I checked both ponds. No fish.",
	"ROZ: So it is real. That is one thing off my list.",
	"TIBBY: That was the one! I am nearly sure that was the one.",
]


## The thanks that slice 960 made plainer, the same way.
const THANKS_BEFORE_960: Array[String] = [
	"LIN: I read it twice. Once standing, once seated in the greenhouse. I owe several apologies. Some have eight legs.",
	"OTTO: The gray box never raised its voice. It gave a number you could check, and you checked it.",
	"PRU: I left a little space between the numbers. Just enough to get a fingernail in. Thank you.",
	"CHET: The wind's gone. The hut is easy to find now. Come by eyeball!",
	"PIM: Again! Again tomorrow!",
	"NANA BEA: The cave went to sleep in the second verse. So did I. It's a good tune.",
	"PHILIPPA: We have agreed to disagree again next week.",
	"TIBBY: White and sleepy, every time now. Sorry about the weather!",
	"PRU: Asterisk is home. The fine print is finer than ever.",
	"FERRO: We measured a whole cave we can't see, by listening to it breathe. I still say good morning.",
	"BRAM: The west house has a key. There was a small debate over which side to put the door on.",
	"BRAM: The south house passed inspection. Even the doormat is level.",
	"BRAM: The far south lot is open to everyone. Even me.",
	"POSY: I told Gerald. He leaned a bit. I think that's yes.",
	"ROZ: Roz here. Found the old well in the ledger. They charged rent by the cheese.",
	"ROZ: Edda gets her wax back, every jar. She'd counted them. Of course she had.",
	"ROZ: That's real wax, and now it's got a real weight. Next we find out where it comes from.",
	"ROZ: First barrel weighed and paid for. That's not a puddle anymore. That's a business.",
	"RICK: Rick here. I sniffed the river. You're right. Coins.",
	"RICK: Every light is green and I don't know what green means any more.",
	"RICK: I timed the kettle with your stopwatch. It's slower than it says on the box.",
	"RICK: I put a note on the panel. It says CHECK ME.",
	"RICK: In equals out. I did the sum again to be sure, and then I just listened to it.",
	"CHET: You’ve got the notebook now. Mind the page with soup on it. It’s the soup page.",
	"BRAM: Keep the case another week, Doc. I don't weigh much I haven't already lifted.",
	"KESTREL: Every card behind this one measured, and the doubt counted against it, not for it. That is a line, not a lucky spider. I'll tell the other keepers.",
	"CHET: Thanks for not hanging up. They count those.",
	"KESTREL: Eight, and you kept the good ones in. Vance has moved his landing slot up an hour. He gave no reason. I wouldn't ask.",
	"ODALYS: I've put it on your wall: returned to spec, on behalf of the colony. It's for everybody who only wanted lunch, a lift or the right door.",
	"ODILE: The floats are out, on your number. The Commodore has inspected them and has notes.",
	"ODILE: The water's gone a shade less angry. I've changed the board. It took me eleven years to need to.",
	"ODILE: Reeds are up by the shore, and the water's amber today. I've asked the reeds to stay where they are.",
	"ODILE: Half's in, and the lake's gone turquoise. The Commodore is pretending not to look.",
	"ODILE: Fan's off and the water's back over the rock. The drum can eat like a normal drum again.",
	"ODILE: There's a lifeguard chair for the dome. Mind the ceiling.",
	"LIN: Entry received. In spec. It is the best line on the page.",
	"LIN: Traceable. Every link. I read the whole chain and enjoyed it more than I should admit.",
	"KESTREL: Reading is in. It holds. My name is still off it.",
	"KESTREL: Soil probe row is traceable. I can stand next to a number like that.",
	"KESTREL: Two digs. I asked for two. You would be surprised how rare that is.",
	"KESTREL: Rover repaired. Good. That is one less person on foot.",
	"BRAM: 400 meters. Two boots. Nothing for my parts tray. Grand.",
	"BRAM: Suit patched. A seam that stays shut is a rare thing out here.",
]


## The thanks that slices 1040 and 1043 made plainer, the same way.
const THANKS_BEFORE_1043: Array[String] = [
	"AUD-1T: *chime* Calibration received. This unit's gauge now reads true. Its fines will be correct. Please remain compliant.",
	"AUD-1T: *chime* The envelope is under your airlock again. The gauge is still uncalibrated. This unit is still waiting.",
	"POSY: I told Gerald. He leaned a bit. I think that means yes.",
	"RICK: What a fish.",
	"RICK: I wrote him down. One Old One, measured properly. Come and fish any time.",
	"RICK: He went by the pump house this morning. Slowly, like he owns it. The colony paid 2000 CR to have him back.",
	"BRAM: Scales disagree. Not mine, though.",
	"CHET: Fuel. Guess: 40 L. Then I measured it. I've put both in the notebook, so nobody feels left out.",
	"ODILE: We have five buoys and a raft now. They're for looking at.",
	"HESTER: I don't mind being wrong. I mind being early.",
	"HESTER: I’ve timed the disappointment. A personal best.",
	"HESTER: It sat in the middle. We’re having the cards framed.",
	"HESTER: We have seats for the next one. All of us together, or not at all.",
	"ORIN: Merritt filed the sheet and ordered no plates. \"Paint takes a while to dry on some people.\"",
	"BRAM: Ten percent off the next standard I sell you. I will not say it twice.",
]


## The thanks that slice 1046 made plainer, the same way.
const THANKS_BEFORE_1046: Array[String] = [
	"CHET: Well, it is back. Late, or without paperwork I can show anyone. I had to eyeball an excuse for the customer. Half the envelope is yours. We are square.",
	"OIRM: Two clean mornings on file. The master audit certificate is issued. Mars has a surface lab we can cross-examine without wincing.",
	"MASA: A field zero is a courtesy, not a calibration. Please file accordingly. - Desk 4, MASA",
	"MASA: Uplink is clean. Our telemetry thanks your tarantula. - Desk 4, MASA",
	"ODALYS: Returned to spec. I have filed it under good news. The folder was empty. Warmly, Dispatch.",
]


## The thanks that slice 1071 made plainer.
const THANKS_BEFORE_1071: Array[String] = [
	"MASA: Orientation filed. The lease still calls your rover 'self-orienting equipment'. - Desk 4, MASA",
]


## The thanks that still said tractor (slice 1286).
const THANKS_BEFORE_1286: Array[String] = [
	"ORIN: That should keep the dust off the encoder. Your tractor might hold a straighter line down the rows now. I still have a beacon to plant past that bend.",
]


func test_an_old_farm_does_not_replay_thanks_in_their_older_words() -> String:
	for signed: bool in [false, true]:
		for line: String in THANKS_BEFORE_800 + THANKS_BEFORE_953 + THANKS_BEFORE_954 + THANKS_BEFORE_960 + THANKS_BEFORE_1043 + THANKS_BEFORE_1046 + THANKS_BEFORE_1071 + THANKS_BEFORE_1286:
			var gs: GameStateScript = GameStateScript.new()
			for said: String in ["SYS: one", TransferCase.hers(PlayerText.clean(line)) if signed else PlayerText.clean(line), "OIRM: two"]:
				gs.post_phone(said)
			gs.phone_mark_shown(3)
			gs.phone_mark_shown(2)
			gs.phone_mark_shown(1)
			var replay: PackedStringArray = gs.phone_replay_lines(6)
			gs.free()
			if replay != PackedStringArray(["SYS: one", "OIRM: two"]):
				return "Replayed: %s" % [replay]
	return "" if not QuestEngine.is_old_notice("LIN: Your first audit is on file.") else "Lin did not say that."


func test_an_undelivered_new_farm_notice_is_shown_once() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var notice: String = _offer("first_water")
	gs.post_phone(notice)
	var first: PackedStringArray = gs.phone_replay_lines(6)
	var second: PackedStringArray = gs.phone_replay_lines(6)
	gs.free()
	return "" if first.has(notice) and not second.has(notice) else "An unheard offer must appear on the first HUD only."


## A dome or moon scene listens too, but only toasts: the phone has still not shown the line.
func test_a_toast_listener_does_not_make_a_notice_heard() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var toasts: Array[String] = []
	gs.phone_message.connect(func(text: String) -> void: toasts.append(text))
	var notice: String = "QUEST DONE: First Water. Reward: 25 CR."
	gs.post_phone(notice)
	var first: PackedStringArray = gs.phone_replay_lines(6)
	var second: PackedStringArray = gs.phone_replay_lines(6)
	gs.free()
	if toasts != [notice]:
		return "The listener hears the line: %s" % [toasts]
	return "" if first.has(notice) and not second.has(notice) else "A toast is not the phone log: the next HUD shows the notice once."


func test_more_unheard_notices_than_the_replay_count_are_all_shown() -> String:
	var gs: GameStateScript = GameStateScript.new()
	var hud: FieldPhoneHUD = _hud()
	var problem: String = ""
	var posted: PackedStringArray = PackedStringArray()
	for i: int in 10:
		posted.append("QUEST DONE: Quest %d. Reward: 25 CR." % i)
		gs.post_phone(posted[-1])
	var replay: PackedStringArray = gs.phone_replay_lines(6)
	hud.replay_log(replay)
	if replay != posted or hud._log_lines != posted:
		problem = "Every unheard line must be available in the first HUD: %s, %s" % [replay, hud._log_lines]
	_listen(gs, hud)
	gs.post_phone("QUEST DONE: A live notice. Reward: 25 CR.")
	if problem == "" and not gs.phone_replay_lines(6).is_empty():
		problem = "The backlog and live notice should both be heard."
	hud.free()
	gs.free()
	return problem


func test_the_first_farm_hud_shows_all_starter_offers() -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_speed: float = GameClock.seconds_per_day
	var saved_paused: bool = GameClock.paused
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	# The initialization sequence in SaveGame.start_new, before the first save.
	GameClock.elapsed_days = 0.0
	gs.new_farm()
	gs.begin_tractor_job()
	gs.update_quests()
	var hud: FieldPhoneHUD = _hud()
	hud.replay_log(gs.phone_replay_lines(6))
	var problem: String = ""
	for id: String in ["first_water", "read_the_probe"]:
		var title: String = str(_shipped(id)["title"])
		if _count(hud._log_lines, "New quest, %s." % title) != 1:
			problem = "The first HUD must show %s: %s" % [title, hud._log_lines]
			break
	if problem == "" and (gs.phone_log.size() < 4 or gs._phone_shown != gs.phone_count):
		problem = "The first HUD must drain a backlog larger than its usual replay budget."
	for line: String in gs.phone_replay_lines(6):
		if problem == "" and GameStateScript.is_quest_or_job_notice(line):
			problem = "A later HUD must not repeat a starter offer: %s" % line
	hud.free()
	gs.free()
	GameClock.elapsed_days = saved_day
	GameClock.seconds_per_day = saved_speed
	GameClock.paused = saved_paused
	return problem


func test_replay_does_not_reach_far_back_for_plain_lines() -> String:
	var gs: GameStateScript = GameStateScript.new()
	gs.post_phone("SYS: very old")
	for i: int in 12:
		gs.post_phone("QUEST DONE: Quest %d. Reward: 25 CR." % i)
	gs.post_phone("SYS: recent")
	for serial: int in range(1, gs.phone_count + 1):
		gs.phone_mark_shown(serial)
	var replay: PackedStringArray = gs.phone_replay_lines(6)
	gs.free()
	return "" if replay == PackedStringArray(["SYS: recent"]) else "Only the last 12 lines are looked at: %s" % [replay]


## After a load the log's notices stay quiet (the pinned row says the open step). A
## guest's later updates come through put_farm alone and stay unheard until a phone shows them.
func test_a_load_is_quiet_and_a_guest_update_is_not_lost() -> String:
	var saved_day: float = GameClock.elapsed_days
	var saved_speed: float = GameClock.seconds_per_day
	var saved_paused: bool = GameClock.paused
	var saved_open: bool = SaveGame.farm_open
	var saved_guest: bool = FarmCommands.guest
	var host: GameStateScript = GameStateScript.new()
	host.build_registry()
	host.set_world_seed(77)
	var notice: String = "QUEST DONE: First Water. Reward: 25 CR."
	host.update_quests()
	host.post_phone("SYS: before the save")
	host.post_phone(notice)
	var other: GameStateScript = GameStateScript.new()
	other.build_registry()
	var problem: String = other.farm_from_dict(host.farm_to_dict())
	var loaded: PackedStringArray = other.phone_replay_lines(6)
	if problem == "" and (loaded.has(notice) or not loaded.has("SYS: before the save")):
		problem = "A load replays plain lines, not notices: %s" % [loaded]
	if problem == "" and (QuestLog.of(host, host.local_player_id)[QuestLog.OPEN].is_empty() or QuestLog.of(other, other.local_player_id)[QuestLog.OPEN] != QuestLog.of(host, host.local_player_id)[QuestLog.OPEN]):
		problem = "The open quest objectives must survive a load."
	FarmCommands.guest = true
	if problem == "":
		problem = FarmSync.join(FarmSync.capture(host), other)
	other.local_player_id = "player_2"
	if problem == "" and QuestLog.of(other, other.local_player_id)[QuestLog.OPEN].is_empty():
		problem = "The guest must see active quest objectives after joining."
	# The host posts while this machine has no phone HUD open (a guest in the dome).
	other.phone_message.connect(func(_text: String) -> void: pass)
	var later: String = "QUEST DONE: Read the Probe. Reward: 25 CR."
	host.post_phone(later)
	if problem == "":
		problem = FarmSync.update(FarmSync.capture(host), other)
		var update: PackedStringArray = other.phone_replay_lines(6)
		if not update.has(later) or update.has(notice):
			problem = "A guest's next phone shows the notice it missed, once: %s" % [update]
	other.free()
	host.free()
	GameClock.elapsed_days = saved_day
	GameClock.seconds_per_day = saved_speed
	GameClock.paused = saved_paused
	SaveGame.farm_open = saved_open
	FarmCommands.guest = saved_guest
	return problem


func test_a_rebuilt_tunnel_hud_does_not_repost_notices() -> String:
	var scene: PackedScene = load("res://scenes/basalt_tunnels.tscn")
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var saved_log: Array[String] = GameState.phone_log.duplicate()
	var saved_count: int = GameState.phone_count
	var saved_shown: int = GameState._phone_shown
	var saved_ahead: Dictionary = GameState._phone_shown_ahead.duplicate()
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
	GameState._phone_shown = saved_shown
	GameState._phone_shown_ahead = saved_ahead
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
	gs.build_registry()
	gs.set_world_seed(77)
	var hud: FieldPhoneHUD = _hud()
	_listen(gs, hud)
	gs.tractor_job = GameStateScript.TRACTOR_JOB_FIT
	gs.walk_collectibles[GameStateScript.TRACTOR_PART_ID] = 1
	var at: Vector3 = gs.parked_rover_transform(GameStateScript.ROVER).origin
	# The real fit posts its line; then the farm logs what tractor_result_line makes of the result.
	var result: String = gs.tractor_fit(at.x, at.z)
	var own: String = str(farm.call(&"tractor_result_line", false, result))
	if own != "":
		hud.push_log(own)
	var fitted: int = _count(hud._log_lines, "Drive coupling fitted")
	var lines: String = str(hud._log_lines)
	var pickup: String = str(farm.call(&"tractor_result_line", true, ""))
	var refusal: String = str(farm.call(&"tractor_result_line", false, "Too far."))
	hud.free()
	gs.free()
	if result != "":
		return "The fit must succeed here: %s" % result
	if fitted != 1 or own != "":
		return "The fit is one line on the phone, not %d: %s" % [fitted, lines]
	if not pickup.begins_with("ROVER: Picked up") or refusal != "ROVER: Too far.":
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
	var problem: String = ""
	if _count(hud._log_lines, lift) != 1 or _count(hud._log_lines, spot) != 1:
		problem = "Each prompt once while it is fresh: %s" % [hud._log_lines]
	else:
		# Other lines are not rate-limited, apart from the old same-as-previous rule.
		hud.push_log("SYS: a")
		hud.push_log("SYS: b")
		hud.push_log("SYS: a")
		if _count(hud._log_lines, "SYS: a") != 2:
			problem = "A plain line may come back: %s" % [hud._log_lines]
	if problem == "":
		# Once the cooldown has run out the prompt may be said again, and stale marks are dropped.
		for line: String in [lift, spot]:
			hud._prompt_at[line] = Time.get_ticks_msec() - FieldPhoneHUD.PROMPT_COOLDOWN_MSEC - 1
		hud.push_log(lift)
		if _count(hud._log_lines, lift) != 2:
			problem = "After the cooldown the prompt is said again: %s" % [hud._log_lines]
		elif hud._prompt_at.size() != 1:
			problem = "Marks older than the cooldown are dropped: %s" % [hud._prompt_at]
	if problem == "" and FieldPhoneHUD.PROMPT_COOLDOWN_MSEC < 3000:
		problem = "The cooldown is several seconds."
	hud.free()
	return problem


func test_only_a_press_key_line_is_a_prompt() -> String:
	for line: String in ["LIFT: press E to ride it up.", "SENTINEL: in reach. Press A for the catch cup.", "Press [E] to get up."]:
		if not FieldPhoneHUD._is_prompt(line):
			return "A prompt: %s" % line
	for line: String in ["OIRM: compress the report before filing.", "SYS: tire pressure low", "SYS: LOS lost; uplink lag rising", "BRAM: the press is down today.", "SYS: do not suppress alarms"]:
		if FieldPhoneHUD._is_prompt(line):
			return "Not a prompt: %s" % line
	var hud: FieldPhoneHUD = _hud()
	hud.push_log("OIRM: compress the report before filing.")
	hud.push_log("SYS: other")
	hud.push_log("OIRM: compress the report before filing.")
	var twice: int = _count(hud._log_lines, "compress")
	hud.free()
	return "" if twice == 2 else "A line that only contains the letters is not rate-limited."


## Time passing is `_los_want_at` moving into the past by that many msec.
func _los_wait(hud: FieldPhoneHUD, msec: int) -> void:
	hud._los_want_at -= msec
	hud._commit_los()


func test_a_flapping_los_logs_nothing_and_a_held_loss_logs_once() -> String:
	var hud: FieldPhoneHUD = _hud()
	var hold: int = FieldPhoneHUD.LOS_HOLD_MSEC
	var problem: String = ""
	for i: int in 6:
		hud.note_los(i % 2 == 1)
		hud._commit_los()
	if _count(hud._log_lines, "SYS: LOS") != 0:
		problem = "A flap inside the hold time logs nothing: %s" % [hud._log_lines]
	if problem == "":
		# Lost for most of the hold, back for a moment, lost again: the hold starts over.
		hud.note_los(false)
		_los_wait(hud, hold - 500)
		hud.note_los(true)
		hud._commit_los()
		hud.note_los(false)
		_los_wait(hud, hold - 500)
		if _count(hud._log_lines, "SYS: LOS") != 0:
			problem = "A flap restarts the hold: %d msec of loss either side of it logs nothing: %s" % [hold - 500, hud._log_lines]
	if problem == "":
		# The same loss reported again each frame keeps the timer running.
		hud.note_los(false)
		_los_wait(hud, 501)
		hud._commit_los()
		if _count(hud._log_lines, "SYS: LOS lost") != 1:
			problem = "A loss that holds is logged once: %s" % [hud._log_lines]
	if problem == "":
		hud.note_los(true)
		_los_wait(hud, hold + 1)
		if _count(hud._log_lines, "SYS: LOS restored") != 1:
			problem = "Contact that holds is logged once: %s" % [hud._log_lines]
	hud.free()
	return problem


## Each state that holds is logged, however soon after the last: the log ends on the truth.
func test_los_lost_restored_lost_ends_on_lost() -> String:
	var hud: FieldPhoneHUD = _hud()
	for has_los: bool in [false, true, false]:
		hud.note_los(has_los)
		_los_wait(hud, FieldPhoneHUD.LOS_HOLD_MSEC + 1)
	var seen: PackedStringArray = PackedStringArray()
	for line: String in hud._log_lines:
		if line.begins_with("SYS: LOS"):
			seen.append(line.get_slice(";", 0))
	hud.free()
	return "" if seen == PackedStringArray(["SYS: LOS lost", "SYS: LOS restored", "SYS: LOS lost"]) else "Lost, restored, lost: %s" % [seen]


# --- 6. Long notices ---------------------------------------------------------------

func test_long_notices_are_readable_by_scrolling() -> String:
	var hud: FieldPhoneHUD = _hud()
	hud.set_page(FieldPhoneHUD.Page.COMMS, false)
	var notice: String = _offer("masa_as_found")
	var long: String = notice + " The reading was 4.5 kPa and Dr. Lin signed for it at the bench.".repeat(40)
	hud.push_log("SYS: short")
	hud.push_log(long)
	await _frames(4)
	var problem: String = ""
	var box: Control = hud._comms_list.get_child(0)
	var body: Label = box.find_children("*", "Label", true, false)[-1]
	if hud._log_label.text != long + "\nSYS: short" or hud._comms_list.get_child_count() != 2:
		problem = "Every notice must retain its full text."
	elif body.text == "" or not long.ends_with(body.text) or body.text.length() < long.length() - 40:
		problem = "The entry must hold the whole notice, not a part: %d of %d letters." % [body.text.length(), long.length()]
	elif body.clip_text or body.max_lines_visible != -1 or body.get_visible_line_count() != body.get_line_count():
		problem = "An entry must show every wrapped line."
	elif _log_limit(hud) <= 0:
		problem = "Long notices must be scrollable."
	else:
		hud._scroll_log_by(_log_limit(hud))
		await _frames(2)
		if box.get_global_rect().end.y > hud._page_scroll.get_global_rect().end.y + 1.0:
			problem = "Scrolled to the end, the last line of the notice must be on screen."
	hud.free()
	return problem


func test_a_push_does_not_move_a_reader_who_scrolled() -> String:
	var hud: FieldPhoneHUD = _hud()
	hud.set_page(FieldPhoneHUD.Page.COMMS, false)
	_fill_long_log(hud)
	await _frames()
	var problem: String = ""
	if hud._page_scroll.scroll_vertical != 0:
		problem = "Unscrolled, the newest line is on top."
	hud._page_scroll.scroll_vertical = 300
	await _frames(2)
	var held: int = hud._page_scroll.scroll_vertical
	var reading: Control = _reading(hud)
	var at: float = reading.global_position.y
	var newest: Control = hud._comms_list.get_child(0)
	var old_top: float = _top(hud, newest)
	hud.push_log("SYS: lands while reading. " + "A wrapped notice. ".repeat(10))
	hud.push_log("SYS: another line before layout settles")
	await _frames()
	var added: int = roundi(_top(hud, newest) - old_top)
	if problem == "" and (held <= 0 or added <= 0 or hud._page_scroll.scroll_vertical != held + added or absf(reading.global_position.y - at) > 1.0):
		problem = "New passages must shift the scroll by their rendered height: %d + %d, got %d, words moved %.1f." % [held, added, hud._page_scroll.scroll_vertical, reading.global_position.y - at]
	# A full rolling log drops its oldest message. That must not cancel the
	# downward shift of the passage still being read near the top.
	while hud._comms_entries.size() < FieldPhoneHUD.MAX_LOG_LINES:
		hud.push_log("SYS: fill %d" % hud._comms_entries.size())
	await _frames()
	hud._page_scroll.scroll_vertical = 60
	await _frames(2)
	reading = _reading(hud)
	at = reading.global_position.y
	var oldest: Node = hud._comms_list.get_child(-1)
	hud.push_log("SYS: full log receives a line")
	await _frames()
	if problem == "" and (is_instance_valid(oldest) or absf(reading.global_position.y - at) > 1.0 or hud._page_scroll.scroll_vertical <= 60):
		problem = "Evicting an older message must preserve the reader's passage: moved %.1f." % (reading.global_position.y - at)
	hud._page_scroll.scroll_vertical = 0
	hud.push_log("SYS: lands at the top")
	await _frames()
	if problem == "" and (hud._page_scroll.scroll_vertical != 0 or not hud._log_label.text.begins_with("SYS: lands at the top")):
		problem = "At the top the newest line is in view."
	hud.free()
	return problem


## A short screen: the page's window gives way, nothing runs off, and each page can be read to its end.
func test_the_phone_fits_a_short_viewport() -> String:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var problem: String = ""
	var was: float = GameSettings.text_size()
	# The game's logical height is always 1080 (720p is scaled to it); 860 is far shorter than it ever lays out.
	# Bigger text is a smaller screen in the game's units, so 1.25 is laid out in 1536 x 864.
	for size: float in [1.0, 1.25]:
		GameSettings.set_text_size(size)
		for full: int in [1080, 900, 860] if size == 1.0 else [1080]:
			var height: int = roundi(full / size)
			var width: int = roundi(1920.0 / size)
			var viewport := SubViewport.new()
			viewport.size = Vector2i(width, height)
			viewport.disable_3d = true
			tree.root.add_child(viewport)
			var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
			preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
			hud.set_credibility("TRUSTED, 40 % to ACCREDITED", "OIRM CONTRACT: On-time calibrations 3/5", "Lab bench certified, Tier 1 standards open")
			hud.show_jobs(PackedStringArray(["JOB-0003 Lin: a soil probe, due day 7, 100 CR", "JOB-0004 Dome: a hygrometer, due day 9, 80 CR"]), [
				{ "text": "Rover crew: a tire pressure gauge (pressure), 150 CR, 2 days", "disabled": false },
				{ "text": "Lin: a soil probe (moisture), 100 CR, 3 days", "disabled": false },
			], "", "A fourth job at lab level 28.")
			for i: int in FieldPhoneHUD.MAX_LOG_LINES:
				hud.push_log("SYS: dispatch line %d. " % i + "The reading was 4.5 kPa. ".repeat(4))
			for page: int in 3:
				hud.set_page(page as FieldPhoneHUD.Page, false)
				await _frames(10)
				var where: String = "page %d, %d px, text size %.2f" % [page, height, size]
				var bezel: Rect2 = (hud.get_node("Bezel") as Control).get_global_rect()
				var window: Rect2 = hud._page_scroll.get_global_rect()
				var stack: Control = hud._page_stack
				if problem != "":
					break
				if bezel.end.y > float(height) + 0.5 or bezel.end.x > width + 0.5 or bezel.position.x < 0.0 or bezel.position.y < 0.0:
					problem = "The phone runs off the screen (%s): %s." % [where, bezel]
				elif window.size.y < FieldPhoneHUD.scaled(FieldPhoneHUD.LOG_MIN_HEIGHT) or window.end.y > bezel.end.y:
					problem = "The page's window is too small to read (%s): %s." % [where, window]
				elif stack.get_global_rect().end.x > window.end.x + 0.5:
					problem = "The page is cut at the side (%s)." % where
				else:
					hud._page_scroll.scroll_vertical = _log_limit(hud)
					await _frames(2)
					if stack.get_global_rect().end.y > window.end.y + 1.0:
						problem = "The end of the page cannot be reached (%s): %.1f past %.1f." % [where, stack.get_global_rect().end.y, window.end.y]
			viewport.remove_child(hud)
			hud.free()
			tree.root.remove_child(viewport)
			viewport.free()
	GameSettings.set_text_size(was)
	return problem


# --- 7. Keyboard and pad scroll ------------------------------------------------

func _phone_view() -> Array:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.disable_3d = true
	(Engine.get_main_loop() as SceneTree).root.add_child(viewport)
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
	hud.set_page(FieldPhoneHUD.Page.COMMS, false)
	return [viewport, hud]


func _close_phone(viewport: SubViewport) -> void:
	var hud: Node = viewport.get_child(0)
	viewport.remove_child(hud)
	hud.free()
	(Engine.get_main_loop() as SceneTree).root.remove_child(viewport)
	viewport.free()


func _page_key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


func _log_page_step(hud: FieldPhoneHUD) -> int:
	var page: int = roundi(hud._log_scroll.get_v_scroll_bar().page)
	var line: int = maxi(hud._log_label.get_line_height(), 1)
	return maxi(page - line, 1)


func _log_limit(hud: FieldPhoneHUD) -> int:
	var bar := hud._log_scroll.get_v_scroll_bar()
	return maxi(roundi(bar.max_value - bar.page), 0)


func _fill_long_log(hud: FieldPhoneHUD) -> void:
	for i: int in 24:
		hud.push_log("SYS: line %d. " % i + "The reading was 4.5 kPa and Dr. Lin signed for it at the bench. ".repeat(8))


## Where an entry starts on the scrolled page.
func _top(hud: FieldPhoneHUD, entry: Control) -> float:
	return entry.global_position.y - hud._page_stack.global_position.y


## The entry at the top of the window: the words the reader is on.
func _reading(hud: FieldPhoneHUD) -> Control:
	for entry: Control in hud._comms_list.get_children():
		if entry.get_global_rect().end.y > hud._page_scroll.global_position.y:
			return entry
	return null


func _release_log_stick() -> void:
	if InputMap.has_action(&"phone_scroll_down"):
		Input.action_release(&"phone_scroll_down")
	if InputMap.has_action(&"phone_scroll_up"):
		Input.action_release(&"phone_scroll_up")


func _stick_y(value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_RIGHT_Y
	event.axis_value = value
	return event


## A full stick throw tells Controls the pad was used. Put that back, and let go
## of the stick and the page keys, so the next test starts from a resting pad.
func _rest_log_input(saved_device: int) -> void:
	var resting := _stick_y(0.0)
	Input.parse_input_event(resting)
	for code: Key in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var released := _page_key(code)
		released.pressed = false
		Input.parse_input_event(released)
	Input.flush_buffered_events()
	_release_log_stick()
	Controls.last_device = saved_device


func test_page_keys_scroll_the_log_by_a_page() -> String:
	var down := _page_key(KEY_PAGEDOWN)
	var up := _page_key(KEY_PAGEUP)
	if down.is_action(&"setpoint_down") or down.is_action(&"setpoint_up") or up.is_action(&"setpoint_down") or up.is_action(&"setpoint_up"):
		return "Page Up and Page Down must not reuse the set point."
	if not down.is_action(&"phone_scroll_down") or not up.is_action(&"phone_scroll_up"):
		return "Page Down and Page Up must scroll the dispatch log."
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	var problem: String = ""
	var step: int = _log_page_step(hud)
	var limit: int = _log_limit(hud)
	if step <= 1 or limit <= step:
		problem = "The log must be longer than one page: step %d, limit %d." % [step, limit]
	if problem == "":
		viewport.push_input(down)
		if not viewport.is_input_handled() or hud._log_scroll.scroll_vertical != step:
			problem = "Page Down must move one page minus a line and be handled: want %d, at %d, handled %s." % [step, hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	if problem == "":
		Input.parse_input_event(down)
		Input.flush_buffered_events()
		hud._process(0.1)
		if hud._log_scroll.scroll_vertical != step:
			problem = "Holding Page Down must not also scroll at the stick rate."
		var released := _page_key(KEY_PAGEDOWN)
		released.pressed = false
		Input.parse_input_event(released)
		Input.flush_buffered_events()
	if problem == "":
		viewport.push_input(up)
		if not viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
			problem = "Page Up must move back to the top: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	_close_phone(viewport)
	return problem


func test_a_rebound_log_key_moves_just_one_page() -> String:
	var bindings := preload("res://tests/test_key_bindings.gd").new()
	return await bindings._safely(func() -> String:
		var down := _page_key(KEY_DELETE)
		if bindings._give(&"phone_scroll_down", down) != "set":
			return "Could not bind Delete to scroll down."
		var opened: Array = _phone_view()
		var viewport := opened[0] as SubViewport
		var hud := opened[1] as FieldPhoneHUD
		_fill_long_log(hud)
		await _frames()
		var step: int = _log_page_step(hud)
		viewport.push_input(down)
		Input.parse_input_event(down)
		Input.flush_buffered_events()
		hud._process(0.1)
		var at: int = hud._log_scroll.scroll_vertical
		var released := _page_key(KEY_DELETE)
		released.pressed = false
		Input.parse_input_event(released)
		Input.flush_buffered_events()
		_close_phone(viewport)
		return "" if step > 0 and at == step else "Held Delete moved %d instead of one page (%d)." % [at, step])


func test_page_keys_clamp_at_the_ends() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	var down := _page_key(KEY_PAGEDOWN)
	var up := _page_key(KEY_PAGEUP)
	var problem: String = ""
	var guard: int = 0
	var last: int = -1
	while hud._log_scroll.scroll_vertical != last and guard < 200:
		last = hud._log_scroll.scroll_vertical
		viewport.push_input(down)
		guard += 1
	var limit: int = _log_limit(hud)
	if last <= 0 or hud._log_scroll.scroll_vertical != limit:
		problem = "Page Down must reach the end of the log: at %d of %d after %d presses." % [hud._log_scroll.scroll_vertical, limit, guard]
	if problem == "":
		viewport.push_input(down)
		if hud._log_scroll.scroll_vertical != limit:
			problem = "Page Down must stop at the end: %d then %d." % [limit, hud._log_scroll.scroll_vertical]
	guard = 0
	last = -1
	while problem == "" and hud._log_scroll.scroll_vertical != last and guard < 200:
		last = hud._log_scroll.scroll_vertical
		viewport.push_input(up)
		guard += 1
	if problem == "" and hud._log_scroll.scroll_vertical != 0:
		problem = "Page Up must reach the top, at %d after %d presses." % [hud._log_scroll.scroll_vertical, guard]
	if problem == "":
		viewport.push_input(up)
		if hud._log_scroll.scroll_vertical != 0:
			problem = "Page Up must stay at the top."
	_close_phone(viewport)
	return problem


func test_a_page_key_does_nothing_when_the_log_fits() -> String:
	if not InputMap.has_action(&"phone_scroll_down"):
		return "phone_scroll_down is missing."
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	hud.push_log("SYS: short")
	await _frames()
	var saved_device: int = Controls.last_device
	var problem: String = ""
	if _log_limit(hud) != 0:
		problem = "This notice must fit on the card."
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		if viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
			problem = "A log that fits must ignore Page Down: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	if problem == "":
		viewport.push_input(_stick_y(1.0))
		if viewport.is_input_handled():
			problem = "A log that fits must not take the right stick."
		Input.parse_input_event(_stick_y(1.0))
		Input.flush_buffered_events()
		hud._process(0.1)
		if hud._log_scroll.scroll_vertical != 0:
			problem = "A log that fits must ignore a held stick: at %d." % hud._log_scroll.scroll_vertical
	# The same key still scrolls once the log is taller than the card.
	if problem == "":
		_rest_log_input(saved_device)
		_fill_long_log(hud)
		await _frames()
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		if not viewport.is_input_handled() or hud._log_scroll.scroll_vertical <= 0:
			problem = "Once the log overflows, Page Down must scroll it: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	_rest_log_input(saved_device)
	_close_phone(viewport)
	return problem


## The skills list scrolls on the same stick, so the log stands down under a panel.
## The set point stays on the shoulders: the phone must not take that button either.
func test_the_log_does_not_scroll_under_an_open_panel() -> String:
	var saved_device: int = Controls.last_device
	var stick := _stick_y(1.0)
	if stick.is_action(&"setpoint_down") or stick.is_action(&"setpoint_up"):
		return "The right stick must not move the set point."
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	var panel := Control.new()
	panel.add_to_group(QuestsUI.MODAL_GROUP)
	viewport.add_child(panel)
	var problem: String = ""
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	if viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
		problem = "Under an open panel Page Down must not scroll the log: at %d." % hud._log_scroll.scroll_vertical
	if problem == "":
		viewport.push_input(stick)
		if viewport.is_input_handled():
			problem = "Under an open panel the right stick must not be taken by the log."
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		hud._process(0.1)
		if hud._log_scroll.scroll_vertical != 0:
			problem = "Under an open panel a held stick must not scroll the log: at %d." % hud._log_scroll.scroll_vertical
	if problem == "":
		var shoulder := InputEventJoypadButton.new()
		shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER
		shoulder.pressed = true
		if not shoulder.is_action(&"setpoint_down"):
			problem = "LB must still be the set point down."
		viewport.push_input(shoulder)
		if problem == "" and viewport.is_input_handled():
			problem = "The phone must not take the set point while a panel is open."
	_rest_log_input(saved_device)
	panel.hide()
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		if hud._log_scroll.scroll_vertical <= 0:
			problem = "With the panel closed Page Down must scroll the log again."
	viewport.remove_child(panel)
	panel.free()
	_close_phone(viewport)
	return problem


func test_a_key_scroll_keeps_the_readers_place_through_a_burst() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	for i: int in FieldPhoneHUD.MAX_LOG_LINES - 24:
		hud.push_log("SYS: older line %d" % i)
	_fill_long_log(hud)
	await _frames()
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	await _frames(2)
	var problem: String = ""
	var held: int = hud._log_scroll.scroll_vertical
	var limit: int = _log_limit(hud)
	if held <= 0 or held >= limit:
		problem = "Page Down must leave the reader part way down the log: at %d of %d." % [held, limit]
	var newest: Control = hud._comms_list.get_child(0)
	var old_top: float = _top(hud, newest)
	if problem == "":
		var first: String = "SYS: lands while reading. " + "A wrapped notice. ".repeat(10)
		var second: String = "SYS: another line before layout settles"
		hud.push_log(first)
		hud.push_log(second)
		await _frames()
		var added: int = roundi(_top(hud, newest) - old_top)
		if added <= 0 or hud._log_scroll.scroll_vertical != held + added:
			problem = "A burst after Page Down must keep the reader's place: %d + %d, got %d." % [held, added, hud._log_scroll.scroll_vertical]
	_close_phone(viewport)
	return problem


func test_the_right_stick_scrolls_the_log_while_held() -> String:
	if not InputMap.has_action(&"phone_scroll_down") or not InputMap.has_action(&"phone_scroll_up"):
		return "The log scroll actions are missing."
	var saved_device: int = Controls.last_device
	var down := InputEventJoypadMotion.new()
	down.axis = JOY_AXIS_RIGHT_Y
	down.axis_value = 1.0
	var up := InputEventJoypadMotion.new()
	up.axis = JOY_AXIS_RIGHT_Y
	up.axis_value = -1.0
	var left := InputEventJoypadMotion.new()
	left.axis = JOY_AXIS_LEFT_Y
	left.axis_value = 1.0
	# Without exact_match a stick event matches both ends of its axis, so ask for the sign.
	if not down.is_action(&"phone_scroll_down", true) or down.is_action(&"phone_scroll_up", true):
		return "Right stick down must be phone_scroll_down."
	if not up.is_action(&"phone_scroll_up", true) or up.is_action(&"phone_scroll_down", true):
		return "Right stick up must be phone_scroll_up."
	if left.is_action(&"phone_scroll_down") or left.is_action(&"phone_scroll_up"):
		return "The left stick must keep driving, not scroll the log."
	var zone: float = InputMap.action_get_deadzone(&"phone_scroll_down")
	if zone < 0.2 - 0.001:
		_rest_log_input(saved_device)
		return "The log stick needs a deadzone, got %s." % zone
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	hud.set_process(false)
	var problem: String = ""
	viewport.push_input(down)
	if not viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
		problem = "Right stick motion must be handled and wait for the process tick."
	var nudge: float = zone * 0.5
	# A real stick event: Input.action_press would skip the action's deadzone.
	var resting := InputEventJoypadMotion.new()
	resting.axis = JOY_AXIS_RIGHT_Y
	resting.axis_value = nudge
	Input.parse_input_event(resting)
	Input.flush_buffered_events()
	var stayed: int = hud._log_scroll.scroll_vertical
	hud._process(1.0)
	if problem == "" and hud._log_scroll.scroll_vertical != stayed:
		problem = "Inside the deadzone the stick must not scroll: at %d." % hud._log_scroll.scroll_vertical
	resting = InputEventJoypadMotion.new()
	resting.axis = JOY_AXIS_RIGHT_Y
	resting.axis_value = 0.0
	Input.parse_input_event(resting)
	Input.flush_buffered_events()
	hud._process(0.016)
	if problem == "":
		Input.parse_input_event(down)
		Input.flush_buffered_events()
		var slice: float = 0.4 / FieldPhoneHUD.LOG_STICK_SPEED
		var steps: int = 0
		var before: int = hud._log_scroll.scroll_vertical
		while hud._log_scroll.scroll_vertical == before and steps < 8:
			hud._process(slice)
			steps += 1
		if steps < 2 or hud._log_scroll.scroll_vertical != before + 1:
			problem = "A light push must add up one pixel at a time, not jitter: %d steps, at %d." % [steps, hud._log_scroll.scroll_vertical]
	if problem == "":
		var at: int = hud._log_scroll.scroll_vertical
		hud._process(30.0 / FieldPhoneHUD.LOG_STICK_SPEED)
		var moved: int = hud._log_scroll.scroll_vertical - at
		if moved < 28 or moved > 32:
			problem = "The stick must scroll with how long it is held: moved %d." % moved
	if problem == "":
		Input.parse_input_event(resting.duplicate())
		Input.flush_buffered_events()
		hud._process(0.016)
		Input.parse_input_event(up)
		Input.flush_buffered_events()
		var from: int = hud._log_scroll.scroll_vertical
		hud._process(30.0 / FieldPhoneHUD.LOG_STICK_SPEED)
		var back: int = from - hud._log_scroll.scroll_vertical
		if back < 28 or back > 32:
			problem = "Right stick up must scroll back up: moved %d." % back
	Input.parse_input_event(resting.duplicate())
	Input.flush_buffered_events()
	_rest_log_input(saved_device)
	_close_phone(opened[0] as SubViewport)
	return problem


## Page Up, Page Down and right-stick Y. Godot's own text and scroll actions already
## use the page keys. A focused field takes those in the GUI, before the log's
## _unhandled_input. Any other action, and any use of right-stick Y, is a conflict.
func test_only_the_log_uses_the_page_keys_and_the_right_stick() -> String:
	var builtins: Array[StringName] = [&"ui_page_up", &"ui_page_down", &"ui_text_caret_page_up", &"ui_text_caret_page_down"]
	var shared: PackedStringArray = []
	for action: StringName in InputMap.get_actions():
		for event: InputEvent in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key != null and not (action in builtins):
				var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
				if code == KEY_PAGEUP and action != &"phone_scroll_up":
					shared.append("%s uses PageUp" % action)
				elif code == KEY_PAGEDOWN and action != &"phone_scroll_down":
					shared.append("%s uses PageDown" % action)
			var motion := event as InputEventJoypadMotion
			if motion != null and motion.axis == JOY_AXIS_RIGHT_Y:
				var stick_up: bool = motion.axis_value < 0.0
				var owner: StringName = &"phone_scroll_up" if stick_up else &"phone_scroll_down"
				if action != owner:
					shared.append("%s uses right stick %s" % [action, "up" if stick_up else "down"])
	return "" if shared.is_empty() else "Another action shares the log scroll: %s." % ", ".join(shared)


func test_a_hidden_phone_leaves_the_log_keys_and_the_stick() -> String:
	var saved_device: int = Controls.last_device
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	var problem: String = ""
	if _log_limit(hud) <= 0:
		problem = "The hidden-phone check needs a log that overflows."
	hud.hide()
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		if viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
			problem = "A hidden phone must ignore Page Down: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEUP))
		if viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
			problem = "A hidden phone must ignore Page Up: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	if problem == "":
		viewport.push_input(_stick_y(1.0))
		if viewport.is_input_handled():
			problem = "A hidden phone must not take the right stick."
		Input.parse_input_event(_stick_y(1.0))
		Input.flush_buffered_events()
		hud._process(0.1)
		if problem == "" and hud._log_scroll.scroll_vertical != 0:
			problem = "A hidden phone must ignore a held stick: at %d." % hud._log_scroll.scroll_vertical
	_rest_log_input(saved_device)
	_close_phone(viewport)
	return problem


func test_a_sub_pixel_overflow_is_not_scrollable() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	hud.push_log("SYS: short")
	await _frames()
	var bar := hud._log_scroll.get_v_scroll_bar()
	bar.max_value = bar.page + 0.4
	var problem: String = ""
	if _log_limit(hud) != 0:
		problem = "Less than half a pixel of overflow must not scroll: limit %d." % _log_limit(hud)
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		if viewport.is_input_handled() or hud._log_scroll.scroll_vertical != 0:
			problem = "A sub-pixel overflow must ignore Page Down: at %d, handled %s." % [hud._log_scroll.scroll_vertical, viewport.is_input_handled()]
	if problem == "":
		viewport.push_input(_stick_y(1.0))
		if viewport.is_input_handled():
			problem = "A sub-pixel overflow must not take the right stick."
	if problem == "":
		hud._scroll_log_by(8)
		if hud._log_scroll.scroll_vertical != 0:
			problem = "A sub-pixel overflow must not move: at %d." % hud._log_scroll.scroll_vertical
	_close_phone(viewport)
	return problem


func test_page_key_echo_repeats_the_page() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	var step: int = _log_page_step(hud)
	var problem: String = ""
	if step <= 1 or _log_limit(hud) < step * 2:
		problem = "Echo needs two pages of log: step %d, limit %d." % [step, _log_limit(hud)]
	if problem == "":
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		var echo := _page_key(KEY_PAGEDOWN)
		echo.echo = true
		viewport.push_input(echo)
		if hud._log_scroll.scroll_vertical != step * 2:
			problem = "Holding Page Down must repeat a page: want %d, at %d." % [step * 2, hud._log_scroll.scroll_vertical]
	if problem == "":
		var echo_up := _page_key(KEY_PAGEUP)
		echo_up.echo = true
		viewport.push_input(echo_up)
		if hud._log_scroll.scroll_vertical != step:
			problem = "Holding Page Up must repeat a page: want %d, at %d." % [step, hud._log_scroll.scroll_vertical]
	_close_phone(viewport)
	return problem


func test_a_held_page_key_keeps_the_stick_still() -> String:
	var saved_device: int = Controls.last_device
	var opened: Array = _phone_view()
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	hud.set_process(false)
	var problem: String = ""
	Input.parse_input_event(_stick_y(1.0))
	Input.flush_buffered_events()
	for code: Key in [KEY_PAGEDOWN, KEY_PAGEUP]:
		if problem != "":
			break
		Input.parse_input_event(_page_key(code))
		Input.flush_buffered_events()
		var at: int = hud._log_scroll.scroll_vertical
		hud._process(0.1)
		if hud._log_scroll.scroll_vertical != at:
			var name: String = "Page Down" if code == KEY_PAGEDOWN else "Page Up"
			problem = "While %s is held the stick must wait: %d to %d." % [name, at, hud._log_scroll.scroll_vertical]
		var released := _page_key(code)
		released.pressed = false
		Input.parse_input_event(released)
		Input.flush_buffered_events()
	if problem == "":
		var at: int = hud._log_scroll.scroll_vertical
		hud._process(30.0 / FieldPhoneHUD.LOG_STICK_SPEED)
		var moved: int = hud._log_scroll.scroll_vertical - at
		if moved < 28 or moved > 32:
			problem = "After the page key is up the stick must scroll: moved %d." % moved
	_rest_log_input(saved_device)
	_close_phone(opened[0] as SubViewport)
	return problem


func test_the_stick_scales_above_the_deadzone() -> String:
	var saved_device: int = Controls.last_device
	var zone: float = InputMap.action_get_deadzone(&"phone_scroll_down")
	var opened: Array = _phone_view()
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	hud.set_process(false)
	var half_throw: float = zone + (1.0 - zone) * 0.5
	Input.parse_input_event(_stick_y(half_throw))
	Input.flush_buffered_events()
	hud._process(30.0 / FieldPhoneHUD.LOG_STICK_SPEED)
	var half_moved: int = hud._log_scroll.scroll_vertical
	var problem: String = ""
	if half_moved < 14 or half_moved > 16:
		problem = "Halfway from the deadzone to full must be half speed: moved %d." % half_moved
	if problem == "":
		Input.parse_input_event(_stick_y(0.0))
		Input.flush_buffered_events()
		hud._process(0.016)
		Input.parse_input_event(_stick_y(1.0))
		Input.flush_buffered_events()
		var at: int = hud._log_scroll.scroll_vertical
		hud._process(30.0 / FieldPhoneHUD.LOG_STICK_SPEED)
		var full_moved: int = hud._log_scroll.scroll_vertical - at
		if full_moved < 28 or full_moved > 32 or full_moved < half_moved + 12:
			problem = "A full throw must be about twice the half throw: half %d, full %d." % [half_moved, full_moved]
	_rest_log_input(saved_device)
	_close_phone(opened[0] as SubViewport)
	return problem


func test_a_stick_scroll_during_a_burst_keeps_the_place() -> String:
	var saved_device: int = Controls.last_device
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	await _frames()
	var held: int = hud._log_scroll.scroll_vertical
	var problem: String = ""
	if held <= 0 or held >= _log_limit(hud):
		problem = "The stick burst needs the reader part way down: at %d of %d." % [held, _log_limit(hud)]
	var newest: Control = hud._comms_list.get_child(0)
	var old_top: float = _top(hud, newest)
	var line: String = "SYS: lands while the stick is held. " + "A wrapped notice. ".repeat(8)
	var next_line: String = "SYS: another notice follows."
	var stick_moved: int = 0
	if problem == "":
		hud.push_log(line)
		if not hud._place_held:
			problem = "A new line while scrolled must keep a place."
		else:
			Input.parse_input_event(_stick_y(1.0))
			Input.flush_buffered_events()
			var before: int = hud._log_scroll.scroll_vertical
			hud._process(40.0 / FieldPhoneHUD.LOG_STICK_SPEED)
			stick_moved = hud._log_scroll.scroll_vertical - before
			if stick_moved < 38 or stick_moved > 42:
				problem = "The stick must move while a line is landing: moved %d." % stick_moved
			elif hud._place_kept != held + stick_moved:
				problem = "That move must join the kept place: want %d, kept %d." % [held + stick_moved, hud._place_kept]
		hud.push_log(next_line)
	# Let go before the frames, or the stick keeps moving after the place is restored.
	_rest_log_input(saved_device)
	await _frames()
	if problem == "":
		var added: int = roundi(_top(hud, newest) - old_top)
		if added <= 0 or hud._log_scroll.scroll_vertical != held + stick_moved + added:
			problem = "A burst during a stick scroll must keep both: %d + %d + %d, got %d." % [held, stick_moved, added, hud._log_scroll.scroll_vertical]
	_close_phone(viewport)
	return problem


func test_a_key_scroll_during_a_burst_keeps_the_place() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	await _frames()
	var held: int = hud._log_scroll.scroll_vertical
	var step: int = _log_page_step(hud)
	var problem: String = ""
	if held <= 0 or held + step >= _log_limit(hud):
		problem = "The key burst needs room for another page: at %d, step %d, limit %d." % [held, step, _log_limit(hud)]
	var newest: Control = hud._comms_list.get_child(0)
	var old_top: float = _top(hud, newest)
	var line: String = "SYS: lands while paging. " + "A wrapped notice. ".repeat(8)
	var key_moved: int = 0
	if problem == "":
		hud.push_log(line)
		viewport.push_input(_page_key(KEY_PAGEDOWN))
		key_moved = hud._log_scroll.scroll_vertical - held
		if key_moved != step:
			problem = "Page Down during a burst must still move a page: want %d, moved %d." % [step, key_moved]
		elif hud._place_kept != held + key_moved:
			problem = "That page must join the kept place: want %d, kept %d." % [held + key_moved, hud._place_kept]
	await _frames()
	if problem == "":
		var added: int = roundi(_top(hud, newest) - old_top)
		if added <= 0 or hud._log_scroll.scroll_vertical != held + key_moved + added:
			problem = "A page during a burst must keep both: %d + %d + %d, got %d." % [held, key_moved, added, hud._log_scroll.scroll_vertical]
	_close_phone(viewport)
	return problem


func test_returning_to_the_top_cancels_a_pending_log_anchor() -> String:
	var opened: Array = _phone_view()
	var viewport := opened[0] as SubViewport
	var hud := opened[1] as FieldPhoneHUD
	_fill_long_log(hud)
	await _frames()
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	hud.push_log("SYS: a new notice at the top. " + "A wrapped notice. ".repeat(8))
	viewport.push_input(_page_key(KEY_PAGEUP))
	var problem: String = ""
	if hud._log_scroll.scroll_vertical != 0 or hud._place_held:
		problem = "Returning to the newest line must cancel the previous place."
	viewport.push_input(_page_key(KEY_PAGEDOWN))
	var at: int = hud._log_scroll.scroll_vertical
	await _frames()
	if problem == "" and (at <= 0 or hud._log_scroll.scroll_vertical != at):
		problem = "Scrolling down again must keep the new place: %d, got %d." % [at, hud._log_scroll.scroll_vertical]
	_close_phone(viewport)
	return problem
