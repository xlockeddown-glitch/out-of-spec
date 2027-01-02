extends RefCounted
## What people said on the phone, kept to read again (Letters, MessagesUI), and the room a grown farm's
## phone has for its log.

const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const FarmSyncTest: GDScript = preload("res://tests/test_farm_sync.gd")
const TextSizeTest: GDScript = preload("res://tests/test_text_size.gd")
const HudScene: PackedScene = preload("res://ui/field_phone_hud.tscn")
const LOGICAL := Vector2(1920, 1080)

## Lines as the phone has them -> who said them.
const SAID: Dictionary = {
	"MARIT: New quest, The bait tank. Go.": "Marit",
	"RAVI: New quest, Is it getting wider? Go.": "Ravi",
	"DELPHINE: New quest, Two of these are the same. Go.": "Delphine",
	"RICK: Two fish, and both of them cross about it.": "Rick",
	"ROZ: Dig me three holes. Today's ask: Dig new ground three times.": "Roz",
	"ROZ TANDY: That was a survey pin?": "Roz",
	"BRAM: New quest, Terracotta Knee. Wrap the steering encoder.": "Bram",
	"BRAM: Treads are on. Steering drift per meter is down 50 %. Don't till any boulders.": "Bram",
	"LIN: I will cover the Dust Turnip seed. I will take up to 9 CR from the sale of that crop.": "Lin",
	"VANCE: Compliant. Repeat offenses cleared. I may keep a copy of this page.": "Vance",
	"MANAGER: Caught it before Vance got in: Hygrometer. One-time favor. Don't make it a habit.": "Manager",
	"DAY 61  [Audit Division] Encoder error logged. Warmly, Dispatch.": "Dispatch",
	"[Odalys Brandt, BNH Dispatch] Lab level 99. I am sending down my good mug. Warmly, Dispatch.": "Odalys",
	"[BNH Dispatch (automated)] The Long Recal is open again. Regards, Dispatch (automated).": "Dispatch",
	"O.: Leave one overdue instrument on the night bench.": "Odalys",
	"Dr. Overton: \"Inspector Vance has two noses now.\"": "Dr. Overton",
	"Roz: “My marmalade is on a DOOR?”": "Roz",
	"OIRM: New quest, Core for the Lab. Bring one core.": "OIRM",
	"COLONY WORKS: The west river is running again.": "Colony Works",
}
const NOT_SAID: Array[String] = [
	"LIN: Bought 4 gifts for 103 CR. Egg 13 CR each.",
	"Sold 1 Tray Greens for 2 CR. Trader pays 2 CR for one.",
	"Trust +10: clean audit",
	"JOB BOARD: 4 new calibration jobs from the domes and rover crews. Accept one on the phone.",
	"JOB-0022 done for Odalys Brandt: 90 CR, on time and traceable. Trust +2: job done.",
	"ROBOT: Trellis TR-1 trimmed the irrigation set point of 2 plots by its own soil probe.",
	"QUEST Two from the River: 1 of 2. Catch two fish in the West River.",
	"QUEST DONE: Two from the River. Reward: 40 CR.",
	"XP CERTIFICATE: 25 XP in a skill of your choice.",
	"FORECAST: dust tomorrow.",
	"OIRM: Ice core loaded on the drop pod. Fee 50 CR. Certified return on the day 65 pod.",
	"AUD-1T: This unit is leaving now. Please remain compliant while we are away.",
	"BRAM: Your wheel nuts are due a re-torque. Bring the rover by my bay when you pass.",
	"BRAM: Bulk fuel order logged (100 L for 60 CR). Delivery arrives tomorrow morning.",
	"BRAM: Delivered 100 L to the farm fuel tank.",
	"BRAM: One FM-3 field meter, still in the crate. Certificate OIRM-0002 from OIRM, good to day 60.",
	"Curlyhair Tarantula: Eight feet, one friend.",
	"The pump stopped. The tank scale reads 400 kg.",
	"Chain: Dose badge <- Dose source (OIRM-0007, day 58)",
	"[Odalys Brandt, BNH Dispatch] The tunnels close at 02:00. Get back to the tunnel mouth before then, or a crew has to carry you out. That costs 50 CR and a third of the ore you mined here. Warmly, Dispatch.",
	"DAY TRIP: booked.",
	"",
]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 4) -> void:
	for i: int in count:
		await _tree().process_frame


