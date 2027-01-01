extends RefCounted
## House, Skills and XP certificates open and change without a freeze: one refresh a frame, and
## only what changed is written. Counted, not timed. Also House's sections and its words.

const PadStays: GDScript = preload("res://tests/test_pad_stays.gd")

var _stays: RefCounted = PadStays.new()


func _frames(count: int = 2) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func _me() -> String:
	return GameState.local_player_id


## Runs `body(house)` with the House panel open on a late farm.
func _in_the_house(body: Callable) -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		return await body.call(await _stays._open("House", holder)))


## Runs `body(skills)` with the Skills view open and two certificates held.
func _in_the_skills(body: Callable) -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		GameState.xp_certificates = { _me(): { "lump#1": 200, "lump#2": 50 } }
		GameState.xp_certificates_given = 2
		return await body.call(await _stays._open("Skills", holder)))


## Catches with ids f1, f2, ...: `catches` is [species, cm, kg, stars] for each.
func _catch(catches: Array) -> void:
	var bags: Dictionary = {}
	for i: int in catches.size():
		var one: Array = catches[i]
		(bags.get_or_add(one[0], []) as Array).append([one[1], one[2], one[3], i + 1])
	GameState.fish_bags = { _me(): bags }
	GameState.fish_next_id = catches.size()


func _keys(panel: Node) -> Array[String]:
	var out: Array[String] = []
	for node: Node in panel.find_children("*", "Control", true, false):
		if node.has_meta(PadPlace.KEY):
			out.append(str(node.get_meta(PadPlace.KEY)))
	return out


func _texts(root: Node) -> Array[String]:
	var out: Array[String] = []
	for node: Node in root.find_children("*", "Control", true, false):
		if node is Label or node is Button:
			out.append(str(node.get(&"text")))
	return out


func _lines(card: Node) -> Array:
	var rows: Array[Node] = card.get_child(0).get_children()
	var bar := rows.pop_back() as ProgressBar
	if bar == null or bar.name != &"LevelBar":
		return ["Missing level bar after the skill text."]
	return rows.map(func(line: Control) -> String:
		if line is Label:
			return (line as Label).text
		var ways: PackedStringArray = []  # A line for each way: a dot and its words.
		for part: Label in line.find_children("*", "Label", true, false):
			if part.text.strip_edges() != TrainingWays.DOT.strip_edges():
				ways.append(part.text)
		return TrainingWays.DOT.join(ways))


# --- One refresh a frame -----------------------------------------------------------

func test_ten_changes_in_a_frame_give_one_refresh() -> String:
	var problem: String = await _in_the_house(func(house: HouseUI) -> String:
		var before: int = house.refreshes
		for i: int in 5:
			GameState.add_credits(10)
			GameState.house_changed.emit()
		await _frames()
		return "" if house.refreshes == before + 1 else "House was gone through %d times." % (house.refreshes - before))
	if problem != "":
		return problem
	return await _in_the_skills(func(skills: SkillsUI) -> String:
		var before: int = skills.refreshes
		for i: int in 10:
			GameState.give_skill_xp("agronomy", 1, _me())
		await _frames()
		if skills.refreshes != before + 1:
			return "Skills was brought up to date %d times." % (skills.refreshes - before)
		var picker: XpCertificateUI = skills._picker
		picker.open()
		await _frames()
		before = picker.refreshes
		for i: int in 10:
			GameState.xp_certificates_changed.emit()
		await _frames()
		return "" if picker.refreshes == before + 1 else "The certificates were built %d times." % (picker.refreshes - before))


## A press on BUY changes the cash and the stock, and says its answer: still once.
func test_a_purchase_is_shown_once() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		var before: int = house.refreshes
		var stock: int = GameState.decor_stock("decor_shop_chair")
		await _stays._press(house, "buy decor_shop_chair")
		if GameState.decor_stock("decor_shop_chair") != stock + 1:
			return "Precondition: the chair is bought."
		return "" if house.refreshes == before + 1 else "One purchase went through the rows %d times." % (house.refreshes - before))


# --- Only what changed -------------------------------------------------------------

