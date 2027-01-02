class_name NotebookUI
extends Control
## The field notebook: a ring-bound book open at two ruled pages (NotebookPaper), with a
## colored tab for each collection. It shows what is found, how many there are, and "???"
## with a hint for the rest.
## A long list runs on over the next sheets, so nothing scrolls: LB and RB turn a sheet.
## The actions menu opens it on the farm and in the dome (no key is free for it). It only
## reads GameState (Notebook works out the pages) and saves nothing; a co-op guest sees what
## the host has synced. Every word, size, colour and number here is a [PLACEHOLDER].

const ACTION: StringName = &"open_notebook"
## Turn a sheet: LB and RB on a pad, and the same two actions' keys.
const PAGE_BACK: StringName = &"setpoint_down"
const PAGE_ON: StringName = &"setpoint_up"
const HOW_TO_LINE: String = "%s and %s turn the page."
const FOUND_LINE: String = "%s of %s found"
## Under a section's title: how many, and whose list it is.
const SECTION_LINE: String = "%s of %s, %s"
const MORE: String = "%s, more"
const NUMBER_LINE: String = "%s / %s"
## On a full page. Only a stamp: a reward would have to be saved.
const STAMP_TEXT: String = "PAGE\nFULL!"
const BACK_TEXT: String = "< back"
const ON_TEXT: String = "next >"
## The handwriting: Patrick Hand, OFL (assets/fonts/patrickhand/OFL.txt), with the engine's font behind it.
const HAND_FONT: String = "res://assets/fonts/patrickhand/PatrickHand-Regular.ttf"
const INK: Color = NotebookSticker.INK
const INK_SOFT: Color = Color("#74636E")
const PENCIL: Color = Color("#7E7667")
const HIGHLIGHTER: Color = Color("#FFF2A0")
const NOTE: Color = Color("#FFE98F")
const STAMP_INK: Color = Color("#B4508C")
## One colour per tab, in page order. The wheat is the story tab; gauge blocks keep the last blue.
const TAB_COLOURS: Array[Color] = [
	Color("#BFE0EE"), Color("#AEE2D8"), Color("#DEC8EC"), Color("#F9D3A8"),
	Color("#CFE3B4"), Color("#F7C6C0"), NOTE, Color("#FDE7C7"), Color("#C9D3F2"),
]
## The sticker beside each section's lines. The fish tab can also hold fry and two kinds of notes.
const STICKERS: Dictionary[StringName, Array] = {
	Notebook.FISH: [&"fish", &"star", &"star", &"star"], Notebook.DEEP: [&"fish"], Notebook.REGISTER: [&"fish"], Notebook.SPIDERS: [&"spider"], Notebook.RECIPES: [&"pot"],
	Notebook.ANIMALS: [&"paw", &"heart", &"lamp", &"paw"], Notebook.COLONY: [&"log", &"weight", &"house", &"log", &"sock", &"heart", &"star", &"lamp", &"pot", &"star", &"heart", &"weight", &"heart", &"star", &"lamp", &"heart", &"weight", &"star", &"lamp", &"star", &"heart", &"log", &"heart", &"log", &"castle"], Notebook.STORY: [&"frame"],
	Notebook.JOKES: [&"star", &"log"], Notebook.BLOCKS: [&"block"],
}
const ROW_SIZE: Vector2 = Vector2(NotebookPaper.PAGE.x - NotebookPaper.MARGIN - 22.0, NotebookPaper.LINE - 4.0)

static var _hand: Font

var _page: StringName = Notebook.FISH
var _species: Array = []
var _marks: Dictionary = {}  # The favorite marks drawn on the open page.
## Which sheet of the page is open, from 0. Each shows two leaves, left and right.
var _sheet: int = 0
var _sheets: int = 1
## A rebuild is already queued for the end of this frame.
var _dirty: bool = false
var _tab_buttons: Dictionary[StringName, Button] = {}
var _tabs: HBoxContainer
var _paper: NotebookPaper
var _over: Control
var _leaves: Control
var _found: Label
var _stamp: Label
var _how_to: Label
var _number: Label
var _back_button: Button
var _on_button: Button
var _close_button: Button
## The open sheet's rows in order: the left page's, then the right page's.
var _rows: Array[Control] = []
var _focus_before: Control
var _blocked_before: bool = false
## True while this open book is what blocked the rover, so hiding it gives that back.
var _holding: bool = false
## The chapter card over this book, and which chapter's row to focus once the card has left.
var _story_card: ChapterCard
var _story_id: String = ""
## A rebuild is waiting, and should put the focus on `_story_id` after the card has gone.
var _story_focus_pending: bool = false
## True once this book has started to leave the tree. A child's exit runs first, and must not
## focus a row that is about to go with it.
var _leaving: bool = false


