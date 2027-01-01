class_name FishingUI
extends Control
## Slice 326: the fishing panel. open_fishing(parent, spot_id) casts a line (asks the
## host for a bite), plays the timing bar (FishingBar) and asks the host to reel it in;
## open_log(parent) lists every species (unknown ones as ???); open_bag(parent) lists the
## fish the player holds and sells them. Each player fishes alone.
## Press interact / accept to stop the marker inside the zone; cancel closes.
## While a line is out the pad starts on the track, where A stops the marker.

const BAR_SIZE: Vector2 = Vector2(640, 52)
## [PLACEHOLDER] How far one press of up or down moves the catch log, px.
const LOG_STEP_PX: int = 140
const DROP_STEP_PX: int = 14
## The bag shows this many fish, the best ones; the rest move up as fish are sold.
const MOST_ROWS: int = 60
## At 1024 by 576 with large text, this leaves 154 by 96 screen pixels.
const PICTURE_SIZE: Vector2 = Vector2(232, 145)
const OUT_OF_DATE: String = "Your fish or their price changed. Look again before you sell."  # [PLACEHOLDER]

var _spot: String = ""
var _log_mode: bool = false
var _bag_mode: bool = false
var _leaning: bool
var _bar: FishingBar
var _title: Label
var _info: Label
var _water: Label  # conditions at the West River or Pucker Lake
var _tired: HBoxContainer  # the drops and the line for a water that is getting tired
var _drops: Control
var _tired_line: Label
var _tired_day: int = 0
var _tired_dark: bool = false
var _picture: TextureRect
var _size_line: Label
## The Fishing level and rod bonus (x, y) of the last bar each player saw, by farm and player.
## Kept here because every cast from the bank opens a new panel. Never saved.
static var _seen: Dictionary[String, Vector2i] = {}
var _level: int = 0
var _rod: int = 0
var _news: bool = false  # this bar's size isn't in _seen yet
var _early: bool = false  # the reel was pressed while the mark grew
var _grow_left: float = 0.0
var _from_width: float
var _track: Control
var _buttons: Container
var _again: Button
var _full_basket: bool = false  # the last cast was refused for want of room
var _close: Button
var _scroll: ScrollContainer
var _focus_before: Control
var _playing: bool = false
var _watch_spot: bool = false
var _pressed: bool = false
var _released: bool = false
var _mouse: bool = false  # the last mouse press began on the track, whatever a key or pad button is doing
var _way: int = 0
var _held: Dictionary = {}
var _earliest: int = 0
var _landing: bool = false
var _hot: bool = false
var _splash: float = 0.0
var _press_word: String
var _lesson: String
var _stamp: Label
var _flourish: Tween
var _pop: Tween
var _skip_input: bool = false
var _cast_count: int = 0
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
var _basket: ProgressBar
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
	_leaning = Pads.left_stick().length() > 0.3
	add_to_group(QuestsUI.MODAL_GROUP)
	theme = ScopeTheme.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false
	var center := CenterContainer.new()
	if _spot != "":
		# Keep the walker and the cast in view above the controls.
		center.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		center.anchor_left = 0.0
		center.anchor_right = FieldPhoneHUD.left_anchor(get_viewport_rect().size)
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
	column.add_theme_constant_override(&"separation", 8 if _spot != "" else 12)
	panel.add_child(column)
	var header := PanelContainer.new()
	if _spot != "":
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
	var ring: StyleBoxFlat = ScopeTheme.focus_box()
	ring.draw_center = false
	ring.shadow_size = 0
	if _spot != "":
		_buttons.add_child(_close)
		for button: Control in _buttons.get_children():
			button.add_theme_stylebox_override(&"focus", ring)
	else:
		_close.add_theme_stylebox_override(&"focus", ring)
		column.add_child(_close)
	if _log_mode or _bag_mode:
		_focus_before = get_viewport().gui_get_focus_owner()
	if _log_mode:
		_close.grab_focus()
	elif _bag_mode:
		_close.grab_focus()
		GameState.farm_loaded.connect(_on_load)
		_fill_bag()
		GameState.fish_market_changed.connect(_on_market_changed)
		# The landing is counted before its XP changes the order and before a guest fills the bag.
		GameState.fish_tired_changed.connect(_on_market_changed, CONNECT_DEFERRED)
		GameState.skill_leveled.connect(_on_level)
	else:
		GameState.farm_loaded.connect(_on_load)
		CoopSession.lost.connect(_on_load)
		GameState.fish_tired_changed.connect(_feel)
		if not GameState.farm_loaded.is_connected(_forget_seen):
			GameState.farm_loaded.connect(_forget_seen)
		_watch_spot = Fishing.at_spot(GameState, GameState.local_player_id, _spot)
		_cast()


