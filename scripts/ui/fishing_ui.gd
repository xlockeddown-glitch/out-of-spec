class_name FishingUI
extends Control
## Slice 326: the fishing panel. open_fishing(parent, spot_id) casts a line (asks the
## host for a bite), plays the timing bar (FishingBar) and asks the host to reel it in;
## open_log(parent) lists every species (unknown ones as ???); open_bag(parent) lists the
## fish the player holds and sells them. Each player fishes alone.
## Press interact / accept to stop the marker inside the zone; cancel closes.
## While a line is out the pad starts on the track, where A stops the marker.

const BAR_SIZE: Vector2 = Vector2(640, 44)
## [PLACEHOLDER] How far one press of up or down moves the catch log, px.
const LOG_STEP_PX: int = 140
## The bag shows this many fish, the best ones; the rest move up as fish are sold.
const MOST_ROWS: int = 60
## A Pucker Lake catch beside its line, px: the pictures are 256 x 160.
const PICTURE_SIZE: Vector2 = Vector2(154, 96)
const OUT_OF_DATE: String = "Your fish or their price changed. Look again before you sell."  # [PLACEHOLDER]

var _spot: String = ""
var _log_mode: bool = false
var _bag_mode: bool = false
var _bar: FishingBar
var _title: Label
var _info: Label
var _water: Label  # conditions at the West River or Pucker Lake
var _picture: TextureRect  # the catch, at Pucker Lake only
var _track: Control
var _buttons: Container
var _again: Button
var _close: Button
var _scroll: ScrollContainer
var _focus_before: Control
var _playing: bool = false
var _watch_spot: bool = false
var _pressed: bool = false
var _skip_input: bool = false
## The log, the bag or the notebook opened from this panel: while it is up, a press is its own.
var _over: Control
## The bag: its rows, the SELL button of each, every button by what it sells (a fish id, or a
## species id for the rest of a kind), the button the pad goes to or else its row, the "sell the
## rest" button that was pressed once, its words before and the sale it showed, the day the
## prices are for, and whether a sale waits on the host.
var _rows: VBoxContainer
var _sells: Array[Button] = []
var _sellers: Dictionary = {}
var _focus_on: String = ""
var _focus_at: int = 0
var _armed: Button
var _armed_text: String = ""
var _armed_species: String = ""
var _armed_deal: Dictionary = {}
var _bag_day: int = 0
var _busy: bool = false


static func open_fishing(parent: Node, spot_id: String) -> FishingUI:
	var ui := FishingUI.new()
	ui._spot = spot_id
	parent.add_child(ui)
	return ui


static func open_log(parent: Node) -> FishingUI:
	var ui := FishingUI.new()
	ui._log_mode = true
	parent.add_child(ui)
	return ui


static func open_bag(parent: Node) -> FishingUI:
	var ui := FishingUI.new()
	ui._bag_mode = true
	parent.add_child(ui)
	return ui


func _ready() -> void:
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	if _spot in Fishing.OUTDOORS:
		# Keep the walker and the cast in view above the controls.
		center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		center.grow_horizontal = Control.GROW_DIRECTION_BOTH
		center.grow_vertical = Control.GROW_DIRECTION_BEGIN
		# The farm's on-foot hint occupies the last row.
		center.offset_bottom = -84
	else:
		center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = ScopeTheme.SHELL
	panel.custom_minimum_size = Vector2(1000 if _bag_mode else 720, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8 if _spot in Fishing.OUTDOORS else 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	if _spot in Fishing.OUTDOORS:
		# Leave room above the river report for the walker at large text sizes.
		header.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		_title = ScopeTheme.label("", ScopeTheme.CARD_INK, 24)
	else:
		header.theme_type_variation = ScopeTheme.HEADER
		_title = Label.new()
		_title.theme_type_variation = ScopeTheme.TITLE
		_title.add_theme_font_size_override(&"font_size", 50)
	header.add_child(_title)
	column.add_child(header)
	if _log_mode:
		_build_log(column)
	elif _bag_mode:
		_build_bag(column)
	else:
		_build_bar(column)
	_close = ScopeTheme.button("CLOSE  (%s)" % Controls.key_label(&"ui_cancel"), 22)
	_close.pressed.connect(close)
	if _spot in Fishing.OUTDOORS:
		_buttons.add_child(_close)
		var ring: StyleBoxFlat = ScopeTheme.focus_box()
		ring.draw_center = false
		ring.shadow_size = 0
		for button: Control in _buttons.get_children():
			button.add_theme_stylebox_override(&"focus", ring)
	else:
		column.add_child(_close)
	if _log_mode or _bag_mode:
		_focus_before = get_viewport().gui_get_focus_owner()
	if _log_mode:
		_close.grab_focus()
	elif _bag_mode:
		_fill_bag()
		GameState.fish_market_changed.connect(_on_market_changed)
	else:
		GameState.farm_loaded.connect(_on_load)
		_watch_spot = Fishing.at_spot(GameState, GameState.local_player_id, _spot)
		_cast()


func _build_log(column: VBoxContainer) -> void:
	var player: String = GameState.local_player_id
	_title.text = "CATCH LOG  %s of %s" % [SP811.integer(Fishing.species_found(GameState, player)), SP811.integer(Fishing.species_ids().size())]
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 420)
	column.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	for line: Dictionary in Fishing.log_lines(GameState, player):
		var label := ScopeTheme.label("%s   %s" % [line["name"], line["text"]] if line["name"] != line["text"] else "???", ScopeTheme.CARD_INK if bool(line["known"]) else ScopeTheme.CARD_INK_MUTED, 18)
		rows.add_child(label)


