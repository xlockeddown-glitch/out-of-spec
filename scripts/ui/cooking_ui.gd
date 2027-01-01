class_name CookingUI
extends Control
## Slice 330: the kitchen panel. Tabs: COOK (known recipes and the dishes in hand to eat
## or hand to a friend), EXPERIMENT (try ingredients together), RECIPE BOOK (what you know, what is locked, hints).
## Every command goes through FarmCommands, so a guest asks the host. Every text is a [PLACEHOLDER].

signal stove(task: String)

const TAB_COOK: int = 0
const TAB_EXPERIMENT: int = 1
const TAB_BOOK: int = 2

var tab: int = TAB_COOK
var _tab_buttons: Array[Button] = []
var _body: VBoxContainer
var _note: Label
var _shell: DomeShell
var _close_button: Button
## The experiment pot: ingredient ids, one per unit.
var _pot: Array[String] = []
var _busy: bool = false
## Recipe id: it lacks an ingredient, so it stands below the ones that can be cooked.
var _short: Dictionary[String, bool] = {}
## The dish being handed over: its friends to pick from show under it. "" for none.
var _giving: String = ""
var _friends: Array[String] = []
var _company: bool
var _active: Label
var _buff_tick: float

## The rest of the panel around the list, with a note of NOTE_PX under it.
const FRAME_PX: float = 300
const NOTE_PX: float = 48
const VIEW_PX: float = 240

const LESSONS: Dictionary = {"stir": "Keep the spoon in the band.", "season": "Move left or right to pick.",
	"flip": "Three flips, three spots.", "simmer": "Keep the pot from boiling over.",
	"special": "Stir, flip, then add three toppings."}

var _before: Control
var _blocked: bool
var _in_dome: bool
var _pushed: Dictionary = {}
var _scroll: ScrollContainer
var _scroll_at: int
var _place: Dictionary
var _game: VBoxContainer
var _track: Control
var _glass: StyleBoxFlat = ScopeTheme.box(ScopeTheme.GLASS_DEEP, ScopeTheme.GLASS_DEEP, 0, 12, 0)
var _ring: StyleBoxFlat = PaperTheme.ring()
var _hint: Label
var _serial: int = 0
var _pending: bool = false
var _waiting: bool = false
var _ticket: int
var _recipe: String
var _mode: int
var _bar: CookingBar
var _held: bool = false
var _mouse: bool = false  # the last mouse press began on the track, whatever a key or pad button is doing
var _choice: int = 0
var _lesson: String
var _prompt: String
var _pose: String
var _quick: float = 0
var _bowl: Control
var _foot: HBoxContainer
## The picture of the cook at the stove (CookingStation.follow).
var _view: Control
## The day the list was built for. A guest's clock never emits day_started.
var _day: int
var _words: String
var _finish_time: float = -1
var _failed: bool
var _fancy: bool
static var _bag: Dictionary = {}


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	_shell = DomeShell.new(self, "KITCHEN", DomeShell.WIDE, &"pot", PaperTheme.PEACH)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 8)
	_shell.body.add_child(tabs)
	for index: int in 3:
		var button: Button = DomeShell.tab(["COOK", "EXPERIMENT", "RECIPE BOOK"][index], [PaperTheme.PEACH, PaperTheme.LILAC, PaperTheme.BLUE][index])
		button.pressed.connect(_show_tab.bind(index))
		tabs.add_child(button)
		_tab_buttons.append(button)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_force_pass_scroll_events = false
	_shell.body.add_child(_scroll)
	var rows: VBoxContainer = FieldPanel.stack(FieldPanel.ring_room(_scroll), 0)
	_body = FieldPanel.stack(rows, 8)
	_game = VBoxContainer.new()
	_game.add_theme_constant_override(&"separation", 12)
	_track = Control.new()
	rows.add_child(_game)
	_game.hide()
	_hint = _text("")
	_game.add_child(_hint)
	_track.custom_minimum_size.y = 100
	_track.focus_mode = FOCUS_ALL
	_track.draw.connect(_draw_game)
	_game.add_child(_track)
	_note = ScopeTheme.label("", PaperTheme.WARN, 18)
	_note.custom_minimum_size.y = NOTE_PX
	_foot = HBoxContainer.new()
	_shell.body.add_child(_foot)
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_foot.add_child(_note)
	_bowl = Control.new()
	_bowl.custom_minimum_size.x = 68
	_bowl.draw.connect(_draw_bowl)
	_foot.add_child(_bowl)
	_close_button = _shell.close
	_close_button.pressed.connect(hide)
	GameState.cooking_changed.connect(_refresh)
	GameState.crops_changed.connect(_crops_changed)
	GameState.farm_loaded.connect(hide)
	CoopSession.lost.connect(hide)
	hide()
	hidden.connect(_closed)
	resized.connect(_fit)
	# The words wrap, so the list and the stove give them the room they need.
	_note.minimum_size_changed.connect(_fit_rows, CONNECT_DEFERRED)
	_hint.minimum_size_changed.connect(_fit_rows, CONNECT_DEFERRED)


