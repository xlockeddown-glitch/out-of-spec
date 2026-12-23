extends RefCounted
## Slice 512: groups move from the rack, stay together overnight and walk their own line.
## The co-op side is in test_burrow_coop.gd, the pages in test_burrow_bed_ui.gd.

const CaseTest = preload("res://tests/test_burrow_case.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const HOST: String = GameState.HOST_PLAYER_ID
const FRIEND: String = "player_2"
const KIND: String = "curlyhair"


# --- Setup -------------------------------------------------------------------------

func _stand(walkers: Node, who: String, station: String) -> void:
	var at: Vector3 = WalkArea.get_area(BurrowEnd.ID).cell_to_world(BurrowEnd.CELLS[station])
	walkers.in_area[who] = { "area": BurrowEnd.ID, "pose": [at.x, at.y, at.z, 0.0, 0.0] }


## A farm at "beds" on day 12, its host at the beds.
func _with_farm(body: Callable) -> String:
	var held: float = GameClock.elapsed_days
	var held_guest: bool = FarmCommands.guest
	var held_waits: bool = GameClock.morning_waits
	GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 18.0)
	GameClock.morning_waits = false
	FarmCommands.guest = false
	var farm: GameStateScript = CaseTest.new()._farm()
	farm.set_world_seed(512)
	farm.burrow_end_state = SoilTest.new()._book("beds")
	var walkers: Node = SoilTest.new()._walkers_for(farm)
	_stand(walkers, HOST, "bays")
	var result: Variant = body.call(farm, walkers)
	var problem: String = result if result is String else "The test stopped early."
	walkers.free()
	farm.free()
	GameClock.elapsed_days = held
	GameClock.morning_waits = held_waits
	FarmCommands.guest = held_guest
	return problem


## Moves the clock to the first hour of `day` when `kind` is at `part`. False if it never is.
func _hour(kind: String, day: int, part: SpiderHabits.Part) -> bool:
	for quarter: int in 96:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, quarter / 4.0 + 0.05)
		if SpiderHabits.part_now(kind) == part:
			return true
	return false


func _refused(answer: Dictionary, key: String) -> bool:
	return not answer["ok"] and answer["line"] == BurrowCase.line(key)


# --- Settling ----------------------------------------------------------------------

func test_settle_moves_every_count_without_sale_or_time() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for count: int in range(1, 7):
			for spare: int in [0, 2]:
				farm.burrow_end_state = SoilTest.new()._book("beds")
				farm.pairing_state["slings"] = { KIND: count + spare }
				var start: float = GameClock.elapsed_days
				var credits: int = farm.credits
				var sold: int = farm.burrow_end_state["sold"]
				var before: int = Pairing.sling_count(farm)
				var answer: Dictionary = farm.burrow_settle(KIND, count)
				var home: Dictionary = farm.burrow_end_state["homes"].get(KIND, {})
				if not answer["ok"] or Pairing.sling_count(farm) + home.get("count", 0) != before:
					return "Count %d was not moved from rack to home: %s, %s." % [count, answer, farm.pairing_state["slings"]]
				if farm.pairing_state["slings"].has(KIND) != (spare > 0) or Pairing.problem(farm.pairing_state, Pairing.mothers(farm)) != "":
					return "An empty rack key is erased and the rack stays valid: %s." % farm.pairing_state
				if farm.credits != credits or farm.burrow_end_state["sold"] != sold or GameClock.elapsed_days != start:
					return "Settling is free and takes no time."
				if farm.burrow_end_stage != "settled" or home["walk"] != -1.0 or home["day"] != 12:
					return "The home is not written: %s." % farm.burrow_end_state
		return "")


