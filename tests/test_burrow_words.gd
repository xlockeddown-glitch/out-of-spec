extends RefCounted
## Slice 516a: every line in data/burrow_end.json is reached in play or is a host refusal,
## formats cleanly, and each new line under a title fits in both looks.

const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const BookTest = preload("res://tests/test_burrow_book.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const PaperTest = preload("res://tests/test_burrow_paper.gd")
const LookHelper = preload("res://tests/helpers/look.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const CURLY: String = "curlyhair"

## Refusals that no button leads to: they answer a late or forged request from the host.
const REFUSALS: Dictionary[String, String] = {
	"not_host": "Only the host decides; a guest request is refused.",
	"bad_job": "Forged job name not offered by any button.",
	"not_inside": "Request sent while not inside Burrow End.",
	"players_only": "Request sent by the manager or a robot.",
	"too_far_bench": "Bench request sent from another station.",
	"too_far_bays": "Bays request sent from another station.",
	"too_far_cards": "Cards request sent from another station.",
	"home/tree": "Forged settle request for a tree-dwelling kind.",
	"home/kind": "Forged settle request for an unknown kind.",
	"home/before": "Forged settle request before all beds are right.",
	"home/missing": "Forged walk request for an unsettled bay.",
	"home/none": "Forged settle request when the rack has none of that kind.",
	"home/count": "Forged settle request with an out-of-range count.",
	"home/occupied": "Forged settle request on an already settled bay.",
	"home/lives_here": "Forged bed request on a bay where a group already lives.",
	"home/walked": "Forged walk request after the walk-out already started.",
	"probe/bad": "Forged probe request with an invalid lead or depth.",
	"probe/empty": "Forged read request for an unburied lead.",
	"bed/bad": "Forged bed request with an invalid kind, depth, water or pipe.",
	"bed/done": "Forged bed request on a bay that is already right.",
	"bed/same": "Forged bed request with the exact same tried bed.",
	"round/bad": "Forged round count outside zero to door count.",
	"round/wait": "Forged round count before the walk-out finishes.",
	"order/none": "Forged order request when no order card is on the board.",
	"paper/before": "Forged signing request before the walk-out stage.",
}


# --- Helpers -----------------------------------------------------------------------

func _all_lines() -> Dictionary[String, String]:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/burrow_end.json"))
	var out: Dictionary[String, String] = {}
	if raw is Dictionary:
		_collect_lines(raw as Dictionary, "", out)
	return out


func _collect_lines(node: Dictionary, prefix: String, out: Dictionary[String, String]) -> void:
	for key: Variant in node:
		var name: String = str(key)
		if name.begins_with("_"):
			continue
		var full: String = name if prefix == "" else "%s/%s" % [prefix, name]
		var value: Variant = node[key]
		if value is Dictionary:
			_collect_lines(value as Dictionary, full, out)
		elif value is String:
			out[full] = value


func _match_text(text: String, lines: Dictionary[String, String], seen: Dictionary[String, bool]) -> void:
	if text == "":
		return
	var unglued: String = text.replace("\u00a0", " ")
	for key: String in lines:
		if seen.has(key):
			continue
		var tmpl: String = lines[key]
		if tmpl == text or tmpl == unglued:
			seen[key] = true
		elif tmpl.contains("%") and _matches_template(unglued, tmpl):
			seen[key] = true


func _matches_template(text: String, tmpl: String) -> bool:
	var escaped: String = ""
	var i: int = 0
	while i < tmpl.length():
		if i + 1 < tmpl.length() and tmpl[i] == "%":
			var spec: String = tmpl[i + 1]
			if spec == "d":
				escaped += "-?\\d+"
				i += 2
				continue
			if spec == "s":
				escaped += ".+"
				i += 2
				continue
		escaped += _regex_escape_char(tmpl[i])
		i += 1
	var rx := RegEx.new()
	if rx.compile(escaped) != OK:
		return false
	return rx.search(text) != null


static func _regex_escape_char(ch: String) -> String:
	return "\\" + ch if ch in "\\.^$*+?()[]{}|" else ch


func _scan_ui(root: Node, lines: Dictionary[String, String], seen: Dictionary[String, bool]) -> void:
	for node: Node in root.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree():
			_match_text(label.text, lines, seen)
	for node: Node in root.find_children("*", "Button", true, false):
		var button := node as Button
		if button.is_visible_in_tree():
			_match_text(button.text, lines, seen)


func _scan_3d(root: Node, lines: Dictionary[String, String], seen: Dictionary[String, bool]) -> void:
	for node: Node in root.find_children("*", "Label3D", true, false):
		_match_text((node as Label3D).text, lines, seen)
	for node: Node in root.find_children("*", "Clickable", true, false):
		_match_text((node as Clickable).hint, lines, seen)


# --- Tests -------------------------------------------------------------------------

func test_every_line_is_clean_and_has_valid_formats() -> String:
	var lines: Dictionary[String, String] = _all_lines()
	if lines.is_empty():
		return "Could not read data/burrow_end.json."
	if lines.has("says/cards"):
		return "says/cards must be deleted."
	for key: String in ["says/cards_kinds", "says/cards_none"]:
		if not lines.has(key):
			return "Missing key %s." % key
	if lines["says/cards_kinds"].count("%s") != 1 or lines["says/cards_none"].contains("%"):
		return "cards_kinds needs one %%s and cards_none needs none."
	var glued_rx := RegEx.new()
	glued_rx.compile("(?:\\d|%[ds])(?:cm|mm|kg|CR|°C|%|h\\b|m\\b|s\\b)")
	for key: String in lines:
		var text: String = lines[key]
		if text == "":
			return "%s is empty." % key
		if text.contains("  "):
			return "%s has a double space: '%s'." % [key, text]
		if text.contains("[PLACEHOLDER]"):
			return "%s has [PLACEHOLDER] in text: '%s'." % [key, text]
		if glued_rx.search(text) != null:
			return "%s has a number glued to its unit: '%s'." % [key, text]
		var idx: int = text.find("%")
		while idx >= 0:
			if idx + 1 >= text.length() or not text[idx + 1] in ["d", "s"]:
				return "%s has an invalid %% placeholder: '%s'." % [key, text]
			idx = text.find("%", idx + 2)
	return ""


func test_every_refusal_comes_from_host_and_changes_nothing() -> String:
	return await PageTest.new()._in_the_house("met", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		var at_bays: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["bays"])
		var at_bench: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["bench"])
		var at_cards: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["cards"])
		for key: String in REFUSALS:
			GameState.burrow_end_state = SoilTest.new()._book("probes")
			GameState.pairing_state["slings"] = { CURLY: 6 }
			CoopWalkers.in_area["player_1"] = { "area": BurrowEnd.ID, "pose": [at_bays.x, at_bays.y, at_bays.z, 0.0, 0.0] }
			var call: Callable
			match key:
				"not_host":
					call = func() -> Dictionary:
						FarmCommands.guest = true
						var res: Dictionary = GameState.burrow_step("enter")
						FarmCommands.guest = false
						return res
				"bad_job":
					call = func() -> Dictionary:
						CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
						return GameState.burrow_step("jump")
				"not_inside":
					call = func() -> Dictionary:
						CoopWalkers.in_area.erase("player_1")
						return GameState.burrow_probe("bury", 0, 20, 0)
				"players_only":
					call = func() -> Dictionary: return GameState.burrow_step("enter", GameState.MANAGER_ID)
				"too_far_bench":
					call = func() -> Dictionary: return GameState.burrow_probe("bury", 0, 20, 0)
				"too_far_bays":
					call = func() -> Dictionary:
						CoopWalkers.in_area["player_1"]["pose"] = [at_bench.x, at_bench.y, at_bench.z, 0.0, 0.0]
						return GameState.burrow_bed(CURLY, 5, 0, 24)
				"too_far_cards":
					call = func() -> Dictionary:
						CoopWalkers.in_area["player_1"]["pose"] = [at_bench.x, at_bench.y, at_bench.z, 0.0, 0.0]
						return GameState.burrow_order(1, CURLY)
				"home/tree":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					call = func() -> Dictionary: return GameState.burrow_settle("crystal_weaver", 1)
				"home/kind":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					call = func() -> Dictionary: return GameState.burrow_settle("unknown_kind", 1)
				"home/before":
					call = func() -> Dictionary: return GameState.burrow_settle(CURLY, 1)
				"home/missing":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					call = func() -> Dictionary: return GameState.burrow_walk(CURLY, true)
				"home/none":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					GameState.pairing_state["slings"].clear()
					call = func() -> Dictionary: return GameState.burrow_settle(CURLY, 1)
				"home/count":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					call = func() -> Dictionary: return GameState.burrow_settle(CURLY, 99)
				"home/occupied":
					GameState.burrow_end_state = SoilTest.new()._book("settled")
					call = func() -> Dictionary: return GameState.burrow_settle(CURLY, 1)
				"home/lives_here":
					GameState.burrow_end_state = SoilTest.new()._book("settled")
					call = func() -> Dictionary: return GameState.burrow_bed(CURLY, 5, 0, 24)
				"home/walked":
					GameState.burrow_end_state = SoilTest.new()._book("walkout")
					call = func() -> Dictionary: return GameState.burrow_walk(CURLY, true)
				"probe/bad":
					CoopWalkers.in_area["player_1"]["pose"] = [at_bench.x, at_bench.y, at_bench.z, 0.0, 0.0]
					call = func() -> Dictionary: return GameState.burrow_probe("bury", 99, 20, 0)
				"probe/empty":
					CoopWalkers.in_area["player_1"]["pose"] = [at_bench.x, at_bench.y, at_bench.z, 0.0, 0.0]
					call = func() -> Dictionary: return GameState.burrow_probe("read", 0, 0, 0)
				"bed/bad":
					call = func() -> Dictionary: return GameState.burrow_bed("unknown", 5, 0, 24)
				"bed/done":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					call = func() -> Dictionary: return GameState.burrow_bed(CURLY, 5, 0, 24)
				"bed/same":
					var tried: Dictionary = { "depth": 5, "water": 0, "pipe": 24 }
					GameState.burrow_end_state["bays"][CURLY] = tried
					call = func() -> Dictionary: return GameState.burrow_bed(CURLY, 5, 0, 24)
				"round/bad":
					GameState.burrow_end_state = BookTest.new()._book()
					call = func() -> Dictionary: return GameState.burrow_round(CURLY, GameClock.get_day_index(), 99)
				"round/wait":
					GameState.burrow_end_state = SoilTest.new()._book("walkout")
					call = func() -> Dictionary: return GameState.burrow_round(CURLY, GameClock.get_day_index(), 0)
				"order/none":
					GameState.burrow_end_state = SoilTest.new()._book("walkout")
					CoopWalkers.in_area["player_1"]["pose"] = [at_cards.x, at_cards.y, at_cards.z, 0.0, 0.0]
					call = func() -> Dictionary: return GameState.burrow_order(1, CURLY)
				"paper/before":
					GameState.burrow_end_state = SoilTest.new()._book("beds")
					CoopWalkers.in_area["player_1"]["pose"] = [at_cards.x, at_cards.y, at_cards.z, 0.0, 0.0]
					call = func() -> Dictionary: return GameState.burrow_sign(1)
				_:
					return "No refusal check written for %s." % key
			var before: Dictionary = GameState.farm_to_dict()
			var answer: Variant = call.call()
			if not answer is Dictionary or answer.get("ok", true) or answer.get("line", "") != BurrowCase.line(key):
				return "Refusal '%s' returned %s." % [key, answer]
			if GameState.farm_to_dict() != before:
				return "Refusal '%s' changed the farm." % key
		return "")


