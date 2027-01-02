class_name QuestsUI
extends Control
## The quests view (docs/design/quests_levels_story.md section 5.5, build step
## 7): the player's open quests, each with its giver, its title and the step to
## do next, then the ones done. O opens and closes it on the farm, in the dome
## and in the tunnels, as K does the skills view, but not while another panel is open.
## It is a page of the field notebook (PaperTheme), each card in its giver's color. It
## only shows what QuestLog reads from the farm, so a guest sees the host's word.

const TEXT: Color = PaperTheme.INK
const DIM: Color = PaperTheme.MUTED
## The picture beside each heading, by QuestLog's key for the section.
const PICTURES: Dictionary[String, Array] = {
	"story": [&"rocket", PaperTheme.LILAC], "lab": [&"dial", PaperTheme.BLUE], "personal": [&"heart", PaperTheme.PEACH],
	"first": [&"lens", PaperTheme.MINT], "daily": [&"clock", PaperTheme.GREEN], QuestLog.OTHER: [&"paper", PaperTheme.HONEY],
}
## [PLACEHOLDER] words.
const TITLE: String = "QUESTS"
const NONE_OPEN: String = "No open quests. New ones can come when the next day starts."
const DONE_TITLE: String = "DONE"
const KEEPSAKES_TITLE: String = "KEEPSAKES"
## Every panel that takes the whole screen joins this group when it is made.
const MODAL_GROUP: StringName = &"modal_panel"
const MORE: String = "+%s more"
## [PLACEHOLDER] The tag on a quest not seen yet.
const NEW_TAG: String = "NEW"
## [PLACEHOLDER] The edge of the pinned quest: amber, so the plum focus ring around it still shows.
static var pin_edge: Color = ScopeTheme.AMBER.darkened(0.15)
## [PLACEHOLDER] The tag on the pinned quest.
const PINNED_TAG: String = "PINNED"
## [PLACEHOLDER] The button on the quest the phone brought up by itself (QuestGuide.suggested).
const NOT_NOW: String = "Not now"
## [PLACEHOLDER] Hint at the top of the quest list.
const PIN_HINT: String = "Press %s on a quest to pin it."
## [PLACEHOLDER] The switch for the pinned quest's arrow on the farm (QuestGuide).
const WAY_ON: String = "SHOW THE WAY: ON"
const WAY_OFF: String = "SHOW THE WAY: OFF"

const LIST_HEIGHT: float = 520.0
const MIN_LIST: float = 120.0
## The round picture at the left of a card [PLACEHOLDER].
const WHO_PX: float = 46.0

var _rows: VBoxContainer
var _close_button: Button
var _way_button: Button
## What had the focus when the view opened: it gets it back.
var _focus_before: Control
## The open rows the list showed last.
var _open_rows: Array = []
var _glyph: Label
var _visit: int = 0
var _skipping: String = ""
var _scroll: ScrollContainer
var _shell: PanelContainer
var _next_quests: Label