func _build_bag(column: VBoxContainer) -> void:
	_info = ScopeTheme.label("", ScopeTheme.CARD_INK, 20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)


## Who buys, what is wanted today and how the price falls. [PLACEHOLDER] words.
func _market_text(order: String, at_rick: bool, fish: Array[Dictionary]) -> String:
	var lines: Array[String] = ["The dome trader buys fish by phone."]
	if at_rick:
		lines[0] = "Rick buys here and pays %s %% of the price for river fish." % SP811.integer(int(DataManager.get_number(Fishing.TABLE, "market/rick_pct", 100.0)))
	if order != "":
		lines.append("Wanted today: %s, at %s %% of the price." % [Fishing.species(order).get("name", order), SP811.integer(int(DataManager.get_number(Fishing.TABLE, "market/order_pct", 100.0)))])
	lines.append("Each fish of a kind you sell lowers the price of the next one until dawn.")
	if fish.any(func(row: Dictionary) -> bool: return Fishing.sold_key(row["species"]) == "pucker"):
		lines.append("All Pucker Lake fish share one sales count for the day.")
	return "\n".join(lines)


## Draws the bag again, with `said` as its last line. The pad stays on CLOSE, or goes to the
## button that sells `on`, or without one to row `at`.
func _fill_bag(said: String = "", at: int = 0, on: String = "") -> void:
	var player: String = GameState.local_player_id
	var fish: Array[Dictionary] = Fishing.fish_items(GameState, player)
	var order: String = Fishing.todays_order(GameState, player)
	_bag_day = GameClock.get_day_index()
	_title.text = "FISH BAG  %s fish" % SP811.integer(fish.size())
	var at_rick: bool = Fishing.rick_buys(GameState, player)
	_info.text = _market_text(order, at_rick, fish) + ("\n" + said if said != "" else "")
	for old: Node in _rows.get_children():
		_rows.remove_child(old)
		old.queue_free()
	_sells.clear()
	_sellers.clear()
	_armed = null
	var sold: Dictionary = Fishing.sold_today(GameState, player)
	var count: Dictionary = {}
	for row: Dictionary in fish:
		if not Fishing.is_old_one(GameState, row["id"]):
			count[row["species"]] = int(count.get(row["species"], 0)) + 1
	for row: Dictionary in fish.slice(0, MOST_ROWS):
		var id: String = row["species"]
		var alone: bool = Fishing.is_old_one(GameState, row["id"])
		var before: int = int(sold.get(Fishing.sold_key(id), 0))
		_add_fish(row, Fishing.price(id, int(row["value"]), before, order, at_rick), order, not alone and int(count.get(id, 0)) > 1)
		if not alone:
			count.erase(id)
	if fish.is_empty():
		_rows.add_child(ScopeTheme.label("No fish yet. Cast a line at any water.", ScopeTheme.CARD_INK_MUTED, 18))
	elif fish.size() > MOST_ROWS:
		_rows.add_child(ScopeTheme.label("%s more fish." % SP811.integer(fish.size() - MOST_ROWS), ScopeTheme.CARD_INK_MUTED, 18))
	_focus_at = at
	_focus_on = on
	if not _close.has_focus() and not get_tree().process_frame.is_connected(_focus_row):
		get_tree().process_frame.connect(_focus_row, CONNECT_ONE_SHOT)