func _fit() -> void:
	if _scroll == null:
		return
	_shell.fit()
	var edge: float = FieldPhoneHUD.left_anchor(size)
	(_shell.panel.get_parent() as Control).anchor_right = edge
	_shell.panel.custom_minimum_size.x = minf(DomeShell.WIDE, floorf(size.x * edge) - 16)
	_fit_rows()


## A game needs no note, so it has that room too. The stove gets what the words and the track leave.
func _fit_rows() -> void:
	var words: float = -_shell.body.get_theme_constant(&"separation") if _game.visible else _note.get_combined_minimum_size().y
	var room: float = clampf(size.y - FRAME_PX + NOTE_PX - words, 125, 520)
	_scroll.custom_minimum_size.y = room
	if _view != null and _game.visible:
		var taken: float = _hint.get_combined_minimum_size().y + _track.custom_minimum_size.y \
			+ 2 * _game.get_theme_constant(&"separation") + 2 * FieldPanel.RING_ROOM
		_view.custom_minimum_size.y = clampf(floorf(room - taken), 0, VIEW_PX)


func show_stove(view: Control) -> void:
	_view = view
	_game.add_child(view)


func open() -> void:
	if visible:
		return
	_note.text = ""
	_pot.clear()
	_giving = ""
	_before = get_viewport().gui_get_focus_owner()
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_in_dome = GameState.place_of(GameState.local_player_id) == ZonePresence.DOME
	_pushed.clear()
	var stick: Vector2 = Pads.left_stick()
	for axis: int in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(stick[axis]) > DialUI.STICK_REST:
			_pushed[axis] = true
	_fit()
	show()
	_show_tab(tab)
	_tab_buttons[tab].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		if _finish_time >= 0:
			_return_to_list(_words)  # The dish is served. Back only skips the lid.
		elif _giving != "":
			# Slice 452: the friend list is the innermost thing open, so back closes only it.
			var was: String = _giving
			_giving = ""
			_refresh()
			_focus_near(was)
		else:
			hide()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func _pid() -> String:
	return GameState.local_player_id


func _show_tab(index: int) -> void:
	_abort()
	_note.text = ""
	tab = index
	_giving = ""
	_tab_buttons[tab].grab_focus()
	_refresh()
	_scroll.scroll_vertical = 0


func _crops_changed() -> void:
	if visible and not _busy:
		_refresh_in_place()


func _refresh() -> void:
	if not visible or _body == null or _game.visible:
		return
	_day = GameClock.get_day_index()
	# The rows are built again, so a pad gets back the button it was on (PadPlace).
	var place: Dictionary = PadPlace.note(_body)
	for child: Node in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	for index: int in _tab_buttons.size():
		_tab_buttons[index].disabled = index == tab
	match tab:
		TAB_COOK:
			_build_cook()
		TAB_EXPERIMENT:
			_build_experiment()
		_:
			_build_book()
	PadPlace.put_back(_body, place, _tab_buttons[tab], _busy)


## Changes to orders, crops or company leave the page where the cook was reading.
func _refresh_in_place() -> void:
	var at: int = _scroll.scroll_vertical
	_scroll.follow_focus = false
	_refresh()
	_scroll.follow_focus = true
	_restore_scroll(at, _serial)


func _text(text: String, color: Color = PaperTheme.INK, size: int = 18) -> Label:
	return ScopeTheme.label(text, color, size)


## A recipe or a dish as a row: its name over its details, then its state and its keys.
func _row(title: String, details: String, after: Array[Control], title_color: Color = PaperTheme.INK) -> HBoxContainer:
	var info := VBoxContainer.new()
	info.add_theme_constant_override(&"separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_child(_text(title, title_color, 20))
	info.add_child(_text(details, PaperTheme.MUTED, 16))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 10)
	row.add_child(info)
	for part: Control in after:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(part)
	return row


func _ingredient_line(r: Dictionary) -> String:
	var bits: Array[String] = []
	for id: Variant in r["ingredients"]:
		var have: int = Cooking.have(GameState, _pid(), str(id))
		bits.append("%d %s (%s)" % [int(r["ingredients"][id]), Cooking.ingredient_name(str(id)), _count_words(str(id), have)])
	return ", ".join(bits)


