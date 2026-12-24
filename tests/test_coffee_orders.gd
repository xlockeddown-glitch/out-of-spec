extends RefCounted
## The Ice Point's orders, pay, limits and hatch rules (slice 425), on one machine.

const First: GDScript = preload("res://tests/test_barrel_case.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const CHEAPEST_JOB: int = 100  # [PLACEHOLDER] the cheapest paid job in data/economy.json
var _first: First = First.new()


## The truck parked at a stop that serves, and `who` standing at its hatch.
func _open(farm: Node, walkers: Node, who: Array[String] = [HOST], stop_id: String = "works_yard") -> void:
	var stop: Dictionary = CoffeeTruck.stop(stop_id)
	farm.coffee_truck = { "s": float(stop["s"]), "held": 0.0, "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }
	var hatch: Vector2 = farm.coffee_truck_pose()["hatch"]
	for one: String in who:
		walkers.stand(one, Vector3(hatch.x, 0.0, hatch.y))


## The truck between stops, driving.
func _drive(farm: Node) -> void:
	var stop: Dictionary = CoffeeTruck.stop("works_yard")
	farm.coffee_truck = { "s": float(stop["s"]) + 40.0, "held": 0.0, "yaw": float(stop["yaw"]), "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0 }


## Takes an order and hands it in at once, as a player who poured well.
func _fill(farm: Node, who: String = HOST, exact: bool = true) -> Dictionary:
	var ticket: Dictionary = farm.coffee_take_order(who)
	if not ticket.get("ok", false):
		return ticket
	return _hand_in(farm, ticket, who, exact)


func _hand_in(farm: Node, ticket: Dictionary, who: String, exact: bool = true) -> Dictionary:
	var order: Dictionary = CoffeeOrders.order(farm.world_seed, int(ticket["day"]), int(ticket["number"]))
	var poured: Array = []
	for step: Dictionary in order["steps"]:
		poured.append(float(step["to_ml"]) + (0.0 if exact else float(CoffeeOrders.cup_ml())))
	farm._coffee_tickets[int(ticket["number"])]["taken_ms"] -= 10000
	var served: Dictionary = farm.coffee_serve(int(ticket["number"]), int(ticket["day"]), CoffeeOrders.pour_text(poured), who)
	served["number"] = int(ticket["number"])
	return served


func test_orders_are_the_same_everywhere_and_always_pourable() -> String:
	var seen: Dictionary = {}
	var drinks: Dictionary = {}
	for day: int in range(1, 6):
		for number: int in range(1, 41):
			var one: Dictionary = CoffeeOrders.order(385, day, number)
			if one.is_empty() or one != CoffeeOrders.order(385, day, number):
				return "Order %d of day %d should be the same each time." % [number, day]
			var last: float = 0.0
			for step: Dictionary in one["steps"]:
				if float(step["to_ml"]) <= last or float(step["to_ml"]) > float(CoffeeOrders.cup_ml()):
					return "Every line should rise and fit the cup: %s" % [one]
				last = float(step["to_ml"])
			if not CoffeeOrders.poured_ok(one, CoffeeOrders.seller_pour(one)):
				return "Maple's own pour should be a legal pour."
			seen[one["customer_id"]] = true
			drinks[one["drink"]] = true
			for key: String in ["line", "thanks", "shrug"]:
				if str(one[key]) == "":
					return "A customer should always have something to say (%s)." % key
	if seen.size() < 8:
		return "Expected at least eight different customers, got %d." % seen.size()
	if drinks.size() < 4:
		return "Expected a mix of drinks."
	if CoffeeOrders.order(385, 1, 1) == CoffeeOrders.order(386, 1, 1) and CoffeeOrders.order(385, 2, 2) == CoffeeOrders.order(386, 2, 2):
		return "A different farm should get different orders."
	return ""


func test_grade_at_just_inside_and_just_outside_the_tolerance() -> String:
	var one: Dictionary = CoffeeOrders.order(385, 1, 1)
	var tol: float = float(CoffeeOrders.tolerance_ml())
	var base: Array = []
	for step: Dictionary in one["steps"]:
		base.append(float(step["to_ml"]))
	var cases: Array = [[0.0, true, true], [tol - 0.5, true, true], [tol, true, true], [tol + 0.5, false, true],
			[tol * 2.0, false, true], [tol * 2.0 + 0.5, false, false], [-tol - 3.0, false, true]]
	for case: Array in cases:
		var poured: Array = base.duplicate()
		poured[0] = maxf(float(base[0]) + float(case[0]), 0.0)
		for i: int in range(1, poured.size()):
			poured[i] = maxf(float(poured[i]), float(poured[i - 1]))
		var got: Dictionary = CoffeeOrders.grade(one, poured)
		if got["in_spec"] != case[1] or got["close"] != case[2]:
			return "A miss of %s mL: expected in_spec %s, close %s, got %s." % [case[0], case[1], case[2], got]
	return ""


func test_pay_is_never_below_base_and_a_day_stays_under_the_cheapest_job() -> String:
	var one: Dictionary = CoffeeOrders.order(385, 1, 3)
	var exact: Array = []
	for step: Dictionary in one["steps"]:
		exact.append(float(step["to_ml"]))
	var wild: Array = []
	for i: int in exact.size():
		wild.append(float(CoffeeOrders.cup_ml()))
	var tips: Array = [CoffeeOrders.pay(one, exact), CoffeeOrders.pay(one, wild)]
	if int(tips[0]["pay"]) != CoffeeOrders.best_pay() or int(tips[1]["pay"]) != CoffeeOrders.base_cr():
		return "Perfect pays the best, a ruined cup pays the base: %s" % [tips]
	if int(tips[0]["tip"]) <= 0 or bool(tips[0]["in_spec"]) != true or int(tips[1]["tip"]) != 0:
		return "Only an in-spec cup gets the tip."
	if CoffeeOrders.base_cr() <= 0 or int(tips[1]["pay"]) < CoffeeOrders.base_cr():
		return "Pay should never go below the base."
	if CoffeeOrders.best_pay() * CoffeeOrders.per_farm_day() >= CHEAPEST_JOB:
		return "A whole farm's day of perfect cups should stay under the cheapest job."
	if CoffeeOrders.best_pay() * CoffeeOrders.per_player_day() >= CHEAPEST_JOB:
		return "A player's day should stay under the cheapest job."
	return ""


func test_bad_poured_values_pay_nothing_and_burn_the_ticket() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_open(farm, walkers)
		var bad: Array[String] = ["", "1.0", "nan,nan,nan", "-5,10,20", "99999,99999,99999", "a,b,c", "300,100,50", ",,", "inf,inf,inf", "1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25"]
		for poured: String in bad:
			var before: int = farm.credits
			var ticket: Dictionary = farm.coffee_take_order(HOST)
			if not ticket.ok:
				return "Should get a ticket for %s: %s" % [poured, ticket]
			farm._coffee_tickets[int(ticket.number)]["taken_ms"] -= 10000
			var got: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, HOST)
			if got.ok or farm.credits != before:
				return "A pour of %s should pay nothing: %s" % [poured, got]
			if not farm._coffee_tickets.is_empty():
				return "A bad pour should still use up the ticket."
		var book: Dictionary = farm.coffee_book
		if farm._coffee_served_all() != 0 or CoffeeOrders.book_problem(book) != "":
			return "Nothing was served, so nothing should be counted."
		return ""
	)


func test_one_order_never_pays_twice() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		CoopSession.players.assign([HOST, "p2"])
		_open(farm, walkers, [HOST, "p2"])
		var ticket: Dictionary = farm.coffee_take_order(HOST)
		var order: Dictionary = CoffeeOrders.order(farm.world_seed, int(ticket.day), int(ticket.number))
		var poured: String = CoffeeOrders.pour_text(CoffeeOrders.seller_pour(order))
		var other: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, "p2")
		if other.ok or farm.credits != 0:
			return "Another player's number should pay nothing: %s" % [other]
		var wrong_day: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day) + 1, poured, HOST)
		if wrong_day.ok or farm.credits != 0:
			return "A made-up day should pay nothing."
		farm._coffee_tickets[int(ticket.number)]["taken_ms"] -= 10000
		var first: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, HOST)
		if not first.ok or farm.credits <= 0:
			return "The owner should be paid once: %s" % [first]
		var paid: int = farm.credits
		var again: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, HOST)
		if again.ok or farm.credits != paid:
			return "A second hand-in should pay nothing."
		# Save and load, then replay the same number.
		var saved: Dictionary = farm.coffee_book.duplicate(true)
		farm._coffee_tickets.clear()
		farm.coffee_book = saved
		var replay: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, HOST)
		if replay.ok or farm.credits != paid:
			return "A replay after a load should pay nothing."
		# A new day: numbers are never reused, and yesterday's number is dead.
		GameClock.elapsed_days += 1.0
		var next_day: Dictionary = farm.coffee_serve(int(ticket.number), int(ticket.day), poured, HOST)
		if next_day.ok or farm.credits != paid:
			return "Yesterday's number should pay nothing."
		var fresh: Dictionary = farm.coffee_take_order(HOST)
		if not fresh.ok or int(fresh.number) <= int(ticket.number):
			return "Numbers should keep rising across days: %s" % [fresh]
		return ""
	)