func test_settle_refusals_are_free() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.pairing_state["slings"] = { KIND: 3, "crystal_weaver": 2, "orbital_silk_spinner": 2, "curlyhair+mexican_redknee": 2 }
		var rows: Array = [["crystal_weaver", 1, "home/tree"], ["orbital_silk_spinner", 1, "home/tree"],
			["curlyhair+mexican_redknee", 1, "home/kind"], ["unknown", 1, "home/kind"], ["mexican_redknee", 1, "home/none"],
			[KIND, 0, "home/count"], [KIND, 7, "home/count"], [KIND, 4, "home/count"]]
		var state: Dictionary = farm.burrow_end_state.duplicate(true)
		var rack: Dictionary = farm.pairing_state["slings"].duplicate(true)
		var xp: int = farm.lab_xp
		var credits: int = farm.credits
		var now: float = GameClock.elapsed_days
		for row: Array in rows:
			var answer: Dictionary = farm.burrow_settle(row[0], row[1])
			if not _refused(answer, row[2]) or farm.burrow_end_state != state or farm.pairing_state["slings"] != rack:
				return "This refusal was wrong or not free: %s, %s." % [row, answer]
		_stand(walkers, HOST, "bench")
		if not _refused(farm.burrow_settle(KIND, 1), "too_far_bays"):
			return "Not from the bench."
		walkers.in_area.erase(HOST)
		if not _refused(farm.burrow_settle(KIND, 1), "not_inside"):
			return "Not from outside."
		_stand(walkers, HOST, "bays")
		farm.burrow_end_state = SoilTest.new()._book("probes")
		if not _refused(farm.burrow_settle(KIND, 1), "home/before"):
			return "No group before the beds."
		if farm.pairing_state["slings"] != rack or farm.lab_xp != xp:
			return "A refusal took slings or gave XP."
		farm.burrow_end_state = state.duplicate(true)
		farm.burrow_settle(KIND, 1)
		var after: Dictionary = farm.burrow_end_state.duplicate(true)
		if not _refused(farm.burrow_settle(KIND, 1), "home/occupied") or farm.burrow_end_state != after:
			return "A bay takes one group."
		var bed: Dictionary = SoilTest.new()._bed(KIND)
		var dug: Dictionary = farm.burrow_bed(KIND, bed["depth"], bed["water"], bed["pipe"])
		if not _refused(dug, "home/lives_here") or farm.burrow_end_state != after:
			return "A home must protect its bed: %s." % dug
		if farm.credits != credits or GameClock.elapsed_days != now or farm.lab_xp != xp + 25:
			return "The refusals must cost nothing and only the first group earns XP."
		return "")


func test_guest_guards_and_wire_types() -> String:
	for args: Array in [[KIND, 1.0], [KIND, true], [1, 1], [KIND, 1, HOST]]:
		if FarmCommands.problem(&"burrow_settle", args) == "":
			return "The host accepted bad settle arguments: %s." % [args]
	for args: Array in [[KIND, 0], [KIND, "yes"], [1, false], [KIND, true, HOST]]:
		if FarmCommands.problem(&"burrow_walk", args) == "":
			return "The host accepted bad walk arguments: %s." % [args]
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.pairing_state["slings"] = { KIND: 2 }
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		FarmCommands.guest = true
		var settle: Dictionary = farm.burrow_settle(KIND, 2)
		var walk: Dictionary = farm.burrow_walk(KIND, true)
		FarmCommands.guest = false
		if not _refused(settle, "not_host") or not _refused(walk, "not_host") or farm.burrow_end_state != before:
			return "A guest cannot apply either command locally."
		_stand(walkers, HOST, "bench")
		if not _refused(farm.burrow_walk(KIND, true), "too_far_bays"):
			return "Walk checks reach before looking for the home."
		walkers.in_area.erase(HOST)
		return "" if _refused(farm.burrow_walk(KIND, false), "not_inside") else "No walk from outside.")


## The six beds stay right once somebody can live there, whatever the sums say later.
func test_finished_beds_stay_right_past_beds() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.pairing_state["slings"] = { KIND: 1 }
		farm.burrow_settle(KIND, 1)
		var other: String = BurrowSoil.KINDS[1]
		farm.burrow_end_state["bays"][other] = { "depth": 5, "water": 0, "pipe": 18 }
		for stage: String in ["beds", "settled", "walkout"]:
			farm.burrow_end_state["stage"] = stage
			if not BurrowSoil.is_right(farm, other):
				return "At '%s' a finished bed is no longer right." % stage
		var dug: Dictionary = farm.burrow_bed(other, 30, 23, 25)
		return "" if _refused(dug, "bed/done") else "A finished bed is left alone: %s." % dug)