## Puts the pad on its row, a frame after the new rows got their places, so the list scrolls to it.
func _focus_row() -> void:
	if not is_inside_tree():
		return
	var row: Button = _close if _sells.is_empty() else _sells[clampi(_focus_at, 0, _sells.size() - 1)]
	(_sellers.get(_focus_on, row) as Button).grab_focus()


## One fish: what it is, SELL with today's price, and on the best of a kind with `others` a
## button that sells the rest of them (two presses).
func _add_fish(row: Dictionary, credits_now: int, order: String, others: bool) -> void:
	var player: String = GameState.local_player_id
	var species_id: String = row["species"]
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 10)
	_rows.add_child(line)
	var text: String = "%s%s   %s stars   %s cm" % [row["name"], " (wanted)" if species_id == order else "",
		SP811.integer(int(row["stars"])), SP811.number(float(row["length_cm"]), 1)]
	var label: Label = ScopeTheme.label(text, ScopeTheme.CARD_INK, 18)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var rest: Dictionary = Fishing.quote(GameState, player, species_id) if others else {}
	if bool(rest.get("ok", false)):
		var size_sold: int = (rest["sold"] as Array).size()
		var count: String = SP811.integer(size_sold)
		var credits: String = SP811.integer(int(rest["credits"]))
		var rest_button: Button = ScopeTheme.button("SELL THE OTHER %s  %s CR" % ["ONE" if size_sold == 1 else count, credits], 18)
		rest_button.pressed.connect(_sell_others.bind(rest_button, species_id, rest, _sells.size(), "PRESS AGAIN: SELL %s FOR %s CR" % [count, credits]))
		line.add_child(rest_button)
		_sellers[species_id] = rest_button
	var sell: Button = ScopeTheme.button("SELL  %s CR" % SP811.integer(credits_now), 18)
	sell.pressed.connect(_sell.bind(species_id, row["id"], 1, _sells.size()))
	if Fishing.sale_hold(GameState, row["id"]) != "":
		# It can still be pressed, and then the farm says why not.
		sell.text = "NOT NOW"
	line.add_child(sell)
	_sells.append(sell)
	_sellers[row["id"]] = sell


## `deal` is the sale the button shows. If the farm would make another one now, nothing is sold
## and the list is drawn again.
func _sell_others(button: Button, species_id: String, deal: Dictionary, at: int, again: String) -> void:
	if _busy:
		return
	if Fishing.quote(GameState, GameState.local_player_id, species_id) != deal:
		_refill(OUT_OF_DATE)
		return
	if _armed != button:
		if _armed != null:
			_armed.text = _armed_text
		_armed = button
		_armed_text = button.text
		_armed_species = species_id
		_armed_deal = deal
		button.text = again
		return
	_sell(species_id, "", (deal["sold"] as Array).size(), at)


func _sell(species_id: String, fish_id: String, expected: int, at: int) -> void:
	if _busy:
		return
	_busy = true
	_armed = null
	var answer: Variant = await FarmCommands.request(&"sell_fish", [species_id, fish_id, expected])
	_busy = false
	var said: String = "No sale."
	if answer is Dictionary:
		var deal: Dictionary = answer
		if FarmCommands.guest:
			Fishing.apply_sale(GameState, GameState.local_player_id, deal)
		said = str(deal.get("reason", said))
		if bool(deal.get("ok", false)):
			said = "Sold %s fish for %s CR." % [SP811.integer((deal["sold"] as Array).size()), SP811.integer(int(deal["credits"]))]
	if is_inside_tree():
		_fill_bag(said, at)


## Someone sold fish, or a guest's farm caught up. A sale of this screen's own draws itself.
func _on_market_changed() -> void:
	if not _busy:
		_refill()


## Draws the bag again with the pad where it was: on the same button, or else on that row.
func _refill(said: String = "") -> void:
	var held: Control = get_viewport().gui_get_focus_owner()
	if held == null and get_tree().process_frame.is_connected(_focus_row):
		_fill_bag(said, _focus_at, _focus_on)  # the pad was still on its way
		return
	var at: int = 0
	for i: int in _sells.size():
		if held != null and held.get_parent() == _sells[i].get_parent():
			at = i
	var on: Variant = _sellers.find_key(held)
	_fill_bag(said, at, on if on is String else "")


