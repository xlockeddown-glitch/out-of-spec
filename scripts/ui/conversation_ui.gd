class_name ConversationUI
extends CanvasLayer
## Slice 372 calls ConversationUI.open_for(from: Node, npc_id: String) -> bool
## and GameState.npc_mood(npc_id: String) -> Dictionary from its walking figures.

const GROUP: StringName = &"conversation_screen"
var npc_id: String
var _character: Dictionary
var _blocked_before: bool
var _focus_before: Control
var _panel: PaperPanel
var _portrait: NpcPortraitView
var _status: Label
var _speaker: Label
var _place: Label
var _dirty: bool = false
var _mouse_down: bool = false
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _actions: GridContainer
var _detail: Label
const BADGES := {"": "?", "liked": "+", "neutral": "=", "disliked": "−"}
const OPINIONS := {"": "Not tried yet", "liked": "Liked", "neutral": "Neutral", "disliked": "Disliked"}
var _back_slot: HBoxContainer
var _close_button: Button
var _choices: Array[Button] = []
var _stops: Array[Button] = []
var _reply: String = ""
var _has_story: bool = false
## Odile was met in this talk (slice 481).
var _met_now: bool = false
## Leave only Close after this talk's Open button disappears, whoever opened the lake.
var _offered_open: bool = false
## "Open the lake" while it is on offer. It is for good, so the focus only gets there by the player's own steps.
var _open_button: Button = null
## No other button may ever occupy the place where Open appears.
var _lake_slot: HBoxContainer
var _busy: bool = false
## True until the first drawn page has put focus on a safe button.
var _first_focus: bool = true
var _offer_labels: Array[Label] = []
## True while a redraw gives the focus back, so it does not count as the player moving to Accept.
var _refocusing: bool = false
## The room the answer keeps, and the lines of a caption under the tiles.
const SCROLL_FLOOR: float = 96.0
const LAKE_SLOT: float = 260.0
const DETAIL_LINES: int = 2
const MORE: String = "More..."
const JOKE := "Know any jokes?"
var _joke: Dictionary = {}
var _joke_wait: bool = false
var _joked: int = -1
const GIFT: String = "Give a gift"
const SHOW: String = "Show them something"
const BED: String = "Buy bedding"
const BACK: String = "Back"
## Asks for the safe button: no button has this name.
const SAFE: String = "safe"
## Each entry is the button that opened a page. More can also extend a long gift list.
var _path: Array[String] = []
var _gift_uncertain: bool = false
var _picking_gift: bool:
	get: return GIFT in _path
var _picking_show: bool:
	get: return SHOW in _path
var _reading: bool = false
var _spoken: Array[Label] = []
var _answer: Label
var _return_to: String = ""
var _pushed: Dictionary[int, int] = {}
var _seen_offer: String = ""
var _seen_day: int = -1
var _drawn_day: int = -1
## Where one of ChanceTalk's people was when the page opened.
var _chance_place: String = ""
## If today's hello counted yet. A guest's comes with the host's farm, maybe after the page.
var _drawn_hello: bool = false
var _closing: bool = false
var _token: int = 0
var _pulse: int = 0
var _opened: int = 0
## When the last word about the hold went out, and when to ask for a lost one again (0: it is not lost).
var _said_at: int = 0
var _again_at: int = 0
var _tries: int = 0
## The hold is over for good, and the talk with it once nothing is on its way.
var _over: bool = false
var _time_up: bool = false
## Opened face to face with Dr. Lin in the dome, and whether the talk has ended (she left, or time is up).
var _face_in_dome: bool = false
var _left_dome: bool = false
var _note_was_open: bool = false

# [PLACEHOLDER] How often a refused or lost hold is asked for again before the goodbye.
const HOLD_TRIES: int = 3
const HOLD_RETRY_MS: int = 1000
## Anybody's goodbye, wherever they stand. [PLACEHOLDER] wording.
const TIME_UP_LINE: String = "I should get going. Good talking with you!"
const GIFT_KEPT_LINE: String = "You still have your gift."
const LEAVING_FALLBACK: String = "I have to get back up to the farm. We can finish this later."


## Dr. Lin's goodbye line, from her character file.
func leaving_line() -> String:
	var line: Variant = _character.get("leaving_line", "")
	return str(line) if line is String and not str(line).strip_edges().is_empty() else LEAVING_FALLBACK


## Opens one screen in the current scene. Local refusals are reported on the phone.
static func open_for(from: Node, npc_id: String) -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	if from.get_tree().get_first_node_in_group(GROUP) != null:
		return true
	var problem: String = GameState.npc_reach_problem(npc_id, GameState.local_player_id)
	if problem != "":
		GameState.phone_message.emit(problem)
		return false
	var tree: SceneTree = from.get_tree()
	if npc_id == PuckerCase.NPC:
		var lake := tree.get_first_node_in_group(PuckerLake.GROUP) as PuckerLake
		if lake != null and lake.opening() != null:
			lake.opening().skip()
			return true
	var screen := ConversationUI.new()
	screen.npc_id = npc_id
	screen._character = NpcMoods.definition(npc_id)
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return not screen._closing


