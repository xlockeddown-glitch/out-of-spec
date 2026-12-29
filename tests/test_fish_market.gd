extends "res://tests/coop_farm.gd"
## Sell Your Catch: the price of a fish, today's order, Rick's price at the pump house, what
## can't be sold, the saved day's sales, a guest's sale over a real connection, and the bag screen.

const HOST: String = GameState.HOST_PLAYER_ID
const OTHER: String = "player_2"
const SEED: int = 326326
const StateHelper: GDScript = preload("res://tests/test_planboard_kestrel_ui.gd")


func _farm() -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(SEED)
	gs.local_player_id = HOST
	gs.set_meta(&"saved_clock", GameClock.elapsed_days)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
	return gs


func _done(gs: GameStateScript, problems: Array[String]) -> String:
	GameClock.elapsed_days = float(gs.get_meta(&"saved_clock"))
	gs.free()
	return "\n".join(problems)


## Puts a fish in the bag and returns its id.
func _give(gs: Node, who: String, species_id: String, stars: int = 5, length: float = 0.0) -> String:
	var span: Array = Fishing.species(species_id)["length_cm"]
	var cm: float = length if length > 0.0 else (float(span[0]) + float(span[1])) * 0.5
	Fishing.record_catch(gs, who, { "species": species_id, "length_cm": cm, "weight_kg": 0.5, "stars": stars })
	return "f%d" % gs.fish_next_id


## A common tank fish that is not wanted today, so its price is plain.
func _plain(gs: Node, who: String) -> String:
	return "tilapia" if Fishing.todays_order(gs, who) != "tilapia" else "channel_catfish"


func _pct(sold: int) -> float:
	return float(Fishing.repeat_pct(sold)) / 100.0


func test_a_sale_pays_once_and_takes_the_fish() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var kind: String = _plain(gs, HOST)
	var id: String = _give(gs, HOST, kind)
	var worth: int = Fishing.bag_value(gs, HOST)
	var before: int = gs.credits
	var xp: int = gs.skill_xp("fishing", HOST)
	var deal: Dictionary = gs.sell_fish(kind, id, 1, HOST)
	if not bool(deal["ok"]) or int(deal["credits"]) != worth or deal["sold"] != [id]:
		problems.append("The first fish of the day should pay its full %d CR: %s" % [worth, deal])
	if gs.credits != before + worth or not Fishing.fish_items(gs, HOST).is_empty():
		problems.append("The credits should rise by the price and the fish should go.")
	if gs.skill_xp("fishing", HOST) != xp:
		problems.append("A sale should pay no XP.")
	var again: Dictionary = gs.sell_fish(kind, id, 1, HOST)
	if bool(again["ok"]) or str(again["reason"]) == "" or gs.credits != before + worth or int(Fishing.sold_today(gs, HOST)[kind]) != 1:
		problems.append("The same sale sent again should pay nothing: %s" % again)
	return _done(gs, problems)


func test_what_is_not_yours_is_refused_and_nothing_changes() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var mine: String = _give(gs, HOST, "tilapia")
	var theirs: String = _give(gs, OTHER, "tilapia")
	var bags: Dictionary = gs.fish_bags.duplicate(true)
	var before: int = gs.credits
	for ask: Array in [["tilapia", theirs], ["tilapia", "f999"], ["tilapia", "nope"], ["koi_carp", mine], ["nope", mine], ["nope", ""], ["", ""], ["tilapia", ""]]:
		var deal: Dictionary = gs.sell_fish(ask[0], ask[1], 1, HOST)
		if bool(deal["ok"]) or str(deal["reason"]) == "" or int(deal["credits"]) != 0:
			problems.append("%s should be refused with a reason: %s" % [ask, deal])
	if gs.fish_bags != bags or gs.credits != before or not gs.fish_market.is_empty():
		problems.append("A refused sale changed the farm.")
	return _done(gs, problems)


func test_selling_the_rest_keeps_the_best_and_other_kinds() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var kind: String = _plain(gs, HOST)
	_give(gs, HOST, kind, 2)
	var best: String = _give(gs, HOST, kind, 9)
	_give(gs, HOST, kind, 6)
	var koi: String = _give(gs, HOST, "koi_carp", 1)
	# The better fish go first, at the better prices.
	var want: int = 0
	var spare: Array[Dictionary] = Fishing.fish_items(gs, HOST).filter(func(row: Dictionary) -> bool: return row["species"] == kind and row["id"] != best)
	for i: int in spare.size():
		want += maxi(1, roundi(float(spare[i]["value"]) * _pct(i)))
	var shown: Dictionary = Fishing.quote(gs, HOST, kind)
	var deal: Dictionary = gs.sell_fish(kind, "", 2, HOST)
	if deal != shown or int(deal["credits"]) != want or (deal["sold"] as Array).size() != 2:
		problems.append("Two spare fish should pay %d CR as quoted: %s, %s" % [want, shown, deal])
	var left: Array = Fishing.fish_items(gs, HOST).map(func(row: Dictionary) -> String: return row["id"])
	left.sort()
	var keep: Array = [best, koi]
	keep.sort()
	if left != keep:
		problems.append("The best one and the koi should stay: %s" % [left])
	return _done(gs, problems)


## Average credits for `hours` of fishing at 5 fish an hour, by day and outside the lake,
## with the game's own rolls and the falling price, and no wanted kind.
func _day_pay(spot_id: String, level: int, hours: int) -> float:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED
	var total: int = 0
	for day: int in 60:
		var sold: Dictionary = {}
		for n: int in hours * 5:
			var kind: String = Fishing.pick_species(spot_id, level, rng, { "night": false, "lake": false })
			var got: Dictionary = Fishing.roll_catch(kind, 0.6, level, rng)
			total += Fishing.price(kind, int(got["value"]), int(sold.get(kind, 0)), "", false)
			sold[kind] = int(sold.get(kind, 0)) + 1
	return float(total) / 60.0


