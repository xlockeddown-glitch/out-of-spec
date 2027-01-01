extends "res://tests/coop_farm.gd"
## The pages on the notebook's paper (slice 1090): TAG OUT, the actions menu, pause and messages.
## Every instrument has its picture, inks read well on the papers they stand on, a sticker's
## color follows its words, and on a phone the tag's warning is in sight at once.

const PHONE := Vector2i(844, 390)
const READS: float = 4.5


static func _contrast(a: Color, b: Color) -> float:
	var one: float = a.srgb_to_linear().get_luminance() + 0.05
	var two: float = b.srgb_to_linear().get_luminance() + 0.05
	return maxf(one, two) / minf(one, two)


func _frames(count: int) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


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
	await _frames(12)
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
	for page: Node in [TagOutUI.new(), PauseUI.new(), ActionsMenuUI.new(), MessagesUI.new()]:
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