func _ready() -> void:
	add_to_group(GROUP)
	layer = 90
	_chance_place = ChanceTalk.place_of(GameState, npc_id)
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade := ColorRect.new()
	shade.color = PaperPanel.SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(shade)
	_panel = PaperPanel.new(_character.role)
	_panel.title.size.x = 430
	shade.add_child(_panel)
	_status = PaperPanel.label("", 20)
	_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_panel.header.add_child(_status)
	var spread := HBoxContainer.new()
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spread.add_theme_constant_override(&"separation", 16)
	_panel.body.add_child(spread)
	var card := VBoxContainer.new()
	card.custom_minimum_size.x = 204
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	spread.add_child(card)
	_portrait = NpcPortraitView.new()
	card.add_child(_portrait)
	_portrait.show_person(npc_id, _character.name)
	_speaker = PaperPanel.label(_character.name, 26)
	_speaker.add_theme_font_override(&"font", NotebookUI.hand_font())
	_speaker.size.x = 204
	_place = PaperPanel.label(_where(), 20, PaperPanel.STAMP)
	_place.size.x = 204
	for line: Label in [_speaker, _place]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(line)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", 12)
	spread.add_child(column)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.custom_minimum_size.y = SCROLL_FLOOR
	column.add_child(_scroll)
	_scroll.get_v_scroll_bar().gui_input.connect(_on_bar_input)
	_scroll.gui_input.connect(_on_scroll_input)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override(&"separation", 5)
	_scroll.add_child(_rows)
	_actions = GridContainer.new()
	_actions.add_theme_constant_override(&"h_separation", 12)
	_actions.add_theme_constant_override(&"v_separation", 10)
	column.add_child(_actions)
	_detail = PaperPanel.label("", 20)
	_detail.size.x = 450
	_detail.max_lines_visible = DETAIL_LINES
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail.custom_minimum_size.y = DETAIL_LINES * (_detail.get_theme_font(&"font").get_height(20) + 3)
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_detail)
	_close_button = _button("Goodbye", close)
	_close_button.custom_minimum_size.x = 150
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_close_button.focus_entered.connect(_blank)
	var footer: HBoxContainer = _panel.footer
	_back_slot = HBoxContainer.new()
	_back_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back_slot.add_theme_constant_override(&"separation", 12)
	if npc_id == PuckerCase.NPC:
		_lake_slot = HBoxContainer.new()
		_lake_slot.custom_minimum_size.x = LAKE_SLOT
		footer.add_child(_lake_slot)
	footer.add_child(_back_slot)
	footer.add_child(_close_button)
	_face_in_dome = npc_id == "lin" and GameState.beside_in_dome(npc_id, GameState.local_player_id)
	get_viewport().size_changed.connect(_fit)
	_panel.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	GameState.farm_loaded.connect(close)
	GameState.npc_moods_changed.connect(_changed)
	GameState.quests_changed.connect(_changed)
	GameState.side_changed.connect(_changed)
	GameState.crops_changed.connect(_changed)
	GameState.cooking_changed.connect(_changed)
	GameState.gem_pouch_changed.connect(_changed)
	if npc_id == SecondCase.NPC:
		GameState.breakfast_changed.connect(_changed)
	if npc_id == "lin":
		GameState.substrates_changed.connect(_changed)
	if npc_id == DownstreamCase.NPC:
		GameState.downstream_changed.connect(_changed)
		GameState.river_changed.connect(_changed)
	if npc_id == PuckerCase.NPC:
		GameState.pucker_changed.connect(_changed)
	if npc_id in ElevatorTalk.PLACES:
		GameState.elevator_changed.connect(_changed)
	if npc_id in UmbraTalk.PEOPLE:
		GameState.umbra_changed.connect(_changed)
	if npc_id in Hullabaloo.PEOPLE:
		GameState.hullabaloo_changed.connect(_changed)
	_fit()
	if NpcRounds.has(npc_id):
		_opened = Time.get_ticks_msec()
		CoopSession.lost.connect(close)
		_open_hold()
	_hold_sticks()
	_begin_talk()


func _where() -> String:
	if npc_id in ElevatorTalk.PLACES:
		var place: Dictionary = ElevatorTalk.place_of(GameState.elevator_state, npc_id)
		if not place.is_empty():
			return WalkArea.get_area(place.area).title
	if npc_id in Hullabaloo.PEOPLE:
		return ZonePresence.label(Shuttle.HULLABALOO)
	if ChanceTalk.covers(GameState, npc_id, GameState.local_player_id):
		return ChanceTalk.title(ChanceTalk.place_of(GameState, npc_id))
	if npc_id == "lin" and BurrowVisits.lin(GameState) != "":
		return WalkArea.get_area(BurrowEnd.ID).title
	if NpcRounds.has(npc_id):
		return ZonePresence.label(GameState.npc_pose(npc_id).get("zone", ZonePresence.FARM))
	return {"tibby": "The Maybe", "roz": "Roz's claim", "rill": "Pump house",
		"ondine": "The Quills' ship", "nana": "The Quills' ship", "odile": "Pucker Lake",
		"hester": "The Umbra camp", "desmond": "The Umbra camp"}.get(npc_id, "")


func _fit() -> void:
	var extent: Vector2 = get_viewport().get_visible_rect().size
	extent.x *= FieldPhoneHUD.left_anchor(extent)
	_panel.size = Vector2(820, 524).min(extent - Vector2(24, 24))
	_panel.position = ((extent - _panel.size) * 0.5).floor().max(Vector2.ZERO)


func _open_hold() -> void:
	_token = maxi(Time.get_ticks_usec(), _token + 1)
	_pulse = 0
	_ask_hold()


## Opens or refreshes the hold, and sees to a no.
func _ask_hold() -> void:
	var token: int = _token
	var pulse: int = _pulse
	_said_at = Time.get_ticks_msec()
	_again_at = 0
	var kept: bool = await FarmCommands.request(&"npc_conversation", [npc_id, token, pulse])
	if _closing or not is_inside_tree() or token != _token or pulse != _pulse:
		return  # An answer to an older question.
	if kept:
		_tries = 0
	elif not GameState.npc_in_reach(npc_id) or _tries >= HOLD_TRIES:
		_release()  # The talk goes on without a hold, like a phone call.
	else:
		_tries += 1
		_again_at = Time.get_ticks_msec() + HOLD_RETRY_MS


func _end_hold() -> void:
	_over = true
	_release()


func _release() -> void:
	if _token != 0:
		var token: int = _token
		_token = 0
		FarmCommands.request(&"npc_conversation", [npc_id, token, -1])


func _exit_tree() -> void:
	_cancel_joke()
	_release()
	RoverController.input_blocked = _blocked_before
	if not is_instance_valid(_focus_before) or not _focus_before.is_inside_tree() or not _focus_before.is_visible_in_tree():
		return
	# A talk ending under an open note must not steal the note's focus: it goes back after.
	if PlaytestNotes.is_open():
		PlaytestNotes.return_focus_to(_focus_before)
	else:
		_focus_before.grab_focus()


func close() -> void:
	if _closing:
		return
	_closing = true
	_cancel_joke()
	_release()
	queue_free()


func _process(delta: float) -> void:
	# A farm signal between mouse down and up must leave the pressed button in place.
	if _dirty and not _mouse_down and (not _busy or _bunting_welcome_pending()):
		_refresh()
	if PlaytestNotes.is_open():
		_note_was_open = true
	elif _note_was_open:
		_note_was_open = false
		_refocus()
	if not PlaytestNotes.is_open() and _scroll.get_v_scroll_bar().visible:
		var axis: float = Pads.scroll_axis()
		var step: int = roundi(axis * 2.0 * FieldPhoneHUD.LOG_STICK_SPEED * delta)
		if step != 0:
			_reading = false  # The player is reading elsewhere now.
			_scroll.scroll_vertical += step
	if _token != 0:
		var now: int = Time.get_ticks_msec()
		if now - _opened >= GameState.TALK_LIMIT_MS:
			_end_hold()
		elif _again_at != 0:
			if now >= _again_at:
				_open_hold()
		elif now - _said_at >= GameState.TALK_REFRESH_MS:
			_pulse += 1
			_ask_hold()
	if npc_id == "kestrel" and not GameState.kestrel_present() and not ChanceTalk.covers(GameState, npc_id, GameState.local_player_id):
		close()
	elif _has_left() or (_over and not _left_dome and not _busy):
		_refresh()
	elif _picking_show and not _busy and GameState.npc_reach_problem(npc_id, GameState.local_player_id) != "":
		close()
	elif npc_id in ChanceTalk.PEOPLE and ChanceTalk.place_of(GameState, npc_id) != _chance_place:
		if not _busy:  # They went home at 06:00. What was asked before that is still answered.
			close()
	elif GameClock.get_day_index() != _drawn_day or (not _busy and GameState.talked_today(npc_id, GameState.local_player_id) != _drawn_hello):
		_refresh()