func _state() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(424242)
	return gs


func _row(day: int, who: String, text: String, owner: String = "") -> Dictionary:
	return { "day": day, "who": who, "text": text, "owner": owner }


# --- What is kept -----------------------------------------------------------------------

func test_what_people_say_is_kept_and_what_machines_say_is_not() -> String:
	var gs: GameStateScript = _state()
	var problems: PackedStringArray = []
	for line: String in SAID:
		gs.letters.clear()
		gs.post_phone(line)
		if gs.letters.size() != 1 or gs.letters[0]["who"] != SAID[line] or gs.letters[0]["day"] != GameClock.get_day_index():
			problems.append("'%s' was kept as %s." % [line, gs.letters])
		elif gs.phone_log[-1] != line or not line.ends_with(gs.letters[0]["text"]):
			problems.append("'%s' was changed." % line)
	gs.letters.clear()
	for line: String in NOT_SAID:
		gs.post_phone(line)
	if not gs.letters.is_empty():
		problems.append("A machine's line was kept: %s" % [gs.letters])
	if gs.phone_count != SAID.size() + NOT_SAID.size():
		problems.append("The log counts every line, as before.")
	gs.free()
	return "\n".join(problems)


## Every receipt that Dispatch signs, filled in as the game does.
func test_dispatchs_own_receipts_are_not_kept() -> String:
	var problems: PackedStringArray = []
	var seen: int = 0
	for block: String in Letters.SIGNED_RECEIPTS:
		var texts: Dictionary = DataManager.get_value(&"economy", block, {})
		for key: String in texts:
			if texts[key] is String and (texts[key] as String).begins_with("[Odalys"):
				seen += 1
				if Letters.read((texts[key] as String).replace("%s", "seven of 9"))[0] != "":
					problems.append("%s/%s was kept." % [block, key])
	return "\n".join(problems) if seen >= 8 else "Only %d receipts were found." % seen


func test_every_quest_giver_is_known() -> String:
	var problems: PackedStringArray = []
	for quest: Dictionary in QuestEngine.quests():
		# Slice 835: a first find is never offered by anyone. The phone notes it itself.
		if quest.get("kind") == "first":
			var gs: GameStateScript = _state()
			QuestEngine.first_notice(gs, "", quest, false)
			QuestEngine.first_notice(gs, "", quest, true)
			if quest["giver"] != "field_phone" or gs.phone_log.size() != 2:
				problems.append("%s: a first find from %s, %d lines." % [quest["title"], quest["giver"], gs.phone_log.size()])
			for row: Variant in gs.phone_log:
				if not str(row).begins_with("NEW THINGS: "):
					problems.append("%s: its notice is %s" % [quest["title"], row])
			gs.free()
			continue
		var line: String = QuestEngine.new_quest_line(QuestEngine.giver_name(quest), str(quest["title"]), "", "Go.")
		if Letters.read(line)[0] == "":
			problems.append("%s's offers are not kept: %s" % [quest["giver"], line])
	return "\n".join(problems)


func test_the_newest_eighty_are_kept() -> String:
	var gs: GameStateScript = _state()
	for i: int in Letters.MOST + 1:
		gs.post_phone("RICK: Fish %d." % i)
	var problem: String = ""
	if gs.letters.size() != Letters.MOST or gs.letters[0]["text"] != "Fish 1." or gs.letters[-1]["text"] != "Fish %d." % Letters.MOST:
		problem = "%d rows, from '%s' to '%s'." % [gs.letters.size(), gs.letters[0]["text"], gs.letters[-1]["text"]]
	gs.free()
	return problem


