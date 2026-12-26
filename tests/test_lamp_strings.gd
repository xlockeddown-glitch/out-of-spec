extends RefCounted

const L := preload("res://scripts/world/lamp_strings.gd")
const Town := preload("res://tests/test_hullabaloo_town.gd")
const Trip := preload("res://tests/test_twelve_hundred_tall.gd")
const View := preload("res://tests/test_goat_boards.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const ME := Town.ME
const ACTION := &"mend_lamps"

func test_daily_box() -> String:
	for seed_value: int in [0, -1234, 745]:
		for day: int in 50:
			var pairs := 0
			for i: int in 3:
				var bad := L.draw(seed_value, day, i)
				if bad != L.draw(seed_value, day, i) or bad[0] < 0 or bad.back() > 15:
					return "Inconsistent draw."
				if bad.size() == 2:
					if i == 0 or bad[0] >= bad[1]:
						return "Bad pair."
					pairs += 1
			if pairs != 1 or L.draw(seed_value, day, 0) == L.draw(seed_value, day + 1, 0):
				return "Missing double or stale box."
	return ""

func test_every_gap_and_halving() -> String:
	for first: int in 16:
		for second: int in range(first, 16):
			var bad: Array[int] = [first]
			if first != second:
				bad.append(second)
			var job := L.new(bad)
			for fault: int in bad:
				for gap: int in range(1, 16):
					var probe := L.new(job.dead)
					probe.touch(gap)
					if probe.message != ("Power reaches here" if gap <= fault else "No power here"):
						return "Bad reading at %d on %s." % [gap, job.dead]
				while job.low + 1 < job.high:
					job.touch((job.low + job.high) / 2)
				if job.low != fault:
					return "Marks missed %s." % bad
				job.swap(job.low)
			if job.grade() != "neat" or not job.dead.is_empty() or not L.new(bad).replay(job.history):
				return "Halving lost neat for %s." % bad
	return ""

func test_wrong_swap_and_long_job() -> String:
	var job := L.new([4])
	job.touch(4)
	job.swap(1)
	if job.touches != 2 or job.dead != [4] or job.low != 4 or not job.message.contains("5"):
		return "A miss costs one touch and keeps the marks."
	for i: int in 150:
		job.touch(3)
		if i == 2 and job.grade() != "tidy" or i == 4 and job.grade() != "done":
			return "Wrong grade."
	job.swap(4)
	return "" if L.new([4]).replay(job.history) else "A patient player could not finish."

## Every reading and miss is on the log until it is full. Then old ones go, and never a repair.
func test_full_log_of_a_pair_still_replays() -> String:
	for bad: Array in [[0, 15], [3, 4], [7, 12]]:
		var pair: Array[int] = [bad[0], bad[1]]
		for order: Array in [[0, 1], [1, 0]]:
			for before: int in [0, 59, 60, 61, 130]:
				var job := L.new(pair)
				_fumble(job, before, pair)
				job.swap(pair[order[0]])
				_fumble(job, 130 - before, pair)
				job.swap(pair[order[1]])
				var host := L.new(pair)
				if job.history.length() > L.LIMIT or not job.dead.is_empty() or not host.replay(job.history) or host.grade() != "done" or job.grade() != "done":
					return "%s fixed in order %s after %d touches does not replay: %s" % [pair, order, before, job.history]
	return ""

## Readings, repeated misses, and second swaps of a lamp that is already fixed.
func _fumble(job: L, count: int, pair: Array[int]) -> void:
	for i: int in count:
		match i % 4:
			0: job.touch(1 + i % 15)
			1: job.swap((pair[1] + 1) % 15 if (pair[1] + 1) % 15 not in pair else 9)
			2: job.touch(15 - i % 15)
			3:
				var fixed: Array = pair.filter(func(lamp: int) -> bool: return lamp not in job.dead)
				job.swap(fixed[0] if fixed else 10)

func test_second_lamp_first_keeps_the_marks() -> String:
	for first: int in 15:
		for second: int in range(first + 1, 16):
			for early: int in 4:
				var pair: Array[int] = [first, second]
				var job := L.new(pair)
				for i: int in early:
					if job.low + 1 < job.high:
						job.touch((job.low + job.high) / 2)
				var marks := [job.low, job.high]
				job.swap(second)
				if marks != [job.low, job.high] or job.low > first or job.high <= first:
					return "Fixing %d of %s moved the marks to %d and %d." % [second, pair, job.low, job.high]
				while job.low + 1 < job.high:
					job.touch((job.low + job.high) / 2)
				job.swap(job.low)
				if job.grade() != "neat" or not job.dead.is_empty() or not L.new(pair).replay(job.history):
					return "Lost neat for %s, second first." % [pair]
	return ""

func _args(farm: Node, slot: int) -> Array:
	var day := GameClock.get_day_index()
	var actions := ""
	for fault: int in L.draw(farm.world_seed, day, slot):
		actions += L.SWAPS[fault]
	return [day, slot, actions, "neat"]

func _alone(body: Callable) -> String:
	return preload("res://tests/test_forage.gd").new()._with_farm(func(farm: Node, _finds: Array) -> String:
		var commands: Node = FarmCommands.get_script().new()
		commands.state = farm
		commands.walkers = farm.walkers_node
		Trip.stand(farm, ME, L.AT + Vector2.RIGHT * 1.99)
		var issue: String = body.call(farm, commands)
		commands.free()
		return issue)

func _free_refusal(cmd: Node, args: Array) -> bool:
	var before: Dictionary = cmd.state.farm_to_dict()
	var result: Dictionary = cmd.execute(ME, ACTION, args)
	return not result.ok and before == cmd.state.farm_to_dict()

func test_host_replays_every_touch() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var answer: String = _args(farm, 0)[2]
		var good := "A" if answer != "0" else "a"
		for bad: Array in [[3,0,("a" if good == "A" else "A") + answer,"neat"], [3,0,good.repeat(5) + answer,"neat"],
				[3,0,"?","neat"], [3,0,answer + good,"neat"], [3,0,"","neat"], [3,0,good.repeat(60) + answer,"done"],
				[3,0,NAN,"neat"], [3,0,{},"neat"], [3,0], [3,-1,answer,"neat"], [3,999,answer,"neat"]]:
			if not _free_refusal(cmd, bad):
				return "Accepted or changed the farm for %s." % [bad]
		return "" if cmd.execute(ME, ACTION, [3,0,good + answer,"neat"]).ok else "Valid reading refused.")

