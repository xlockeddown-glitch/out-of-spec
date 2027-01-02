extends "res://tests/coop_farm.gd"
## The pages on the notebook's paper (slice 1090): TAG OUT, the actions menu, pause and messages.
## Every instrument has its picture, inks read well on the papers they stand on, a sticker's
## color follows its words, and on a phone the tag's warning is in sight at once.

const PHONE := Vector2i(844, 390)
const READS: float = 4.5
const Phone := preload("res://tests/test_phone_readable.gd")


static func _contrast(a: Color, b: Color) -> float:
	var one: float = a.srgb_to_linear().get_luminance() + 0.05
	var two: float = b.srgb_to_linear().get_luminance() + 0.05
	return maxf(one, two) / minf(one, two)


func _frames(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


func test_paper_tags_leave_room_inside_the_border() -> String:
	var tag := PaperTheme.tag_box(PaperTheme.HONEY)
	for side: Side in [SIDE_TOP, SIDE_BOTTOM]:
		if tag.get_margin(side) - tag.get_border_width(side) < 3.0:
			return "The tag needs more space between its words and its border."
	return ""


func test_every_instrument_has_its_own_picture() -> String:
	var ids: Array[String] = []
	for file_key: String in ["instruments", "robot_sensors"]:
		for id: String in (JSON.parse_string(FileAccess.get_file_as_string("res://data/sensor_drift_config.json")) as Dictionary)[file_key]:
			if not id.begins_with("_"):
				ids.append(id)
	var missing: Array = ids.filter(func(id: String) -> bool: return not PaperSticker.INSTRUMENTS.has(id))
	if not missing.is_empty():
		return "No picture for %s." % [missing]
	var seen: Dictionary[Array, String] = {}
	for id: String in PaperSticker.INSTRUMENTS:
		if not id in ids:
			return "%s is no instrument." % id
		var look: Array = PaperSticker.INSTRUMENTS[id]
		if seen.has(look):
			return "%s and %s look the same." % [id, seen[look]]
		seen[look] = id
	return ""


func test_the_inks_read_well_on_their_paper() -> String:
	var pairs: Array[Array] = []
	for look: StringName in TagOutRow.STICKERS:
		pairs.append(["sticker " + look, TagOutRow.STICKERS[look][1], TagOutRow.STICKERS[look][0]])
	for heading: String in ActionsMenuUI.GROUP_LOOKS:
		pairs.append(["row under " + heading, PaperTheme.INK, (ActionsMenuUI.GROUP_LOOKS[heading][1] as Color).lightened(0.35)])
	for tint: Color in NotebookSticker.COLOURS:
		pairs.append(["key", PaperTheme.INK, tint])
	for ink: Color in [PaperTheme.INK, PaperTheme.MUTED, PaperTheme.TITLE_INK, ScopeTheme.CARD_WARN]:
		pairs.append(["paper", ink, NotebookPaper.PAPER])
	for ink: Color in [PaperTheme.TEAL_INK, PaperTheme.RUST_INK]:  # Both stand beside drawings on any of the pastel sheets.
		for tint: Color in NotebookSticker.COLOURS:
			pairs.append(["drawing", ink, PaperTheme.pastel_box(tint).bg_color])
	pairs.append(["slip", ScopeTheme.CARD_WARN, NotebookUI.NOTE])
	pairs.append(["CONFIRM", Color.WHITE, ScopeTheme.CARD_ALERT])
	pairs.append(["key that is off", PaperPanel.off_ink(), PaperPanel.off_fill()])
	var bad: PackedStringArray = []
	for pair: Array in pairs:
		if _contrast(pair[1], pair[2]) < READS:
			bad.append("%s: %.1f to 1" % [pair[0], _contrast(pair[1], pair[2])])
	return ", ".join(bad)


func test_the_stickers_color_follows_what_it_says() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(1090)
	var id: String = "hygrometer"
	var due: int = int(farm.get_sensor(id).cal_due_day)
	var problem: String = ""
	for want: Array in [[due - 1, &"good"], [due, &"today"], [due + 1, &"late"]]:
		if TagOutUI.sticker_look(farm, id, want[0]) != want[1]:
			problem = "%d days from its due day it looks %s." % [want[0] - due, TagOutUI.sticker_look(farm, id, want[0])]
	farm.suspect_units[id] = true
	if problem == "" and TagOutUI.sticker_look(farm, id, due - 1) != &"late":
		problem = "A recalled one looks in order."
	farm.at_oirm[id] = due + 3
	if problem == "" and TagOutUI.sticker_look(farm, id, due - 1) != &"away":
		problem = "One at OIRM does not look away."
	farm.free()
	return problem


func test_a_row_shows_the_tag_only_while_tagged() -> String:
	var row: Dictionary = {"id": "hygrometer", "name": "Hygrometer", "sticker": "Due day 9", "tagged": false, "away": false, "stickered": false, "look": &"good"}
	for tagged: bool in [false, true]:
		row["tagged"] = tagged
		var made := TagOutRow.new(row, false)
		var tags: int = made.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is TagOutRow.HungTag).size()
		var words: Array = made.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
		made.free()
		if tags != int(tagged):
			return "With the tag %s it draws %d tags." % ["on" if tagged else "off", tags]
		if words != ["Hygrometer", "Due day 9", "TAKE THE TAG OFF" if tagged else "TAG OUT"]:
			return "The row shows %s." % [words]
	return ""