func test_cash_alone_builds_no_row() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		var rows: Array[Node] = house._rows.get_children()
		GameState.add_credits(50)
		await _frames()
		if house._cash.text != "%s CR" % SP811.integer(GameState.credits) or house._rows.get_children() != rows:
			return "A sale must change the cash line (%s) and leave every row the same node." % house._cash.text
		GameState.credits = 50
		GameState.credits_changed.emit(50)
		await _frames()
		if house._rows.get_children() != rows:
			return "Less cash must leave every row the same node."
		for piece: Dictionary in House.pieces().filter(func(row: Dictionary) -> bool: return row["source"] == "shop"):
			if (_stays._keyed(house, "buy " + piece["id"]) as Button).disabled != (int(piece["price"]) > 50):
				return "With 50 CR, BUY for the %s at %d CR is wrong." % [piece["name"], piece["price"]]
		return "")


## One chair taken back: its row goes, the others stay the same nodes.
func test_one_piece_changes_one_row() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		house._show_tab(HouseUI.TAB_PLACED)
		var rows: Array[Node] = house._rows.get_children()
		GameState.remove_decor(Vector3i(0, 1, 0))
		await _frames()
		rows.remove_at(1)
		if house._rows.get_children() != rows:
			return "With the second of three pieces gone, the other two rows stay as they are."
		GameState.move_decor(Vector3i.ZERO, Vector3i(3, 3, 0), 0)
		await _frames()
		return "" if house._rows.get_child(1) == rows[1] and "House (ground), 4 from the left, 4 from the back." in _texts(house._rows) \
			else "A moved chair says where it is now.")


func test_xp_in_one_skill_writes_one_card() -> String:
	return await _in_the_skills(func(skills: SkillsUI) -> String:
		var cards: Array[Node] = skills._rows.get_children()
		var before: int = skills.cards_written
		var refreshes: int = skills.refreshes
		GameState.give_skill_xp("agronomy", 50, "player_2")
		await _frames()
		if skills.refreshes != refreshes:
			return "A friend's XP is on no card here."
		GameState.give_skill_xp("agronomy", 1, _me())
		await _frames()
		if skills._rows.get_children() != cards:
			return "XP must leave every card the same node."
		if skills.cards_written != before + 2:  # Its own and the lab's.
			return "One skill's XP wrote %d cards." % (skills.cards_written - before)
		return "" if _lines(skills._cards["agronomy"])[0] == GameState.skill_text("agronomy") else "The card must show the new XP.")


## Something that needs two skills is on both cards, so a level in one can change the other's.
func test_a_new_level_reaches_every_card_it_is_on() -> String:
	return await _in_the_skills(func(skills: SkillsUI) -> String:
		var changed: int = 0
		var own: Dictionary = GameState.player_skill_xp[_me()]
		for id: String in GameState.skill_ids():
			own[id] = GameState.xp_for_level(98 if id != "decorating" else 1)
		skills.open()
		var before: Array = _lines(skills._cards["building"])
		GameState.give_skill_xp("decorating", GameState.xp_for_level(60), _me())
		await _frames()
		changed = 1 if _lines(skills._cards["building"]) != before else 0
		for id: String in GameState.skill_ids():
			var lines: Array = _lines(skills._cards[id])
			if lines != [GameState.skill_text(id), "    " + GameState.skill_effects_text(id), "    " + GameState.skill_description(id),
					"    " + GameState.skill_ways_text(id), "    " + GameState.skill_milestone_text(id)]:
				return "The card of %s is out of date: %s" % [id, lines]
		return "" if changed == 1 else "Precondition: Decorating opens a room that Building's card names too.")


func test_the_certificates_leave_the_skills_alone() -> String:
	return await _in_the_skills(func(skills: SkillsUI) -> String:
		var nodes: Array[Node] = skills._rows.get_children() + skills._spend_row.get_children()
		var before: int = skills.refreshes
		skills._picker.open()
		await _frames()
		if skills.refreshes != before:
			return "Opening the certificates must not go through the skills."
		if skills._cards.values().any(func(card: Control) -> bool: return card.focus_mode != Control.FOCUS_NONE) or skills._spend.focus_mode != Control.FOCUS_NONE:
			return "Nothing under the open certificates takes the focus."
		var rows: Array[Node] = skills._picker._rows.get_children()
		skills._picker._ask("agronomy")
		if skills._picker._rows.get_children() != rows:
			return "A click on a skill only changes words."
		skills._picker.hide()
		await _frames()
		if skills._rows.get_children() + skills._spend_row.get_children() != nodes:
			return "Closing them must leave every card the same node."
		return "" if skills._cards.values().all(func(card: Control) -> bool: return card.focus_mode == Control.FOCUS_ALL) else "The cards take the focus again.")