func test_xp_is_paid_once_a_kind() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		var xp: int = farm.lab_xp
		for kind: String in BurrowSoil.KINDS:
			farm.pairing_state["slings"][kind] = 2
			farm.burrow_settle(kind, 1)
			farm.burrow_settle(kind, 1)
		return "" if farm.lab_xp == xp + 25 * 6 else "Six bays pay 150 XP, not %d." % (farm.lab_xp - xp))


# --- The walk ------------------------------------------------------------------------

func test_walk_waits_for_a_later_dusk_and_happens_once() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		for kind: String in BurrowSoil.KINDS:
			farm.burrow_end_state = SoilTest.new()._book("beds")
			farm.pairing_state["slings"] = { kind: 2 }
			GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 8.0)
			if not _refused(farm.burrow_walk(kind, true), "home/missing"):
				return "Nobody lives there yet."
			farm.burrow_settle(kind, 2)
			if not _hour(kind, 12, SpiderHabits.Part.DUSK):
				return "No dusk for %s." % kind
			if not _refused(farm.burrow_walk(kind, true), "home/next_day"):
				return "%s stay together on their first farm day." % kind
			if not _hour(kind, 13, SpiderHabits.Part.DAY):
				return "No day for %s." % kind
			if not _refused(farm.burrow_walk(kind, true), "home/dusk"):
				return "%s do not walk by day." % kind
			if not _hour(kind, 13, SpiderHabits.Part.DUSK):
				return "No dusk for %s." % kind
			var xp: int = farm.lab_xp
			var credits: int = farm.credits
			var walked: Dictionary = farm.burrow_walk(kind, false)
			var started: float = farm.burrow_end_state["homes"][kind]["walk"]
			if not walked["ok"] or started != GameClock.elapsed_days or farm.burrow_end_stage != "walkout" \
					or farm.lab_xp != xp or farm.credits != credits:
				return "At the next dusk %s begin: %s, %s." % [kind, walked, farm.burrow_end_state]
			GameClock.elapsed_days += 1.0
			if not _refused(farm.burrow_walk(kind, true), "home/walked") or farm.burrow_end_state["homes"][kind]["walk"] != started:
				return "They walk once."
		return "")


func test_it_waits_for_company_but_nobody_can_hold_it_up() -> String:
	return _with_farm(func(farm: GameStateScript, walkers: Node) -> String:
		farm.pairing_state["slings"] = { KIND: 2, "mexican_redknee": 2 }
		farm.burrow_settle(KIND, 2)
		farm.burrow_settle("mexican_redknee", 2)
		if not _hour(KIND, 13, SpiderHabits.Part.DUSK):
			return "No dusk."
		_stand(walkers, FRIEND, "stove")
		var before: Dictionary = farm.burrow_end_state.duplicate(true)
		var first: Dictionary = farm.burrow_walk(KIND, false)
		if first["ok"] or first.get("sound") != BurrowHomes.COMPANY_SOUND or farm.burrow_end_state != before \
				or first["line"] != BurrowCase.line("home/company") % CoopUI.player_name(FRIEND, farm):
			return "The first ask names the friend and changes nothing: %s." % first
		if not farm.burrow_walk(KIND, true)["ok"]:
			return "'Begin without them' goes."
		walkers._on_player_left(FRIEND)
		if not _hour("mexican_redknee", 14, SpiderHabits.Part.DUSK):
			return "No dusk."
		var alone: Dictionary = farm.burrow_walk("mexican_redknee", false)
		return "" if alone["ok"] else "A friend who left no longer counts: %s." % alone)


# --- The line ------------------------------------------------------------------------