func test_player_and_farm_limits_and_the_new_day() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		var others: Array[String] = ["p2", "p3", "p4"]
		var everyone: Array[String] = [HOST]
		everyone.append_array(others)
		CoopSession.players.assign(everyone)
		_open(farm, walkers, everyone)
		for i: int in CoffeeOrders.per_player_day():
			if not _fill(farm, HOST).get("ok", false):
				return "Order %d of the player's day should be served." % (i + 1)
		var over: Dictionary = farm.coffee_take_order(HOST)
		if over.ok:
			return "A player's seventh order should be refused."
		var earned: int = farm.credits
		if earned >= CHEAPEST_JOB:
			return "A day's earnings (%d) should stay under the cheapest job." % earned
		var left: int = CoffeeOrders.per_farm_day() - CoffeeOrders.per_player_day()
		var turns: int = 0
		while left > 0 and turns < 40:
			var who: String = others[turns % others.size()]
			turns += 1
			if _fill(farm, who).get("ok", false):
				left -= 1
		if left != 0:
			return "The others should be able to fill the farm's day."
		if farm.coffee_take_order("p2").ok:
			return "The farm's limit should stop everyone."
		if farm.credits >= CHEAPEST_JOB:
			return "A farm's whole day (%d CR) should stay under the cheapest job." % farm.credits
		GameClock.elapsed_days += 1.0
		if not farm.coffee_take_order(HOST).ok:
			return "A new day should bring the limits back."
		return ""
	)


