extends RefCounted

const Recal = preload("res://tests/test_long_recal.gd")
const HOST: String = GameState.HOST_PLAYER_ID


func _with_farm(body: Callable) -> String:
	return Recal.new()._with_farm(func(farm: Node) -> String:
		farm.set_world_seed(514)
		farm.burrow_end_state = BurrowCase.clean()
		return body.call(farm))


func _rogue() -> int:
	return DriftExposure.tiers().size() - 1


func _count(farm: Node) -> int:
	return farm.burrow_end_state["rogue_mornings"]


func test_five_mornings_and_one_offer() -> String:
	return _with_farm(func(farm: Node) -> String:
		var heard: Array[String] = []
		farm.phone_message.connect(func(words: String) -> void:
			if words == ZoneSign.line("offer"):
				heard.append(words))
		farm.exposure_tier = _rogue()
		for i: int in 4:
			ZoneSign.dawn(farm)
		if _count(farm) != 4 or not heard.is_empty():
			return "Four mornings should count four."
		farm.exposure_tier = _rogue() - 1
		ZoneSign.dawn(farm)
		if _count(farm) != 0:
			return "A non-ROGUE morning resets the count."
		farm.exposure_tier = _rogue()
		FarmCommands.guest = true
		ZoneSign.dawn(farm)
		FarmCommands.guest = false
		if _count(farm) != 0:
			return "A guest counted."
		for i: int in 7:
			ZoneSign.dawn(farm)
			if _count(farm) != mini(i + 1, ZoneSign.MORNINGS) or heard.size() != (1 if i >= 4 else 0):
				return "Morning %d: wrong count or announcement." % (i + 1)
		return "" if not ZoneSign.is_up(farm) else "The sign hung itself.")


func test_count_after_the_tier_settles() -> String:
	return _with_farm(func(farm: Node) -> String:
		Recal.let_slide(farm)
		for id: String in farm.unit_ids() + farm.standard_ids():
			farm.get_sensor(id).cal_due_day = -100
		farm.exposure_tier = 0
		farm._on_day_started(Recal.today())
		return "" if DriftExposure.tier_name(farm.exposure_tier) == "ROGUE" and _count(farm) == 1 else "The morning must count the settled ROGUE tier.")


func _refused_unchanged(farm: Node, who: String, words: String) -> bool:
	var before: Dictionary = farm.farm_to_dict()
	var answer: Dictionary = farm.burrow_zone_sign(true, who)
	return not answer.ok and answer.line == words and before == farm.farm_to_dict()


func test_refusals_and_five_new_mornings() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.recal_state["began"] = 1
		farm.master_audit["status"] = "booked"
		farm.audit_held_day = 1
		FarmCommands.guest = true
		var guest: Dictionary = farm.burrow_zone_sign(true)
		FarmCommands.guest = false
		if guest.ok or guest.line != RecoveryChain.line("not_host"):
			return "Only the host writes the sign."
		if not _refused_unchanged(farm, farm.MANAGER_ID, RecoveryChain.line("players_only")):
			return "The guard goes first."
		if not _refused_unchanged(farm, HOST, ZoneSign.line("recal")):
			return "The running recal goes first."
		farm.recal_state = RecoveryChain.clean()
		for status: String in ["booked", "running"]:
			farm.master_audit["status"] = status
			if not _refused_unchanged(farm, HOST, ZoneSign.line("master")):
				return "The master audit goes before the held audit."
		farm.master_audit["status"] = ""
		if not _refused_unchanged(farm, HOST, ZoneSign.line("held")):
			return "The held audit goes before the count."
		farm.audit_held_day = 0
		if not _refused_unchanged(farm, HOST, ZoneSign.line("count") % [0, ZoneSign.MORNINGS]):
			return "The count is required."
		farm.exposure_tier = _rogue()
		for cycle: int in 2:
			for i: int in ZoneSign.MORNINGS:
				if farm.burrow_zone_sign(true).ok:
					return "Hung before five mornings."
				ZoneSign.dawn(farm)
			if not farm.burrow_zone_sign(true).ok or not ZoneSign.is_up(farm) or _count(farm) != 0:
				return "The sign should hang."
			var frames: Array = CertificateWall.earned_from(farm).filter(func(row: Dictionary) -> bool: return row["id"] == "zone_sign")
			if frames.size() != 1 or frames[0]["title"] != ZoneSign.line("frame") % Recal.today():
				return "A hanging sign has its own frame."
			var before: Dictionary = farm.farm_to_dict()
			if farm.burrow_zone_sign(true).line != ZoneSign.line("already_up") or farm.farm_to_dict() != before:
				return "Hanging again changed the farm."
			ZoneSign.dawn(farm)
			if _count(farm) != 0 or not farm.burrow_zone_sign(false).ok or ZoneSign.is_up(farm):
				return "Taking down clears the count."
			if CertificateWall.earned_from(farm).any(func(row: Dictionary) -> bool: return row["id"] == "zone_sign"):
				return "The frame should come down too."
			if farm.burrow_zone_sign(false).line != ZoneSign.line("already_down"):
				return "Down twice should be harmless."
		return "")