## Ryan, 2026-12-22: high-level fishing paid too much (about 2000 CR for 8 hours at the ice hole).
func test_a_long_day_of_fishing_pays_well_but_not_wildly() -> String:
	var problems: Array[String] = []
	var last: float = 0.0
	# Water, level, and the most 8 hours there may pay.
	for row: Array in [["farm_tank", 1, 300.0], ["ice_hole", 40, 1300.0], ["lava_pool", 60, 2600.0], ["lava_pool", 85, 5500.0]]:
		var pay: float = _day_pay(row[0], row[1], 8)
		if pay > float(row[2]):
			problems.append("8 hours at %s at level %d pays %.0f CR, over %.0f." % [row[0], row[1], pay, row[2]])
		if pay <= last:
			problems.append("%s at level %d should pay more than the water before it: %.0f CR." % [row[0], row[1], pay])
		last = pay
	return "\n".join(problems)


## Slice 789: the lifted rare odds must not turn a busy tank or the river into a gold mine.
func test_lifted_odds_keep_a_tank_and_the_river_modest() -> String:
	var problems: Array[String] = []
	for row: Array in [["farm_tank", 60, 1050.0], ["west_river", 40, 900.0], ["farm_tank", 99, 1150.0]]:
		var pay: float = _day_pay(row[0], row[1], 8)
		if pay > float(row[2]):
			problems.append("8 hours at %s at level %d pays %.0f CR, over %.0f." % [row[0], row[1], pay, row[2]])
	return "\n".join(problems)


func test_the_price_falls_with_each_sale_and_is_back_at_dawn() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var kind: String = "glass_catfish"  # rare: never today's order
	var ids: Array[String] = []
	for n: int in 9:
		ids.append(_give(gs, HOST, kind))
	var paid: Array[int] = []
	for id: String in ids:
		paid.append(int(gs.sell_fish(kind, id, 1, HOST)["credits"]))
	for i: int in range(1, paid.size()):
		if paid[i] > paid[i - 1] or (Fishing.repeat_pct(i) < Fishing.repeat_pct(i - 1) and paid[i] >= paid[i - 1]):
			problems.append("The price should fall with each sale: %s" % [paid])
			break
	var ui := FishingUI.new()
	var words: String = ui._market_text("", false, [])
	ui.free()
	var floor_rate: int = Fishing.repeat_pct(6)
	if not words.contains("down to %d %%. It resets at dawn." % floor_rate) or paid[6] != paid[7] or paid[7] != paid[8] \
			or paid[6] != maxi(1, roundi(paid[0] * floor_rate / 100.0)):
		problems.append("The basket disagrees with sales seven through nine: %s" % [paid])
	if gs.farm_from_dict(gs.farm_to_dict().duplicate(true)) != "" or Fishing.sold_today(gs, HOST).get(kind) != 9:
		problems.append("The repeat rate reset on reload.")
	if paid[-1] >= paid[0] / 2 or paid[-1] < 1:
		problems.append("The ninth fish should pay under half and never nothing: %s" % [paid])
	# Another kind, and another player, still get the full price.
	var other_kind: String = _give(gs, HOST, "mars_axolotl")
	var full: int = Fishing.bag_value(gs, HOST)
	if int(Fishing.quote(gs, HOST, "mars_axolotl", other_kind)["credits"]) != full:
		problems.append("Another kind should have its full price.")
	if int(Fishing.quote(gs, OTHER, kind, _give(gs, OTHER, kind))["credits"]) != paid[0]:
		problems.append("Another player should have the full price.")
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 23.9)
	var id: String = _give(gs, HOST, kind)
	if int(Fishing.quote(gs, HOST, kind, id)["credits"]) != paid[-1]:
		problems.append("The price should stay down until dawn.")
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 6.1)
	if int(gs.sell_fish(kind, id, 1, HOST)["credits"]) != paid[0] or int(Fishing.sold_today(gs, HOST)[kind]) != 1:
		problems.append("The price should be back at dawn, and the count start again.")
	return _done(gs, problems)


func test_todays_order_can_be_caught_pays_more_and_moves_on() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var seen: Dictionary = {}
	for day: int in range(1, 31):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		var order: String = Fishing.todays_order(gs, HOST)
		seen[order] = true
		var rec: Dictionary = Fishing.species(order)
		if rec.is_empty() or int(rec["min_fishing_level"]) > 1 or not rec["rarity"] in ["common", "uncommon"]:
			problems.append("Day %d wants %s from a level 1 player." % [day, order])
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 23.0)
		if Fishing.todays_order(gs, HOST) != order:
			problems.append("The order changed during day %d." % day)
	if seen.size() < 3:
		problems.append("Thirty days brought only %s." % [seen.keys()])
	# It pays more, by the rule in the data.
	var wanted: String = Fishing.todays_order(gs, HOST)
	var id: String = _give(gs, HOST, wanted)
	var worth: int = Fishing.bag_value(gs, HOST)
	var more: float = DataManager.get_number(Fishing.TABLE, "market/order_pct", 0.0) / 100.0
	if more <= 1.0 or int(gs.sell_fish(wanted, id, 1, HOST)["credits"]) != roundi(worth * more):
		problems.append("The wanted fish should pay %s times its price." % more)
	# A kind that lives only in a crawl is wanted once the player has caught one.
	gs.player_skill_xp[HOST] = { "fishing": gs.xp_for_level(30) }
	if Fishing.can_be_ordered(gs, HOST, "aquifer_crab"):
		problems.append("A crawl fish never caught should not be wanted.")
	_give(gs, HOST, "aquifer_crab")
	_give(gs, HOST, "mars_axolotl")
	if not Fishing.can_be_ordered(gs, HOST, "aquifer_crab") or Fishing.can_be_ordered(gs, HOST, "mars_axolotl"):
		problems.append("A crawl fish in the log can be wanted; a rare one can't.")
	return _done(gs, problems)


