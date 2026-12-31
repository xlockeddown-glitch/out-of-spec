extends CanvasLayer
## One price card per kind. The host chooses the fish and checks the counts again.

const DOT: Array[String] = [
	"Dot Pellow: One, two, three. One, two, three. Good. Still three.",
	"Dot Pellow: I counted the peas twice. One rolled away both times.",
	"Dot Pellow: Two spoons per bowl. One for soup and one in case you drop the first."]
const ROWS: int = 4
## The diner's header buttons and order cards. One height on every view, so opening Orders
## moves nothing, and enough to stay 48 pixels tall when a long page is shrunk to fit a phone.
const TALL := 76

var buyer: String
var _blocked: bool
var _prior: Control
var _close: Button
var _rows := VBoxContainer.new()
var _order_note := NotebookUI._words("", NotebookSticker.INK, 23)
var _message := NotebookUI._words("", NotebookSticker.INK, 23)
## The buyer's own line. An answer about a sale takes its place, so the rows never move.
var _note := ""
var _page := 0
var _dishes := false
var _gems := false
var _orders := false
var _read_only := false
var _order_id := ""
var _tabs := HBoxContainer.new()
var _orders_tab: Button
var _busy := false
var _gem_pause_until := 0
var _armed: Dictionary = {}
var _day: int
var _leaning: bool


static func open(parent: Node, at: String) -> void:
	var page: CanvasLayer = load("res://scripts/ui/buyer_page.gd").new()
	page.buyer = at
	parent.add_child(page)


static func read_orders(parent: Node) -> void:
	var page: CanvasLayer = load("res://scripts/ui/buyer_page.gd").new()
	page.buyer = GemOrders.BUYER
	page._read_only = true
	parent.add_child(page)


func _ready() -> void:
	layer = 91
	_blocked = RoverController.input_blocked
	RoverController.input_blocked = true
	_prior = get_viewport().gui_get_focus_owner()
	_leaning = Pads.left_stick().length() > 0.3
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = ScopeTheme.SHADOW
	shade.color.a = 0.7
	shade.mouse_force_pass_scroll_events = false
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var sheet := PanelContainer.new()
	sheet.custom_minimum_size = Vector2(990, 480)
	sheet.add_theme_stylebox_override(&"panel", ScopeTheme.box(NotebookPaper.PAPER, NotebookPaper.CLOTH, 10, 18, 22))
	center.add_child(sheet)
	center.resized.connect(_fit.bind(center, sheet))
	sheet.resized.connect(_fit.bind(center, sheet))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	sheet.add_child(column)
	_tabs.add_theme_constant_override(&"separation", 14)
	column.add_child(_tabs)
	var heading := "Gem Orders" if _read_only else ("Sell to Maple" if buyer == "truck" else "The Second Helping")
	var title := NotebookUI._words(heading, NotebookPaper.CLOTH_DARK, 36)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.add_child(title)
	if not _read_only:
		_key(_tabs, "Fish", _turn.bind(false, 0))
		_key(_tabs, "Dishes", _turn.bind(true, 0))
		_key(_tabs, "Gems", _turn.bind(false, 0, true))
		if buyer == GemOrders.BUYER:
			_orders_tab = _key(_tabs, "Orders", _show_orders.bind(""))
	_close = _key(_tabs, "Close", close)
	if buyer == GemOrders.BUYER:
		for child: Node in _tabs.get_children():
			if child is Button:
				child.custom_minimum_size.y = TALL
	_close.grab_focus()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_order_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_order_note.hide()
	column.add_child(_order_note)
	column.add_child(_message)
	column.add_child(_rows)
	GameState.farm_loaded.connect(close)
	CoopSession.lost.connect(close)
	GameState.fish_market_changed.connect(_refresh)
	GameState.cooking_changed.connect(_refresh)
	GameState.gem_pouch_changed.connect(_refresh)
	if _read_only:
		_show_orders("")
	else:
		_turn(false, 0)


## The canvas can be much larger than a phone's window. Keep the sell targets at
## least 48 pixels tall where the sheet fits, without scaling the modal shade.
func _fit(center: Control, sheet: Control) -> void:
	var pixels: float = get_viewport().get_stretch_transform().get_scale().y
	var room := center.size / (sheet.size + Vector2(12, 12))
	center.pivot_offset = center.size * 0.5
	center.scale = Vector2.ONE * minf(maxf(1.0, 0.7 / pixels), minf(room.x, room.y))