func _build_log(column: VBoxContainer) -> void:
	var player: String = GameState.local_player_id
	_title.text = "CATCH LOG  %s of %s" % [SP811.integer(Fishing.species_found(GameState, player)), SP811.integer(Fishing.species_ids().size())]
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 420)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(rows)
	for line: Dictionary in Fishing.log_lines(GameState, player):
		var words: String = "%s   %s" % [line.name, line.text] if line.name != line.text else "???"
		_log_row(rows, line.id, line.known, words)
	var extras: Array[Dictionary] = Notebook.small_fry(GameState, player)
	if not extras.is_empty():
		rows.add_child(ScopeTheme.label("SMALL FRY", ScopeTheme.CARD_INK, 22))
		for fry: Dictionary in extras:
			_log_row(rows, fry.id, true, fry.name + "   " + fry.text)


func _log_row(rows: VBoxContainer, id: String, known: bool, words: String) -> void:
	var label := ScopeTheme.label(words, ScopeTheme.CARD_INK if known else ScopeTheme.CARD_INK_MUTED, 18)
	var row := HBoxContainer.new()
	rows.add_child(row)
	row.add_child(FishPictures.thumbnail(id if known else "", Vector2(96, 60)))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)


func _build_bag(column: VBoxContainer) -> void:
	_basket = ProgressBar.new()
	_basket.show_percentage = false
	_basket.custom_minimum_size.y = 14
	_basket.add_theme_stylebox_override(&"background", ScopeTheme.box(ScopeTheme.ENAMEL_LIP, ScopeTheme.ENAMEL_LIP, 0, 6, 0))
	_basket.add_theme_stylebox_override(&"fill", ScopeTheme.box(ScopeTheme.CARD_OK, ScopeTheme.CARD_OK, 0, 6, 0))
	column.add_child(_basket)
	_info = ScopeTheme.label("", ScopeTheme.CARD_INK, 20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 224)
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
		lines[0] = "Rick pays %s %% for river fish here. Legendary fish get the usual price." % SP811.integer(int(DataManager.get_number(Fishing.TABLE, "market/rick_pct", 100.0)))
	if order != "":
		lines.append("Wanted today: %s, at %s %% of the price." % [Fishing.species(order).get("name", order), SP811.integer(int(DataManager.get_number(Fishing.TABLE, "market/order_pct", 100.0)))])
	var rates: Array = DataManager.get_value(Fishing.TABLE, "market/repeat_pct", [])
	lines.append("The more of one kind you sell, the lower your rate, down to %s %%. It resets at dawn." % SP811.integer(Fishing.repeat_pct(rates.size() - 1)))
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
	var limit := Fishing.basket_limit(GameState.skill_level(Fishing.SKILL, player))
	_basket.max_value = limit
	_basket.value = fish.size()
	_title.text = "FISH BASKET   %d of %d" % [fish.size(), limit]
	var at_rick: bool = Fishing.rick_buys(GameState, player)
	_info.text = _market_text(order, at_rick, fish) + ("\n" + said if said != "" else "")
	_info.text += "\nMaple pays well for a few of each. Dot buys a plate of one kind in Station Square."
	if fish.size() >= limit:
		_info.text += "\n%d of %d: sell or cook some before you fish again. You can still fish at Pucker Lake." % [fish.size(), limit]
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
	var ring := ScopeTheme.focus_box()
	ring.shadow_size = 0
	ring.draw_center = false
	ring.set_expand_margin_all(0)
	sell.add_theme_stylebox_override(&"focus", ring)
	if rest.get("ok", false):
		_sellers[species_id].add_theme_stylebox_override(&"focus", ring)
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
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_busy = false
	var said: String = "No sale."
	if answer is Dictionary:
		var deal: Dictionary = answer
		if FarmCommands.guest:
			Fishing.apply_sale(GameState, GameState.local_player_id, deal)
		said = str(deal.get("reason", said))
		if said in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
			said = "No reply. Check your basket and credits."
		if bool(deal.get("ok", false)):
			said = "Sold %s fish for %s CR." % [SP811.integer((deal["sold"] as Array).size()), SP811.integer(int(deal["credits"]))]
	if is_inside_tree():
		_fill_bag(said, at)


