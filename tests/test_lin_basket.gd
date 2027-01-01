extends "res://tests/coop_farm.gd"
## Slice 1181: Dr. Lin's big basket.

const HOST := GameState.HOST_PLAYER_ID
const Orders: GDScript = preload("res://tests/test_gem_orders.gd")


## The farm on the first day of its first basket.
func _open(farm: GameStateScript) -> void:
	farm.crops_sold_in_spec = {"dust_turnip": int(LinBasket.data.start_after)}
	LinBasket.dawn(farm, GameClock.get_day_index())


func _at_basket(farm: GameStateScript, who: String) -> void:
	farm.player_places[who] = [ZonePresence.FARM, 0]
	var at: Vector3 = BramBay.pose() * BramBay.BASKET
	_walk(who, Vector2(at.x + 0.9, at.z))


static func rows(state: Dictionary) -> Array:
	return state.rows.map(func(row: Dictionary) -> Array: return [row.kind, row.what, row.need])


static func picked(crop: String, count: int, in_spec: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in count:
		out.append({"crop_id": crop, "in_spec": in_spec})
	return out


## The list with one line, for putting something of `kind` in.
static func one_line(farm: GameStateScript, kind: String, what: String, need: int) -> void:
	farm.basket_state.rows = [LinBasket._row(kind, what, need)]


func test_lists_start_late_change_on_time_and_keep_their_word() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var day: int = GameClock.get_day_index()
		var period: int = int(LinBasket.data.period_days)
		farm.crops_sold_in_spec = {"dust_turnip": int(LinBasket.data.start_after) - 1}
		LinBasket.dawn(farm, day)
		if LinBasket.is_open(farm):
			return "The basket opened before the farm had sold enough."
		var said: Array = []
		farm.phone_message.connect(func(line: String) -> void: said.append(line))
		_open(farm)
		if not LinBasket.is_open(farm) or said.size() != 2 or not said[0].begins_with("LIN: I have put a big basket"):
			return "The first basket was not told: %s" % [said]
		for n: int in 12:
			var now: Dictionary = farm.basket_state
			var crops: Array = now.rows.filter(func(row: Dictionary) -> bool: return row.kind == "crop").map(func(row: Dictionary) -> String: return row.what)
			var things: Array = now.rows.map(func(row: Dictionary) -> String: return row.kind + row.what)
			if now.n != n or now.rows.size() < 3 or now.rows.size() > 4 or crops.size() < 2:
				return "List %d is %s." % [n, now]
			for thing: String in things:
				if things.count(thing) > 1:
					return "List %d asks for %s twice." % [n, thing]
			if LinBasket.state_problem(now) != "" or LinBasket.settle(now) != now:
				return "List %d would not be saved right." % n
			var next: Array = now.next.rows.map(func(row: Dictionary) -> Array: return [row.kind, row.what, row.need])
			var before: int = said.size()
			for later: int in range(1, period):
				LinBasket.dawn(farm, day + n * period + later)
			if said.size() != before or farm.basket_state.n != n:
				return "The list changed before its time."
			LinBasket.dawn(farm, day + (n + 1) * period)
			if rows(farm.basket_state) != next or said.size() != before + 1:
				return "List %d was not the one that was shown ahead." % [n + 1]
			for crop: String in crops:
				if farm.basket_state.rows.any(func(row: Dictionary) -> bool: return row.what == crop):
					return "%s was wanted twice in a row." % crop
		# A farm that skips whole lists, or whose clock went back, still gets one.
		LinBasket.dawn(farm, day + 40 * period)
		if farm.basket_state.n != 40 or LinBasket.inside(farm.basket_state.rows[0]) != 0:
			return "A long break lost the list."
		LinBasket.dawn(farm, day - 2)
		if farm.basket_state.n != 0 or LinBasket.days_left(farm.basket_state, day - 2) != period:
			return "The clock set back broke the list: %s" % farm.basket_state
		return "")


func test_lists_grow_with_the_field_and_ask_only_for_what_the_farm_can_get() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.fish_log = {}
		farm.gem_state = {}
		farm.recipes_known = {}
		var small: int = 0
		var big: int = 0
		for n: int in 30:
			for row: Dictionary in LinBasket._list(farm, n, []).rows:
				if row.kind in ["fish", "gem"]:
					return "A farm that never fished or cut a gem was asked for one."
				if row.kind == "dish" and not Cooking.is_known(farm, HOST, row.what):
					return "Nobody can cook %s." % row.what
				small += row.need if row.kind == "crop" else 0
		for x: int in 60:
			farm.tilled_cells[Vector3i(x, 0, 90)] = true
		farm.fish_log = {HOST: {"canal_chub": {}}}
		farm.fish_log[HOST]["canal_chub"] = {"best": 1}
		farm.gem_state = {HOST: {"stones": [Orders.stone("ruby")]}}
		var kinds: Dictionary = {}
		for n: int in 30:
			for row: Dictionary in LinBasket._list(farm, n, []).rows:
				kinds[row.kind] = true
				big += row.need if row.kind == "crop" else 0
				if row.kind == "gem" and not row.what in LinBasket.early_gems():
					return "%s does not turn up near the farm." % row.what
		if not kinds.has_all(["crop", "dish", "fish", "gem"]):
			return "Thirty lists never asked for everything: %s" % [kinds.keys()]
		return "" if big > small else "A bigger field gets no bigger list.")