## Over a year on ten farms, at three levels: the kind asked for bites somewhere that day, whatever the weather.
func test_todays_order_is_in_season_and_never_waits_for_a_storm() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var seasonal: Dictionary = {}
	for level: int in [1, 10, 30]:
		gs.player_skill_xp[HOST] = { "fishing": gs.xp_for_level(level) }
		for world_seed: int in range(1, 11):
			gs.set_world_seed(world_seed)
			for day: int in range(1, 29):
				GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
				var order: String = Fishing.todays_order(gs, HOST)
				var today: Dictionary = { "season": String(Weather.season_for_day(day)), "storm": false }
				if not Fishing.spot_ids().any(func(spot: StringName) -> bool: return order in Fishing.eligible(String(spot), level, today)):
					problems.append("Day %d of seed %d wants '%s' from level %d." % [day, world_seed, order, level])
				if Fishing.species(order).has("seasons"):
					seasonal[order] = true
	if seasonal.size() < 3:
		problems.append("Seasonal fish are hardly ever wanted: %s" % [seasonal.keys()])
	gs.player_skill_xp[HOST] = { "fishing": gs.xp_for_level(60) }
	_give(gs, HOST, "dust_wake_skimmer")
	for day: int in range(1, 29):
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		if Fishing.can_be_ordered(gs, HOST, "dust_wake_skimmer"):
			problems.append("The order may never ask for a storm fish.")
	return _done(gs, problems.slice(0, 6))


func test_rick_pays_more_for_river_fish_at_the_pump_house() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var more: float = DataManager.get_number(Fishing.TABLE, "market/rick_pct", 0.0) / 100.0
	# On the bank by the pump house: near Rick, and in reach of the water, where the bag opens.
	var bank: Variant = null
	for x: int in range(-32, 33):
		for z: int in range(-32, 33):
			var at: Vector2 = DownstreamCase.RILL_AT + Vector2(x, z) * 0.25
			if at.distance_to(DownstreamCase.RILL_AT) <= Fishing.RICK_BUYS_M and Fishing.by_river(at):
				bank = at
	if bank == null:
		problems.append("No bank of the river is close enough to Rick.")
		bank = DownstreamCase.RILL_AT
	var ids: Dictionary = {}
	for kind: String in ["silt_sturgeon", "canal_king", "glass_catfish"]:
		ids[kind] = _give(gs, HOST, kind)
	gs.player_places[HOST] = [ZonePresence.FARM, 0]
	var pay: Array[Dictionary] = []
	for at: Vector2 in [Vector2.ZERO, bank]:
		gs.rover_transforms[gs.rover_for(HOST)] = Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y))
		var got: Dictionary = {}
		for kind: String in ids:
			got[kind] = int(Fishing.quote(gs, HOST, kind, ids[kind])["credits"])
		pay.append(got)
	if more <= 1.0 or absf(float(pay[1]["silt_sturgeon"]) - float(pay[0]["silt_sturgeon"]) * more) > 1.0:
		problems.append("Rick should pay %s times the price for a river fish: %s" % [more, pay])
	if pay[0]["canal_king"] != pay[1]["canal_king"] or pay[0]["glass_catfish"] != pay[1]["glass_catfish"]:
		problems.append("Rick pays no more for the legendary fish or for a pool's fish: %s" % [pay])
	gs.player_places[HOST] = [ZonePresence.DOME, 0]
	if Fishing.rick_buys(gs, HOST):
		problems.append("Rick can't buy from someone in the dome.")
	return _done(gs, problems)


func test_guest_basket_names_the_legendary_exception_at_ricks_price() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		_walk(who, DownstreamCase.RILL_AT + Vector2.ONE)
		var ids: Dictionary = {}
		for kind: String in ["silt_sturgeon", "canal_king"]:
			ids[kind] = _give(farm, who, kind)
		_same(guest)
		if not _both(func() -> bool: return copy.fish_bags == farm.fish_bags) or not Fishing.rick_buys(farm, who):
			return "The guest needs two fish near Rick."
		var ui := FishingUI.new()
		guest.commands.walkers.stand(who, farm.standing_at(who))
		var text: String = ui._market_text(Fishing.todays_order(copy, who), Fishing.rick_buys(copy, who), Fishing.fish_items(copy, who))
		ui.free()
		if not text.contains("Rick pays 125 % for river fish here. Legendary fish get the usual price."):
			return "The basket missed the Canal king."
		for kind: String in ids:
			var shown: Dictionary = Fishing.quote(copy, who, kind, ids[kind])
			var before: int = farm.credits
			var sale: Variant = _ask(guest, &"sell_fish", [kind, ids[kind], 1])
			if not sale is Dictionary or not sale.ok or sale.credits != shown.credits or farm.credits != before + shown.credits:
				return "Rick paid the guest a different price for " + kind
		return "")