func _on_level(player: String, skill: String, _level: int) -> void:
	if player == GameState.local_player_id and skill == Fishing.SKILL:
		_on_market_changed()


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
	_water.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_water)
	_tired = HBoxContainer.new()
	_tired.add_theme_constant_override(&"separation", 10)
	column.add_child(_tired)
	_drops = Control.new()
	_drops.custom_minimum_size = Vector2(Fishing.rest_after() * DROP_STEP_PX, 16)
	_drops.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_drops.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drops.draw.connect(_draw_drops)
	_tired.add_child(_drops)
	_tired_line = ScopeTheme.label("", ScopeTheme.CARD_INK, 18)
	_tired_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tired_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tired.add_child(_tired_line)
	_tired.hide()
	var pole: Dictionary = GameState.fishing_poles.get(GameState.local_player_id, {})
	if pole.get("kind") == "own":
		var line: String = "Your pole: Steady %s, Smooth %s, Reach %s" % [MinigameScore.grade_name(pole.parts.rod),
			MinigameScore.grade_name(pole.parts.drag), MinigameScore.grade_name(pole.parts.rings)]
		column.add_child(ScopeTheme.label(line, ScopeTheme.CARD_INK_MUTED, 18))
	_size_line = ScopeTheme.label("", ScopeTheme.CARD_INK, 18)
	column.add_child(_size_line)
	_info = ScopeTheme.label("Casting...", ScopeTheme.CARD_INK, 20)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_catch(column)
	_track = Control.new()
	_track.focus_mode = Control.FOCUS_ALL
	_track.focus_exited.connect(_track.queue_redraw)
	_track.custom_minimum_size = BAR_SIZE
	_track.draw.connect(_draw_track)
	column.add_child(_track)
	_stamp = ScopeTheme.label("", ScopeTheme.AMBER, 22)
	_stamp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.add_child(_stamp)
	_again = ScopeTheme.button("CAST AGAIN", 22)
	_again.pressed.connect(_cast)
	_again.visible = false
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


## How the water feels, and no CAST AGAIN while it rests. Nothing takes the focus unless it sat there.
func _feel() -> void:
	_tired_day = GameClock.get_day_index()
	_tired_dark = Fishing.is_dark()
	var player: String = GameState.local_player_id
	var key: String = Fishing.water_here(GameState, player, _spot)
	var rests: bool = Fishing.shut(GameState, player, _spot, key)
	var line: String = Fishing.tired_line(GameState, player, _spot)
	_tired_line.text = line
	_tired.visible = line != ""
	_drops.queue_redraw()
	var held: bool = _again.has_focus()
	_again.disabled = rests
	_again.tooltip_text = Fishing.RESTING if rests else ""
	# No empty reel bar while a water rests and nothing is on the line.
	_track.visible = not (rests and _bar == null and not _playing and not _landing and _splash <= 0.0)
	_again.focus_mode = Control.FOCUS_NONE if rests else Control.FOCUS_ALL
	if rests:
		if not _playing and not _landing and _splash <= 0.0:
			_again.show()
		if held:
			_focus_next()


## One drop for each fish the water still has today: full ones are filled, the rest are outlines.
func _draw_drops() -> void:
	var left: int = Fishing.rest_after() - Fishing.landed_today(GameState, GameState.local_player_id,
		Fishing.water_here(GameState, GameState.local_player_id, _spot))
	for i: int in Fishing.rest_after():
		var at := Vector2(i * DROP_STEP_PX + 5, 10)
		var drop := PackedVector2Array([at + Vector2(0, -10), at + Vector2(4, -2), at + Vector2(3, 3), at + Vector2(0, 5),
			at + Vector2(-3, 3), at + Vector2(-4, -2)])
		if i < left:
			_drops.draw_colored_polygon(drop, ScopeTheme.TEAL)
		drop.append(drop[0])
		_drops.draw_polyline(drop, ScopeTheme.CARD_INK_MUTED, 1.0)


## Hidden art takes no space on a cast, a miss or a bottle note.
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


## Up and down scroll the log. Focus stays on CLOSE.
func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing() or is_instance_valid(_over) or is_queued_for_deletion():
		return
	if _leaning and event is InputEventJoypadMotion:
		accept_event()
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		accept_event()
		return
	if _playing and not Pads.is_key_down(KEY_ALT):
		_play_input(event)
	if not _log_mode or PlaytestNotes.is_typing():
		return
	var way: int = 0
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]:
		if event.is_action_pressed(action, true):
			way = -1 if action == &"ui_up" else (1 if action == &"ui_down" else 0)
			get_viewport().set_input_as_handled()
			break
	_scroll.scroll_vertical += way * LOG_STEP_PX


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_over) or is_queued_for_deletion() or Controls.for_notes(event):
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		accept_event()
	elif event.is_action(&"ui_accept") or event.is_action(&"interact"):
		accept_event()


