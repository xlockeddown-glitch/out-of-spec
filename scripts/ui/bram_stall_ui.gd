class_name BramStallUI
extends OfferSheet

var service: Callable
var wallet: Label = PaperPanel.label("", 20, PaperPanel.STAMP)
var tools: Button = PaperPanel.button("Standards", _page.bind(1))
var back: Button = PaperPanel.button("Back", _page.bind(-1))
var talk: Button = PaperPanel.button("Talk to Bram", _talk)
var page: int = 0
var armed: String = ""
var _price: String = ""
var _wheel_hint: String = ""
const WHEELS := -1
const WORKBENCH := -2
## How long a build with no answer stays shut before it can be pressed again.
const BUILD_RETRY_MS := 10000
const RIDES_FINE := "She rides fine, Doc. The wrench can wait."
const DIGGER: String = BuiltWheels.DIGGER
const PINS_WAIT := "The pins can wait, Doc."
const WIDTHS := ["1 cell", "2 cells", "3 cells", "3 cells, half wear"]
var calibrate_pins: Callable
var calibrate: Callable
var _assemble: bool = false


func _ready() -> void:
	for key: Button in [talk, back, tools]:
		sheet.footer.add_child(key)
	super()
	wallet.autowrap_mode = TextServer.AUTOWRAP_OFF
	sheet.header.add_child(wallet)
	var face := NpcPortraitView.new()
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.custom_minimum_size = Vector2(88, 88)
	sheet.header.add_child(face)
	face.show_person("bram", "Bram")
	face.process_mode = PROCESS_MODE_DISABLED
	visibility_changed.connect(func() -> void: face.process_mode = PROCESS_MODE_INHERIT if visible else PROCESS_MODE_DISABLED)
	get_viewport().gui_focus_changed.connect(_focus_changed)


func can_open() -> bool:
	return (page != WORKBENCH or GameState.local_player_id not in CoopBeds.in_bed) and not CoopWalkers.is_riding(GameState.local_player_id) and GameState.fuel_at_bram_bay(GameState.local_player_id)


func close() -> void:
	_assemble = false
	page = 0
	armed = ""
	super()


func _focus_changed(control: Control) -> void:
	if visible and armed != "" and control.get_meta(PadPlace.KEY, "") != armed:
		armed = ""
		refresh.call_deferred()


func _page(step: int) -> void:
	armed = ""
	hint = ""
	page = maxi(0, page + step)
	turn()


func _talk() -> void:
	close()
	ConversationUI.open_for(self, "bram")


func _reset() -> void:
	_wheel_hint = ""
	super()


func _say(entry: Dictionary, answer: String) -> void:
	if answer in [FirstWheels.BIG, FirstWheels.ROUND]:
		_wheel_hint = answer
	super(entry, answer)


func _settle() -> void:
	# Another player's spending says nothing about an unanswered wheel or scooter.
	var now: int = Time.get_ticks_msec()
	for id: String in _unknown.keys():
		if (id == DIGGER and GameState.local_player_id in GameState.diggers) or ((id == FirstWheels.ELECTRIC or id in BuiltWheels.RIDES) and FirstWheels.owns(GameState.rides, GameState.local_player_id, id)) or (id == "cart" and GameState.carts.has(GameState.local_player_id)):
			_uncertain.erase(id)
			_unknown.erase(id)
			if hint in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
				hint = ""
		elif id in ["calibrate", "pins"] or id.begins_with("calibrate_"):
			# A free round can always be played again. Only the best grade counts.
			_uncertain.erase(id)
			_unknown.erase(id)
		elif _unknown[id].entry.action in [&"build_ride", &"build_digger"] and now - int(_unknown[id].get_or_add("since", now)) >= BUILD_RETRY_MS:
			# The press may never have arrived. A build is free and the host refuses a second one.
			_uncertain.erase(id)
			_unknown.erase(id)
			if hint in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
				hint = ""
		elif id in BuiltWheels.RIDES or id == DIGGER or id.begins_with("wheel") or id in ["cart", FirstWheels.SCOOTER, FirstWheels.ELECTRIC]:
			_unknown[id].mark = _mark()
	super()


