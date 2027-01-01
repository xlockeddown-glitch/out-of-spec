extends RefCounted
## One look for the everyday panels: the nine of FieldPanel stand on the notebook's paper, each with
## a picture of its own beside its title and words that read on the card they stand on. They keep
## every button, fit the screen at the largest text with their fullest lists, and the actions
## menu shows each row's key and puts Bram's bay where it is of use.

const PadStays: GDScript = preload("res://tests/test_pad_stays.gd")
const TextSize: GDScript = preload("res://tests/test_text_size.gd")
const Paper: GDScript = preload("res://tests/test_paper_pages.gd")
const LARGEST: float = 1.25
## The nine, by the names test_pad_stays.gd opens them under, and what each must still offer.
const NINE: Dictionary[String, Array] = {
	"Actions menu": ["END THE DAY", "SURVEY", "QUESTS", "CO-OP", "CLOSE"],
	"Controls guide": ["LAB HANDBOOK", "CHANGE KEYS", "CLOSE"],
	"Co-op": ["GO TO BED", "HOST THIS FARM", "CLOSE"],
	"Trader": ["−10", "−1", "+1", "+10", "Sell", "CLOSE"],
	"Fabrication bench": ["Craft", "CLOSE"],
	"Pets": ["Dome Hen", "Dome Goat", "Put pet away", "Pet companion", "Disable pet help", "CLOSE"],
	"Farm fuel pump": ["Order bulk load", "Pour my can", "Pump 10 L into my tractor", "Fill up my tractor", "Pump 10 L into my can",
		"Fill up my can", "Prove the meter", "Adjust the meter", "CLOSE"],
	"Shuttle terminal": ["Book Phobos", "Book Deimos", "Book expedition", "Book long haul", "CLOSE"],
	"Kestrel's case": ["Talk", "CLOSE"],
}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(count: int = 3) -> void:
	for i: int in count:
		await _tree().process_frame


## Opens each of the nine on a late farm and hands it to `check`(name, panel).
func _each(check: Callable) -> String:
	var pads: RefCounted = PadStays.new()
	var problems: PackedStringArray = []
	for what: String in NINE:
		var problem: String = await pads._on_a_late_farm(func(holder: Node) -> String:
			var panel: Control = await pads._open(what, holder)
			await _frames()
			return "it did not open" if not panel.is_visible_in_tree() else await check.call(what, panel))
		if problem != "":
			problems.append("%s: %s" % [what, problem])
	return "\n".join(problems)


func _varied(panel: Node, variation: StringName) -> Array[Node]:
	return panel.find_children("*", "", true, false).filter(func(node: Node) -> bool:
		return node is Control and (node as Control).theme_type_variation == variation)


func test_each_stands_in_the_shell() -> String:
	return await _each(func(_what: String, panel: Control) -> String:
		if panel.theme != PaperTheme.theme():
			return "it is not on paper"
		for variation: StringName in [ScopeTheme.SHELL, ScopeTheme.HEADER, ScopeTheme.TITLE, ScopeTheme.GLASS]:
			if _varied(panel, variation).size() != 1:
				return "it needs one %s, it has %d" % [variation, _varied(panel, variation).size()]
		return "")


## The picture says which page it is, so no two of the nine share one.
func test_each_has_a_picture_of_its_own() -> String:
	var seen: Dictionary[StringName, String] = {}
	return await _each(func(what: String, panel: Control) -> String:
		var title := _varied(panel, ScopeTheme.TITLE)[0] as Label
		var beside: Array[Node] = title.get_parent().get_children().filter(func(node: Node) -> bool: return node is PaperSticker)
		if beside.size() != 1:
			return "it has %d pictures beside its title" % beside.size()
		var kind: StringName = (beside[0] as PaperSticker)._kind
		if seen.has(kind):
			return "its picture, %s, is also that of %s" % [kind, seen[kind]]
		seen[kind] = what
		return "")


## What `node` stands on: the nearest filled box on the way up, its own first.
func _ground(node: Control) -> Color:
	var at: Node = node
	while at is Control:
		var part: StringName = &"panel" if at is PanelContainer else &"normal"
		if at is Button and (at as Button).disabled:
			part = &"disabled"
		if at is PanelContainer or at is Button or at is Label or at is LineEdit:
			var box := (at as Control).get_theme_stylebox(part) as StyleBoxFlat
			if box != null and box.draw_center and box.bg_color.a > 0.99:
				return box.bg_color
		at = at.get_parent()
	return Color.BLACK