func test_the_sticker_says_today_in_words() -> String:
	var farm: GameStateScript = GameStateScript.new()
	farm._set_up_farm(1090)
	var due: int = int(farm.get_sensor("hygrometer").cal_due_day)
	var says: Array = [due - 1, due].map(func(day: int) -> String: return TagOut.sticker(farm, "hygrometer", day))
	farm.free()
	return "" if says == ["Due day %d" % due, "Due today"] else "The day before and the day itself: %s." % [says]


## The fullest row there can be: the longest name, a Certainty Plus sticker, a tag and its key, on
## every size of screen and at the largest text size.
func test_the_fullest_row_keeps_its_name_in_sight() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var before: Array = [root.size, root.content_scale_size, root.content_scale_factor, RoverController.input_blocked]
	var problem: String = ""
	for dim: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), PHONE]:
		for grown: float in [1.0, GameSettings.TEXT_SIZES.back()]:
			root.size = dim
			root.content_scale_size = GameSettings.units_for(dim)
			root.content_scale_factor = grown
			var zoom := PhoneZoom.new()
			root.add_child(zoom)
			var view := TagOutUI.new()
			root.add_child(view)
			view.open()
			var row := TagOutRow.new({"id": "multi_cal", "name": "Halvorsen-Mbeki HM-3 Multi-Source Calibrator", "sticker": CertaintyCase.line("sticker"),
				"tagged": true, "away": false, "stickered": true, "look": &"plus"}, false)
			view._rows.add_child(row)
			view._rows.move_child(row, 0)
			var at: String = "At %s, text %s, " % [dim, grown]
			var late: String = await Phone._until_the_phone_looks([view])
			if problem == "" and late != "":
				problem = at + late
			var name_label: Label = row.find_children("*", "Label", true, false)[0]
			if problem == "" and (name_label.get_line_count() > 2 or name_label.size.x < 260.0):
				problem = at + "the name has %d units and %d lines." % [name_label.size.x, name_label.get_line_count()]
			for part: Control in row.get_child(0).get_children():
				if problem == "" and not row.get_global_rect().grow(1.0).encloses(part.get_global_rect()) and not part is TagOutRow.HungTag:
					problem = at + "%s is out of its row." % part
			var tag_px: float = TagOutRow.HungTag.letters() * row.get_global_transform().get_scale().y * PhoneZoom.pixels()
			if problem == "" and dim == PHONE and tag_px < 11.9:
				problem = at + "the tag's words are %.1f px high." % tag_px
			view.free()
			zoom.free()
			RoverController.input_blocked = before[3]
	root.size = before[0]
	root.content_scale_size = before[1]
	root.content_scale_factor = before[2]
	return problem


## A guest's rows are made anew by the host's answer and by the farm's news, in either order.
func test_the_tag_goes_on_swinging_when_the_rows_are_made_anew() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var row: Dictionary = {"id": "hygrometer", "name": "Hygrometer", "sticker": "Due day 9", "tagged": true, "away": false, "stickered": false, "look": &"good"}
	var leans: Array[float] = []
	for hung_for: float in [0.0, 0.05, 2.0, INF]:
		var made := TagOutRow.new(row, false, hung_for)
		root.add_child(made)
		leans.append((made.find_children("*", "Control", true, false).filter(func(node: Node) -> bool: return node is TagOutRow.HungTag)[0] as Control).rotation_degrees)
		made.free()
	if leans[0] < TagOutRow.TAG_SWING - 1.0 or leans[1] >= leans[0] or not is_equal_approx(leans[2], TagOutRow.TAG_LEAN) or not is_equal_approx(leans[3], TagOutRow.TAG_LEAN):
		return "0, 0.05 and 2 seconds on, and never hung here, it leans %s." % [leans]
	return ""