func _wheels() -> void:
	sheet.title.text = "The wobbly deck"
	talk.hide()
	back.show()
	tools.hide()
	var pending: String = ""
	for id: String in _uncertain:
		if id.begins_with("wheel"):
			pending = _uncertain[id]
	var readings: Array[Vector2i] = FirstWheels.wheels(GameState.world_seed, GameState.local_player_id)
	var entries: Array[Dictionary] = []
	var greeting := "Four wheels, and one of them is out of round. Spin each one against the dial and tell me which."
	for i: int in readings.size():
		var id := "wheel%d" % i
		var dial: Vector2i = readings[i]
		entries.append({"id": id, "text": "Wheel %d   %d mm to %d mm" % [i + 1, dial.x, dial.y],
			"key": "CONFIRM" if armed == id else "PICK", "why": pending, "price": "hour",
			"action": &"check_board_wheel", "args": [i], "reply": FirstWheels.FIXED})
	draw_list(entries, greeting)
	if armed != "" and not busy:
		message.text = "A wrong pick costs an hour."


func _workbench() -> void:
	sheet.title.text = "Workbench"
	talk.hide()
	back.show()
	tools.hide()
	wallet.hide()
	var who: String = GameState.local_player_id
	var greeting := "Four parts, Doc. I'll throw in the washers."
	var entries: Array[Dictionary] = []
	var trail_have: Dictionary = {}
	var trail_pair: Array = []
	for kind: String in BuiltWheels.RIDES:
		if not FirstWheels.owns(GameState.rides, who, kind) and not BuiltWheels.unlocked(GameState, who, kind):
			continue
		var ride: Dictionary = BuiltWheels.RIDES[kind]
		var have: Dictionary = BuiltWheels.progress(GameState, who, kind)
		var got: int = BuiltWheels.earned(have, kind)
		var pair: Array = GameState.built_rides.get(who, {}).get(kind, [])
		var is_trail: bool = kind == BuiltWheels.TRAIL
		if is_trail:
			trail_have = have
			trail_pair = pair
		var top := {"id": "plan" if is_trail else "plan_" + kind, "text": "%s   %d of %d parts" % [ride.name, got, ride.parts.size()], "have": have}
		if not pair.is_empty():
			var grade: int = pair[0]
			if is_trail:
				greeting = "Best round sticks, Doc. That's what the lock nuts are for."
				top.text = "%s   %s m" % [BuiltWheels.GRADES[grade], SP811.integer(ride.ranges[grade])]
			else:
				top.text = "%s   %s   %s" % [ride.name, BuiltWheels.GRADES[grade], _reward(ride, grade)]
			if grade < 3:
				top.text += "\nNext: %s   %s" % [BuiltWheels.GRADES[grade + 1], _reward(ride, grade + 1)]
			if MinigameSettings.mode() == MinigameSettings.Mode.OFF:
				if is_trail:
					greeting = RIDES_FINE
			else:
				top.merge({"id": "calibrate" if is_trail else "calibrate_" + kind, "key": "Calibrate the wheel nuts", "action": &"calibrate_ride",
					"args": [kind], "reply": "The wheel nuts are done, Doc. She'll %s now." % ("roll faster" if kind == BuiltWheels.MINE_CART else "go further")}, true)
		elif got == ride.parts.size():
			greeting = "All here, Doc. Even the washer I dropped."
			var built_reply := "That's four parts and a board, Doc. No charge." if is_trail else "All four wheels on the ground, Doc. No invoice."
			if kind == BuiltWheels.MOTORCYCLE:
				built_reply = "Three wheels and a spare seat, Doc. Pick somebody who screams politely."
			elif kind == BuiltWheels.MINE_CART:
				built_reply = "She fits every tunnel down there, Doc. The walls won't move, so you steer."
			top.merge({"id": kind, "key": "Build it", "action": &"build_ride", "args": [kind],
				"reply": built_reply}, true)
		entries.append(top)
		_parts(entries, who, kind, have)
	var index := entries.size()
	var found := BuiltWheels.progress(GameState, who, DIGGER)
	var total := BuiltWheels.earned(found, DIGGER)
	var card := {"id": "scoop", "text": "Digger   %d of 4 parts" % total, "have": found, "key": "Next part"}
	if who in GameState.diggers:
		var off := MinigameSettings.mode() == MinigameSettings.Mode.OFF
		var grade: int = GameState.diggers[who]
		if off:
			grade = maxi(1, grade)
		card.text = "Digger   %s   %s" % [BuiltWheels.GRADES[grade], WIDTHS[grade]]
		if off:
			card.key = "How to dig"
		else:
			if grade < 3:
				card.text += "\nNext: %s   %s" % [BuiltWheels.GRADES[grade + 1], WIDTHS[grade + 1]]
			card.merge({"id": "pins", "key": "Calibrate bucket pins", "action": &"calibrate_digger",
				"reply": "That's a snug fit, Doc. I can put the big wrench away."}, true)
	elif total == 4:
		card.merge({"id": DIGGER, "key": "Build it", "action": &"build_digger", "args": [],
			"reply": "She's on, Doc. Mind where you park those teeth."}, true)
	else:
		card.text += "\nI've got the sockets, Doc. You bring the teeth."
	entries.append(card)
	_parts(entries, who, DIGGER, found)
	draw_list(entries, greeting)
	var scoop: Control = rows.get_child(index)
	if not scoop.has_node("Bucket"):
		var picture := DiggerDrawing.new()
		picture.name = "Bucket"
		scoop.add_child(picture)
		scoop.move_child(picture, 1)
		for i: int in range(index, entries.size()):
			(rows.get_child(i).get_child(0) as ColorRect).color = ScopeTheme.TEAL
	var row: Control = rows.get_child(0)
	if not row.has_node("Drawing"):
		var drawing := BoardDrawing.new()
		drawing.name = "Drawing"
		for part: Dictionary in BuiltWheels.RIDES[BuiltWheels.TRAIL].parts:
			drawing.have[part.id] = trail_have.get(part.id, 0) == part.count
		row.add_child(drawing)
		row.move_child(drawing, 1)
		if _assemble and not trail_pair.is_empty() and not GameSettings.reduced_effects():
			drawing.hop()
	if not trail_pair.is_empty():
		_assemble = false