func test_location_riding_and_morning() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var args := _args(farm, 0)
		for problem: String in ["far", "place", "rider", "missing", "nan", "yesterday"]:
			Trip.stand(farm, ME, L.AT)
			cmd.walkers.riding.clear()
			match problem:
				"far": Trip.stand(farm, ME, L.AT + Vector2.RIGHT * 2.01)
				"place": farm.player_places.erase(ME)
				"rider": cmd.walkers.riding[ME] = GameState.ROVER
				"missing": cmd.walkers.on_moon.erase(ME)
				"nan": cmd.walkers.on_moon[ME].pose[0] = NAN
				"yesterday": GameClock.elapsed_days = 3.0
			if not _free_refusal(cmd, args):
				return "Paid despite " + problem
		return "" if cmd.execute(ME, ACTION, _args(farm, 0)).ok else "No new box at 06:00.")

func test_three_only_and_forage_budget() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		var credits: int = farm.credits
		for i: int in 3:
			var args := _args(farm, i)
			if not cmd.execute(ME, ACTION, args).ok or not _free_refusal(cmd, args):
				return "Did not pay exactly once for string %d." % i
		if not _free_refusal(cmd, _args(farm, 3)):
			return "Paid a fourth string."
		var xp: int = farm.skill_xp("electrics", ME)
		# Three of the four common stones. Even three diagonals fit ten minutes at walking speed.
		if 3 * Vector2(156, 156).length() / Walker.SPEED_MPS > 600 or xp > 3 * Forage.KINDS.stone.xp or xp >= farm.WALK_XP_BREAKER:
			return "Over the forage or breaker budget."
		return "" if xp == 9 and credits == farm.credits and farm.lamp_strings.players[ME].neat == 3 else "Wrong pay.")