## Whatever the player scrolls themselves ends the pin on the answer. The talk's own scrolling never comes through here.
func _on_scroll_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if event is InputEventPanGesture or (wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]):
		_reading = false


func _on_bar_input(event: InputEvent) -> void:
	_on_scroll_input(event)
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		_reading = false


## A button released outside the window never tells the screen.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_mouse_down = false


## True once she has left the dome and nothing asked of her is still on its way.
func _has_left() -> bool:
	return _face_in_dome and not _left_dome and not _busy and not GameState.beside_in_dome(npc_id, GameState.local_player_id)


## Take focus back after a note over the talk closes (its field had it, and a
## refresh under the note may have freed the button that held it).
func _refocus() -> void:
	if _closing or not is_inside_tree() or _stops.is_empty():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if _reading and is_instance_valid(_answer) and not _left_dome:
		_answer.grab_focus()
		return
	if focused is Button and focused in _stops:
		return
	(_close_button if _left_dome or _busy else _safe_stop()).grab_focus()


func _bunting_welcome_due() -> bool:
	return npc_id == Hullabaloo.BUNTING and GameState.hullabaloo_stage == "landed"


func _bunting_welcome_pending() -> bool:
	return npc_id == Hullabaloo.BUNTING and FarmCommands.guest and not GameState.bunting_welcome_seen \
			and (GameState.bunting_caller == GameState.local_player_id or _reply == HullabalooCase.line("bunting_landed"))


func _begin_talk() -> void:
	if _bunting_welcome_due() and FarmCommands.guest and GameState.bunting_welcome_seen:
		# The reply beat the farm update. Neither command needs sending again.
		_refresh()
		return
	if _bunting_welcome_due() or not GameState.talked_today(npc_id, GameState.local_player_id):
		_busy = true
		_refresh()
		# The bay or shop may already be recording its daily greeting.
		while FarmCommands.guest and FarmCommands._waiting_side.has(&"talk_to_npc"):
			await get_tree().process_frame
			if _closing or not is_inside_tree():
				return
		var problem: String = ""
		if _bunting_welcome_due():
			# Only the welcome is speech. Another player may have got there first.
			var said: String = await _ask_hullabaloo(npc_id)
			if said == HullabalooCase.line("bunting_landed"):
				_reply = said
			elif _reply == "" and not _bunting_welcome_pending():
				problem = said
		elif not GameState.talked_today(npc_id, GameState.local_player_id):
			problem = await FarmCommands.request(&"talk_to_npc", [npc_id])
		if _closing or not is_inside_tree():
			return
		_busy = false
		if problem != "":
			GameState.phone_message.emit(problem)
			close()
			return
	if npc_id == PuckerCase.NPC and GameState.pucker_stage == "none":
		_busy = true
		_refresh()
		var refused: String = await _pucker_do("meet", "")
		if _closing or not is_inside_tree():
			return
		_busy = false
		_met_now = refused == ""
		# Two refusals need no word: the host has met her already and this farm is a moment behind, or is being asked now.
		# After any other she has not been met, so the player hears why.
		if refused not in ["", PuckerCase.line("not_now"), FarmCommands.WAITING_TEXT]:
			GameState.phone_message.emit(refused)
			close()
			return
	_refresh()


func _pucker_do(job: String, value: String) -> String:
	return str(await FarmCommands.request(&"pucker_do", [job, value]))


func _changed() -> void:
	_dirty = true


func _label(line: String, color: Color, font_size: int) -> Label:
	if line == "":
		return null
	var size: int = maxi(font_size, 24 if color == PaperPanel.INK else 20)
	var label: Label = PaperPanel.label(PlayerText.glue(line), size, color)
	label.add_theme_font_override(&"font", NotebookUI.hand_font())
	label.size.x = 450
	_rows.add_child(label)
	return label


## A story under way keeps passing remarks about past quests off the page. Some people have a line about
## a story for ever after it (`live` false): that one leaves room, or their remarks would never be heard.
## Remembers a greeting line so the face can follow whoever spoke last.
func _hear(line: Label) -> void:
	if line != null:
		_spoken.append(line)


func _story(line: String, live: bool = true) -> void:
	if line != "":
		_has_story = _has_story or live
		_hear(_label(line, PaperPanel.INK, 26))


func _button(line: String, action: Callable) -> Button:
	var button: Button = PaperPanel.button(line, action)
	button.size.x = 225
	return button


## What this player can give today: [{ "id", "name", "count", "dish" }], the bin's crops in the
## order they came in, then the dishes in their own hands, then cut gems from their pouch.
## Stones with one stamp share a tile. Empty once today's gift is given.
func _gifts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if NpcMoods.gifted_today(GameState, npc_id, GameState.local_player_id):
		return out
	var rows: Dictionary = {}
	for entry: Dictionary in GameState.harvest_bin:
		var crop_id: String = entry.get("crop_id", "")
		if entry.has("gift_id") or int(entry.get("advance", 0)) > 0 or GameState.crop(crop_id).is_empty():
			continue
		if not rows.has(crop_id):
			rows[crop_id] = { "id": crop_id, "name": GameState.crop_name(crop_id), "count": 0, "dish": false }
			out.append(rows[crop_id])
		rows[crop_id]["count"] += 1
	for dish: Dictionary in Cooking.displayable_dishes(GameState, GameState.local_player_id):
		out.append(dish.merged({ "dish": true }))
	var stones: Dictionary = {}
	for row: Dictionary in Gems.pouch(GameState, GameState.local_player_id):
		if not row.has("cut_tenths"):
			continue
		var id: String = GemGifts.MARK + Gems.stamp(row)
		if not stones.has(id):
			stones[id] = { "id": id, "name": Gems.label(row), "count": 0, "dish": false, "row": row }
			out.append(stones[id])
		stones[id]["count"] += 1
	return out


## The list that takes the choices' place: what there is, where it is, and how it went if
## they have been given it before. Every text here is a [PLACEHOLDER].
func _draw_gifts(gifts: Array[Dictionary]) -> void:
	_label("What will you give?", PaperPanel.STAMP, 22)
	for item: Dictionary in gifts:
		var line: String = "%s, %s in %s" % [item["name"], SP811.integer(int(item["count"])), "your hands" if item["dish"] else "the bin"]
		if item.has("row"):
			line = "%s, %s, in your gem pouch" % [item.name, Gems.carats(item.row)]
		var known: String = NpcMoods.gift_known(GameState, npc_id, item["id"], GameState.local_player_id)
		if known != "":
			line += " (%s)" % { "liked": "they liked this", "neutral": "they were polite about this", "disliked": "they did not like this" }[known]
		var key: Button = _add_action(line, _give.bind(item.id), NpcMoods.gift_reply(npc_id, item.id))
		_tile(key, item.id, item.name, item.count, known, &"pot" if item.dish else &"block")
		if item.has("row"):
			key.set_meta(&"row", item.row)
			key.set_meta(&"detail", line)


