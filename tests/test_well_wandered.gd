extends RefCounted

const P := preload("res://scripts/quest/patch_quests.gd")
const N := preload("res://scripts/world/number_nought.gd")
const First := preload("res://tests/test_barrel_case.gd")
const Offers := preload("res://tests/test_load_offers.gd")
const Host: String = GameState.HOST_PLAYER_ID

static func stand(farm: Node, who: String, place: String) -> void:
	var w: Node = farm._walkers()
	if place in ["mark", "tip"]:
		var at: Vector3 = WalkArea.get_area(N.ID).cell_to_world(N.CELLS[place])
		w.enter_area(who, N.ID, [at.x, at.y, at.z, 0.0, 0.0])
	else:
		w.in_area.erase(who)
		var spot: Vector2 = {"stake": P.stake_at(farm), "gauge": P.gauge_at(farm), "hatch": P.HATCH_AT}[place]
		w.stand(who, ClaimPatch.ground(spot))

static func deeds(pick: String) -> Array:
	return [["stake", "step", "talk", "asked"], ["gauge", "read", 0, "asked"], ["gauge", "read", 1, "asked"],
		["gauge", "read", 2, "asked"], ["gauge", "read", 3, "asked"], ["gauge", "answer", 7.7, "summed"],
		["gauge", "answer", 3.0, "unsure"], ["hatch", "step", "open", "open"], ["mark", "read", 4, "open"],
		["tip", "read", 5, "open"], ["tip", "answer", 8.10, "measured"], ["stake", "step", "talk", "told"],
		["stake", "choose", pick, "settled"]]

func test_both_endings() -> String:
	for pick: String in ["share", "back"]:
		var why: String = First.new()._with_farm(_play.bind(pick))
		if why != "": return why
	return ""

func _play(farm: Node, _w: Node, pick: String) -> String:
	farm.side_quests()
	if farm.quest_state.has(P.ID): return "Early offer."
	Offers._before_patch(farm)
	farm.side_quests()
	if not P.offered(farm): return "No offer."
	var before: Array = [farm.credits, farm.lab_xp]
	for deed: Array in deeds(pick):
		stand(farm, Host, deed[0])
		if deed[1] != "choose" and farm.side_choose(P.ID, pick).ok: return "Early choice."
		var reply: Dictionary = farm.call("side_" + deed[1], P.ID, deed[2])
		if not reply.ok or farm.side_state[P.ID].stage != deed[3]: return "%s got %s" % [deed, reply]
		var row: Dictionary = farm.side_state[P.ID]
		if row.stage == "asked" and P.hint("asked", 0.0) in P.card(row, "gauge").lines: return "Hint before any guess."
		if row.stage == "summed":
			var lines: String = " ".join(P.card(row, "gauge").lines)
			for clue: String in ["7.7 m", "8.0 m", "28.7 m", "± 0.5 m"]:
				if clue not in lines: return "Missing clue " + clue
			if P.hint("summed", 7.7) in lines: return "The right lean showed a hint."
		if row.stage == "open" and P.card(row, "gauge").has("action"):
			return "The gauge still offers cellar readings."
		if row.stage == "open" and row.found == 63 and P.line("at_tip") not in P.card(row, "mark").lines:
			return "No directions when the brass mark is last."
		if deed[3] == "open" and P.hint("open", 3.0) in P.card(farm.side_state[P.ID], "tip").lines: return "Old hint."
	if farm.side_choose(P.ID, "back").ok or farm.side_state[P.ID].pick != pick: return "Choice changed."
	if not QuestEngine.is_done(farm, P.ID) or [farm.credits, farm.lab_xp] != [before[0], before[1] + 80]: return "Wrong reward."
	return reload(farm)

