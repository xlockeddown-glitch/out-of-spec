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
	return not CoopWalkers.is_riding(GameState.local_player_id) and GameState.fuel_at_bram_bay(GameState.local_player_id)


func close() -> void:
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
	for id: String in _unknown.keys():
		if (id == FirstWheels.ELECTRIC and FirstWheels.owns(GameState.rides, GameState.local_player_id, id)) or (id == "cart" and GameState.carts.has(GameState.local_player_id)):
			_uncertain.erase(id)
			_unknown.erase(id)
			if hint in [FarmCommands.MAYBE_DONE_TEXT, ZonePresence.NO_ANSWER]:
				hint = ""
		elif id.begins_with("wheel") or id in ["cart", FirstWheels.SCOOTER, FirstWheels.ELECTRIC]:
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


func refresh() -> void:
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
	if not RoverFuel.holding(GameState.fuel_can_in_hand(GameState.local_player_id)):
		var free_can: bool = GameState.credits < RoverFuel.CAN_PRICE_CR
		var why: String = GameState.free_can_problem(GameState.local_player_id) if free_can else ""
		var cost: String = "Free" if free_can and why == "" else "%s CR" % SP811.integer(RoverFuel.CAN_PRICE_CR)
		entries.append({"id": "can", "text": "Fuel can   " + cost, "why": why,
			"key": "TAKE" if cost == "Free" else "BUY", "action": &"buy_fuel_can",
			"reply": "Here's your can, Doc. Cap's on tight."})
	if GameState.wheels_due():
		entries.append({"id": "nuts", "text": "Wheel nuts   Free", "why": park,
			"key": "TIGHTEN", "action": &"service_wheels", "reply": "Five clicks, Doc. All snug."})

	var who: String = GameState.local_player_id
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


func choose(entry: Dictionary) -> void:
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
