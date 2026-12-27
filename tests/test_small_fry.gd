extends RefCounted

const Helper := preload("res://tests/test_fishing.gd")
const ME: String = GameState.HOST_PLAYER_ID
const TANK: String = "farm_tank"
const WATERS: Array[String] = [TANK, Fishing.WEST_RIVER, Fishing.PUCKER_LAKE, "aquifer_pool", "frost_hole"]
const CLEAR: Dictionary = {"night": false, "storm": false, "season": "spring", "lake": false, "side": "open", "stage": 7}


func test_only_commons_share_their_roll() -> String:
	var weights: Dictionary = {"common": 60, "uncommon": 25, "rare": 12, "legendary": 3}
	for tier: String in weights:
		if Fishing.rarity_weight(tier) != float(weights[tier]):
			return "Changed the old weight for " + tier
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


func test_slip_rates_spacing_and_protections() -> String:
	for mode: int in MinigameSettings.Mode.values():
		var last: int = 0
		var count: int = 0
		var lines: Dictionary = {}
		for cast: int in range(1, 28001):
			var line: String = Fishing.slip_line(816, ME, 1, cast, last, mode, "common", true, false)
			if line == "":
				continue
			if cast <= 5 or (last > 0 and cast - last <= 6):
				return "Slipped too soon at %d after %d" % [cast, last]
			if Fishing.slip_line(816, ME, 1, cast, last, mode, "uncommon", true, false) != line:
				return "The same roll changed"
			if Fishing.slip_line(816, ME, 1, cast, last, mode, "common", true, true) != "":
				return "A promised bite slipped"
			for tier: String in ["rare", "legendary"]:
				if Fishing.slip_line(816, ME, 1, cast, last, mode, tier, true, false) != "":
					return "Lost a " + tier
			if Fishing.slip_line(816, ME, 1, cast, last, mode, "common", false, false) != "":
				return "Lost a first catch"
			lines[line] = true
			count += 1
			last = cast
		var target: int = 1000 if mode in [MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF] else 2000
		if absi(count - target) > 100 or lines.size() != 8:
			return "Mode %d gave %d misses and %d lines" % [mode, count, lines.size()]
	return ""


func test_daily_order_on_a_slip_roll_and_saved_spacing() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	var id: String = Fishing.todays_order(farm, ME)
	var spot: String = Fishing.species(id).spots[0]
	Fishing.record_catch(farm, ME, helper._catch(id, 3, 10))
	var cast: int = 6
	while Fishing.slip_line(farm.world_seed, ME, GameClock.get_day_index(), cast, 0, MinigameSettings.mode(), "common", true, false) == "":
		cast += 1
	farm.action_counts[ME] = {"fish_cast": {"count": cast, "xp": 0}}
	farm._angling[ME] = {"spot": spot, "streak": 4}
	var rolled: Dictionary = {"ok": true, "species": id, "spot": spot, "style": "steady", "hot": true,
		"promised": Fishing.promised_bite(farm, ME, id, spot, 1)}
	var why: String = ""
	if not Fishing.settle_slip(farm, ME, rolled).is_empty():
		why = "Today's order slipped"
	rolled.promised = false
	if not Fishing.settle_slip(farm, ME, rolled).get("slip", false):
		why = "The same ordinary bite should slip"
	var loaded := helper._state()
	var problem: String = loaded.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
	if problem != "" or loaded.action_count("fish_last_escape", ME) != cast or loaded.action_count("fish_cast", ME) != cast:
		why = "Lost safe casts on load. " + problem
	helper._done(loaded)
	helper._done(farm)
	return why


const Link := preload("res://tests/test_pucker_fishing_coop.gd")


func test_slip_keeps_the_streak_and_pays_only_once() -> String:
	var link := Link.new()
	return link._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for player: String in [ME, who]:
			farm.fishing_poles[player] = {"kind": "spare"}
			link._walk(player, PuckerLook.DOCK_AT)
		# All bites here are ordinary releases. The host has a fish on while the guest slips.
		var spot: String = Fishing.PUCKER_LAKE
		for id: String in Fishing.eligible(spot, 1, Fishing.water(farm, who, spot)):
			Fishing.record_catch(farm, who, Helper.new()._catch(id, 2, 9))
		if not farm.fish_bite(spot, ME).ok:
			return "Host could not cast"
		var cast: int = 6
		while Fishing.slip_line(farm.world_seed, who, GameClock.get_day_index(), cast, 0, MinigameSettings.mode(), "common", true, false) == "":
			cast += 1
		farm.action_counts[who] = {"fish_cast": {"count": cast - 1, "xp": 0}}
		farm._angling[who] = {"spot": spot, "streak": 4}
		var before: Dictionary = farm.farm_to_dict().duplicate(true)
		var xp: int = farm.skill_xp("fishing", who)
		var reply: Dictionary = link._ask(guest, &"fish_bite", [spot])
		if not reply.get("slip", false) or reply.reason not in Fishing.SLIPS or reply.has("species") or not reply.hot:
			return "Missing guest splash: %s" % reply
		if farm._angling[who].streak != 4 or farm._fish_bites.has(who) or not farm._fish_bites.has(ME):
			return "A slip broke the streak or changed another line"
		farm._fish_last_bite[who] -= Fishing.QUICK_MSEC + 10
		guest._last_number -= 1
		if link._ask(guest, &"fish_bite", [spot]) != reply or farm.action_count("fish_cast", who) != cast:
			return "The duplicate rolled again"
		if farm.fish_reel(1000, who).ok or farm.skill_xp("fishing", who) != xp + 1 or guest.commands.state.skill_xp("fishing", who) != xp + 1:
			return "A slip must pay just 1 XP"
		var after: Dictionary = farm.farm_to_dict()
		for key: String in before:
			if key not in ["player_skill_xp", "action_counts"] and after[key] != before[key]:
				return "The slip changed " + key
		if not link._ask(guest, &"fish_bite", [spot]).ok or farm._angling[who].has("quick"):
			return "The next bite was not early"
		return "")