func _turn(page: String) -> String:
	_hold_sticks()
	if page == BACK:
		_return_to = _path.pop_back()
	else:
		_path.append(page)
		# A second press must not spend today's gift or turn, buy, or take an offer.
		_return_to = SAFE if page == MORE else BACK
	return ""


func _draw_bedding() -> void:
	_label(BED, PaperPanel.STAMP, 24)
	for row: Dictionary in Substrates.all():
		var id: String = row["id"]
		_label("%s. %s likes it. You have %d." % [row.name, Substrates.species_name(row.likes), GameState.substrate_stock.get(id, 0)], PaperPanel.INK, 22)
		_add_action("%s (%s CR)" % [row.name, SP811.integer(GameState.substrate_price(row, GameState.local_player_id))],
			FarmCommands.request.bind(&"buy_substrate", [id]), "Weighed twice. You do the spreading.")


func _draw_show(items: Dictionary, own: Dictionary) -> void:
	_label("Show a page. You aren't giving anything away.", PaperPanel.STAMP, 22)
	for key: String in items:
		var button: Button = _add_action(items[key], _show_page.bind(key), ShowAndTell.reply(npc_id, key, own))
		var known: String = ""
		if own.get("shown", {}).has(key):
			known = "liked" if DataManager.get_value(ShowAndTell.TABLE, npc_id + "/favorite") == key else "neutral"
		var page := StringName(key.get_slice(":", 0))
		_tile(button, key, items[key], 0, known, NotebookUI.STICKERS[page][0])


func _tile(key: Button, id: String, title: String, count: int, known: String, kind: StringName) -> void:
	key.set_meta(&"item", id)
	key.set_meta(&"known", known)
	key.set_meta(&"kind", kind)
	key.set_meta(&"count", count)
	var note: String = OPINIONS[known]
	if _picking_show and known == "neutral":
		note = "Shown before"
	key.tooltip_text = key.text
	key.set_meta(&"detail", "%s · %s" % [title, note])


## Only the four items on the current page need pictures. Keep the full button
## name for screen readers and draw the number, count and stamp around the art.
func _picture(key: Button, number: int) -> void:
	var id: String = key.get_meta(&"item")
	# A notebook page is "page:entry": the sticker takes the entry, as it does in the notebook.
	var stamp: String = id.get_slice(":", 1) if _picking_show else id
	key.autowrap_mode = TextServer.AUTOWRAP_OFF
	key.clip_text = true
	key.custom_minimum_size.y = 108
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color", &"font_hover_pressed_color", &"font_disabled_color"]:
		key.add_theme_color_override(state, Color.TRANSPARENT)
	var path: String = "res://assets/icons/%s.png" % id
	var art: Control
	if key.has_meta(&"row"):
		art = Gems.thumbnail(key.get_meta(&"row"), 60)
	elif _picking_gift and ResourceLoader.exists(path):
		var image := TextureRect.new()
		image.texture = load(path) as Texture2D
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art = image
	else:
		art = NotebookSticker.new(key.get_meta(&"kind"), true, stamp, 60)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_child(art)
	art.size = Vector2(60, 60)
	art.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	art.position.y -= 8
	var number_tag: Label = PaperPanel.label(str(number), 18)
	var badge: Label = PaperPanel.label(BADGES[key.get_meta(&"known")], 24, PaperPanel.STAMP)
	badge.name = "Badge"
	var tags: Array[Label] = [number_tag, badge]
	var count: Label = null
	if int(key.get_meta(&"count")) > 0:
		count = PaperPanel.label(SP811.integer(key.get_meta(&"count")), 20)
		tags.append(count)
	for tag: Label in tags:
		tag.autowrap_mode = TextServer.AUTOWRAP_OFF
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key.add_child(tag)
	number_tag.position = Vector2(7, 3)
	badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	badge.position.x -= 7
	if count != null:
		count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		count.position.y -= 4
	_caption(key)


func _caption(key: Button) -> void:
	key.focus_entered.connect(_describe.bind(key))
	key.mouse_entered.connect(_describe.bind(key))
	key.mouse_exited.connect(_describe_focus)


func _describe(key: Button) -> void:
	_detail.text = key.get_meta(&"detail")


## The caption follows the tile in focus; Back, More and Goodbye have none.
func _describe_focus() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	_detail.text = focused.get_meta(&"detail", "") if focused is Button and focused in _choices else ""


func _blank() -> void:
	_detail.text = ""


func _show_page(key: String) -> String:
	var issue: String = await FarmCommands.request(&"npc_show", [npc_id, key])
	if issue == "" and not _closing and is_inside_tree():
		_path.clear()
		_reading = true
	return issue


func _ask_hullabaloo(speaker: String) -> String:
	return str(await HullabalooCase.ask_talk(speaker))