func test_line_is_bounded_spaced_and_ends_at_its_own_mouths() -> String:
	for count: int in range(1, 7):
		var mouths: Array[Vector2] = BurrowHomes.mouths(count)
		if mouths.size() != count or BurrowHomes.FOLLOW_M < 0.35:
			return "A group needs one mouth each and at least 0.35 m along the path."
		for i: int in mouths.size():
			for j: int in i:
				if mouths[i].distance_to(mouths[j]) < 0.9:
					return "Two mouths are too close: %s, %s." % [mouths[i], mouths[j]]
		var last: Array[Vector2] = []
		last.resize(count)
		last.fill(BurrowHomes.START)
		var most: float = BurrowHomes.line_length(count) / 200.0 + 0.0001
		for step: int in 201:
			var poses: Array = []
			for index: int in count:
				poses.append(BurrowHomes.walk_at(index, count, step / 200.0))
				var at: Vector2 = poses[index]["position"]
				if absf(at.x) > 1.7 or absf(at.y) > 1.7:
					return "Count %d step %d left the bed: %s." % [count, step, at]
				if at.distance_to(last[index]) > most:
					return "Count %d step %d jumped." % [count, step]
				last[index] = at
				if step == 0 and (at != BurrowHomes.START or poses[index]["out"]):
					return "At the start all are inside the starter burrow."
				if index > 0 and poses[index]["out"] and at.distance_to(poses[index - 1]["position"]) < 0.3:
					return "The line came too close at count %d, step %d." % [count, step]
				if step == 200 and (at.distance_to(mouths[count - 1 - index]) > 0.0001 or not poses[index]["home"]):
					return "Spider %d of %d did not reach her own mouth." % [index, count]
	return ""


# --- Saves ---------------------------------------------------------------------------

## A second farm that loaded `save`, or the problem.
func _loaded(save: Dictionary, body: Callable) -> String:
	var other: GameStateScript = CaseTest.new()._farm()
	var walkers: Node = SoilTest.new()._walkers_for(other)
	var problem: String = other.farm_from_dict(save)
	if problem == "":
		other.update_quests_on_load()
		_stand(walkers, HOST, "bays")
		problem = body.call(other)
	walkers.free()
	other.free()
	return problem


func test_old_and_new_books_load_and_play_on() -> String:
	return _with_farm(func(farm: GameStateScript, _walkers: Node) -> String:
		farm.pairing_state["slings"] = { KIND: 4 }
		var save: Dictionary = farm.farm_to_dict()
		var four: Dictionary = { "stage": "met", "day": 12, "hatched": [KIND], "sold": 0 }
		save["burrow_end_state"] = four
		var why: String = _loaded(save, func(other: GameStateScript) -> String:
			return "" if other.burrow_end_state["homes"] == {} and other.burrow_end_stage == "met" else "Four keys: %s." % other.burrow_end_state)
		if why != "":
			return why
		var seven: Dictionary = SoilTest.new()._book("beds")
		seven.erase("homes")
		seven.erase("rounds")
		seven.erase("order")
		save["burrow_end_state"] = seven
		why = _loaded(save, func(other: GameStateScript) -> String:
			var answer: Dictionary = other.burrow_settle(KIND, 4)
			return "" if answer["ok"] else "Seven keys play on: %s." % answer)
		if why != "":
			return why
		farm.burrow_settle(KIND, 4)
		if not _hour(KIND, 13, SpiderHabits.Part.DUSK):
			return "No dusk."
		farm.burrow_walk(KIND, true)
		GameClock.elapsed_days += BurrowHomes.WALK_H / 2.0 / GameClock.HOURS_PER_DAY
		var state: Dictionary = farm.burrow_end_state.duplicate(true)
		why = _loaded(farm.farm_to_dict(), func(other: GameStateScript) -> String:
			var gone: float = BurrowHomes.progress(other.burrow_end_state["homes"][KIND])
			return "" if other.burrow_end_state == state and absf(gone - 0.5) < 0.001 else "Mid-walk: %s, %s." % [other.burrow_end_state, gone])
		if why != "":
			return why
		# A clock moved behind the save, and numbers no farm reaches.
		for row: Array in [[900, 901.5], [1000000000000000, 1e300], [1000000000000000, -1.0]]:
			var later: Dictionary = farm.farm_to_dict()
			later["burrow_end_state"]["homes"][KIND] = { "count": 4, "day": row[0], "walk": row[1] }
			later["burrow_end_state"]["stage"] = "settled" if row[1] < 0.0 else "walkout"
			why = _loaded(later, func(other: GameStateScript) -> String:
				var home: Dictionary = other.burrow_end_state["homes"][KIND]
				return "" if home["walk"] == (-1.0 if row[1] < 0.0 else GameClock.elapsed_days) and home["day"] <= GameClock.get_day_index() \
						and BurrowCase.problem(other.burrow_end_state) == "" else "%s is mended to now: %s." % [row, home])
			if why != "":
				return why
		return "")


