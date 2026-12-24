extends RefCounted
## Slice 516a: every line in data/burrow_end.json is reached in play or is a host refusal,
## formats cleanly, and each new line under a title fits in both looks.

const PlaceTest = preload("res://tests/test_place_sounds.gd")
const PageTest = preload("res://tests/test_burrow_bed_ui.gd")
const Homes = preload("res://tests/test_burrow_homes.gd")
const BookTest = preload("res://tests/test_burrow_book.gd")
const SoilTest = preload("res://tests/test_burrow_soil.gd")
const PaperTest = preload("res://tests/test_burrow_paper.gd")
const LookHelper = preload("res://tests/helpers/look.gd")
const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const FarmScript: GDScript = preload("res://scripts/main_farm.gd")
const Recal: GDScript = preload("res://tests/test_long_recal.gd")
const RecalUI: GDScript = preload("res://tests/test_long_recal_ui.gd")
const SignTest: GDScript = preload("res://tests/test_zone_sign.gd")
const Certainty: GDScript = preload("res://tests/test_certainty.gd")
const AuditTest: GDScript = preload("res://tests/test_audit_report.gd")
const Collapse: GDScript = preload("res://tests/test_collapse.gd")
const OTHER: String = "mexican_redknee"
const CURLY: String = "curlyhair"

## Refusals that no button leads to: they answer a late or forged request from the host.
const REFUSALS: Dictionary[String, String] = {
	"too_far_chairs": "Chair request sent from the beds.",
	"visit/unsigned": "The book is not signed.",
	"visit/away": "The host clock has reached nine.",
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
	"paper/before": "Forged signing request before the walk-out stage.",
}


var _lines: Dictionary[String, String] = {}
var _seen: Dictionary[String, bool] = {}
var _found: Dictionary[String, RegEx] = {}
var _unfilled: Array[String] = []
var _stuck: Array[String] = []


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
		elif value is Array:
			for i: int in value.size():
				if value[i] is Dictionary:
					_collect_lines(value[i], "%s/%d" % [full, i], out)
		elif value is String:
			if prefix.begins_with("last_talk/"):
				if name in ["id", "look"]:
					continue
				if name == "who":
					full = "last_talk/speaker/" + value
			out[full] = value


## A page's text with plain spaces again.
func _said(text: String) -> String:
	return text.replace("\u00a0", " ").strip_edges()


## Notes every line of the file that `text`, as the player reads it, shows.
func _note(text: String) -> void:
	text = text.replace("\u00a0", " ").strip_edges()
	if text == "":
		return
	if text.contains("%s") or text.contains("%d") or text.contains("%%"):
		_unfilled.append(text)
	var parts: Array[String] = [text]
	# A page may put several on one line: "2 kinds of 5 hatched. 6 sold of 40.", "Door 1: at home  Door 2: closed".
	for line: String in text.replace("  ", "\n").split("\n", false):
		parts.append(line)
		for sentence: String in line.replace(". ", ".\n").split("\n"):
			parts.append(sentence)
			parts.append_array(sentence.split(": "))  # "Depth: 30 cm", "Curly hair: tried"
		if line.begins_with("["):
			parts.append(line.get_slice("] ", 1))  # "[E] Look at the beds"
	for part: String in parts:
		_note_whole(part)
	for key: String in _lines:
		# Long enough to be nothing else, a line also counts inside a longer text.
		if not _seen.has(key) and _letters(_lines[key]) >= 14 and _regex(key, false).search(text) != null:
			_seen[key] = true


## `text` is one whole line of the file, or its gaps are filled with others ("Door 3: closed.").
func _note_whole(text: String) -> void:
	for key: String in _lines:
		var found: RegExMatch = _regex(key, true).search(text)
		if found == null:
			continue
		_seen[key] = true
		for i: int in range(1, found.get_group_count() + 1):
			if found.get_string(i) != text:
				_note_whole(found.get_string(i))


static func _letters(line: String) -> int:
	var count: int = 0
	for ch: String in line.replace("%s", "").replace("%d", ""):
		count += int(ch.to_upper() != ch.to_lower())
	return count