## The words on `panel` that read worse than 4.5:1 on what they stand on.
func faint_words(panel: Control) -> String:
	var faint: PackedStringArray = []
	for node: Node in panel.find_children("*", "Control", true, false):
		if not (node is Label or node is Button or node is LineEdit) or not (node as Control).is_visible_in_tree() or str(node.get(&"text")) == "":
			continue
		var off: bool = node is Button and (node as Button).disabled
		var ink: Color = (node as Control).get_theme_color(&"font_disabled_color" if off else &"font_color")
		var reads: float = Paper._contrast(ink, _ground(node as Control))
		if reads < Paper.READS:
			faint.append("'%s' %.1f:1" % [str(node.get(&"text")).left(24), reads])
	return ", ".join(faint)


func test_every_word_reads_on_the_card_it_stands_on() -> String:
	return await _each(func(_what: String, panel: Control) -> String: return faint_words(panel))


func test_each_keeps_every_button_and_close_is_the_last_one_at_the_right() -> String:
	return await _each(func(what: String, panel: Control) -> String:
		var close: Button = null
		var right: float = 0.0
		var texts: Array[String] = []
		for node: Node in panel.find_children("*", "Button", true, false):
			var button := node as Button
			if not button.is_visible_in_tree():
				continue
			texts.append(button.text)
			if button.text.begins_with("CLOSE  ("):
				close = button
			right = maxf(right, button.get_global_rect().end.x)
		for wanted: String in NINE[what]:
			if not texts.any(func(text: String) -> bool: return text.begins_with(wanted)):
				return "no button says %s, only %s" % [wanted, texts]
		var shell := _varied(panel, ScopeTheme.SHELL)[0] as Control
		var corner: Vector2 = shell.get_global_rect().end - close.get_global_rect().end
		if corner.x > 40.0 or corner.y > 40.0:
			return "CLOSE belongs in the bottom right corner, it is %s from it" % corner
		return "")


## Everything a list can hold, a long answer, and at the bay every standard Bram has.
func test_each_fits_at_the_largest_text_at_its_fullest() -> String:
	return await TextSize.new()._at(LARGEST, func() -> String:
		return await _each(func(what: String, panel: Control) -> String:
			var answer: String = "A refusal that goes on and on, and then on again. ".repeat(3)
			match what:
				"Trader", "Fabrication bench":
					panel.get(&"_result").text = answer
				"Pets":
					panel.get(&"_status").text = answer
				"Farm fuel pump", "Kestrel's case":
					panel.get(&"_result").text = answer
				"Shuttle terminal":
					panel.get(&"_status").text = answer
			await _frames()
			var problem: String = TextSize.new()._outside(panel)
			if problem == "" and what == "Fabrication bench":
				(panel as FabBenchUI)._tabs.current_tab = 1
				await _frames()
				problem = TextSize.new()._outside(panel)
			return problem))


func test_a_host_and_a_guest_see_who_is_here_and_the_panel_fits() -> String:
	return await TextSize.new()._on_a_farm(LARGEST, func(holder: Node) -> String:
		var held: Array[String] = CoopSession.players.duplicate()
		var guest: bool = FarmCommands.guest
		var ui := CoopUI.new()
		holder.add_child(ui)
		ui.open()
		var problem: String = "Alone there is nobody to list." if ui._who.is_visible_in_tree() else ""
		CoopSession.players.assign([GameState.local_player_id, "player_7", "player_8", "player_9"])
		FarmCommands.guest = true
		ui.open()
		await _frames()
		if problem == "" and (not ui._who.is_visible_in_tree() or not "PLAYER 9" in ui._who.text or ui._action.text != "LEAVE THIS FARM"):
			problem = "A guest must see who is here and can leave: '%s', %s." % [ui._who.text, ui._action.text]
		if problem == "" and FieldPanel.is_primary(ui._action):
			problem = "Leaving must not be the main button."
		if problem == "":
			problem = TextSize.new()._outside(ui._panel)
		FarmCommands.guest = guest
		# A host at the fullest: every address line, a public address, four players and an answer.
		CoopSession.leave()
		if problem == "" and CoopSession.host(0, "127.0.0.1") == "":
			CoopSession.players.append_array(["player_7", "player_8", "player_9"])
			ui.open()
			ui._addresses = PackedStringArray(["192.168.1.20", "10.0.0.3", "100.90.1.2", "172.20.1.1", "192.168.56.1"])
			ui._public_ip = "203.0.114.9"
			ui._bed_note = "Go to bed from the farm, not the dome, the tunnels or a menu."
			await _frames()
			problem = TextSize.new()._outside(ui._panel)
			print("co-op panel at its fullest: ", (_varied(ui, ScopeTheme.SHELL)[0] as Control).size, " on ", ui.get_viewport_rect().size)
		CoopSession.leave()
		CoopSession.players.assign(held)
		return problem)