func test_the_old_one_waits_for_its_catchers_choice() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		farm.quest_state["the_old_one"] = {"step": 0}
		var small: String = _give(farm, HOST, DownstreamCase.OLD_ONE, 1)
		var id: String = _give(farm, HOST, DownstreamCase.OLD_ONE, 5)
		farm.downstream_state.marks.append("old_one")
		farm.downstream_state.old_one = {"player": HOST, "fish": id}
		_walk(HOST, DownstreamCase.RILL_AT + Vector2(1.0, 1.0))
		var before: int = farm.credits
		var held: Dictionary = farm.sell_fish(DownstreamCase.OLD_ONE, id, 1, HOST)
		if bool(held["ok"]) or not "Old One" in str(held["reason"]) or farm.credits != before:
			return "The Old One should wait, with a reason: %s" % held
		if bool(farm.sell_fish(DownstreamCase.OLD_ONE, "", 1, HOST)["ok"]):
			return "Selling the rest should not count the Old One as the best to keep."
		if not DownstreamCase.still_held(farm) or DownstreamCase.old_one_choices(farm, HOST) != (["release", "keep"] as Array[String]):
			return "Its catcher should still have both choices."
		if not bool(farm.sell_fish(DownstreamCase.OLD_ONE, small, 1, HOST)["ok"]):
			return "Another canal king can be sold."
		var why: String = farm.downstream_old_one("keep", HOST)
		if why != "":
			return "Keeping it was refused: %s" % why
		GameClock.elapsed_days += 1.0
		var worth: int = Fishing.bag_value(farm, HOST)
		before = farm.credits
		var sold: Dictionary = farm.sell_fish(DownstreamCase.OLD_ONE, id, 1, HOST)
		return "" if bool(sold["ok"]) and farm.credits == before + worth else "A kept Old One should sell for %d CR: %s" % [worth, sold]
	)


func test_a_kept_old_one_is_never_one_of_the_others() -> String:
	return _play(func(farm: GameStateScript, _guest: Node) -> String:
		var kind: String = DownstreamCase.OLD_ONE
		for stars: int in [1, 9]:  # the worst of its kind, and the best
			farm.fish_bags.clear()
			var old: String = _give(farm, HOST, kind, stars)
			var best: String = _give(farm, HOST, kind, 6)
			farm.downstream_state.marks = ["old_one", "ending"]
			farm.downstream_state.old_one = {"player": HOST, "fish": old}
			farm.downstream_state.ending = "keep"
			if bool(farm.sell_fish(kind, "", 1, HOST)["ok"]):
				return "With %d stars the Old One counted as one of two to sell or keep." % stars
			var spare: String = _give(farm, HOST, kind, 3)
			if farm.sell_fish(kind, "", 1, HOST)["sold"] != [spare]:
				return "Only the spare fish should be sold."
			var left: Array = Fishing.fish_items(farm, HOST).map(func(row: Dictionary) -> String: return row["id"])
			if left.size() != 2 or not old in left or not best in left:
				return "The Old One and the best of the others should stay: %s" % [left]
			if farm.sell_fish(kind, old, 1, HOST)["sold"] != [old]:
				return "A kept Old One can be sold by itself."
		return ""
	)


func test_a_sale_of_another_number_than_shown_is_refused() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var kind: String = _plain(gs, HOST)
	for stars: int in [2, 9, 6]:
		_give(gs, HOST, kind, stars)
	var bags: Dictionary = gs.fish_bags.duplicate(true)
	var before: int = gs.credits
	for expected: int in [-1, 0, 1, 3]:
		var deal: Dictionary = gs.sell_fish(kind, "", expected, HOST)
		if bool(deal["ok"]) or str(deal["reason"]) == "" or gs.credits != before or gs.fish_bags != bags or not gs.fish_market.is_empty():
			problems.append("Two spare fish were sold as %d: %s" % [expected, deal])
	return _done(gs, problems)


func test_a_mounted_or_cooked_fish_cannot_be_sold() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var fixtures: RefCounted = (load("res://tests/test_house_decor.gd") as GDScript).new()
	fixtures.call(&"_level", gs, "decorating", 40, HOST)
	gs.player_places[HOST] = [ZonePresence.DOME, 0]
	gs.credits = 5000
	var id: String = _give(gs, HOST, "koi_carp")
	var why: String = gs.buy_decor("decor_trophy_mount", HOST)
	why += gs.mount_trophy(id, "decor_trophy_mount", Vector3i.ZERO, 0, HOST)
	if why != "":
		problems.append("The koi was not mounted: %s" % why)
	var before: int = gs.credits
	if bool(gs.sell_fish("koi_carp", id, 1, HOST)["ok"]) or gs.credits != before:
		problems.append("A trophy on the wall was sold.")
	# Cooking takes the fish the same way (Fishing.take_fish, by hook_take).
	var raw: String = _give(gs, HOST, "tilapia")
	Fishing.take_fish(gs, HOST, raw)
	if bool(gs.sell_fish("tilapia", raw, 1, HOST)["ok"]) or gs.credits != before:
		problems.append("A cooked fish was sold.")
	return _done(gs, problems)