func _regex(key: String, whole: bool) -> RegEx:
	var id: String = "%s %s" % [key, whole]
	if not _found.has(id):
		var words: String = ""
		for ch: String in _lines[key]:
			words += "\\" + ch if ch in "\\.^$*+?()[]{}|" else ch
		for gap: String in ["pal", "porch", "chair1", "chair2"]:
			words = words.replace("\\{" + gap + "\\}", "(.+?)")
		if _lines[key].contains("%"):
			words = words.replace("%d", "-?\\d+").replace("%s", "(.+?)").replace("%%", "%")
		_found[id] = RegEx.create_from_string("^%s$" % words if whole else "(?<!\\w)%s(?!\\w)" % words)
	return _found[id]


## Every label and button a player can see under `root`.
func _read(root: Node) -> void:
	for node: Node in root.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and (node as Control).is_visible_in_tree():
			_note(str(node.get("text")))


func _read_3d(root: Node) -> void:
	for node: Node in root.find_children("*", "Label3D", true, false):
		_note((node as Label3D).text)


## Every text in a page that is handed on as data (the audit report, the certificate wall).
func _read_data(value: Variant) -> void:
	if value is Dictionary:
		_read_data(value.values())
	elif value is Array:
		for one: Variant in value:
			_read_data(one)
	elif value is String:
		_note(value)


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
	var said: Dictionary[String, String] = {}
	for key: String in lines:
		var text: String = lines[key]
		# Two lines with the same words can't be told apart when they are shown. The door has both of these.
		if said.has(text) and [said[text], key] != ["map_label", "sign_door"]:
			return "%s and %s say the same." % [said[text], key]
		said[text] = key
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
			if idx + 1 >= text.length() or not text[idx + 1] in ["d", "s", "%"]:
				return "%s has an invalid %% placeholder: '%s'." % [key, text]
			idx = text.find("%", idx + 2)
	return ""


## The beds dug and one group in, walking out since `walk` (-1: not yet).
func _lived_in(walk: float) -> Dictionary:
	var book: Dictionary = SoilTest.new()._book("beds")
	book["homes"][CURLY] = { "count": 2, "day": 1, "walk": walk }
	return book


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
				"too_far_chairs":
					call = GameState.burrow_last
				"visit/unsigned":
					Homes.new()._stand(CoopWalkers, "player_1", "chairs")
					call = GameState.burrow_last
				"visit/away":
					GameState.burrow_end_state = BookTest.new()._book()
					GameState.burrow_end_state["signed"] = 3
					GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 21.0)
					Homes.new()._stand(CoopWalkers, "player_1", "chairs")
					call = GameState.burrow_last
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
					GameState.burrow_end_state = _lived_in(-1.0)
					call = func() -> Dictionary: return GameState.burrow_settle(CURLY, 1)
				"home/lives_here":
					GameState.burrow_end_state = _lived_in(-1.0)
					call = func() -> Dictionary: return GameState.burrow_bed(CURLY, 5, 0, 24)
				"home/walked":
					GameState.burrow_end_state = _lived_in(1.0)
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
					GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
					call = func() -> Dictionary: return GameState.burrow_round(CURLY, GameClock.get_day_index(), 99)
				"round/wait":
					GameState.burrow_end_state = _lived_in(GameClock.elapsed_days)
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
	_lines = _all_lines()
	for key: String in REFUSALS:
		_seen[key] = true
	GameState.phone_message.connect(_note)
	var problem: String = await _in_the_house()
	if problem == "":
		problem = await _at_the_bench_with_the_sign()
	GameState.phone_message.disconnect(_note)
	if problem == "":
		problem = _on_other_farms()
	if problem != "":
		return problem
	if not _stuck.is_empty():
		return "Presses that failed: %s." % [_stuck]
	if not _unfilled.is_empty():
		return "Shown with a gap not filled in: %s." % [_unfilled]
	var missing: Array = _lines.keys().filter(func(key: String) -> bool: return not _seen.has(key))
	return "" if missing.is_empty() else "Nothing shows these lines of data/burrow_end.json: %s" % [missing]


## Presses `key` for real. A press that can't be made fails the test by name.
func _push(world: ClaimWorld, screen: BurrowBedUI, key: String) -> void:
	var why: String = await PageTest.new()._press(world, screen, key)
	if why != "":
		_stuck.append(why)


## Puts what stands in the book now on the open page.
func _tell(world: ClaimWorld) -> void:
	GameState.burrow_end_changed.emit()
	await world._frames(2)