# --- Whose they are ---------------------------------------------------------------------

func test_a_personal_line_is_its_owners() -> String:
	var gs: GameStateScript = _state()
	var posted: Dictionary = {}
	QuestEngine._post_phone(gs, "RICK: For everybody.", posted, "")
	QuestEngine._post_phone(gs, "ROZ: Only yours.", posted, "player_2")
	QuestEngine._post_phone(gs, "ORIN: The same ask.", posted, "player_1")
	QuestEngine._post_phone(gs, "ORIN: The same ask.", posted, "player_2")
	var read: Callable = func(player: String) -> Array:
		return Letters.of(gs, player).map(func(row: Dictionary) -> String: return row["text"])
	var problem: String = ""
	if read.call("player_1") != ["The same ask.", "For everybody."]:
		problem = "The host reads %s." % [read.call("player_1")]
	elif read.call("player_2") != ["The same ask.", "Only yours.", "For everybody."]:
		problem = "The guest reads %s." % [read.call("player_2")]
	elif gs.phone_log.count("ORIN: The same ask.") != 1:
		problem = "The phone still says the same ask once."
	gs.free()
	return problem


func test_a_guest_has_the_hosts_list_and_writes_none() -> String:
	return FarmSyncTest.new()._as_guest(func(host: GameStateScript, guest: GameStateScript, _bytes: PackedByteArray) -> String:
		# One machine plays both here: it is the host's while the host's phone says something.
		var says: Callable = func(line: String) -> void:
			FarmCommands.guest = false
			host.post_phone(line)
			FarmCommands.guest = true
		says.call("RICK: Before you came.")
		var problem: String = FarmSync.join(FarmSync.capture(host), guest)
		var heard: Array = []
		guest.letters_changed.connect(func() -> void: heard.append(guest.letters.size()))
		says.call("ROBOT: A machine's line.")
		problem += FarmSync.update(FarmSync.capture(host), guest)
		if problem == "" and not heard.is_empty():
			return "A machine's line changes nothing on the page."
		says.call("ROZ: While you are here.")
		problem += FarmSync.update(FarmSync.capture(host), guest)
		if problem != "":
			return problem
		if guest.letters != host.letters or guest.letters[-1]["text"] != "While you are here." or heard != [host.letters.size()]:
			return "The guest holds %s and heard %s." % [guest.letters, heard]
		return "A guest wrote in the list." if Letters.keep(guest, "ROZ: Mine.") else "")


# --- Saves ------------------------------------------------------------------------------

func test_a_save_keeps_them_and_an_old_one_gets_what_its_log_holds() -> String:
	var gs: GameStateScript = _state()
	gs.post_phone("RICK: Yesterday's.")
	gs.post_phone("DAY 12  [HR & Morale] Smile. Warmly, Dispatch.")
	gs.post_phone("ROBOT: Watered.")
	gs.post_phone("[Odalys Brandt, BNH Dispatch] The sitter booking is cancelled for day 13. 40 CR is back in the shared wallet. Warmly, Dispatch.")
	gs.post_phone("ROZ: Today's.")
	var data: Dictionary = gs.farm_to_dict()
	var again: GameStateScript = _state()
	var problem: String = again.farm_from_dict(data)
	if problem == "" and again.letters != gs.letters:
		problem = "Loaded: %s" % [again.letters]
	data.erase("letters")
	var old: GameStateScript = _state()
	old.post_phone("VANCE: Another farm's.")
	if problem == "":
		problem = old.farm_from_dict(data)
	var wanted: Array[Dictionary] = [_row(Letters.EARLIER, "Rick", "Yesterday's."), _row(12, "Dispatch", "[HR & Morale] Smile. Warmly, Dispatch."), _row(12, "Roz", "Today's.")]
	if problem == "" and old.letters != wanted:
		problem = "An old save gets %s." % [old.letters]
	data["letters"] = [{ "day": 3, "who": "Roz" }, _row(4, "Roz", "Whole.")]
	if problem == "":
		problem = old.farm_from_dict(data)
	if problem == "" and (old.letters.size() != 1 or old.letters[0] != _row(4, "Roz", "Whole.")):
		problem = "A damaged row is left out, got %s." % [old.letters]
	for one: GameStateScript in [gs, again, old]:
		one.free()
	return problem