func _count_words(id: String, left: int) -> String:
	var owed: int = Cooking.owed(GameState, id)
	return str(left) if owed == 0 else "%d, %d owed to Lin" % [left, owed]


func _buff_line(r: Dictionary) -> String:
	var buff: Dictionary = r["buff"]
	var seconds: int = int(buff["duration_s"])
	var duration: String = "%d seconds" % seconds if seconds % 60 != 0 else Shuttle.span_text(seconds / 3600.0)
	return "%s +%d %% for %s" % [str(buff["kind"]).replace("_", " "), roundi(float(buff["magnitude"]) * 100.0), duration]


# --- COOK ----------------------------------------------------------------------------

## What can be cooked now stands first, then the dishes to eat, then the recipes that lack something.
func _build_cook() -> void:
	_body.add_child(_text("Cooking level %d" % Cooking.level(GameState, _pid()), PaperTheme.GOOD, 20))
	var ready_rows: Array[HBoxContainer] = []
	var short_rows: Array[HBoxContainer] = []
	for id: String in Cooking.recipe_ids():
		if Cooking.status(GameState, _pid(), id) != "known":
			continue
		var r: Dictionary = Cooking.recipe(id)
		# While the host is asked every row stays in its place, so the pad's place counts from there.
		if not _busy:
			_short[id] = Cooking.plan(GameState, _pid(), r).is_empty()
		var short: bool = _short.get(id, true)
		var button: Button = DomeShell.key("COOK")
		button.disabled = _busy or short
		button.pressed.connect(_cook.bind(id))
		PadPlace.tag(button, "cook " + id, true)
		var state: PanelContainer = DomeShell.chip("NOT ENOUGH", DomeShell.OFF) if short else DomeShell.chip("READY", DomeShell.GOOD)
		var row: HBoxContainer = _row(str(r["name"]), "%s  [%s]" % [_ingredient_line(r), _buff_line(r)], [state, button])
		if CookingBar.special(GameState.world_seed, GameClock.get_day_index(), id):
			var ribbon: Label = _text("Special order today", PaperTheme.INK, 16)
			ribbon.size_flags_horizontal = SIZE_SHRINK_BEGIN
			ribbon.autowrap_mode = TextServer.AUTOWRAP_OFF
			ribbon.add_theme_stylebox_override(&"normal", PaperTheme.tag_box(PaperTheme.HONEY))
			var info: VBoxContainer = row.get_child(0)
			info.add_child(ribbon)
			info.move_child(ribbon, 0)
		elif Cooking.mastered(GameState, _pid(), id) and not short and MinigameSettings.mode() != MinigameSettings.Mode.OFF:
			var play: Button = DomeShell.key("PLAY")
			PadPlace.tag(play, "play " + id)
			play.size_flags_vertical = SIZE_SHRINK_CENTER
			play.pressed.connect(_cook.bind(id, true))
			row.add_child(play)
		(short_rows if short else ready_rows).append(row)
	if ready_rows.is_empty() and short_rows.is_empty():
		_body.add_child(_text("You know no recipes yet. Reach a higher level, find recipe cards, or experiment."))
	_add_rows("READY TO COOK", ready_rows, &"pot", PaperTheme.PEACH)
	_build_dishes()
	_add_rows("NOT ENOUGH INGREDIENTS", short_rows, &"leaf", PaperTheme.LILAC)


func _add_rows(heading: String, rows: Array[HBoxContainer], picture: StringName, color: Color) -> void:
	if rows.is_empty():
		return
	var card: VBoxContainer = DomeShell.card(_body, color, heading, picture)
	for row: HBoxContainer in rows:
		card.add_child(row)


func _build_dishes() -> void:
	_company = GameState.players_present().size() > 1
	if _giving != "":
		_friends = GameState.plate_friends(GameState.local_player_id)
	var card: VBoxContainer = DomeShell.card(_body, PaperTheme.MINT, "DISHES IN HAND", &"cup")
	var dishes: Array[Dictionary] = Cooking.displayable_dishes(GameState, _pid())
	if dishes.is_empty():
		card.add_child(_text("Nothing to eat.", PaperTheme.MUTED))
	for dish: Dictionary in dishes:
		var id: String = str(dish["id"])
		var eat: Button = DomeShell.key("EAT")
		eat.disabled = _busy
		eat.pressed.connect(_eat.bind(id))
		PadPlace.tag(eat, "eat " + id)
		var row: HBoxContainer = _row("%s ×%d" % [str(dish["name"]), int(dish["count"])], "[%s]" % _buff_line(Cooking.recipe(id)), [eat])
		card.add_child(row)
		if _company:
			_add_give(card, row, id)
	_active = _text("", PaperTheme.WARN, 16)
	card.add_child(_active)
	_update_buffs()