static func reload(farm: Node, hint: String = "") -> String:
	var copy: Node = Offers.new()._farm()
	var why: String = copy.farm_from_dict(Offers.new()._saved(farm))
	var row: Dictionary = copy.side_state[P.ID]
	var page: Dictionary = P.card(row, "tip" if row.stage == "open" else "gauge")
	if hint != "" and row.stage != "summed" and not page.has("unit"): why += " No retry."
	if row != farm.side_state[P.ID] or (hint != "" and hint not in page.lines): why += " Lost hint or progress."
	if row.pick != "":
		var props := PatchQuestProps.new()
		props.refresh(copy)
		var sign: Label3D = props.get_node("Stake/Sign")
		if sign.text.replace("\n", " ") != P.sign(row) or props.has_node("Stake/Jar") != (row.pick == "share") or props.has_node("Paint") != (row.pick == "back"):
			why += " Wrong ending props."
		if row.pick == "back" and props.get_node("Paint").get_child(1).text != "7.7": why += " Wrong paint."
		props.free()
	copy.free()
	return why

func test_sums_and_limits() -> String:
	if not P.offset().is_equal_approx(Vector2(7.7, 28.7)) or P.error_m() != 0.5 or P.paint() != "7.7": return "Wrong lean."
	if not is_equal_approx(P.END - P.START, 8.10): return "Lost tape."
	for pair: Array in [["asked", 7.6, 7.8], ["open", 8.08, 8.12]]:
		for value: float in [pair[1], pair[2], pair[1] - 0.001, pair[2] + 0.001]:
			if P.new().judge(GameState, {"stage": pair[0]}, value).right != (value in pair): return "Wrong limit %s" % value
	return ""

func test_hints_and_hours() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		Offers._before_patch(farm)
		farm.side_quests()
		var start: float = GameClock.elapsed_days
		for group: Array in [["asked", "gauge", {15.0: "end", 5.2: "ends", 10.15: "ends", 28.7: "down", 0.0: "middle"}],
				["summed", "gauge", {1.0: "range", 2.0: "range"}], ["open", "tip", {8.4: "zero", 8.7: "add", 7.0: "compare", 3.0: "compare"}]]:
			stand(farm, Host, group[1])
			farm.side_state[P.ID].stage = group[0]
			farm.side_state[P.ID].found = 0
			var early: Dictionary = farm.side_answer(P.ID, 1.0)
			if early.ok or GameClock.elapsed_days != start: return "Early answer charged."
			if early.line != (P.take(4) if group[0] == "open" else P.line("missing") % 0):
				return "Wrong prompt for the first missing reading: " + early.line
			farm.side_state[P.ID].found = 63 if group[0] == "open" else 15
			for v: float in group[2]:
				var reply: Dictionary = farm.side_answer(P.ID, v)
				var hint: String = P.hint(group[0], v)
				if reply.ok or not reply.line.ends_with(hint) or not hint.begins_with(P.line(group[2][v]).split("%")[0]): return "Wrong hint %s" % reply
				if absf((GameClock.elapsed_days - start) * 1440 - 60) > 1e-6: return "Wrong hour %s" % v
				var why: String = reload(farm, hint)
				if why != "": return why
				GameClock.elapsed_days = start
		return "")

func test_day_zero_old_save_and_no_well() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		GameClock.elapsed_days = 0.0
		var saved: Dictionary = Offers.new()._saved(farm)
		saved.side_state.erase(P.ID)
		var why: String = farm.farm_from_dict(saved)
		var props := PatchQuestProps.new()
		props.refresh(farm)
		if props.get_child_count() != 1 or not props.has_node("Hatch/Lid"): why += "Missing day zero hatch."
		var lid: Node3D = props.get_node("Hatch/Lid")
		for part: MeshInstance3D in lid.get_children():
			if lid.position.y + part.position.y + (part.mesh as CylinderMesh).height * 0.5 > 0.25001: why += "High hatch."
		props.free()
		Offers._done(farm, "door_grease")
		farm.side_quests()
		return why if farm.side_state[P.ID] == SideCase.EMPTY and not P.offered(farm) and not farm.side_step(P.ID, "talk").ok else "Missing well.")

func test_every_barrel_pays_the_same() -> String:
	var base: Array = []
	for stage: String in ["before", ""] + P.STAGES + ["back"]:
		var why: String = First.new()._with_farm(_sell.bind(stage, base))
		if why != "": return why
	return ""

