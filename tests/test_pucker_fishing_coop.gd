extends "res://tests/coop_farm.gd"
## Slice 482. A real guest sends only a spot, a reel score or a sale.

const HOST: String = GameState.HOST_PLAYER_ID
const LAKE: String = Fishing.PUCKER_LAKE


func _ask(end: Node, action: StringName, args: Array = []) -> Variant:
	for link: Dictionary in _host_end._links.values():
		link["tokens"] = float(SessionScript.BURST)
	return super._ask(end, action, args)


func test_a_guest_must_reach_the_shore_and_only_their_own_line_counts() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		farm.fishing_poles[who] = {"kind": "spare"}
		farm.pucker_state["mark"] = "q5"
		_walk(HOST, PuckerLook.REFUGE_AT)
		_walk(who, Vector2.ZERO)
		var far: Variant = _ask(guest, &"fish_bite", [LAKE])
		if not far is Dictionary or far.get("ok", true) or farm._fish_bites.has(who):
			return "The guest cast from far away: %s." % [far]
		# Only the Dace is in open water at this stage. The guest has an older stage.
		_walk(who, PuckerLook.DOCK_AT)
		var bite: Variant = _ask(guest, &"fish_bite", [LAKE])
		if not bite is Dictionary or not bite.get("ok", false) or bite.has("species") or bite.has("name"):
			return "Wrong public bite: %s." % [bite]
		if farm._fish_bites[who]["species"] != "pucker_dace":
			return "The host did not fish the guest's bank."
		farm._fish_bites[who]["t"] -= Fishing.MIN_REEL_MSEC
		var got: Variant = _ask(guest, &"fish_reel", [750])
		if not got is Dictionary or not got.get("released", false) or got.get("bag") != []:
			return "No release on the guest line: %s." % [got]
		Fishing.apply_reply(copy, who, got)
		if farm.fish_bags != copy.fish_bags or farm.fish_bags.has(who) or farm.fish_next_id != copy.fish_next_id:
			return "A release changed a guest bag or fish id."
		for state: GameStateScript in [farm, copy]:
			if Fishing.pucker_catches(state, who) != 1 or not Fishing.log_entry(state, HOST, "pucker_dace").is_empty():
				return "Wrong player's log: %s." % [state.fish_log]
		if copy.fish_log != farm.fish_log or farm.pucker_state["mark"] != "q5":
			return "Release changed a mark or the logs disagree."
		return ""
	)


func test_the_host_reads_the_guests_refuge_and_mouth() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var who: String = guest.commands.state.local_player_id
		farm.pucker_state["mark"] = "q6"
		_walk(HOST, PuckerLook.NORTH_MOUTH)
		_walk(who, PuckerLook.REFUGE_AT)
		var here: Dictionary = Fishing.water(farm, who, LAKE)
		if here.get("side") != "refuge" or here.get("mouth") != false or Fishing.eligible(LAKE, 99, here) != PuckerFish.IDS.slice(0, 5):
			return "The host gave the guest the wrong refuge: %s." % [here]
		_walk(HOST, PuckerLook.REFUGE_AT)
		_walk(who, PuckerLook.NORTH_MOUTH)
		here = Fishing.water(farm, who, LAKE)
		if here.get("side") != "open" or here.get("mouth") != true or Fishing.eligible(LAKE, 99, here) != ["pucker_dace", "bathing_cap_bream"]:
			return "The guest cannot fish the Clean Trickle: %s." % [here]
		return ""
	)


func test_a_guest_sale_reprices_another_kind_on_both_machines() -> String:
	return _play(func(farm: GameStateScript, guest: Node) -> String:
		var copy: GameStateScript = guest.commands.state
		var who: String = copy.local_player_id
		var first: String = "bathing_cap_bream"
		var second: String = "parasol_char"
		Fishing.record_catch(farm, who, {"species": first, "length_cm": 25.0, "weight_kg": 0.4, "stars": 1})
		var sell: String = "f%d" % farm.fish_next_id
		Fishing.record_catch(farm, who, {"species": second, "length_cm": 57.5, "weight_kg": 2.6, "stars": 1})
		var keep: String = "f%d" % farm.fish_next_id
		if not _same(guest) or not _both(func() -> bool: return copy.fish_bags == farm.fish_bags):
			return "The guest did not get the two fish."
		var full: int = Fishing.quote(copy, who, second, keep)["credits"]
		var deal: Variant = _ask(guest, &"sell_fish", [first, sell, 1])
		if not deal is Dictionary or not deal.get("ok", false):
			return "The guest's sale failed: %s." % [deal]
		Fishing.apply_sale(copy, who, deal)
		for state: GameStateScript in [farm, copy]:
			var next: Dictionary = Fishing.quote(state, who, second, keep)
			if Fishing.sold_today(state, who) != {"pucker": 1} or next["credits"] != roundi(full * 0.8) or not next["ok"]:
				return "The next lake price should drop on both machines: %s." % [next]
		if not _same(guest) or not _both(func() -> bool: return copy.fish_market == farm.fish_market and copy.fish_bags == farm.fish_bags):
			return "The guest's lake sale did not sync."
		return ""
	)