# --- The page ---------------------------------------------------------------------------

## Opens the page on a farm with these letters.
func _on_page(letters: Array[Dictionary], body: Callable) -> String:
	for action: StringName in [&"ui_up", &"ui_down"]:
		Input.action_release(action)
	var held: Array[Dictionary] = GameState.letters
	var blocked: bool = RoverController.input_blocked
	RoverController.input_blocked = false
	GameState.letters = letters
	var from := Control.new()
	_tree().root.add_child(from)
	var problem: String = "It should open."
	if MessagesUI.open_for(from):
		var page: MessagesUI = _tree().get_first_node_in_group(MessagesUI.GROUP)
		await _frames()
		var out: Variant = await body.call(page)
		problem = out if out is String else "The test stopped early or did not return a String."
		if is_instance_valid(page):
			page.close()
		await _frames(1)
		if problem == "" and RoverController.input_blocked:
			problem = "Closed, it frees the rover."
	RoverController.input_blocked = blocked
	GameState.letters = held
	from.queue_free()
	await _frames(1)
	return problem


func _full() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var who: Array = Letters.PEOPLE.values()
	for i: int in Letters.MOST:
		rows.append(_row(50 + i / 8, who[i % who.size()], "Line %d. " % i + "I've got a feeling about one of them, and I won't say which. ".repeat(3)))
	return rows


func _press(page: MessagesUI, action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	page._input(event)


func _texts(page: MessagesUI) -> Array:
	return page._list.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)


