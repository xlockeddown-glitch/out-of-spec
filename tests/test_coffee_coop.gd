extends "res://tests/coop_farm.gd"
## The Ice Point over a real connection (slice 425): the host decides, guests ask.

const HOST_ID: String = GameState.HOST_PLAYER_ID


## The host's truck parked at a serving stop, and these players at its hatch.
func _park(farm: GameStateScript, who: Array[String]) -> void:
	var stop: Dictionary = CoffeeTruck.stop("works_yard")
	farm.coffee_truck = { "s": float(stop["s"]), "held": 0.0, "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
	var hatch: Vector2 = farm.coffee_truck_pose()["hatch"]
	for one: String in who:
		_walk(one, hatch)


func _pour_for(farm: GameStateScript, ticket: Dictionary) -> String:
	return CoffeeOrders.pour_text(CoffeeOrders.seller_pour(CoffeeOrders.order(farm.world_seed, int(ticket["day"]), int(ticket["number"]))))


## A pour exactly on the lines (what a good player makes).
func _exact(farm: GameStateScript, ticket: Dictionary) -> String:
	var poured: Array = []
	for step: Dictionary in CoffeeOrders.order(farm.world_seed, int(ticket["day"]), int(ticket["number"]))["steps"]:
		poured.append(float(step["to_ml"]))
	return CoffeeOrders.pour_text(poured)


## Lets the host wait out the shortest serve time for this ticket.
func _hurry(farm: GameStateScript, ticket: Dictionary) -> void:
	if farm._coffee_tickets.has(int(ticket["number"])):
		farm._coffee_tickets[int(ticket["number"])]["taken_ms"] -= 10000


func _book_shared(farm: GameStateScript, copy: GameStateScript) -> bool:
	_now += 1000000
	_host_sync.tick(_now)
	return _both(func() -> bool: return copy.coffee_book == farm.coffee_book)


func test_a_guest_takes_and_serves_an_order_and_the_host_pays_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var gid: String = copy.local_player_id
		_park(farm, [gid])
		var ticket: Variant = _ask(guest, &"coffee_take_order")
		if not (ticket is Dictionary) or not ticket.get("ok", false):
			return "The guest should get a ticket: %s" % [ticket]
		_hurry(farm, ticket)
		var before: int = farm.credits
		var served: Variant = _ask(guest, &"coffee_serve", [int(ticket["number"]), int(ticket["day"]), _exact(farm, ticket)])
		if not (served is Dictionary) or not served.get("ok", false) or not served.get("in_spec", false):
			return "A good pour should be served in spec: %s" % [served]
		if farm.credits != before + CoffeeOrders.best_pay():
			return "The host should pay the best: %d to %d" % [before, farm.credits]
		var again: Variant = _ask(guest, &"coffee_serve", [int(ticket["number"]), int(ticket["day"]), _exact(farm, ticket)])
		if (again is Dictionary and again.get("ok", false)) or farm.credits != before + CoffeeOrders.best_pay():
			return "A second serve should not pay: %s" % [again]
		if not _book_shared(farm, copy) or int(farm.coffee_book["served"].get(gid, 0)) != 1:
			return "The guest should see the book with one order served."
		FarmCommands.guest = true
		var local: Dictionary = copy.coffee_take_order(gid)
		FarmCommands.guest = false
		if local.ok:
			return "A guest's own call should refuse: only the host decides."
		return ""
	)


func test_a_guest_who_drops_mid_order_blocks_nobody_and_the_truck_is_not_held() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_park(farm, [gid, HOST_ID])
		# As the game wires it (CoopScenes.start).
		_host_end.player_left.connect(farm.forget_place)
		var ticket: Variant = _ask(guest, &"coffee_take_order")
		if not (ticket is Dictionary) or not ticket.get("ok", false) or not farm.coffee_order_open():
			return "The guest's ticket should be open."
		guest.leave()
		_stopped.clear()
		if not _both(func() -> bool: return not farm.coffee_order_open()):
			return "The guest's ticket should go with them."
		var mine: Dictionary = farm.coffee_take_order(HOST_ID)
		if not mine.ok:
			return "The host should still work: %s" % [mine]
		_hurry(farm, mine)
		var paid: Dictionary = farm.coffee_serve(int(mine["number"]), int(mine["day"]), _exact(farm, mine), HOST_ID)
		if not paid.ok:
			return "The host's order should be served: %s" % [paid]
		var late: Dictionary = farm.coffee_serve(int(ticket["number"]), int(ticket["day"]), _pour_for(farm, ticket), gid)
		if late.ok:
			return "A guest who left should not be paid after."
		return ""
	)