# --- The actions menu ---------------------------------------------------------------------

func _menu(holder: Node) -> ActionsMenuUI:
	var menu := ActionsMenuUI.new(ActionsMenuUI.farm_actions())
	holder.add_child(menu)
	return menu


func _cap(menu: ActionsMenuUI, action: StringName) -> String:
	for button: Button in menu.buttons():
		if button.get_meta(&"action") == action:
			var cap := button.get_node("KeyCap") as Control
			return ScopeTheme.chip_text(cap) if cap.visible else ""
	return "no such row"


func _cap_outside(menu: ActionsMenuUI) -> String:
	for button: Button in menu.buttons():
		var cap := button.get_node("KeyCap") as Control
		if cap.visible and not button.get_global_rect().encloses(cap.get_global_rect()):
			return "%s: its key at %s must lie in the row %s." % [button.text, cap.get_global_rect(), button.get_global_rect()]
		if cap.visible and not is_equal_approx(button.size.x - cap.get_rect().end.x, 8.0):
			return "%s: its key must end 8 px from the row's end, ends %s." % [button.text, button.size.x - cap.get_rect().end.x]
	return ""


func test_each_row_shows_its_key_and_follows_a_changed_one() -> String:
	return await PadStays.new()._pads._on_a_farm(func(holder: Node) -> String:
		var menu: ActionsMenuUI = _menu(holder)
		menu._pad_keys_from_event = true
		menu._pad_keys = false
		menu.open()
		if _cap(menu, &"open_quests") != Controls.key_label(&"open_quests") or _cap(menu, &"open_quests") == "":
			return "Quests must show its key, shows '%s'." % _cap(menu, &"open_quests")
		if _cap(menu, ActionsMenuUI.END_DAY) != "":
			return "The day's end has no key to show, shows '%s'." % _cap(menu, ActionsMenuUI.END_DAY)
		await _frames()
		var outside: String = _cap_outside(menu)
		if outside != "":
			return outside
		# As CHANGE KEYS does it: another key for the action in the InputMap.
		var before: Array[InputEvent] = InputMap.action_get_events(&"open_quests")
		InputMap.action_erase_events(&"open_quests")
		var other := InputEventKey.new()
		other.keycode = KEY_F9
		InputMap.action_add_event(&"open_quests", other)
		menu.open()
		var changed: String = _cap(menu, &"open_quests")
		# A press on the pad names the pad's buttons at once.
		var press := InputEventJoypadButton.new()
		press.button_index = JOY_BUTTON_DPAD_DOWN
		press.pressed = true
		menu._input(press)
		var on_pad: String = _cap(menu, &"survey")
		await _frames()
		var switched_outside: String = _cap_outside(menu)
		# And back to the keys, where the hidden caps grow again.
		var key := InputEventKey.new()
		key.keycode = KEY_F24
		key.pressed = true
		menu._input(key)
		await _frames()
		if switched_outside == "":
			switched_outside = _cap_outside(menu)
		InputMap.action_erase_events(&"open_quests")
		for event: InputEvent in before:
			InputMap.action_add_event(&"open_quests", event)
		menu.close()
		if changed != "F9":
			return "A changed key must show, shows '%s'." % changed
		if switched_outside != "":
			return "After a change of device, " + switched_outside
		return "" if on_pad == Controls.pad_label(&"survey") else "On a pad a row shows the pad's button or none, shows '%s'." % on_pad)


func _headings(menu: ActionsMenuUI) -> Array[String]:
	var out: Array[String] = []
	for row: Dictionary in menu.rows():
		if not row["heading"] in out:
			out.append(row["heading"])
	return out


func test_brams_bay_is_second_in_it_and_last_elsewhere() -> String:
	return await PadStays.new()._pads._on_a_farm(func(holder: Node) -> String:
		var farm := Node3D.new()
		holder.add_child(farm)
		var bay := BramBay.new()
		bay.name = "BramBay"
		farm.add_child(bay)
		bay.owner = farm
		bay.unique_name_in_owner = true
		var layer := CanvasLayer.new()
		farm.add_child(layer)
		var menu: ActionsMenuUI = _menu(layer)
		if _headings(menu).back() != ActionsMenuUI.BAY_HEADING:
			return "Away from it the bay comes last, got %s." % [_headings(menu)]
		bay.set(&"rover_inside", true)
		var there: Array[String] = _headings(menu)
		if there[0] != ActionsMenuUI.DAY_HEADING or there[1] != ActionsMenuUI.BAY_HEADING:
			return "In it the bay comes right after the day, got %s." % [there]
		bay.set(&"rover_inside", false)
		return "")