func test_a_ticket_lapses_and_nobody_is_locked() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		CoopSession.players.assign([HOST, "p2"])
		_open(farm, walkers, [HOST, "p2"])
		var mine: Dictionary = farm.coffee_take_order(HOST)
		var theirs: Dictionary = farm.coffee_take_order("p2")
		if not mine.ok or not theirs.ok or int(mine.number) == int(theirs.number):
			return "Two players should each get their own ticket."
		if farm.coffee_take_order(HOST).number != mine.number:
			return "Asking twice should hand back the same ticket."
		if not farm.coffee_order_open():
			return "An open ticket should be open."
		farm._coffee_tickets[int(mine.number)]["until_ms"] = Time.get_ticks_msec() - 1
		var late: Dictionary = farm.coffee_serve(int(mine.number), int(mine.day), CoffeeOrders.pour_text(CoffeeOrders.seller_pour(CoffeeOrders.order(farm.world_seed, int(mine.day), int(mine.number)))), HOST)
		if late.ok:
			return "A lapsed ticket should pay nothing."
		if farm._coffee_tickets.size() != 1:
			return "Only the other player's ticket should remain."
		farm.forget_place("p2")
		if farm.coffee_order_open():
			return "A player who left should hold nothing open."
		return ""
	)


func test_the_hatch_is_closed_when_the_truck_drives_or_is_home_but_a_taken_order_can_finish() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_open(farm, walkers)
		var ticket: Dictionary = farm.coffee_take_order(HOST)
		_drive(farm)
		if farm.coffee_take_order("p2").ok or farm.coffee_buy(HOST) == "":
			return "A driving truck should take no new orders and sell nothing."
		var credits: int = farm.credits
		var done: Dictionary = _hand_in(farm, ticket, HOST)
		if not done.ok or farm.credits <= credits:
			return "An order already taken should still be served after the truck leaves: %s" % [done]
		_open(farm, walkers, [HOST], "home")
		if farm.coffee_take_order(HOST).ok:
			return "The truck at home should be closed."
		_open(farm, walkers)
		walkers.stand(HOST, Vector3(5000.0, 0.0, 5000.0))
		if farm.coffee_take_order(HOST).ok or farm.coffee_buy(HOST) == "":
			return "Too far from the hatch should be refused."
		return ""
	)