## A screenful of cards is laid out at once and the rest in the next frames, in their order.
func test_every_card_is_there_soon_after_opening() -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		var skills := SkillsUI.new()
		holder.add_child(skills)
		skills.open()
		var shown := func() -> Array: return skills._rows.get_children().map(func(row: Control) -> bool: return row.visible)
		if skills._cards.size() != GameState.skill_ids().size() + 1 or not true in shown.call() or not false in shown.call():
			return "All cards are made on opening, and only the first of them laid out: %s" % [shown.call()]
		if (shown.call() as Array).find(false) < SkillsUI.FIRST_CARDS or (shown.call() as Array).rfind(true) > (shown.call() as Array).find(false):
			return "They come from the top: %s" % [shown.call()]
		await _frames(ceili(float(skills._cards.size()) / SkillsUI.CARDS_A_FRAME) + 1)
		if false in shown.call():
			return "Every card and heading must show a moment later: %s" % [shown.call()]
		skills.hide()
		skills.open()
		return "" if not false in shown.call() else "Opened again, all are there at once.")


# --- House: nothing is lost --------------------------------------------------------

## Every button the one long list had is in a section, and the D-pad gets to it.
func test_every_row_is_in_a_section_and_in_reach() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		GameState.decor_found["decor_trophy_mount"] = 1
		GameState.decor_found["decor_trophy_plaque"] = 1
		GameState.decor_found["decor_quest_banner"] = 1
		_catch([["tilapia", 20.0, 0.4, 1], ["tilapia", 30.0, 0.6, 3], ["koi_carp", 50.0, 1.1, 2], ["tilapia", 25.0, 0.5, 2]])
		var wanted: Array[String] = ["swap", "pet", "tier 1", "tier 2", "tier 3", "display reed_porridge", "display reed_stew",
			"mount f1", "mount f2", "mount f3", "mount f4"]
		for piece: Dictionary in House.pieces():
			if piece["source"] == "shop":
				wanted.append("buy " + piece["id"])
			if GameState.decor_stock(piece["id"]) > 0 and not piece["kind"] in ["trophy", "dish"]:
				wanted.append("place " + piece["id"])
		for row: int in 3:
			wanted.append_array(["piece 0,%d,0 move" % row, "piece 0,%d,0 remove" % row])
		var found: Array[String] = []
		for section: int in HouseUI.TAB_NAMES.size():
			house._show_tab(section)
			if section == HouseUI.TAB_FISH:
				house._show_all("tilapia")
			house._tab_buttons[section].grab_focus()
			var problem: String = await _stays._pads._reaches_all(house, "House, " + HouseUI.TAB_NAMES[section])
			if problem != "":
				return problem
			found.append_array(_keys(house._rows))
		for key: String in wanted:
			if not key in found:
				return "No section has '%s'." % key
		return "")


## Fish by kind, the best of each first, the others behind SHOW ALL, one kind at a time.
func test_fish_stand_by_kind_with_the_best_first() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		_catch([["tilapia", 20.0, 0.4, 1], ["tilapia", 30.0, 0.6, 3], ["koi_carp", 50.0, 1.1, 2], ["tilapia", 25.0, 0.5, 2], ["koi_carp", 40.0, 0.9, 1]])
		house._show_tab(HouseUI.TAB_FISH)
		var mounts := func() -> Array: return _keys(house._rows).filter(func(key: String) -> bool: return key.begins_with("mount f"))
		if mounts.call() != ["mount f3", "mount f2"]:
			return "One row for each kind, with its best fish: %s" % [mounts.call()]
		await _stays._press(house, "all tilapia")
		if mounts.call() != ["mount f3", "mount f2", "mount f4", "mount f1"] or _stays._key() != "all tilapia":
			return "SHOW ALL adds the others of that kind, best first, and the pad stays: %s, on '%s'" % [mounts.call(), _stays._key()]
		await _stays._press(house, "all koi_carp")
		if mounts.call() != ["mount f3", "mount f5", "mount f2"]:
			return "One kind is open at a time: %s" % [mounts.call()]
		await _stays._press(house, "all koi_carp")
		return "" if mounts.call() == ["mount f3", "mount f2"] else "SHOW LESS puts them away: %s" % [mounts.call()])


