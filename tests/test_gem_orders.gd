extends "res://tests/coop_farm.gd"

const HOST := GameState.HOST_PLAYER_ID
const LONG_GEM := "watermelon_tourmaline"


static func stone(gem: String) -> Dictionary:
	var raw := 30
	var span := CaratBalance.span(gem)
	return {"gem": gem, "named": gem, "place": Gems.data().gems[gem].places.keys()[0], "day": 1,
		"carat_tenths": raw, "clarity": 650, "clean": true, "density": (span.x + span.y) >> 1,
		"cut_tenths": GemCutting.kept(raw, "bright", false), "cut_grade": 75}


func test_board_rotates_and_every_request_is_possible() -> String:
	var tastes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gem_gifts.json")).people
	var texts := {}
	# With the sieve known from the start, and never.
	for until: int in [-GemOrders.NOT_YET - 1, GemOrders.NOT_YET]:
		for seed_value: int in [0, 1, 384, 983, 1953]:
			var previous: Array[Dictionary] = []
			for day: int in range(1, 402):
				var board := GemOrders.board(seed_value, day, -GemOrders.NOT_YET, until)
				if board.size() != 3:
					return "The board has the wrong number of orders."
				var changed := 0
				for slot: int in board.size():
					var order: Dictionary = board[slot]
					texts[order.note] = true
					if not tastes[{"Rick": "rill", "Nana Bea": "nana"}.get(order.person, order.person.to_lower())].liked.has(order.gem):
						return "%s requested an unfamiliar gem." % order.person
					if order.days < 1 or order.days > int(GemOrders.data.duration):
						return "The order has the wrong time left."
					if not previous.is_empty() and previous[slot].id != order.id:
						changed += 1
						if previous[slot].days != 1 or order.days != int(GemOrders.data.duration) or previous[slot].note == order.note:
							return "An order changed before it was due or repeated its note."
					var row := stone(order.gem)
					if GemOrders.problem(order, row) != "" or not Gems.data().gems[order.gem].places.keys().any(
							func(place: String) -> bool: return place in GemOrders.data.early_places):
						return "%s cannot be filled with a typical early stone." % order.id
					var bonus: float = {"name": 1.6, "quality": 1.8, "measurement": 2.0}[order.kind]
					if GemOrders.pay(order, row) != roundi(Gems.price(row) * bonus):
						return "An order quoted the wrong credits."
					if order.kind == "measurement":
						# No stone of a farm pocket shares its look with another gem.
						var shared: bool = Gems.data().shared_icons.has(order.rough)
						if shared and GemOrders.picture(order) != load(Gems.data().shared_icons[order.rough]):
							return "A measurement order's picture says which gem would do."
						var span := CaratBalance.span(order.gem)
						row.density = span.x if order.above else span.y
						var rejected := false
						for other: String in Gems.data().gems:
							if Gems.rough(other) == order.rough and GemOrders.problem(order, stone(other)) != "":
								rejected = true
						if Gems.data().gems[order.gem].name.to_lower() in GemOrders.wanted(order).to_lower() \
								or rejected != shared or GemOrders.problem(order, row) != "":
							return "A measurement order names the gem or cannot distinguish two stones."
				if changed > 1:
					return "Two slots turned on the same day."
				previous = board
	return "" if texts.size() >= 24 else "There are too few different notes."


func test_no_two_orders_ask_alike() -> String:
	# With the sieve known from the start, and never.
	for until: int in [-GemOrders.NOT_YET - 1, GemOrders.NOT_YET]:
		for seed_value: int in [0, 1, 7, 42, 384, 983, 1953, 2026]:
			for day: int in range(1, 200):
				var board := GemOrders.board(seed_value, day, -GemOrders.NOT_YET, until)
				for pair: Array in [[0, 1], [0, 2], [1, 2]]:
					var a: Dictionary = board[pair[0]]
					var b: Dictionary = board[pair[1]]
					var gems: bool = a.kind != "measurement" and b.kind != "measurement" and a.gem == b.gem
					if a.person == b.person or gems:
						return "Seed %d day %d: %s and %s both asked, for %s and %s." % [
							seed_value, day, a.person, b.person, a.gem, b.gem]
	return ""