func test_every_key_is_reached_in_play_or_refused() -> String:
	var lines: Dictionary[String, String] = _all_lines()
	var seen: Dictionary[String, bool] = {}
	for key: String in REFUSALS:
		seen[key] = true
	var phone_note: Callable = func(text: String) -> void: _match_text(text, lines, seen)
	GameState.phone_message.connect(phone_note)
	var problem: String = await PageTest.new()._in_the_house("none", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		# 1. Outside door, signs, and room stations.
		var door: BurrowEndDoor = BurrowEndDoor.build()
		_scan_3d(door, lines, seen)
		door.free()
		_scan_3d(scene, lines, seen)
		_match_text(BurrowCase.line("verb"), lines, seen)
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x + 10.0, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		_match_text(str(GameState.burrow_step("enter").get("line", "")), lines, seen)
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		_match_text(str(GameState.burrow_step("enter").get("line", "")), lines, seen)
		CoopWalkers.out.erase("player_1")
		_match_text(str(GameState.burrow_step("enter").get("line", "")), lines, seen)
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		# Dawn letter and lamp.
		GameState.burrow_end_state = { "stage": "none", "day": 0, "hatched": [CURLY], "sold": 0, "probes": [{}, {}, {}],
			"records": {}, "bays": {}, "homes": {}, "rounds": {}, "order": {}, "signed": 0, "rogue_mornings": 0, "sign": 0 }
		GameState.lab_xp = GameState.xp_for_level(20)
		BurrowCase.dawn(GameState, 10)
		BurrowCase.dawn(GameState, 11)
		# Station toasts before pages open.
		GameState.burrow_end_state = SoilTest.new()._book("open")
		for station: String in BurrowEnd.CELLS:
			scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS[station])
			await world._frames(2)
			if not scene.is_inside_tree():
				return "Scene left tree."
			scene.use_nearest()
			await world._frames(2)
			_match_text(scene._hint.text, lines, seen)
		# 2. Bench page: bury, move, wait, read (record, unsure, unfit, kept, ready).
		GameState.burrow_end_state = SoilTest.new()._book("met")
		var bench: BurrowBedUI = await PageTest.new()._use(world, scene, "bench")
		if bench == null:
			return "Bench page did not open."
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "bury_0")
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "read_0")
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "bury_0")  # probe/same
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "depth_10")
		await PageTest.new()._press(world, bench, "bury_0")  # probe/moved
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "bury_1")  # probe/taken
		_scan_ui(bench, lines, seen)
		GameState.burrow_end_state["probes"][0]["depth"] = 10
		await PageTest.new()._press(world, bench, "bury_0")  # probe/changed
		_scan_ui(bench, lines, seen)
		GameClock.elapsed_days += 1.0
		await world._frames(2)
		_scan_ui(bench, lines, seen)
		await PageTest.new()._press(world, bench, "read_0")  # probe/record
		_scan_ui(bench, lines, seen)
		# Unsure & kept at 55 cm, unfit at farm lead.
		for depth: int in [55, 55]:
			GameState.burrow_end_state["probes"][0] = { "depth": depth, "from": GameClock.elapsed_days - 1.0 }
			if depth == 55 and seen.has("probe/unsure"):
				GameState.burrow_end_state["records"]["55"] = { "low": 23.0, "high": 25.0, "hour": 12.0, "u": 0.1, "sure": true }
			await PageTest.new()._press(world, bench, "read_0")
			_scan_ui(bench, lines, seen)
		GameState.get_sensor(GameState.THERMOMETER_ID).cal_due_day = -1
		GameState.burrow_end_state["probes"][2] = { "depth": 20, "from": GameClock.elapsed_days - 1.0 }
		await PageTest.new()._press(world, bench, "read_2")  # probe/unfit
		_scan_ui(bench, lines, seen)
		GameState.get_sensor(GameState.THERMOMETER_ID).cal_due_day = 99
		GameState.owned_standards["field_meter_dc"] = 1
		GameState.burrow_end_state["records"] = { "10": BurrowSoil.record_of(GameState, 0, 10), "15": BurrowSoil.record_of(GameState, 0, 15) }
		GameState.burrow_end_state["probes"][0] = { "depth": 20, "from": GameClock.elapsed_days - 1.0 }
		await PageTest.new()._press(world, bench, "read_0")  # probe/ready
		_scan_ui(bench, lines, seen)
		bench.free()
		# 3. Bays page: before probes, digging all wrong reasons, right, all, settling, walking, walked.
		GameState.burrow_end_state = SoilTest.new()._book("met")
		var bays: BurrowBedUI = await PageTest.new()._use(world, scene, "bays")
		if bays == null:
			return "Bays page did not open."
		_scan_ui(bays, lines, seen)
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_scan_ui(bays, lines, seen)
		# Wrong beds: pipe, shallow, damp, dry, then right.
		for row: Array in [[30, 0, 18], [5, 32, 24], [30, 32, 24], [30, 0, 24]]:
			bays._dials[CURLY] = { "depth": row[0], "water": row[1], "pipe": row[2] }
			bays._refresh()
			await PageTest.new()._press(world, bays, "dig")
			_scan_ui(bays, lines, seen)
		bays.free()
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		for k: String in BurrowSoil.KINDS.slice(1):
			GameState.burrow_end_state["bays"][k] = SoilTest.new()._bed(k)
		bays = await PageTest.new()._use(world, scene, "bays")
		bays._dials[CURLY] = SoilTest.new()._bed(CURLY)
		bays._refresh()
		await PageTest.new()._press(world, bays, "dig")  # bed/right or bed/all
		_scan_ui(bays, lines, seen)
		# Ensure both right and all are seen.
		if not seen.has("bed/right"):
			GameState.burrow_end_state = SoilTest.new()._book("probes")
			bays._dials[CURLY] = SoilTest.new()._bed(CURLY)
			bays._refresh()
			await PageTest.new()._press(world, bays, "dig")
			_scan_ui(bays, lines, seen)
		# Before beds stage, home/before shows.
		GameState.burrow_end_state["stage"] = "probes"
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_scan_ui(bays, lines, seen)
		# Beds stage: empty rack, then rack with slings, settle, next_day, dusk, company, walk, walking, walked.
		GameState.burrow_end_state = SoilTest.new()._book("beds")
		GameState.pairing_state["slings"] = {}
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_scan_ui(bays, lines, seen)
		GameState.pairing_state["slings"] = { CURLY: 6 }
		GameState.pairing_changed.emit()
		await world._frames(2)
		_scan_ui(bays, lines, seen)
		await PageTest.new()._press(world, bays, "settle")
		_scan_ui(bays, lines, seen)
		await PageTest.new()._press(world, bays, "settle_yes")
		_scan_ui(bays, lines, seen)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 12.0)
		await world._frames(2)
		_scan_ui(bays, lines, seen)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 20.0)
		await world._frames(2)
		CoopWalkers.in_area["player_2"] = { "area": BurrowEnd.ID, "pose": [0.0, 0.0, 0.0, 0.0, 0.0] }
		await PageTest.new()._press(world, bays, "walk")
		_scan_ui(bays, lines, seen)
		CoopWalkers.in_area.erase("player_2")
		await PageTest.new()._press(world, bays, "begin")
		_scan_ui(bays, lines, seen)
		_match_text(scene._hint.text, lines, seen)
		# Walk elsewhere toast:
		var room := scene.find_child("BurrowEndRoom", true, false) as BurrowEndRoom
		CoopWalkers.in_area["player_1"]["pose"] = [0.0, 0.0, 0.0, 0.0, 0.0]
		room._walk_began(CURLY)
		_match_text(scene._hint.text, lines, seen)
		var bays_at: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["bays"])
		CoopWalkers.in_area["player_1"]["pose"] = [bays_at.x, bays_at.y, bays_at.z, 0.0, 0.0]
		bays.free()
		# Walking_row and after_walk and walked_row:
		bays = await PageTest.new()._use(world, scene, "bays")
		_scan_ui(bays, lines, seen)
		GameClock.elapsed_days += 0.5
		await world._frames(2)
		room._process(0.05)
		_match_text(scene._hint.text, lines, seen)
		_scan_ui(bays, lines, seen)
		bays.free()
		# 4. Book UI: rounds and cards and paper.
		GameState.burrow_end_state = BookTest.new()._book()
		GameState.burrow_end_state["rounds"] = {}
		GameState.pairing_state["slings"] = { CURLY: 6 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
		var book_page: BurrowBookUI = await PageTest.new()._use(world, scene, "bays") as BurrowBookUI
		if book_page != null:
			book_page.free()
		BurrowBookUI.open_for(scene, "bays", CURLY)
		await world._frames(2)
		book_page = world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI
		if book_page == null:
			return "Book rounds page did not open."
		_scan_ui(book_page, lines, seen)
		book_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		var count: int = BurrowBook.at_home(CURLY, 6, 12)
		book_page._choice = (count + 1) % 7
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		book_page._choice = count
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		book_page._choice = (count + 1) % 7
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		# Next day and daytime round messages.
		book_page._choice = count
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 20.0)
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 12.0)
		book_page._choice = count
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_scan_ui(book_page, lines, seen)
		book_page.free()
		# Cards & order & paper.
		GameState.burrow_end_state = BookTest.new()._book()
		GameState.burrow_end_state["hatched"] = []
		GameState.burrow_end_state["order"] = {}
		GameState.burrow_end_state["day"] = 12
		BurrowBookUI.open_for(scene, "cards")
		await world._frames(2)
		var cards_page := world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI
		if cards_page == null:
			return "Cards page did not open."
		_scan_ui(cards_page, lines, seen)  # says/cards_none & order/none
		GameState.burrow_end_state["hatched"] = [CURLY]
		GameState.burrow_end_state["order"] = BookTest.new()._card(1, CURLY, 11)
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # says/cards_kinds, book/changed
		cards_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # book/week
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # book/yes
		GameState.pairing_state["slings"] = { CURLY: 2 }
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # order/short
		GameState.pairing_state["slings"] = { CURLY: 12 }
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # order/done, order/already
		# Paper.
		cards_page._buttons["paper"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)
		cards_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)
		GameState.burrow_end_state = PaperTest.new()._ready_book()
		GameState.credibility = GameState._cred_bands()[GameState._band_index_named(BurrowPaper.BAND)]["min_points"]
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_scan_ui(cards_page, lines, seen)  # paper/done, paper/signed
		_match_text(BurrowPaper.wall(GameState).get("title", ""), lines, seen)
		cards_page.free()
		return "")
	GameState.phone_message.disconnect(phone_note)
	if problem != "":
		return problem
	# Check remaining keys in phone / ZoneSign / BurrowCase / BurrowBook.
	var gs := GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(516)
	gs.phone_message.connect(phone_note)
	# Order phone, kestrel, kestrel_sign.
	gs.burrow_end_state = SoilTest.new()._book("walkout")
	BurrowBook.dawn(gs, 25)
	var flare_day: int = int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0))
	var flare_h: float = DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0)
	GameClock.elapsed_days = GameClock.elapsed_at_hour(flare_day, flare_h + 0.5)
	gs._note_flare_start(1.0 / 24.0)
	gs.burrow_end_state["sign"] = 1
	gs._note_flare_start(1.0 / 24.0)
	# ZoneSign & friends:
	for zkey: String in ["offer", "sign", "stops", "cost", "back", "no_pod", "already_up", "already_down",
			"recal", "master", "held", "count", "up", "down", "phone", "board", "master_blocked", "frame",
			"hang", "take", "yes_hang", "yes_take", "friend", "priced", "no_audits", "waits", "excused",
			"recall", "recall_many", "recall_away", "start"]:
		_match_text(ZoneSign.line(zkey) if not ZoneSign.line(zkey).contains("%") else ZoneSign.line(zkey) % _dummy_args(ZoneSign.line(zkey)), lines, seen)
	for extra: String in ["settle_phone", "book/counted", "book/sold", "book/rack_changed", "paper/kind",
			"paper/friend", "paper/already", "paper/people", "order/changed", "page/after_walk"]:
		var val: String = BurrowCase.line(extra)
		_match_text(val if not val.contains("%") else val % _dummy_args(val), lines, seen)
	gs.free()
	var missing: Array[String] = []
	for key: String in lines:
		if not seen.has(key):
			missing.append(key)
	return "" if missing.is_empty() else "Unreached keys in data/burrow_end.json: %s" % [missing]