func _key(parent: Control, words: String, press: Callable) -> Button:
	var key := NotebookUI._paper_button(words, NotebookPaper.PAPER_EDGE, false)
	var ring := ScopeTheme.focus_box()
	ring.shadow_size = 0
	ring.draw_center = false
	ring.border_color = NotebookPaper.CLOTH
	key.add_theme_stylebox_override(&"focus", ring)
	key.pressed.connect(press)
	PhoneZoom.tall(key)
	parent.add_child(key)
	return key


func _turn(dishes: bool, page: int, gems: bool = false) -> void:
	if _busy:
		return
	_armed.clear()
	_orders = false
	_dishes = dishes
	_gems = gems
	_page = page
	_message.text = ""
	_refresh()


func _refresh() -> void:
	if _busy or is_queued_for_deletion():
		return
	var place := PadPlace.note(_rows)
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var who: String = GameState.local_player_id
	if _day != GameClock.get_day_index():
		_day = GameClock.get_day_index()
		_armed = {}
		_message.text = ""
		_page = 0
	_rows.add_theme_constant_override(&"separation", 10 if _orders or _gems else 16)
	_order_note.visible = _orders
	_message.visible = not _orders or _message.text != ""
	if _orders:
		_order_rows(who, place)
		return
	var old_note: String = _note
	var things: Array[String] = []
	var plate: Dictionary = {}
	if _gems:
		for index: int in Gems.pouch(GameState, who).size():
			things.append("gem:%d" % index)
		var named: int = Gems.pouch(GameState, who).filter(func(row: Dictionary) -> bool: return row.has("named")).size()
		_note = "We can't tell what these stones are yet, so the price is low." if named == 0 \
			else "I check every named stone before I pay. A stone with no name gets a low price."
		if Gems.pouch(GameState, who).any(Gems.weighed):
			_note += " I pay more for a weighed stone."
	elif _dishes:
		for dish: Dictionary in Cooking.displayable_dishes(GameState, who):
			things.append("dish:" + dish.id)
		var counts: Dictionary = Fishing.market_today(GameState).get("dishes", {}).get(who, {})
		_note = "Sold %d of %d dishes today. Maple pays extra for dishes marked +." % [Cooking.dish_count(counts), Cooking.dish_limit()]
	else:
		plate = Fishing.plate(GameState, who) if buyer == "diner" else {}
		if not plate.is_empty():
			things.append("plate:" + plate.kind)
		for kind: String in GameState.fish_bags.get(who, {}):
			if not GameState.fish_bags[who][kind].is_empty() and Fishing.species(kind).rarity != "legendary":
				things.append("fish:" + kind)
		_note = "Maple wants a few of each. Sell the cheapest first." if buyer == "truck" else DOT[_day % DOT.size()]
	if _message.text in ["", old_note]:
		_message.text = _note
	_page = mini(_page, maxi(0, ceili(float(things.size()) / ROWS) - 1))
	for thing: String in things.slice(_page * ROWS, (_page + 1) * ROWS):
		if _gems:
			_gem_row(who, thing)
		else:
			_row(who, thing, plate)
	if things.is_empty():
		_hint("Your gem pouch is empty." if _gems else "No dishes to sell." if _dishes else "No fish to sell here. Sell legendary fish by phone.")
	if things.size() > ROWS:
		var nav := HBoxContainer.new()
		nav.add_theme_constant_override(&"separation", 18)
		_rows.add_child(nav)
		if _page > 0:
			PadPlace.tag(_key(nav, "Back", _turn.bind(_dishes, _page - 1, _gems)), "back")
		if (_page + 1) * ROWS < things.size():
			PadPlace.tag(_key(nav, "Next", _turn.bind(_dishes, _page + 1, _gems)), "next")
	PadPlace.put_back(_rows, place, _close)