func _give(item_id: String) -> String:
	var problem: String = await FarmCommands.request(&"npc_gift", [npc_id, item_id])
	# A refusal on a second press says nothing about the first gift.
	if problem in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
		_gift_uncertain = true
	elif problem == "":
		_gift_uncertain = false
	if problem == "" and not _closing and is_inside_tree():
		_path.clear()
		# A second press must not answer whatever the talk goes on with.
		if not PlaytestNotes.is_open():
			_close_button.grab_focus()
	return problem


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	# The farm can arrive while the reply is on its way, or after a timeout closed the talk.
	if _bunting_welcome_pending():
		_reply = HullabalooCase.line("bunting_landed")
		GameState.bunting_welcome_seen = true
	var focused: Control = get_viewport().gui_get_focus_owner()
	_dirty = false
	_place.text = _where()
	var focus_index: int = PadPlace.button_index(_stops, focused)
	var on_item: String = focused.get_meta(&"item", "") if focus_index >= 0 else ""
	var on_stop: String = focused.get_meta(&"stop", "") if focus_index >= 0 else ""
	_detail.hide()
	_open_button = null
	for box: Container in [_rows, _actions, _back_slot, _lake_slot]:
		if box != null:
			for child: Node in box.get_children():
				box.remove_child(child)
				child.queue_free()
	_spoken.clear()
	_offer_labels.clear()
	_choices.clear()
	_stops.clear()
	var who: String = GameState.local_player_id
	var day: int = GameClock.get_day_index()
	if (_picking_show or JOKE in _path) and day != _drawn_day:
		_path.clear()
	_drawn_day = day
	_drawn_hello = GameState.talked_today(npc_id, GameState.local_player_id)
	# She has left the dome: the talk ends with her line, and stays ended.
	_left_dome = _left_dome or _has_left()
	if _over and not _left_dome and not _busy:
		_time_up = true
		_left_dome = true
	if _left_dome:
		_release()
		if _picking_gift and not _gift_uncertain:
			_reply = GIFT_KEPT_LINE
		_path.clear()
		_speak(TIME_UP_LINE if _time_up else leaving_line())
		_label(_reply, PaperPanel.INK, 22)
		_label(TIME_UP_LINE if _time_up else leaving_line(), PaperPanel.INK, 24)
		_stops.append(_close_button)
		for button: Button in _stops:
			button.disabled = false
		if not PlaytestNotes.is_open():
			_close_button.grab_focus()
		return
	var mood: Dictionary = GameState.npc_mood(npc_id)
	var bond: Dictionary = NpcMoods.bond(GameState, npc_id, who)
	var pages: Dictionary = ShowAndTell.choices(GameState, npc_id, who) if _picking_show else {}
	if _picking_show and pages.is_empty():
		_path.clear()
	var gifts: Array[Dictionary] = _gifts()
	if _picking_gift and gifts.is_empty():
		_path.clear()
	elif _picking_gift and on_item != "" and _return_to == "":
		# The item can change pages when a friend takes something earlier in the bin.
		var index: int = gifts.find_custom(func(item: Dictionary) -> bool: return item.id == on_item)
		if index >= 0:
			_path.resize(_path.find(GIFT) + 1)
			for page: int in floori(index / 4.0):
				_path.append(MORE)
	var friendship: int = int(bond["friendship"])
	_status.text = "%s     Friendship %d / 100" % [mood.label, friendship]
	if _path.is_empty():
		_greeting(who, day, mood, friendship)
	elif _path == [MORE]:
		_label("How are they? " + str(mood.reason), PaperPanel.INK, 24)
	var memory_at: int = _rows.get_child_count()
	_answer = _label(_reply, PaperPanel.INK, 22)
	if _reading and _answer != null:
		_answer.focus_mode = Control.FOCUS_ALL
		PaperPanel.ring_inside(_answer)
	var offer: Dictionary = {}
	if JOKE in _path:
		_draw_joke()
	elif _picking_gift:
		_draw_gifts(gifts)
	elif _picking_show:
		_draw_show(pages, bond)
	elif BED in _path:
		_draw_bedding()
	else:
		offer = GameState.npc_mood_quest(npc_id, GameState.local_player_id)
		_draw_talk(offer, gifts, mood, who)
	if not _paginate():
		# An emptied page goes back one page.
		_path.pop_back()
		_return_to = SAFE
		_refresh()
		return
	# Keep the memory on More when there is one, otherwise just below the greeting.
	var has_more: bool = _choices.any(func(button: Button) -> bool: return button.get_meta(&"stop") == MORE)
	if _path == [MORE] or (_path.is_empty() and not has_more):
		var memory: Array = bond.memory
		if not memory.is_empty() and day - int(memory.back().day) <= 3:
			var remembered: Label = _label(_character.memory_lines.get(memory.back().kind, ""), PaperPanel.STAMP, 20)
			if remembered != null:
				_rows.move_child(remembered, memory_at)
	var offer_shown: bool = _stops.any(func(button: Button) -> bool: return button.get_meta(&"stop", "") == "Accept")
	if not offer_shown:
		for line: Label in _offer_labels:
			_rows.remove_child(line)
			line.queue_free()
		_offer_labels.clear()
	# The line the person is speaking now: the answer, else the last thing they said in the greeting.
	var line: String = _reply
	if line == "" and not _spoken.is_empty():
		line = _spoken.back().text
	elif line == "" and _rows.get_child_count() > 0:
		line = (_rows.get_child(0) as Label).text
	_speak(line)
	_stops.append(_close_button)
	for button: Button in _stops:
		button.disabled = _busy and button != _close_button
	var target: Button = _close_button
	if not _busy:
		if _return_to != "":
			focus_index = _index_of_stop(_return_to, _stops.find(_safe_stop()))
			_return_to = ""
		elif _first_focus and (focus_index < 0 or focused == _close_button):
			focus_index = _stops.find(_safe_stop())
		elif on_item != "":
			focus_index = _choices.size()
			for index: int in _choices.size():
				if _choices[index].get_meta(&"item", "") == on_item:
					focus_index = index
		elif focused == _close_button:
			focus_index = _stops.size() - 1
		elif on_stop != "" or _open_button != null:
			focus_index = _index_of_stop(on_stop, _stops.size() - 1)
		target = _stops[clampi(focus_index, 0, _stops.size() - 1)]
		if target == _open_button and on_stop != target.get_meta(&"stop"):
			target = _close_button
		_first_focus = false
	if not PlaytestNotes.is_open():
		if _reading and _answer != null:
			# Keep the answer in view and a second press away from the offer and Close.
			PadPlace._take(_rows, _answer, false)
		else:
			_refocusing = true
			target.grab_focus()
			_refocusing = false
	_describe_focus()
	var offer_id: String = offer.get("id", "") if offer_shown else ""
	if not _busy and offer_id != "" and (offer_id != _seen_offer or day != _seen_day):
		_seen_offer = offer_id
		_seen_day = day
		_show_offer()
		_record_offer()


## One place for the face: Leopold answers some lines on the couple's shared page, whoever's talk it is.
func _speak(line: String) -> void:
	if npc_id == "aurelia":
		var face: String = "leopold" if line.begins_with("Leopold:") else npc_id
		if _speaker.text != NpcFigure.NAMES[face]:
			var next := NpcPortraitView.new()
			_portrait.replace_by(next)
			_portrait.free()
			_portrait = next
			_speaker.text = NpcFigure.NAMES[face]
			_portrait.show_person(face, _speaker.text)
	_portrait.speak(NpcTalk.mood_of(npc_id), line)


func _greeting(who: String, day: int, mood: Dictionary, friendship: int) -> void:
	var definition: Dictionary = _character["moods"][mood["mood"]]
	_has_story = false
	if npc_id == PuckerCase.NPC:  # The day she is met she says who she is; after that, how the lake is.
		_story(PuckerCase.line("meet_line") if _met_now else PuckerCase.now_line(GameState), _met_now or PuckerCase.job_line(GameState) != "")
	if npc_id in ElevatorTalk.PLACES:
		_story(ElevatorTalk.now_line(GameState.elevator_state, npc_id), int(GameState.elevator_state.get("tea_day", 0)) == 0)
	var errand: String = NpcMoods.errand_line(GameState, npc_id, who)
	# In place of small talk only: an errand, a quest and a story line all keep their own place.
	var gift: String = StationGifts.said_by(npc_id, GameState.station_gifts, day, GameState.world_seed)
	var far: bool = ChanceTalk.covers(GameState, npc_id, who)
	var chance: Array = ChanceTalk.topic(GameState, npc_id, who).get("lines", []) if far else []
	var idle: String = FarTalks.idle(npc_id, day) if far else ""
	if errand != "":
		_hear(_label(errand, PaperPanel.INK, 24))
	elif not chance.is_empty():
		_story(" ".join(chance))
	elif gift != "":
		_hear(_label(gift, PaperPanel.INK, 24))
	elif idle != "":
		_hear(_label(idle, PaperPanel.INK, 24))
	else:
		var friendly: Array = definition["friend_lines"] if friendship >= int(_character["friend_at"]) else []
		_hear(_label(NpcMoods.daily_line(GameState.world_seed, day, npc_id, mood["mood"], definition["lines"], friendly), PaperPanel.INK, 24))
	_story(HygrometerCase.after_line(GameState, npc_id), false)
	if npc_id in UmbraTalk.PEOPLE:
		_story(UmbraTalk.now_line(GameState, npc_id, who), false)
		_story(UmbraTalk.later_line(GameState, npc_id, who, day))  # On its days, instead of an after line.
	if npc_id == DownstreamCase.NPC:
		_story(DownstreamCase.now_line(GameState), DownstreamCase.next_mark(GameState) != "")
	if npc_id == Hullabaloo.BUNTING:
		_story(CurioCase.announcement(GameState.world_seed, day, true), false)
	# Before the first stage, an empty lookup would print the whole list of lines.
	var stage: String = HullabalooCase.stage(GameState.hullabaloo_state)
	if npc_id in Hullabaloo.PEOPLE and stage != "" and HullabalooCase.conversation(GameState.hullabaloo_state).get("speaker", "") != npc_id:
		_story(HullabalooCase.talk_line(GameState.hullabaloo_state, npc_id),
				stage != "shelved")
	if LoudCase.open(GameState):
		_story(LoudCase.talk_line(GameState.hullabaloo_state, npc_id))
	if KnobCase.open(GameState):
		_story(KnobCase.talk_line(GameState.hullabaloo_state, npc_id), not QuestEngine.is_done(GameState, KnobCase.QUEST_ID, who))
	if not _has_story and errand == "" and gift == "":
		_hear(_label(NpcMoods.after_line(GameState, npc_id, who, day), PaperPanel.INK, 22))