func _audit_state(farm: Node) -> Array:
	return [farm.credits, farm.audit_log.duplicate(true), farm.clean_audit_streak, farm.offence_counts.duplicate(true), farm.credibility, farm.audit_grace_used, farm.audit_held_day]


func test_no_skipped_audits_are_charged() -> String:
	return _with_farm(func(farm: Node) -> String:
		Recal.let_slide(farm)
		farm.audit_grace_used = true
		farm.offence_counts[Recal.PROBE] = 1
		farm.clean_audit_streak = 2
		farm.burrow_end_state["sign"] = Recal.today()
		var before: Array = _audit_state(farm)
		var ordinary: Node = preload("res://scripts/autoload/GameState.gd").new()
		ordinary.build_registry()
		ordinary.set_world_seed(514)
		var loaded_ordinary: String = ordinary.farm_from_dict(farm.farm_to_dict())
		if loaded_ordinary != "":
			ordinary.free()
			return loaded_ordinary
		ordinary.burrow_end_state["sign"] = 0
		for day: int in [45, 50, 55]:
			ordinary._audit_morning(day, 5)
		var ordinary_count: int = ordinary.audit_log.size()
		ordinary.free()
		if ordinary_count != before[1].size() + 3:
			return "The ordinary farm should receive three audits."
		for day: int in [45, 50, 55]:
			farm._audit_morning(day, 5)
			if _audit_state(farm) != before:
				return "A skipped audit changed the farm."
		GameClock.elapsed_days = GameClock.elapsed_at_hour(59, 8.0)
		var control: Node = preload("res://scripts/autoload/GameState.gd").new()
		control.build_registry()
		control.set_world_seed(514)
		var loaded: String = control.farm_from_dict(farm.farm_to_dict())
		if loaded != "":
			control.free()
			return loaded
		control.burrow_end_state["sign"] = 0
		control._audit_morning(60, 5)
		var expected: Array = _audit_state(control)
		control.free()
		if not farm.burrow_zone_sign(false).ok or _audit_state(farm) != before:
			return "Taking down charged a skipped audit."
		farm._audit_morning(60, 5)
		return "" if _audit_state(farm) == expected and farm.audit_log.size() == before[1].size() + 1 and farm.credits < before[0] else "The next audit should charge one ordinary day.")