func _ready() -> void:
	add_to_group(MODAL_GROUP)
	theme = PaperTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(980, 0)
	center.add_child(panel)
	_shell = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	header.theme_type_variation = ScopeTheme.HEADER
	var title := Label.new()
	title.text = TITLE
	title.theme_type_variation = ScopeTheme.TITLE
	header.add_child(title)
	PaperTheme.dress_title(title, &"star", PaperTheme.HONEY)
	column.add_child(header)
	var glass := PanelContainer.new()
	glass.theme_type_variation = ScopeTheme.GLASS
	column.add_child(glass)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, LIST_HEIGHT)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	glass.add_child(scroll)
	_scroll = scroll
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override(&"separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	FieldPanel.ring_room(scroll).add_child(_rows)
	_next_quests = _text("", DIM, 16)
	_next_quests.name = &"NextQuests"
	_next_quests.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	column.add_child(_next_quests)
	_close_button = Button.new()
	_close_button.text = "CLOSE  (%s or %s)" % [Controls.key_label(&"open_quests"), Controls.key_label(&"ui_cancel")]
	_close_button.add_theme_font_size_override(&"font_size", 22)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	_close_button.pressed.connect(close)
	_glyph = ScopeTheme.badge(&"ui_cancel")
	PaperTheme.ink_badge(_glyph)
	_close_button.add_child(_glyph)
	var foot := HBoxContainer.new()
	column.add_child(foot)
	_way_button = Button.new()
	_way_button.name = &"ShowTheWay"
	_way_button.text = WAY_ON if GameSettings.show_the_way() else WAY_OFF
	_way_button.add_theme_font_size_override(&"font_size", 22)
	_color_way()
	_way_button.pressed.connect(_on_way_pressed)
	foot.add_child(_way_button)
	foot.add_child(_close_button)
	# By hand: the search by position finds a card of the list first.
	_close_button.focus_neighbor_left = _close_button.get_path_to(_way_button)
	_way_button.focus_neighbor_right = _way_button.get_path_to(_close_button)
	GameState.farm_loaded.connect(_farm_loaded)
	GameState.quests_changed.connect(_on_changed)
	# Wait for the preview's cache to be cleared by the same farm signals.
	GameState.quests_changed.connect(_refresh_next_quests, CONNECT_DEFERRED)
	GameState.lab_xp_changed.connect(_refresh_next_quests, CONNECT_DEFERRED)
	GameState.credibility_changed.connect(_refresh_next_quests.unbind(1), CONNECT_DEFERRED)
	GameState.skill_leveled.connect(_refresh_next_quests.unbind(3), CONNECT_DEFERRED)
	GameState.npc_moods_changed.connect(_refresh_next_quests, CONNECT_DEFERRED)
	GameState.tractor_job_changed.connect(_on_changed)
	# The contract's run is a count the list shows.
	GameState.credibility_changed.connect(_on_changed.unbind(1))
	QuestPin.add_listener(_on_changed)
	get_viewport().size_changed.connect(_fit)
	hide()


## The list is as tall as the screen allows, down to a few rows that scroll: the foot row always
## stays whole on the screen, at any text size.
func _fit() -> void:
	if _scroll == null:
		return
	var chrome: float = _shell.get_combined_minimum_size().y - _scroll.custom_minimum_size.y
	var room: float = get_viewport_rect().size.y - 16.0
	_scroll.custom_minimum_size.y = clampf(room - chrome, MIN_LIST, LIST_HEIGHT)


func _exit_tree() -> void:
	QuestPin.remove_listener(_on_changed)


func _process(_delta: float) -> void:
	if visible:
		ScopeTheme.refresh_badge(_glyph)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var toggled: bool = event.is_action_pressed(&"open_quests")
	if not visible:
		# Not over another panel: it has the keys while it is open.
		if toggled and not other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	if toggled or event.is_action_pressed(&"ui_cancel"):
		close()
	# As in SkillsUI: no key press reaches the farm behind the view.
	if key != null or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func open() -> void:
	_focus_before = get_viewport().gui_get_focus_owner()
	show()
	_refresh_next_quests()
	_fit()
	_refresh()
	_close_button.grab_focus()


## Hides the view and gives the focus back to what had it before open().
func close() -> void:
	_visit += 1
	_skipping = ""
	if visible:
		# What the player has now looked at is no longer new.
		QuestSeen.mark_seen(_open_rows)
	hide()
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	elif _close_button.has_focus():
		_close_button.release_focus()


## Whether a panel that takes the screen is open: any node of MODAL_GROUP shown
## in the tree. `except` (this view) is not looked at.
static func other_panel_open(tree: SceneTree, except: Node = null) -> bool:
	for node: Node in tree.get_nodes_in_group(MODAL_GROUP):
		if node != except and node is CanvasItem and (node as CanvasItem).is_visible_in_tree():
			return true
	return false


func _farm_loaded() -> void:
	_open_rows.clear()
	close()


func _on_changed() -> void:
	if visible:
		_refresh()


func _refresh_next_quests() -> void:
	if visible:
		var soon: Dictionary = NextQuests.lines(GameState, GameState.local_player_id)
		_next_quests.text = soon.text if soon.why == "" else "%s\n%s" % [soon.text, soon.why]


func _on_way_pressed() -> void:
	GameSettings.set_show_the_way(not GameSettings.show_the_way())
	_way_button.text = WAY_ON if GameSettings.show_the_way() else WAY_OFF
	_color_way()
	QuestPin.refresh()  # the opening quests are guided only while it is on


## Green while it is on, as paper while it is off. Its words say so too.
func _color_way() -> void:
	PaperTheme.tint(_way_button, PaperTheme.GREEN if GameSettings.show_the_way() else NotebookPaper.PAPER)


func _refresh() -> void:
	# A rebuild must not strand a pad: remember which stop had the focus.
	var focused: int = -1
	var focused_quest_id: String = ""
	var stops: Array[Node] = _rows.get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).focus_mode == Control.FOCUS_ALL)
	var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	# The button on a card stands for its card.
	var on_not_now: bool = owner != null and owner.has_meta(&"not_now")
	if on_not_now:
		owner = owner.get_meta(&"not_now")
	if owner != null:
		focused = stops.find(owner)
		if focused >= 0:
			focused_quest_id = _stop_key(owner)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var lists: Dictionary = QuestLog.of(GameState, GameState.local_player_id)
	var open_rows: Array = lists[QuestLog.OPEN]
	_open_rows = open_rows
	var done_rows: Array = lists[QuestLog.DONE]
	if not open_rows.is_empty():
		_rows.add_child(_text(PIN_HINT % Controls.key_label(&"ui_accept"), DIM, 16))
	var job: Dictionary = QuestLog.tractor_job_card(GameState, GameState.local_player_id)
	if not job.is_empty():
		_rows.add_child(_job_card(job))
	elif open_rows.is_empty():
		_rows.add_child(_text(NONE_OPEN, TEXT, 20))
	var pinned_id: String = QuestPin.pinned()
	var grouped: Dictionary = QuestLog.sections(open_rows, pinned_id)
	var brought_up: String = QuestGuide.followed(GameState, GameState.local_player_id)
	if brought_up == pinned_id:
		brought_up = ""
	# The pinned card is first, above the headings [ASSUMPTION].
	if not (grouped["pinned"] as Dictionary).is_empty():
		_rows.add_child(_card(grouped["pinned"], true))
	for section: Dictionary in grouped["sections"]:
		var heading: Label = _heading(str(section["title"]), str(section["key"]))
		heading.name = "Heading_%s" % section["key"]
		_rows.add_child(heading)
		for row: Dictionary in section["rows"]:
			_rows.add_child(_card(row, false, brought_up != "" and str(row.get("id", "")) == brought_up))
	# DONE and KEEPSAKES are focus stops too, so a pad or keys can scroll to them.
	if not done_rows.is_empty():
		var done: VBoxContainer = VBoxContainer.new()
		done.add_child(PaperTheme.heading(DONE_TITLE, &"badge", PaperTheme.GREEN))
		var latest: Dictionary = QuestLog.latest_done(done_rows)
		for row: Dictionary in latest["rows"]:
			var reward: String = str(row.get("reward", ""))
			var line: String = "    " + QuestLog.title_text(row) + ("" if reward == "" else "  -  " + reward)
			done.add_child(_text(line, DIM, 16))
		if int(latest["more"]) > 0:
			done.add_child(_text("    " + MORE % SP811.integer(int(latest["more"])), DIM, 16))
		_rows.add_child(_stop(done, &"DoneStop", PaperTheme.GREEN))
	# The keepsakes this player holds, as the shelf in the dome shows them.
	var kept: Array[String] = QuestEngine.keepsakes_of(GameState, GameState.local_player_id)
	if not kept.is_empty():
		var shelf: VBoxContainer = VBoxContainer.new()
		shelf.add_child(PaperTheme.heading(KEEPSAKES_TITLE, &"case", PaperTheme.PEACH))
		for id: String in kept:
			shelf.add_child(_text("    " + QuestEngine.keepsake_name(id), DIM, 16))
		_rows.add_child(_stop(shelf, &"KeepsakesStop", PaperTheme.PEACH))
	var now: Array[Node] = _rows.get_children().filter(func(n: Node) -> bool: return n is Control and (n as Control).focus_mode == Control.FOCUS_ALL)
	# A long list runs past the scroll area, so up from CLOSE (and down from the
	# last stop) are joined by hand: the search by position would not find them.
	if now.is_empty():
		_close_button.focus_neighbor_top = NodePath()
		_way_button.focus_neighbor_top = NodePath()
	else:
		var last: Control = now[now.size() - 1] as Control
		_close_button.focus_neighbor_top = _close_button.get_path_to(last)
		_way_button.focus_neighbor_top = _way_button.get_path_to(last)
		last.focus_neighbor_bottom = last.get_path_to(_close_button)
	for i: int in now.size():
		_join_not_now(now[i] as Control, now[i - 1] as Control if i > 0 else null, now[i + 1] as Control if i + 1 < now.size() else _close_button)
	if focused >= 0:
		var target: Control = null
		if focused_quest_id != "":
			for node: Node in now:
				if _stop_key(node) == focused_quest_id:
					target = node as Control
					break
		if target != null:
			var not_now: Button = _not_now_of(target)
			(not_now if on_not_now and not_now != null and not not_now.disabled else target).grab_focus()
		elif not now.is_empty():
			(now[mini(focused, now.size() - 1)] as Control).grab_focus()
		else:
			_close_button.grab_focus()