func test_the_days_sales_are_saved_and_checked() -> String:
	var problems: Array[String] = []
	var gs: GameStateScript = _farm()
	var kind: String = _plain(gs, HOST)
	gs.sell_fish(kind, _give(gs, HOST, kind), 1, HOST)
	var id: String = _give(gs, HOST, kind)
	var next: int = int(Fishing.quote(gs, HOST, kind, id)["credits"])
	var data: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
	data["fish_market"] = JSON.parse_string(JSON.stringify(data["fish_market"]))
	var again: GameStateScript = GameStateScript.new()
	again.build_registry()
	var why: String = again.farm_from_dict(data)
	if why != "" or int(Fishing.quote(again, HOST, kind, id)["credits"]) != next:
		problems.append("A reload should not bring the price back: %s" % why)
	var old: Dictionary = data.duplicate(true)
	old.erase("fish_market")
	why = again.farm_from_dict(old)
	if why != "" or not again.fish_market.is_empty() or not bool(again.sell_fish(kind, id, 1, HOST)["ok"]):
		problems.append("An older save should load with nothing sold: %s" % why)
	# A day without its sales would take a fish and then stop before paying.
	for bad: Variant in [5, [], { "day": 3 }, { "sold": {} }, { "day": -1, "sold": {} }, { "day": "x", "sold": {} }, { "day": NAN, "sold": {} }, { "day": 3, "sold": 3 },
			{ "day": 3, "sold": { HOST: 3 } }, { "day": 3, "sold": { 2: {} } }, { "day": 3, "sold": { HOST: { "tilapia": -1 } } },
			{"day": 3, "sold": {}, "plate": {HOST: 1}}, {"day": 3, "sold": {}, "dishes": {HOST: {"fish_fry": 7}}},
			{"day": 3, "sold": {}, "plate": []}, {"day": 3, "sold": {}, "dishes": {HOST: {"nope": 1}}},
			{ "day": 3, "sold": { HOST: { "tilapia": "2" } } }, { "day": 3, "sold": { HOST: { 4: 1 } } }]:
		data["fish_market"] = bad
		if gs.farm_dict_problem(data) == "":
			problems.append("A save with fish_market %s should be refused." % [bad])
	# A forgotten guest's sales go with them.
	gs.guest_ids["h"] = OTHER
	gs.sell_fish(kind, _give(gs, OTHER, kind), 1, OTHER)
	gs.fish_market.plate = {OTHER: kind}
	gs.fish_market.dishes = {OTHER: {"fish_fry": 2}}
	gs._forget_a_guest([HOST] as Array[String])
	if gs.fish_market.plate.has(OTHER) or gs.fish_market.dishes.has(OTHER):
		problems.append("A forgotten guest left orders behind.")
	if (gs.fish_market["sold"] as Dictionary).has(OTHER) or not (gs.fish_market["sold"] as Dictionary).has(HOST):
		problems.append("Only the forgotten guest's sales should go.")
	again.free()
	return _done(gs, problems)


func test_a_guest_sells_many_fish_over_a_real_connection() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var copy: GameStateScript = guest.commands.state
		var kind: String = _plain(farm, who)
		# More than a guest may name in one command (CoopSession.plain_arguments).
		for n: int in SessionScript.MAX_PLAYERS + 3:
			_give(farm, who, kind, 1 + n)
		var one: String = _give(farm, who, "koi_carp")
		var hosts: String = _give(farm, HOST, "koi_carp")
		_same(guest)
		if not _both(func() -> bool: return copy.fish_bags == farm.fish_bags):
			return "The guest never got its bag."
		if Fishing.todays_order(copy, who) != Fishing.todays_order(farm, who) or Fishing.todays_order(copy, who) == "":
			return "Host and guest read two orders."
		var before: int = farm.credits
		var shown: Dictionary = Fishing.quote(copy, who, kind)
		var deal: Variant = _ask(guest, &"sell_fish", [kind, "", SessionScript.MAX_PLAYERS + 2])
		if not deal is Dictionary or not bool((deal as Dictionary).get("ok", false)) or (deal["sold"] as Array).size() != SessionScript.MAX_PLAYERS + 2:
			return "The guest's sale failed: %s" % [deal]
		if int(deal["credits"]) != int(shown["credits"]) or farm.credits != before + int(deal["credits"]):
			return "The guest was shown %s and paid %s." % [shown["credits"], deal["credits"]]
		FarmCommands.guest = true
		Fishing.apply_sale(copy, who, deal)
		Fishing.apply_sale(copy, who, deal)
		FarmCommands.guest = false
		if Fishing.fish_items(copy, who) != Fishing.fish_items(farm, who) or Fishing.fish_items(copy, who).size() != 2:
			return "A sold fish stayed in the guest's copy."
		if Fishing.sold_today(copy, who) != Fishing.sold_today(farm, who):
			return "The guest counts %s, the host %s." % [Fishing.sold_today(copy, who), Fishing.sold_today(farm, who)]
		before = farm.credits
		if _works(guest, &"sell_fish", ["koi_carp", hosts, 1]) == "" or farm.credits != before:
			return "A guest sold the host's fish."
		if _works(guest, &"sell_fish", ["koi_carp", one, 1]) != "" or farm.credits <= before:
			return "The guest's own koi should sell."
		if not _same(guest) or not _both(func() -> bool: return copy.fish_market == farm.fish_market and copy.credits == farm.credits and copy.fish_bags == farm.fish_bags):
			return "The day's sales did not reach the guest."
		return ""
	)


func test_a_copy_that_only_applies_the_answer_matches_the_host() -> String:
	var problems: Array[String] = []
	var host: GameStateScript = _farm()
	var kind: String = _plain(host, OTHER)
	for n: int in 3:
		_give(host, OTHER, kind, 2 + n)
	var copy: GameStateScript = GameStateScript.new()
	copy.build_registry()
	copy.farm_from_dict(host.farm_to_dict())
	var deal: Dictionary = host.sell_fish(kind, "", 2, OTHER)
	Fishing.apply_sale(copy, OTHER, deal)
	if Fishing.fish_items(copy, OTHER) != Fishing.fish_items(host, OTHER) or copy.fish_market != host.fish_market:
		problems.append("The answer alone should bring the guest's bag and prices up to date.")
	Fishing.apply_sale(copy, OTHER, host.sell_fish(kind, "nope", 1, OTHER))
	if copy.fish_bags != host.fish_bags:
		problems.append("A refused sale should take nothing from the guest.")
	copy.free()
	return _done(host, problems)