func _in_the_house() -> String:
	return await PageTest.new()._in_the_house("none", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
		# 1. Outside door, signs, and room stations.
		var door: BurrowEndDoor = BurrowEndDoor.build()
		_read_3d(door)
		var names: Array = door.find_children("*", "Label3D", true, false).filter(func(node: Node) -> bool: return (node as Label3D).text.replace("\u00a0", " ") == BurrowCase.line("map_label"))
		door.free()
		if names.size() != 3:
			return "The name belongs over the house and on both boards, not %d times." % names.size()
		_read_3d(scene)
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x + 10.0, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		_note(str(GameState.burrow_step("enter").get("line", "")))
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		_note(str(GameState.burrow_step("enter").get("line", "")))
		CoopWalkers.out.erase("player_1")
		_note(str(GameState.burrow_step("enter").get("line", "")))
		CoopWalkers.out["player_1"] = [BurrowCase.HATCH_AT.x, 0.0, BurrowCase.HATCH_AT.y, 0.0, 0.0]
		var farm: Node = FarmScript.new()
		_note(str(farm._burrow_target().get("verb", "")))
		farm.free()
		# Dawn letter and lamp.
		GameState.burrow_end_state = { "stage": "none", "day": 0, "hatched": [CURLY], "sold": 0, "probes": [{}, {}, {}],
			"records": {}, "bays": {}, "homes": {}, "rounds": {}, "order": {}, "signed": 0, "rogue_mornings": 0, "sign": 0, "last": 0 }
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
			scene._toast_left = 0.0
			await world._frames(2)
			_note(scene._hint.text)
			scene.use_nearest()
			await world._frames(2)
			_note(scene._hint.text)
		# 2. Bench page: bury, move, wait, read (record, unsure, unfit, kept, ready).
		GameState.burrow_end_state = SoilTest.new()._book("met")
		var bench: BurrowBedUI = await PageTest.new()._use(world, scene, "bench")
		if bench == null:
			return "Bench page did not open."
		_read(bench)
		await _push(world, bench, "bury_0")
		_read(bench)
		await _push(world, bench, "read_0")
		_read(bench)
		await _push(world, bench, "bury_0")  # probe/same
		_read(bench)
		await _push(world, bench, "depth_10")
		await _push(world, bench, "bury_0")  # probe/moved
		_read(bench)
		await _push(world, bench, "bury_1")  # probe/taken
		_read(bench)
		GameState.burrow_end_state["probes"][0]["depth"] = 10
		await _push(world, bench, "bury_0")  # probe/changed
		_read(bench)
		GameClock.elapsed_days += 1.0
		await world._frames(2)
		_read(bench)
		await _push(world, bench, "read_0")  # probe/record
		_read(bench)
		# Unsure & kept at 55 cm, unfit at farm lead.
		for depth: int in [55, 55]:
			GameState.burrow_end_state["probes"][0] = { "depth": depth, "from": GameClock.elapsed_days - 1.0 }
			if depth == 55 and _seen.has("probe/unsure"):
				GameState.burrow_end_state["records"]["55"] = { "low": 23.0, "high": 25.0, "hour": 12.0, "u": 0.1, "sure": true }
			await _tell(world)
			await _push(world, bench, "read_0")
			_read(bench)
		GameState.get_sensor(GameState.THERMOMETER_ID).cal_due_day = -1
		GameState.burrow_end_state["probes"][2] = { "depth": 20, "from": GameClock.elapsed_days - 1.0 }
		await _tell(world)
		await _push(world, bench, "read_2")  # probe/unfit
		_read(bench)
		GameState.get_sensor(GameState.THERMOMETER_ID).cal_due_day = 99
		GameState.owned_standards["field_meter_dc"] = 1
		GameState.burrow_end_state["records"] = { "10": BurrowSoil.record_of(GameState, 0, 10), "15": BurrowSoil.record_of(GameState, 0, 15) }
		GameState.burrow_end_state["probes"][0] = { "depth": 20, "from": GameClock.elapsed_days - 1.0 }
		await _tell(world)
		await _push(world, bench, "read_0")  # probe/ready
		_read(bench)
		bench.free()
		# 3. Bays page: before probes, digging all wrong reasons, right, all, settling, walking, walked.
		GameState.burrow_end_state = SoilTest.new()._book("met")
		var bays: BurrowBedUI = await PageTest.new()._use(world, scene, "bays")
		if bays == null:
			return "Bays page did not open."
		_read(bays)
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_read(bays)
		# Wrong beds: pipe, shallow, damp, dry, then right.
		for row: Array in [[30, 0, 18], [5, 32, 24], [45, 32, 24], [30, 0, 24]]:
			bays._dials[CURLY] = { "depth": row[0], "water": row[1], "pipe": row[2] }
			bays._refresh()
			await _push(world, bays, "dig")
			_read(bays)
		bays.free()
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		for k: String in BurrowSoil.KINDS.slice(1):
			GameState.burrow_end_state["bays"][k] = SoilTest.new()._bed(k)
		bays = await PageTest.new()._use(world, scene, "bays")
		bays._dials[CURLY] = SoilTest.new()._bed(CURLY)
		bays._refresh()
		await _push(world, bays, "dig")  # bed/right or bed/all
		_read(bays)
		# Ensure both right and all are seen.
		if not _seen.has("bed/right"):
			GameState.burrow_end_state = SoilTest.new()._book("probes")
			bays._dials[CURLY] = SoilTest.new()._bed(CURLY)
			bays._refresh()
			await _push(world, bays, "dig")
			_read(bays)
		# Before beds stage, home/before shows.
		GameState.burrow_end_state["stage"] = "probes"
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_read(bays)
		# Beds stage: empty rack, then rack with slings, settle, next_day, dusk, company, walk, walking, walked.
		GameState.burrow_end_state = SoilTest.new()._book("beds")
		GameState.pairing_state["slings"] = {}
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_read(bays)
		GameState.pairing_state["slings"] = { CURLY: 6 }
		GameState.pairing_changed.emit()
		await world._frames(2)
		_read(bays)
		await _push(world, bays, "settle")
		_read(bays)
		await _push(world, bays, "settle_yes")
		_read(bays)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index() + 1, 12.0)
		await world._frames(2)
		_read(bays)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(GameClock.get_day_index(), 20.0)
		await world._frames(2)
		var stove: Vector3 = scene.area.cell_to_world(BurrowEnd.CELLS["stove"])
		CoopWalkers.in_area["player_2"] = { "area": BurrowEnd.ID, "pose": [stove.x, stove.y, stove.z, 0.0, 0.0] }
		await _push(world, bays, "walk")
		_read(bays)
		CoopWalkers.in_area.erase("player_2")
		bays.button_for("begin").pressed.emit()  # The page makes way for the walk.
		_note(scene._hint.text)
		# A friend starts the walk of another group while this player stands at the bench.
		var room := scene.find_child("BurrowEndRoom", true, false) as BurrowEndRoom
		if is_instance_valid(bays):
			bays.free()
		scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS["bench"])
		GameState.burrow_end_state["homes"][OTHER] = { "count": 2, "day": 1, "walk": -1.0 }
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		GameState.burrow_end_state["homes"][OTHER]["walk"] = GameClock.elapsed_days
		GameState.burrow_end_changed.emit()
		_note(scene._hint.text)
		# Walking_row and after_walk and walked_row:
		bays = await PageTest.new()._use(world, scene, "bays")
		_read(bays)
		bays.free()
		room.watch(CURLY)
		GameClock.elapsed_days += 0.5
		await world._frames(3)
		_note(scene._hint.text)
		bays = await PageTest.new()._use(world, scene, "bays")
		_read(bays)
		bays.free()
		# 4. Book UI: rounds and cards and paper.
		GameState.burrow_end_state = BookTest.new()._book()
		GameState.burrow_end_state["rounds"] = {}
		GameState.pairing_state["slings"] = { CURLY: 6 }
		GameClock.elapsed_days = GameClock.elapsed_at_hour(12, 20.0)
		scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS["bays"])
		await world._frames(2)
		BurrowBookUI.open_for(scene, "bays", CURLY)
		await world._frames(2)
		var book_page := world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI
		if book_page == null:
			return "Book rounds page did not open."
		_read(book_page)
		book_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		var count: int = BurrowBook.at_home(CURLY, 6, 12)
		book_page._choice = (count + 1) % 7
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		book_page._choice = count
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		book_page._choice = (count + 1) % 7
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		# Next day and daytime round messages.
		book_page._choice = count
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 20.0)
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		GameClock.elapsed_days = GameClock.elapsed_at_hour(13, 12.0)
		book_page._choice = count
		book_page._buttons["write"].pressed.emit()
		await world._frames(2)
		_read(book_page)
		if not book_page._show_help:
			book_page._buttons["help"].pressed.emit()
			await world._frames(2)
		_read(book_page)  # by day they are inside
		GameState.burrow_end_state["rounds"][OTHER] = [{ "day": 12, "seen": 1 }]
		GameState.burrow_end_changed.emit()
		_read(book_page)  # book/counted
		book_page.free()
		# Cards & order & paper.
		GameState.burrow_end_state = BookTest.new()._book()
		GameState.burrow_end_state["hatched"] = []
		GameState.burrow_end_state["order"] = {}
		GameState.burrow_end_state["day"] = 12
		scene.walker.position = scene.area.cell_to_world(BurrowEnd.CELLS["cards"])
		await world._frames(2)
		BurrowBookUI.open_for(scene, "cards")
		await world._frames(2)
		var cards_page := world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI
		if cards_page == null:
			return "Cards page did not open."
		_read(cards_page)  # says/cards_none & order/none
		# The other line begins with the same words, so this one is asked for by itself.
		if _said(cards_page._summary.text) != _lines["says/cards_none"] or _said(cards_page._detail.text) != _lines["order/none"]:
			return "With nothing hatched and no card the page says '%s' and '%s'." % [cards_page._summary.text, cards_page._detail.text]
		GameState.burrow_end_state["hatched"] = [CURLY]
		GameState.burrow_end_state["order"] = BookTest.new()._card(1, CURLY, 11)
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		_read(cards_page)  # says/cards_kinds, book/changed
		cards_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # book/week
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # book/yes
		GameState.pairing_state["slings"] = { CURLY: 8 }
		GameState.pairing_changed.emit()
		_read(cards_page)  # book/rack_changed
		GameState.burrow_end_state["sold"] += 6
		GameState.burrow_end_changed.emit()
		_read(cards_page)  # book/sold
		GameState.burrow_end_state["order"] = BookTest.new()._card(2, CURLY, 11)
		GameState.burrow_end_changed.emit()
		_read(cards_page)  # order/changed
		cards_page._buttons["send"].pressed.emit()
		GameState.pairing_state["slings"] = { CURLY: 2 }
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # order/short
		GameState.pairing_state["slings"] = { CURLY: 12 }
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # order/done, order/already
		# Paper.
		cards_page._buttons["paper"].pressed.emit()
		await world._frames(2)
		_read(cards_page)
		cards_page._buttons["help"].pressed.emit()
		await world._frames(2)
		_read(cards_page)
		GameState.burrow_end_state = PaperTest.new()._ready_book()
		GameState.burrow_end_changed.emit()
		await world._frames(2)
		cards_page._buttons["send"].pressed.emit()
		var people: Array[String] = CoopSession.players.duplicate()
		CoopSession.players.assign(["player_1", "player_2"])
		await world._frames(3)
		_read(cards_page)  # paper/people
		CoopSession.players.assign(people)
		await world._frames(3)
		# Two sign at once: the friend was first.
		cards_page._buttons["send"].pressed.emit()
		GameState.burrow_end_state["signed"] = 12
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # paper/already
		GameState.burrow_end_state["signed"] = 0
		GameState.burrow_end_changed.emit()
		GameState.burrow_end_state["signed"] = 12
		GameState.burrow_end_changed.emit()
		_read(cards_page)  # paper/friend
		GameState.burrow_end_state["signed"] = 0
		GameState.burrow_end_changed.emit()
		cards_page._buttons["send"].pressed.emit()
		await world._frames(2)
		_read(cards_page)
		cards_page._buttons["yes"].pressed.emit()
		await world._frames(2)
		_read(cards_page)  # paper/done, paper/signed
		_note(BurrowPaper.wall(GameState).get("title", ""))
		cards_page.free()
		return _visits(scene))