func _update_buffs() -> void:
	_buff_tick = 1.0
	var lines: Array[String] = []
	for buff: Dictionary in MealBuffs.active(_pid()):
		lines.append("Active: %s +%d %% (%d s left)" % [str(buff["kind"]).replace("_", " "), roundi(float(buff["magnitude"]) * 100.0), ceili(float(buff["remaining_s"]))])
	_active.text = "\n".join(lines)
	_active.visible = not lines.is_empty()


## GIVE beside EAT, for a farm with company; pressed, the friends within reach show under the
## dish. Every text is a [PLACEHOLDER].
func _add_give(card: VBoxContainer, row: HBoxContainer, dish_id: String) -> void:
	var give: Button = DomeShell.key("GIVE")
	give.disabled = _busy
	give.name = "Give_%s" % dish_id
	PadPlace.tag(give, "give " + dish_id)
	give.pressed.connect(_pick_friend.bind("" if _giving == dish_id else dish_id))
	give.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(give)
	if _giving != dish_id:
		return
	if _friends.is_empty():
		card.add_child(_text("Nobody else is in the dome to take it.", PaperTheme.WARN, 16))
		return
	var hands := HFlowContainer.new()
	hands.name = "Friends"
	hands.alignment = FlowContainer.ALIGNMENT_END
	card.add_child(hands)
	for friend_id: String in _friends:
		var to: Button = DomeShell.key("TO %s" % CoopUI.player_name(friend_id))
		to.disabled = _busy
		to.pressed.connect(_give.bind(dish_id, friend_id))
		PadPlace.tag(to, "to " + friend_id)
		hands.add_child(to)


## Opens or closes the friends under a dish, and puts a pad on the first of them.
func _pick_friend(dish_id: String) -> void:
	if _busy:
		return
	var was: String = _giving
	_giving = dish_id
	_refresh()
	_focus_near(dish_id if dish_id != "" else was)


## Puts the pad on something real after the screen was rebuilt: the first friend while the list
## is open, else the GIVE of `dish_id`, else the first button of the page, else the tab.
func _focus_near(dish_id: String) -> void:
	if not visible:
		return
	var hands: Node = _body.find_child("Friends", true, false)
	if hands != null and hands.get_child_count() > 0:
		(hands.get_child(0) as Button).grab_focus()
		return
	var give: Node = _body.find_child("Give_%s" % dish_id, true, false)
	if give is Button and not (give as Button).disabled:
		(give as Button).grab_focus()
		return
	for node: Node in _body.find_children("*", "Button", true, false):
		if not (node as Button).disabled and not node.is_queued_for_deletion():
			(node as Button).grab_focus()
			return
	_close_button.grab_focus()


func _give(dish_id: String, friend_id: String) -> void:
	if _busy:
		return
	_busy = true
	var serial: int = _serial
	_waiting = FarmCommands.guest
	var answer: Variant = await FarmCommands.request(&"give_dish", [dish_id, friend_id])
	if serial != _serial:
		return
	_waiting = false
	_busy = false
	if str(answer) == "":
		_giving = ""
		_note.text = "You hand %s the %s." % [CoopUI.player_name(friend_id), Cooking.dish_name(dish_id)]
	else:
		_note.text = str(answer)
	_refresh()
	_focus_near(dish_id)


func _cook(recipe_id: String, play: bool = false) -> void:
	if _busy:
		return
	var mode: int = MinigameSettings.mode()
	var quick: bool = not play and Cooking.mastered(GameState, _pid(), recipe_id)
	_recipe = recipe_id
	if quick:
		_request(&"cook_dish", [recipe_id])
		return
	_pending = true
	_mode = mode
	_request(&"cook_start", [recipe_id, mode])