func test_thirty_days_of_crop_prices_and_empty_boards() -> String:
	return _with_farm(func(farm: Node) -> String:
		Recal.in_order(farm)
		farm.credibility = farm._cred_bands()[farm._band_index_named("Trusted")]["min_points"]
		var clean: int = 0
		var zone: int = 0
		for day: int in range(41, 71):
			farm.burrow_end_state["sign"] = day
			farm.refresh_job_board(day)
			if not farm.job_board.is_empty() or farm.job_board_note() != ZoneSign.line("board") or farm.master_audit_problem() != ZoneSign.line("master_blocked"):
				return "The zone still offers work."
			for id: String in farm.crop_ids():
				for entry: Dictionary in [{"crop_id": id, "in_spec": true}, {"crop_id": id, "in_spec": false}, {"crop_id": id, "square": true}]:
					var price: int = farm.crop_sale_price(entry)
					farm.burrow_end_state["sign"] = 0
					var normal: int = farm.crop_sale_price(entry)
					var offspec: int = farm.crop_sale_price({"crop_id": id, "in_spec": false})
					farm.burrow_end_state["sign"] = day
					if price > normal or (not entry.get("square", false) and price != offspec):
						return "Wrong price for %s." % entry
					clean += normal
					zone += price
		return "" if zone < clean else "The sign must cost crop income.")


## Thirty mornings and evenings: each kind is picked on the days it ripens and sold to Lin, and Vance comes.
## One who hoards picks from the ground, keeps it all, and sells the morning after the sign is down.
func _thirty_days(state: int, sign: bool, in_order: bool, hoard: bool = false) -> Dictionary:
	var out: Dictionary = {}
	out["why"] = _with_farm(func(farm: Node) -> String:
		if in_order:
			Recal.in_order(farm)
			for id: String in farm.unit_ids() + farm.standard_ids():
				farm.get_sensor(id).cal_due_day = 200
		else:
			Recal.let_slide(farm)
			farm.exposure_tier = _rogue()
		farm.credibility = state
		farm.burrow_end_state["sign"] = Recal.today() if sign else 0
		var before: int = farm.credits
		var crops: int = 0
		var offers: int = 0
		for day: int in range(41, 71):
			Recal.Rules.set_day(day)
			farm._audit_morning(day, 5)
			farm.refresh_job_board(day)
			offers += farm.job_board.size()
			for id: String in farm.crop_ids():
				if day % int(farm.crop(id)["growth_days"]) == 0:
					if hoard:
						_pick(farm, id)
					else:
						farm.harvest_bin.append({ "crop_id": id, "in_spec": in_order })
			if hoard and day == 70:
				farm.burrow_zone_sign(false)
			elif hoard:
				continue
			var quoted: int = farm.harvest_bin_value()
			var held: int = farm.credits
			if farm.sell_harvest_to_lin() != quoted or farm.credits != held + quoted:
				return "Day %d: Lin paid another price than she quoted." % day
			crops += quoted
		out.merge({ "crops": crops, "all": farm.credits - before, "offers": offers, "band": farm.credibility_band(), "audits": farm.audit_log.size() })
		return "")
	return out


func test_thirty_days_in_the_wallet() -> String:
	var trusted: int = 0
	for band: Dictionary in GameState._cred_bands():
		if band["name"] == "Trusted":
			trusted = band["min_points"]
	var clean: Dictionary = _thirty_days(trusted, false, true)
	var zone: Dictionary = _thirty_days(trusted, true, true)
	var gone: Dictionary = _thirty_days(0, true, false)
	var hoard: Dictionary = _thirty_days(trusted, true, true, true)
	for farm: Dictionary in [clean, zone, gone, hoard]:
		if farm["why"] != "":
			return farm["why"]
	if clean["offers"] == 0 or clean["audits"] != 6 or zone["offers"] + gone["offers"] + zone["audits"] + gone["audits"] != 0:
		return "Audits and jobs stop under the sign only: %s, %s, %s." % [clean, zone, gone]
	# Lin's mood moves her price a little with every sale, so one big sale may round apart from thirty.
	if absi(hoard["crops"] - zone["crops"]) > zone["crops"] / 100 or hoard["all"] >= clean["all"]:
		return "Hoarding under the sign must not dodge its price: %s, %s." % [hoard, zone]
	return "" if zone["all"] < clean["all"] and gone["all"] < clean["all"] else "The sign must cost income: %s, %s, %s." % [clean, zone, gone]


