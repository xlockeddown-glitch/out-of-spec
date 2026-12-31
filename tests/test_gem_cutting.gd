extends "res://tests/coop_farm.gd"
## Cleaning and cutting a gem: the gauge, the grade, the price, saves and co-op.

const ME := GameState.HOST_PLAYER_ID
const DOMES: Array[String] = ["star_sapphire", "cats_eye", "opal"]

var _commands: Node


func _stone(gem: String, carat_tenths: int = 30, clarity: int = 500, day: int = 3) -> Dictionary:
	return {"gem": gem, "carat_tenths": carat_tenths, "clarity": clarity, "place": "mine_crawl", "day": day}


func _ready(row: Dictionary) -> Dictionary:
	row["clean"] = true
	row["named"] = row.gem
	return row


## Runs `body` on a farm that owns the angle block, with the host in the dome.
func _with(body: Callable, owned: bool = true) -> String:
	var held: Array = [GameClock.elapsed_days, FarmCommands.guest]
	var beds: Array[String] = CoopBeds.in_bed.duplicate()
	GameClock.elapsed_days = GameClock.elapsed_at_hour(5, 8.0)
	FarmCommands.guest = false
	var gs: GameStateScript = GameStateScript.new()
	_commands = CommandsScript.new()
	_commands.state = gs
	gs.build_registry()
	gs.set_world_seed(2026)
	gs.reset_credibility()
	gs.credits = 5000
	gs.crystal_ore = 50
	gs.tier1_unlocked = true
	gs.lab_xp = gs.xp_for_level(20)
	gs.player_places[ME] = [ZonePresence.DOME, 0]
	var problem: String = gs.buy_standard(GemCutting.BLOCK_ID) if owned else ""
	if problem == "":
		if owned:
			gs.calibrate(GemCutting.ID)
		problem = body.call(gs)
	_commands.free()
	gs.free()
	CoopBeds.in_bed.assign(beds)
	GameClock.elapsed_days = held[0]
	FarmCommands.guest = held[1]
	return problem


func _hold(gs: GameStateScript, row: Dictionary, who: String = ME) -> Dictionary:
	gs.gem_state[who] = {"stones": [row]}
	return row


func _cut(row: Dictionary, style: String = "bright", setting: int = -1, polish: int = 100) -> String:
	var at: int = (0 if GemCutting.domed(row.gem) else GemCutting.setting_for(row.gem)) if setting < 0 else setting
	return _commands.execute(ME, &"cut_gem", [0, Gems.stamp(row), style, at, polish])


func test_data_is_sound() -> String:
	var book: Dictionary = GemCutting.numbers()
	if float(Gems.data().clean_bonus_pct) != 5.0 or not is_equal_approx(float(Gems.data().cut_low), 1.8) or not is_equal_approx(float(Gems.data().cut_high), 3.0):
		return "The price line is not the one that was checked."
	var bands: Array = book.grade_at
	if book.grade_words != ["dull", "fair", "bright", "brilliant"] or bands.size() != 4:
		return "The grade words are not the four that were checked."
	for i: int in 4:
		if int(bands[i]) != [0, 40, 60, 80][i]:
			return "Grade word %d starts at %s." % [i, bands[i]]
	for grade: int in [0, 39, 40, 59, 60, 79, 80, 100]:
		var expect: String = "dull" if grade < 40 else "fair" if grade < 60 else "bright" if grade < 80 else "brilliant"
		if GemCutting.word(grade) != expect:
			return "Grade %d reads %s." % [grade, GemCutting.word(grade)]
	if GemCutting.too_small() != "Another cut would leave less than 0.3 carats. This stone stays as it is.":
		return "The small-stone line moved."
	for id: String in Gems.data().gems:
		var spec: Dictionary = Gems.data().gems[id]
		if GemCutting.domed(id) != (id in DOMES):
			return "%s is domed the wrong way." % id
		if id in DOMES:
			continue
		var mid: float = (float(spec.index_low) + float(spec.index_high)) / 2.0
		var best: float = float(book.crown) - (mid - float(book.reference_index)) * float(book.index_slope)
		var crit: float = rad_to_deg(asin(1.0 / float(spec.index_low)))
		if not is_equal_approx(GemCutting.best_angle(id), best) or best <= crit:
			return "%s cuts at %.3f, under its critical angle %.3f." % [id, best, crit]
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(GemCutting.ID)
		var block: DriftingSensor = gs.get_sensor(GemCutting.BLOCK_ID)
		var gauge_days: float = unit.mpe / unit.daily_drift_rate
		var block_days: float = block.mpe / block.daily_drift_rate
		if unit.resolution != 0.1 or unit.mpe != 0.3 or unit.as_left_residual != 0.02 or gauge_days < 9.0 or gauge_days > 11.0:
			return "The gauge's figures are wrong. It lasts %.1f days." % gauge_days
		if unit.calibrated_by != GemCutting.BLOCK_ID or unit.error_unit != "degrees" or block.error_unit != "degrees":
			return "The gauge is not checked against its block in degrees."
		if block.tier != 1 or block.price_credits != 250 or block.price_ore != 2 or block.seller != "bram" or block_days < 110.0 or block_days > 130.0:
			return "The block is not priced or paced like the carat weights."
		if unit.display_name != "Facet Angle Gauge" or block.display_name != "Angle Block":
			return "The names on the two instruments changed."
		return "")