## The list stays alive behind the stove so its focus key survives a host refresh.
func _request(action: StringName, args: Array) -> void:
	_busy = true
	var serial: int = _serial
	if not _game.visible:
		_giving = ""
		_quick = 0
		_bowl.queue_redraw()
		_place = PadPlace.note(_body)
		_scroll_at = _scroll.scroll_vertical
		_body.hide()
		_foot.hide()
		_game.show()
		_fit_rows()
		_track.grab_focus()
		_scroll.scroll_vertical = 0
	_note.text = ""
	_hint.text = "Checking the pot..."
	_waiting = FarmCommands.guest
	var answer: Variant = await FarmCommands.request(action, args)
	if serial != _serial or not is_inside_tree():
		return
	_waiting = false
	if not answer is Dictionary or answer.get("reason") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		if action == &"experiment_dish":
			_pot.clear()
		_place = {}
		_return_to_list("No reply from the host. Check your dishes and ingredients.")
	elif not is_same(answer.get("ok"), true):
		_return_to_list(str(answer.get("text", answer.get("reason", "The kitchen is busy."))))
	elif action == &"cook_start":
		if not answer.get("style") is String or not CookingBar.BEATS.has(answer.style) or not answer.get("ticket") is int:
			_return_to_list("That cooking game is missing.")
			return
		_ticket = answer.ticket
		if _mode == MinigameSettings.Mode.OFF:
			_request(&"cook_finish", [_ticket, CookingBar.OFF_SCORE])
			return
		_bar = CookingBar.new(answer.style, _mode)
		var key: String = "cook_" + _bar.style
		_lesson = "" if MinigameSettings.practiced(key) else LESSONS[_bar.style]
		MinigameSettings.mark_practiced(key)
		_prompt = Controls.prompt(&"interact")
		_cue()
	else:
		_pending = false
		if action == &"experiment_dish":
			_pot.clear()
		_result(answer)
		if action == &"cook_dish" and not _fancy:
			_return_to_list(_words)
			_quick = 0.85
			_bowl.queue_redraw()
			stove.emit("stir")


func _result(answer: Dictionary) -> void:
	_words = (str(answer.get("text", "")) + " " + Winnings.xp_words(answer)).strip_edges()
	if randi_range(1, 12) == 1 and tab == TAB_COOK:
		_words += " " + MiningBar.surprise(_bag, CookingBar.SURPRISES)
	_finish_time = 0
	stove.emit("serve")
	_failed = answer.get("result") == "failed"
	_fancy = tab == TAB_EXPERIMENT or answer.get("celebrate", false) or Cooking._uses_rare(Cooking.recipe(_recipe).get("ingredients", {}))
	_hint.text = _words
	_track.queue_redraw()


func _return_to_list(words: String) -> void:
	var saved: Dictionary = _place
	var scroll: int = _scroll_at
	_abort()
	_note.text = words
	_refresh()
	if saved.is_empty():
		_tab_buttons[tab].grab_focus()
	else:
		# Only the key and the order survive a round, never a freed control.
		saved.owner = _track
		_scroll.follow_focus = false
		PadPlace.put_back(_body, saved, _tab_buttons[tab])
		_scroll.follow_focus = true
	_restore_scroll(scroll, _serial)


func _restore_scroll(at: int, serial: int) -> void:
	await get_tree().process_frame
	if serial == _serial and not _busy:
		_scroll.scroll_vertical = at


func _abort() -> void:
	_serial += 1
	_pose = ""
	_quick = 0
	_bowl.queue_redraw()
	stove.emit("")
	_bar = null
	_held = false
	_mouse = false
	_choice = 0
	_finish_time = -1
	_busy = false
	_place = {}
	_game.hide()
	_foot.show()
	_body.show()
	_fit_rows()
	if _waiting:
		FarmCommands.cancel_wait()
	_waiting = false
	if _pending:
		_pending = false
		FarmCommands.request(&"cook_cancel")


func _closed() -> void:
	_abort()
	_pot.clear()
	_note.text = ""
	RoverController.input_blocked = _blocked
	if is_instance_valid(_before) and _before.is_visible_in_tree():
		_before.grab_focus()


func _exit_tree() -> void:
	if visible and _game != null:
		_closed()