func _sell(farm: Node, w: Node, stage: String, base: Array) -> String:
	var batch := preload("res://tests/test_marmalade_run.gd").new()
	if stage != "before":
		Offers._done(farm, "door_grease")
		farm.side_quests()
		farm.side_state[P.ID].stage = "settled" if stage == "back" else stage
		farm.side_state[P.ID].pick = {"settled": "share", "back": "back"}.get(stage, "")
	var pad: Vector3 = batch._sold(farm, w)
	var roz: int = farm.barrel_state.paid
	farm.marmalade_next()
	farm.marmalade_secret.settle = 0
	farm.marmalade_valve(8)
	batch._full(farm)
	var rid: String = farm.ensure_player_rover(Host)
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, pad))
	farm.marmalade_seal()
	farm.marmalade_load()
	farm.park_rover(rid, Transform3D(Basis.IDENTITY, RoverAutopilot.stop_position("bram_bay")))
	w.out.erase(Host)
	var cr: int = farm.credits
	if not farm.marmalade_sell(1, rid).ok or roz <= 0: return "Sale failed at " + stage
	if base.is_empty(): base.assign([roz, farm.credits - cr])
	return "" if base == [roz, farm.credits - cr] else "Pay changed at " + stage

func test_fifty_seeds() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		if not ClaimCase.in_footprint(P.HATCH_AT, -1.15): return "Hatch off kept ground."
		for seed_value: int in range(1, 51):
			farm.set_world_seed(seed_value)
			var seams: Array = ClaimCase.draw_secret(seed_value).seams
			if seams.size() != 3: return "Missing seam."
			for pair: Array in seams:
				farm.claim_state.stake = {"good": true, "seam": pair}
				var site: Vector2 = WellRig.pad_for(farm).site
				farm.well_state = {"stage": "done", "site": [site.x, site.y]}
				var stake: Vector2 = P.stake_at(farm)
				if maxf(absf(stake.x), absf(stake.y)) >= ClaimCase.MAP_EDGE or not is_equal_approx(stake.distance_to(site), 8.0) or Terrain.is_near_water(Terrain.cell_at(stake)) or ClaimCase.in_footprint(stake, 1.0):
					return "Bad stake %s at seed %d" % [stake, seed_value]
				if Structures.rock_at(Terrain.cell_at(stake), farm.dug, farm.stone_pieces, seed_value):
					return "Stake in a rock at %s, seed %d" % [stake, seed_value]
				if not P.gauge_at(farm).is_equal_approx(site + Vector2(0, 2.8)): return "Gauge moved."
				for at: Vector2 in [ClaimCase.ROVER_AT, ClaimCase.PUDDLE_AT, ClaimCase.BOARD_AT, ClaimCase.FLAG_AT, ClaimCase.MARK_AT, ClaimCase.ROZ_AT, ClaimCase.POST_AT, ClaimCase._v(pair), stake, P.gauge_at(farm)]:
					if at.distance_to(P.HATCH_AT) < 2.8: return "Too close to %s" % at
				for part: Array in [[Vector3.ZERO, WellSite.RIG_SIZE], [Vector3.ZERO, WellSite.PLATE_SIZE], [WellSite.GAUGE_AT, WellSite.GAUGE_SIZE],
						[BarrelSite.PUMP_AT, BarrelSite.PUMP_SIZE], [BarrelSite.TANK_AT, BarrelSite.TANK_SIZE], [BarrelSite.WEIGHT_AT, BarrelSite.WEIGHT_SIZE],
						[BarrelSite.HANG_AT, BarrelSite.WEIGHT_SIZE], [Vector3(1.25, 0, -0.6), Vector3.ONE * 1.5]]:
					# The pad turns to face the camera. Measure in its own axes.
					var local: Vector2 = (P.HATCH_AT - site).rotated(ClaimPatch.yaw_for(ClaimPatch.FACE_VIEW_DEG))
					var delta: Vector2 = (local - Vector2(part[0].x, part[0].z)).abs() - Vector2(part[1].x, part[1].z) * 0.5
					if delta.max(Vector2.ZERO).length() < 2.15: return "Hatch by %s at %s" % [part, site]
		return "")

