extends "res://tests/coop_farm.gd"

signal sale_answer(reply: Dictionary)

const ME := GameState.HOST_PLAYER_ID
const MARKET := preload("res://tests/test_fish_market.gd")


func test_old_basket_keeps_three_hundred_and_sells_down() -> String:
	var helper := MARKET.new()
	var gs := helper._farm()
	var problems: Array[String] = []
	var kinds := Fishing.species_ids().slice(0, 10)
	for id: StringName in kinds:
		for i: int in 30:
			helper._give(gs, ME, id)
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	data.erase("fish_market")
	if gs.farm_from_dict(data) != "" or Fishing.basket_count(gs, ME) != 300:
		problems.append("An old catch was lost.")
	for id: StringName in kinds:
		for fish: Dictionary in Fishing.fish_items(gs, ME, id).slice(1):
			if not gs.sell_fish(id, fish.id, 1, ME).ok:
				problems.append("Could not sell down by phone.")
	if Fishing.basket_count(gs, ME) != 10 or not Fishing.bite(gs, ME, "farm_tank").ok:
		problems.append("Fishing did not reopen.")
	return helper._done(gs, problems)


func test_every_order_of_buyers_reads_the_same_count() -> String:
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		var buyers := ["phone", "rick", "truck", "diner"]
		for a: String in buyers:
			for b: String in buyers:
				for c: String in buyers:
					if a == b or c in [a, b]:
						continue
					var sequence := [a, b, c]
					for last: String in buyers:
						if last not in sequence:
							sequence.append(last)
					gs.fish_market.clear()
					for n: int in 7:
						var buyer: String = sequence[n] if n < 4 else "truck"
						var id := MARKET.new()._give(gs, ME, "canal_chub")
						var value := Fishing.bag_value(gs, ME)
						var deal: Dictionary
						var want: int
						if buyer in ["truck", "diner"]:
							_walk(ME, Fishing.DINER + Vector2.LEFT * 1.5)
							if buyer == "truck":
								var stop := CoffeeTruck.stop("works_yard")
								gs.coffee_truck = {"s": stop.s, "held": 0.0, "yaw": stop.yaw, "clock": 0.0, "hop_from": -1.0, "hop_to": -1.0}
								_walk(ME, gs.coffee_truck_pose().hatch)
							var pct: int = [170, 140, 110, 20, 10, 10, 10][n] if buyer == "truck" else [100, 80, 60, 45][n]
							want = roundi(value * pct / 100.0)
							deal = gs.sell_to_buyer(buyer, "fish:canal_chub", 1, n, GameClock.get_day_index(), ME)
						else:
							_walk(ME, DownstreamCase.RILL_AT if buyer == "rick" else Vector2.ZERO)
							want = Fishing.price("canal_chub", value, n, Fishing.todays_order(gs, ME), buyer == "rick")
							deal = gs.sell_fish("canal_chub", id, 1, ME)
						if not deal.ok or deal.credits != want or Fishing.sold_today(gs, ME).get("canal_chub") != n + 1:
							return "%s at %d paid %s, wanted %d." % [sequence, n, deal, want]
		return ""
	)


func test_guest_plate_survives_rejoining_and_renews_at_dawn() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var order := Fishing.plate(gs, who)
		var kind: String = order.kind
		if kind == Fishing.todays_order(gs, who) or not Fishing.can_be_ordered(gs, who, kind) or order.count not in [3, 4, 5]:
			return "Bad plate."
		var best := MARKET.new()._give(gs, who, kind, 10)
		for i: int in 2 * order.count:
			MARKET.new()._give(gs, who, kind, 1)
		var args := ["diner", "plate:" + kind, 2 * order.count + 1, 0, GameClock.get_day_index()]
		_walk(who, Vector2.ZERO)
		if _works(guest, &"sell_to_buyer", args) == "":
			return "A guest sold from afar."
		_walk(who, Fishing.DINER + Vector2.LEFT * 1.5)
		var paid: Variant = _ask(guest, &"sell_to_buyer", args)
		if not paid is Dictionary or not paid.ok or best in paid.sold or paid.credits != mini(300, roundi(order.count * Fishing.species(kind).value * 1.5)):
			return "Wrong plate sale %s." % [paid]
		if Fishing.sold_today(gs, who).get(kind) != order.count or Fishing.plate(gs, ME).done:
			return "Wrong player's count."
		var back := _session()
		back.profile._key = guest.profile.card().key
		guest.leave()
		_stopped.clear()
		if not _both(func() -> bool: return who not in _host_end.players):
			return "Guest did not leave."
		var sync := _watch(back)
		back.join(LOCAL, _host_end.port())
		if not _both(func() -> bool: return sync.has_farm()) or back.commands.state.local_player_id != who:
			return "Guest could not rejoin."
		_walk(who, Fishing.DINER + Vector2.LEFT * 1.5)
		args[2] -= order.count
		args[3] = order.count
		if not Fishing.plate(back.commands.state, who).done or _works(back, &"sell_to_buyer", args) == "":
			return "Leaving reset a filled plate."
		GameClock.elapsed_days += 1.0
		return "" if not Fishing.plate(gs, who).done and Fishing.sold_today(gs, who).is_empty() else "Plate did not reset."
	)