func _input(event: InputEvent) -> void:
	if not visible or PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		_unhandled_input(event)
		accept_event()
		return
	if event is InputEventJoypadMotion:
		var axis: int = event.axis
		if absf(event.axis_value) < DialUI.STICK_REST:
			_pushed.erase(axis)
		var idle: bool = _pushed.has(axis) or absf(event.axis_value) < DialUI.STICK_PUSH
		if not idle:
			_pushed[axis] = true
		elif _game.visible:
			accept_event()
			return
	if not _game.visible or Pads.is_key_down(KEY_ALT):
		return
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		# CLOSE needs both halves of its own click: only a press on the track makes its release ours.
		if event.pressed:
			_mouse = _track.get_global_rect().has_point(event.position)
		if not _mouse:
			return
		_mouse = event.pressed
		if event.pressed:
			_track.grab_focus()
			_choice = clampi(floori(3 * (event.position.x - _track.global_position.x) / maxf(1, _track.size.x)), 0, 2)
			_track.queue_redraw()
	elif _track.has_focus() and _bar != null and _bar.style == "season" and (event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right")):
		_choice = posmod(_choice + (1 if event.is_action_pressed(&"ui_right") else -1), 3)
		_track.queue_redraw()
		accept_event()
		return
	elif not (_track.has_focus() or _held) or not (event.is_action(&"interact") or event.is_action(&"ui_accept")):
		return
	accept_event()
	if not event.is_echo():
		if event.is_pressed() and not _held:
			if _bar != null:
				_bar.step(0, true, _choice)
				_track.queue_redraw()
			elif _finish_time >= 1:
				_return_to_list(_words)
				return
		_held = event.is_pressed()


func _process(delta: float) -> void:
	if not visible:
		return
	if _quick > 0:
		_quick -= delta
		_bowl.queue_redraw()
		if _quick <= 0:
			stove.emit("")
	if not _game.visible and _day != GameClock.get_day_index():
		_refresh_in_place()
	if not _game.visible and tab == TAB_COOK:
		if not _busy and (_company != (GameState.players_present().size() > 1) or (_giving != "" and _friends != GameState.plate_friends(GameState.local_player_id))):
			_refresh_in_place()
		_buff_tick -= delta
		if _buff_tick <= 0:
			_update_buffs()
	if _in_dome and GameState.place_of(GameState.local_player_id) != ZonePresence.DOME:
		hide()
	elif _bar != null:
		_bar.step(delta, _held)
		if _bar.finished:
			var quality: int = _bar.result()
			_bar = null
			_track.queue_redraw()
			_request(&"cook_finish", [_ticket, quality])
		else:
			_cue()
	elif _finish_time >= 0:
		_finish_time += delta
		if _finish_time >= (2.65 if _fancy else 1.25):
			_return_to_list(_words)
		elif not GameSettings.reduced_effects():
			_track.queue_redraw()


func _cue() -> void:
	var task: String = _bar.task()
	if task != _pose:
		_pose = task
		stove.emit(task)
	var words: String = {"stir": "Hold to go right. Let go to go left.", "flip": "Tap in the gold band.",
		"plate": "Plate it! Tap to stop each topping.", "simmer": "Tap to lift the lid. Stay in the band.",
		"season": "Pick a shaker."}[task]
	if task == "season":
		words = "Next, %s. Tap in the band." % CookingBar.SHAKERS[_bar.ticket[_bar.index]]
		if _bar.index < 2:
			words += " Then %s." % CookingBar.SHAKERS[_bar.ticket[_bar.index + 1]]
	var title: String = "Special order  /  " if _bar.style == "special" else ""
	_hint.text = "%s%s    %s or click    /    %s\n%s %s" % [title, task.capitalize(), _prompt, Cooking.dish_name(_recipe), words, _lesson]
	_track.queue_redraw()


func _eat(dish_id: String) -> void:
	if _busy:
		return
	_busy = true
	var serial: int = _serial
	var eater: String = _pid()
	_waiting = FarmCommands.guest
	var answer: Variant = await FarmCommands.request(&"eat_dish", [dish_id])
	if not FarmCommands.guest and str(answer) == "":
		MealBuffs.apply_dish(eater, dish_id)
	if serial != _serial:
		return
	_waiting = false
	_busy = false
	if str(answer) == "":
		_note.text = "You eat the %s." % Cooking.dish_name(dish_id)
	else:
		_note.text = str(answer)
	_refresh()


# --- EXPERIMENT ----------------------------------------------------------------------

func _build_experiment() -> void:
	var pot: VBoxContainer = DomeShell.card(_body, PaperTheme.LILAC)
	pot.add_child(_text("Put up to %d ingredients in the pot and see what happens. A wrong guess wastes them." % Cooking.MAX_PICKS, PaperTheme.MUTED))
	var pot_names: Array[String] = []
	for id: String in _pot:
		pot_names.append(Cooking.ingredient_name(id))
	pot.add_child(_text("POT: " + (", ".join(pot_names) if not pot_names.is_empty() else "empty"), PaperTheme.INK, 20))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 10)
	pot.add_child(actions)
	var try_button: Button = DomeShell.primary(DomeShell.key("TRY IT"))
	try_button.disabled = _busy or _pot.is_empty()
	try_button.pressed.connect(_try)
	PadPlace.tag(try_button, "try", true)  # A wrong guess wastes what is in the pot.
	actions.add_child(try_button)
	var clear_button: Button = DomeShell.key("CLEAR")
	clear_button.disabled = _pot.is_empty()
	clear_button.pressed.connect(func() -> void:
		_pot.clear()
		_refresh())
	PadPlace.tag(clear_button, "clear")
	actions.add_child(clear_button)
	var shelf: VBoxContainer = DomeShell.card(_body, PaperTheme.GREEN, "INGREDIENTS", &"leaf")
	var held: Array[String] = Cooking.held_ingredients(GameState, _pid())
	if held.is_empty():
		shelf.add_child(_text("You hold no ingredients. Harvest crops or explore the caves."))
	var keys := HFlowContainer.new()
	keys.add_theme_constant_override(&"h_separation", 8)
	keys.add_theme_constant_override(&"v_separation", 8)
	shelf.add_child(keys)
	for id: String in held:
		var in_pot: int = _pot.count(id)
		var left: int = Cooking.have(GameState, _pid(), id) - in_pot
		var add: Button = DomeShell.key("%s  (%s)" % [Cooking.ingredient_name(id), _count_words(id, left)])
		add.disabled = left <= 0 or _pot.size() >= Cooking.MAX_PICKS
		add.pressed.connect(_add_to_pot.bind(id))
		PadPlace.tag(add, "add " + id)
		keys.add_child(add)