func test_the_page_groups_by_day_newest_first_and_shows_one_person() -> String:
	var rows: Array[Dictionary] = [_row(-1, "Rick", "Old."), _row(3, "Roz", "One."), _row(3, "Rick", "Two."), _row(4, "Roz", "Three."),
		_row(4, "Orin", "Not for you.", "somebody_else")]
	return await _on_page(rows, func(page: MessagesUI) -> String:
		if _texts(page) != ["DAY 4", "Roz", "Three.", "DAY 3", "Rick", "Two.", "Roz", "One.", "EARLIER", "Rick", "Old."]:
			return "It shows %s." % [_texts(page)]
		if page.name_keys().map(func(key: Button) -> String: return key.text) != ["ALL", "RICK", "ROZ"]:
			return "Somebody else's giver has no name here: %s" % [page.name_keys()]
		var first: Label = page._list.get_child(1).get_child(0)
		if (first.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color != Letters.COLORS["Roz"]:
			return "Roz has her own colour."
		_press(page, &"ui_right")
		if _texts(page) != ["DAY 3", "Rick", "Two.", "EARLIER", "Rick", "Old."]:
			return "On Rick it shows %s." % [_texts(page)]
		GameState.letters.append(_row(5, "Rick", "New."))
		GameState.letters_changed.emit()
		if _texts(page)[2] != "New." or not page.name_keys()[1].has_focus():
			return "A new line shows at once, and the ring stays."
		_press(page, &"ui_cancel")
		return "" if page.is_queued_for_deletion() else "Cancel closes it.")


func test_a_pad_reaches_every_line_every_name_and_close() -> String:
	return await _on_page(_full(), func(page: MessagesUI) -> String:
		if not page.name_keys()[0].has_focus() or not RoverController.input_blocked:
			return "It opens on ALL and holds the rover."
		var unseen: Array = page._list.get_children()
		for i: int in 400:
			var view: Rect2 = page._scroll.get_global_rect()
			unseen = unseen.filter(func(one: Control) -> bool: return not view.has_point(one.global_position + Vector2(20, 8)))
			var at: int = page._scroll.scroll_vertical
			_press(page, &"ui_down")
			await _frames(1)
			if page._scroll.scroll_vertical == at:
				break
		if not unseen.is_empty():
			return "Down does not reach %d of the rows." % unseen.size()
		for key: Button in page.name_keys():
			if not key.has_focus() or page.shown_who != key.get_meta(&"who"):
				return "The ring is not on %s." % key.text
			_press(page, &"ui_right")
		if not page._close.has_focus():
			return "CLOSE comes after the names."
		_press(page, &"ui_accept")
		return "" if page.is_queued_for_deletion() else "CLOSE closes it.")


func test_the_page_fits_at_every_text_size() -> String:
	var sizes: GDScript = TextSizeTest
	for size: float in GameSettings.TEXT_SIZES:
		var problem: String = await sizes.new()._at(size, func() -> String:
			return await _on_page(_full(), func(page: MessagesUI) -> String:
				return sizes.new()._outside(page._root)))
		if problem != "":
			return "At %s: %s" % [size, problem]
	return ""


func test_an_empty_page_says_so() -> String:
	return await _on_page([] as Array[Dictionary], func(page: MessagesUI) -> String:
		return "" if _texts(page) == [MessagesUI.EMPTY] and page.name_keys().size() == 1 else "It shows %s." % [_texts(page)])


func test_the_names_read_well_on_their_colors() -> String:
	var problems: PackedStringArray = []
	for who: String in Letters.COLORS:
		if not who in Letters.PEOPLE.values():
			problems.append("Nobody is called %s." % who)
		var ratio: float = (Letters.COLORS[who].srgb_to_linear().get_luminance() + 0.05) / (PaperTheme.INK.srgb_to_linear().get_luminance() + 0.05)
		if ratio < 4.5:
			problems.append("%s: %.1f to 1." % [who, ratio])
	return "\n".join(problems)


func test_the_actions_menu_opens_it() -> String:
	var menu := ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS)
	_tree().root.add_child(menu)
	menu.open()
	var problem: String = "The menu has the row."
	for button: Button in menu.buttons():
		if button.get_meta(&"action") == ActionsMenuUI.MESSAGES:
			button.pressed.emit()
			var page: MessagesUI = _tree().get_first_node_in_group(MessagesUI.GROUP)
			problem = "" if page != null and not menu.visible else "The row opens the page over a closed menu."
			if page != null:
				page.free()
			break
	menu.free()
	RoverController.input_blocked = false
	return problem


# --- The phone on a grown farm ----------------------------------------------------------

## The phone of the day 60 farm that the machine player made, at a text size.
func _grown_phone(size: float, credibility: String) -> FieldPhoneHUD:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(LOGICAL / size)
	viewport.disable_3d = true
	_tree().root.add_child(viewport)
	var hud: FieldPhoneHUD = HudScene.instantiate() as FieldPhoneHUD
	preload("res://tests/test_phone_scope.gd").mount_open(viewport, hud)
	hud.set_clock("DAY 61  07:12")
	hud.set_credits(48210)
	hud.set_ore(12)
	hud.configure("SAT-RELAY 01", 0.5, 0.8)
	hud.set_uplink(true, 0.9, 0.011)
	hud.set_battery(0.8)
	hud.set_fuel(13.5, true)
	hud.set_drift(0.1, 0)
	hud.set_relay(true, false, "8", true, "Gossamer link: up")
	hud.set_credibility("ACCREDITED", credibility, "level 59")
	hud.set_exposure("DRIFT: IN SPEC. Unverified dependence: 0 %")
	hud.set_gauge_set("GAUGE SET 11/81, worst piece grade 1")
	hud.set_molt("MOLTED: optical silk spool ready, take it from the tank")
	hud.set_loom("")
	hud._pinned_label.text = "PINNED: Terracotta Knee - Wrap the steering encoder"
	hud._pinned_label.show()
	hud.show_jobs(PackedStringArray(["JOB-0024 Roz Tandy: a drill mast inclinometer, due day 63, 110 CR"]), [
		{ "text": "Rover crew: a tire pressure gauge (pressure), 150 CR, 2 days", "disabled": false },
		{ "text": "Lin: a soil probe (moisture), 100 CR, 3 days", "disabled": false },
		{ "text": "Dome: a hygrometer (humidity), 80 CR, 3 days", "disabled": false },
	], "", "A fifth job at lab level 70.")
	for i: int in FieldPhoneHUD.MAX_LOG_LINES:
		hud.push_log("ROBOT: Line %d of the log." % i)
	return hud