func test_tidy_and_done() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		for i: int in 2:
			var bad := L.draw(farm.world_seed, 3, i)
			var job := L.new(bad)
			for touch: int in (5 + 2 * i) * bad.size():
				job.touch(8)
			for fault: int in bad:
				job.swap(fault)
			var grade := "tidy" if i == 0 else "done"
			var result: Dictionary = cmd.execute(ME, ACTION, [3, i, job.history, grade])
			if not result.ok or result.xp != 2 - i or result.grade != grade:
				return "Wrong rate for " + grade
		return "" if farm.skill_xp("electrics", ME) == 3 and farm.lamp_strings.players[ME].neat == 0 else "Extra neat credit.")

func test_saved_shared_total() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		if not cmd.execute(ME, ACTION, _args(farm, 0)).ok:
			return "No string."
		var saved: Dictionary = farm.farm_to_dict()
		var expected: Dictionary = farm.lamp_strings.duplicate(true)
		farm.lamp_strings = {}
		if farm.farm_from_dict(saved) != "" or farm.lamp_strings != expected or farm.lamp_strings.total != 1:
			return "Lost the town total."
		saved.erase("lamp_strings")
		GameClock.elapsed_days = 0.0
		if farm.farm_from_dict(saved) != "" or not farm.lamp_strings.is_empty():
			return "Old book did not start empty."
		saved.lamp_strings = expected.duplicate(true)
		saved.lamp_strings.players[ME].day = 0
		if farm.farm_from_dict(saved) != "":
			return "Day zero failed."
		expected = farm.lamp_strings.duplicate(true)
		var huge := saved.duplicate(true)
		var row: Dictionary = expected.players[ME]
		huge.lamp_strings.players = {}
		for i: int in 66:
			huge.lamp_strings.players["player_%d" % (i + 1)] = row
		huge.lamp_strings.total = 66
		if farm.farm_from_dict(huge.duplicate(true)) == "":
			return "Loaded oversized roster."
		huge.lamp_strings.players.erase("player_66")
		# One more string than the rows add up to: a forgotten guest's.
		if farm.farm_from_dict(huge.duplicate(true)) != "" or farm.lamp_strings.players.size() != 65 or farm.lamp_strings.total != 66:
			return "Refused a full roster."
		if farm.farm_from_dict(saved.duplicate(true)) != "":
			return "Refused the first book again."
		for key: String in ["neat", "count", "day", "mask", "extra"]:
			for value: Variant in [-1, NAN, "1", [], 1000000001]:
				var broken := saved.duplicate(true)
				broken.lamp_strings.players[ME][key] = value
				if farm.farm_from_dict(broken) == "" or farm.lamp_strings != expected:
					return "Loaded bad " + key
		for total: Variant in [0, -1, 9999999999, {}]:
			saved.lamp_strings.total = total
			if farm.farm_from_dict(saved) == "":
				return "Loaded bad total."
		return "")

func test_forgotten_guest_leaves_the_strings_up() -> String:
	return _alone(func(farm: Node, cmd: Node) -> String:
		if not cmd.execute(ME, ACTION, _args(farm, 0)).ok:
			return "No string."
		var mine: Dictionary = farm.lamp_strings.players[ME].duplicate()
		farm.lamp_strings.players["player_2"] = {"day": 3, "mask": 7, "count": 11, "neat": 4}
		farm.lamp_strings.total = 12
		farm.guest_ids["h"] = "player_2"
		var told: Array[int] = []
		farm.lamps_changed.connect(func() -> void: told.append(1))
		var present: Array[String] = [ME]
		farm._forget_a_guest(present)
		var expected := {"total": 12, "players": {ME: mine}}
		if farm.guest_ids.has("h") or farm.lamp_strings != expected or told.is_empty():
			return "The guest's row stayed, or the strings came down: %s" % farm.lamp_strings
		var saved: Dictionary = farm.farm_to_dict()
		farm.lamp_strings = {}
		var issue: String = farm.farm_from_dict(saved)
		if issue != "" or farm.lamp_strings != expected:
			return "Did not load again: " + issue
		Trip.stand(farm, ME, L.AT)
		return "" if cmd.execute(ME, ACTION, _args(farm, 1)).ok and farm.lamp_strings.total == 13 else "The next string did not count on.")