func _add_to_pot(id: String) -> void:
	if _pot.size() < Cooking.MAX_PICKS:
		_pot.append(id)
	_refresh()


func _try() -> void:
	if not _busy and not _pot.is_empty():
		_request(&"experiment_dish", [_pot.duplicate()])


# --- RECIPE BOOK ---------------------------------------------------------------------

func _build_book() -> void:
	var card: VBoxContainer = DomeShell.card(_body, PaperTheme.BLUE)
	for id: String in Cooking.recipe_ids():
		var r: Dictionary = Cooking.recipe(id)
		match Cooking.status(GameState, _pid(), id):
			"known":
				card.add_child(_row("%s  (level %d)" % [str(r["name"]), int(r["min_level"])],
					"%s  [%s]  %s" % [_ingredient_line(r), _buff_line(r), str(r["hint"])], [DomeShell.chip("KNOWN", DomeShell.GOOD)]))
			"locked":
				card.add_child(DomeShell.row(_text("%s: needs Cooking level %d" % [str(r["name"]), int(r["min_level"])]), [DomeShell.chip("LOCKED", DomeShell.CARE)]))
			_:
				card.add_child(DomeShell.row(_text("???  (level %d)  %s" % [int(r["min_level"]), str(r["hint"])], PaperTheme.MUTED), [DomeShell.chip("NOT FOUND", DomeShell.OFF)]))


func _draw_bowl() -> void:
	if _quick <= 0:
		return
	var x: float = 34 if GameSettings.reduced_effects() else 34 + 15 * sin(12 * _quick)
	_bowl.draw_line(Vector2(x, 28), Vector2(x + 8, 4), ScopeTheme.ENAMEL, 5)
	_bowl.draw_rect(Rect2(10, 23, 48, 16), ScopeTheme.TERRA)
	_bowl.draw_rect(Rect2(7, 21, 54, 5), ScopeTheme.GOLD)


func _draw_game() -> void:
	var w: float = _track.size.x
	_track.draw_style_box(_glass, Rect2(Vector2.ZERO, _track.size))
	if _track.has_focus():
		_track.draw_style_box(_ring, Rect2(Vector2.ZERO, _track.size))
	if _bar == null:
		if _finish_time >= 0:
			_draw_finish(_track.size / 2)
		return
	var task: String = _bar.task()
	var span: float = w - 48
	var aim: float = 24 + span * _bar.target
	var half: float = span * _bar.band()
	var mark: float = 24 + span * _bar.marker
	var near: float = absf(mark - aim) / half
	var ink: Color = ScopeTheme.TEAL if near <= 1 else (ScopeTheme.AMBER if near <= 1.45 else ScopeTheme.RED)
	var y: float = 67 if task == "season" else 40
	var h: float = 12 if task == "season" else 34
	var pan: bool = task == "flip"
	if task == "season":
		_draw_shakers(w)
	else:
		_track.draw_rect(Rect2(18, y - 18, w - 36, 44), ScopeTheme.TERRA_DARK)
		_track.draw_rect(Rect2(8, y - 14, w - 16, 9), ScopeTheme.ENAMEL_LIP)
	_track.draw_rect(Rect2(24, y - h / 2, span, h), ScopeTheme.GLASS_LINE)
	if pan or task == "simmer":
		_track.draw_rect(Rect2(24, y - h / 2, mark - 24, h), ScopeTheme.INK_DIM)
	_track.draw_rect(Rect2(aim - half, y - h / 2, 2 * half, h), ScopeTheme.GOLD if pan else ScopeTheme.TEAL.darkened(0.35))
	_track.draw_line(Vector2(aim, y - h / 2), Vector2(aim, y + h / 2), ScopeTheme.GLASS_DEEP, 3)
	var point := Vector2(mark, y)
	if task == "stir":
		_track.draw_line(point, point + Vector2(12, -34), ScopeTheme.ENAMEL, 6)
	if task == "plate":
		_track.draw_rect(Rect2(point - Vector2(9, 9), Vector2(18, 18)), ScopeTheme.TERRA)
	_track.draw_circle(point, 9, ink)
	_track.draw_circle(point, 9, ScopeTheme.INK, false, 2)
	if near <= 1:
		_track.draw_circle(point, 4, ScopeTheme.GLASS_DEEP)
	var beats: int = CookingBar.BEATS[_bar.style].size()
	for i: int in beats:
		var mid := Vector2((i + 0.5) * w / beats, 88)
		var mark_type: String = FishingUI.step_mark(_bar.scores, i)
		if mark_type == "cross":
			_track.draw_line(mid - Vector2(5, 5), mid + Vector2(5, 5), ScopeTheme.RED, 3)
			_track.draw_line(mid - Vector2(5, -5), mid + Vector2(5, -5), ScopeTheme.RED, 3)
		else:
			_track.draw_circle(mid, 6, ScopeTheme.TEAL, mark_type == "tick", -1 if mark_type == "tick" else 2)
	if task != "season":
		_track.draw_rect(Rect2(0, 74, w * _bar.elapsed / _bar.duration(), 3), ScopeTheme.INK_MUTED)