# --- Trader and bench -----------------------------------------------------------------------

func test_the_trader_says_price_holding_and_why() -> String:
	return await PadStays.new()._pads._on_a_farm(func(holder: Node) -> String:
		var trader := TraderUI.new()
		holder.add_child(trader)
		trader.open()
		var kinds: Array[String] = []
		for i: int in trader._lines.item_count:
			trader._lines.select(i)
			trader._refresh()
			var line: Dictionary = trader._lines.get_item_metadata(i)
			kinds.append(line.kind)
			var why: String = TradeRules.problem(GameState, line, line.kind, 1, GameState.local_player_id, GameClock.get_day_index())
			if trader._why.text != why or trader._trade.disabled != (why != ""):
				return "%s: the line must say '%s', says '%s'." % [line.id, why, trader._why.text]
			if line.kind != "buy" and not trader._held.text.begins_with(SP811.integer(TradeRules.stock(GameState, line.good))):
				return "%s: what is held must show, shows '%s'." % [line.id, trader._held.text]
			if line.kind == "buy" and trader._held.text != "%s CR" % SP811.integer(GameState.credits):
				return "%s: the credits must show, shows '%s'." % [line.id, trader._held.text]
		return "" if "buy" in kinds and "sell" in kinds else "Test setup: %s." % [kinds])


func test_the_bench_shows_one_main_button_and_marks_what_is_short() -> String:
	return await PadStays.new()._pads._on_a_farm(func(holder: Node) -> String:
		GameState.stone = 1  # A Service Bracket takes 2.
		var bench := FabBenchUI.new()
		holder.add_child(bench)
		bench.open()
		if not bench._craft.visible or bench._service.visible:
			return "Fabrication shows Craft alone."
		var cells: Array[Node] = bench._details.get_children()
		var held := cells[5] as Label
		if held.text != "1" or held.get_theme_color(&"font_color") != PaperTheme.WARN or bench._craft_why.text == "" or not bench._craft.disabled:
			return "One stone of two is short: '%s', '%s'." % [held.text, bench._craft_why.text]
		GameState.stone = 2
		GameState.workshop_changed.emit()
		held = bench._details.get_child(5) as Label
		if held.text != "2" or held.get_theme_color(&"font_color") != PaperTheme.GOOD or bench._craft_why.text != "" or bench._craft.disabled:
			return "Two stones are enough: '%s', '%s'." % [held.text, bench._craft_why.text]
		bench._tabs.current_tab = 1
		return "" if bench._service.visible and not bench._craft.visible else "Mechanics shows its own button alone.")


# --- The shuttle ------------------------------------------------------------------------------

func test_each_place_has_a_card_with_its_window_and_its_price() -> String:
	return await PadStays.new()._pads._on_a_farm(func(holder: Node) -> String:
		var ui := ShuttleUI.new()
		holder.add_child(ui)
		ui.open()
		var cards: Array = ui._moon_cards.values() + [ui._exp_card] + ui._haul_rows.values()
		if cards.size() != Shuttle.MOONS.size() + 1 + Shuttle.HAULS.size():
			return "A card for each place, got %d." % cards.size()
		for card: ShuttleUI.PlaceCard in cards:
			if card.price.text in ["", "0 CR"] or ScopeTheme.chip_text(card.chip) == "" or card.lines.get_child_count() == 0:
				return "%s: price '%s', chip '%s', %d lines." % [card.title.text, card.price.text, ScopeTheme.chip_text(card.chip), card.lines.get_child_count()]
			if not card.column.is_ancestor_of(card.book):
				return "%s: its Book button belongs in its card." % card.title.text
		# Twice a second it looks again: the same words must not build new labels.
		var before: Array = (cards[0] as ShuttleUI.PlaceCard).lines.get_children() + ui._lines.get_children()
		ui._refresh()
		var after: Array = (cards[0] as ShuttleUI.PlaceCard).lines.get_children() + ui._lines.get_children()
		return "" if before == after else "A look that finds nothing new must keep its labels.")


## In the game the pump's screen is made in code, and it lay in the top left corner.
func test_the_pump_stands_in_the_middle() -> String:
	var pads: RefCounted = PadStays.new()
	return await pads._on_a_late_farm(func(holder: Node) -> String:
		var panel: Control = await pads._open("Farm fuel pump", holder)
		await _frames()
		var shell := _varied(panel, ScopeTheme.SHELL)[0] as Control
		var off: Vector2 = shell.get_global_rect().get_center() - panel.get_viewport_rect().get_center()
		return "" if off.length() < 2.0 else "It is %s off the middle." % off)