func _show_orders(id: String, page: int = 0) -> void:
	if _busy:
		return
	var previous := _order_id
	_orders = true
	_order_id = id
	_page = page
	_armed.clear()
	_message.text = ""
	_refresh()
	if id != previous and _rows.get_child_count() > 0:
		var target := _rows.get_child(0) as Button
		if id == "":
			for card: Button in _rows.get_children():
				if card.get_meta(PadPlace.KEY, "") == previous:
					target = card
					break
		elif target == null:
			target = _rows.get_child(-1).get_child(0) as Button
		target.grab_focus()


func _order_rows(who: String, place: Dictionary) -> void:
	var board := GemOrders.board(GameState.world_seed, _day)
	var fallback := _orders_tab if is_instance_valid(_orders_tab) else _close
	var selected: Dictionary = {}
	for order: Dictionary in board:
		if order.id == _order_id:
			selected = order
	if selected.is_empty() or GameState.gem_orders_filled.has(_order_id):
		_disarm_order()
	if selected.is_empty():
		_order_id = ""
		_note = "Choose an order to read the request."
		for order: Dictionary in board:
			var text := "%s\n%s\n%s" % [order.person, GemOrders.wanted(order), _order_terms(order)]
			var card := _order_key(text, _show_orders.bind(order.id))
			card.alignment = HORIZONTAL_ALIGNMENT_LEFT
			card.icon = GemOrders.picture(order)
			card.add_theme_constant_override(&"icon_max_width", 72)
			card.add_theme_constant_override(&"h_separation", 16)
			PadPlace.tag(card, order.id)
	else:
		_note = "%s\n%s\n%s\n%s" % [selected.person, GemOrders.wanted(selected), selected.note, _order_terms(selected)]
		var nav := HBoxContainer.new()
		nav.add_theme_constant_override(&"separation", 14)
		var back := _order_key("Back to orders", _show_orders.bind(""), nav)
		PadPlace.tag(back, "orders_back")
		if not _read_only and not GameState.gem_orders_filled.has(selected.id):
			if _message.text == "":
				_message.text = " "
				_message.show()
			_order_stones(who, selected, nav)
		_rows.add_child(nav)
	_order_note.text = _note
	PadPlace.put_back(_rows, place, fallback)


func _order_terms(order: Dictionary) -> String:
	var filled: String = GameState.gem_orders_filled.get(order.id, "")
	if filled != "":
		return "%s filled this order." % CoopUI.player_name(filled)
	var time := "You have 1 day left." if order.days == 1 else "You have %d days left." % order.days
	return "The pay is %s times the usual price. %s" % [SP811.number(order.bonus, 1), time]


func _order_key(words: String, press: Callable, parent: Control = null) -> Button:
	var key := _key(_rows if parent == null else parent, words, press)
	key.custom_minimum_size.y = TALL
	return key


func _order_stones(who: String, order: Dictionary, nav: HBoxContainer) -> void:
	const PER_PAGE := 2
	var eligible := Gems.pouch(GameState, who).filter(func(row: Dictionary) -> bool: return GemOrders.problem(order, row) == "")
	if not _armed.is_empty() and not eligible.any(func(row: Dictionary) -> bool: return Gems.stamp(row) == _armed.stone):
		_disarm_order()
	if eligible.is_empty():
		_hint("You have no stones that meet this order.")
		var why := _closest_problem(who, order)
		if why != "":
			_hint(why)
		return
	_page = mini(_page, floori(float(eligible.size() - 1) / PER_PAGE))
	for i: int in range(_page * PER_PAGE, mini((_page + 1) * PER_PAGE, eligible.size())):
		var row: Dictionary = eligible[i]
		var seen := Gems.stamp(row)
		var credits := GemOrders.pay(order, row)
		var stone := "%s stone at density %s" % [order.color, CaratBalance.said(int(row.density))] \
			if order.kind == "measurement" else Gems.label(row).to_lower()
		var key := _order_key("Give your %s (%s) for %s CR" % [stone, Gems.carats(row), SP811.integer(credits)],
			_fill_order.bind(order.id, seen, credits))
		PadPlace.tag(key, "order_stone:%d" % i, true)
	if eligible.size() > PER_PAGE:
		if _page > 0:
			PadPlace.tag(_order_key("Previous stones", _show_orders.bind(order.id, _page - 1), nav), "order_previous")
		if (_page + 1) * PER_PAGE < eligible.size():
			PadPlace.tag(_order_key("More stones", _show_orders.bind(order.id, _page + 1), nav), "order_more")