## What a grade is worth: range, or top speed for the ride with no battery.
func _reward(ride: Dictionary, grade: int) -> String:
	return "%s m/s" % SP811.number(ride.tops[grade], 1) if ride.has("tops") else "%s m" % SP811.integer(ride.ranges[grade])


func _parts(entries: Array[Dictionary], who: String, kind: String, have: Dictionary) -> void:
	for part: Dictionary in BuiltWheels.plan(kind).parts:
		var n: int = have[part.id]
		var mark: String = "Got it" if n == part.count else "%d of %d" % [n, part.count]
		var words: String = "%s    %s" % [part.name, mark]
		if n < part.count:
			words += "\n" + BuiltWheels.hint(GameState, who, part)
		entries.append({"id": part.id, "text": words})


class DiggerDrawing extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(112, 80)
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_set_transform(size / 2.0)
		var ink := PaperPanel.INK
		# From the side: an arm on the left, an open scoop with teeth on the right.
		draw_arc(Vector2(-22, -17), 17, PI, TAU, 20, ink, 5, true)
		var scoop := PackedVector2Array()
		for i: int in 17:
			scoop.append(Vector2(22, 2) + Vector2.from_angle(deg_to_rad(255.0 - i * 14.0)) * 25.0)
		for row: Array in [[ink, 13], [PaperPanel.PAPER, 7]]:
			for tooth: Vector2 in [Vector2(35, 25), Vector2(46, 15)]:
				draw_line(tooth - Vector2(5, 3), tooth, row[0], row[1], true)
				draw_circle(tooth, row[1] / 2.0, row[0])
		draw_colored_polygon(scoop, ScopeTheme.TERRA)
		draw_polyline(scoop, ink, 4, true)
		draw_line(scoop[0], scoop[-1], ink, 10, true)
		draw_line(scoop[0], scoop[-1], ScopeTheme.AMBER, 5, true)
		var bend := PackedVector2Array([Vector2(-46, 14), Vector2(-38, -4), Vector2(-22, -13), Vector2(-4, -10), Vector2(10, 3)])
		for row: Array in [[ink, 15], [ScopeTheme.AMBER, 9]]:
			draw_polyline(bend, row[0], row[1], true)
			for joint: Vector2 in bend:
				draw_circle(joint, row[1] / 2.0, row[0])
		for pin: Vector2 in [bend[0], bend[-1]]:
			draw_circle(pin, 8, ink)
			draw_circle(pin, 4, PaperPanel.PAPER)