func test_two_players_fill_it_once_and_are_paid_once() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		_open(farm)
		one_line(farm, "crop", "suncatch_squash", 5)
		farm.harvest_bin = picked("suncatch_squash", 1, false) + picked("suncatch_squash", 2) + picked("dust_turnip", 3)
		farm.harvest_bin.append({"gift_id": "egg", "gift_price": 5})
		var sold: int = farm.crops_sold_in_spec.get("suncatch_squash", 0)
		var credits: int = farm.credits
		var deal: Dictionary = LinBasket.offer(farm, who, 0)
		var wanted: int = roundi(farm.lin_pays({"crop_id": "suncatch_squash", "in_spec": true}, who) * 1.5) * 2 \
			+ roundi(farm.lin_pays({"crop_id": "suncatch_squash", "in_spec": false}, who) * 1.5)
		if deal.count != 3 or deal.pay != wanted:
			return "The offer was %s, not %d CR." % [deal, wanted]
		var wire: Array = [farm.basket_state.n, 0, deal.seen]
		_walk(who, Vector2.ZERO)
		var far: Variant = _ask(guest, &"put_in_basket", wire)
		if not far is String or far != FarmCommands.BASKET_WALK or farm.credits != credits:
			return "A distant guest got: %s" % [far]
		_at_basket(farm, who)
		var answer: Variant = _ask(guest, &"put_in_basket", wire)
		if answer != "" or farm.credits != credits + deal.pay or farm.harvest_bin.size() != 4 or farm.basket_state.rows[0].by != {who: 3} \
				or farm.crops_sold_in_spec.get("suncatch_squash", 0) != sold + 2:
			return "The guest's squash went wrong: %s, %s" % [answer, farm.basket_state.rows]
		# The same press again, by the guest and by the host, with more squash in the bin.
		farm.harvest_bin.append_array(picked("suncatch_squash", 4))
		_at_basket(farm, HOST)
		if _ask(guest, &"put_in_basket", wire) != LinBasket.CHANGED or farm.put_in_basket(wire[0], 0, deal.seen, HOST) != LinBasket.CHANGED \
				or farm.credits != credits + deal.pay or farm.harvest_bin.size() != 8:
			return "A second press took or paid something."
		var said: Array = []
		farm.phone_message.connect(func(line: String) -> void: said.append(line))
		var rest: Dictionary = LinBasket.offer(farm, HOST, 0)
		if rest.count != 2 or farm.put_in_basket(wire[0], 0, rest.seen, HOST) != "" or farm.basket_state.filled != 1:
			return "The host could not fill it: %s" % rest
		var thanks: Array = said.filter(func(line: String) -> bool: return line.contains("Thank you, "))
		if thanks.size() != 1 or not thanks[0].contains(CoopUI.player_name(HOST, farm)) or not thanks[0].contains(CoopUI.player_name(who, farm)):
			return "Lin did not thank both by name: %s" % [said]
		if _ask(guest, &"put_in_basket", [wire[0], 0, rest.seen]) != LinBasket.DONE or farm.basket_state.filled != 1:
			return "A full line took more."
		_now += 1000000
		_host_sync.tick(_now)
		if not _both(func() -> bool: return copy.basket_state == farm.basket_state):
			return "The guest does not see the same basket."
		LinBasket.dawn(farm, GameClock.get_day_index() + int(LinBasket.data.period_days))
		var paid: int = farm.credits
		for bad: Array in [wire, [wire[0], 9, "x"], [farm.basket_state.n, -1, ""], [farm.basket_state.n, 99, ""]]:
			if _ask(guest, &"put_in_basket", bad) != LinBasket.ENDED:
				return "A press for a list that is gone was not refused: %s" % [bad]
		return "" if farm.credits == paid else "A late press was paid.")


func test_seed_advance_comes_off_the_price() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_open(farm)
		one_line(farm, "crop", "biscuit_reed", 2)
		farm.harvest_bin = picked("biscuit_reed", 2)
		var full: int = LinBasket.offer(farm, HOST, 0).pay
		farm.harvest_bin[0].advance = 7
		farm.harvest_bin[1].advance = 100000
		var pay: int = LinBasket.offer(farm, HOST, 0).pay
		return "" if pay == full / 2 - 7 else "%d CR, and %d CR without the advance." % [pay, full])