## What the order says about the stone that comes nearest, or "" if the player has none like
## it. It goes by the name on the stone's card, so it never gives away a wrong one.
func _closest_problem(who: String, order: Dictionary) -> String:
	var best := ""
	var best_rank := -1
	for row: Dictionary in Gems.pouch(GameState, who):
		var alike: bool = Gems.rough(row.gem) == order.rough if order.kind == "measurement" \
			else row.get("named", "") == order.gem
		# A stone that is cut and weighed is further along than one that is not.
		var rank := int(row.has("cut_grade")) * 2 + int(Gems.weighed(row))
		if alike and rank > best_rank:
			best = GemOrders.problem(order, row)
			best_rank = rank
	return best


func _disarm_order() -> void:
	if not _armed.is_empty():
		_armed.clear()
		_message.text = ""
		_message.hide()


func _fill_order(id: String, seen: String, credits: int) -> void:
	if _read_only or _busy or is_queued_for_deletion() or Time.get_ticks_msec() < _gem_pause_until:
		return
	_message.show()
	var offer := {"order": id, "stone": seen}
	if _armed != offer:
		_armed = offer
		_message.text = "Give this stone for %s CR? Press the same button again." % SP811.integer(credits)
		return
	_armed.clear()
	_busy = true
	_message.text = "Waiting for the host."
	var who: String = GameState.local_player_id
	var reply: Variant = await FarmCommands.request(&"fill_gem_order", [buyer, id, seen])
	if not is_inside_tree() or is_queued_for_deletion() or who != GameState.local_player_id:
		return
	_busy = false
	_gem_pause_until = Time.get_ticks_msec() + int(Gems.data().sell_pause_ms)
	_refresh()
	if not reply is Dictionary or reply.get("reason", "") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		_message.text = "Check the board and your pouch for the result."
	elif reply.get("ok", false):
		_message.text = "You filled the order and earned %s CR." % SP811.integer(reply.credits)
	else:
		_message.text = reply.reason
	_message.show()


func _hint(words: String) -> void:
	_rows.add_child(NotebookUI._words(words, NotebookSticker.INK, 23))


func _row(who: String, thing: String, plate: Dictionary) -> void:
	var id: String = thing.get_slice(":", 1)
	var batch: bool = thing.begins_with("plate:")
	var deal := Fishing.counter_quote(GameState, who, buyer, thing)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 18)
	_rows.add_child(line)
	line.add_child(NotebookSticker.new(&"pot", true, id, 54) if _dishes else FishPictures.thumbnail(id, Vector2(90, 56)))
	var held: int = int(GameState.dishes_held.get(who, {}).get(id, 0)) if _dishes else GameState.fish_bags.get(who, {}).get(id, []).size()
	var words: String = Cooking.dish_name(id) if _dishes else Fishing.species(id).name
	if _dishes and Cooking.dish_price(id, "truck", 0) > Cooking.dish_price(id, "diner", 0):
		words = "+ " + words
	if batch:
		words = "Plate   %d × %s   %d CR" % [plate.count, words, plate.credits]
	var label := NotebookUI._words("%s    Have %d" % [words, held], NotebookSticker.INK, 24)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var caption: String = deal.get("reason", "")
	if deal.ok:
		var pct: int = deal.get("pct", 100)
		if _dishes:
			pct = roundi(100.0 * deal.credits / Cooking.dish_price(id, "diner", 0))
		var arrow: String = "^ Good" if batch or pct > 100 else ("-> Fair" if pct >= 60 else "v Low")
		if buyer == "truck" and not _dishes and pct > 100:
			arrow = "^ %d more at a good price." % (3 - deal.before)
		caption = "%s   Sell %s CR" % [arrow, SP811.integer(deal.credits)]
	elif batch and plate.done:
		caption = "Plate filled today"
	var button := _key(line, caption, _sell.bind(thing, deal))
	PadPlace.tag(button, thing, true)
	if not deal.ok:
		button.disabled = true
		button.add_theme_stylebox_override(&"disabled", ScopeTheme.box(NotebookPaper.RULE, NotebookSticker.PENCIL, 1))
		FieldPanel.says_why(button)


