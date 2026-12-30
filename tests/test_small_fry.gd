extends RefCounted

const Helper := preload("res://tests/test_fishing.gd")
const ME: String = GameState.HOST_PLAYER_ID
const TANK: String = "farm_tank"
const WATERS: Array[String] = [TANK, Fishing.WEST_RIVER, Fishing.FORD_POOL, Fishing.PUCKER_LAKE, "aquifer_pool", "frost_hole"]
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


func test_two_lines_hook_the_old_one_but_only_one_lands_it() -> String:
	return _two_lines(false)


func test_the_second_angler_with_a_full_basket_releases_the_swapped_fish() -> String:
	return _two_lines(true)


func _two_lines(full: bool) -> String:
	var link := Link.new()
	return link._play(func(farm: Node, guest: Node) -> String:
		var friend: String = guest.commands.state.local_player_id
		var limit := Fishing.basket_limit(farm.skill_level(Fishing.SKILL, ME))
		if full:
			var helper := Helper.new()
			for _i: int in limit:
				Fishing.record_catch(farm, ME, helper._catch("tilapia", 2, 10))
		farm.quest_state["the_old_one"] = {"accepted": GameClock.get_day_index(), "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
		var lake: Vector3 = WestRiver.LINE[-1]
		for who: String in [ME, friend]:
			link._walk(who, Vector2(lake.x, lake.y))
			farm.fishing_poles[who] = {"kind": "spare"}
			if not farm.fish_bite(Fishing.WEST_RIVER, who).ok or farm._fish_bites[who].species != DownstreamCase.OLD_ONE:
				return "Both lines should hook the Old One."
			farm._fish_bites[who].t -= Fishing.MIN_REEL_MSEC
		var first: Dictionary = farm.fish_reel(900, friend)
		var next: Dictionary = farm.fish_reel(900, ME)
		if not first.ok or first.species != DownstreamCase.OLD_ONE or not DownstreamCase.still_held(farm):
			return "The first catch should be the quest fish."
		if not next.ok or next.species == DownstreamCase.OLD_ONE or Fishing.species(next.species).rarity != "common":
			return "The other line should land an ordinary fish."
		if full:
			if not next.get("released", false) or next.bag != [] or Fishing.basket_count(farm, ME) != limit:
				return "The second angler should let the ordinary fish go when the basket is full."
			return ""
		return "" if not farm.fish_bags[ME].has(DownstreamCase.OLD_ONE) and Fishing.basket_count(farm, ME) == 1 else "A second quest fish reached the basket.")


func test_guest_off_reels_use_one_round_and_leave_the_hosts_line_alone() -> String:
	var saved_mode := MinigameSettings.mode()
	MinigameSettings.set_mode(MinigameSettings.Mode.SHARP)
	var link := Link.new()
	var problem := link._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		for player: String in [ME, who]:
			farm.fishing_poles[player] = {"kind": "spare"}
			link._walk(player, WestRiver.bridge_at())
		var spot := Fishing.WEST_RIVER
		if not farm.fish_bite(Fishing.cast_request(spot, MinigameSettings.mode()), ME).ok:
			return "Host could not cast."
		if farm._fish_bites[ME].mode != MinigameSettings.Mode.SHARP:
			return "The host's cast should use Sharp."
		# Three rounds, so the last 11 s reel is inside the host's limit whatever was rolled.
		farm._fish_bites[ME].style = "steady"
		farm._fish_bites[ME].special = false
		var mine: Dictionary = farm._fish_bites[ME].duplicate()
		var request := Fishing.cast_request(spot, MinigameSettings.Mode.OFF)
		var before: int = farm.skill_xp("fishing", who)
		for attempt: Array in [[2000, 1000], [11000, 750], [2000, 750]]:
			farm._fish_last_bite.erase(who)
			if not link._ask(guest, &"fish_bite", [request]).ok:
				return "Guest could not cast."
			farm._fish_bites[who].t -= attempt[0]
			var got: Dictionary = link._ask(guest, &"fish_reel", [attempt[1]])
			var valid: bool = attempt == [2000, 750]
			if got.ok != valid or (farm.skill_xp("fishing", who) > before) != valid:
				return "Wrong result or reward for an Off reel %s." % [attempt]
			if farm._fish_bites.get(ME) != mine:
				return "The guest changed the host's line."
		farm._fish_bites[ME].t -= 11000
		return "" if farm.fish_reel(1000, ME).ok else "The guest's score or time limit reached the host.")
	MinigameSettings.set_mode(saved_mode)
	return problem