## Godot's own font stands in for a character the handwriting lacks, and for a missing file.
static func hand_font() -> Font:
	if _hand == null:
		var file: Font = load(HAND_FONT) as Font if ResourceLoader.exists(HAND_FONT) else null
		if file == null:
			return ThemeDB.fallback_font
		var out := FontVariation.new()
		out.base_font = file
		out.fallbacks = [ThemeDB.fallback_font]
		_hand = out
	return _hand


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_paper = NotebookPaper.new()
	center.add_child(_paper)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(NotebookPaper.COVER + 40.0, 0)
	_tabs.size.y = NotebookPaper.TOP + 2.0
	_tabs.add_theme_constant_override(&"separation", 6)
	_paper.add_child(_tabs)
	_leaves = Control.new()
	_leaves.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(_leaves)
	_add_note()
	_add_stamp()
	var foot: float = NotebookPaper.TOP + NotebookPaper.PAGE.y - 44.0
	_back_button = _paper_button(BACK_TEXT, NotebookPaper.PAPER, false)
	_back_button.position = NotebookPaper.page_at(0) + Vector2(NotebookPaper.MARGIN, 0)
	_back_button.position.y = foot
	_back_button.pressed.connect(_turn.bind(-1))
	_paper.add_child(_back_button)
	_on_button = _paper_button(ON_TEXT, NotebookPaper.PAPER, false)
	_on_button.position = Vector2(NotebookPaper.page_at(1).x + NotebookPaper.PAGE.x - 112.0, foot)
	_on_button.pressed.connect(_turn.bind(1))
	_paper.add_child(_on_button)
	_number = _words("", INK_SOFT, 20)
	_number.position = Vector2(NotebookPaper.page_at(1).x, foot + 6.0)
	_number.size = Vector2(NotebookPaper.PAGE.x, 28)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paper.add_child(_number)
	# The turning sheet and the wire lie over the words.
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(func() -> void: _paper.draw_over(_over))
	_paper.draw.connect(_over.queue_redraw)
	_paper.add_child(_over)
	var strip: float = NotebookPaper.TOP + NotebookPaper.PAGE.y + 8.0
	_how_to = _words("", NotebookPaper.PAPER, 22)
	_how_to.position = Vector2(NotebookPaper.COVER + 10.0, strip + 2.0)
	_paper.add_child(_how_to)
	_close_button = _paper_button("", NotebookPaper.PAPER, false)
	PhoneZoom.tall(_back_button)
	PhoneZoom.tall(_on_button)
	# Tall, it would cover "next" at the right, so a small window has it under the rings.
	PhoneZoom.tall(_close_button, (NotebookPaper.SIZE.x - 190.0) / 2.0)
	_close_button.position = Vector2(NotebookPaper.SIZE.x - NotebookPaper.COVER - 190.0, strip)
	_close_button.custom_minimum_size.x = 190.0
	_close_button.pressed.connect(close)
	_paper.add_child(_close_button)
	# What the pages show changes with these. The story rows follow the signals of their chapters too.
	for changed: Signal in [GameState.cooking_changed, GameState.pets_changed, GameState.fetch_changed, GameState.animals_changed,
			GameState.house_changed, GameState.blocks_changed, GameState.farm_loaded,
			GameState.certainty_changed, GameState.oirm_changed, GameState.larder_changed, GameState.line_changed,
			GameState.burrow_end_changed, GameState.fish_paid_changed, GameState.crockery_changed, GameState.old_shapes_changed, GameState.snow_play_changed, GameState.false_weights_changed, GameState.forage_changed, GameState.stray_cases_changed, GameState.socks_changed,
			GameState.skipping_changed, GameState.gnats_changed, GameState.kites_changed, GameState.star_pictures_changed, GameState.lamps_changed, GameState.slab_changed, GameState.suits_changed, GameState.nails_changed, GameState.echo_changed, GameState.chimes_changed, GameState.bottles_changed, GameState.castles_changed]:
		changed.connect(_on_changed)
	# Talk, gifts and moods change often; only a new favorite mark on this page changes the book.
	GameState.npc_moods_changed.connect(_on_moods_changed)
	GameState.enclosures_changed.connect(_on_tanks_changed)
	# Both carry an argument this page does not read.
	GameState.walk_areas_changed.connect(_on_changed.unbind(1))
	GameState.credibility_changed.connect(_on_changed.unbind(1))
	# A CanvasLayer child stays drawn when this Control hides, so the card has to close too.
	hidden.connect(_on_hidden)
	tree_exiting.connect(func() -> void: _leaving = true)
	_sync_tabs()
	hide()