## Find a button by its text even if the rows above it changed.
## A talk that starts, or gains Open while that button goes, has it on Close.
func _index_of_stop(on_stop: String, focus_index: int) -> int:
	for index: int in _stops.size():
		if on_stop != "" and _stops[index].get_meta(&"stop", "") == on_stop:
			return index
	return focus_index


## The quest offer, the choices, the gift button and what they sell.
func _draw_talk(offer: Dictionary, gifts: Array[Dictionary], mood: Dictionary, who: String) -> void:
	if _offered_open and GameState.pucker_stage == "q7":
		return
	if npc_id in ElevatorTalk.PLACES:
		for id: String in [PenhallowDoubleNine.ID, PenhallowWindowJam.ID, UpshawStoolMark.ID]:
			var job := SideCase.rules(id) as UpshawJob
			if job.person == npc_id and job.offered(GameState):
				_add_action(job.line("topic"), _to_hotel.bind(id))
	var hullabaloo_conv: Dictionary = HullabalooCase.conversation(GameState.hullabaloo_state)
	if hullabaloo_conv.get("speaker", "") == npc_id and not _bunting_welcome_due():
		_add_action(HullabalooCase.line("ask_" + HullabalooCase.stage(GameState.hullabaloo_state)), _ask_hullabaloo.bind(npc_id), str(hullabaloo_conv["text"]))
	if npc_id == Hullabaloo.PRU and KnobCase.open(GameState) and GameState.knob_stage == "":
		_add_action(KnobCase.line("ask"), KnobCase.ask_start, KnobCase.line("asked"))
	if npc_id == Hullabaloo.OTTO and LoudCase.open(GameState) and LoudCase.stage(GameState.hullabaloo_state) == "":
		_add_action(LoudCase.line("otto_offer"), LoudCase.ask_lend, LoudCase.line("otto_lent"))
	if npc_id == SecondCase.NPC and BreakfastCase.open(GameState) and GameState.breakfast_stage in ["", "solved"]:
		var topic := BreakfastCase.line("talk" if GameState.breakfast_stage == "" else "tell")
		_add_action(topic, _ask_breakfast.bind(GameState.breakfast_stage))
	if npc_id == SecondCase.NPC and BreakfastCase.served(GameState):
		_add_action(BreakfastCase.line("sit"), BreakfastCase.sit_down)
	if npc_id == PuckerCase.NPC and LakeJobs.offered(GameState, LakeOverflowQuest.ID):
		_add_action(LakeOverflowQuest.line("topic"), _to_lake_job.bind(LakeOverflowQuest.ID))
	if npc_id == "hester" and LakeJobs.offered(GameState, UmbraBlanketQuest.ID):
		_add_action(UmbraBlanketQuest.line("topic"), _to_lake_job.bind(UmbraBlanketQuest.ID))
	if npc_id == PuckerCase.NPC and GameState.pucker_stage == "q7":
		_add_action(PuckerCase.line("opening_scene/replay"), _replay_opening)
	if npc_id == PuckerCase.NPC and PuckerCase.bench_open(GameState):
		_add_action(PuckerCase.bench_words(GameState.pucker_state), _to_pucker_bench)
	if npc_id == PuckerCase.NPC and PuckerCase.wait_open(GameState):
		_add_action(PuckerCase.line("talk_wait"), _pucker_do.bind("wait", ""), PuckerCase.line("wait_done"))
	# Until the first half is poured, the fish's home can still be changed.
	if npc_id == PuckerCase.NPC and GameState.pucker_stage == "refuge" and PuckerCase.quest_open(GameState, PuckerCase.QUEST_DROP):
		var other: String = "cove" if GameState.pucker_refuge == "drip" else "drip"
		_add_action(PuckerCase.line("talk_move_" + other), _pucker_do.bind("refuge", other), PuckerCase.line("say_moved_" + other))
	if npc_id == DownstreamCase.NPC:
		for topic: Dictionary in DownstreamCase.topics(GameState, who):
			_add_action(topic["text"], _ask_topic.bind(topic), topic["reply"])
	if npc_id in UmbraTalk.PEOPLE:
		if UmbraTalk.business(GameState, npc_id):
			_add_action(UmbraTalk.value("quest"), _to_umbra_quest)
		var asked: String = UmbraTalk.topic(GameState, npc_id, who)
		if asked != "":
			for i: int in 2:
				_add_action(UmbraTalk.value(asked + "/say")[i], FarmCommands.request.bind(&"npc_choose",
						[npc_id, "umbra_%s_%d" % [asked, i + 1]]), UmbraTalk.value(asked + "/reply")[i])
	var talk: Dictionary = ChanceTalk.topic(GameState, npc_id, who) if ChanceTalk.covers(GameState, npc_id, who) else {}
	for i: int in talk.get("say", []).size():
		_add_action(talk.say[i], FarmCommands.request.bind(&"npc_choose", [npc_id, ChanceTalk.choice_id(talk, i)]), talk.reply[i]).set_meta(&"safe", true)
	if not offer.is_empty():
		# Dropped again if the buttons land on a page that is not this one.
		for label: Label in [_label(str(offer["title"]), PaperPanel.STAMP, 22),
				_label(str(offer.get("offer_line", "")), PaperPanel.INK, 26),
				_label(str(offer["steps"][0]["text"]), PaperPanel.INK, 24)]:
			if label != null:
				_offer_labels.append(label)
		_add_action("Accept", FarmCommands.request.bind(&"accept_mood_quest", [offer["id"]])).focus_entered.connect(_on_accept_focus)
		_add_action("Not now", FarmCommands.request.bind(&"decline_mood_quest", [offer["id"]]))
	var talk_count: int = 0
	for choice: Dictionary in NpcMoods.available_choices(GameState, npc_id, who):
		# Their small talk waits until you have answered what they just told you about.
		if talk_count >= (3 if gifts.is_empty() else 2) or not talk.is_empty():
			break
		talk_count += 1
		var replies: Dictionary = choice["replies"]
		_add_action(choice["text"], FarmCommands.request.bind(&"npc_choose", [npc_id, choice["id"]]), replies.get(mood["mood"], replies[_character["normal_mood"]])).set_meta(&"safe", true)
	if not gifts.is_empty():
		_add_action(GIFT, _turn.bind(GIFT), "", true).set_meta(&"safe", true)
	if npc_id == "lin":
		_add_action(BED, _turn.bind(BED), "", true).set_meta(&"safe", true)
	if ShowAndTell.available(GameState, npc_id, who):
		_add_action(SHOW, _turn.bind(SHOW), "", true).set_meta(&"safe", true)
	if _drawn_hello and _drawn_day != _joked and NpcMoods.bond(GameState, npc_id, who).get("joked", -1) != _drawn_day and Jokes.near(GameState, npc_id, who):
		_add_action(JOKE, _open_joke, "", true).set_meta(&"safe", true)
	if npc_id == PuckerCase.NPC and GameState.pucker_stage == "stocked" and PuckerCase.quest_open(GameState, PuckerCase.QUEST_OPENING):
		_offered_open = true
		_open_button = _add_action(PuckerCase.line("talk_open"), _pucker_do.bind("open", ""), PuckerCase.line("done_q7"))