## `stage` with the given homes.
func _homes_book(stage: String, homes: Variant) -> Dictionary:
	var state: Dictionary = SoilTest.new()._book("beds")
	state["stage"] = stage
	state["homes"] = homes
	return state


func test_bad_books_are_refused_and_data_changes_no_verdict() -> String:
	var rest: Dictionary = { "count": 2, "day": 20, "walk": -1.0 }
	var gone: Dictionary = { "count": 2, "day": 20, "walk": 21.5 }
	var good: Array = [_homes_book("beds", {}), _homes_book("settled", { KIND: rest }),
		_homes_book("walkout", { KIND: gone }), _homes_book("walkout", { KIND: gone, "mexican_redknee": rest })]
	var probes: Dictionary = _homes_book("beds", {})
	probes["stage"] = "probes"
	probes["bays"] = {}
	probes["homes"] = { KIND: rest }
	var bads: Array = [probes, _homes_book("beds", { KIND: rest }), _homes_book("settled", {}),
		_homes_book("settled", { KIND: gone }), _homes_book("walkout", { KIND: rest }), _homes_book("walkout", {}),
		_homes_book("settled", []), _homes_book("settled", { "crystal_weaver": rest }),
		_homes_book("settled", { "curlyhair+mexican_redknee": rest }), _homes_book("settled", { "house_cat": rest })]
	for row: Variant in [[], {}, { "count": 2, "day": 20 }, { "count": 2, "day": 20, "walk": -1.0, "off": 1 },
			{ "count": 0, "day": 20, "walk": -1.0 }, { "count": 7, "day": 20, "walk": -1.0 }, { "count": 2.0, "day": 20, "walk": -1.0 },
			{ "count": 2, "day": -1, "walk": -1.0 }, { "count": 2, "day": 20.0, "walk": -1.0 }]:
		bads.append(_homes_book("settled", { KIND: row }))
	for walk: Variant in [-1, -2.0, 19.5, INF, NAN, 21]:
		bads.append(_homes_book("walkout", { KIND: { "count": 2, "day": 20, "walk": walk } }))
	for stage: String in ["settled", "walkout"]:
		var missing_bay: Dictionary = _homes_book(stage, { KIND: rest if stage == "settled" else gone })
		missing_bay["bays"].erase("basalt_thermal_vent")
		bads.append(missing_bay)
	for key: String in ["bays", "records", "probes"]:
		var partial: Dictionary = _homes_book("beds", {})
		partial.erase(key)
		bads.append(partial)
	for keys: int in [4, 7]:
		var short: Dictionary = _homes_book("settled", { KIND: rest })
		short.erase("homes")
		short.erase("rounds")
		short.erase("order")
		if keys == 4:
			for key: String in ["probes", "records", "bays"]:
				short.erase(key)
		bads.append(short)
	for book: Dictionary in good:
		if BurrowCase.problem(book) != "":
			return "A good book must load: %s for %s." % [BurrowCase.problem(book), book]
	for book: Dictionary in bads:
		if BurrowCase.problem(book) == "":
			return "This book was let in: %s." % book
	var species: Dictionary = DataManager._records[GameState.SPECIES_TABLE]
	var words: Variant = DataManager._raw[BurrowCase.TABLE]
	DataManager._records[GameState.SPECIES_TABLE] = {}
	DataManager._raw[BurrowCase.TABLE] = {}
	var passed: bool = good.all(func(book: Dictionary) -> bool: return BurrowCase.problem(book) == "")
	var refused: bool = bads.all(func(book: Dictionary) -> bool: return BurrowCase.problem(book) != "")
	DataManager._records[GameState.SPECIES_TABLE] = species
	DataManager._raw[BurrowCase.TABLE] = words
	return "" if passed and refused else "Damaged data changed a verdict."