func test_guest_race_late_join_and_drop() -> String:
	var net := Net.new()
	return net._play(func(farm: Node, guest: Node) -> String:
		var who: String = net._id(guest)
		var args := _args(farm, 0)
		for id: String in [ME, who]:
			Trip.stand(farm, id, L.AT + Vector2.RIGHT)
		var before: Dictionary = farm.farm_to_dict()
		if net._ask(guest, ACTION, [args[0], 0, "aA" + args[2], "neat"]).ok or before != farm.farm_to_dict():
			return "Accepted a guest's impossible pair of readings."
		FarmCommands.guest = true
		var pending: Array = net._send(guest, ACTION, args)
		FarmCommands.guest = false
		var local: Dictionary = net._host_end.commands.execute(ME, ACTION, args)
		if not net._both(func() -> bool: return not pending.is_empty()) or not local.ok or not pending[0].ok:
			return "Simultaneous repairs failed."
		net._host_sync.tick(1000000)
		if not net._both(func() -> bool: return guest.commands.state.lamp_strings == farm.lamp_strings):
			return "Missed the update."
		if farm.lamp_strings.total != 2 or farm.skill_xp("electrics", who) != 3 or farm.skill_xp("electrics", ME) != 3:
			return "Wrong mender."
		var late: Node = net._join()
		if late == null or late.commands.state.lamp_strings != farm.lamp_strings:
			return "Late join missed the lights."
		guest.leave()
		if not net._both(func() -> bool: return who not in net._host_end.players) or farm.lamp_strings.total != 2:
			return "Leaving took down the lights."
		return "")

func test_crate_ground_rounds_camera_and_prompts() -> String:
	return await Town.new()._on(_crate)

func _crate(hub: HullabalooHub, _left: Array[String]) -> String:
	var cells := await Town.new()._walkable(hub)
	if not hub.has_node("Town/LampCrate/Solid") or Town.new()._go_to(hub, "LampCrate", cells) > L.REACH:
		return "Unreachable."
	for dx: float in [-0.65, 0.65]:
		for dy: float in [-0.475, 0.475]:
			if (L.AT + Vector2(dx, dy)).length() >= HullabalooTown.WALL_M:
				return "Crate across the wall."
	# Project the actual cord and lamp vertices into the camera used for play.
	var pixels := PackedVector2Array()
	var camera := hub.camera
	var head := camera.unproject_position(HullabalooTown.spot(Vector2.ZERO, 1.7))
	var clearance := head.distance_to(camera.unproject_position(HullabalooTown.spot(Vector2.RIGHT * 0.6, 1.7)))
	for strand: MeshInstance3D in (hub.get_node("Town") as HullabalooTown).strands:
		for surface: int in strand.mesh.get_surface_count():
			for vertex: Vector3 in strand.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				pixels.append(camera.unproject_position(strand.to_global(vertex)))
	for id: String in hub.people:
		var rows := TownRounds.stops(id)
		var a := TownRounds.point(rows[0].at)
		for stop: Dictionary in rows:
			for pair: Array in stop.get("via", []) + [stop.at]:
				var b := TownRounds.point(pair)
				if a != b and L.AT.distance_to(Geometry2D.get_closest_point_to_segment(L.AT, a, b)) < 1.8:
					return id + " crosses the crate."
				if a != b:
					var start := camera.unproject_position(HullabalooTown.spot(a, 1.7))
					var end := camera.unproject_position(HullabalooTown.spot(b, 1.7))
					for pixel: Vector2 in pixels:
						if pixel.distance_to(Geometry2D.get_closest_point_to_segment(pixel, start, end)) < clearance:
							return "Cord over " + id
				a = b
	var view := View.new()
	var click := hub.get_node("LampCrateClick") as Clickable
	view._go(hub, L.AT + Vector2(0, -1.1))
	await Town.new()._frames()
	if not view._ray(hub, click, click.global_position) or not hub._can_prompt(click) or click not in hub._pad_pointer.usable_clickables():
		return "The camera or pad missed the crate."
	hub._pad_pointer.clear_selection()
	if hub._keyboard_pick() != click:
		return "No E at the crate."
	for key: String in ["Bench", "Junk", "FieldHouse", "Otto", "Fizz", "Console", "Board"]:
		view._go(hub, Vector2(hub._spots()[key].x, -hub._spots()[key].z).rotated(-PI/4))
		if hub._keyboard_pick() == click:
			return "Displaced " + key
	return ""