class BoardDrawing extends Control:
	var have: Dictionary = {}
	var gap: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(154, 80)
		mouse_filter = MOUSE_FILTER_IGNORE

	func hop() -> void:
		var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_method(func(value: float) -> void:
			gap = value
			queue_redraw(), 14.0, 0.0, 0.48)

	func _draw() -> void:
		draw_set_transform(size / 2.0)
		var paper: Color = PaperPanel.PAPER
		var ink: Color = PaperPanel.INK
		var deck: Color = ScopeTheme.TERRA if have.deck else paper
		var motor: Color = ScopeTheme.TEAL if have.motor else paper
		var tire: Color = ink if have.tires else paper
		var gem: Color = ScopeTheme.TEAL if have.crystal else paper
		var y: float = -8 - gap
		for width: int in [15, 10]:
			draw_polyline(PackedVector2Array([Vector2(-60, y - 7), Vector2(-46, y), Vector2(46, y), Vector2(60, y - 7)]),
				ink if width == 15 else deck, width, true)
		draw_style_box(ScopeTheme.box(motor, ink, 3, 9), Rect2(-31, y + 6 + gap, 62, 21))
		for side: int in [-1, 1]:
			var center := Vector2(side * (43 + gap), 12 + gap * 0.5)
			draw_circle(center, 18, ink)
			draw_circle(center, 15, tire)
			draw_circle(center, 10, ScopeTheme.AMBER if tire == ink else NotebookSticker.PENCIL)
			draw_circle(center, 6, ink)
			draw_circle(center, 3, paper)
		for r: int in [12, 8]:
			draw_colored_polygon(PackedVector2Array([Vector2(0, y - 8 - r), Vector2(r, y - 8),
				Vector2(0, y - 8 + r), Vector2(-r, y - 8)]), ink if r == 12 else gem)


func refresh() -> void:
	if page == WORKBENCH:
		_workbench()
		return
	wallet.show()
	wallet.text = "You have %s CR and %s ore" % [SP811.integer(GameState.credits), SP811.integer(GameState.crystal_ore)]
	if page == WHEELS:
		if not FirstWheels.owns(GameState.rides, GameState.local_player_id, FirstWheels.BOARD):
			_wheels()
			return
		page = 0
		armed = ""
		message.grab_focus()
		scroll.scroll_vertical = 0
	var catalog: Array[String] = []
	if GameState.tier1_unlocked:
		for id: String in GameState.bram_catalog():
			if not GameState.owned_standards.has(id):
				catalog.append(id)
	if page > 0 and (page - 1) * 5 >= catalog.size():
		page = ceili(catalog.size() / 5.0)
		armed = ""
	sheet.title.text = "Bram's stall" if page == 0 else "Standards"
	talk.visible = page == 0
	back.visible = page > 0
	tools.visible = catalog.size() > page * 5
	tools.text = "Standards" if page == 0 else "More tools"
	var entries: Array[Dictionary] = []
	if page == 0:
		_goods(entries)
	else:
		for id: String in catalog.slice((page - 1) * 5, page * 5):
			var price: String = GameState.standard_price_text(id, GameState.local_player_id)
			var why: String = GameState.standard_purchase_problem(id, GameState.local_player_id)
			if why.begins_with("Costs "):
				why = "Short on credits or ore."
			entries.append({"id": id, "text": GameState.get_sensor(id).short_name + "   " + price,
				"why": why, "price": price, "action": &"buy_standard", "args": [id], "key": "BUY",
				"reply": "It's yours, Doc. The certificate's in the crate."})
	var greeting: String = "What needs fixing, Doc?"
	for entry: Dictionary in entries:
		if entry.id == armed:
			if entry.price != _price or entry.why != "":
				armed = ""
			else:
				greeting = "Buy %s? Press again, Doc." % entry.text
				entry.key = "CONFIRM"
	draw_list(entries, greeting)
	if armed != "" and not busy:
		message.text = greeting