func _play_input(event: InputEvent) -> void:
	var on_track: bool = _track.has_focus() or get_viewport().gui_get_focus_owner() == null
	var mouse: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if mouse:
		# CLOSE needs both halves of its own click: only a press on the track makes its release ours.
		if event.is_pressed():
			_mouse = _track.get_global_rect().has_point(event.position)
		if not _mouse:
			return
		_mouse = event.is_pressed()
	var side: int = 0
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var key := Vector2i(event.device, event.axis)
		if absf(event.axis_value) < DialUI.STICK_REST:
			_held.erase(key)
			return
		var tilt: int = int(signf(event.axis_value))
		if absf(event.axis_value) < DialUI.STICK_PUSH or _held.get(key) == tilt:
			accept_event()
			return
		_held[key] = tilt
		if event.axis == JOY_AXIS_LEFT_X:
			side = tilt
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		side = -1 if event.is_action_pressed(&"ui_left") else 1
	if _bar.steering() and (mouse or (on_track and side != 0)):
		if mouse and event.is_pressed():
			side = -1 if event.position.x < _track.get_global_rect().get_center().x else 1
		if side != 0:
			_way = side
		accept_event()
	elif mouse or (event.is_action(&"interact") and (on_track or not event is InputEventJoypadButton)) \
			or (on_track and event.is_action(&"ui_accept")):
		# Pad A is both: with CLOSE, LOG or BAG focused it presses that button, not the marker.
		if event.is_echo():
			accept_event()
			return
		if event.is_pressed():
			_pressed = true
			_track.grab_focus()
		else:
			_released = true
		accept_event()


func _cast() -> void:
	_splash = 0.0
	_cast_count += 1
	var mine: int = _cast_count
	_track.grab_focus()  # not CLOSE: a second tap of pad A while waiting must not close the panel
	_reset_card()
	_size_line.hide()
	_again.hide()
	_full_basket = false
	_playing = false
	_bar = null
	_track.queue_redraw()
	_info.text = "Waiting for a bite..."
	_picture.hide()
	_picture.texture = null
	_water.text = Fishing.water_text(GameState, GameState.local_player_id, _spot)
	_water.visible = _water.text != ""
	_feel()
	var mode := MinigameSettings.mode()
	var bite: Variant = await FarmCommands.request(&"fish_bite", [Fishing.cast_request(_spot, mode)])
	# A reply to an older cast describes a bite the host may have cancelled since.
	if not is_inside_tree() or is_queued_for_deletion() or mine != _cast_count:
		return
	if _lost(bite):
		return
	if not bite.get("ok", false):
		if bite.get("slip", false):
			_hot = bite.hot
			_title.text = Fishing.spot_name(_spot).to_upper() + ("    Hot streak!" if _hot else "")
			_info.text = "%s   +1 XP" % bite.reason
			_splash = Fishing.QUICK_MSEC / 1000.0
			_track.queue_redraw()
			return
		if bite.get("escaped", false):
			_hot = false
			_title.text = Fishing.spot_name(_spot).to_upper()
		_again.visible = bite.get("escaped", false) or bite.get("retry", false) or bite.get("resting", false)
		_full_basket = not _has_room()
		_feel()
		# A resting water's line above already says why; where casting stays open, an ordinary fish just passes by.
		_info.text = "" if _again.disabled else ("Nothing bit that time. Cast again." if bite.get("resting", false) else str(bite.get("reason", "No bite.")))
		_focus_next()
		return
	if not valid_bonus(bite) or not bite.get("style") is String or bite.style not in FishingBar.STYLES or not bite.get("special") is bool \
			or not bite.get("hot") is bool or not bite.get("level") is int or not bite.get("difficulty") is float:
		_clear_line("Unknown bite. The line is in.")
		return
	_again.hide()
	_begin(bite, mode)


static func valid_bonus(bite: Dictionary) -> bool:
	return bite.get("steady") is int and bite.steady in Fishing.STEADY \
			and bite.get("smooth") is int and bite.smooth in Fishing.SMOOTH