func test_stake_moves_and_plate_sits_on_base() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		Offers._before_patch(farm)
		farm.side_quests()
		var props := PatchQuestProps.new()
		props.refresh(farm)
		var why: String = ""
		var site: Vector2 = ClaimCase._v(farm.well_state.site)
		for kind: String in ["fence", "wall", "hole"]:
			var old: Vector2 = P.stake_at(farm)
			var cell: Vector2i = Terrain.cell_at(old)
			match kind:
				"fence": farm.structures[cell] = {"kind": "fence", "rot": 0}
				"wall": farm.stone_pieces[cell] = StonePieces.WALL
				"hole": farm.dug[cell] = 1
			props.refresh(farm)
			var at: Vector2 = P.stake_at(farm)
			stand(farm, Host, "stake")
			if old == at or not is_equal_approx(at.distance_to(site), 8.0) or props.get_node("Stake").position != ClaimPatch.ground(at) or P.wanted(farm, Host).get("at") != at:
				why += "Stake or prompt stuck in " + kind
		farm.side_state[P.ID].merge({"stage": "settled", "pick": "back"}, true)
		props.refresh(farm)
		var plate: Node3D = props.get_node("Paint")
		var board: MeshInstance3D = plate.get_child(0)
		var bottom: float = plate.position.y + board.position.y + board.mesh.get_aabb().position.y
		if not is_equal_approx(bottom, ClaimPatch.ground(site).y + WellSite.PLATE_SIZE.y): why += "Paint off the plate."
		props.free()
		return why)

func test_stake_steps_off_rocks_and_survives_a_full_ring() -> String:
	return First.new()._with_farm(func(farm: Node, _w: Node) -> String:
		farm.quest_state[P.ID] = {}
		var rock := Vector2.INF
		for id: Variant in FarmBoulders.layout(farm.world_seed):
			if id is StringName:
				rock = FarmBoulders.layout(farm.world_seed)[id]
				break
		if not rock.is_finite(): return "No boulder to try."
		# Put the well so that the first choice is the middle of a boulder.
		var site: Vector2 = rock
		for i: int in 8:
			site = rock - P.LINE_M * (site - ClaimCase.CENTER).normalized()
		farm.well_state = {"stage": "done", "site": [site.x, site.y]}
		if (site + P.LINE_M * (site - ClaimCase.CENTER).normalized()).distance_to(rock) > 0.5: return "The try missed the boulder."
		var stake: Vector2 = P.stake_at(farm)
		if Structures.rock_at(Terrain.cell_at(stake), farm.dug, farm.stone_pieces, farm.world_seed) or not is_equal_approx(stake.distance_to(site), P.LINE_M): return "Stake left in the boulder."
		# Dig the whole ring: the first dry spot on the map still holds the stake.
		var want := Vector2.INF
		for i: int in 16:
			var at: Vector2 = site + P.LINE_M * (site - ClaimCase.CENTER).normalized().rotated(i * TAU / 16)
			farm.dug[Terrain.cell_at(at)] = 1
			if not want.is_finite() and maxf(absf(at.x), absf(at.y)) < ClaimCase.MAP_EDGE and not Terrain.is_near_water(Terrain.cell_at(at)): want = at
		return "" if want.is_finite() and P.stake_at(farm).is_equal_approx(want) else "A full ring lost the stake.")

func test_gauge_yields_to_a_nearer_hatch() -> String:
	return First.new()._with_farm(func(farm: Node, w: Node) -> String:
		Offers._before_patch(farm)
		farm.side_quests()
		farm.side_state[P.ID].stage = "asked"
		var hatch: Vector2 = P.HATCH_AT
		var gauge: Vector2 = hatch + Vector2(0, -2.8)
		farm.well_state.site = [gauge.x, gauge.y - 2.8]
		w.stand(Host, ClaimPatch.ground(hatch + Vector2(0, -1.3)))
		if P.wanted(farm, Host).get("job", "") == "gauge":
			return "Gauge stole E from the hatch."
		w.stand(Host, ClaimPatch.ground(gauge + Vector2(0.4, 0)))
		return "" if P.wanted(farm, Host).get("job", "") == "gauge" else "Gauge lost its own spot.")