func test_a_checked_gauge_cuts_every_faceted_gem() -> String:
	return _with(func(gs: GameStateScript) -> String:
		for gem: String in Gems.data().gems:
			if gem in DOMES:
				continue
			for style: String in ["large", "bright"]:
				var row: Dictionary = _hold(gs, _ready(_stone(gem, 30)))
				var said: String = _cut(row, style)
				var kept: int = GemCutting.kept(30, style, false)
				var cap: int = 80 if style == "large" else 100
				if said != GemCutting.answer(kept, cap) or row.cut_tenths != kept or row.cut_grade != cap or row.carat_tenths != 30:
					return "%s %s came back '%s' at %s." % [gem, style, said, row]
		return "")


func test_drift_dulls_a_cut_and_calibrating_fixes_it() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(GemCutting.ID)
		unit.error = 0.5
		unit.reference_offset = 0.5
		var hidden: Dictionary = _hold(gs, _ready(_stone("ruby", 30)))
		var hidden_said: String = _cut(hidden)
		if not hidden_said.begins_with("The stone is now") or hidden.cut_grade >= 100:
			return "A hidden error still cut a perfect stone: '%s'." % hidden_said
		var shown: Dictionary = _hold(gs, _ready(_stone("ruby", 30, 501)))
		unit.reference_offset = 0.0
		var shown_said: String = _cut(shown)
		if not shown_said.begins_with("The stone is now") or shown.cut_grade != hidden.cut_grade:
			return "The cut followed the error the player can see."
		var corrected: Dictionary = _hold(gs, _ready(_stone("ruby", 30, 502)))
		if _cut(corrected, "bright", GemCutting.setting_for("ruby") + 5) != GemCutting.answer(18, 100):
			return "Adding the positive error to the setting did not restore the true angle."
		unit.error = unit.max_error
		unit.reference_offset = 0.0
		var dull: Dictionary = _hold(gs, _ready(_stone("emerald", 30)))
		var dull_said: String = _cut(dull)
		if not dull_said.begins_with("The stone is now") or dull.cut_grade >= 100:
			return "A drifted gauge still cut '%s'." % dull_said
		gs.calibrate(GemCutting.ID)
		var fixed: Dictionary = _hold(gs, _ready(_stone("emerald", 30, 501)))
		if _cut(fixed) != GemCutting.answer(GemCutting.kept(30, "bright", false), 100):
			return "Calibrating did not restore a perfect cut."
		return "")


func test_a_domed_gem_ignores_the_gauge() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var unit: DriftingSensor = gs.get_sensor(GemCutting.ID)
		for gem: String in DOMES:
			var calm: Dictionary = _hold(gs, _ready(_stone(gem, 40)))
			unit.error = 0.0
			if _cut(calm, "bright", 0) != GemCutting.answer(GemCutting.kept(40, "bright", false), 100):
				return "%s was not perfect on center." % gem
			var drifted: Dictionary = _hold(gs, _ready(_stone(gem, 40, 501)))
			unit.error = unit.max_error
			var said: String = _cut(drifted, "bright", 0)
			if said != GemCutting.answer(calm.cut_tenths, calm.cut_grade):
				return "%s changed with the gauge: '%s'." % [gem, said]
			var wide: Dictionary = _hold(gs, _ready(_stone(gem, 40, 502)))
			if _cut(wide, "bright", 100) == "" or wide.cut_grade != 20:
				return "%s did not fall to the floor off center." % gem
		return "")