func _build_bar(column: VBoxContainer) -> void:
	_title.text = Fishing.spot_name(_spot).to_upper()
	_water = ScopeTheme.label("", ScopeTheme.CARD_INK_MUTED, 18)
	column.add_child(_water)
	_info = ScopeTheme.label("Casting...", ScopeTheme.CARD_INK, 20)
	if _spot == Fishing.PUCKER_LAKE:
		_build_catch(column)
	else:
		column.add_child(_info)
	_track = Control.new()
	_track.focus_mode = Control.FOCUS_ALL
	_track.focus_exited.connect(_track.queue_redraw)
	_track.custom_minimum_size = BAR_SIZE
	_track.draw.connect(_draw_track)
	column.add_child(_track)
	_again = ScopeTheme.button("CAST AGAIN", 22)
	_again.pressed.connect(_cast)
	_again.visible = false
	_buttons = column
	if _spot in Fishing.OUTDOORS:
		_buttons = HBoxContainer.new()
		_buttons.add_theme_constant_override(&"separation", 14)
		column.add_child(_buttons)
	_buttons.add_child(_again)
	var log_button: Button = ScopeTheme.button("DEEP WATER" if _spot in Fishing.LOCAL_POOLS else "CATCH LOG", 22)
	log_button.pressed.connect(_open_log)
	_buttons.add_child(log_button)
	var bag_button: Button = ScopeTheme.button("BAG AND SELL", 22)
	bag_button.pressed.connect(func() -> void: _go_to(FishingUI.open_bag(get_parent())))
	_buttons.add_child(bag_button)


## Pucker Lake: the caught fish's picture, and the words beside it.
func _build_catch(column: VBoxContainer) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 14)
	column.add_child(line)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = PICTURE_SIZE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.hide()
	line.add_child(_picture)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_info)


## The lake's fish are in Odile's register, not in the log of the old waters.
func _open_log() -> void:
	if _spot in Fishing.LOCAL_POOLS:
		_go_to(NotebookUI.open_at(get_parent(), Notebook.DEEP))
	elif _spot == Fishing.PUCKER_LAKE:
		_go_to(NotebookUI.open_at(get_parent(), Notebook.REGISTER))
	else:
		_go_to(FishingUI.open_log(get_parent()))


## The log's lines are only text: up and down scroll them, and the focus stays on CLOSE.
func _input(event: InputEvent) -> void:
	if _playing and not is_instance_valid(_over) and not PlaytestNotes.is_typing() and not Pads.is_key_down(KEY_ALT):
		var focus: Control = get_viewport().gui_get_focus_owner()
		# Pad A is both: with CLOSE, LOG or BAG focused it presses that button, not the marker.
		var on_button: bool = focus is Button and event is InputEventJoypadButton
		if (event.is_action_pressed(&"interact") and not on_button) or (event.is_action_pressed(&"ui_accept") and (focus == null or focus == _track)):
			_pressed = true
			get_viewport().set_input_as_handled()
	if not _log_mode or PlaytestNotes.is_typing():
		return
	var way: int = 0
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]:
		if event.is_action_pressed(action, true):
			way = -1 if action == &"ui_up" else (1 if action == &"ui_down" else 0)
			get_viewport().set_input_as_handled()
			break
	_scroll.scroll_vertical += way * LOG_STEP_PX


func _cast() -> void:
	_track.grab_focus()  # not CLOSE: a second tap of pad A while waiting must not close the panel
	_again.visible = false
	_playing = false
	_info.text = "Waiting for a bite..."
	if _picture != null:
		_picture.hide()
	_water.text = Fishing.water_text(GameState, GameState.local_player_id, _spot)
	_water.visible = _water.text != ""
	var bite: Variant = await FarmCommands.request(&"fish_bite", [_spot])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if not bite is Dictionary or not bool((bite as Dictionary).get("ok", false)):
		_info.text = str((bite as Dictionary).get("reason", "No bite.")) if bite is Dictionary else "No bite."
		# A bite that was waiting got away, or the line is still settling: cast again.
		# Only a real dead end (no water here, level gate, empty water) hides the button.
		_again.visible = bite is Dictionary and (bool((bite as Dictionary).get("escaped", false)) or bool((bite as Dictionary).get("retry", false)))
		_focus_next()
		return
	var level: int = int((bite as Dictionary).get("level", 1))
	_bar = FishingBar.new(level, float((bite as Dictionary).get("difficulty", 0.5)))
	_info.text = "A bite! Press %s with the marker in the zone." % Controls.key_label(&"interact")
	_playing = true
	_skip_input = true
	_focus_next()