func test_pump_and_gauge() -> String:
	var world := preload("res://tests/test_claim_world.gd").new()
	var saved: Dictionary = world._saved()
	var farm: Node = await world._open_farm()
	Offers._before_patch(GameState)
	GameState.side_quests()
	GameState.well_changed.emit()
	var stake: Vector2 = P.stake_at(GameState)
	await world._park(farm, stake + Vector2(3.4, 0))
	await world._stand(stake + Vector2.RIGHT)
	var why: String = ""
	if farm.verb_target().get("patch") != "talk": why += " Handset lost E."
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	if GameState.side_state[P.ID].stage != "asked": why += " E did not call Chet."
	world._tree().root.push_input(world._press(KEY_ESCAPE)) # Put his speech card away.
	await world._frames(3)
	world._tree().root.push_input(world._press(KEY_F))
	await world._frames(3)
	if CoopWalkers.on_foot() or farm.verb_target().has("patch"): why += " Rover lost F."
	await world._park(farm, stake + Vector2(12, 0))
	var site: Vector2 = ClaimCase._v(GameState.well_state.site)
	await world._stand(site + Vector2.RIGHT * 1.4)
	GameState.barrel_setup()
	if farm.verb_target().get("barrel") != "pump": why += " Pump lost E."
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	var pump: Node = world._tree().get_first_node_in_group(BarrelUI.GROUP)
	if pump == null: why += " E missed pump."
	else: pump.free()
	# Between the pump and the gauge, both in reach, nearer the pump: the pump keeps E.
	var toward: Vector2 = (P.gauge_at(GameState) - site).normalized()
	await world._stand(site + toward * 1.25)
	if site.distance_to(P.gauge_at(GameState)) - 1.25 > 1.6: why += " Overlap spot misses the gauge."
	if farm.verb_target().get("barrel") != "pump": why += " Gauge took E from the nearer pump."
	await world._stand(P.gauge_at(GameState) + Vector2.RIGHT * 1.65)
	if farm.verb_target().has("patch"): why += " Gauge reaches too far."
	await world._stand(P.gauge_at(GameState) + Vector2.RIGHT * 0.6)
	if farm.verb_target().get("patch") != "gauge": why += " Gauge lost E."
	world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	world._tree().root.push_input(world._press(KEY_E))
	var pages: int = 0
	for child: Node in farm.get_children():
		if child is SideCardUI:
			pages += 1
			# A friend's wrong sum puts a hint on this card. The number half typed here stays.
			GameState.side_state[P.ID].found = 15
			GameState.side_changed.emit()
			child._number.text = "7."
			GameState.side_state[P.ID].merge({"found": 15 | P.HINT_BIT, "value": 15.0}, true)
			GameState.side_changed.emit()
			if not is_instance_valid(child._number) or not child._number.is_inside_tree() or child._number.text != "7.": why += " A friend's sum wiped a half-typed number."
			child._shell.note.text = P.hint("asked", 15.0)
			GameState.side_state[P.ID].stage = "summed"
			GameState.side_changed.emit()
			if child._shell.note.text != "": why += " A friend's sum left the old hint on the card."
			child.free()
	var original: Callable = FarmCommands.remote
	var sent: Array = []
	GameState.side_state[P.ID].stage = "unsure"
	await world._stand(P.HATCH_AT + Vector2.RIGHT)
	FarmCommands.remote = func(action: StringName, args: Array) -> Dictionary:
		sent.append([action, args])
		await world._tree().process_frame
		return {"ok": false, "line": P.line("shut")}
	FarmCommands.guest = true
	for i: int in 2: world._tree().root.push_input(world._press(KEY_E))
	await world._frames()
	FarmCommands.remote = original
	FarmCommands.guest = false
	if sent != [[&"side_step", [P.ID, "open", "unsure"]]]: why += " Double press sent %s." % [sent]
	world._end_farm(farm)
	world._put_back(saved)
	return why if pages == 1 else "Wrong number of cards %d" % pages