func test_sell_fish_can_be_asked_for_on_foot() -> String:
	if not &"sell_fish" in FarmCommands.ACTIONS or not &"sell_fish" in CoopWalkers.ON_FOOT:
		return "sell_fish must be a farm command, on foot too."
	if FarmSync.SHOWN_BY.get(&"fish_market_changed", []) != ["fish_market"]:
		return "A guest must hear of the day's sales."
	return ""


func _buttons(node: Node) -> Array[Button]:
	var out: Array[Button] = []
	for each: Node in node.find_children("*", "Button", true, false):
		out.append(each)
	return out


## Empties the real farm's bag for a screen, and returns what _put_back needs.
func _empty_bag() -> Dictionary:
	var held: Dictionary = {}
	for field: String in ["fish_bags", "fish_log", "fish_market", "fish_next_id", "credits", "downstream_state"]:
		var value: Variant = GameState.get(field)
		held[field] = value.duplicate(true) if value is Dictionary else value
	GameState.fish_bags = {}
	GameState.fish_market = {}
	return held


func _put_back(held: Dictionary) -> void:
	for field: String in held:
		GameState.set(field, held[field])
	GameState.credits_changed.emit(GameState.credits)


func _frames(count: int) -> void:
	for frame: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


## The bag's one button that sells the rest of a kind, or null.
func _rest_button(ui: FishingUI) -> Button:
	var found: Array[Button] = _buttons(ui).filter(func(b: Button) -> bool: return b.text.begins_with("SELL THE OTHER") or b.text.begins_with("PRESS AGAIN"))
	return found[0] if found.size() == 1 else null


func test_a_bag_that_changes_between_the_presses_asks_again() -> String:
	var problems: Array[String] = []
	var held: Dictionary = _empty_bag()
	var me: String = GameState.local_player_id
	var kind: String = _plain(GameState, me)
	for stars: int in [3, 9, 6]:
		_give(GameState, me, kind, stars)
	var ui: FishingUI = FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
	await _frames(3)
	var before: int = GameState.credits
	# A fish lands: the second press comes before the screen could draw again.
	_rest_button(ui).pressed.emit()
	_give(GameState, me, kind, 5)
	_rest_button(ui).pressed.emit()
	await _frames(3)
	if GameState.credits != before or Fishing.fish_items(GameState, me).size() != 4:
		problems.append("The second press sold what the first did not show.")
	if _rest_button(ui) == null or not _rest_button(ui).text.begins_with("SELL THE OTHER %s" % SP811.integer(3)):
		problems.append("The list should show three others, not yet pressed.")
	else:
		# As many fish, but another one: the screen asks again by itself.
		_rest_button(ui).pressed.emit()
		var spare: String = str(Fishing.fish_items(GameState, me)[-1]["id"])
		Fishing.take_fish(GameState, me, spare)
		_give(GameState, me, kind, 1)
		await _frames(3)
		if ui._armed != null or not _rest_button(ui).text.begins_with("SELL THE OTHER") or not FishingUI.OUT_OF_DATE in ui._info.text:
			problems.append("Another total should reset the confirm and say so.")
		var pays: int = int(Fishing.quote(GameState, me, kind)["credits"])
		_rest_button(ui).pressed.emit()
		await _frames(1)
		_rest_button(ui).pressed.emit()
		await _frames(2)
		if GameState.credits != before + pays or Fishing.fish_items(GameState, me).size() != 1:
			problems.append("Two presses on an unchanged bag should sell.")
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_the_old_ones_line_does_not_sell_the_others() -> String:
	var problems: Array[String] = []
	var held: Dictionary = _empty_bag()
	var me: String = GameState.local_player_id
	var old: String = _give(GameState, me, DownstreamCase.OLD_ONE, 9)
	for stars: int in [6, 3]:
		_give(GameState, me, DownstreamCase.OLD_ONE, stars)
	GameState.downstream_state.marks = ["old_one", "ending"]
	GameState.downstream_state.old_one = {"player": me, "fish": old}
	var ui: FishingUI = FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
	await _frames(3)
	var rest: Button = _rest_button(ui)
	if rest == null or not rest.text.begins_with("SELL THE OTHER ONE") or rest.get_parent() != ui._sells[1].get_parent():
		problems.append("The button for the other one belongs on the best fish that is not the Old One.")
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_a_fishing_level_behind_the_bag_reprices_the_old_order() -> String:
	var held: Dictionary = _empty_bag()
	var me: String = GameState.local_player_id
	held["world_seed"] = GameState.world_seed
	held["player_skill_xp"] = GameState.player_skill_xp.duplicate(true)
	held["action_counts"] = GameState.action_counts.duplicate(true)
	var own: Dictionary = GameState.player_skill_xp.get_or_add(me, {})
	var problem: String = "No new level changed the order."
	for seed_number: int in range(1, 50):
		GameState.world_seed = seed_number
		own.fishing = 0
		var order: String = Fishing.todays_order(GameState, me)
		own.fishing = GameState.xp_for_level(60)
		if order == "" or Fishing.todays_order(GameState, me) == order:
			continue
		own.fishing = 0
		var id: String = _give(GameState, me, order)
		var ui: FishingUI = FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
		var before: String = ui._sellers[id].text
		_give(GameState, me, "tilapia")
		own.fishing = GameState.xp_for_level(60)
		GameState.skill_leveled.emit(me, Fishing.SKILL, 60)
		var shown: String = ui._sellers[id].text
		var sale: Dictionary = Fishing.sell(GameState, me, order, id, 1)
		problem = "" if sale.ok and shown != before and shown == "SELL  %s CR" % SP811.integer(sale.credits) else "The old order still showed %s for %s." % [shown, sale]
		ui.free()
		break
	_put_back(held)
	return problem