func _begin(bite: Dictionary, mode: int) -> void:
	_hot = bite.get("hot", false)
	_title.text = Fishing.spot_name(_spot).to_upper() + ("    Hot streak!" if _hot else "")
	_bar = FishingBar.new(bite.level, bite.difficulty, null, bite.style, bite.special, mode, bite.get("steady", 0), bite.get("smooth", 0))
	# Compare the same fish and mode with the last cast's gear and skill.
	_level = bite.level
	_rod = bite.get("steady", 0)
	_early = false
	_grow_left = 0.0
	_news = not _bar.off
	if _news and _seen.has(_seen_key()):
		var last: Vector2i = _seen[_seen_key()]
		_from_width = FishingBar.new(last.x, bite.difficulty, null, bite.style, bite.special, mode, last.y).width
		# A mark already at its cap shows no growth, so the next fish still can.
		_news = not is_equal_approx(_from_width, _bar.width)
		if _news and _from_width < _bar.width and not GameSettings.reduced_effects():
			_grow_left = FishingBar.GROW_SECONDS
	_update_size()
	_earliest = Time.get_ticks_msec() + Fishing.MIN_REEL_MSEC
	_playing = true
	_skip_input = true
	_held.clear()
	for pad: int in Pads.connected():
		for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
			var tilt: float = Pads.axis_value(pad, axis)
			if absf(tilt) >= DialUI.STICK_REST:
				_held[Vector2i(pad, axis)] = int(signf(tilt))
	_press_word = Controls.prompt(&"interact")
	_lesson = ""
	var key: String = "fishing_" + _bar.style
	if not _bar.off and not MinigameSettings.practiced(key):
		_lesson = {"steady": "Aim for the middle.", "double": "Both marks share one sweep.",
			"turner": "The mark can turn back.", "long": "A quick tap keeps the reel going.",
			"easy": "One wide mark this time.", "special": "Tire it, turn it, then land it."}[_bar.style]
		MinigameSettings.mark_practiced(key)
	_cue()
	_focus_next()


static func _seen_key() -> String:
	return "%d:%s" % [GameState.world_seed, GameState.local_player_id]


static func _forget_seen() -> void:
	_seen.clear()


func _update_size() -> void:
	_size_line.visible = not _bar.off and not _bar.steering() and not _bar.finished
	_size_line.text = "Bar size: %s %%   Fishing %s, rod +%s %%" % [
		SP811.number(_bar.width * 100.0, 1), SP811.integer(_level), SP811.integer(_rod)]


func _cue() -> void:
	var words: String = "Tap the mark with %s or click." % _press_word
	if _bar.hint_left > 0:
		words = "A big shadow! Bubbles rise. The rod bends."
	elif _bar.off:
		words = "Tap %s or click to reel in." % _press_word
	elif _bar.tug():
		words = "Hold %s or tap twice. Stop in the band." % _press_word
		if _bar.reeling:
			words = "Tight! Let go or tap." if _bar.press_quality() > 0 else "Reeling. Stop in the band."
		words = ("Tire it. " if _bar.special else "Long fight. ") + words
	elif _bar.steering():
		words = "Turn it! Press or click " + ("LEFT." if _bar.turn < 0 else "RIGHT.")
	elif _bar.special:
		words = "Land it! " + words
	elif _bar.style == "double":
		words = "Double tap. Tap each mark in turn."
	elif _bar.style == "turner":
		words = ("Turning soon! " if _bar.turning_soon() else "Turner. ") + words
	elif _bar.style == "easy":
		words = "Easy catch. " + words
	elif _bar.style == "steady":
		words = "Steady. " + words
	_info.text = words + ("  " + _lesson if _lesson != "" else "")


func _lost(answer: Variant) -> bool:
	if answer is Dictionary and answer.get("reason", "") not in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		return false
	_clear_line("No reply from the host. Check your catch log.")
	return true


func _clear_line(words: String) -> void:
	FarmCommands.request(&"fish_cancel")
	_hot = false
	_landing = false
	_playing = false
	_bar = null
	_title.text = Fishing.spot_name(_spot).to_upper()
	_track.queue_redraw()
	_info.text = words
	_again.show()
	_focus_next()