func _worth(item: String) -> int:
	var good := TradeRules.value_of("walk_collectibles/" + item)
	return 10 if Cooking.is_fish(item) else int(GameState.crop(item).get("base_sell_credits", good if good else 15))


## Ingredients that somebody sells for less than they add to the best price of a dish.
func _too_cheap(buy: Dictionary) -> Array:
	var out: Array = []
	for id: String in Cooking.recipe_ids():
		var recipe := Cooking.recipe(id)
		for item: String in Cooking.slots(recipe):
			if buy.has(item) and item not in out and buy[item] < _worth(item) * 1.2 * (1.15 if recipe.tier in ["bake", "sweet"] else 1.0):
				out.append(item)
	return out


func test_dishes_use_slots_and_share_six_sales() -> String:
	var buy: Dictionary = {}
	for line: Dictionary in DataManager.get_records(&"trade_rates", "lines"):
		if line.kind == "buy":
			buy[line.good.trim_prefix("walk_collectibles/")] = TradeRules.buy_cost(TradeRules.value_of(line.good), 1, 99)
	if buy.is_empty():
		return "No prices to compare with."
	if not _too_cheap(buy).is_empty():
		return "Bought for less than a dish pays for it: %s" % [_too_cheap(buy)]
	# The check itself must see a bad price: one credit too cheap fails, and the right price passes.
	var worth := _worth("biscuit_reed") * 1.2
	if _too_cheap({"biscuit_reed": ceili(worth) - 1}) != ["biscuit_reed"] or not _too_cheap({"biscuit_reed": ceili(worth * 1.15)}).is_empty():
		return "The price check cannot see a cheap biscuit reed."
	for id: String in Cooking.recipe_ids():
		var recipe := Cooking.recipe(id)
		var slots := Cooking.slots(recipe)
		var value := 0
		for item: String in slots:
			value += _worth(item)
		var base := roundi(value * 1.2)
		if Cooking.dish_price(id, "diner", 0) != base or Cooking.dish_price(id, "truck", 0) != roundi(base * (1.15 if recipe.tier in ["bake", "sweet"] else 0.85)):
			return "Wrong ingredient price for " + id
		if Cooking.FISH_TAG in slots:
			for kind: String in ["canal_king", "whiteleg_shrimp"]:
				var picks := slots.duplicate()
				for i: int in picks.size():
					if picks[i] == Cooking.FISH_TAG:
						picks[i] = "fish_" + kind
				if Cooking.resolve(picks).get("id") != id:
					return "The fish changed the recipe for " + id
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		_walk(ME, Fishing.DINER + Vector2.LEFT * 1.5)
		gs.dishes_held[ME] = {"fish_fry": 7}
		for i: int in 6:
			var paid := gs.sell_to_buyer("diner", "dish:fish_fry", 7 - i, i, GameClock.get_day_index(), ME)
			if not paid.ok or paid.credits != roundi(Cooking.dish_price("fish_fry", "diner", 0) * [1.0, 0.75, 0.5, 0.25, 0.25, 0.25][i]):
				return "Wrong dish step %d." % i
		if Cooking.dish_quote(gs, ME, "truck", "fish_fry").ok or gs.dishes_held[ME].fish_fry != 1:
			return "Maple bought a seventh dish."
		if gs.action_count("sell_fish", ME) != 0:
			return "A dish counted as a fish sold."
		GameClock.elapsed_days += 1
		return "" if Cooking.dish_quote(gs, ME, "truck", "fish_fry").ok else "No fresh start at dawn."
	)