func test_cutting_again_stops_at_the_floor() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _ready(_stone("peridot", 30)))
		for polish: int in [0, 50, 70, 100]:
			row.erase("cut_tenths")
			row.erase("cut_grade")
			var said: String = _cut(row, "bright", -1, polish)
			var grade: int = 0 if polish == 0 else 50 if polish == 50 else 70 if polish == 70 else 100
			if said != GemCutting.answer(18, grade):
				return "Polish %d said '%s'." % [polish, said]
		row.erase("cut_tenths")
		row.erase("cut_grade")
		var large: int = GemCutting.kept(30, "large", false)
		if _cut(row, "large") != GemCutting.answer(large, 80) or row.cut_tenths != large:
			return "A large cut came back %s." % [row]
		var previous: int = large
		for _turn: int in 40:
			var before: int = row.cut_tenths
			var said: String = _cut(row, "bright")
			if said == GemCutting.too_small():
				return "" if row.cut_tenths == before and before >= 3 and before < 3 + maxi(1, roundi(before * 0.05)) else "It stopped at %d." % before
			if said == "" or row.cut_tenths >= previous or row.cut_tenths < 3 or row.cut_grade != 100:
				return "The next cut said '%s' and left %s." % [said, row]
			previous = row.cut_tenths
		return "The stone never got too small.")


func test_each_refusal_changes_nothing() -> String:
	var problem: String = _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("ruby"))
		if _commands.execute(ME, &"clean_gem", [0, Gems.stamp(row)]) != "" or not row.has("clean"):
			return "Cleaning needed the gauge."
		row["named"] = row.gem
		return "" if _cut(row) == GemCutting.NOT_OWNED and not row.has("cut_tenths") else "It cut before it was bought.", false)
	if problem != "":
		return problem
	return _with(func(gs: GameStateScript) -> String:
		var row: Dictionary = _hold(gs, _stone("ruby"))
		var card: String = Gems.stamp(row)
		if _cut(row) != GemCutting.NOT_CLEAN or Gems.stamp(row) != card:
			return "A dirty stone was cut."
		if gs.clean_gem(0, card, ME) != "" or not row.has("clean") or Gems.sell(gs, ME, 0, card).reason != Gems.STALE_TEXT:
			return "Brushing it clean did not take."
		if gs.clean_gem(0, Gems.stamp(row), ME) != GemCutting.ALREADY_CLEAN:
			return "A clean stone was brushed again."
		if _cut(row) != GemCutting.UNNAMED or row.has("cut_tenths"):
			return "An unnamed stone was cut."
		row["named"] = "peridot"
		var wrong_card: String = Gems.stamp(row)
		var said: String = _cut(row, "nope", 10, 10)
		if said != GemCutting.BAD_STYLE or Gems.stamp(row) != wrong_card:
			return "A bad style still changed the stone: '%s'." % said
		if _cut(row, "bright", 901, 100) != GemCutting.BAD_SETTING or gs.cut_gem(0, Gems.stamp(row), "bright", -1, 100, ME) != GemCutting.BAD_SETTING:
			return "A bad angle was accepted."
		for malformed: Array in [[0, 0.5, "index"], [1, 12, "row_seen"], [2, 5, "style"],
				[3, 1.5, "setting"], [3, INF, "setting"], [4, NAN, "polish"]]:
			var args: Array = [0, Gems.stamp(row), "bright", 400, 100]
			args[malformed[0]] = malformed[1]
			if _commands.execute(ME, &"cut_gem", args) != FarmCommands.bad_argument_text(malformed[2]) or Gems.stamp(row) != wrong_card:
				return "The command accepted a bad %s." % malformed[2]
		if _cut(row, "bright", 400, 101) != GemCutting.BAD_POLISH or _cut(row, "bright", 400, -1) != GemCutting.BAD_POLISH:
			return "A bad polish was accepted."
		var opal: Dictionary = _hold(gs, _ready(_stone("opal")))
		if _cut(opal, "bright", 101, 100) != GemCutting.BAD_DOME or opal.has("cut_tenths"):
			return "A domed gem took an angle past 100."
		opal["named"] = "ruby"
		if _cut(opal, "bright", 400, 100) != GemCutting.WRONG_NAME % "a ruby" or opal.has("named") or opal.has("cut_tenths"):
			return "An opal named ruby was refused for its angle, not its name."
		row = _hold(gs, row)
		if _cut(row) != "This doesn't cut like a peridot. Measure it again on the refractometer." or row.has("named") or row.has("cut_tenths") or row.carat_tenths != 30:
			return "A wrong name cost weight, or stayed on."
		row = _hold(gs, _ready(_stone("ruby")))
		gs.player_places[ME] = ["farm", 0]
		if gs.clean_gem(0, Gems.stamp(row), ME) != GemCutting.CLEAN_NOT_HERE or _cut(row) != GemCutting.NOT_HERE:
			return "It worked from outside the dome."
		gs.player_places[ME] = [ZonePresence.DOME, 0]
		if gs.clean_gem(1, Gems.stamp(row), ME) != Gems.STALE_TEXT or gs.clean_gem(0, "x", ME) != Gems.STALE_TEXT:
			return "A missing stone was brushed."
		if gs.set_tag_out(GemCutting.ID, true) != "" or _cut(row) != TagOut.refusal(gs, GemCutting.ID) or row.has("cut_tenths") \
				or gs.clean_gem(0, Gems.stamp(row), ME) != GemCutting.ALREADY_CLEAN:
			return "A tagged gauge stopped a cleaning, or still cut."
		gs.set_tag_out(GemCutting.ID, false)
		if _cut(row) == "" or row.cut_grade != 100:
			return "Taking the tag off did not allow the cut."
		var bought: String = gs.buy_standard(Refractometer.GLASS_ID)
		if bought != "" or gs.name_gem(0, Gems.stamp(row), "ruby", 0, ME) != GemCutting.ALREADY_CUT or row.named != "ruby":
			return "A cut stone was renamed: '%s'." % bought
		var tiny: Dictionary = _hold(gs, _ready(_stone("ruby", 8)).merged({"cut_tenths": 3, "cut_grade": 40}))
		var stayed: Dictionary = tiny.duplicate()
		if _cut(tiny) != GemCutting.too_small() or tiny != stayed:
			return "A stone under the floor was cut again."
		return "")