func _visits(scene: WalkAreaScene) -> String:
	var visit: BurrowEndVisit = scene.visit
	for day: int in [19, 20, 21]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12.0)
		_note(BurrowCase.station_line(GameState, "taddy"))
		scene._on_burrow_station("chairs")
		scene._toast_left = 0.0
		visit._process(0.0)
		_note(scene._hint.text)
		visit.stop()
	for day: int in [21, 24, 27]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 19.0)
		GameState.burrow_end_state = SoilTest.new()._book("probes")
		GameState.burrow_end_state["sign"] = day
		for i: int in 2:
			scene._on_burrow_station("sign")
			scene._toast_left = 0.0
			visit._process(0.0)
			_note(scene._hint.text)
		_note(BurrowCase.station_line(GameState, "taddy"))
		GameState.burrow_end_state = BookTest.new()._book()
		scene._on_burrow_station("chairs")
		_note(scene._hint.text)
		visit.stop()
		GameState.burrow_end_state["signed"] = 4
		GameState.burrow_end_state["last"] = 6
		_note(BurrowEndRoom.hint("chairs"))
		scene._on_burrow_station("chairs")
		_note(scene._hint.text)
		visit.panel.free()
	var table: Dictionary = DataManager._raw[QuestGuide.TABLE]
	var copy: Dictionary = table.duplicate(true)
	copy["places"]["lin"] = { "person": "lin", "name": "Dr. Lin" }
	DataManager._raw[QuestGuide.TABLE] = copy
	_note(QuestGuide.where_is("lin")["name"])
	DataManager._raw[QuestGuide.TABLE] = table
	CoopSession._burrow_notice(["player_2"], "player_2")
	CoopSession.burrow_readers.clear()
	for pick: int in 3:
		GameState.burrow_end_state["sign"] = pick
		GameClock.elapsed_days = GameClock.elapsed_at_hour(27, 18.0 if pick == 0 else 20.95)
		if pick == 0:
			GameState.burrow_end_state["homes"].clear()
		else:
			GameState.burrow_end_state["homes"][CURLY] = { "count": 2, "day": 1, "walk": -1.0 }
		scene._on_burrow_station("chairs")
		var panel: BurrowLastUi = visit.panel
		for i: int in 64:
			if panel._closing:
				break
			_read(panel)
			panel._process(0.31)
			panel.advance(pick if panel._buttons[1].visible else 0)
		panel.free()
	return ""