func _goods(entries: Array[Dictionary]) -> void:
	var park: String = "" if GameState.bram_rover_parked(GameState.local_player_id) else GameState.BRAM_PARK
	# What is in the bin comes first: a driver who stops here has most often come to sell to Lin.
	if not GameState.harvest_bin.is_empty():
		entries.append({"id": "sell", "text": "Sell your harvest to Lin   %s CR" % SP811.integer(GameState.harvest_bin_value(GameState.local_player_id)),
			"why": park if park != "" else SellKey.seat_problem(),
			"key": "SELL", "action": &"sell_harvest_to_lin", "reply": "Lin's got your harvest, Doc. The credits are yours."})
	if not RoverFuel.holding(GameState.fuel_can_in_hand(GameState.local_player_id)):
		var can_cr: int = GameState.fuel_can_price(GameState.local_player_id)
		var why: String = GameState.free_can_problem(GameState.local_player_id) if GameState.credits < RoverFuel.CAN_PRICE_CR else ""
		var cost: String = "%s CR" % SP811.integer(can_cr) if can_cr > 0 else "Free"
		entries.append({"id": "can", "text": "Fuel can   " + cost, "why": why,
			"key": "BUY" if can_cr > 0 else "TAKE", "action": &"buy_fuel_can", "args": [can_cr],
			"reply": "Here's your can, Doc. Cap's on tight."})
	if GameState.wheels_due():
		entries.append({"id": "nuts", "text": "Wheel nuts   Free", "why": park,
			"key": "TIGHTEN", "action": &"service_wheels", "reply": "Five clicks, Doc. All snug."})
	if park == "":
		_rover_goods(entries, park)

	var who: String = GameState.local_player_id
	var bench_label: String = "Workbench   Rides and digger" if FirstWheels.owns(GameState.rides, who, BuiltWheels.TRAIL) else "Workbench   Trail board and digger"
	entries.append({"id": "bench", "text": bench_label, "key": "LOOK"})
	if not FirstWheels.owns(GameState.rides, who, FirstWheels.BOARD):
		entries.append({"id": "deck", "text": "The wobbly deck", "key": "LOOK"})
	if not FirstWheels.owns(GameState.rides, who, FirstWheels.SCOOTER):
		var cost := "%d CR" % FirstWheels.PRICE_CR
		entries.append({"id": "scooter", "text": "Kick scooter   " + cost, "price": cost,
			"why": FirstWheels.scooter_problem(GameState.rides, who, GameState.skill_level("driving", who), GameState.credits),
			"key": "BUY", "action": &"buy_scooter", "reply": "Both grips are on tight, Doc. Take it for a spin."})
	elif not FirstWheels.owns(GameState.rides, who, FirstWheels.ELECTRIC):
		var cost := "%d CR" % FirstWheels.ELECTRIC_CR
		entries.append({"id": FirstWheels.ELECTRIC, "text": "Electric scooter   " + cost, "price": cost,
			"why": FirstWheels.electric_problem(GameState.rides, who, GameState.skill_level("driving", who), GameState.credits),
			"key": "BUY", "action": &"buy_electric_scooter", "reply": "Battery's full, Doc. She sips from the wall every night."})
	elif not GameState.carts.has(who):
		var cost := "%d CR" % GolfCart.PRICE
		entries.append({"id": "cart", "text": "Golf cart for two   " + cost, "price": cost,
			"why": GolfCart.problem(GameState, who), "key": "BUY", "action": &"buy_cart",
			"reply": "Parked beside the bay, Doc. Bring a friend."})
	# Nobody on foot can use these, so they come last then.
	if park != "":
		_rover_goods(entries, park)