func test_a_first_cut_is_worth_at_least_the_clean_stone() -> String:
	var low: int = int(Gems.data().carat_tenths_min)
	var high: int = int(Gems.data().carat_tenths_max)
	var dirty: Dictionary = _stone("ruby", 20)
	var brushed: Dictionary = dirty.merged({"clean": true})
	var plain: float = float(Gems.data().price_base) + float(Gems.data().price_per_carat) * 2.0
	if Gems.price(dirty) != roundi(plain) or Gems.price(brushed) != roundi(plain * 1.05):
		return "Cleaning did not add five percent."
	var on_target: int = 0
	var perfect_cuts: int = 0
	for gem: String in Gems.data().gems:
		for weight: int in range(low, high + 1):
			for style: String in ["large", "bright"]:
				var kept: int = GemCutting.kept(weight, style, false)
				var perfect: int = 80 if style == "large" else 100
				for grade: int in [0, perfect]:
					for weighed: bool in [false, true]:
						var bare: Dictionary = _ready(_stone(gem, weight))
						var cut: Dictionary = bare.duplicate()
						cut["cut_tenths"] = kept
						cut["cut_grade"] = grade
						if weighed:
							bare["density"] = 300
							cut["density"] = 300
						if Gems.price(cut) < Gems.price(bare):
							return "%s %s grade %d of %d pays %d under %d." % [gem, style, grade, weight, Gems.price(cut), Gems.price(bare)]
						if grade == perfect and not weighed:
							bare.erase("clean")
							var ratio: float = float(Gems.price(cut)) / Gems.price(bare)
							if ratio < 1.4 or ratio > 2.15:
								return "%s %s of %d pays %.2f times the rough price." % [gem, style, weight, ratio]
							on_target += int(ratio >= 1.6 and ratio <= 2.0)
							perfect_cuts += 1
	if on_target * 3 < perfect_cuts * 2:
		return "Only %d of %d perfect cuts are in the target price range." % [on_target, perfect_cuts]
	var sample: Dictionary = _ready(_stone("alexandrite", 60))
	sample["cut_tenths"] = GemCutting.kept(60, "bright", false)
	sample["cut_grade"] = 100
	var unweighed: int = Gems.price(sample)
	sample["density"] = 370
	return "" if Gems.price(sample) > unweighed else "The weighed bonus skipped a cut stone."