func test_no_rare_gem_order_before_its_day() -> String:
	var from: int = int(GemOrders.data.from_day)
	const RARE: Array[String] = ["ruby", "cats_eye", "emerald"]
	var later := {}
	for seed_value: int in [0, 1, 384, 983, 1953, 7, 42, 2026]:
		var previous: Array[Dictionary] = []
		for day: int in range(1, from + 40):
			var board := GemOrders.board(seed_value, day)
			for slot: int in board.size():
				var order: Dictionary = board[slot]
				var start := int(order.id.get_slice("/", 1))
				if order.gem in RARE and start < from:
					return "An order for %s was posted on day %d." % [order.gem, start]
				later[order.gem] = true
				if not previous.is_empty() and previous[slot].id != order.id:
					if previous[slot].note == order.note:
						return "A note came straight back on day %d." % day
					if start >= from and start - int(GemOrders.data.duration) < from and not order.get("late", false):
						return "The whole list did not open on a late order."
			previous = board
	return "" if later.has_all(RARE) else "A rare gem was never ordered."


## The river heaps a farm really gets in a day, on average, from the places the game deals.
static func river_heaps(seed_value: int) -> float:
	const DAYS := 30
	var farm: Node = GameStateScript.new()
	farm.build_registry()
	farm.set_world_seed(seed_value)
	var count := 0
	for day: int in DAYS:
		for slot: int in GritSieve.COUNT:
			var at := GritSieve.place(farm, slot, day)
			if at != Vector2.INF and GritSieve.by_river(at):
				count += 1
	farm.free()
	return float(count) / DAYS


## The share of found stones that can weigh `tenths` after the cut that keeps the most.
static func heavy_enough(tenths: int) -> float:
	var low := int(Gems.data().carat_tenths_min)
	var high := int(Gems.data().carat_tenths_max)
	var good: Array = range(low, high + 1).filter(func(raw: int) -> bool: return GemCutting.kept(raw, "large", false) >= tenths)
	return float(good.size()) / float(high - low + 1)


## The stones that could fill `order` which a farm turns up while it is open: every ore pocket
## dug as soon as it grows, and every heap that lies on the river bank.
static func supply(order: Dictionary, heaps: float) -> float:
	var days := float(GemOrders.data.duration)
	var tries := {Gems.POCKET_PLACE: days * OrePocket.COUNT / OrePocket.REGROW_DAYS, GritSieve.RIVER: days * heaps}
	var expected := 0.0
	for place: String in GemOrders.data.early_places:
		var total := 0.0
		for other: Dictionary in Gems.data().gems.values():
			total += float(other.places.get(place, 0))
		expected += tries[place] * Gems._chance(place) / 100.0 \
			* float(Gems.data().gems[order.gem].places.get(place, 0)) / total
	return expected * heavy_enough(int(order.get("min_tenths", 0)))


func test_early_orders_ask_for_stones_that_turn_up() -> String:
	const FLOOR := 0.9
	const POOR_FARM := 0.6
	var heaps: Array[float] = []
	for seed_value: int in [0, 1, 384, 983, 1953, 7, 42, 2026]:
		heaps.append(river_heaps(seed_value))
	var usual: float = heaps.reduce(func(sum: float, one: float) -> float: return sum + one, 0.0) / heaps.size()
	if usual <= 0.0 or usual >= float(GritSieve.COUNT):
		return "The river heaps were not counted: %.2f a day." % usual
	for rows: Array in GemOrders.data.orders.values():
		for order: Dictionary in rows:
			var found: float = supply(order, usual)
			if order.get("late", false):
				if found >= FLOOR:
					return "%s's %s order is common enough to come early." % [order.person, order.gem]
			elif found < FLOOR or supply(order, heaps.min()) < POOR_FARM:
				return "%s's early order for %s: %.2f expected while it is open, %.2f on a poor farm." % [
					order.person, order.gem, found, supply(order, heaps.min())]
	# Before the farm has a sieve there are no heaps at all, so every farm is a poor one.
	for kind: String in GemOrders.data.before_sieves:
		for order: Dictionary in GemOrders.data.before_sieves[kind] + GemOrders.data.orders[kind]:
			if order.get("late", false) or not Gems.data().gems[order.gem].places.has(Gems.POCKET_PLACE):
				continue
			if supply(order, 0.0) < POOR_FARM:
				return "%s's order for %s before the sieve: %.2f expected." % [order.person, order.gem, supply(order, 0.0)]
	return ""