## What Bram fits to the rover itself.
func _rover_goods(entries: Array[Dictionary], park: String) -> void:
	var ore: int = GameState.treads_ore_cost()
	if not GameState.has_wide_treads:
		entries.append({"id": "treads", "text": "Wide treads   %d crystal ore" % ore,
			"why": park if park != "" or GameState.crystal_ore >= ore else "Bring more crystal ore.",
			"key": "TRADE", "action": &"buy_wide_treads", "reply": "There, Doc. Those tracks are wide enough to plant in."})
	if not GameState.has_ice_studs:
		var price: String = "%s CR" % SP811.integer(IceSlick.STUD_COST_CREDITS)
		entries.append({"id": "studs", "text": "Ice studs   " + price, "price": price,
			"why": park if park != "" else IceSlick.studs_problem(false, GameState.credits),
			"key": "BUY", "action": &"buy_ice_studs", "reply": "They're on, Doc. Let the ice try that again."})


func choose(entry: Dictionary) -> void:
	if entry.id == "scoop":
		hint = "%s digs. %s fills. Stop first." % [Controls.prompt(&"rover_dig"), Controls.prompt(&"rover_fill")]
		if GameState.local_player_id not in GameState.diggers:
			for part: Dictionary in BuiltWheels.TOOLS[DIGGER].parts:
				if entry.have[part.id] < part.count:
					hint = part.name + ": " + part.hint
					break
		refresh()
		return
	if entry.id == "bench":
		page = WORKBENCH
		armed = ""
		hint = ""
		turn()
		return
	if entry.id == "deck":
		page = WHEELS
		armed = ""
		hint = _wheel_hint
		turn()
		return
	if entry.has("price"):
		var price: String = entry.price
		if entry.action == &"buy_standard":
			price = GameState.standard_price_text(entry.id, GameState.local_player_id)
		if armed != entry.id or price != _price:
			armed = entry.id if price == entry.price else ""
			_price = price
			refresh()
			return
	armed = ""
	submit(entry)


func send(entry: Dictionary) -> String:
	if entry.action == &"build_digger":
		return await FarmCommands.request(&"build_digger", [])
	if entry.action == &"calibrate_digger":
		var ticket := visit
		if MinigameSettings.mode() == MinigameSettings.Mode.OFF or not calibrate_pins.is_valid():
			return PINS_WAIT
		var result: Array = await calibrate_pins.call()
		if ticket != visit or result.is_empty() or result[0] < 0:
			return PINS_WAIT
		if BuiltWheels.GRADES.find(MinigameScore.grade_name(result[0])) <= GameState.diggers[GameState.local_player_id]:
			entry.reply = "Best grade kept."
		return await FarmCommands.request(&"calibrate_digger", result)
	if entry.action == &"build_ride":
		_assemble = true
		return await FarmCommands.request(&"build_ride", entry.args)
	if entry.action == &"calibrate_ride":
		if MinigameSettings.mode() == MinigameSettings.Mode.OFF or not calibrate.is_valid():
			return RIDES_FINE
		var kind: String = entry.args[0]
		var round_result: Array = await calibrate.call(kind)
		if round_result.is_empty() or round_result[0] < 0:
			return RIDES_FINE
		var grade: int = GameState.built_rides[GameState.local_player_id][kind][0]
		if BuiltWheels.GRADES.find(MinigameScore.grade_name(round_result[0])) <= grade:
			entry.reply = "Kept the best one, Doc. No sense going backwards."
		return await FarmCommands.request(&"calibrate_ride", entry.args + round_result)
	if entry.action == &"sell_harvest_to_lin":
		var refusal: String = FarmCommands.local_refusal(&"sell_harvest_to_lin") if FarmCommands.guest else ""
		if await FarmCommands.request(&"sell_harvest_to_lin") > 0:
			return ""
		if refusal == "":
			refusal = FarmCommands.reach_reason(GameState.local_player_id, &"sell_harvest_to_lin", [])
		return FarmCommands.nothing_sold_text(refusal, GameState.local_player_id)
	if entry.action == &"check_board_wheel":
		return await FarmCommands.request(&"check_board_wheel", entry.args)
	if entry.action == &"buy_scooter":
		return await FarmCommands.request(&"buy_scooter", [])
	if entry.action == &"buy_cart":
		return await FarmCommands.request(&"buy_cart", [])
	if entry.action == &"buy_electric_scooter":
		return await FarmCommands.request(&"buy_electric_scooter", [])
	if entry.action == &"service_wheels" and service.is_valid():
		return await service.call()
	return await super(entry)