func _process(delta: float) -> void:
	if _leaning and Pads.left_stick().length() < 0.3:
		_leaning = false
	if _watch_spot and not Fishing.at_spot(GameState, GameState.local_player_id, _spot):
		close()
		return
	if _tired != null and (GameClock.get_day_index() != _tired_day or Fishing.is_dark() != _tired_dark):
		_feel()  # a new day, the clock put back, or the night fish came or went
	if _bag_mode and not _busy and GameClock.get_day_index() != _bag_day:
		_refill()  # dawn: full prices and a new order
	if _armed != null and not _busy and Fishing.quote(GameState, GameState.local_player_id, _armed_species) != _armed_deal:
		_refill(OUT_OF_DATE)  # what the second press would sell is not what it says
	if _splash > 0.0:
		_splash = maxf(0.0, _splash - delta)
		_track.queue_redraw()
		if _splash == 0.0:
			_again.show()
			_focus_next()
	if _full_basket and not is_instance_valid(_over) and _has_room():
		_offer_again()  # a guest's sale can be answered after the bag closed
	if _landing and Time.get_ticks_msec() >= _earliest:
		_landing = false
		_reel()
	if not _playing or _bar == null:
		return
	# The press that cast the line (or answered the last catch) must not stop the marker, nor Alt+Enter.
	if _skip_input:
		_way = 0
		_released = false
	_step(delta, _pressed and not _skip_input)
	_pressed = false
	_released = false
	_way = 0
	_skip_input = false


func _step(delta: float, press: bool) -> void:
	# Behind the log or the bag the time runs on for the host's limit, but nobody sees the mark.
	if _news and _bar.hint_left <= 0.0 and not is_instance_valid(_over):
		_news = false
		_seen[_seen_key()] = Vector2i(_level, _rod)
	if _grow_left > 0.0 and _bar.hint_left <= 0.0:
		# Starting the reel early is safe. On a sweep the marker is still at the edge, so that press would only miss.
		_early = _early or (press and _bar.tug())
		_grow_left = maxf(0.0, _grow_left - delta)
		if _grow_left <= 0.0:
			_news = false  # grown unseen: the next cast shows it
		_track.queue_redraw()
		return
	# The reel starts on the first live frame. A hold goes on from there.
	var event: FishingBar.Event = _bar.step(delta, press or _early, _released, _way)
	_early = false
	_track.queue_redraw()
	if event != FishingBar.Event.NONE:
		_update_size()
	if event == FishingBar.Event.FINISHED:
		_playing = false
		_landing = true
		_info.text = "Reeling in..."
	else:
		_cue()


func _reel() -> void:
	if not is_instance_valid(_over):
		_track.grab_focus()
	var outcome: Dictionary = _bar.result()
	var pm: int = maxi(1, roundi(float(outcome.quality) * 1000.0)) if outcome.caught else 0
	var got: Variant = await FarmCommands.request(&"fish_reel", [pm])
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _lost(got):
		return
	if got is Dictionary and got.get("reason", "") == FarmCommands.WAITING_TEXT:
		_landing = true  # the host has not had it: _process asks again
		return
	_hot = got.get("hot", false)
	_title.text = Fishing.spot_name(_spot).to_upper() + ("    Hot streak!" if _hot else "")
	_track.queue_redraw()
	_stamp.text = ""
	if got.has("junk"):
		_info.text = got.junk
	elif got.get("ok", false):
		var catch: Dictionary = got
		# A guest keeps its own copy of the log entry and bag the host sent.
		if FarmCommands.guest:
			Fishing.apply_reply(GameState, GameState.local_player_id, catch)
		_show_catch(catch)
	else:
		_info.text = str(got.get("reason", "It got away.")) if got is Dictionary else "It got away."
	_again.visible = true
	_feel()
	_focus_next()