## Paired casts on a calm spring bank, repeat catches at 75% quality.
## Compare the card value before market steps. Use the same size and junk rolls.
func test_balance_per_cast() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	farm.fish_log[ME] = {}
	var issues: Array[String] = []
	for spot: StringName in Fishing.spot_ids():
		for level: int in [1, 10, 30]:
			if Fishing.gate_reason(spot, level) != "":
				print("Balance ", spot, " ", level, " locked")
				continue
			var rng: RandomNumberGenerator = helper._rng(816)
			var fry_roll: RandomNumberGenerator = helper._rng(8160)
			var size_roll: RandomNumberGenerator = helper._rng(2026)
			var last: int = 0
			var junk: bool = false
			var before := Vector2.ZERO
			var after := Vector2.ZERO
			for cast: int in range(1, 2001):
				var id: String = Fishing.base_pick(spot, level, rng, CLEAR, 0)
				var tier: String = Fishing.species(id).rarity
				var now: String = Fishing.with_fry(id, spot, level, CLEAR, fry_roll, cast <= 3)
				junk = cast > 3 and not junk and tier in ["common", "uncommon"] and rng.randi_range(1, 21) == 1
				if junk:
					continue
				var state: int = size_roll.state
				before += _pay(farm, spot, level, id, size_roll)
				if Fishing.slip_line(816, ME, 1, cast, last, MinigameSettings.Mode.STANDARD, tier, true, false) != "":
					after.y += 1
					last = cast
				else:
					size_roll.state = state
					after += _pay(farm, spot, level, now, size_roll)
			var drop: Vector2 = Vector2.ONE - after / before
			print("Balance %s %d CR %.2f %.2f XP %.2f %.2f drops %.1f %.1f" % [spot, level,
				before.x / 2000, after.x / 2000, before.y / 2000, after.y / 2000, drop.x * 100, drop.y * 100])
			if spot in [TANK, Fishing.WEST_RIVER] and (drop.x < 0.10 or drop.x > 0.20 or drop.y > 0.15):
				issues.append("%s level %d outside budget" % [spot, level])
	helper._done(farm)
	return "\n".join(issues)


func _pay(farm: Node, spot: String, level: int, id: String, rng: RandomNumberGenerator) -> Vector2:
	var got: Dictionary = Fishing.roll_catch(id, 0.75, level, rng)
	var xp: int = 0
	for source: String in Fishing.xp_sources_for(farm, ME, got, spot, false):
		xp += int(DataManager.get_record(&"skills", source, "xp_sources").xp)
	return Vector2(got.value, xp)


func test_all_portraits_and_only_found_fry_in_the_log() -> String:
	for id: StringName in Fishing.all_species_ids():
		if FishPictures.picture(id) == FishPictures.OUTLINE:
			return "Missing fish picture for " + String(id)
	var helper := Helper.new()
	var farm := helper._state()
	Fishing.record_catch(farm, ME, helper._catch("dust_bunny", 3, 4))
	var rows: Array[Dictionary] = Notebook.small_fry(farm, ME)
	var why: String = ""
	if rows.size() != 1 or rows[0].name != "Dust bunny" or not rows[0].text.ends_with(Fishing.species("dust_bunny").card):
		why = "Only the caught fry should be in the notebook"
	if not Notebook.small_fry(farm, "player_2").is_empty():
		why = "A friend saw the wrong page"
	helper._done(farm)
	return why


const Pages := preload("res://tests/test_planboard_kestrel_ui.gd")


func test_splash_before_the_bar_and_quiet_repeat_card() -> String:
	return await Pages.new()._with_state(func() -> String:
		var remote: Callable = FarmCommands.remote
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, _args: Array) -> Variant:
			return {"ok": false, "slip": true, "escaped": true, "reason": Fishing.SLIPS[0], "hot": true}
		var root: Window = (Engine.get_main_loop() as SceneTree).root
		var ui := FishingUI.open_fishing(root, TANK)
		ui.set_process(false)
		var why: String = ""
		if ui._playing or ui._bar != null or not ui._hot or ui._splash <= 0 or not Fishing.SLIPS[0] in ui._info.text:
			why = "A splash should come before any fight"
		ui._process(0.6)
		if not ui._again.has_focus():
			why = "Missing focus after a slip"
		var fish: Dictionary = {"species": "dome_button", "name": "Dome button", "new": true, "xp": 32,
			"length_cm": 2.5, "weight_kg": 0.003, "stars": 3, "value": 5}
		ui._show_catch(fish)
		if not "New!" in ui._stamp.text or not "3 g" in ui._info.text:
			why = "Missing first catch"
		ui._reset_card()
		fish.new = false
		fish.xp = 2
		ui._show_catch(fish)
		if ui._stamp.text != "" or ui._picture.scale != Vector2.ONE or ui._info.text != "Dome button   5 CR   +2 XP":
			why = "Long repeat card"
		ui.free()
		FarmCommands.guest = false
		FarmCommands.remote = remote
		return why)