## Hanging the sign and taking it down in the Long Recal's panel, and what the bench says meanwhile.
func _at_the_bench_with_the_sign() -> String:
	return await RecalUI.new()._at_bench(func(bench: CalBenchUI) -> String:
		GameState.set_world_seed(516)
		var panel: LongRecalUI = bench._recal
		GameState.burrow_end_state = BurrowCase.clean()
		GameState.burrow_end_state["rogue_mornings"] = ZoneSign.MORNINGS
		panel.open()
		for up: bool in [true, false]:
			_read(panel)
			panel.button_for("zone").pressed.emit()
			await _frames()
			# The host may say no at the last moment.
			if up:
				GameState.audit_held_day = Recal.today()
				panel.button_for("zone_yes").pressed.emit()
				await _frames()
				_read(panel)
				GameState.audit_held_day = 0
				panel._eaten_ms = -LongRecalUI.BURST_MS
				panel.button_for("zone").pressed.emit()
				await _frames()
			panel.button_for("zone_yes").pressed.emit()
			await _frames()
			if ZoneSign.is_up(GameState) != up:
				return "The sign should be %s: %s" % ["up" if up else "down", panel._note.text]
			_read(panel)
		GameState.burrow_end_state["sign"] = Recal.today()  # A friend's hand.
		GameState.burrow_end_changed.emit()
		await _frames()
		_read(panel)
		panel.close()
		GameState.drop_pod_present = false
		GameState.at_oirm.clear()
		for id: String in GameState.standard_ids():
			if not GameState.has_bench_reference(id) and not GameState.is_relay_disciplined(id):
				bench.open(id)
				await _frames()
				_read(bench)
				break
		GameState.burrow_end_state["sign"] = 0
		return "")