func test_steps_names_tally_and_mesh_budget() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var town := hub.get_node("Town") as HullabalooTown
		var strings := 0
		for strand: MeshInstance3D in town.strands:
			strings += MoonKit.triangles(strand.mesh)
			if strand.mesh.get_surface_count() != 1 or strand.get_child_count() > 0:
				return "A string takes more than one draw."
		if town.strands.size() != 5 or strings >= 6000 or strings < 1000:
			return "%d triangles." % strings
		print("Lamp strings: %d triangles, 1 surface each" % strings)
		for i: int in 5:
			for total: int in [L.STEPS[i] - 1, L.STEPS[i]]:
				var expected := i + int(total == L.STEPS[i])
				GameState.lamp_strings = {"total": total, "players": {ME: {"neat": total, "count": total}}}
				GameState.lamps_changed.emit()
				var section: Dictionary = _section("TOWN LIGHTS", GameState, ME)
				if Notebook.tally([section]) != [expected, 5] or not section.rows[0].text.contains("%d neat" % total):
					return "Bad tally at %d." % total
				if expected < 5 and not section.rows[0].text.contains("Next at %d" % L.STEPS[expected]):
					return "Missing next step."
				for j: int in 5:
					if town.strands[j].visible != (j < expected):
						return "Bad strand at %d." % total
				if town.lamp_tag.visible != (expected == 5):
					return "Tag at %d." % total
		GameState.lamp_strings.players = {ME: {"count": 1}, "player_2": {"count": 15}, "player_3": {"count": 5}, "player_4": {"count": 19}}
		GameState.player_loadouts["player_4"] = {"name": "[Wow\n"}
		town._hang()
		if town.menders.text.split("\n").size() != 3 or town.menders.text.contains("[") or not town.menders.text.begins_with("Wow"):
			return town.menders.text
		for id: String in GameState.lamp_strings.players:
			GameState.player_loadouts[id] = {"name": "W".repeat(16)}
		town._hang()
		var font: Font = town.menders.font if town.menders.font else ThemeDB.fallback_font
		var wide := font.get_multiline_string_size(town.menders.text, HORIZONTAL_ALIGNMENT_CENTER, -1, town.menders.font_size) * town.menders.pixel_size
		if not town.menders.text.contains("W".repeat(16)) or wide.x > HullabalooTown.TAG_WIDE_M:
			return "The longest names are %.2f m wide." % wide.x
		GameState.lamp_strings.players = {}
		town._hang()
		return "Empty tag." if town.lamp_tag.visible else "")

func _button(page: Node, key: JoyButton) -> void:
	var press := InputEventJoypadButton.new()
	press.button_index = key
	press.pressed = true
	page._input(press)

func test_pad_mouse_keyboard_and_fit() -> String:
	return await Town.Wide.new()._shaped(Vector2i(1280, 720), func() -> String:
		return await Town.TextSize.new()._at(1.25, func() -> String: return await Town.new()._on(_controls)))