func test_guest_slip_uses_the_anglers_mode() -> String:
	var link := Link.new()
	return link._play(func(farm: Node, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		var spot := Fishing.PUCKER_LAKE
		farm.fishing_poles[who] = {"kind": "spare"}
		link._walk(who, PuckerLook.DOCK_AT)
		for id: String in Fishing.eligible(spot, 1, Fishing.water(farm, who, spot)):
			Fishing.record_catch(farm, who, Helper.new()._catch(id, 2, 9))
		var host_mode := MinigameSettings.mode()
		var mode := MinigameSettings.Mode.STANDARD if host_mode in [MinigameSettings.Mode.RELAXED, MinigameSettings.Mode.OFF] else MinigameSettings.Mode.RELAXED
		var cast := 6
		var day := GameClock.get_day_index()
		while Fishing.slip_line(farm.world_seed, who, day, cast, 0, host_mode, "common", true, false) == "" \
				or Fishing.slip_line(farm.world_seed, who, day, cast, 0, mode, "common", true, false) != "":
			cast += 1
		farm.action_counts[who] = {"fish_cast": {"count": cast - 1, "xp": 0}}
		var invalid: Dictionary = link._ask(guest, &"fish_bite", [Fishing.cast_request(spot, 99)])
		if invalid.ok or farm.action_count("fish_cast", who) != cast - 1:
			return "An invalid setting took a cast."
		var reply: Dictionary = link._ask(guest, &"fish_bite", [Fishing.cast_request(spot, mode)])
		return "" if reply.ok and farm._fish_bites.has(who) else "The host's setting slipped the guest's line.")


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
		while Fishing.slip_line(farm.world_seed, who, GameClock.get_day_index(), cast, 0, MinigameSettings.Mode.STANDARD, "common", true, false) == "":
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


## The real screen over a real link. The first cast slips and its reply comes after the guest gave up.
func test_a_timed_out_cast_keeps_what_the_slip_kept() -> String:
	return await Pages.new()._with_state(func() -> String:
		var remote: Callable = FarmCommands.remote
		var link := Link.new()
		var why: String = link._play(func(farm: Node, guest: Node) -> String:
			return _time_out(link, farm, guest))
		FarmCommands.guest = false
		FarmCommands.remote = remote
		return why)


func _time_out(link: RefCounted, farm: Node, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var spot: String = Fishing.PUCKER_LAKE
	farm.fishing_poles[who] = {"kind": "spare"}
	link._walk(who, PuckerLook.DOCK_AT)
	for id: String in Fishing.eligible(spot, 1, Fishing.water(farm, who, spot)):
		Fishing.record_catch(farm, who, Helper.new()._catch(id, 2, 9))
	var cast: int = 6
	while Fishing.slip_line(farm.world_seed, who, GameClock.get_day_index(), cast, 0, MinigameSettings.mode(), "common", true, false) == "":
		cast += 1
	farm.action_counts[who] = {"fish_cast": {"count": cast - 1, "xp": 0}}
	farm._angling[who] = {"spot": spot, "streak": 4}
	var xp: int = farm.skill_xp("fishing", who)
	FarmCommands.remote = guest._ask
	FarmCommands.guest = true
	var ui := FishingUI.new()
	ui._spot = spot
	var why: String = _late_casts(link, farm, guest, ui, who, cast, xp)
	ui.free()
	return why


func _late_casts(link: RefCounted, farm: Node, guest: Node, ui: FishingUI, who: String, cast: int, xp: int) -> String:
	# Opening the screen is the first cast.
	var open: Callable = func() -> void:
		(Engine.get_main_loop() as SceneTree).root.add_child(ui)
		ui.set_process(false)
	if not _give_up(link, farm, guest, ui, open, who, cast):
		return "The slipped cast did not time out: %s" % ui._info.text
	if farm._angling[who].streak != 4 or farm.skill_xp("fishing", who) != xp + 1 or farm._fish_bites.has(who):
		return "A late slip should keep the streak and pay 1 XP once: %s" % [farm._angling[who]]
	# The next cast works, is a new one, and still shows the streak.
	farm._fish_last_bite[who] -= Fishing.QUICK_MSEC + 10
	FarmCommands.guest = true
	ui._cast()
	link._both(func() -> bool: return ui._playing)
	if not ui._playing or not ui._hot or farm.action_count("fish_cast", who) != cast + 1 or farm.skill_xp("fishing", who) != xp + 1:
		return "Stuck after a late slip: %s" % ui._info.text
	# A late reply about a hooked fish: it gets away, with the streak.
	farm.fish_cancel(who)
	farm._angling[who].streak = 4
	farm._fish_last_bite.erase(who)
	if not _give_up(link, farm, guest, ui, ui._cast, who, cast + 2):
		return "The hooked cast did not time out: %s" % ui._info.text
	if farm._angling[who].streak != 0 or farm._fish_bites.has(who) or farm.skill_xp("fishing", who) != xp + 1:
		return "A late bite should clear the line and the streak"
	return ""


## Casts, lets the host settle it, and has the guest's wait run out with the reply unread.
func _give_up(link: RefCounted, farm: Node, guest: Node, ui: FishingUI, start: Callable, who: String, cast: int) -> bool:
	for end: Dictionary in link._host_end._links.values():
		end.tokens = float(link.SessionScript.BURST)
	guest.answer_timeout_ms = -1
	FarmCommands.guest = true
	start.call()
	FarmCommands.guest = false
	for i: int in 500:
		guest._peer.poll()
		link._host_end.poll()
		OS.delay_msec(1)
		if farm.action_count("fish_cast", who) == cast and guest._peer.get_available_packet_count() > 0:
			break
	if not guest._asks.has(guest._last_number) or farm.action_count("fish_cast", who) != cast:
		return false
	FarmCommands.guest = true
	guest.poll()
	var gave_up: bool = ui._info.text.begins_with("No reply") and ui._again.visible
	guest.answer_timeout_ms = 3000
	var cancelled: int = guest._last_number
	link._both(func() -> bool: return not guest._asks.has(cancelled))
	return gave_up and farm.action_count("fish_cast", who) == cast


## The same budget through the bite a player really gets. The old pick reads the same seed.
func test_real_bites_keep_the_budget_and_easy_commons_can_slip() -> String:
	var helper := Helper.new()
	var farm := helper._state()
	var day: float = GameClock.elapsed_days
	GameClock.elapsed_days = GameClock.elapsed_at_hour(7, 8.0)
	farm.world_seed = 816
	farm.downstream_state.marks.append("fish")
	farm.fish_log[ME] = {}
	for id: StringName in Fishing.all_species_ids():
		farm.fish_log[ME][String(id)] = {"count": 1, "best_cm": 1.0, "best_kg": 0.1, "best_stars": 1}
	var issues: Array[String] = []
	for spot: String in [TANK, Fishing.WEST_RIVER]:
		for level: int in [1, 10, 30]:
			farm.action_counts[ME] = {}
			farm._angling[ME] = {}
			var size_roll: RandomNumberGenerator = helper._rng(2026)
			var before := Vector2.ZERO
			var after := Vector2.ZERO
			var easy: int = 0
			for cast: int in range(1, 2001):
				farm.player_skill_xp[ME] = {"fishing": farm.xp_for_level(level)}  # A slip's XP must not change the level.
				var old := RandomNumberGenerator.new()
				old.seed = ZoneDepth.stream(farm.world_seed, "bite_" + ME, cast, GameClock.get_day_index())
				var id: String = Fishing.base_pick(spot, level, old, Fishing.water(farm, ME, spot), 0)
				var bite: Dictionary = Fishing.bite(farm, ME, spot)
				if bite.style == "junk":
					continue
				var state: int = size_roll.state
				before += _pay(farm, spot, level, id, size_roll)
				if Fishing.settle_slip(farm, ME, bite).is_empty():
					size_roll.state = state
					after += _pay(farm, spot, level, bite.species, size_roll)
				else:
					after.y += 1
					easy += int(bite.style == "easy" and Fishing.species(bite.species).get("page") != "fry")
			var drop: Vector2 = Vector2.ONE - after / before
			print("Real bites %s %d drops %.1f %.1f, %d easy slips" % [spot, level, drop.x * 100, drop.y * 100, easy])
			if drop.x < 0.10 or drop.x > 0.20 or drop.y > 0.15:
				issues.append("%s level %d outside budget: %s" % [spot, level, drop])
			if (easy > 0) != (level >= 11):
				issues.append("%s level %d had %d easy slips" % [spot, level, easy])
	GameClock.elapsed_days = day
	helper._done(farm)
	return "\n".join(issues)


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
		var reduced: bool = GameSettings.reduced_effects()
		for still: bool in [true, false]:
			GameSettings.set_reduced_effects(still)
			ui._splash = 0.5
			var first: float = ui._splash_step()
			ui._splash = 0.1
			if is_equal_approx(first, ui._splash_step()) != still:
				why = "The splash should move only without reduced effects"
		GameSettings.set_reduced_effects(reduced)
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