func _frames(count: int = 3) -> void:
	for i: int in count:
		await (Engine.get_main_loop() as SceneTree).process_frame


## What the phone, the boards, the prices and the audit pages say, on farms of their own.
func _on_other_farms() -> String:
	var problem: String = SignTest.new()._with_farm(func(farm: Node) -> String:
		farm.phone_message.connect(_note)
		farm.burrow_end_state = SoilTest.new()._book("walkout")
		BurrowBook.dawn(farm, 25)
		var flare_h: float = DataManager.get_number(&"sensor_drift_config", "flares/start_hour", 0.0)
		var now: float = GameClock.elapsed_days
		GameClock.elapsed_days = GameClock.elapsed_at_hour(int(DataManager.get_number(&"sensor_drift_config", "flares/first_day", 0.0)), flare_h + 0.5)
		for up: int in [0, 1]:
			farm.burrow_end_state["sign"] = up
			farm._note_flare_start(1.0 / 24.0)
		GameClock.elapsed_days = now
		farm.burrow_end_state = BurrowCase.clean()
		# What the host answers to somebody whose page is behind.
		var asked: Callable = func(up: bool) -> void: _note(str(farm.burrow_zone_sign(up, SignTest.HOST).get("line", "")))
		asked.call(true)
		asked.call(false)
		farm.exposure_tier = SignTest.new()._rogue()
		for i: int in ZoneSign.MORNINGS:
			ZoneSign.dawn(farm)
		farm.master_audit["status"] = "booked"
		asked.call(true)
		farm.master_audit["status"] = ""
		farm.recal_state["began"] = 1
		asked.call(true)
		farm.recal_state = RecoveryChain.clean()
		asked.call(true)
		asked.call(true)
		_note(farm.job_board_note())
		_note(farm.master_audit_problem())
		_read_data(CertificateWall.earned_from(farm))
		_read_data(AuditReport.page(farm, -1))
		Recal.in_order(farm)
		SignTest.new()._pick(farm, "dust_turnip")
		_note(farm.lin_bin_quote())
		farm.phone_message.disconnect(_note)
		return "" if ZoneSign.is_up(farm) else "The sign should hang.")
	if problem != "":
		return problem
	problem = Collapse.new()._with_farm(func(farm: Node) -> String:
		farm.phone_message.connect(_note)
		Collapse.new()._away(farm, 30)
		farm.burrow_end_state["sign"] = Recal.today()
		if Collapse.new()._until_wonky(farm) < 0:
			return "The collapse should come."
		farm._run_audit(Recal.today())
		_read_data(AuditReport.page(farm, farm.audit_log.size() - 1))
		farm.phone_message.disconnect(_note)
		return "")
	if problem != "":
		return problem
	for count: int in [1, 2]:
		problem = Collapse.new()._with_farm(func(farm: Node) -> String:
			farm.phone_message.connect(_note)
			Certainty.reach(farm, "subscribed")
			for id: String in farm.unit_ids().slice(0, count):
				Certainty.let_go(farm, id)
			CertaintyCase._put_on(farm, Recal.today())
			farm.burrow_end_state["sign"] = Recal.today()
			Collapse.wonky(farm)
			farm.phone_message.disconnect(_note)
			return "")
		if problem != "":
			return problem
	return AuditTest.new()._farm(func(farm: Node) -> String:
		var id: String = farm.STEERING_ID
		var standard: String = farm.get_sensor(id).calibrated_by
		farm.oirm_trips.append({ "standard_id": standard, "sent_day": 55, "return_day": 62, "courier": true })
		farm.at_oirm[standard] = 62
		farm.get_sensor(id).cal_due_day = 58
		AuditTest.new().audit_lines(farm, 60)
		farm.burrow_end_state["sign"] = 60
		_read_data(AuditReport.page(farm, farm.audit_log.size() - 1))
		var ground: Node = GameStateScript.new()
		ground.build_registry()
		ground.set_world_seed(516)
		(Engine.get_main_loop() as SceneTree).root.add_child(ground)
		ground.phone_message.connect(_note)
		ground.dug[Terrain.cell_at(BurrowCase.DOOR_AT)] = 2
		RiverSave.settle(ground)
		ground.free()
		return "")

## At text size 1.0 and at the largest. The game's page is 1920 by 1080 in every window.
func test_new_lines_under_titles_fit_in_both_looks() -> String:
	var root: Window = PlaceTest.new()._root()
	var held: Array = [root.content_scale_size, root.content_scale_factor]
	root.content_scale_size = Vector2i(1920, 1080)
	var problem: String = ""
	for factor: float in [1.0, 1.25]:
		root.content_scale_factor = factor
		problem = await _lines_fit()
		if problem != "":
			problem += " At text size %s." % factor
			break
	root.content_scale_size = held[0]
	root.content_scale_factor = held[1]
	return problem


func _lines_fit() -> String:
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
				await PageTest.new()._use(world, scene, "cards")
				var cards := world._tree().get_first_node_in_group(BurrowBedUI.GROUP) as BurrowBookUI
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