func _process(delta: float) -> void:
	if _watch_spot and not Fishing.at_spot(GameState, GameState.local_player_id, _spot):
		close()
		return
	if _bag_mode and not _busy and GameClock.get_day_index() != _bag_day:
		_refill()  # dawn: full prices and a new order
	if _armed != null and not _busy and Fishing.quote(GameState, GameState.local_player_id, _armed_species) != _armed_deal:
		_refill(OUT_OF_DATE)  # what the second press would sell is not what it says
	if not _playing or _bar == null:
		return
	# The press that cast the line (or answered the last catch) must not stop the marker, nor Alt+Enter.
	var pressed: bool = _pressed and not _skip_input
	_pressed = false
	_skip_input = false
	_step(delta, pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _step(delta: float, press: bool) -> void:
	var event: FishingBar.Event = _bar.step(delta, press)
	_track.queue_redraw()
	if event == FishingBar.Event.FINISHED:
		_playing = false
		_reel()


func _reel() -> void:
	if not is_instance_valid(_over):
		_track.grab_focus()
	var outcome: Dictionary = _bar.result()
	var pm: int = roundi(float(outcome["quality"]) * 1000.0) if bool(outcome["caught"]) else 0
	var got: Variant = await FarmCommands.request(&"fish_reel", [pm])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if got is Dictionary and bool((got as Dictionary).get("ok", false)):
		var catch: Dictionary = got
		# A guest keeps its own copy of the log entry and bag the host sent.
		if FarmCommands.guest:
			Fishing.apply_reply(GameState, GameState.local_player_id, catch)
		_show_catch(catch)
	else:
		_info.text = str(got.get("reason", "It got away.")) if got is Dictionary else "It got away."
	_again.visible = true
	_focus_next()


## What came up: its name, size and worth, and at Pucker Lake its picture.
func _show_catch(catch: Dictionary) -> void:
	_info.text = "%s%s: %s cm, %s, %s stars" % [
		catch["name"], " (new!)" if bool(catch.get("new", false)) else "",
		SP811.number(float(catch["length_cm"]), 1), Fishing.weight_text(str(catch["species"]), float(catch["weight_kg"])),
		SP811.integer(int(catch["stars"]))]
	if catch.get("released", false):
		_info.text += ".\nBack it goes. Odile writes it down."  # [PLACEHOLDER]
	else:
		_info.text += ", worth %s CR." % SP811.integer(int(catch["value"]))
	if _picture != null:
		_picture.texture = PuckerFish.picture(str(catch["species"]))
		_picture.visible = _picture.texture != null
	if int(catch.get("roe", 0)) > 0:
		_info.text += "\n" + DownstreamCase.line("roe_line")


## The line is in: a pad goes on from CAST AGAIN, or from CLOSE where there is no more to cast.
func _focus_next() -> void:
	if is_instance_valid(_over):
		return
	for node: Node in get_parent().get_children():
		if node is FishingUI and ((node as FishingUI)._log_mode or (node as FishingUI)._bag_mode):
			return  # The catch log or the bag is open over this panel.
	if _playing:
		_track.grab_focus()
	else:
		(_again if _again.visible else _close).grab_focus()


## The log or the bag is up; when it closes the pad comes back here.
func _go_to(page: Control) -> void:
	_over = page
	page.tree_exited.connect(_on_page_closed)


func _on_page_closed() -> void:
	_over = null
	if is_inside_tree() and not is_queued_for_deletion():
		_offer_again()


## A page can close before the host has answered the cast or reel.
func _offer_again() -> void:
	_focus_next()


func _draw_track() -> void:
	var size_px: Vector2 = _track.size
	_track.draw_rect(Rect2(Vector2.ZERO, size_px), ScopeTheme.INK_MUTED.darkened(0.6))
	if _bar == null:
		return
	var zone := Rect2((_bar.center - _bar.width * 0.5) * size_px.x, 0.0, _bar.width * size_px.x, size_px.y)
	_track.draw_rect(zone, ScopeTheme.TEAL.darkened(0.2))
	_track.draw_rect(Rect2(_bar.marker * size_px.x - 3.0, 0.0, 6.0, size_px.y), ScopeTheme.INK)
	if _track.has_focus():
		_track.draw_rect(Rect2(Vector2.ZERO, size_px).grow(4), ScopeTheme.TEAL, false, ScopeTheme.FOCUS_BORDER)


func _on_load() -> void:
	_watch_spot = false
	close()


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_over):
		_over.close()
	if _watch_spot:
		FarmCommands.request(&"fish_cancel")
	_playing = false
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()