## The warning, the row it is about and BACK, without moving the page.
func test_on_a_phone_the_warning_is_in_sight() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var size_before: Vector2i = root.size
	var units_before: Vector2i = root.content_scale_size
	var blocked: bool = RoverController.input_blocked
	root.size = PHONE
	root.content_scale_size = GameSettings.units_for(PHONE)
	var zoom := PhoneZoom.new()
	root.add_child(zoom)
	var view := TagOutUI.new()
	root.add_child(view)
	view.open()
	view._ask("hygrometer")
	var late: String = await Phone._until_the_phone_looks([view])
	if late != "":
		view.free()
		zoom.free()
		RoverController.input_blocked = blocked
		root.size = size_before
		root.content_scale_size = units_before
		return late
	var problem: String = ""
	var screen: Rect2 = view.get_viewport_rect()
	var row: Control = view._rows.get_children().filter(func(child: Node) -> bool: return child.get_meta(&"row") == "hygrometer")[0]
	for part: Control in [view._note, row, view._close_button]:
		if not screen.grow(1.0).encloses(part.get_global_rect()):
			problem = "%s is at %s, off a screen of %s." % [part, part.get_global_rect(), screen.size]
	var high: float = row.get_global_rect().size.y * PhoneZoom.pixels()
	if problem == "" and high < 47.5:
		problem = "A row is %.1f px high." % high
	view.free()
	zoom.free()
	RoverController.input_blocked = blocked
	root.size = size_before
	root.content_scale_size = units_before
	return problem