## What came up: its name, size and worth, and its picture.
func _show_catch(catch: Dictionary) -> void:
	_info.text = "%s:\n%s cm, %s, %s stars" % [
		catch["name"],
		SP811.number(float(catch["length_cm"]), 1), Fishing.weight_text(str(catch["species"]), float(catch["weight_kg"])),
		SP811.integer(int(catch["stars"]))]
	if catch.get("let_go", false):
		_info.text += ".\nBasket full. Logged and let go."
	elif catch.get("released", false):
		_info.text += ".\nBack it goes. Odile writes it down."  # [PLACEHOLDER]
	else:
		_info.text += ", worth %s CR." % SP811.integer(int(catch["value"]))
	var fry: bool = Fishing.species(catch.species).get("page") == "fry"
	var quick: bool = fry and not catch.get("new", false) and not catch.get("released", false)
	if quick:
		_info.text = "%s   %s CR   +%s XP" % [catch.name, SP811.integer(catch.value), SP811.integer(catch.get("xp", 2))]
	elif fry:
		_info.text += "\n" + Fishing.species(catch.species).card
	if _picture != null:
		_picture.texture = FishPictures.picture(str(catch["species"]))
		_picture.show()
		if _pop != null:
			_pop.kill()
		_picture.scale = Vector2.ONE
		if not quick and not GameSettings.reduced_effects():
			_picture.pivot_offset = PICTURE_SIZE / 2
			_pop = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_pop.tween_property(_picture, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 0.85)
	if quick:
		return
	if int(catch.get("roe", 0)) > 0:
		_info.text += "\n" + DownstreamCase.line("roe_line")
	if _stamp != null:
		var rarity: String = Fishing.species(catch.species).get("rarity", "")
		var rare: bool = rarity in ["rare", "legendary"]
		var fresh: bool = catch.get("new", false)
		_stamp.text = ("New!    " if fresh else "") + (rarity.capitalize() + "!" if rare else "Landed!")
		if catch.has("xp"):
			_stamp.text += "    +%s XP" % SP811.integer(int(catch.xp))
		if rare or fresh:
			EverydaySounds.ask(&"harvest")
			_celebrate(_stamp, _info)


func _reset_card() -> void:
	if _pop != null:
		_pop.kill()
	_picture.scale = Vector2.ONE
	if _flourish != null:
		_flourish.kill()
	_stamp.text = ""
	_stamp.scale = Vector2.ONE
	_stamp.rotation = 0
	_info.scale = Vector2.ONE