func test_dish_fish_and_gem() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_open(farm)
		_at_basket(farm, HOST)
		var n: int = farm.basket_state.n
		one_line(farm, "dish", "turnip_soup", 2)
		farm.dishes_held[HOST] = {"turnip_soup": 3}
		var credits: int = farm.credits
		var deal: Dictionary = LinBasket.offer(farm, HOST, 0)
		if farm.put_in_basket(n, 0, deal.seen, HOST) != "" or farm.dishes_held[HOST] != {"turnip_soup": 1} \
				or farm.credits != credits + 2 * roundi(Cooking.dish_price("turnip_soup", "diner", 0) * 1.5):
			return "The soup went wrong: %s" % deal
		one_line(farm, "fish", "", 1)
		farm.fish_bags[HOST] = {"canal_chub": [[30.0, 1.0, 1, 1], [12.0, 0.2, 1, 2]]}
		var least: Dictionary = Fishing.fish_items(farm, HOST)[-1]
		credits = farm.credits
		deal = LinBasket.offer(farm, HOST, 0)
		if farm.put_in_basket(n, 0, deal.seen, HOST) != "" or Fishing.fish_items(farm, HOST).size() != 1 or Fishing.fish_items(farm, HOST)[0].id == least.id \
				or farm.credits != credits + roundi(least.value * 1.5):
			return "The least of the fish should go in: %s" % deal
		one_line(farm, "gem", "ruby", 1)
		var fake: Dictionary = Orders.stone("cats_eye")
		fake.named = "ruby"
		farm.gem_state = {HOST: {"stones": [Orders.stone("opal"), fake]}}
		credits = farm.credits
		deal = LinBasket.offer(farm, HOST, 0)
		if farm.put_in_basket(n, 0, deal.seen, HOST) != Gems.WRONG_TEXT % "a ruby" or farm.credits != credits or Gems.pouch(farm, HOST).size() != 2:
			return "A stone with the wrong name was taken."
		if LinBasket.offer(farm, HOST, 0).count != 0:
			return "The wrong name is still on it."
		var ruby: Dictionary = Orders.stone("ruby")
		farm.gem_state[HOST].stones.append(ruby)
		deal = LinBasket.offer(farm, HOST, 0)
		if farm.put_in_basket(n, 0, deal.seen, HOST) != "" or farm.credits != credits + roundi(Gems.price(ruby) * 1.5) or Gems.pouch(farm, HOST).size() != 2:
			return "The ruby went wrong: %s" % deal
		return "" if farm.put_in_basket(n, 0, deal.seen, HOST) == LinBasket.DONE else "The gem line took a second stone.")


func test_save_reload_old_save_and_bad_saves() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		_open(farm)
		farm.basket_state.rows[0].by = {"player_2": 3}
		var kept: Dictionary = farm.basket_state.duplicate(true)
		var snapshot := SaveGame.snapshot()
		snapshot.farm = farm.farm_to_dict()
		snapshot.clock.elapsed_days = GameClock.elapsed_days
		var read := SaveGame.from_file_bytes(SaveGame.to_file_bytes(snapshot), "Test")
		if not read.has("data") or farm.farm_from_dict(read.data.farm) != "" or farm.basket_state != kept or not farm.basket_state.rows[0].need is int:
			return "The basket did not round-trip: %s" % read.get("problem", "")
		var saved: Dictionary = read.data.farm
		for broken: Callable in [
			func(state: Dictionary) -> void: state.erase("next"), func(state: Dictionary) -> void: state.n = -1,
			func(state: Dictionary) -> void: state.rows = [], func(state: Dictionary) -> void: state.rows[0].need = 0,
			func(state: Dictionary) -> void: state.rows[0].kind = "rock", func(state: Dictionary) -> void: state.rows[0].by = {"manager": 1},
			func(state: Dictionary) -> void: state.rows[0].by = {"player_1": 0.5}, func(state: Dictionary) -> void: state.next.rows[0].what = 4]:
			var bad: Dictionary = kept.duplicate(true)
			broken.call(bad)
			if farm.farm_from_dict(saved.merged({"gem_state": {LinBasket.KEY: bad}}, true)) == "" or farm.basket_state != kept:
				return "A bad basket was loaded: %s" % bad
		var gone: Dictionary = kept.duplicate(true)
		gone.rows[0].what = "moon_cheese"
		if farm.farm_from_dict(saved.merged({"gem_state": {LinBasket.KEY: gone}}, true)) != "" or not farm.basket_state.is_empty():
			return "A crop this build does not have should drop the list, not the save."
		saved.gem_state.erase(LinBasket.KEY)
		farm.basket_state = kept
		return "" if farm.farm_from_dict(saved) == "" and farm.basket_state.is_empty() else "An old save kept a basket.")


func test_words() -> String:
	for line: String in LinBasket.data.notes + LinBasket.data.thanks + [LinBasket.data.intro, LinBasket.data.waiting]:
		if line.replace("Lin's", "").replace("Bram's", "").contains("'"):
			return "Lin does not use contractions: %s" % line
	return ""