func test_the_pages_stand_on_paper() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for page: Node in [TagOutUI.new(), PauseUI.new(), ActionsMenuUI.new(), MessagesUI.new(), HouseUI.new(), KeyBindingsUI.new(),
			AuditReportUI.new(), ReliabilityUI.new(), HandbookUI.new()]:
		var blocked: bool = RoverController.input_blocked
		root.add_child(page)
		var sheets: Array = page.find_children("*", "PanelContainer", true, false).filter(func(panel: PanelContainer) -> bool:
			return panel.theme_type_variation == ScopeTheme.SHELL and (panel.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color == NotebookPaper.PAPER)
		var what: String = (page.get_script() as Script).get_global_name()
		page.free()
		RoverController.input_blocked = blocked
		if sheets.size() != 1:
			return "%s has %d paper sheets." % [what, sheets.size()]
	return ""


## The quests' cards stand on paper too (slice 1249): each has its own sticker, and every word reads on what is behind it.
func test_a_side_card_stands_on_paper() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for id: String in SideCase.KEYS:
		if not SideCardUI.STICKERS.has(id) and not Structures.Lots.ROWS.has(id):  # A lot has the house.
			return "%s has no sticker of its own." % id
	var page: Dictionary = {"title": "A card", "lines": ["One", "Two", "Three"], "readings": [{"name": "A", "value": "3", "unit": "mm"}, {"name": "B", "value": "4", "unit": "mm"}],
		"explanation": "Because", "choices": {"a": "First", "b": "Second", "c": "Third"}, "extra": {"More": func(_card: SideCardUI) -> void: pass}}
	var few: Dictionary = {"title": "A card", "lines": ["Only this"], "unit": "mm"}
	var problem: String = ""
	var held: Dictionary = GameState.side_state
	GameState.side_state = SideCase.clean()
	for card: Dictionary in [page, few]:
		for id: String in SideCase.KEYS:
			SideCardUI.open_for(root, id, func(_row: Dictionary) -> Dictionary: return card)
			var opened: SideCardUI = root.get_child(-1) as SideCardUI
			if problem == "":
				problem = _on_paper(opened, id)
			opened.free()
	GameState.side_state = held
	SideCardUI.open_words(root, "POSY", "Hello.")
	var spoken: SideCardUI = root.get_child(-1) as SideCardUI
	if problem == "":
		problem = _on_paper(spoken, "what somebody says")
	spoken.free()
	return problem


func _on_paper(card: SideCardUI, name: String) -> String:
	if card._shell.sticker == null:
		return "%s has no picture beside its title." % name
	var sheet := (card._shell.body.get_parent() as PanelContainer).get_theme_stylebox(&"panel") as StyleBoxFlat
	for word: Node in card.find_children("*", "Label", true, false) + card.find_children("*", "Button", true, false):
		var behind := (word as Control).get_theme_stylebox(&"normal") as StyleBoxFlat
		var fill: Color = sheet.bg_color if behind == null or behind.bg_color.a == 0.0 else behind.bg_color
		var reads: float = _contrast((word as Control).get_theme_color(&"font_color"), fill)
		if reads < READS:
			return "On %s, '%s' reads at %.1f to 1." % [name, word.text, reads]
	return ""


## The main key looks different in more than its color, and a key of another kind gets its own look back.
func test_the_main_key_is_marked_and_unmarked() -> String:
	var page := Control.new()
	page.theme = PaperTheme.theme()
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	var problem: String = ""
	for button: Button in [ScopeTheme.button("PLAIN"), FieldPanel.row_key("ROW", 34.0)]:
		page.add_child(button)
		var before: StyleBox = button.get_theme_stylebox(&"normal")
		FieldPanel.set_primary(button)
		FieldPanel.set_primary(button)
		var main := button.get_theme_stylebox(&"normal") as StyleBoxFlat
		if not FieldPanel.is_primary(button) or main.border_width_left <= (before as StyleBoxFlat).border_width_left:
			problem = "%s is not marked as the main key." % button.text
		FieldPanel.set_primary(button, false)
		if problem == "" and (FieldPanel.is_primary(button) or button.get_theme_stylebox(&"normal") != before):
			problem = "%s did not get its own look back." % button.text
	page.free()
	return problem


## Every word of the house, the keys, the audit report, the reliability page and the handbook reads on what is
## behind it, also on a key that is off and in every tone an audit has (slice 1258).
func test_the_words_of_the_house_and_the_reports_read_well() -> String:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for page: Node in [HouseUI.new(), KeyBindingsUI.new(), AuditReportUI.new(), ReliabilityUI.new(), HandbookUI.new()]:
		var blocked: bool = RoverController.input_blocked
		root.add_child(page)
		var what: String = (page.get_script() as Script).get_global_name()
		var problem: String = _reads_on_its_backing(page, what)
		if page is HouseUI:
			for tab: int in HouseUI.TAB_LOOKS.size():
				page._show_tab(tab)
				problem = _reads_on_its_backing(page, "%s, tab %d" % [what, tab]) if problem == "" else problem
		if page is AuditReportUI:
			for tone: int in AuditReport.Tone.values():
				page._add_section({"id": "units", "title": "A", "note": "B", "head": [], "rows": [{"cells": ["C"], "tone": tone}]})
				if problem == "" and _contrast(PaperTheme.INK, AuditReportUI.TAGS[tone]) < READS:
					problem = "The verdict of tone %d does not read." % tone
			problem = _reads_on_its_backing(page, what + " in every tone") if problem == "" else problem
		page.free()
		RoverController.input_blocked = blocked
		if problem != "":
			return problem
	for verdict: Variant in ReliabilityUI.INK:
		if _contrast(ReliabilityUI.INK[verdict], NotebookPaper.PAPER) < READS:
			return "The reliability verdict %s does not read." % [verdict]
	return ""


func _reads_on_its_backing(page: Node, what: String) -> String:
	var words: int = 0
	for word: Node in page.find_children("*", "Label", true, false) + page.find_children("*", "Button", true, false):
		if word.text == "":
			continue
		words += 1
		var off: bool = word is Button and word.disabled
		var fill := Color.TRANSPARENT
		var at: Node = word
		while at is Control and fill.a < 1.0:
			var style: StyleBoxFlat = null
			if at is PanelContainer or at is Panel:
				style = at.get_theme_stylebox(&"panel") as StyleBoxFlat
			elif at is Button or at is Label:
				style = at.get_theme_stylebox(&"disabled" if off and at == word else &"normal") as StyleBoxFlat
			if style != null and style.draw_center:
				fill = style.bg_color
			at = at.get_parent()
		if fill.a < 1.0:
			return "On %s, nothing is behind '%s'." % [what, word.text]
		var reads: float = _contrast((word as Control).get_theme_color(&"font_disabled_color" if off else &"font_color"), fill)
		if reads < READS:
			return "On %s, '%s' reads at %.1f to 1." % [what, word.text, reads]
	return "" if words > 3 else "%s shows %d words." % [what, words]


## A group of keys or a part of a report that gets added needs its picture too: without one the page stops.
func test_every_group_of_the_keys_and_every_part_of_a_report_has_its_picture() -> String:
	for group: Dictionary in ControlsGuideUI.GROUPS:
		if not KeyBindingsUI.GROUP_LOOKS.has(group["title"]):
			return "The keys' group %s has no picture." % group["title"]
	var found: RegEx = RegEx.create_from_string("_section\\(\"([a-z_]+)\"")
	var ids: Array = found.search_all(FileAccess.get_file_as_string("res://scripts/metrology/audit_report.gd")).map(func(hit: RegExMatch) -> String: return hit.get_string(1))
	if ids.size() < 7:
		return "Only %s were found in the audit report." % [ids]
	for id: String in ids:
		if not AuditReportUI.LOOKS.has(id):
			return "The audit's part %s has no picture." % id
	for section: Dictionary in ReliabilityUI.page(GameState)["sections"]:
		if not ReliabilityUI.LOOKS.has(section["id"]):
			return "The reliability page's part %s has no picture." % section["id"]
	return ""