func test_a_load_does_not_count_the_morning_again() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.exposure_tier = _rogue()
		for i: int in 3:
			ZoneSign.dawn(farm)
			var why: String = farm.farm_from_dict(bytes_to_var(var_to_bytes(farm.farm_to_dict())))
			farm.update_quests_on_load()
			farm._note_exposure(false, Recal.today())
			if why != "" or _count(farm) != i + 1:
				return "A load changed the count: %s %d." % [why, _count(farm)]
			farm.exposure_tier = _rogue()
		return "")


func test_recal_takes_down_only_on_success() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.burrow_end_state["sign"] = Recal.today()
		if farm.recal_start([]).ok or not ZoneSign.is_up(farm):
			return "A refused start took the sign down."
		Recal.let_slide(farm)
		return "" if farm.recal_start([]).ok and not ZoneSign.is_up(farm) else "Starting recal takes the sign down.")


func test_save_keys_and_types() -> String:
	return _with_farm(func(farm: Node) -> String:
		for size: int in [4, 7, 8, 10, 11, 13, 14]:
			var book: Dictionary = BurrowCase.clean()
			for key: String in BurrowCase.KEYS.slice(size):
				book.erase(key)
			if BurrowCase.problem(book) != "" or BurrowCase.filled(book) != BurrowCase.clean():
				return "Old book with %d keys failed." % size
			var save: Dictionary = farm.farm_to_dict()
			save["burrow_end_state"] = book
			var loaded: String = preload("res://tests/test_burrow_homes.gd").new()._loaded(save, func(other: Node) -> String:
				return "" if other.burrow_end_state == BurrowCase.clean() else "The old book was not filled.")
			if loaded != "":
				return loaded
		var partial: Dictionary = BurrowCase.clean()
		partial.erase("last")
		partial.erase("sign")
		if BurrowCase.problem(partial) == "":
			return "Twelve keys loaded."
		for key: String in ["sign", "rogue_mornings"]:
			for value: Variant in [1e300, INF, NAN, 1.0, true, -1, (BurrowCase.MAX_DAY if key == "sign" else ZoneSign.MORNINGS) + 1]:
				var book: Dictionary = BurrowCase.clean()
				book[key] = value
				if BurrowCase.problem(book) == "":
					return "Accepted bad %s: %s." % [key, value]
		farm.burrow_end_state["sign"] = Recal.today() + 5
		if BurrowCase.problem(farm.burrow_end_state) != "":
			return "The sign is valid before Taddy's letter."
		BurrowCase.mend(farm)
		if farm.burrow_end_state["sign"] != Recal.today():
			return "A future signing day should mend."
		var saved: Dictionary = farm.farm_to_dict()
		saved["burrow_end_state"]["sign"] = Recal.today() + 5
		var why: String = preload("res://tests/test_burrow_homes.gd").new()._loaded(saved, func(other: Node) -> String:
			return "" if other.burrow_end_stage == "none" and other.burrow_end_state["sign"] == Recal.today() else "The clock-behind sign did not load.")
		if why != "":
			return why
		farm.burrow_end_state["rogue_mornings"] = 1
		return "" if BurrowCase.problem(farm.burrow_end_state) != "" else "A sign up must have a zero count.")


## Picks one ripe crop, in spec, by the farm's own harvest.
func _pick(farm: Node, id: String) -> Dictionary:
	var cell := Vector3i(3, 0, 3)
	farm.plantings[cell] = { "crop_id": id, "days_grown": int(farm.crop(id)["growth_days"]), "out_of_band_days": 0,
		"setpoint": farm.crop(id)["soil_moisture_target"], "planted_day": 1 }
	return farm.harvest_crop(cell)