func test_only_a_player_on_foot_at_the_hatch_is_served() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_open(farm, walkers)
		var ticket: Dictionary = farm.coffee_take_order(HOST)
		if not ticket.ok:
			return "On foot at the hatch should be served: %s" % [ticket]
		# In a rover, a building or a zone: not out on the farm on foot.
		walkers.out.erase(HOST)
		farm.credits = 500
		var refused: Dictionary = farm.coffee_take_order(HOST)
		if refused.ok or str(refused["reason"]) != CoffeeOrders.say("far"):
			return "A player who is not on foot on the farm should get no order: %s" % [refused]
		if farm.coffee_buy(HOST) != CoffeeOrders.say("far") or farm.credits != 500:
			return "A player who is not on foot on the farm should buy nothing."
		if not _hand_in(farm, ticket, HOST).ok:
			return "The order they took before should still pay."
		return ""
	)


func test_buying_an_iced_coffee() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_open(farm, walkers)
		farm.credits = CoffeeOrders.iced_price() - 1
		var poor: String = farm.coffee_buy(HOST)
		if poor == "" or farm.credits != CoffeeOrders.iced_price() - 1:
			return "Too few credits should buy nothing."
		farm.credits = CoffeeOrders.iced_price() + 2
		if farm.coffee_buy(HOST) != "" or farm.credits != 2:
			return "A sale should take the price: %d" % farm.credits
		return ""
	)


func test_the_book_saves_and_rejects_nonsense() -> String:
	if CoffeeOrders.book_problem({}) != "":
		return "An empty book is a book from before the truck."
	var good: Dictionary = { "day": 3, "next": 9, "served": { "player_1": 2 } }
	if CoffeeOrders.book_problem(good) != "":
		return "A real book should pass: %s" % CoffeeOrders.book_problem(good)
	# A save from a day with a higher limit still loads.
	var many: Dictionary = { "day": 3, "next": 90, "served": { "player_1": CoffeeOrders.per_farm_day() + 5 } }
	if CoffeeOrders.book_problem(many) != "":
		return "A count over today's limit is still a real book: %s" % CoffeeOrders.book_problem(many)
	for bad: Dictionary in [{ "day": -1, "next": 1, "served": {} }, { "day": 1, "next": "x", "served": {} }, { "day": 1, "next": 1, "served": { "a": CoffeeOrders.BOOK_COUNT_MAX + 1 } },
			{ "day": 1, "next": 1, "served": { "a": "no" } }, { "day": 1, "next": 1, "served": [] }]:
		if CoffeeOrders.book_problem(bad) == "":
			return "A bad book should be refused: %s" % [bad]
	if not GameState.SAVED_LATER.has("coffee_book"):
		return "The book should be saved."
	return ""


func test_the_auditor_only_orders_on_inspection_days() -> String:
	var days: Dictionary = {}
	for day: int in range(0, 16):
		for number: int in range(1, 60):
			if CoffeeOrders.order(385, day, number)["customer_id"] == "vance":
				days[day] = true
	if days.is_empty():
		return "The auditor should turn up some time."
	for day: int in days:
		if GameState.next_audit_day(day - 1) != day:
			return "Day %d is no inspection day, so the auditor is not here." % day
	return ""


func test_loading_a_save_keeps_the_day_s_count_and_drops_open_orders() -> String:
	return _first._with_farm(func(farm: Node, walkers: Node) -> String:
		_open(farm, walkers)
		if not _fill(farm).get("ok", false):
			return "The first order should pay."
		var saved: Dictionary = farm.farm_to_dict()
		var open: Dictionary = farm.coffee_take_order(HOST)
		var problem: String = farm.farm_from_dict(saved)
		if problem != "":
			return "The save should load: %s" % problem
		if farm.coffee_order_open():
			return "An order open before the load should be gone."
		_open(farm, walkers)
		if farm.coffee_serve(int(open["number"]), int(open["day"]), "100,300", HOST).get("ok", false):
			return "An order from before the load should not pay."
		var left: int = int(farm.coffee_take_order(HOST).get("left", -1))
		if left != CoffeeOrders.per_player_day() - 2:
			return "The paid order should still count after the load: %d left." % left
		return ""
	)
