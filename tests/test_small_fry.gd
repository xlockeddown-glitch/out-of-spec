extends RefCounted

const Helper := preload("res://tests/test_fishing.gd")
const ME: String = GameState.HOST_PLAYER_ID
const TANK: String = "farm_tank"
const WATERS: Array[String] = [TANK, Fishing.WEST_RIVER, Fishing.PUCKER_LAKE, "aquifer_pool", "frost_hole"]
const CLEAR: Dictionary = {"night": false, "storm": false, "season": "spring", "lake": false, "side": "open", "stage": 7}


func test_only_commons_share_their_roll() -> String:
	var rng: RandomNumberGenerator = Helper.new()._rng(816)
	var seen: Dictionary = {}
	for spot: String in WATERS:
		var common: int = 0
		var tiny: int = 0
		var tiers: Dictionary = {}
		for id: String in Fishing.eligible(spot, 99):
			if Fishing.species(id).get("page") == "fry":
				return "Fry added tier weight at " + spot
			tiers.get_or_add(Fishing.species(id).rarity, []).append(id)
		for i: int in 4000:
			var before: int = rng.state
			var tier: String = Fishing.roll_tier(tiers, 99, 7, rng)
			rng.state = before
			var id: String = Fishing.pick_species(spot, 99, rng, {}, 7)
			var rec: Dictionary = Fishing.species(id)
			if rec.rarity != tier:
				return "Changed a %s roll at %s into %s" % [tier, spot, id]
			common += int(tier == "common")
			if rec.get("page") == "fry":
				seen[id] = true
				tiny += 1
				if not spot in rec.spots:
					return "Wrong water for " + id
		if common == 0 or absf(float(tiny) / common - 0.28) > 0.04:
			return "%d fry in %d commons at %s" % [tiny, common, spot]
	return "" if seen.size() == 8 else "Missing fry: %s" % [seen]


func test_promises_and_sour_water() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	var order: String = Fishing.todays_order(farm, ME)
	var why: String = ""
	if order == "" or not Fishing.promised_bite(farm, ME, order, Fishing.species(order).spots[0], 1):
		why = "Unprotected daily order"
	farm.pucker_state.mark = "met"
	if not Fishing.promised_bite(farm, ME, "pucker_dace", Fishing.PUCKER_LAKE, 1):
		why = "Lost Odile's sample"
	farm.downstream_state.marks.append("fish")
	farm.fish_log[ME] = {"canal_chub": {"count": 10}}
	if not Fishing.promised_bite(farm, ME, "meltwater_bleak", Fishing.WEST_RIVER, 1):
		why = "Lost a river hint"
	var rng: RandomNumberGenerator = helper._rng(19)
	for i: int in 100:
		if Fishing.with_fry("tilapia", TANK, 30, {}, rng, true) != "tilapia":
			why = "A fry took a promise"
		for here: Dictionary in [{"stage": 6}, {"stage": 7, "side": "refuge"}]:
			if Fishing.with_fry("pucker_dace", Fishing.PUCKER_LAKE, 30, here, rng, false) != "pucker_dace":
				why = "Kept a fish from sour water"
	helper._done(farm)
	return why


func test_fry_pay_and_keep_their_own_first_catch() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	var why: String = ""
	for key: StringName in Fishing.page_ids("fry"):
		var id: String = key
		var rec: Dictionary = Fishing.species(id)
		if Fishing.value_of(id, 0, 1) < 2 or Fishing.value_of(id, 1, 10) > 6 or rec.card.is_empty():
			why = "Price or card for " + id
		var bite: Dictionary = {"ok": true, "spot": rec.spots[0], "species": id, "style": "easy"}
		for n: int in 2:
			var got: Dictionary = Fishing.reel(farm, ME, bite, 250, helper._rng(4))
			if got.xp != (32 if n == 0 else 2) or got.bag.size() != n + 1:
				why = "Wrong payment or bag for %s: %s" % [id, got]
		if Fishing.can_be_ordered(farm, ME, id) or (rec.spots[0] == Fishing.PUCKER_LAKE and Fishing.sold_key(id) != "pucker"):
			why = "Wrong market group for " + id
	helper._done(farm)
	return why


func test_a_finished_old_log_stays_finished() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	for id: StringName in Fishing.all_species_ids():
		if Fishing.species(id).get("page") != "fry":
			Fishing.record_catch(farm, ME, helper._catch(id, 3, 10))
	farm.fish_paid[ME] = {"fish_log_complete": true}
	var loaded := helper._state()
	var why: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	if loaded.fish_log.get(ME, {}).size() != 77 or Fishing.species_found(loaded, ME) != 55 or Fishing.species_ids().size() != 55:
		why = "An old log lost its full row"
	elif not loaded.fish_paid[ME].has("fish_log_complete"):
		why = "Lost the old award"
	helper._done(loaded)
	helper._done(farm)
	return why