func test_a_landing_without_a_level_refreshes_the_open_bag() -> String:
	return await StateHelper.new()._with_state(func() -> String:
		var me: String = GameState.local_player_id
		GameState.fish_bags = {}
		GameState.fish_market = {}
		GameState.player_skill_xp[me] = {"fishing": GameState.xp_for_level(99)}
		var ui := FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
		var bite: Dictionary = {"ok": true, "spot": "farm_tank", "species": "tilapia"}
		var got: Dictionary = Fishing.reel(GameState, me, bite, 500)
		var id: String = "f%d" % GameState.fish_next_id
		await _frames(1)
		var shown: String = ui._sellers[id].text if ui._sellers.has(id) else ""
		ui.free()
		var sale: Dictionary = Fishing.sell(GameState, me, "tilapia", id, 1)
		if not got.ok or not sale.ok or shown != "SELL  %s CR" % SP811.integer(sale.credits):
			return "The open bag showed '%s' for the new catch: %s" % [shown, sale]
		return "")


func test_new_prices_leave_the_pad_where_it_was() -> String:
	var problems: Array[String] = []
	var held: Dictionary = _empty_bag()
	var me: String = GameState.local_player_id
	var kind: String = _plain(GameState, me)
	var mine: String = ""
	for stars: int in [9, 6, 3]:
		mine = _give(GameState, me, kind, stars)
	var ui: FishingUI = FishingUI.open_bag((Engine.get_main_loop() as SceneTree).root)
	await _frames(3)
	var view: Viewport = ui.get_viewport()
	ui._close.grab_focus()
	for time: int in 2:
		GameState.fish_market_changed.emit()
		await _frames(2)
		if view.gui_get_focus_owner() != ui._close:
			problems.append("New prices took the pad off CLOSE.")
	_rest_button(ui).grab_focus()
	GameState.fish_market_changed.emit()
	await _frames(2)
	if view.gui_get_focus_owner() != _rest_button(ui):
		problems.append("New prices took the pad off the button for the others.")
	# A better fish came in above: the pad stays on its own fish, twice in one frame too.
	ui._sells[2].grab_focus()
	_give(GameState, me, "gilded_koi", 7)
	GameState.fish_market_changed.emit()
	GameState.fish_market_changed.emit()
	await _frames(2)
	if view.gui_get_focus_owner() != ui._sells[3] or ui._sellers.get(mine) != ui._sells[3]:
		problems.append("The pad should stay on the same fish.")
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_the_bag_screen_sells_one_and_asks_twice_for_the_rest() -> String:
	var problems: Array[String] = []
	var tree: SceneTree = Engine.get_main_loop()
	var held: Dictionary = _empty_bag()
	var me: String = GameState.local_player_id
	var kind: String = _plain(GameState, me)
	for stars: int in [3, 9, 6]:
		_give(GameState, me, kind, stars)
	var top: String = _give(GameState, me, "gilded_koi", 7)
	# Enough fish to scroll, all of them cheaper.
	for cheap: String in ["brine_shrimp", "red_mud_minnow", "blind_cave_loach", "dripstone_loach", "whiteleg_shrimp", "canal_chub",
			"sump_crayfish", "red_claw_crayfish", "ford_dace", "aquifer_crab", "ghost_tetra", "ice_pool_copepod_swarm"]:
		_give(GameState, me, cheap, 1)
	var ui: FishingUI = FishingUI.open_bag(tree.root)
	for frame: int in 3:
		await tree.process_frame
	if (ui._rows.get_parent() as ScrollContainer).scroll_vertical != 0:
		problems.append("The bag should open on its first row.")
	var sells: Array[Button] = _buttons(ui).filter(func(b: Button) -> bool: return b.text.begins_with("SELL  "))
	if sells.size() != 16 or ui.get_viewport().gui_get_focus_owner() != ui._close:
		problems.append("Every fish should have a SELL button, with the pad safe on CLOSE.")
	var koi_price: int = int(Fishing.quote(GameState, me, "gilded_koi", top)["credits"])
	if sells.is_empty() or not SP811.integer(koi_price) in sells[0].text:
		problems.append("The best fish should come first, with today's price.")
	else:
		var before: int = GameState.credits
		sells[0].pressed.emit()
		await tree.process_frame
		if GameState.credits != before + koi_price or Fishing.fish_items(GameState, me).size() != 15:
			problems.append("SELL should sell the first fish for the price shown.")
		var rest: Array[Button] = _buttons(ui).filter(func(b: Button) -> bool: return b.text.begins_with("SELL THE OTHER"))
		if rest.size() != 1:
			problems.append("One kind has spare fish, %d buttons offer to sell them." % rest.size())
		else:
			before = GameState.credits
			var pays: int = int(Fishing.quote(GameState, me, kind)["credits"])
			rest[0].pressed.emit()
			await tree.process_frame
			if GameState.credits != before or not rest[0].text.begins_with("PRESS AGAIN"):
				problems.append("The first press should only ask again: %s" % rest[0].text)
			rest[0].pressed.emit()
			await tree.process_frame
			await tree.process_frame
			var left: Array[Dictionary] = Fishing.fish_items(GameState, me).filter(func(row: Dictionary) -> bool: return row["species"] == kind)
			if GameState.credits != before + pays or left.size() != 1 or int(left[0]["stars"]) != 9:
				problems.append("The second press should sell all but the best: %s" % [left])
			if not is_instance_valid(ui) or ui.get_viewport().gui_get_focus_owner() == null:
				problems.append("The pad lost its place after a sale.")
	ui.free()
	_put_back(held)
	return "\n".join(problems)