func test_a_cut_stone_weighs_at_its_new_weight_and_its_spot_pays_once() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var bought: String = gs.buy_standard(CaratBalance.WEIGHTS_ID)
		if bought != "":
			return bought
		gs.calibrate(CaratBalance.ID)
		var spot: String = ""
		for i: int in 400:
			if int(Gems.roll(gs.world_seed, "mine_crawl", "spot%d" % i, 5).get("carat_tenths", 0)) >= 10:
				spot = "spot%d" % i
				break
		Gems.find(gs, "mine_crawl", spot, ME)
		var row: Dictionary = Gems.pouch(gs, ME)[0]
		var found: int = int(row.carat_tenths)
		var density: int = CaratBalance.density_of(row)
		if gs.clean_gem(0, Gems.stamp(row), ME) != "":
			return "The found stone would not clean."
		Gems.find(gs, "mine_crawl", spot, ME)
		if Gems.pouch(gs, ME).size() != 1:
			return "The same spot paid a second stone after cleaning."
		row["named"] = row.gem
		var card: String = Gems.stamp(row)
		var said: String = _cut(row, "bright")
		var kept: int = GemCutting.kept(found, "bright", false)
		var about: int = maxi(1, roundi(float(kept) / 10.0))
		if said != GemCutting.answer(kept, 100) or Gems.carats(row) != "about %d carat%s" % [about, "" if about == 1 else "s"]:
			return "An unweighed cut reads '%s' after '%s'." % [Gems.carats(row), said]
		if CaratBalance.density_of(row) != density or row.carat_tenths != found:
			return "Cutting changed the stone that was found."
		if Gems.sell(gs, ME, 0, card).reason != Gems.STALE_TEXT or Gems.pouch(gs, ME).size() != 1:
			return "The card from before the cut still sold."
		var level: int = roundi(CaratBalance.stone_level(gs, row) / 5.0) * 5
		if gs.weigh_gem(0, Gems.stamp(row), found, level, ME) != CaratBalance.NOT_MATCHED:
			return "The old weight still matched."
		if gs.weigh_gem(0, Gems.stamp(row), kept, level, ME) != "" or not row.has("density") or Gems.carats(row) != "%s carats" % SP811.number(kept / 10.0, 1):
			return "The new weight did not stay on the card."
		if CaratBalance.density_of(row) != density:
			return "Weighing a cut stone picked a new density."
		var recorded: int = row.density
		if not GemCutting.worked(_cut(row)) or row.density != recorded or Gems.carats(row) == "%s carats" % SP811.number(kept / 10.0, 1):
			return "Cutting a weighed stone changed its density or kept its old weight."
		Gems.find(gs, "mine_crawl", spot, ME)
		return "" if Gems.pouch(gs, ME).size() == 1 else "The same spot paid a second stone after the cut.")


func test_saves_keep_a_cut_and_refuse_bad_ones() -> String:
	return _with(func(gs: GameStateScript) -> String:
		var cut: Dictionary = _ready(_stone("ruby")).merged({"cut_tenths": 18, "cut_grade": 100, "density": 400})
		gs.gem_state[ME] = {"stones": [cut, _stone("opal", 20).merged({"clean": true})]}
		var saved: Dictionary = bytes_to_var(var_to_bytes(gs.farm_to_dict()))
		var other: GameStateScript = GameStateScript.new()
		other.build_registry()
		var problem: String = ""
		if other.farm_from_dict(saved.duplicate(true)) != "" or other.gem_state != gs.gem_state:
			problem = "A save lost the cut."
		for bad: Array in [["clean", false], ["clean", 1], ["clean", "yes"], ["cut_grade", null], ["cut_tenths", 31], ["cut_tenths", 0],
				["cut_tenths", 1.5], ["cut_tenths", INF], ["cut_grade", -1], ["cut_grade", 101], ["cut_grade", 50.5], ["cut_grade", INF],
				["named", "peridot"]]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[ME].stones[0][bad[0]] = bad[1]
			if other.farm_from_dict(data) == "":
				problem = "A save with %s loaded." % [bad]
		for drop: String in ["cut_tenths", "cut_grade", "clean", "named"]:
			var data: Dictionary = saved.duplicate(true)
			data.gem_state[ME].stones[0].erase(drop)
			if other.farm_from_dict(data) == "":
				problem = "A cut with no %s loaded." % drop
		var old: Dictionary = saved.duplicate(true)
		for field: String in ["clean", "cut_tenths", "cut_grade"]:
			old.gem_state[ME].stones[0].erase(field)
		old.sensors.erase(GemCutting.ID)
		old.sensors.erase(GemCutting.BLOCK_ID)
		old.owned_standards.erase(GemCutting.BLOCK_ID)
		if other.farm_from_dict(old) != "" or other.is_in_service(GemCutting.ID) or Gems.pouch(other, ME)[0].has("cut_tenths"):
			problem = "An older save did not load."
		other.free()
		return problem)