func _sync_tabs() -> void:
	var deep: bool = Fishing.knows_deep_water(GameState, GameState.local_player_id)
	if not _tab_buttons.is_empty() and _tab_buttons.has(Notebook.DEEP) == deep:
		return
	var pages: Array[Dictionary] = Notebook.PAGES.duplicate()
	if deep:
		pages.insert(2, {"id": Notebook.DEEP, "label": "Deep water"})
	elif _page == Notebook.DEEP:
		_page = Notebook.FISH
		_sheet = 0
	var on_tab: bool = get_viewport().gui_get_focus_owner() in _tab_buttons.values()
	for tab: Button in _tab_buttons.values():
		_tabs.remove_child(tab)
		tab.queue_free()
	_tab_buttons.clear()
	var group := ButtonGroup.new()
	var ring := ScopeTheme.focus_box(12)
	ring.draw_center = false
	ring.shadow_size = 0
	for i: int in pages.size():
		var entry: Dictionary = pages[i]
		var colour: Color = Color("9ee1de") if entry.id == Notebook.DEEP else TAB_COLOURS[Notebook.PAGES.find(entry)]
		var button: Button = _paper_button(sentence(entry["label"]), colour, true)
		button.add_theme_stylebox_override(&"focus", ring)
		button.add_theme_font_size_override(&"font_size", 19 if deep else 21)
		button.name = "Tab_%s" % entry["id"]
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_vertical = Control.SIZE_SHRINK_END
		button.pressed.connect(_select.bind(entry["id"]))
		_tabs.add_child(button)
		_tab_buttons[entry["id"]] = button
	_tab_buttons[_page].button_pressed = true
	if on_tab:
		_tab_buttons[_page].grab_focus()


## A sticky note on the left page with the whole tab's count.
func _add_note() -> void:
	var note := Panel.new()
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper: StyleBoxFlat = ScopeTheme.box(NOTE, NOTE, 0, 2, 0)
	paper.shadow_color = Color(0, 0, 0, 0.2)
	paper.shadow_size = 4
	paper.shadow_offset = Vector2(2, 3)
	note.add_theme_stylebox_override(&"panel", paper)
	note.size = Vector2(150, 62)
	note.position = NotebookPaper.page_at(0) + Vector2(NotebookPaper.PAGE.x - 186.0, 14)
	note.rotation = 0.05
	_paper.add_child(note)
	_found = _words("", INK, 24)
	_found.name = &"Found"
	_found.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_found.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_found.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.add_child(_found)


func _add_stamp() -> void:
	_stamp = _words(STAMP_TEXT, STAMP_INK, 26)
	_stamp.name = &"Stamp"
	_stamp.add_theme_stylebox_override(&"normal", ScopeTheme.box(Color(STAMP_INK, 0.08), STAMP_INK, 4, 40, 8))
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.add_theme_constant_override(&"line_spacing", -6)
	_stamp.size = Vector2(112, 76)
	_stamp.position = NotebookPaper.page_at(1) + Vector2(NotebookPaper.PAGE.x - 170.0, 10)
	_stamp.rotation = -0.16
	_paper.add_child(_stamp)