func _log_lines(hud: FieldPhoneHUD) -> int:
	var gap: float = hud._log_label.get_theme_constant(&"line_spacing")
	return floori((hud._log_scroll.size.y + gap + 0.5) / (hud._log_label.get_line_height() + gap))


func _drop(hud: FieldPhoneHUD) -> void:
	var viewport: Node = hud.get_viewport()
	viewport.get_parent().remove_child(viewport)
	viewport.free()


func test_a_grown_farms_phone_has_room_for_its_log() -> String:
	var gs: GameStateScript = _state()
	for zone: StringName in ZoneData.ids():
		gs.deepest_depth[String(zone)] = 6
	var before: String = "\n".join(gs.deepest_depth.keys().map(func(zone: String) -> String: return ZoneDepth.deepest_text(gs.deepest_depth, zone)))
	var now: String = gs.contract_phone_text()
	gs.free()
	var problems: PackedStringArray = []
	for size: float in GameSettings.TEXT_SIZES:
		var lines: Array[int] = []
		for credibility: String in [before, now]:
			var hud: FieldPhoneHUD = _grown_phone(size, credibility)
			await _frames(10)
			lines.append(_log_lines(hud))
			if credibility == now and (hud.get_node("Bezel") as Control).get_global_rect().end.y > LOGICAL.y / size + 0.5:
				problems.append("The phone runs off the screen at %s." % size)
			_drop(hud)
		print("PHONE_LOG at %.2f: %d whole lines with every zone's depth, %d without" % [size, lines[0], lines[1]])
		if lines[1] < lines[0] or lines[1] < 1 or (size == 1.0 and lines[1] < 6):
			problems.append("At %s the log has %d whole lines, it had %d." % [size, lines[1], lines[0]])
	return "\n".join(problems)


## Neither Bram's words and stock nor the jobs end in the middle of a line or a key.
func test_the_jobs_and_brams_shop_end_after_a_whole_line() -> String:
	var problems: PackedStringArray = []
	for size: float in GameSettings.TEXT_SIZES:
		for at_bay: bool in [false, true]:
			var hud: FieldPhoneHUD = _grown_phone(size, "")
			if at_bay:
				hud.show_bram("Bring me 6 crystal ore and I'll bolt wider treads onto your rover. Carrying 2. " + "Mind the step. ".repeat(6), 6, 2, false)
				hud.show_wheel_service("RE-TORQUE WHEEL NUTS", true)
			await _frames(10)
			var scroll: ScrollContainer = hud._bram_scroll if at_bay else hud._jobs_scroll
			var bottom: float = scroll.get_global_rect().end.y
			for part: Node in scroll.find_children("*", "Control", true, false):
				if not (part is Label or part is Button) or not (part as Control).is_visible_in_tree():
					continue
				var at: Rect2 = (part as Control).get_global_rect()
				if at.position.y >= bottom - 0.5 or at.end.y <= bottom + 0.5:
					continue
				var cut: bool = true
				if part is Label:
					var gap: float = part.get_theme_constant(&"line_spacing")
					var pitch: float = (at.size.y + gap) / (part as Label).get_line_count()
					var over: float = fposmod(bottom - at.position.y + gap, pitch)
					cut = minf(over, pitch - over) > 1.5
				if cut:
					problems.append("%s at %s: '%s' is cut through." % ["Bram's shop" if at_bay else "The job list", size, str(part.get("text")).left(30)])
			_drop(hud)
	return "\n".join(problems)