## Variety should pay, not multiply a day's income: with the truck and the plate, the best
## 40 fish of one non-legendary kind never earn over about 1.5 times what Rick and the phone gave alone (1.6 allows the plate's rounding).
func test_new_buyers_do_not_multiply_a_days_income() -> String:
	var rules: Dictionary = DataManager.get_value(&"fish", "buyers/diner", {})
	for id: StringName in Fishing.species_ids():
		var rec := Fishing.species(id)
		if rec.get("release", false) or rec.get("rarity") == "legendary" or int(rec.value) < 10 or rec.has("page"):
			continue
		var worth := float(rec.value)
		var old_pct := 1.0
		if rec.rarity in ["common", "uncommon"]:
			old_pct *= 1.5
		if Fishing.rick_wants(id):
			old_pct *= 1.25
		var old := 0.0
		for j: int in 40:
			old += worth * Fishing.repeat_pct(j) / 100.0 * old_pct
		var best := 0.0
		var truck_only := 0.0
		for size: int in ([0] + rules.get(rec.rarity, [])):
			for start: int in (1 if size == 0 else 41 - size):
				var sum := 0.0
				var j := 0
				while j < 40:
					if size > 0 and j == start:
						sum += minf(rules.cap, size * worth * rules.plate_pct / 100.0)
						j += size
						continue
					# After a plate the order bonus is gone: the plate is never today's order.
					var phone := worth * Fishing.repeat_pct(j) / 100.0 * (1.25 if Fishing.rick_wants(id) else 1.0)
					if size == 0 and rec.rarity in ["common", "uncommon"]:
						phone *= 1.5
					sum += maxf(phone, worth * Fishing.counter_pct("truck", j) / 100.0)
					j += 1
				best = maxf(best, sum)
				if size == 0:
					truck_only = sum
		# The plate (150 % of base worth for 3 to 5 fish) lifts an average fish to about 1.54 times; the truck alone only to 1.3.
		if truck_only > 1.3 * old or best > 1.6 * old:
			return "%s: forty fish earn %d (truck alone %d), against the old %d." % [id, best, truck_only, old]
	return ""


func test_a_plate_is_bought_once_a_day() -> String:
	var helper := MARKET.new()
	var gs := helper._farm()
	var problems: Array[String] = []
	var order := Fishing.plate(gs, ME)
	for i: int in 3 * order.count:
		helper._give(gs, ME, order.kind)
	var deal := Fishing.counter_quote(gs, ME, "diner", "plate:" + order.kind)
	if not deal.ok:
		return helper._done(gs, ["The first plate was refused: %s" % [deal]])
	Fishing.apply_sale(gs, ME, deal)
	if Fishing.counter_quote(gs, ME, "diner", "plate:" + order.kind).ok:
		problems.append("A second plate was bought the same day.")
	GameClock.elapsed_days += 1.0
	if Fishing.plate(gs, ME).done:
		problems.append("The plate did not renew at dawn.")
	return helper._done(gs, problems)


