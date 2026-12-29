class_name CoffeeTruckUI
extends CanvasLayer
## The Ice Point's screen (slice 425). E at the hatch ("Talk to Maple") opens Maple's
## line of the day, an iced coffee, a shift and the timetable; E at a stop post opens
## the timetable alone. A shift is up to CoffeeOrders.shift_max() customers, one ticket
## at a time; the host takes the ticket and pays, this screen only plays the pour.
## Colours follow the truck: cream, mint and orange. Sizes are [PLACEHOLDER].

const GROUP: StringName = &"coffee_truck_screen"
const POUR_SCENE: PackedScene = preload("res://ui/minigames/coffee_pour.tscn")
const CREAM: Color = Color("#F6ECD6")
const MINT: Color = Color("#8FD9B6")
const ORANGE: Color = Color(0.91, 0.53, 0.23)
## The truck's orange, dark enough to read as text on the cream card (5.7 to 1).
const ORANGE_INK: Color = Color("#8F4A12")
const INK: Color = Color("#3B3226")
const BOLD: float = 0.7
const BODY: int = 24
const SMALL: int = 22
const REACH_SLACK: float = 1.0

var mode: String = "talk"
var _blocked_before: bool
var _focus_before: Control
var _closing: bool = false
var _leaning: bool
var _busy: bool = false
var _shift: bool = false
var _shift_token: int = 0
var _panel: PanelContainer = PanelContainer.new()
var _message: Label = PlanBoardUI._label("", ORANGE, SMALL)
var _buttons: Dictionary[String, Button] = {}
var _stops: Array[Button] = []
var _table: VBoxContainer
var _extras: Control
var _game: CoffeePour
var _after: HBoxContainer


## Where E talks to Maple: { at, verb, action, coffee: "talk" } when the hatch is in reach, else {}.
static func hatch_target() -> Dictionary:
	if hatch_problem() != "":
		return {}
	var hatch: Vector2 = GameState.coffee_truck_pose()["hatch"]
	return { "at": ClaimPatch.ground(hatch) + Vector3.UP, "verb": str(CoffeeTruck.row("vendor").get("verb_talk", "Talk to Maple")), "action": &"interact", "coffee": "talk" }


## The stop post E reads, as { at, verb, action, coffee: "post" }, or {}.
static func post_target() -> Dictionary:
	var here: Vector2 = _foot()
	if not here.is_finite():
		return {}
	for stop: Dictionary in CoffeeTruck.stops():
		var post: Vector2 = stop["post"]
		if here.distance_to(post) <= CoffeeOrders.post_m():
			return { "at": ClaimPatch.ground(post) + Vector3.UP, "verb": str(CoffeeTruck.row("vendor").get("verb_timetable", "Read the timetable")), "action": &"interact", "coffee": "post" }
	return {}


static func _foot() -> Vector2:
	return ClaimCase.foot_of(GameState, GameState.local_player_id) if GameState._walkers() != null else Vector2.INF


## "" when the local player stands at a hatch that is open, else why not.
static func hatch_problem(slack: float = 0.0) -> String:
	var here: Vector2 = _foot()
	var pose: Dictionary = GameState.coffee_truck_pose()
	if not here.is_finite() or not bool(pose.get("serving", false)):
		return CoffeeOrders.say("closed")
	return "" if here.distance_to(pose["hatch"]) <= CoffeeOrders.talk_m() + slack else CoffeeOrders.say("far")


static func open_for(from: Node, how: String = "talk") -> bool:
	if not is_instance_valid(from) or not from.is_inside_tree():
		return false
	var tree: SceneTree = from.get_tree()
	if tree.get_first_node_in_group(GROUP) != null:
		return true
	if QuestsUI.other_panel_open(tree) or (how == "talk" and hatch_problem() != "") or (how == "post" and post_target().is_empty()):
		return false
	var screen: CoffeeTruckUI = CoffeeTruckUI.new()
	screen.mode = how
	var scene: Node = tree.current_scene if tree.current_scene != null else from
	scene.add_child(screen)
	return true


## "07:30" for an hour of the day.
static func clock_text(hour: float) -> String:
	var minutes: int = roundi(fposmod(hour, 24.0) * 60.0) % (24 * 60)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## How many paid orders `player` may still take today (their limit and the farm's).
static func orders_left(player: String) -> int:
	var book: Dictionary = GameState.coffee_book
	if int(book.get("day", -1)) != GameClock.get_day_index():
		return mini(CoffeeOrders.per_player_day(), CoffeeOrders.per_farm_day())
	var served: Dictionary = book.get("served", {})
	var all: int = 0
	for count: Variant in served.values():
		all += int(count)
	return maxi(mini(CoffeeOrders.per_player_day() - int(served.get(player, 0)), CoffeeOrders.per_farm_day() - all), 0)