## With two kinds of mount in stock the player picks one. With that one gone it is the other.
func test_the_picked_mount_is_the_one_used() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		_catch([["tilapia", 20.0, 0.4, 1]])
		house._show_tab(HouseUI.TAB_FISH)
		if not (_stays._keyed(house, "mount f1") as Button).disabled or not "You have no fish mount. BUY has the Fish Trophy Mount." in _texts(house._rows):
			return "With no mount the fish can't be hung, and it says where to get one."
		GameState.decor_found["decor_trophy_mount"] = 1
		GameState.decor_found["decor_trophy_plaque"] = 1
		GameState.house_changed.emit()
		await _frames()
		var picker: OptionButton = _stays._keyed(house, "mount")
		if picker == null or picker.item_count != 2:
			return "Two kinds of mount give a list to pick from."
		picker.select(1)
		picker.item_selected.emit(1)
		GameState.house_changed.emit()
		await _frames()
		if picker.selected != 1 or house._holder("mount", HouseUI._in_stock("trophy")) != "decor_trophy_plaque":
			return "The picked mount must stay picked, and be the one used."
		GameState.decor_found.erase("decor_trophy_plaque")
		return "" if house._holder("mount", HouseUI._in_stock("trophy")) == "decor_trophy_mount" else "With the plaque gone the mount is used.")


## A friend takes the pet bed away while the list of pets is open: the list stays until it is shut.
func test_an_open_list_stays_open() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		house._show_tab(HouseUI.TAB_PETS)
		var picker: OptionButton = house._pet_picker
		picker.show_popup()
		await _frames()
		GameState.remove_decor(Vector3i(0, 2, 0))
		await _frames()
		if not is_instance_valid(picker) or not picker.is_inside_tree() or not picker.get_popup().visible:
			return "The open list must stay."
		picker.get_popup().hide()
		await _frames()
		return "" if house._pet_picker == null and "Place a pet bed first" in _texts(house._rows) else "Once it is shut the row says that the bed is gone.")


# --- Words -------------------------------------------------------------------------

func test_house_reads_like_a_catalogue() -> String:
	return await _in_the_house(func(house: HouseUI) -> String:
		GameState.decor_found["decor_quest_banner"] = 1
		_catch([["tilapia", 20.0, 0.236, 1], ["tilapia", 30.04, 0.31, 3]])
		var all: Array[String] = []
		for section: int in HouseUI.TAB_NAMES.size():
			house._show_tab(section)
			if section == HouseUI.TAB_FISH:
				house._show_all("tilapia")
			all.append_array(_texts(house))
		for line: String in ["For a wall. Takes 2 slots, needs Decorating 20. You have 1.", "Bunk, 120 CR", "For the floor. Takes 2 slots. You have none.",
				"House (ground), 1 from the left, 1 from the back.", "Tilapia, 2 fish", "Best: 30.0 cm, 0.31 kg, 3 stars", "20.0 cm, 0.24 kg, 1 star",
				"Loft, 750 CR", "Needs Building 50 and Decorating 30.", "Built.", "%s CR" % SP811.integer(GameState.credits)]:
			if not line in all:
				return "House should say '%s'." % line
		for line: String in all:
			for raw: String in ["—", "[", "slot(s)", "cell ", "floor 0"]:
				if line.contains(raw):
					return "Raw words on the screen: '%s'" % line
		return "")


func test_a_certificate_too_small_for_a_level_says_so() -> String:
	var row: Dictionary = { "name": "Calibration", "level": 36, "level_after": 36, "problem": "" }
	if XpCertificateUI.choice_text(row) != "Calibration: stays at level 36":
		return XpCertificateUI.choice_text(row)
	row["level_after"] = 37
	return "" if XpCertificateUI.choice_text(row) == "Calibration: level 36, to level 37" else XpCertificateUI.choice_text(row)


## The largest text size leaves 1536 x 864 for the panels, in every section.
func test_house_fits_the_largest_text_size() -> String:
	return await _stays._on_a_late_farm(func(holder: Node) -> String:
		var screen := SubViewport.new()
		screen.size = Vector2i(1536, 864)
		holder.add_child(screen)
		var house := HouseUI.new()
		screen.add_child(house)
		house.open()
		house._note.text = "That costs 1200 CR. You have 50 CR."
		for section: int in HouseUI.TAB_NAMES.size():
			house._show_tab(section)
			await _frames()
			var panel: Control = house.get_child(0).get_child(0)
			if not Rect2(0, 0, 1536, 864).encloses(panel.get_global_rect()):
				return "%s stands at %s." % [HouseUI.TAB_NAMES[section], panel.get_global_rect()]
		return "")