func test_maple_marks_only_her_bonus_dishes_and_closes_at_departure() -> String:
	var held: Array = [GameState.coffee_truck, GameState.dishes_held, CoopWalkers.out.duplicate(true)]
	var who: String = GameState.local_player_id
	var coffee := preload("res://tests/test_coffee_orders.gd").new()
	coffee._open(GameState, CoopWalkers, [])
	var at: Vector2 = GameState.coffee_truck_pose().hatch
	CoopWalkers.out[who] = [at.x, 0.0, at.y, 0.0, 0.0]
	GameState.dishes_held = {who: {"berry_tart": 1, "sweet_squash_cake": 1, "saffron_tart": 1, "ice_cake_for_all": 1}}
	var page := preload("res://scripts/ui/buyer_page.gd").new()
	page.buyer = "truck"
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	for tab: Button in page.find_children("*", "Button", true, false):
		if tab.text == "Dishes":
			tab.grab_focus()
			for down: bool in [true, false]:
				var key := InputEventKey.new()
				key.keycode = KEY_ENTER
				key.pressed = down
				page.get_viewport().push_input(key)
			break
	page._process(0.1)
	var problems: Array[String] = []
	if not page._dishes:
		problems.append("The Dishes button did not turn the page.")
	if page.is_queued_for_deletion() or not page._message.text.contains("marked +"):
		problems.append("Maple did not explain the mark at the open hatch.")
	var marked: Array[String] = []
	for label: Label in page._rows.find_children("*", "Label", true, false):
		if label.text.begins_with("+ "):
			marked.append(label.text.trim_prefix("+ ").get_slice("    Have", 0))
	marked.sort()
	if marked != ["Berry Tart", "Squash Cake"]:
		problems.append("Wrong bonus dishes: %s" % [marked])
	coffee._drive(GameState)
	page._process(0.1)
	if not page.is_queued_for_deletion():
		problems.append("Maple kept buying on the road.")
	page.free()
	GameState.coffee_truck = held[0]
	GameState.dishes_held = held[1]
	CoopWalkers.out.assign(held[2])
	return " ".join(problems)


func test_market_signal_at_dawn_disarms_dots_plate() -> String:
	var helper := MARKET.new()
	var held := helper._empty_bag()
	var elapsed: float = GameClock.elapsed_days
	var who: String = GameState.local_player_id
	var plate := Fishing.plate(GameState, who)
	for i: int in plate.count:
		helper._give(GameState, who, plate.kind)
	var page := preload("res://scripts/ui/buyer_page.gd").new()
	page.buyer = "diner"
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	var thing: String = "plate:" + plate.kind
	page._sell(thing, Fishing.counter_quote(GameState, who, "diner", thing))
	var problem := ""
	if page._armed.is_empty() or not page._message.text.contains("Press again"):
		problem = "The plate did not arm."
	GameClock.elapsed_days += 1.0
	GameState.fish_market_changed.emit()
	page._process(0.1)
	if not page._armed.is_empty() or page._message.text != page._note:
		problem = "Yesterday's plate stayed armed."
	page.free()
	GameClock.elapsed_days = elapsed
	helper._put_back(held)
	return problem


func test_guest_sale_answer_survives_dawn_while_waiting() -> String:
	var helper := MARKET.new()
	var held := helper._empty_bag()
	var elapsed := GameClock.elapsed_days
	var guest := FarmCommands.guest
	var remote := FarmCommands.remote
	var who := GameState.local_player_id
	helper._give(GameState, who, "tilapia")
	var page := preload("res://scripts/ui/buyer_page.gd").new()
	page.buyer = "diner"
	(Engine.get_main_loop() as SceneTree).root.add_child(page)
	FarmCommands.guest = true
	var problems: Array[String] = []
	FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
		if args.back() != GameClock.get_day_index():
			problems.append("The buyer sent the page's old day with a fresh quote.")
		return await sale_answer
	# Get a new quote before the page's next frame catches up with the clock.
	GameClock.elapsed_days += 1.0
	for reason: String in ["The price changed.", "No sale.", ZonePresence.NO_ANSWER, ""]:
		var deal := Fishing.counter_quote(GameState, who, "diner", "fish:tilapia")
		page._sell("fish:tilapia", deal)
		if not page._busy:
			problems.append("The guest did not wait for a sale.")
			break
		GameClock.elapsed_days += 1.0
		GameState.fish_market_changed.emit()
		if reason == "No sale.":
			sale_answer.emit({"ok": false})
		else:
			sale_answer.emit(deal if reason == "" else {"ok": false, "reason": reason})
		var expected := reason
		if reason == "":
			expected = "Sold for %s CR." % SP811.integer(deal.credits)
		elif reason == ZonePresence.NO_ANSWER:
			expected = "No reply. Check your basket and credits."
		if page._busy or page._day != GameClock.get_day_index() or page._message.text != expected:
			problems.append("Expected '%s' after dawn, got '%s'." % [expected, page._message.text])
	page.free()
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	GameClock.elapsed_days = elapsed
	helper._put_back(held)
	return " ".join(problems)