func _celebrate(stamp: Control, card: Control) -> void:
	if GameSettings.reduced_effects():
		return
	stamp.pivot_offset = stamp.size / 2
	card.pivot_offset = card.size / 2
	_flourish = create_tween().set_parallel()
	_flourish.tween_property(stamp, "scale", Vector2.ONE, 0.24).from(Vector2.ONE * 1.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flourish.tween_property(stamp, "rotation", 0.0, 0.22).from(-0.06)
	_flourish.tween_property(card, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 0.91).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
		if _again.visible and _again.disabled:
			(_buttons.get_child(1) as Control).grab_focus()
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
	if _full_basket and _has_room():
		_full_basket = false
		_again.show()
		_info.text = "There is room again."
	_focus_next()


func _has_room() -> bool:
	var player: String = GameState.local_player_id
	return Fishing.cast_problem(GameState, player, _spot) == "" \
			and Fishing.basket_count(GameState, player) < Fishing.basket_limit(GameState.skill_level(Fishing.SKILL, player))


## How far the splash has spread, 0 to 1. It stands still with reduced effects.
func _splash_step() -> float:
	return 0.5 if GameSettings.reduced_effects() else 1.0 - _splash * 1000.0 / Fishing.QUICK_MSEC


func _draw_track() -> void:
	var rect := Rect2(Vector2.ZERO, _track.size)
	_track.draw_rect(rect, ScopeTheme.GLASS_DEEP)
	if _track.has_focus():
		_track.draw_rect(rect.grow(4), ScopeTheme.TEAL, false, ScopeTheme.FOCUS_BORDER)
	if _hot:
		_track.draw_rect(rect, ScopeTheme.AMBER, false, 3)
	if _splash > 0.0:
		var t: float = _splash_step()
		var at: Vector2 = rect.get_center() + Vector2.DOWN * 12
		_track.draw_set_transform(at, 0.0, Vector2(4, 1))
		_track.draw_circle(Vector2.ZERO, 5 + 5 * t, ScopeTheme.TEAL, false, 2)
		_track.draw_set_transform(Vector2.ZERO)
		for i: int in [-2, -1, 1, 2]:
			var drop := Vector2(i * (6 + 22 * t), -t * (1.0 - t) * (155 - abs(i) * 32))
			_track.draw_circle(at + drop, 5 - abs(i), ScopeTheme.INK)
		return
	if _bar == null or _bar.finished:
		return
	var w: float = rect.size.x
	if _bar.hint_left > 0:
		var bob: float = 0 if GameSettings.reduced_effects() else sin(_bar.hint_left * 5) * 4
		var at := Vector2(w * 0.5, 21 + bob)
		_track.draw_set_transform(at, 0, Vector2(3, 1))
		_track.draw_circle(Vector2.ZERO, 14, ScopeTheme.INK_DIM)
		_track.draw_set_transform(Vector2.ZERO)
		_track.draw_line(at + Vector2(-80, -14), at, ScopeTheme.INK, 2)
		_track.draw_circle(at, 8, ScopeTheme.AMBER)
		for i: int in 4:
			_track.draw_circle(at + Vector2(50 + 15 * i, 6 - 5 * i), 3 + i, ScopeTheme.TEAL, false, 2)
	elif _bar.steering():
		var left: bool = _bar.turn < 0
		_track.draw_rect(Rect2(0 if left else w / 2, 0, w / 2, rect.size.y), ScopeTheme.TEAL.darkened(0.6))
		_track.draw_line(Vector2(w / 2, 42), Vector2(w / 2 + _bar.turn * 70, 4), ScopeTheme.AMBER, 6)
		_track.draw_string(ScopeTheme.body_font(), Vector2(w * 0.25 - 25, 30), "LEFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ScopeTheme.INK)
		_track.draw_string(ScopeTheme.body_font(), Vector2(w * 0.75 - 30, 30), "RIGHT", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ScopeTheme.INK)
	elif _bar.off:
		_track.draw_circle(rect.get_center(), 15, ScopeTheme.TEAL, false, 5)
	else:
		var tight: bool = _bar.tug() and _bar.press_quality() > 0
		if _bar.tug():
			_track.draw_rect(Rect2(0, 0, w * _bar.marker, 33), ScopeTheme.INK_DIM)
		if _bar.style == "double" and _bar.round_index == 0:
			_mark(w * 0.75, ScopeTheme.INK_MUTED)
		_mark(w * _bar.center, ScopeTheme.AMBER if tight or _bar.turning_soon() else ScopeTheme.TEAL)
		_track.draw_rect(Rect2(_bar.marker * w - 3, 0, 6, 34), ScopeTheme.INK)
		if _bar.press_quality() > 0:
			_track.draw_circle(Vector2(_bar.marker * w, 17), 8, ScopeTheme.INK)
	# Steps differ by shape as well as colour: an empty box, a box with a tick, a box with a cross.
	for i: int in _bar.rounds:
		var span: float = w / _bar.rounds
		var segment := Rect2(i * span + 2, 38, span - 4, 12)
		var mark: String = step_mark(_bar.qualities, i)
		if mark == "empty":
			_track.draw_rect(segment, ScopeTheme.INK_DIM, false, 2)
			continue
		var color: Color = ScopeTheme.TEAL if mark == "tick" else ScopeTheme.RED
		_track.draw_rect(segment, color, mark == "tick")
		var mid: Vector2 = segment.get_center()
		if mark == "tick":
			_track.draw_polyline(PackedVector2Array([mid + Vector2(-5, 0), mid + Vector2(-2, 3), mid + Vector2(5, -4)]), ScopeTheme.GLASS_DEEP, 2)
		else:
			_track.draw_line(mid + Vector2(-4, -4), mid + Vector2(4, 4), color, 2)
			_track.draw_line(mid + Vector2(-4, 4), mid + Vector2(4, -4), color, 2)


## How step `i` of the fight shows: "empty" not played yet, "tick" hit, "cross" missed.
static func step_mark(qualities: Array[float], i: int) -> String:
	if i >= qualities.size():
		return "empty"
	return "tick" if qualities[i] > 0.0 else "cross"


func _shown_width() -> float:
	return lerpf(_from_width, _bar.width, smoothstep(0.0, FishingBar.GROW_SECONDS, FishingBar.GROW_SECONDS - _grow_left))


func _mark(x: float, color: Color) -> void:
	var width: float = _shown_width() * _track.size.x
	if _grow_left > 0.0:
		var light: float = sin(PI * _grow_left / FishingBar.GROW_SECONDS)
		for edge: int in range(10, 0, -2):
			var rim: float = minf(edge, minf(x, _track.size.x - x) - width / 2)
			_track.draw_rect(Rect2(x - width / 2 - rim, 0, width + rim * 2, 33), ScopeTheme.GLASS_DEEP.lerp(color, light * (12 - edge) / 16))
		color = color.lerp(ScopeTheme.INK, 0.35 * light)
	_track.draw_rect(Rect2(x - width / 2, 0, width, 33), color.darkened(0.25))
	_track.draw_line(Vector2(x, 0), Vector2(x, 33), ScopeTheme.GLASS_DEEP, 3)


func _on_load() -> void:
	_watch_spot = false
	close()


func close() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_over):
		_over.close()
	_held.clear()
	_mouse = false
	_pressed = false
	_released = false
	_way = 0
	_landing = false
	if _watch_spot:
		FarmCommands.request(&"fish_cancel")
	_playing = false
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	queue_free()