func test_a_crop_picked_under_the_sign_keeps_its_price() -> String:
	return _with_farm(func(farm: Node) -> String:
		Recal.in_order(farm)
		var id: String = "dust_turnip"
		var full: int = farm.crop_sale_price({ "crop_id": id, "in_spec": true })
		var low: int = farm.crop_sale_price({ "crop_id": id, "in_spec": false })
		var before: Dictionary = _pick(farm, id)
		if before.has("zone") or not before["in_spec"]:
			return "Without a sign there is no mark: %s." % before
		farm.burrow_end_state["sign"] = Recal.today()
		var under: Dictionary = _pick(farm, id)
		if not under.get("zone", false) or not under["in_spec"]:
			return "Picked under the sign it is marked and still in spec: %s." % under
		if low >= full or farm.crop_sale_price(before) != low or farm.crop_sale_price(under) != low:
			return "While it hangs both pay the off-spec price."
		# A save, an older one without the mark, and one with a wrong mark.
		var save: Dictionary = bytes_to_var(var_to_bytes(farm.farm_to_dict()))
		var why: String = farm.farm_from_dict(save.duplicate(true))
		if why != "" or not farm.harvest_bin[1].get("zone", false) or farm.harvest_bin[0].has("zone"):
			return "The mark must survive a save: %s %s" % [why, farm.harvest_bin]
		for bad: Variant in [1, "yes", null, 1.0]:
			var wrong: Dictionary = save.duplicate(true)
			wrong["harvest_bin"][1]["zone"] = bad
			if farm.farm_from_dict(wrong) == "":
				return "A mark of %s loaded." % [bad]
		if not farm.burrow_zone_sign(false).ok:
			return "The sign should come down."
		if farm.crop_sale_price(farm.harvest_bin[0]) != full or farm.crop_sale_price(farm.harvest_bin[1]) != low:
			return "Down, only the crop picked before it pays in full."
		var quote: String = farm.lin_bin_quote()
		if quote.count(ZoneSign.line("priced")) != 1 or "(off spec)" in quote:
			return "Lin gives the reason, once: %s" % quote
		# The pot takes the cheaper one first.
		farm.harvest_bin.reverse()
		farm.harvest_bin.append({ "crop_id": id, "in_spec": false })
		Cooking.consume(farm, HOST, { id: 1 })
		if farm.harvest_bin.size() != 2 or not farm.harvest_bin.all(func(entry: Dictionary) -> bool: return entry["in_spec"]):
			return "The off-spec one goes in the pot first: %s." % [farm.harvest_bin]
		farm.harvest_bin.reverse()
		Cooking.consume(farm, HOST, { id: 1 })
		if farm.harvest_bin.size() != 1 or farm.harvest_bin[0].has("zone"):
			return "Then the one picked under the sign: %s." % [farm.harvest_bin]
		farm.harvest_bin.assign([under])
		var counted: int = farm.crops_sold_in_spec.get(id, 0)
		var due: int = farm.harvest_bin_value()
		if farm.sell_harvest_to_lin() != due or farm.crops_sold_in_spec.get(id, 0) != counted + 1:
			return "It sells at the quoted price and counts as in spec."
		return "" if ZoneSign.line("priced") in farm.phone_log[-1] and not "paid at the reduced price" in farm.phone_log[-1] else "The sale: %s" % farm.phone_log[-1])


func test_no_audit_day_is_promised_under_the_sign() -> String:
	return _with_farm(func(farm: Node) -> String:
		farm.audit_log.clear()
		var next: String = "day %d" % farm.next_audit_day(Recal.today())
		for up: bool in [false, true, false]:
			farm.burrow_end_state["sign"] = Recal.today() if up else 0
			var note: String = AuditReport.page(farm, -1)["note"]
			if note.contains(next) == up or note.contains(ZoneSign.line("no_audits")) != up:
				return "Sign %s, the empty audit page: %s" % [up, note]
		return "")