## A block of text a pad or the keys can stop on (and so scroll to), with the big ring.
func _stop(content: Control, stop_name: StringName, color: Color) -> PanelContainer:
	var holder := PanelContainer.new()
	holder.name = stop_name
	holder.theme_type_variation = ScopeTheme.CARD
	PaperTheme.paint(holder, color)
	holder.focus_mode = Control.FOCUS_ALL
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(content)
	_add_ring(holder)
	return holder


func _add_ring(holder: PanelContainer) -> void:
	var ring := Panel.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The ring has the card's inside to fill: it reaches out around the card's own edge.
	var border: StyleBoxFlat = PaperTheme.ring()
	border.set_expand_margin_all(holder.get_theme_stylebox(&"panel").content_margin_left + 4.0)
	ring.add_theme_stylebox_override(&"panel", border)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.name = &"FocusRing"
	ring.hide()
	holder.add_child(ring)
	holder.focus_entered.connect(ring.show)
	holder.focus_exited.connect(ring.hide)


func _text(text: String, color: Color, size: int) -> Label:
	return PlanBoardUI._label(text, color, size)


func _heading(words: String, key: String) -> Label:
	var look: Array = PICTURES.get(key, PICTURES[QuestLog.OTHER])
	return PaperTheme.heading(words, look[0], look[1])