func test_a_guest_who_goes_quiet_holds_the_truck_only_for_the_tickets_time() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_park(farm, [gid])
		var ticket: Variant = _ask(guest, &"coffee_take_order")
		if not (ticket is Dictionary) or not ticket.get("ok", false) or not farm.coffee_order_open():
			return "The guest's ticket should be open."
		farm._coffee_tickets[int(ticket["number"])]["until_ms"] = Time.get_ticks_msec() - 1
		if farm.coffee_order_open():
			return "A ticket past its time should not hold the truck."
		var late: Variant = _ask(guest, &"coffee_serve", [int(ticket["number"]), int(ticket["day"]), _exact(farm, ticket)])
		if late is Dictionary and late.get("ok", false):
			return "A ticket past its time should not pay."
		return ""
	)


func test_two_players_work_at_once_and_each_is_paid_for_their_own() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_park(farm, [gid, HOST_ID])
		var theirs: Variant = _ask(guest, &"coffee_take_order")
		var mine: Dictionary = farm.coffee_take_order(HOST_ID)
		if not (theirs is Dictionary) or not theirs.get("ok", false) or not mine.ok or int(theirs["number"]) == int(mine["number"]):
			return "Both players should hold their own ticket: %s %s" % [theirs, mine]
		_hurry(farm, theirs)
		_hurry(farm, mine)
		# The host cannot hand in the guest's number, nor the guest the host's.
		if farm.coffee_serve(int(theirs["number"]), int(theirs["day"]), _exact(farm, theirs), HOST_ID).ok:
			return "A ticket belongs to the player who took it."
		var steal: Variant = _ask(guest, &"coffee_serve", [int(mine["number"]), int(mine["day"]), _exact(farm, mine)])
		if steal is Dictionary and steal.get("ok", false):
			return "The guest should not serve the host's ticket."
		var before: int = farm.credits
		var one: Variant = _ask(guest, &"coffee_serve", [int(theirs["number"]), int(theirs["day"]), _exact(farm, theirs)])
		var two: Dictionary = farm.coffee_serve(int(mine["number"]), int(mine["day"]), _exact(farm, mine), HOST_ID)
		if not (one is Dictionary) or not one.get("ok", false) or not two.ok or farm.credits != before + 2 * CoffeeOrders.best_pay():
			return "Each order should pay once: %s %s" % [one, two]
		return ""
	)


func test_a_late_joiner_sees_the_same_book() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_park(farm, [gid, HOST_ID])
		var mine: Dictionary = farm.coffee_take_order(HOST_ID)
		_hurry(farm, mine)
		if not farm.coffee_serve(int(mine["number"]), int(mine["day"]), _exact(farm, mine), HOST_ID).ok:
			return "Could not serve to fill the book."
		var late: Node = _join()
		if late == null:
			return "The late guest got no farm."
		var copy: GameStateScript = late.commands.state
		if copy.coffee_book != farm.coffee_book or copy.coffee_book.is_empty():
			return "The late guest should see the same book: %s vs %s" % [copy.coffee_book, farm.coffee_book]
		var ticket: Variant = _ask(late, &"coffee_take_order")
		if ticket is Dictionary and ticket.get("ok", false) and int(ticket["number"]) <= int(mine["number"]):
			return "A late joiner must not get a number already used."
		return ""
	)


func test_buying_takes_the_price_on_the_host_and_the_buff_is_the_buyers_own() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		MealBuffs.clear()
		_park(farm, [gid, HOST_ID])
		farm.credits = CoffeeOrders.iced_price() - 1
		var poor: Variant = _ask(guest, &"coffee_buy")
		if str(poor) == "" or farm.credits != CoffeeOrders.iced_price() - 1:
			return "Too few credits should buy nothing: %s" % [poor]
		farm.credits = CoffeeOrders.iced_price() + 3
		var sold: Variant = _ask(guest, &"coffee_buy")
		if str(sold) != "" or farm.credits != 3:
			return "A sale should answer empty and take the price: %s, %d" % [sold, farm.credits]
		# The host answers only; each player's own machine adds their buff.
		if MealBuffs.remaining(HOST_ID, MealBuffs.MOVE_SPEED) > 0.0 or MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED) > 0.0:
			return "The host's answer should apply no buff by itself."
		if CoffeeTruckUI.sold(poor, gid) or MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED) > 0.0:
			return "A refused buy should give no boost."
		if not CoffeeTruckUI.sold(sold, gid):
			return "The buyer's screen should take the host's answer as a sale."
		var buyer: float = MealBuffs.remaining(gid, MealBuffs.MOVE_SPEED)
		var host: float = MealBuffs.remaining(HOST_ID, MealBuffs.MOVE_SPEED)
		MealBuffs.clear()
		return "" if buyer > 0.0 and host == 0.0 else "The buff should be the buyer's alone."
	)