static func _words(text: String, colour: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", hand_font())
	label.add_theme_color_override(&"font_color", colour)
	label.add_theme_font_size_override(&"font_size", font_size)
	return label


## A paper tab (rounded at the top only) or a small paper key.
static func _paper_button(text: String, colour: Color, tab: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override(&"font", hand_font())
	button.add_theme_font_size_override(&"font_size", 24)
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var open: bool = tab and state in [&"pressed", &"hover_pressed"]
		var face: Color = NotebookPaper.PAPER if open else colour.lightened(0.35) if state == &"hover" else colour
		var box: StyleBoxFlat = ScopeTheme.box(face, INK_SOFT if not tab else colour.darkened(0.25), 2, 12, 4)
		box.content_margin_left = 14
		box.content_margin_right = 14
		if tab:
			box.corner_radius_bottom_left = 0
			box.corner_radius_bottom_right = 0
			box.border_width_bottom = 0
			# The open tab stands taller and runs into its page.
			box.content_margin_top = 9 if open else 4
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override(&"focus", ScopeTheme.focus_box(12))
	for colour_name: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(colour_name, INK)
	return button


## "ANIMALS AND PETS" as it is written by hand: "Animals and pets".
static func sentence(title: String) -> String:
	return title.left(1).to_upper() + title.substr(1).to_lower()


func _process(_delta: float) -> void:
	if visible:
		_name_keys()


## The keys follow the device, as the phone's buttons do.
func _name_keys() -> void:
	_how_to.text = HOW_TO_LINE % [Controls.prompt(PAGE_BACK), Controls.prompt(PAGE_ON)]
	_close_button.text = "CLOSE  (%s)" % Controls.prompt(&"ui_cancel")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		# Not over another panel.
		if event.is_action_pressed(ACTION) and not QuestsUI.other_panel_open(get_tree(), self):
			get_viewport().set_input_as_handled()
			open()
		return
	# The card's own _input takes the keys. This is only for one that got past it.
	if _story_up():
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(ACTION) or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(PAGE_BACK):
		_turn(-1)
	elif event.is_action_pressed(PAGE_ON):
		_turn(1)
	# No key or pad press reaches the farm behind the notebook.
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


## A notebook of its own over `parent`'s panels, open at `page`; it is gone once closed.
static func open_at(parent: Node, page: StringName) -> NotebookUI:
	var book := NotebookUI.new()
	book._page = page
	parent.add_child(book)
	book.open()
	book.hidden.connect(book.queue_free)
	return book


func open() -> void:
	# Opening again while open must not save our own block as the old state.
	if not visible:
		_blocked_before = RoverController.input_blocked
		_focus_before = get_viewport().gui_get_focus_owner()
		_holding = true
	RoverController.input_blocked = true
	_name_keys()
	show()
	_refresh()
	# A card already up keeps the focus. Its row is not reachable until it closes.
	if not _story_up():
		_tab_buttons[_page].grab_focus()


## Hides the notebook and gives the focus back to what had it before open().
func close() -> void:
	var was: bool = visible
	hide()
	if not was:
		return
	var before: Control = _focus_before
	_focus_before = null
	if is_instance_valid(before) and before.is_inside_tree() and before.is_visible_in_tree():
		before.grab_focus()
	else:
		var owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if owner != null and is_ancestor_of(owner):
			owner.release_focus()


## The card leaves first, then this book gives input_blocked back. A CanvasLayer would
## otherwise stay up, and its own restore would run after ours and leave the rover stuck.
func _on_hidden() -> void:
	var restore: bool = _holding
	_holding = false
	_drop_story_card()
	if restore:
		RoverController.input_blocked = _blocked_before


## If the notebook is torn down while open, the rover gets its controls back.
## A card that is our child has already left, so this write is the last one.
func _exit_tree() -> void:
	if visible and _holding:
		_holding = false
		RoverController.input_blocked = _blocked_before


func current_page() -> StringName:
	return _page


func _select(page: StringName) -> void:
	if page != _page:
		_paper.turn(1 if _tab_buttons.keys().find(page) > _tab_buttons.keys().find(_page) else -1)
	_page = page
	_sheet = 0
	_refresh()


## Turns one sheet, and on to the next tab after a tab's last one, round the ends of the book.
## The focus goes with it: a row stays at its place, anything else goes to the open tab.
func _turn(way: int) -> void:
	var owner: Control = get_viewport().gui_get_focus_owner()
	var to: int = _sheet + way
	if to < 0 or to >= _sheets:
		var ids: Array[StringName] = _tab_buttons.keys()
		_page = ids[posmod(ids.find(_page) + way, ids.size())]
		_tab_buttons[_page].button_pressed = true
		to = 0 if way > 0 else 1 << 20  # The tab's last sheet: _refresh() holds it to what there is.
	_sheet = to
	_paper.turn(way)
	_refresh()
	if owner is Button and owner in _tab_buttons.values():
		_tab_buttons[_page].grab_focus()


func _on_changed() -> void:
	# A farm load fires many of these in a row: one rebuild at the end of the frame.
	if visible and not _dirty:
		_dirty = true
		_rebuild.call_deferred()


func _on_tanks_changed() -> void:
	# Webbing changes the tanks every tick, but the book only lists the species.
	if visible and not _dirty and (_species.size() != GameState.enclosures.size() or not GameState.enclosures.has_all(_species)):
		_on_changed()


func _on_moods_changed() -> void:
	if visible and (_page == Notebook.JOKES or ShowAndTell.favorites(_page, GameState, GameState.local_player_id) != _marks):
		_on_changed()


func _rebuild() -> void:
	_dirty = false
	if visible:
		_refresh()


## A tab's sections cut into page-long leaves, each section from a page of its own:
## { section, at (its number), from, rows }.
static func leaves(sections: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for at: int in sections.size():
		var rows: Array = sections[at]["rows"]
		for from: int in range(0, maxi(rows.size(), 1), NotebookPaper.LINES):
			out.append({ "section": sections[at], "at": at, "from": from, "rows": rows.slice(from, from + NotebookPaper.LINES) })
	return out


func _refresh() -> void:
	_sync_tabs()
	# A rebuild must not strand a pad: remember which row had the focus.
	# While a card is up the row it came from is about to be freed, so the chapter id is what we keep.
	var card_up: bool = _story_up()
	var focused: int = -1
	var back_to: String = ""
	if not card_up and is_inside_tree():
		if _story_focus_pending:
			back_to = _story_id
			_story_focus_pending = false
		else:
			focused = _rows.find(get_viewport().gui_get_focus_owner())
	for child: Node in _leaves.get_children():
		_leaves.remove_child(child)
		child.queue_free()
	_rows.clear()
	var sections: Array[Dictionary] = Notebook.sections(_page, GameState, GameState.local_player_id)
	_species = GameState.enclosures.keys()
	_marks = ShowAndTell.favorites(_page, GameState, GameState.local_player_id)
	var all: Array[int] = Notebook.tally(sections)
	_found.text = FOUND_LINE % [SP811.integer(all[0]), SP811.integer(all[1])]
	_stamp.visible = all[1] > 0 and all[0] == all[1]
	var pages: Array[Dictionary] = leaves(sections)
	_sheets = ceili(pages.size() / 2.0)
	_sheet = clampi(_sheet, 0, _sheets - 1)
	_number.text = NUMBER_LINE % [SP811.integer(_sheet + 1), SP811.integer(_sheets)]
	var sides: Array[Array] = [[], []]
	for side: int in 2:
		if _sheet * 2 + side < pages.size():
			sides[side] = _write_page(side, pages[_sheet * 2 + side])
		else:
			_doodle(side, _sticker(pages[-1]) if not pages.is_empty() else STICKERS[_page][0])
	_rows.assign(sides[0] + sides[1])
	_link(sides)
	# Nothing behind the card can take a key, a pad press or a click.
	_set_reachable(not card_up)
	if card_up:
		return
	if back_to != "":
		_focus_story_row(back_to)
	elif focused >= 0:
		(_rows[mini(focused, _rows.size() - 1)] if not _rows.is_empty() else _tab_buttons[_page] as Control).grab_focus()


## The optional fry page can take the slot of either kind of note.
func _sticker(leaf: Dictionary) -> StringName:
	return &"fish" if leaf.section.title == "SMALL FRY" else STICKERS[_page][leaf.at]


## Writes one leaf on the left (0) or right (1) page and returns its rows.
func _write_page(side: int, leaf: Dictionary) -> Array:
	var corner: Vector2 = NotebookPaper.page_at(side) + Vector2(NotebookPaper.MARGIN, 0)
	var section: Dictionary = leaf["section"]
	var title: String = sentence(section["title"])
	# A leaf that runs on has the longer title: smaller, so it stays clear of the note and the stamp.
	var starts: bool = leaf["from"] == 0
	var heading: Label = _words(title if starts else MORE % title, INK, 38 if starts else 30)
	heading.name = "Heading%d" % side
	heading.position = corner + Vector2(6, 6 if starts else 30)
	_leaves.add_child(heading)
	if starts:
		var own: Array[int] = Notebook.tally([section] as Array[Dictionary])
		var whose: Label = _words(SECTION_LINE % [SP811.integer(own[0]), SP811.integer(own[1]), section["whose"]], INK_SOFT, 22)
		whose.position = corner + Vector2(6, 52)
		_leaves.add_child(whose)
	var out: Array = []
	var sticker: StringName = _sticker(leaf)
	for i: int in (leaf["rows"] as Array).size():
		var row: Control = _row_node(leaf["rows"][i], sticker)
		row.position = corner + Vector2(0, NotebookPaper.HEAD + i * NotebookPaper.LINE + 2.0)
		_leaves.add_child(row)
		out.append(row)
	return out


## The empty page after a tab's last leaf gets a little drawing, not a blank: the sticker of that leaf.
func _doodle(side: int, sticker: StringName) -> void:
	var doodle := NotebookSticker.new(sticker, true, String(_page), 190.0)
	doodle.position = NotebookPaper.page_at(side) + (NotebookPaper.PAGE - doodle.size) / 2.0
	doodle.modulate.a = 0.75
	_leaves.add_child(doodle)


## Up and down go along one page, left and right across the wire; the tabs are above, the
## keys below. Set by hand, so the D-pad never has to guess.
func _link(sides: Array[Array]) -> void:
	var tab: Button = _tab_buttons[_page]
	for button: Button in _tab_buttons.values():
		_point(button, SIDE_BOTTOM, sides[0][0] if not sides[0].is_empty() else _back_button)
	for side: int in 2:
		var key: Button = [_back_button, _on_button][side]
		var rows: Array = sides[side]
		var other: Array = sides[1 - side]
		for i: int in rows.size():
			var across: Control = rows[i] if other.is_empty() else other[mini(i, other.size() - 1)]
			_point(rows[i], SIDE_TOP, tab if i == 0 else rows[i - 1])
			_point(rows[i], SIDE_BOTTOM, key if i == rows.size() - 1 else rows[i + 1])
			_point(rows[i], SIDE_LEFT, across if side == 1 else rows[i])
			_point(rows[i], SIDE_RIGHT, across if side == 0 else rows[i])
		_point(key, SIDE_TOP, rows[-1] if not rows.is_empty() else (other[-1] if not other.is_empty() else tab))
		_point(key, SIDE_BOTTOM, _close_button)
		_point(key, SIDE_LEFT, _back_button)
		_point(key, SIDE_RIGHT, _on_button)
	_point(_close_button, SIDE_TOP, _on_button)


static func _point(from: Control, side: Side, to: Control) -> void:
	from.set_focus_neighbor(side, from.get_path_to(to))


func _row_node(row: Dictionary, sticker: StringName) -> Panel:
	var found: bool = row["found"]
	var line := Panel.new()
	line.size = ROW_SIZE
	line.focus_mode = Control.FOCUS_ALL
	var plain := StyleBoxEmpty.new()
	line.add_theme_stylebox_override(&"panel", plain)
	# The row in focus is gone over with a highlighter and ringed in ink.
	var marked: StyleBoxFlat = ScopeTheme.box(HIGHLIGHTER, INK, 3, 14, 0)
	line.focus_entered.connect(line.add_theme_stylebox_override.bind(&"panel", marked))
	line.focus_exited.connect(line.add_theme_stylebox_override.bind(&"panel", plain))
	var badge := NotebookSticker.new(&"star" if row.id.begins_with("fetch_find_") else sticker, found, row["id"])
	badge.position = Vector2(6, (ROW_SIZE.y - badge.size.y) / 2.0)
	line.add_child(badge)
	if sticker == &"fish":
		badge.hide()
		var art := FishPictures.thumbnail(row["id"] if found else "", badge.size)
		art.position = badge.position
		line.add_child(art)
	var name_label: Label = _words(row["name"], INK if found else PENCIL, 28)
	name_label.name = &"Name"
	name_label.position = Vector2(70, -1)
	line.add_child(name_label)
	if row.has("favorite"):
		var note: Label = _words(row.favorite, STAMP_INK, 20)
		note.name = &"Favorite"
		note.position = Vector2(ROW_SIZE.x - note.get_minimum_size().x - 6, 6)
		line.add_child(note)
	# The words go in last: a label that had them before it wraps keeps their one-line width.
	var text: Label = _words("", INK_SOFT if found else PENCIL, 20)
	text.name = &"Text"
	text.position = Vector2(70, 28)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override(&"line_spacing", -10)
	text.size = Vector2(ROW_SIZE.x - 76.0, 0)
	text.text = row["text"]
	line.add_child(text)
	if _page == Notebook.STORY:
		line.set_meta(&"story_id", str(row["id"]))
		# Only an open chapter. The hand is the whole hint that the row can be pressed.
		if found:
			line.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			line.gui_input.connect(_on_story_press.bind(str(row["id"])))
	return line


## A found story row: ui_accept or a left click opens its card. Handled here so the book,
## which swallows every key after this, does not also see the press.
func _on_story_press(event: InputEvent, id: String) -> void:
	if _story_up() or event.is_echo():
		return
	var press: bool = event.is_action_pressed(&"ui_accept")
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		press = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if not press:
		return
	get_viewport().set_input_as_handled()
	_open_story(id)


func _open_story(id: String) -> void:
	if _story_up():
		return
	# A child, not a sibling: when the book is torn down the card leaves first, and this
	# book's _exit_tree is the last word on input_blocked.
	var card: ChapterCard = ChapterCard.open_for(self, id)
	if card == null:
		return
	_story_card = card
	_story_id = id
	_set_reachable(false)
	card.tree_exited.connect(_on_story_card_left, CONNECT_ONE_SHOT)


func _on_story_card_left() -> void:
	_story_card = null
	# The book is going away too, or is already hidden: it gives the focus back itself.
	if not is_inside_tree() or not visible or _leaving:
		return
	if _dirty:
		_story_focus_pending = true
		return
	_focus_story_row(_story_id)


## The row with this chapter, if this sheet still shows it. Otherwise the open tab.
func _focus_story_row(id: String) -> void:
	_set_reachable(true)
	for row: Control in _rows:
		if str(row.get_meta(&"story_id", "")) == id:
			row.grab_focus()
			return
	_tab_buttons[_page].grab_focus()


func _story_up() -> bool:
	return is_instance_valid(_story_card) and _story_card.is_inside_tree()


## Free the card before the caller gives input_blocked back. queue_free would run its
## _exit_tree later and write over that.
func _drop_story_card() -> void:
	var card: ChapterCard = _story_card
	_story_card = null
	_story_focus_pending = false
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var parent: Node = card.get_parent()
	if parent != null:
		parent.remove_child(card)
	if not card.is_queued_for_deletion():
		card.free()


func _set_reachable(on: bool) -> void:
	var mode: Control.FocusMode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	var filter: Control.MouseFilter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	for button: Button in _tab_buttons.values():
		button.focus_mode = mode
		button.mouse_filter = filter
	for key: Button in [_back_button, _on_button, _close_button]:
		key.focus_mode = mode
		key.mouse_filter = filter
	for row: Control in _rows:
		row.focus_mode = mode
		row.mouse_filter = filter