func test_fills_end_at_a_new_day_on_host_and_guest() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var order: Dictionary = GemOrders.board_for(farm, GameClock.get_day_index())[0]
		farm.gem_orders_filled = {order.id: who}
		farm.gem_pouch_changed.emit()
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.gem_orders_filled == {order.id: who}):
			return "The filled order did not reach the guest."
		GameClock.elapsed_days += float(order.days)
		farm._on_day_started(GameClock.get_day_index())
		if not farm.gem_orders_filled.is_empty():
			return "The host kept an order that had ended."
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return copy.gem_orders_filled.is_empty()) else "The guest kept an order that had ended.")


func test_refusals_and_wrong_name() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		_walk(who, Fishing.counter(farm))
		var board := GemOrders.board_for(farm, GameClock.get_day_index())
		var named: Dictionary = board[0]
		var quality: Dictionary = board[1]
		var measured: Dictionary = board[2]
		var rough := {"gem": "emerald", "named": "tidestone", "place": "river",
			"day": 1, "clarity": 610, "carat_tenths": 25}
		var unweighed := stone(measured.gem)
		unweighed.erase("density")
		var uncut := rough.duplicate()
		uncut.erase("named")
		var wrong_gem := stone("opal")
		var low_density := stone(measured.gem)
		low_density.density = int(measured.density)
		var too_light := stone(named.gem).merged({"cut_tenths": 11}, true)
		var light_unweighed := too_light.duplicate()
		light_unweighed.erase("density")
		var dull := stone(quality.gem).merged({"cut_grade": 30}, true)
		var credit: int = farm.credits
		for check: Array in [
			[rough, named.id, Gems.WRONG_TEXT % "a tidestone"],
			[uncut, named.id, GemOrders.CUT],
			[wrong_gem, named.id, "The order asks for %s." % Gems.with_article(named.gem)],
			[too_light, named.id, "This one weighs 1.1 carats."],
			[light_unweighed, named.id, "This one is too light."],
			[dull, quality.id, "This one has a cut grade of 30."],
			[wrong_gem, measured.id, "The order asks for a green stone."],
			[unweighed, measured.id, GemOrders.WEIGH],
			[low_density, measured.id, "The measured density is 2.85."],
			[wrong_gem, "0/999", GemOrders.CLOSED]
		]:
			var row: Dictionary = check[0]
			farm.gem_state[who] = {"stones": [row]}
			var stamp := Gems.stamp(row)
			var answer: Variant = _ask(guest, &"fill_gem_order", ["diner", check[1], stamp])
			if not answer is Dictionary or answer.ok or not answer.reason.begins_with(check[2]) \
					or "drift" in answer.reason or Gems.pouch(farm, who).size() != 1:
				return "An order refusal was wrong: %s" % str(answer)
			if row == rough and row.has("named"):
				return "The wrong name stayed on the card."
		var wrong_buyer := GemOrders.fill(farm, who, "truck", named.id, Gems.stamp(wrong_gem))
		if wrong_buyer.ok or wrong_buyer.reason != "Take gem orders to Dot's counter.":
			return "The truck accepted a diner order."
		var missing: Variant = _ask(guest, &"fill_gem_order", ["diner", named.id, "stale"])
		if missing.get("reason") != Gems.STALE_TEXT or farm.credits != credit or not farm.gem_orders_filled.is_empty() \
				or farm.skill_xp("prospecting", who) != 0:
			return "A stale card worked or a refusal paid."
		return "")