## The color of who asks: as in the letters for the people who write, else one that is always theirs.
static func giver_color(giver: String) -> Color:
	for who: String in Letters.COLORS:
		if who.to_upper() == giver:
			return Letters.COLORS[who]
	return NotebookSticker.COLOURS[posmod(giver.hash(), NotebookSticker.COLOURS.size())]


## Paints a card and puts its picture left of what it says. Returns the column for the words.
func _dress(card: PanelContainer, color: Color, picture: PaperSticker) -> VBoxContainer:
	PaperTheme.paint(card, color)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 14)
	card.add_child(row)
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(picture)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(inner)
	return inner


## One open quest as a card on the sheet: who asks, title, PINNED / NEW chips, the next step.
## It takes the focus (the big ring), so a pad can walk the list; pressing
## ui_accept or clicking pins/unpins it on the phone HUD.
## `can_wait` puts the "Not now" button on it.
func _card(row: Dictionary, is_pinned: bool = false, can_wait: bool = false) -> PanelContainer:
	var quest_id: String = str(row.get("id", ""))
	var card := PanelContainer.new()
	card.theme_type_variation = ScopeTheme.CARD
	card.focus_mode = Control.FOCUS_ALL
	var fresh: bool = QuestSeen.is_new(row)
	card.set_meta(&"new", fresh)
	card.set_meta(&"quest_id", quest_id)
	var giver: String = str(row.get("giver", ""))
	var first: bool = row.get("kind") == "first"
	var color: Color = PaperTheme.MINT if first else giver_color(giver)
	var inner: VBoxContainer = _dress(card, color, PaperSticker.new(&"lens", color, WHO_PX) if first else PaperSticker.of_person(giver, color, WHO_PX))
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override(&"separation", 12)
	inner.add_child(top)
	var title := _text(QuestLog.title_text(row), TEXT, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	if is_pinned:
		var edge := card.get_theme_stylebox(&"panel") as StyleBoxFlat
		edge.border_color = pin_edge
		edge.set_border_width_all(4)
		var pin_tag: PanelContainer = _tag(PINNED_TAG, PaperTheme.HONEY)
		pin_tag.name = &"PinTag"
		pin_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pin_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(pin_tag)
	if fresh:
		var tag: PanelContainer = _tag(NEW_TAG, PaperTheme.PEACH)
		tag.name = &"NewTag"
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(tag)
	if can_wait or first:
		var not_now: Button = ScopeTheme.button("Skip for good, no reward" if first else NOT_NOW, 18)
		PaperTheme.tint(not_now, NotebookPaper.PAPER, 16.0, 16.0)
		not_now.name = &"NotNow"
		not_now.set_meta(&"not_now", card)
		if first:
			not_now.pressed.connect(_skip.bind(quest_id))
			if _skipping == quest_id:
				not_now.text = "Waiting for host"
				not_now.disabled = true
				FieldPanel.says_why(not_now)
		else:
			not_now.pressed.connect(_on_not_now.bind(quest_id, card))
		card.set_meta(&"not_now_button", not_now)
		top.add_child(not_now)
	var instruction: Label = _text(QuestLog.step_text(row), DIM, 16)
	if first:
		instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(instruction)
	if quest_id in ["somethings_biting", "daily_rill_river", "the_old_one", "pucker_up"] and str(row.step).begins_with("Catch") and not GameState.fishing_poles.has(GameState.local_player_id):
		inner.add_child(_text(Fishing.NEED_POLE, DIM, 16))
	_add_ring(card)
	card.gui_input.connect(_on_card_gui_input.bind(quest_id, card))
	return card


static func _tag(words: String, color: Color) -> PanelContainer:
	var out: PanelContainer = FieldPanel.chip()
	FieldPanel.set_chip(out, words, color)
	return out


## Its card takes the focus first: the button goes with the rebuild.
func _on_not_now(quest_id: String, card: PanelContainer) -> void:
	card.grab_focus()
	QuestPin.decline(quest_id)


func _skip(quest_id: String) -> void:
	if _skipping != "" or not visible:
		return
	var visit: int = _visit
	# The host's answer is at once and redraws the page by itself; only a guest waits.
	if FarmCommands.guest:
		_skipping = quest_id
		_refresh.call_deferred()
	var reason: String = await FarmCommands.request(&"skip_first", [quest_id])
	if visit != _visit:
		return
	var waited: bool = _skipping != ""
	_skipping = ""
	if reason != "":
		GameState.phone_message.emit(reason)
	elif QuestPin.pinned() == quest_id:
		QuestPin.unpin()
	if waited or reason != "":
		_on_changed()


func _not_now_of(card: Control) -> Button:
	return card.get_meta(&"not_now_button") as Button if card.has_meta(&"not_now_button") else null


## Right goes from a card to its button and left back; up and down leave it as they leave the card.
func _join_not_now(card: Control, above: Control, below: Control) -> void:
	var button: Button = _not_now_of(card)
	if button == null:
		return
	card.focus_neighbor_right = card.get_path_to(button)
	button.focus_neighbor_left = button.get_path_to(card)
	button.focus_neighbor_right = button.get_path_to(button)
	button.focus_neighbor_top = button.get_path_to(above if above != null else card)
	button.focus_neighbor_bottom = button.get_path_to(below)


## What a focus stop is known by across a rebuild: a quest's id, else its name.
func _stop_key(node: Node) -> String:
	var quest_id: String = str(node.get_meta(&"quest_id", ""))
	return quest_id if quest_id != "" else str(node.name)


## The earn-the-tractor job above the quests: a focus stop, but not a quest, so it
## cannot be pinned.
func _job_card(job: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = &"TractorJobCard"
	card.theme_type_variation = ScopeTheme.CARD
	card.focus_mode = Control.FOCUS_ALL
	var inner: VBoxContainer = _dress(card, PaperTheme.GREEN, PaperSticker.new(&"wheel", PaperTheme.GREEN, WHO_PX))
	inner.add_child(_text(str(job["title"]), TEXT, 20))
	var step: Label = _text(str(job["step"]), DIM, 16)
	step.name = &"JobStep"
	inner.add_child(step)
	_add_ring(card)
	card.gui_input.connect(_on_job_gui_input.bind(card))
	return card


func _on_job_gui_input(event: InputEvent, card: PanelContainer) -> void:
	var clicked: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"ui_accept"):
		if not card.has_focus():
			card.grab_focus()
		card.accept_event()


func _on_card_gui_input(event: InputEvent, quest_id: String, card: PanelContainer) -> void:
	var clicked: bool = event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
	if clicked or event.is_action_pressed(&"ui_accept"):
		if not card.has_focus():
			card.grab_focus()
		card.accept_event()
		QuestPin.toggle(quest_id)