# --- The quest -----------------------------------------------------------------------

func test_the_lamp_quest_is_still_paid_once_at_walkout() -> String:
	return SoilTest.new()._house("beds", "bays", func(farm: GameStateScript) -> String:
		farm.burrow_end_state["stage"] = "walkout"
		farm.burrow_end_state["homes"][KIND] = { "count": 1, "day": 1, "walk": 2.5 }
		var xp: int = farm.lab_xp
		for i: int in 2:
			farm.update_quests()
			farm.claim_quests()
		var points: int = int((farm.quest_points.get(HOST, {}) as Dictionary).get(BurrowCase.QUEST, 0))
		return "" if farm.lab_xp == xp + 40 and points == 1 else "The lamp pays 40 lab XP and 1 QP once: %d XP, %d QP." % [farm.lab_xp - xp, points])


# --- The room ------------------------------------------------------------------------

func _young(room: Node) -> Array[Node]:
	return room.find_children("Young*", "", true, false)


func _running(room: Node) -> int:
	return _young(room).filter(func(node: Node) -> bool: return node.is_processing()).size()


func _view(camera: IsoCamera) -> Array:
	return [camera.target, camera.follow_smoothing, camera.ortho_size_m, camera.v_offset]


func test_six_full_bays_rest_and_the_camera_comes_back() -> String:
	var page: RefCounted = PageTest.new()
	return await page._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var room := world._tree().get_first_node_in_group(BurrowEndRoom.GROUP) as BurrowEndRoom
		var state: Dictionary = GameState.burrow_end_state
		for kind: String in BurrowSoil.KINDS:
			state["homes"][kind] = { "count": 6, "day": GameClock.get_day_index() - 1, "walk": -1.0 }
		state["stage"] = "settled"
		var at_bays: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["bays"])
		var at_bench: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["bench"])
		scene.walker.position = at_bays
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		if _young(room).size() != 36 or _running(room) != 0:
			return "Six full bays are 36 at rest: %d, %d running." % [_young(room).size(), _running(room)]
		# Keep the six-spider arrival check on an evening when all six doors are open.
		var evening: int = GameClock.get_day_index()
		for offset: int in BurrowBook.CYCLE:
			if _hour(KIND, evening + offset, SpiderHabits.Part.DUSK) and BurrowBook.at_home(KIND, 6, evening + offset) == 6:
				break
		if SpiderHabits.part_now(KIND) != SpiderHabits.Part.DUSK or BurrowBook.at_home(KIND, 6, GameClock.get_day_index()) != 6:
			return "No dusk with all six doors open."
		await world._frames(3)
		var home: Dictionary = state["homes"][KIND]
		var bay: Node = room.get_node("Bay1")
		var first: Node3D = bay.get_node("Home/Young1")
		if not first.is_visible_in_tree() or not (bay.get_node("Home/Door") as Node3D).visible or _running(room) != 0:
			return "At dusk the group waits by the one door."
		var was: Array = _view(scene.camera)
		# Walking off.
		room.watch(KIND)
		await world._frames(3)
		if scene.camera.target != room.get_node("Bay1"):
			return "Watch goes to the bay."
		scene.walker.position = at_bench
		await world._frames(3)
		if _view(scene.camera) != was:
			return "Walking off puts the camera back: %s, not %s." % [_view(scene.camera), was]
		# ui_cancel.
		scene.walker.position = at_bays
		await world._frames(3)
		room.watch(KIND)
		await world._frames(3)
		world._tree().root.push_input(world._press(KEY_ESCAPE))
		await world._frames(3)
		if _view(scene.camera) != was:
			return "Escape puts the camera back: %s, not %s." % [_view(scene.camera), was]
		# A walk begins: whoever is at the beds gets it by itself, and it ends by itself.
		var screen: BurrowBedUI = await page._use(world, scene, "bays")
		if screen == null:
			return "The beds did not open."
		var answer: Dictionary = GameState.burrow_walk(KIND, false, HOST)
		if not answer["ok"]:
			return "The walk should begin at dusk: %s." % answer
		GameClock.elapsed_days = home["walk"] + 0.45 / GameClock.HOURS_PER_DAY
		await world._frames(3)
		if is_instance_valid(screen) or scene.camera.target != room.get_node("Bay1"):
			return "A walk takes whoever is at the beds to the bay."
		if _running(room) < 1 or _running(room) > 6 or not first.visible or first != bay.get_node("Home/Young1"):
			return "Only one line runs, with the same spiders: %d." % _running(room)
		if not (room._homes[KIND]["silk"][0] as MeshInstance3D).visible:
			return "The silk should follow the leader."
		GameClock.elapsed_days = home["walk"] + BurrowHomes.WALK_H / GameClock.HOURS_PER_DAY
		await world._frames(3)
		if _view(scene.camera) != was or _running(room) != 0:
			return "The end of the walk puts the camera back: %s, %d running." % [_view(scene.camera), _running(room)]
		# As many burrows as spiders.
		var burrows: int = room.get_node("Bay1/Home").get_children().filter(
			func(node: Node) -> bool: return node.name.begins_with("Mouth") and node.visible).size()
		if burrows != 6 or (bay.get_node("Home/Door") as Node3D).visible or (bay.get_node("Dug") as Node3D).visible:
			return "Six spiders, six burrows: %d." % burrows
		for i: int in 6:
			var young := bay.get_node("Home/Young%d" % (i + 1)) as Node3D
			var mouth := bay.get_node("Home/Mouth%d" % (6 - i)) as Node3D
			var offset: Vector3 = young.position - mouth.position
			if not young.visible or Vector2(offset.x, offset.z).length() > 0.001:
				return "Each young one comes to her own door at dusk."
		# Elsewhere in the house: a line, and the camera stays.
		scene.walker.position = at_bench
		await world._frames(3)
		state["homes"]["mexican_redknee"]["walk"] = GameClock.elapsed_days
		GameState.burrow_end_changed.emit()
		await world._frames(3)
		if scene.camera.target != was[0] or scene._hint.text != PlayerText.glue(BurrowCase.line("home/walk_elsewhere") % Substrates.species_name("mexican_redknee")):
			return "Away from the beds there is only a line: %s." % scene._hint.text
		# By day none are in sight.
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 12.0)
		await world._frames(3)
		for node: Node in _young(room):
			var kind: String = BurrowSoil.KINDS[int(str(node.get_parent().get_parent().name).trim_prefix("Bay")) - 1]
			if SpiderHabits.part_now(kind) == SpiderHabits.Part.DAY and (node as Node3D).visible:
				return "By day they sit inside."
		# A line caught by the light still finishes.
		var late: Dictionary = state["homes"]["terracotta_knee"]
		late["walk"] = GameClock.elapsed_days
		GameClock.elapsed_days += 0.45 / GameClock.HOURS_PER_DAY
		await world._frames(3)
		var leader := room._homes["terracotta_knee"]["spiders"][0] as Node3D
		if SpiderHabits.part_now("terracotta_knee") != SpiderHabits.Part.DAY or not leader.visible or _running(room) < 1:
			return "A line under way does not vanish at dawn."
		GameClock.elapsed_days += 1.0 / GameClock.HOURS_PER_DAY
		await world._frames(3)
		return "" if _young(room).size() <= 36 and _running(room) == 0 else "At rest nobody runs: %d." % _running(room))