func test_real_guest_fills_once_and_everyone_sees_it() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who := copy.local_player_id
		var order: Dictionary = {}
		for day: int in range(GameClock.get_day_index(), GameClock.get_day_index() + 40):
			var now := GemOrders.board_for(farm, day)
			if now[0].gem == LONG_GEM:
				order = now[0]
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 8.0)
				break
		if order.is_empty():
			return "The longest name never came up."
		var day := GameClock.get_day_index()
		var row := stone(LONG_GEM)
		var stamp := Gems.stamp(row)
		if stamp.length() <= CoopSession.MAX_TEXT:
			return "The fixture did not exercise the longer stamp limit."
		farm.gem_state = {who: {"stones": [row]}, HOST: {"stones": [row.duplicate()]}}
		var credits: int = farm.credits
		var wire: Array = ["diner", order.id, stamp]
		_walk(who, Vector2.ZERO)
		var far: Variant = _ask(guest, &"fill_gem_order", wire)
		if not far is Dictionary or far.get("reason") != "Walk up to Dot's counter first.":
			return "A distant guest got the wrong result: %s" % str(far)
		_walk(who, Fishing.counter(farm))
		var answer: Variant = _ask(guest, &"fill_gem_order", wire)
		var pay := roundi(1.6 * Gems.price(row))
		if not answer is Dictionary or not answer.get("ok") or answer.get("credits") != pay \
				or farm.credits != credits + pay or not Gems.pouch(farm, who).is_empty() \
				or farm.skill_xp("prospecting", who) != int(GemOrders.data.prospecting_xp):
			return "The guest's fill failed: %s" % str(answer)
		_walk(HOST, Fishing.counter(farm))
		var host := farm.fill_gem_order("diner", order.id, stamp, HOST)
		var repeat: Variant = _ask(guest, &"fill_gem_order", wire)
		if host.reason != GemOrders.FILLED or repeat.get("reason") != GemOrders.FILLED \
				or Gems.pouch(farm, HOST).size() != 1 or farm.credits != credits + pay:
			return "A second handover worked."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.gem_orders_filled == {order.id: who}):
			return "The filled order did not reach the guest."
		return "" if GemOrders.board_for(copy, day) == GemOrders.board_for(farm, day) else "The guest sees a different board.")


func test_save_reload_old_save_and_bad_saves() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var day := GameClock.get_day_index()
		var order: Dictionary = GemOrders.board_for(farm, day)[0]
		farm.gem_orders_filled = {order.id: who}
		var snapshot := SaveGame.snapshot()
		snapshot.farm = farm.farm_to_dict()
		snapshot.clock.elapsed_days = GameClock.elapsed_days
		var read := SaveGame.from_file_bytes(SaveGame.to_file_bytes(snapshot), "Test")
		if not read.has("data") or farm.farm_from_dict(read.data.farm) != "" or farm.gem_orders_filled != {order.id: who}:
			return "The filled order did not round-trip: %s" % read.get("problem", "")
		var saved: Dictionary = read.data.farm
		for bad: Variant in [[], {order.id: 2}, {order.id: "player_02"}, {"-1/0": who}, {"00/0": who},
			{order.id: "manager"}, {"0/0": who, "1/-2": who, "2/-4": who, "2/1": who}]:
			var broken := saved.merged({"gem_state": {GemOrders.KEY: bad}}, true)
			if farm.farm_from_dict(broken) == "" or farm.gem_orders_filled != {order.id: who}:
				return "A bad saved fill passed or changed the board: %s" % str(bad)
			snapshot.farm = broken
			if SaveGame.from_file_bytes(SaveGame.to_file_bytes(snapshot), "Test").has("data"):
				return "A save with a bad fill was read: %s" % str(bad)
		# A slot the data no longer has, a start off the rhythm and one after today.
		for gone: String in ["3/0", "0/3", "0/999"]:
			snapshot.farm = saved.merged({"gem_state": {GemOrders.KEY: {order.id: who, gone: who}}}, true)
			var changed := SaveGame.from_file_bytes(SaveGame.to_file_bytes(snapshot), "Test")
			if not changed.has("data"):
				return "A save from another schedule was refused: %s" % changed.get("problem", "")
			farm.gem_orders_filled = {}
			if farm.farm_from_dict(changed.data.farm) != "" or farm.gem_orders_filled != {order.id: who}:
				return "An off-schedule fill was not dropped: %s" % gone
		GameClock.elapsed_days += float(GemOrders.data.duration)
		if farm.farm_from_dict(saved) != "" or not farm.gem_orders_filled.is_empty():
			return "An expired order survived a load."
		saved.erase("gem_state")
		farm.gem_orders_filled = {order.id: who}
		return "" if farm.farm_from_dict(saved) == "" and farm.gem_orders_filled.is_empty() else "The old save inherited a filled order.")