func test_a_coffee_paid_after_timeout_still_boosts_the_buyer_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_park(farm, [who])
		farm.credits = CoffeeOrders.iced_price() + 3
		var peer: Node = guest.commands.walkers
		peer._on_told(farm.walkers_node.out)
		peer.coffee_order_visit = peer.coffee_visit
		var saved := MealBuffs._active
		MealBuffs._active = {}
		guest.answer_timeout_ms = -1
		var got := _request(guest, &"coffee_buy")
		var number: int = guest._last_number
		guest.poll()
		var waited := got == [FarmCommands.MAYBE_DONE_TEXT] and MealBuffs._active.is_empty()
		var paid := _both(func() -> bool: return MealBuffs.remaining(who, MealBuffs.MOVE_SPEED) > 0)
		var alone := MealBuffs.remaining(HOST_ID, MealBuffs.MOVE_SPEED) == 0
		peer.coffee_ready(who)
		var sipping := _both(func() -> bool: return farm.walkers_node.sips_started(who) >= 0)
		MealBuffs.clear()
		guest._guest_read(var_to_bytes([SessionScript.ANSWER, number, ""]))
		var once := MealBuffs._active.is_empty()
		MealBuffs._active = saved
		return "" if waited and paid and alone and sipping and once and farm.credits == 3 else "The late sale should give just the buyer one boost.")


func test_a_closed_truck_answers_a_guest_with_a_line() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var gid: String = (guest.commands.state as GameStateScript).local_player_id
		_park(farm, [gid])
		var stop: Dictionary = CoffeeTruck.stop("works_yard")
		farm.coffee_truck["s"] = float(stop["s"]) + 40.0
		var got: Variant = _ask(guest, &"coffee_take_order")
		if got is Dictionary and got.get("ok", false):
			return "A driving truck should not take orders."
		if str(got.get("reason", got)) == "":
			return "A refusal should say why."
		return ""
	)


func test_hatch_sales_use_the_senders_stock_and_live_truck() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		_park(farm, [who, HOST_ID])
		for player: String in [who, HOST_ID]:
			farm.dishes_held[player] = {"fish_fry": 2}
			for i: int in 2:
				Fishing.record_catch(farm, player, {"species": "tilapia", "stars": 3, "length_cm": 22, "weight_kg": 1})
		_same(guest)
		if not _both(func() -> bool: return copy.fish_bags == farm.fish_bags and copy.dishes_held == farm.dishes_held):
			return "Missing starting stock."
		for thing: String in ["dish:fish_fry", "fish:tilapia"]:
			var args := ["truck", thing, 2, 0, GameClock.get_day_index()]
			var pending := _request(guest, &"sell_to_buyer", args)
			var own: Dictionary = farm.callv("sell_to_buyer", args + [HOST_ID])
			if not _both(func() -> bool: return not pending.is_empty()) or not own.ok or not pending[0].ok or own.credits != pending[0].credits:
				return "Two sellers did not get their own first price."
			for i: int in 2:
				Fishing.apply_sale(copy, who, pending[0])
			if copy.dishes_held[who] != farm.dishes_held[who] or copy.fish_bags[who] != farm.fish_bags[who]:
				return "A guest applied a sale twice."
			var before: int = farm.credits
			if _works(guest, &"sell_to_buyer", args) == "" or farm.credits != before:
				return "Duplicate sale paid."
		farm.coffee_truck.s += 40.0
		var late: Variant = _ask(guest, &"sell_to_buyer", ["truck", "fish:tilapia", 1, 1, GameClock.get_day_index()])
		return "" if late is Dictionary and not late.ok and late.reason != "" and Fishing.basket_count(farm, who) == 1 else "Sold after Maple left."
	)