func test_the_pad_comes_back_to_the_fishing_panel_when_the_bag_closes() -> String:
	var problems: Array[String] = []
	var tree: SceneTree = Engine.get_main_loop()
	var ui: FishingUI = FishingUI.open_fishing(tree.root, "farm_tank")
	await tree.process_frame
	ui._again.visible = true
	ui._offer_again()
	if ui.get_viewport().gui_get_focus_owner() != ui._again:
		problems.append("The pad should start on CAST AGAIN.")
	for title: String in ["BAG AND SELL", "CATCH LOG"]:
		var opener: Array[Button] = _buttons(ui).filter(func(b: Button) -> bool: return b.text == title)
		opener[0].pressed.emit()
		var page: FishingUI = ui._over
		if page == null:
			problems.append("%s opened nothing." % title)
			continue
		for frame: int in 2:
			await tree.process_frame
		page._close.grab_focus()
		page.close()
		for frame: int in 2:
			await tree.process_frame
		if ui._over != null or ui.get_viewport().gui_get_focus_owner() != ui._again:
			problems.append("The pad was lost after %s closed." % title)
	ui.free()
	return "\n".join(problems)


## A guest's panel on the farm tank, with the host's answers faked by `answers`.
func _with_guest_panel(answers: Callable, body: Callable) -> String:
	var held: Dictionary = _empty_bag()
	var poles: Dictionary = GameState.fishing_poles.duplicate(true)
	var remote: Callable = FarmCommands.remote
	var guest: bool = FarmCommands.guest
	GameState.fishing_poles[GameState.local_player_id] = {"kind": "own", "color": "fern", "parts": {"rod": 95, "drag": 95, "rings": 95}}
	FarmCommands.guest = true
	FarmCommands.remote = answers
	var why: String = body.call()
	FarmCommands.guest = guest
	FarmCommands.remote = remote
	GameState.fishing_poles = poles
	_put_back(held)
	return why


func test_room_made_in_a_full_basket_brings_cast_again_back() -> String:
	var me: String = GameState.local_player_id
	return _with_guest_panel(func(_action: StringName, _args: Array) -> Variant: return {"ok": false, "reason": "Your fish basket is full."}, func() -> String:
		for i: int in Fishing.basket_limit(GameState.skill_level(Fishing.SKILL, me)):
			_give(GameState, me, _plain(GameState, me))
		var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, "farm_tank")
		ui.set_process(false)
		ui._offer_again()
		var why: String = "Cast Again showed with a full basket." if ui._again.visible else ""
		(GameState.fish_bags[me] as Dictionary).values()[0].pop_back()
		ui._offer_again()
		if not ui._again.visible:
			why = "Cast Again stayed hidden after making room."
		ui.free()
		return why)


func test_a_reel_waits_out_a_guests_sale() -> String:
	var asked: Array[StringName] = []
	return _with_guest_panel(func(action: StringName, _args: Array) -> Variant:
		asked.append(action)
		if action == &"fish_bite":
			return {"ok": true, "level": 1, "style": "steady", "difficulty": 0.5, "steady": 0, "smooth": 0, "special": false, "hot": false}
		return {"ok": true, "junk": "Bottle note: Surprise!"}, func() -> String:
		var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, "farm_tank")
		ui.set_process(false)
		var waiting: bool = FarmCommands._waiting
		FarmCommands._waiting = true  # a sale is out and not yet answered
		ui._playing = false
		ui._reel()
		var why: String = "" if ui._landing and not &"fish_reel" in asked else "A refused reel was not kept for later."
		FarmCommands._waiting = waiting
		ui._earliest = 0
		ui._process(0.0)
		if not &"fish_reel" in asked or not ui._info.text.begins_with("Bottle note"):
			why = "The catch was lost after the sale was answered."
		ui.free()
		return why)


func test_a_let_go_fish_shows_its_xp_once() -> String:
	var ui: FishingUI = FishingUI.open_fishing((Engine.get_main_loop() as SceneTree).root, "farm_tank")
	ui.set_process(false)
	ui._show_catch({"species": "tilapia", "name": "Tilapia", "length_cm": 30.0, "weight_kg": 1.0, "stars": 3,
		"value": 10, "let_go": true, "xp": 7})
	var shown: String = ui._info.text + ui._stamp.text
	ui.free()
	return "" if shown.count("XP") == 1 else "XP shown %d times: %s" % [shown.count("XP"), shown]


func test_most_from_forty_of_one_kind() -> String:
	var gs := _farm()
	var problems: Array[String] = []
	var before: int = gs.credits
	for i: int in 40:
		_give(gs, HOST, "canal_king", 10, 210)
	if gs.sell_fish("canal_king", "", 39, HOST).ok or Fishing.counter_quote(gs, HOST, "truck", "fish:canal_king").ok:
		problems.append("Legends must go one at a time by phone.")
	for row: Dictionary in Fishing.fish_items(gs, HOST):
		gs.sell_fish("canal_king", row.id, 1, HOST)
	if gs.credits - before != 21815:
		problems.append("Forty ten-star kings paid %d." % (gs.credits - before))
	return _done(gs, problems)