func _ready() -> void:
	_leaning = Pads.left_stick().length() > 0.3
	add_to_group(GROUP)
	layer = 90
	_blocked_before = RoverController.input_blocked
	RoverController.input_blocked = true
	_focus_before = get_viewport().gui_get_focus_owner()
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.06, 0.1, 0.09, 0.68)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_force_pass_scroll_events = false
	shade.add_to_group(QuestsUI.MODAL_GROUP)
	shade.theme = ScopeTheme.theme()
	add_child(shade)
	var style: StyleBoxFlat = PlanBoardUI._panel_style()
	style.bg_color = Color("#2A3A36")
	style.border_color = MINT
	style.set_content_margin_all(18)
	_panel.add_theme_stylebox_override(&"panel", style)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	center.add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	_panel.add_child(column)
	_text(column, "THE ICE POINT" if mode == "talk" else "THE ICE POINT: TIMETABLE", 32, MINT)
	_extras = VBoxContainer.new()
	column.add_child(_extras)
	if mode == "talk":
		var today: int = GameClock.get_day_index()
		var line: String = StationGifts.said_by(StationGifts.POSY, GameState.station_gifts, today, GameState.world_seed)
		if line == "":
			line = CoffeeOrders.daily_line(GameState.world_seed, today)
		var greet: String = "%s: \"%s\"" % [str(CoffeeTruck.row("vendor").get("name", "Maple")), line]
		_text(_extras, greet, SMALL, CREAM)
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", ScopeTheme.box(CREAM, MINT, 3, 10, 14))
	column.add_child(card)
	_table = VBoxContainer.new()
	_table.add_theme_constant_override(&"separation", 4)
	card.add_child(_table)
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.custom_minimum_size = Vector2(700, 96)
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_message)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	column.add_child(row)
	if mode == "talk":
		_button(row, "buy", "Iced coffee  %d CR" % CoffeeOrders.iced_price()).pressed.connect(_buy)
		_button(row, "sell", "Sell to Maple").pressed.connect(_sell)
		_button(row, "shift", "Work a shift").pressed.connect(_work_shift)
	_button(row, "bye", "Bye").pressed.connect(close)
	_after = HBoxContainer.new()
	_after.add_theme_constant_override(&"separation", 12)
	_after.visible = false
	column.add_child(_after)
	_button(_after, "next", "Next customer").pressed.connect(_choose.bind(true))
	_button(_after, "done", "That is my shift").pressed.connect(_choose.bind(false))
	_game = POUR_SCENE.instantiate()
	add_child(_game)
	get_viewport().size_changed.connect(_fit)
	GameState.coffee_book_changed.connect(_refresh)
	GameState.farm_loaded.connect(_leave)
	CoopSession.lost.connect(_leave)
	_fit()
	_refresh()
	if mode == "talk":
		_message.text = PlayerText.glue(CoffeeOrders.say("welcome"))


func _fit() -> void:
	_panel.custom_minimum_size.x = minf(get_viewport().get_visible_rect().size.x, 1000.0) - 24.0


func _text(parent: Control, said: String, size: int, color: Color) -> Label:
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), color, size)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, key: String, caption: String) -> Button:
	var button: Button = PlanBoardUI._button(caption)
	button.theme_type_variation = ScopeTheme.PHONE_KEY
	button.add_theme_font_size_override(&"font_size", BODY)
	var ring := ScopeTheme.focus_box()
	ring.shadow_size = 0
	ring.draw_center = false
	button.add_theme_stylebox_override(&"focus", ring)
	button.custom_minimum_size.y = 56
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	_buttons[key] = button
	return button


func _stop_shift() -> void:
	if _shift_token != 0:
		var token: int = _shift_token
		_shift_token = 0
		FarmCommands.request(&"coffee_shift", [token, false])
	_shift = false


func _leave() -> void:
	_closing = true
	_stop_shift()
	queue_free()


func _exit_tree() -> void:
	_stop_shift()
	RoverController.input_blocked = _blocked_before
	if is_instance_valid(_focus_before) and _focus_before.is_inside_tree() and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


## Finish an outstanding purchase before leaving. A shift can stop at any time.
func close() -> void:
	if not _closing and (_shift or not _busy):
		_leave()