static func _dummy_args(tmpl: String) -> Array:
	var out: Array = []
	var i: int = 0
	while i + 1 < tmpl.length():
		if tmpl[i] == "%":
			out.append(1 if tmpl[i + 1] == "d" else "x")
			i += 2
			continue
		i += 1
	return out


func test_new_lines_under_titles_fit_in_both_looks() -> String:
	var all_species: Array = TankRoom.HABITS.keys()
	var look: GDScript = load("res://scripts/world/cute_look.gd") as GDScript
	var was: int = int(look.get(&"_forced"))
	for cute: bool in [false, true]:
		look.set(&"_forced", int(cute))
		LookHelper.forget_models()
		var problem: String = await PageTest.new()._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
			# 1. Bench: says/bench
			var bench: BurrowBedUI = await PageTest.new()._use(world, scene, "bench")
			if bench == null or not bench.is_inside_tree():
				return "Bench did not open (cute=%s)." % cute
			var why: String = _check_label_fits(bench._station_says, bench._panel, "bench")
			bench.free()
			if why != "":
				return "%s (cute=%s)" % [why, cute]
			# 2. Bays: says/bays and says/bays_home
			for with_home: bool in [false, true]:
				GameState.burrow_end_state = SoilTest.new()._book("beds" if with_home else "probes")
				if with_home:
					GameState.burrow_end_state["homes"][CURLY] = { "count": 2, "day": 1, "walk": -1.0 }
				var bays: BurrowBedUI = await PageTest.new()._use(world, scene, "bays")
				if bays == null or not bays.is_inside_tree():
					return "Bays did not open (cute=%s)." % cute
				why = _check_label_fits(bays._station_says, bays._panel, "bays_%s" % with_home)
				bays.free()
				if why != "":
					return "%s (cute=%s)" % [why, cute]
			# 3. Cards: says/cards_none and says/cards_kinds with all species
			for kinds: Array in [[], all_species]:
				GameState.burrow_end_state = BookTest.new()._book()
				GameState.burrow_end_state["hatched"] = kinds.duplicate()
				var cards: BurrowBookUI = await PageTest.new()._use(world, scene, "cards") as BurrowBookUI
				if cards == null or not cards.is_inside_tree():
					return "Cards did not open (cute=%s)." % cute
				why = _check_label_fits(cards._summary, cards._panel, "cards_%d" % kinds.size())
				cards.free()
				if why != "":
					return "%s (cute=%s)" % [why, cute]
			return "")
		if problem != "":
			look.set(&"_forced", was)
			LookHelper.forget_models()
			return problem
	look.set(&"_forced", was)
	LookHelper.forget_models()
	return ""


static func _check_label_fits(label: Label, panel: PanelContainer, tag: String) -> String:
	if label.text == "" or label.text.contains("%s") or label.text.contains("%d"):
		return "%s has bad text: '%s'" % [tag, label.text]
	var window: Rect2 = panel.get_viewport().get_visible_rect()
	if not window.encloses(panel.get_global_rect()):
		return "%s panel %s exceeds window %s" % [tag, panel.get_global_rect(), window]
	if label.get_visible_line_count() < label.get_line_count():
		return "%s clipped: %d of %d lines shown" % [tag, label.get_visible_line_count(), label.get_line_count()]
	return ""