func _controls(hub: HullabalooHub, _left: Array[String]) -> String:
	# Start on open ground, away from the neighboring stack. Let the host see the pose.
	View.new()._go(hub, L.AT + Vector2(0, -1.1))
	await hub.get_tree().physics_frame
	await hub.get_tree().physics_frame
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = true
	hub._unhandled_input(event)
	await Town.new()._frames()
	var page: Node = hub.get_node_or_null("LampRepair")
	if not is_instance_valid(page):
		return "E did not open the crate."
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = 0.9
	for i: int in 4:
		page._input(stick)
	if page.index != 9 or not page.board.has_focus():
		return "Held stick ended at %d, focus %s." % [page.index, hub.get_viewport().gui_get_focus_owner()]
	_button(page, JOY_BUTTON_DPAD_LEFT)
	_button(page, JOY_BUTTON_A)
	if page.job.touches != 1 or page.index != 8:
		return "Buttons missed the gap."
	_button(page, JOY_BUTTON_DPAD_DOWN)
	if page.testing:
		return "Cannot select a lamp."
	var sounds := hub.get_node("PlaceSounds") as PlaceSounds
	sounds._hush_s = 0
	var heard: Array[StringName] = []
	sounds.played.connect(func(sound: StringName) -> void: heard.append(sound))
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = page.point(page.job.dead[0], false)
	page.board.gui_input.emit(click)
	await Town.new()._frames()
	if not is_instance_valid(page):
		return "Repair interrupted after swap. " + hub._hint.text
	if not page.won or not page.board.has_focus() or GameState.lamp_strings.total != 1:
		return "Mouse swap or focus failed."
	_button(page, JOY_BUTTON_A)
	if heard.count(&"crackle") != 1:
		return "Missing or repeated crackle."
	if page.is_queued_for_deletion():
		return "Second press closed the panel."
	return Town.TextSize.new()._outside(page)

func _open(hub: HullabalooHub) -> Node:
	View.new()._go(hub, L.AT + Vector2.RIGHT)
	hub.get_node("LampCrateClick").activate()
	return hub.get_node("LampRepair")

func test_marks_on_both_sides_of_a_reading() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var page := _open(hub)
		page.job = L.new([6])
		page.index = 4
		_button(page, JOY_BUTTON_A)
		if page.gap_mark(4) != 1 or page.gap_mark(3) != 1 or page.gap_mark(5) != 0:
			return "A gap with power is not marked."
		page.index = 9
		_button(page, JOY_BUTTON_A)
		if page.gap_mark(9) != -1 or page.gap_mark(10) != -1 or page.gap_mark(8) != 0 or page.gap_mark(4) != 1:
			return "A gap without power is not marked."
		return "")

func test_stick_held_from_the_walk() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var list := Pads.list
		Pads.list = func() -> Array[int]: return [0]
		var stick := InputEventJoypadMotion.new()
		stick.axis = JOY_AXIS_LEFT_X
		stick.axis_value = 0.9
		Input.parse_input_event(stick)
		Input.flush_buffered_events()
		var page := _open(hub)
		var at: Array[int] = []
		for lean: float in [0.9, 0.95, 0.0, 0.9]:
			stick = stick.duplicate()
			stick.axis_value = lean
			page._input(stick)
			at.append(page.index)
		var rest: InputEventJoypadMotion = stick.duplicate()
		rest.axis_value = 0.0
		Input.parse_input_event(rest)
		Input.flush_buffered_events()
		Pads.list = list
		return "" if at == [8, 8, 8, 9] else "The held stick went to %s." % [at])

signal answered(answer: Variant)

func test_host_answers_on_the_page() -> String:
	return await Town.new()._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		var remote: Callable = FarmCommands.remote
		var issue := await _answers(hub)
		FarmCommands.guest = false
		FarmCommands.remote = remote
		FarmCommands._waiting = false
		return issue)