## Leaving the counter ends the shift, even between customers.
func _process(_delta: float) -> void:
	if _leaning and Pads.left_stick().length() < 0.3:
		_leaning = false
	if _closing:
		return
	if _shift:
		if hatch_problem(REACH_SLACK) != "":
			_leave()
		return
	if _busy:
		return
	if mode == "talk" and not _buttons["shift"].disabled and _too_late():
		_refresh()
	var near: bool = hatch_problem(REACH_SLACK) == "" if mode == "talk" else _near_a_post(_foot())
	if not near:
		_closing = true
		queue_free()


static func _near_a_post(here: Vector2) -> bool:
	if not here.is_finite():
		return false
	for stop: Dictionary in CoffeeTruck.stops():
		if here.distance_to(stop["post"]) <= CoffeeOrders.post_m() + REACH_SLACK:
			return true
	return false


func _too_late() -> bool:
	var pose: Dictionary = GameState.coffee_truck_pose()
	return pose.get("serving", false) and not CoffeeTruck.shifts_open(pose.stop, GameClock.elapsed_days)


func _refresh() -> void:
	if _closing or not is_inside_tree():
		return
	for child: Node in _table.get_children():
		child.queue_free()
	var status: Dictionary = GameState.coffee_truck_status()
	_row(str(status.get("now", "")), true, 2)
	_row(str(status.get("next", "")))
	var pose: Dictionary = GameState.coffee_truck_pose()
	for stop: Dictionary in CoffeeTruck.stops():
		var here: bool = str(pose.get("stop", "")) == str(stop["id"])
		var tag: String = ""
		if here:
			tag = "  (heading there)" if bool(pose.get("driving", false)) else "  (here now)"
		_row("%s   %s to %s%s" % [str(stop["name"]), clock_text(float(stop["arrive"])), clock_text(float(stop["until"])), tag], here)
	if _buttons.has("shift"):
		var late: bool = _too_late()
		_buttons["shift"].disabled = _busy or late
		_buttons["shift"].text = CoffeeOrders.say("next_stop") if late else "Work a shift  (%d left today)" % orders_left(GameState.local_player_id)
		if late and _buttons["shift"].has_focus():
			_buttons["bye"].grab_focus()
	_stops.clear()
	for key: String in _buttons:
		var button: Button = _buttons[key]
		if button.is_visible_in_tree() and not button.disabled:
			_stops.append(button)
	var focused: Control = get_viewport().gui_get_focus_owner()
	if not _stops.is_empty() and focused not in _stops:
		(_buttons["bye"] if _buttons["bye"] in _stops else _stops[0]).grab_focus()


## One line of the card. The ones about now stand out: dark orange and bold.
func _row(said: String, now: bool = false, bigger: int = 0) -> void:
	if said == "":
		return
	var label: Label = PlanBoardUI._label(PlayerText.glue(said), ORANGE_INK if now else INK, SMALL + bigger)
	if now:
		var bold := FontVariation.new()
		bold.base_font = ScopeTheme.body_font()
		bold.variation_embolden = BOLD
		label.add_theme_font_override(&"font", bold)
	_table.add_child(label)


## A live button by its key (tests press them), or null.
func button_for(key: String) -> Button:
	var button: Button = _buttons.get(key)
	return button if button != null and button.is_visible_in_tree() and not button.disabled else null


func _set_busy(on: bool) -> void:
	_busy = on
	for key: String in ["buy", "sell", "shift", "bye"]:
		if _buttons.has(key):
			_buttons[key].disabled = on
	_refresh()


func _sell() -> void:
	if _busy or _closing:
		return
	var parent := get_parent()
	_leave()
	parent.remove_child(self)  # Restore focus and the old input block before the next modal opens.
	preload("res://scripts/ui/buyer_page.gd").open(parent, "truck")


func _buy() -> void:
	if _busy or _closing:
		return
	_set_busy(true)
	var buyer: String = GameState.local_player_id
	var visit: int = CoopWalkers.coffee_visit
	if FarmCommands.guest:
		CoopWalkers.coffee_order_visit = visit
	var answer: Variant = await FarmCommands.request(&"coffee_buy", [])
	# Paid for by now, so the boost comes before anything that could stop here.
	var drunk: bool = sold(answer, buyer)
	if drunk and FarmCommands.guest and visit == CoopWalkers.coffee_visit and buyer == GameState.local_player_id:
		CoopWalkers.coffee_paid(buyer)
	if _closing or not is_inside_tree():
		return
	_set_busy(false)
	if drunk:
		_message.text = PlayerText.glue(CoffeeOrders.say("buy"))
	else:
		_message.text = PlayerText.glue(str(answer) if answer is String else CoffeeOrders.say("closed"))