func _open_joke() -> String:
	if not GameState.talked_today(npc_id, GameState.local_player_id):
		return "Say hello again first."  # The day turned before the page was drawn again.
	_joke = Jokes.deal(GameState, npc_id, GameState.local_player_id, GameClock.get_day_index())
	if _joke.is_empty():
		return "Come back tomorrow for another joke."
	_reply = ""
	return _turn(JOKE)


func _draw_joke() -> void:
	var words := Jokes.words(npc_id)
	if _joke.has("tell"):
		_hear(_label(words.ask, PaperPanel.INK, 26))
		for key: String in _joke.tell:
			var row: Array = _joke.tell[key]
			var answer: String = words.groan if row[0] in words.groans else words.laugh
			var button := _add_action(row[2], _swap.bind(key, Jokes.TELL), "%s %s\n%s" % [row[1], row[2], answer])
			button.set_meta(&"detail", row[1])
			_caption(button)
		_detail.show()
	else:
		var row: Array = _joke.row
		_hear(_label(row[1], PaperPanel.INK, 26))
		for i: int in 3:
			var ending: int = (_joke.start + i) % 3
			var answer: String = words.right if ending == 0 else words.wrong
			_add_action(row[2 + ending], _swap.bind(_joke.key, ending), row[2] + " " + answer)


func _cancel_joke() -> void:
	if _joke_wait:
		_joke_wait = false
		FarmCommands.cancel_wait()


func _swap(key: String, ending: int) -> String:
	_joke_wait = FarmCommands.guest and not FarmCommands._waiting
	var issue: String = await FarmCommands.request(&"npc_joke", [npc_id, _joke.day, key, ending])
	_joke_wait = false
	if not _closing and is_inside_tree():
		if issue == "":
			_joked = _joke.day
			_path.clear()
			_reading = true
		elif FarmCommands.guest and FarmCommands._no_answer.get(&"npc_joke", false):
			return "No answer from the host. Check your joke page when the farm catches up."
	return issue


func _replay_opening() -> String:
	var lake := get_tree().get_first_node_in_group(PuckerLake.GROUP) as PuckerLake
	if lake != null:
		lake.play_opening()  # Waits for this panel to leave the tree.
	close()
	return ""


# `room` stays untyped: a room freed with its page cannot be passed to a Node.
static func _hand_on(open: Callable, room: Variant) -> void:
	if is_instance_valid(room):
		open.call(room)