func _draw_shakers(w: float) -> void:
	for i: int in 3:
		var x: float = (i + 0.5) * w / 3
		var at := Vector2(x, 16)
		var ink: Color = ScopeTheme.TEAL if _choice == i else ScopeTheme.INK
		if _choice == i:
			_track.draw_rect(Rect2(i * w / 3 + 3, 2, w / 3 - 6, 51), ink, false, 2)
		match i:
			0: _track.draw_circle(at, 9, ink)
			1: _track.draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), ink)
			2:
				var star := PackedVector2Array()
				for tip: int in 10:
					star.append(at + Vector2.UP.rotated(PI * tip / 5) * (11 if tip % 2 == 0 else 5))
				_track.draw_colored_polygon(star, ink)
		_track.draw_string(ScopeTheme.body_font(), Vector2(i * w / 3, 45), CookingBar.SHAKERS[i], HORIZONTAL_ALIGNMENT_CENTER, w / 3, 17, ink)


## A little moon curls off the lid. Reduced effects holds the final pose from the first frame.
func _draw_finish(at: Vector2) -> void:
	var t: float = 1.2 if GameSettings.reduced_effects() else _finish_time
	var lift: float = smoothstep(0, 0.48, t)
	var pop: float = smoothstep(0.25, 0.8, t)
	var pot: Vector2 = at + Vector2(0, 24)
	for i: int in 3:
		var curl := Vector2(26 * lift + i * 9, -19 - i * 8 - 13 * lift)
		_track.draw_circle(pot + curl, (6 + i * 2) * lift, ScopeTheme.TEAL if _failed else ScopeTheme.ENAMEL)
	if _fancy and not _failed:
		var moon: Vector2 = pot + Vector2(50, -54) * lift
		_track.draw_circle(moon, 16 * lift, ScopeTheme.INK)
		_track.draw_circle(moon + Vector2(7, -4) * lift, 13 * lift, ScopeTheme.GLASS_DEEP)
		_track.draw_circle(moon + Vector2(-9, -1) * lift, 2 * lift, ScopeTheme.GLASS_DEEP)
	_track.draw_rect(Rect2(pot - Vector2(42, 6), Vector2(84, 7)), ScopeTheme.ENAMEL_LIP)
	_track.draw_rect(Rect2(pot - Vector2(32, 11), Vector2(64, 31)), ScopeTheme.TERRA)
	_track.draw_rect(Rect2(pot - Vector2(36, 13), Vector2(72, 6)), ScopeTheme.AMBER)
	var lid: Vector2 = pot + Vector2(-63 * lift, -17 - 31 * lift)
	_track.draw_rect(Rect2(lid - Vector2(30, 4), Vector2(60, 8)), ScopeTheme.ENAMEL)
	_track.draw_circle(lid + Vector2.UP * 8, 6, ScopeTheme.GOLD)
	if _failed or pop <= 0:
		return
	var dish: Vector2 = pot + Vector2.UP * (12 + 27 * pop + 9 * sin(PI * pop))
	_track.draw_circle(dish, 18 * pop, ScopeTheme.GOLD)
	for side: int in [-1, 1]:
		_track.draw_line(dish + Vector2(14 * side, 5), dish + Vector2(26 * side, -6), ScopeTheme.ENAMEL, 4)
		_track.draw_circle(dish + Vector2(7 * side, -3), 2.5, ScopeTheme.GLASS_DEEP)
	_track.draw_arc(dish, 7, 0.25, PI - 0.25, 12, ScopeTheme.GLASS_DEEP, 2)
	_track.draw_rect(Rect2(dish + Vector2(-25, 12), Vector2(50, 6)), ScopeTheme.TEAL)