func test_a_guest_cuts_only_their_own() -> String:
	return _play(func(gs: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var friend: String = copy.local_player_id
		gs.credits = 5000
		gs.crystal_ore = 50
		gs.tier1_unlocked = true
		gs.lab_xp = gs.xp_for_level(20)
		var bought: String = gs.buy_standard(GemCutting.BLOCK_ID)
		if bought != "":
			return "The block was not sold: " + bought
		gs.calibrate(GemCutting.ID)
		var mine: Dictionary = _hold(gs, _stone("ruby"))
		var theirs: Dictionary = _hold(gs, _stone("tidestone", 31), friend)
		gs.player_places[friend] = ["farm", 0]
		if _works(guest, &"clean_gem", [0, Gems.stamp(theirs)]) != GemCutting.CLEAN_NOT_HERE or theirs.has("clean"):
			return "A guest cleaned a stone from outside the dome."
		gs.player_places[friend] = [ZonePresence.DOME, 0]
		if _works(guest, &"clean_gem", [0, Gems.stamp(mine)]) != Gems.STALE_TEXT or mine.has("clean"):
			return "A guest cleaned the host's stone."
		if _works(guest, &"clean_gem", [0, Gems.stamp(theirs)]) != "" or not theirs.has("clean"):
			return "The guest's own stone stayed dirty."
		if _works(guest, &"cut_gem", [0, Gems.stamp(theirs), "bright", GemCutting.setting_for("tidestone"), 100]) != GemCutting.UNNAMED:
			return "An unnamed stone was cut for the guest."
		theirs["named"] = "peridot"
		if _works(guest, &"cut_gem", [0, Gems.stamp(theirs), "bright", 400, 100]) != "This doesn't cut like a peridot. Measure it again on the refractometer." \
				or theirs.has("named") or theirs.has("cut_tenths"):
			return "The guest's wrong name stayed, or cost weight."
		theirs["named"] = "tidestone"
		var said: String = _works(guest, &"cut_gem", [0, Gems.stamp(mine), "bright", GemCutting.setting_for("ruby"), 100])
		if said != Gems.STALE_TEXT or mine.has("cut_tenths"):
			return "A guest cut the host's stone: '%s'." % said
		said = _works(guest, &"cut_gem", [0, Gems.stamp(theirs), "large", GemCutting.setting_for("tidestone"), 100])
		if said != GemCutting.answer(GemCutting.kept(31, "large", false), 80) or mine.has("cut_tenths"):
			return "The guest's cut failed: '%s'." % said
		_now += 1000000
		_host_sync.tick(_now)
		return "" if _both(func() -> bool: return copy.gem_state == gs.gem_state) else "The cut did not reach the guest.")


func test_a_farm_without_it_has_no_new_chore() -> String:
	return _with(func(gs: GameStateScript) -> String:
		while GameClock.get_day_index() < 60:
			GameClock.elapsed_days += 1.0
			gs._on_time_advanced(1.0)
		if gs.is_in_service(GemCutting.ID) or GemCutting.BLOCK_ID in gs.standard_ids():
			return "It came into service by itself."
		gs.audit_grace_used = true
		gs._run_audit(60)
		for line: Dictionary in gs.audit_log[-1]["lines"]:
			if line["instrument_id"] in [GemCutting.ID, GemCutting.BLOCK_ID]:
				return "The audit looked at %s." % line["instrument_id"]
		for line: String in gs.phone_log:
			if line.containsn("facet gauge") or line.containsn("angle block"):
				return "The phone said: " + line
		return "", false)