## Slice 483: Odile's page opens once this talk is gone: beside another panel it stays shut.
func _to_pucker_bench() -> String:
	tree_exited.connect(_hand_on.bind(PuckerBenchUI.open_for, get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	close()
	return ""


## Slice 571: the same way over to Hester's quest page.
func _to_umbra_quest() -> String:
	tree_exited.connect(_hand_on.bind(UmbraTalkUI.open_for.bind(UmbraQuests.HESTER), get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	close()
	return ""


func _to_lake_job(id: String) -> String:
	var open := func(parent: Node) -> void: LakeJobs.open(parent, id)
	tree_exited.connect(_hand_on.bind(open, get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	close()
	return ""


func _to_hotel(id: String) -> String:
	if id == UpshawStoolMark.ID and ElevatorTop.merritt_up(GameState.elevator_state, GameClock.get_hour()):
		return UpshawStoolMark.new().line("away")
	var open := SideCardUI.open_for.bind(id, UpshawJob.describe.bind(id))
	tree_exited.connect(_hand_on.bind(open, get_parent()), CONNECT_ONE_SHOT | CONNECT_DEFERRED)
	close()
	return ""


func _ask_breakfast(stage: String) -> String:
	var reply: String = await FarmCommands.request(&"breakfast_talk", [stage])
	return reply if is_inside_tree() else ""


## Slice 391: what a topic asks of the farm. One with no action is only Rick talking.
func _ask_topic(topic: Dictionary) -> String:
	match topic["action"]:
		&"downstream_talk":
			return await FarmCommands.request(&"downstream_talk", topic["args"])
		&"downstream_water":
			return await FarmCommands.request(&"downstream_water", topic["args"])
		&"downstream_old_one":
			return await FarmCommands.request(&"downstream_old_one", topic["args"])
	return ""


func _record_offer() -> void:
	var problem: String = await FarmCommands.request(&"npc_offer_seen", [npc_id])
	if not _closing and is_inside_tree() and problem != "":
		_reply = problem
		_refresh()


func _add_action(line: String, ask: Callable, reply: String = "", turn: bool = false) -> Button:
	var button: Button = _button(line, _act.bind(ask, reply, turn))
	button.set_meta(&"stop", line)
	_stops.append(button)
	return button


## The first button focus may rest on when a talk or a page opens: a choice or a page, never an
## offer, a purchase, Open or Goodbye. Without one it is Back, and Goodbye when nothing else is left.
func _safe_stop() -> Button:
	for button: Button in _stops:
		if button.get_meta(&"safe", false):
			return button
	var back: int = _index_of_stop(BACK, -1)
	return _stops[back] if back >= 0 else _close_button


## A long answer can push the offer out of view while Accept stays on screen: scroll it back in,
## by no more than it needs. Its first line wins when it is taller than the view.
func _show_offer() -> void:
	# The new labels have no place before the next layout.
	await get_tree().process_frame
	_scroll_to_offer()


func _on_accept_focus() -> void:
	if not _refocusing:
		_show_offer()


func _scroll_to_offer() -> void:
	if _closing or _reading or not is_inside_tree() or _offer_labels.is_empty():
		return
	var last: Label = _offer_labels[-1]
	var low: int = ceili(last.position.y + last.size.y - _scroll.size.y)
	_scroll.scroll_vertical = mini(maxi(_scroll.scroll_vertical, low), floori(_offer_labels[0].position.y))


## Buttons to keep from `start`: Accept stays on one page with Not now.
func _take(items: Array[Button], start: int, count: int) -> int:
	if count > 1 and items[start + count - 1].get_meta(&"stop", "") == "Accept":
		return count - 1
	return count


## Lay out only the current slice. Reserve a place for Open before splitting the list.
func _paginate() -> bool:
	var items: Array[Button] = _stops
	_stops = []
	# Open is not a numbered choice: it stays out of the list and the keys.
	var open: Button = _open_button
	if open != null:
		items.erase(open)
	var grid: bool = _picking_gift or _picking_show
	var sub: bool = grid or BED in _path or JOKE in _path
	var depth: int = 0
	for page: String in _path:
		depth = depth + 1 if page == MORE else 0
	var start: int = 0
	# A grid shows four tiles and More in its footer. Any other page shows at most four numbered choices, More among them.
	var wide: int = 5 if grid else 4
	var limit: int = wide if sub else 4 - int(open != null)
	for level: int in depth:
		if items.size() - start <= (4 if grid else limit):
			start = items.size()
			break
		start += _take(items, start, limit - 1)
		limit = wide
	var more: bool = items.size() - start > (4 if grid else limit)
	var keep: int = _take(items, start, limit - 1) if more else items.size() - start
	for i: int in items.size():
		if i >= start and i < start + keep:
			_stops.append(items[i])
		else:
			items[i].free()
	if open != null and not _path.is_empty():
		open.free()
		_open_button = null
		open = null
	if _stops.is_empty() and not _path.is_empty():
		return false
	if more:
		_add_action(MORE, _turn.bind(MORE), "", true).set_meta(&"safe", true)
	_choices.assign(_stops)
	if not _path.is_empty():
		_add_action(BACK, _turn.bind(BACK), "", true)
	_actions.columns = 2 if _choices.size() > 2 else 1
	if grid:
		_actions.columns = 4
		_detail.show()
	for i: int in _stops.size():
		var button: Button = _stops[i]
		if i < mini(4, _choices.size()):
			button.text = "%d. %s" % [i + 1, button.text]
		if button.get_meta(&"stop") == BACK or (grid and button.get_meta(&"stop") == MORE):
			_back_slot.add_child(button)
			if grid or JOKE in _path:
				button.focus_entered.connect(_blank)
		else:
			_actions.add_child(button)
			if grid:
				_picture(button, i + 1)
	if grid:
		while _actions.get_child_count() < 4:
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_actions.add_child(gap)
	if open != null:
		_lake_slot.add_child(open)
		_stops.append(open)  # Always one step up from Close.
	# The place for Open is kept while Open is on offer, and on every page Back can be pressed from: Back must not move under a second click.
	if _lake_slot != null:
		_lake_slot.custom_minimum_size.x = LAKE_SLOT if open != null or not _path.is_empty() else 0.0
	return true


func _act(ask: Callable, reply: String, turn: bool = false) -> void:
	if _busy or _closing:
		return
	# A press can arrive before the first frame of the new day.
	if _over or (_picking_show and (_drawn_day != GameClock.get_day_index() or _has_left())):
		_refresh()
		return
	_reading = false
	_busy = true
	# Nothing else can be pressed while the answer is on its way, except Goodbye. The focus stays where it was.
	for button: Button in _stops:
		button.disabled = button != _close_button
	var problem: String = await ask.call()
	if _closing or not is_inside_tree():
		return
	_busy = false
	# Turning a page keeps the answer above it.
	if problem != "" or not turn:
		_reply = problem if problem != "" else reply
	_scroll.scroll_vertical = 0
	_refresh()
	# The new rows have no place before the next layout, and a farm signal can rebuild them until then.
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if _reply != "" and not _reading and not turn and is_instance_valid(_answer) and _scroll.is_ancestor_of(_answer):
		_scroll.ensure_control_visible(_answer)
	_scroll_to_offer()


## Consume keyboard and pad events before the phone, pause menu or world see them.
## Mouse events use the full-screen GUI shade and normal button signals.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_mouse_down = event.pressed
	# A playtest note over the talk takes every key; F11 is the note's own key.
	if PlaytestNotes.is_typing() or PlaytestNotes.is_open():
		return
	var key_now := event as InputEventKey
	if key_now != null and key_now.physical_keycode == KEY_F11:
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	get_viewport().set_input_as_handled()
	if _closing:
		return
	if event.is_action_pressed(&"ui_cancel"):
		# Back waits for a busy request, as Goodbye does not: leave instead.
		if not _path.is_empty() and not _busy:
			_act(_turn.bind(BACK), "", true)
		else:
			close()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var code: int = key.keycode if key.keycode != 0 else key.physical_keycode
		if code in [KEY_PAGEUP, KEY_PAGEDOWN]:
			_reading = false
			_scroll.scroll_vertical += int(_scroll.size.y) * (-1 if code == KEY_PAGEUP else 1)
			return
		var index: int = code - KEY_1
		if index >= 0 and index < mini(_choices.size(), 4) and not _busy:
			_choices[index].pressed.emit()
			return
	if event is InputEventJoypadMotion and not _fresh_push(event as InputEventJoypadMotion):
		return
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	var focused: Control = get_viewport().gui_get_focus_owner()
	if direction != 0 and _busy:
		_close_button.grab_focus()  # The one button that still works.
	elif direction != 0:
		_reading = false
		_stops[posmod(PadPlace.button_index(_stops, focused) + direction, _stops.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused is Button and focused in _stops and not (focused as Button).disabled:
		(focused as Button).pressed.emit()


## A stick sends many events for one push. Only the first one moves the focus.
func _fresh_push(motion: InputEventJoypadMotion) -> bool:
	var stick: int = _stick_key(motion.device, motion.axis)
	var held: int = _pushed.get(stick, 0)
	var way: int = held
	if absf(motion.axis_value) < DialUI.STICK_REST:
		way = 0
	elif absf(motion.axis_value) >= _push_at():
		way = 1 if motion.axis_value > 0.0 else -1
	_pushed[stick] = way
	return way != 0 and way != held


## A push counts from where the ui actions fire, so nothing between the two is lost.
func _push_at() -> float:
	return minf(InputMap.action_get_deadzone(&"ui_up"), InputMap.action_get_deadzone(&"ui_down"))


func _stick_key(device: int, axis: int) -> int:
	return device * 16 + axis


## A stick already held when the list opens is not a new push.
func _hold_sticks() -> void:
	_pushed.clear()
	for device: int in Pads.connected():
		for axis: int in 4:
			var value: float = Pads.axis_value(device, axis as JoyAxis)
			if absf(value) >= _push_at():
				_pushed[_stick_key(device, axis)] = 1 if value > 0.0 else -1


func _unhandled_input(_event: InputEvent) -> void:
	if not PlaytestNotes.is_open():
		get_viewport().set_input_as_handled()