func _answers(hub: HullabalooHub) -> String:
	var sent: Array[Array] = []
	FarmCommands.remote = func(action: StringName, arguments: Array) -> Variant:
		if action != ACTION:
			return null
		sent.append(arguments)
		return await answered
	var saved := {"ok": true, "reason": "", "grade": "neat", "xp": 3}
	var no := func(reason: String) -> Dictionary: return {"ok": false, "reason": reason, "grade": "", "xp": 0}
	for case: Array in [["again", null, saved], ["twice", null, no.call(L.GONE)], ["busy", saved], ["no", no.call("Too far.")], ["gone", no.call(L.GONE)]]:
		var what: String = case[0]
		sent.clear()
		var page := _open(hub)
		FarmCommands.guest = true
		FarmCommands._waiting = what == "busy"
		for fault: int in page.job.dead.duplicate():
			page.job.touch(8)
			page.index = fault
			page.testing = false
			page._hold_until = 0
			_button(page, JOY_BUTTON_A)
		var log: String = page.job.history
		if what == "busy":
			if sent or page.waiting or page.won or not page.job.message.contains("still being sent"):
				return "A busy line was not told: " + page.job.message
			FarmCommands._waiting = false
			page._hold_until = 0
			_button(page, JOY_BUTTON_A)
		for i: int in range(1, case.size()):
			if sent.size() != i or sent[-1][2] != log or not page.waiting:
				return "%s: send %d was not the finished log." % [what, i]
			_button(page, JOY_BUTTON_A)
			if sent.size() != i:
				return "Sent twice while waiting."
			answered.emit(case[i])
			if case[i] == null:
				if page.is_queued_for_deletion() or page.won or not page.job.message.contains("No answer"):
					return "Threw away a repair that got no answer."
				page._hold_until = 0
				_button(page, JOY_BUTTON_A)
		FarmCommands.guest = false
		if what in ["no", "gone"]:
			if not page.is_queued_for_deletion() or page.won or not hub._hint.text.begins_with("Not saved. "):
				return "A refusal was not plain: " + hub._hint.text
		elif not page.won or page.is_queued_for_deletion():
			return what + " was not saved."
		page.free()
	return ""

func test_interruptions_leave_no_draft() -> String:
	return await Town.new()._on(_interrupt)

func _interrupt(hub: HullabalooHub, _left: Array[String]) -> String:
	var start := GameClock.elapsed_days
	for reason: String in ["cancel", "moved", "talk", "menu", "lost", "load", "morning", "trip over"]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(66, 15.75) if reason == "talk" else start
		View.new()._go(hub, L.AT + Vector2.RIGHT)
		hub.get_node("LampCrateClick").activate()
		var page: Node = hub.get_node("LampRepair")
		if page.job.touches != 0:
			return "Draft survived."
		_button(page, JOY_BUTTON_A)
		var modal := Control.new()
		hub.add_child(modal)
		match reason:
			"cancel": _button(page, JOY_BUTTON_B)
			"moved": View.new()._go(hub, Vector2.ZERO)
			"talk":
				if not ConversationUI.open_for(hub, Hullabaloo.FIZZ):
					return "Could not start the talk."
			"menu": modal.add_to_group(QuestsUI.MODAL_GROUP)
			"lost":
				# The page hears it. The scenes would go to the title over the tests.
				CoopSession.lost.disconnect(CoopScenes._on_lost)
				CoopSession.lost.emit()
				CoopSession.lost.connect(CoopScenes._on_lost)
			"load": GameState.farm_loaded.emit()
			"morning": GameClock.elapsed_days = floorf(start) + 1
			"trip over":
				GameState.shuttle_trips[ME].ends_at = GameClock.elapsed_days
				# The hub hears the trip end. The switcher would load the real farm over the tests.
				GameState.shuttle_trips_changed.disconnect(SceneSwitcher.reconcile_trip)
				GameState._end_due_trips()
				GameState.shuttle_trips_changed.connect(SceneSwitcher.reconcile_trip)
				if not hub._leaving:
					return "The trip did not end."
		await Town.new()._frames(3)
		modal.free()
		if reason == "talk":
			preload("res://tests/test_town_rounds.gd").new()._close(hub)
		if is_instance_valid(page) or not GameState.lamp_strings.is_empty():
			return "Interrupted repair survived " + reason
		if reason == "morning" and hub._hint.text != L.NEW_DAY:
			return "No new box notice."
	return ""


func _section(title: String, farm: Node, who: String) -> Dictionary:
	for section: Dictionary in Notebook.sections(Notebook.COLONY, farm, who):
		if section.title == title:
			return section
	return {"title": title, "rows": []}