func _gem_row(who: String, thing: String) -> void:
	var index: int = thing.get_slice(":", 1).to_int()
	var row: Dictionary = Gems.pouch(GameState, who)[index]
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 18)
	_rows.add_child(line)
	line.add_child(Gems.thumbnail(row, 72))
	var label := NotebookUI._words("%s    %s" % [Gems.label(row), Gems.carats(row) + (", weighed" if Gems.weighed(row) else "") + GemCutting.state_words(row)], NotebookSticker.INK, 24)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(label)
	var sell := _key(line, "Sell %s CR" % SP811.integer(Gems.price(row)), _sell_gem.bind(index, Gems.stamp(row)))
	sell.custom_minimum_size.y = 48
	PadPlace.tag(sell, thing, true)


func _sell_gem(index: int, row_seen: String) -> void:
	# The next stone's Sell button takes the place of the one just pressed.
	if _busy or is_queued_for_deletion() or Time.get_ticks_msec() < _gem_pause_until:
		return
	var who: String = GameState.local_player_id
	_busy = true
	_message.text = "Waiting for the host."
	var reply: Variant = await FarmCommands.request(&"sell_gem", [buyer, index, row_seen])
	if not is_inside_tree() or is_queued_for_deletion() or who != GameState.local_player_id:
		return
	var answer: String
	if not reply is Dictionary or reply.get("reason", "") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		answer = "No reply. Check your gem pouch and credits."
	elif reply.get("ok", false):
		answer = "Sold for %s CR." % SP811.integer(reply.credits)
	else:
		answer = str(reply.get("reason", "No sale."))
	_busy = false
	_gem_pause_until = Time.get_ticks_msec() + int(Gems.data().sell_pause_ms)
	_refresh()
	_message.text = answer


func _sell(thing: String, deal: Dictionary) -> void:
	if _busy or is_queued_for_deletion() or not deal.ok:
		return
	var who: String = GameState.local_player_id
	if Fishing.counter_quote(GameState, who, buyer, thing) != deal:
		_message.text = FishingUI.OUT_OF_DATE
		_armed.clear()
		_refresh()
		return
	if (deal.get("plate", false) or (_dishes and deal.held == 1)) and _armed != deal:
		_armed = deal
		_message.text = "Your last one. Sell it?" if _dishes else "Sell the cheapest %d for %d CR? Press again." % [deal.sold.size(), deal.credits]
		return
	_armed = {}
	_busy = true
	_message.text = "Waiting for the host."
	var reply: Variant = await FarmCommands.request(&"sell_to_buyer", [buyer, thing, deal.held, deal.before, deal.day])
	if not is_inside_tree() or is_queued_for_deletion() or who != GameState.local_player_id:
		return
	var answer: String
	if not reply is Dictionary or reply.get("reason", "") in [ZonePresence.NO_ANSWER, FarmCommands.MAYBE_DONE_TEXT]:
		answer = "No reply. Check your basket and credits."
	elif reply.get("ok", false):
		if FarmCommands.guest:
			Fishing.apply_sale(GameState, who, reply)
		answer = "Sold for %s CR." % SP811.integer(reply.credits)
		if _dishes:
			var counts: Dictionary = Fishing.market_today(GameState).get("dishes", {}).get(who, {})
			answer += " %d of %d dishes today." % [Cooking.dish_count(counts), Cooking.dish_limit()]
	else:
		answer = str(reply.get("reason", "No sale."))
	_busy = false
	_refresh()
	_message.text = answer  # Dawn may have cleared yesterday's confirmation while we waited.


func _process(_delta: float) -> void:
	if _leaning and Pads.left_stick().length() < 0.3:
		_leaning = false
	if _busy:
		return
	if buyer == "truck" and CoffeeTruckUI.hatch_problem(CoffeeTruckUI.REACH_SLACK) != "":
		close()
	elif _day != GameClock.get_day_index():
		_refresh()


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
	elif _leaning and event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()


func close() -> void:
	_armed = {}
	queue_free()


func _exit_tree() -> void:
	RoverController.input_blocked = _blocked
	if is_instance_valid(_prior) and _prior.is_visible_in_tree():
		_prior.grab_focus()