## The host's answer to a buy: "" is a sale, and the buyer's own machine starts the boost.
static func sold(answer: Variant, buyer: String) -> bool:
	if not (answer is String and answer == ""):
		return false
	var menu: Dictionary = CoffeeTruck.row("menu")
	MealBuffs.apply(buyer, MealBuffs.MOVE_SPEED, float(menu.get("buff_speed", 0.05)), float(menu.get("buff_s", 120.0)))
	return true


## A shift: ticket, pour, hand in; up to shift_max customers, stop any time.
func _work_shift() -> void:
	if _busy or _closing:
		return
	_shift = true
	_shift_token = Time.get_ticks_usec()
	_set_busy(true)
	var count: int = 0
	while count < CoffeeOrders.shift_max() and not _closing:
		var ticket: Variant
		if count == 0:
			ticket = await FarmCommands.request(&"coffee_shift", [_shift_token, true])
		else:
			ticket = await FarmCommands.request(&"coffee_take_order")
		if _closing or not is_inside_tree():
			return
		if not (ticket is Dictionary) or not bool(ticket.get("ok", false)):
			_message.text = PlayerText.glue(str((ticket as Dictionary).get("reason", CoffeeOrders.say("closed"))) if ticket is Dictionary else CoffeeOrders.say("closed"))
			break
		var order: Dictionary = CoffeeOrders.order(GameState.world_seed, int(ticket["day"]), int(ticket["number"]))
		var taken: int = Time.get_ticks_msec()
		_message.text = ""
		_panel.hide()
		_game.setup(order)
		_game.play(0.0, MinigameSettings.mode(), int(ticket["number"]))
		if _game.is_playing():
			await _game.finished
		_panel.show()
		# Maple never pours faster than the host allows.
		var wait_ms: int = int(CoffeeOrders.min_serve_s() * 1000.0) + 200 - (Time.get_ticks_msec() - taken)
		if wait_ms > 0:
			_message.text = PlayerText.glue("Maple is pouring...")
			await get_tree().create_timer(wait_ms / 1000.0).timeout
		if _closing or not is_inside_tree():
			return
		var served: Variant = await FarmCommands.request(&"coffee_serve", [int(ticket["number"]), int(ticket["day"]), CoffeeOrders.pour_text(_game.result_levels())])
		if _closing or not is_inside_tree():
			return
		count += 1
		if served is Dictionary and bool(served.get("ok", false)):
			var tip: String = CoffeeOrders.say("in_spec") if bool(served["in_spec"]) else CoffeeOrders.say("off_spec")
			var voice: String = str(order["thanks"] if bool(served["in_spec"]) else order["shrug"])
			_message.text = PlayerText.glue("%s: \"%s\"\nMaple: %s  +%d CR" % [str(order["customer"]), voice, tip, int(served["pay"])])
		else:
			_message.text = PlayerText.glue(str((served as Dictionary).get("reason", CoffeeOrders.say("closed"))) if served is Dictionary else CoffeeOrders.say("closed"))
			break
		if count >= CoffeeOrders.shift_max() or orders_left(GameState.local_player_id) <= 0:
			_message.text += "\n" + CoffeeOrders.say("shift_done")
			break
		_after.show()
		_buttons["next"].grab_focus()
		var more: bool = await _decided
		_after.hide()
		if not more:
			_message.text += "\n" + CoffeeOrders.say("shift_done")
			break
	_stop_shift()
	if is_inside_tree() and not _closing:
		_set_busy(false)
		_buttons["bye"].grab_focus()


signal _decided(more: bool)


func _choose(more: bool) -> void:
	_decided.emit(more)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion or event is InputEventAction):
		return
	# The pour has its own keys.
	if _game != null and _game.is_playing():
		return
	get_viewport().set_input_as_handled()
	if _closing or (_leaning and event is InputEventJoypadMotion):
		return
	if event.is_action_pressed(&"ui_cancel"):
		if _after.visible:
			_choose(false)
		else:
			close()
		return
	var focused: Button = get_viewport().gui_get_focus_owner() as Button
	var buttons: Array[Button] = []
	for key: String in _buttons:
		var one: Button = _buttons[key]
		if one.is_visible_in_tree() and not one.disabled:
			buttons.append(one)
	var direction: int = 0
	if event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_focus_prev"):
		direction = -1
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_focus_next"):
		direction = 1
	if direction != 0 and not buttons.is_empty():
		buttons[posmod(buttons.find(focused) + direction, buttons.size())].grab_focus()
	elif event.is_action_pressed(&"ui_accept") and focused in buttons:
		focused.pressed.emit()
