extends "res://tools/bad_link_scenes.gd"
## Two games visit the places a far-along farm can reach. In each, the friend and then both use what stands
## there, and the two farms are compared after every spot. WITH=places tools/bad_link.sh far none <scenes>.

const OPEN_DAY: float = 75.4
## Spots that lead out of the place. The scenes use the doors themselves.
const WAYS_OUT: String = "(?i)hatch|ladder|go home|go back|back to farm|airlock|go out|way out|outside|leave|shuttle|elevator|recovery flight|down the|stairs|turn in for the night|press e\\.$"
## Buttons that shut a page, or that end the game.
const SHUTS: String = "(?i)^(close|done|back|leave|cancel|not now|stop|ok|×|x|quit.*|save.*)( \\(.*\\))?$"
## Buttons that take the player out of the room, so the other spots there would be missed.
const LEAVES: String = "(?i)^(drive|go)$"
const WAITS: String = "No answer|no answer|[Ww]aiting for|Asking|One moment|didn.t answer"
## Shown by each game for itself, or moving all the time.
const OWN: Array[String] = ["_travel_m_left", "npc_rounds", "coffee_truck"]
const FULL_PAGE_PRESSES: int = 6

var _known: Dictionary = {}


# --- A farm that is far along -------------------------------------------------------

func make(path: String) -> int:
	var problem: String = SaveGame.start_new()
	var data: Dictionary = SaveGame.snapshot()
	data["farm"]["world_seed"] = 424242  # the fixture's own map (tests/test_save_damage.gd)
	data["clock"]["elapsed_days"] = OPEN_DAY
	# Name by name: what doesn't suit this day or this farm stays out.
	var filled: Dictionary = str_to_var(FileAccess.get_file_as_string("res://tests/fixtures/well_filled_save.txt"))
	var left_out: Array = []
	for field: String in filled:
		var before: Variant = data["farm"].get(field)
		data["farm"][field] = filled[field]
		if SaveGame.data_problem(data) != "":
			left_out.append(field)
			data["farm"][field] = before
	print("BAD LINK: left out of the made farm: ", left_out)
	if problem == "":
		problem = SaveGame.restore(data)
	if problem == "":
		problem = PlaytestUnlock.apply(GameState)
	if problem == "":
		_fill()
		problem = SaveGame.write()
	if problem == "" and DirAccess.copy_absolute(ProjectSettings.globalize_path(SaveGame.DEFAULT_PATH), path) != OK:
		problem = "could not copy the save"
	print("BAD LINK: made a farm, ", problem if problem != "" else "day %d" % GameClock.get_day_index())
	return 0 if problem == "" else 1


func _fill() -> void:
	var farm: Node = GameState
	var today: int = GameClock.get_day_index()
	if not farm.lab_gates_kept.has("expedition_permit"):
		farm.lab_gates_kept.append("expedition_permit")
	farm.walk_areas[Hairbreadth.ID] = {"tower": {"laid": BrickTower.wanted(), "day": today - 2, "today": 1}}
	for quest: String in [QuietCase.QUEST, QuietCase.METER_QUEST]:
		farm.quest_state[quest] = {"accepted": today, "steps_done": [], "base": {}, "shown": {}, "players": [], "done": -1}
	kit("player_1")
	for id: String in [Smithing.STANDARD_ID, Smithing.BLOCK_ID]:
		farm.owned_standards[id] = 1
	for id: String in [Refractometer.ID, CaratBalance.ID, GemCutting.ID]:
		farm.owned_standards[farm.get_sensor(id).calibrated_by] = 1
	farm.stone = 200
	farm.crystal_ore = 200
	farm.side_quests()


## Four rubies and the practice to work them and to smith.
## No two stones are alike in the game, so each player's have a day of their own.
func kit(who: String) -> void:
	GameState.gem_state[who] = {"missed": 0, "stones": []}
	for i: int in 4:
		GameState.gem_state[who]["stones"].append({"gem": "ruby", "carat_tenths": 24 + i, "clarity": 500, "place": "mine_crawl", "day": GameState.gem_state.size()})
	GameState.player_skill_xp.get_or_add(who, {})["smithing"] = GameState.xp_for_level(20)
	GameState.gem_pouch_changed.emit()
	GameState.skill_xp_changed.emit(who, "smithing")


# --- What either game can be told ---------------------------------------------------

## The farm as this game has it, without what only the host may know and what each game counts for itself.
func farm_now() -> Dictionary:
	var out: Dictionary = FarmSync.snapshot()
	for field: String in FarmSync.GROWS + OWN:
		out.erase(field)
	for field: String in out.keys():
		if field.ends_with("_secret"):
			out.erase(field)
	return out


func farm_marks() -> Dictionary:
	var out: Dictionary = {}
	var farm: Dictionary = farm_now()
	for field: String in farm:
		out[field] = hash(farm[field])
	return out


func farm_parts(fields: Array) -> Dictionary:
	var out: Dictionary = {}
	var farm: Dictionary = farm_now()
	for field: String in fields:
		out[field] = farm.get(field)
	return out


func place_id() -> String:
	var scene: Node = get_tree().current_scene
	if scene == null or SceneSwitcher.is_busy():
		return ""
	return (scene as WalkAreaScene).area.id if scene is WalkAreaScene and scene.area != null else scene.scene_file_path.get_file().get_basename()


func wait_place(id: String, seconds: float = 15.0) -> bool:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000)
	while place_id() != id and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await wait(1.0)
	return place_id() == id


## What a player would notice: where they are, what is open, and whether they can walk.
func how() -> Dictionary:
	var me: String = GameState.local_player_id
	return {"at": place_id(), "place": GameState.place_of(me), "pages": pages().map(_name_of), "blocked": RoverController.input_blocked,
		"shut_out": CoopWalkers.is_shut_out(), "day": GameClock.get_day_index(), "in": CoopSession.is_guest() or CoopSession.is_hosting()}


func new_phone() -> Array:
	var out: Array = _phone.duplicate()
	_phone.clear()
	return out


func _name_of(page: Node) -> String:
	var script: Script = page.get_script()
	return script.resource_path.get_file() if script != null else str(page.name)


func pages() -> Array[Node]:
	var out: Array[Node] = []
	for page: Node in get_tree().get_nodes_in_group(QuestsUI.MODAL_GROUP):
		if page is CanvasItem and (page as CanvasItem).is_visible_in_tree() or page is CanvasLayer and (page as CanvasLayer).visible:
			out.append(page)
	return out


func words_on(page: Node) -> Array[String]:
	var out: Array[String] = []
	for part: Node in page.find_children("*", "Control", true, false):
		if (part as Control).is_visible_in_tree() and (part is Label or part is Button or part is RichTextLabel) and str(part.get("text")).strip_edges() != "":
			out.append(str(part.get("text")).strip_edges().replace("\n", " "))
	return out


func page_words() -> Array:
	return pages().map(words_on)


## Puts this player on the farm at `at`, as the host has just done, and uses the door there.
func at_door(at: Vector2, door: String, arguments: Array, to: String) -> String:
	if place_id() != "main_farm":
		return "on the wrong screen: " + place_id()
	if FarmCommands.guest:
		CoopWalkers.went_out(at.x, at.y)
	await wait(0.6)
	var own: Node3D = body_of(GameState.local_player_id)
	if own == null:
		return "nobody on foot"
	own.global_position = ClaimPatch.ground(at)
	await wait(0.6)
	get_tree().current_scene.callv(door, arguments)
	return "" if await wait_place(to) else "still at %s, phone %s" % [place_id(), new_phone()]


## Every spot on this screen: key -> what it says. The key is where it is, the same in both games.
func spots() -> Dictionary:
	var out: Dictionary = {}
	for click: Clickable in _clicks():
		out[_key(click)] = click.hint if click.hint != "" else click.verb
	return out


func _clicks() -> Array[Clickable]:
	var out: Array[Clickable] = []
	out.assign(get_tree().current_scene.find_children("*", "Clickable", true, false).filter(
		func(click: Clickable) -> bool: return click.enabled and click.is_visible_in_tree()))
	return out


func _key(click: Clickable) -> String:
	return "%.1f,%.1f,%.1f" % [click.global_position.x, click.global_position.y, click.global_position.z]


## Walks there as fast as a walker may. In a room round the walls, in the open straight on.
func walk_to(at: Vector3) -> bool:
	var scene: Node = get_tree().current_scene
	var walker: Node3D = scene.get("walker")
	if walker == null:
		return true  # the dome and the farm are clicked from where one stands
	var way: Array[Vector3] = []
	if scene is WalkAreaScene:
		way = _way(scene, walker.global_position, at)
	else:
		var flat: Vector3 = at - walker.global_position
		flat.y = 0.0
		way = [walker.global_position + flat.normalized() * maxf(0.0, flat.length() - 1.0)]
	# Something solid on the way: that cell is left out and the way found again.
	var solid: Dictionary[Vector2i, bool] = {}
	for tries: int in 12:
		var stuck_at: Variant = null
		for to: Vector3 in way:
			if not await _step_to(walker, to):
				stuck_at = to
				break
		if stuck_at == null or not scene is WalkAreaScene or not is_instance_valid(walker):
			break
		solid[scene.area.world_to_cell(stuck_at)] = true
		way = _way(scene, walker.global_position, at, solid)
	await wait(0.3)
	return is_instance_valid(walker) and walker.global_position.distance_to(at) < 2.5


## False when the walker stands still for half a second on the way.
func _step_to(walker: Node3D, to: Vector3) -> bool:
	var best: float = INF
	var since: int = Time.get_ticks_msec()
	while is_instance_valid(walker):
		var left := Vector2(to.x - walker.global_position.x, to.z - walker.global_position.z)
		if left.length() <= 0.05:
			return true
		if left.length() < best - 0.1:
			best = left.length()
			since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - since > 500:
			return false
		var step: Vector2 = left.limit_length(3.5 * get_physics_process_delta_time())
		walker.global_position += Vector3(step.x, 0.0, step.y)
		await get_tree().physics_frame
	return false


func _way(scene: WalkAreaScene, from: Vector3, to: Vector3, solid: Dictionary[Vector2i, bool] = {}) -> Array[Vector3]:
	var start: Vector2i = scene.area.world_to_cell(from)
	var goal: Vector2i = scene.area.world_to_cell(to)
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var queue: Array[Vector2i] = [start]
	var best: Vector2i = start
	for cell: Vector2i in queue:
		# After being stopped here, another cell just as near is worth a try.
		if (cell - goal).length_squared() < (best - goal).length_squared() \
				or (best == start and not solid.is_empty() and (cell - goal).length_squared() == (start - goal).length_squared()):
			best = cell
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not came.has(cell + side) and not solid.has(cell + side) and scene.state.passable(cell + side):
				came[cell + side] = cell
				queue.append(cell + side)
	var out: Array[Vector3] = []
	while best != start:
		out.push_front(scene.area.cell_to_world(best))
		best = came[best]
	return out


## Uses one spot as a player does, and everything on the page it opens. What went wrong, one line each.
func touch(key: String, presses: int = FULL_PAGE_PRESSES) -> Dictionary:
	var out: Dictionary = {"wrong": [], "did": [], "phone": []}
	new_phone()
	var found: Array[Clickable] = _clicks().filter(func(click: Clickable) -> bool: return _key(click) == key)
	if found.is_empty():
		out["wrong"].append("the spot is not there on this screen")
		return out
	var hint: String = found[0].hint
	print("BAD LINK: %.1f s, uses '%s' at %s" % [Time.get_ticks_msec() / 1000.0, hint, key])
	if not await walk_to(found[0].global_position):
		out["did"].append("no way there from %s" % [get_tree().current_scene.get("walker").global_position])
	if not is_instance_valid(found[0]):
		out["wrong"].append("the spot went away on the way there")
		return out
	var was: String = place_id()
	found[0].activate()
	await wait(1.0)
	out["said"] = _toast_now()
	var pressed: Dictionary = {}
	for i: int in presses:
		var open: Array[Node] = pages()
		if open.is_empty():
			break
		var button: Button = _next_button(open[-1], pressed)
		if button == null:
			break
		pressed[button.text] = true
		out["did"].append("%s > %s" % [_name_of(open[-1]), button.text.replace("\n", " ")])
		button.pressed.emit()
		await wait(1.0)
	await _no_waiting(out)
	out["words"] = page_words()
	await _shut_all(out)
	await wait(0.3)
	if pages().is_empty() and RoverController.input_blocked:
		await wait(6.0)
		if pages().is_empty() and RoverController.input_blocked:
			out["wrong"].append("no page is open and walking is locked")
			RoverController.input_blocked = false
	if place_id() != was:
		out["wrong"].append("went to %s" % place_id())
	out["phone"] = new_phone()
	out["hint"] = hint
	return out


func _toast_now() -> String:
	var label: Variant = get_tree().current_scene.get("_hint")
	return label.text if label is Label else ""


func _next_button(page: Node, pressed: Dictionary) -> Button:
	var shuts := RegEx.create_from_string(SHUTS)
	for button: Button in page.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.text.strip_edges() != "" \
				and not pressed.has(button.text) and shuts.search(button.text.strip_edges()) == null \
				and RegEx.create_from_string(LEAVES).search(button.text.strip_edges()) == null:
			return button
	return null


func _no_waiting(out: Dictionary) -> void:
	var waits := RegEx.create_from_string(WAITS)
	var last: String = ""
	for i: int in 22:
		last = ""
		for words: Array in page_words():
			for line_of: String in words:
				if waits.search(line_of) != null:
					last = line_of
		if last == "":
			return
		await wait(0.5)
	out["wrong"].append("still on the page after 11 s: " + last)


## The top page first. Shutting one can bring back the page it was opened from.
func _shut_all(out: Dictionary) -> void:
	for i: int in 6:
		if pages().is_empty():
			return
		await _shut(pages()[-1], out)


func _shut(page: Node, out: Dictionary) -> void:
	var shuts := RegEx.create_from_string(SHUTS)
	var name_was: String = _name_of(page)
	for i: int in 3:
		if not is_instance_valid(page) or not page in pages():
			return
		if page.has_method(&"close"):
			page.call(&"close")
			await wait(0.3)
			continue
		var button: Button
		for candidate: Button in page.find_children("*", "Button", true, false):
			if candidate.is_visible_in_tree() and not candidate.disabled and shuts.search(candidate.text.strip_edges()) != null:
				button = candidate
		if button != null:
			button.pressed.emit()
		else:
			await press("ui_cancel")
		await wait(0.5)
	if is_instance_valid(page) and page in pages():
		out["wrong"].append("%s would not close" % name_was)
		page.queue_free()
		RoverController.input_blocked = false


# --- The host leads -----------------------------------------------------------------

## Where `a` and `b` differ, as lines "path: host / friend".
func _diff(a: Variant, b: Variant, path: String, out: Array[String]) -> void:
	if typeof(a) != typeof(b):
		out.append("%s: %s / %s" % [path, str(a).left(90), str(b).left(90)])
	elif a is Dictionary:
		for key: Variant in a:
			if b.has(key):
				_diff(a[key], b[key], "%s.%s" % [path, key], out)
			else:
				out.append("%s.%s: %s / -" % [path, key, str(a[key]).left(90)])
		for key: Variant in b:
			if not a.has(key):
				out.append("%s.%s: - / %s" % [path, key, str(b[key]).left(90)])
	elif a is Array:
		if a.size() != b.size():
			out.append("%s: %d rows / %d rows" % [path, a.size(), b.size()])
		for i: int in mini(a.size(), b.size()):
			_diff(a[i], b[i], "%s[%d]" % [path, i], out)
	elif a is float:
		if absf(a - b) > 0.02:
			out.append("%s: %s / %s" % [path, a, b])
	elif a != b:
		out.append("%s: %s / %s" % [path, str(a).left(90), str(b).left(90)])


## Lines that differ now and did at the last look too. Two looks, because a change is on its way for a moment.
func _apart() -> Array[String]:
	var fields: Array = []
	for i: int in 4:
		var theirs: Variant = await there("farm_marks")
		var mine: Dictionary = farm_marks()
		if not theirs is Dictionary:
			return ["the friend's farm: %s" % [theirs]]
		fields = mine.keys().filter(func(field: String) -> bool: return mine[field] != theirs.get(field))
		if fields.is_empty():
			return []
		await wait(1.0)
	var theirs_now: Variant = await there("farm_parts", [fields])
	var mine_now: Dictionary = farm_parts(fields)
	var out: Array[String] = []
	_diff(mine_now, theirs_now, "", out)
	return out


func compare(when: String) -> void:
	var fresh: Array[String] = []
	for row: String in await _apart():
		var path: String = row.get_slice(": ", 0)
		if not _known.has(path):
			_known[path] = true
			fresh.append(row)
	if not fresh.is_empty():
		say("DIFFERENT %s (%d)" % [when, fresh.size()], "\n      " + "\n      ".join(fresh.slice(0, 12)))


func _report(who: String, what: String, got: Variant) -> void:
	if not got is Dictionary:
		say("WRONG %s, %s" % [who, what], got)
		return
	for row: String in got["wrong"]:
		say("WRONG %s, %s" % [who, what], row)
	say("  %s, %s" % [who, what], [got["did"], got.get("said", ""), got["phone"]])


func there_long(what: String, arguments: Array = []) -> Variant:
	var number: int = send(what, arguments)
	var until: int = Time.get_ticks_msec() + 120000
	while not _back.has(number) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return await answer(number)


## The friend uses each spot with the host beside them. Then both use each at the same moment.
func _use_place(name: String, both: bool = true) -> void:
	var where: Array = [how(), await there("how")]
	say("--- %s: host, friend" % name, where)
	if not where[1] is Dictionary or where[0]["at"] != where[1]["at"]:
		say("WRONG they are not in the same place", "")
		return
	if place_id() == "main_farm":
		say("WRONG they are still on the farm", "")
		return
	await compare("on the way into " + name)
	var mine: Dictionary = spots()
	var theirs: Dictionary = await there("spots")
	for key: String in mine:
		if not theirs.has(key):
			say("DIFFERENT only the host has the spot", [key, mine[key]])
	var out := RegEx.create_from_string(WAYS_OUT)
	for key: String in theirs:
		if not mine.has(key):
			say("DIFFERENT only the friend has the spot", [key, theirs[key]])
		elif mine[key] != theirs[key]:
			say("DIFFERENT spot %s" % key, [mine[key], theirs[key]])
	for together: bool in [false, true] if both else [false]:
		for key: String in theirs:
			if out.search(theirs[key]) != null:
				continue
			var what: String = "%s%s" % [theirs[key], " (both)" if together else ""]
			if together:
				var number: int = send("touch", [key, 3])
				var own: Dictionary = await touch(key, 3)
				var other: Variant = await answer(number)
				_report("host", what, own)
				_report("friend", what, other)
			else:
				_report("friend", what, await there_long("touch", [key]))
			await compare("after " + what)
			if place_id() != where[0]["at"] or (await there("how"))["at"] != where[1]["at"]:
				say("WRONG that took somebody away: host, friend", [how(), await there("how")])
				return
	say("  then: host, friend", [how(), await there("how")])


func _mid_morning() -> void:
	GameClock.elapsed_days = floorf(GameClock.elapsed_days) + OPEN_DAY - floorf(OPEN_DAY)
	await wait(0.5)


## Both stand at a door on the farm and go in, the friend first.
func _both_in(at: Vector2, door: String, arguments: Array, to: String) -> bool:
	await _home()
	await _mid_morning()
	CoopWalkers.stand(friend, ClaimPatch.ground(at))
	var theirs: Variant = await there("at_door", [at, door, arguments, to])
	CoopWalkers.stand(GameState.local_player_id, ClaimPatch.ground(at))
	var mine: String = await at_door(at, door, arguments, to)
	if str(theirs) != "" or mine != "":
		say("WRONG at the door of %s: host, friend" % to, [mine, theirs])
	say("  the host has the friend in there", CoopWalkers.is_in_area(friend, to))
	return str(theirs) == "" and mine == ""


func _both_out() -> void:
	var left: int = send("go_out")
	await go_out()
	say("  out: host, friend", [how(), await answer(left)])
	await compare("after going out")


func go_out() -> Dictionary:
	if place_id() != "main_farm":
		var scene: Node = get_tree().current_scene
		if scene is WalkAreaScene:
			scene._leave_outside()
		else:
			await open(SceneSwitcher.FARM_SCENE)
		await wait_place("main_farm")
	return how()


func scene_start() -> void:
	say("names compared", farm_marks().size())
	say("--- joined: host, friend", [how(), await there("how")])
	await compare("right after the join")


func scene_circus() -> void:
	if await _both_in(CircusFront.FRONT, "_ask_into_circus", [], CircusTank.ID):
		await _use_place("circus tank")
	await _both_out()


func scene_quiet() -> void:
	if await _both_in(QuietCase.HATCH_AT, "_ask_into_quiet_house", [], QuietHouse.ID):
		await _use_place("Quiet House")
	await _both_out()


## The long haul, booked at the terminal on the first morning its window is open. The screens follow the trip.
func _both_fly(zone: String, name: String) -> void:
	await _home()
	for i: int in 40:
		await _mid_morning()
		if Shuttle.haul_open(zone, GameClock.elapsed_days) and Shuttle.haul_open(zone, GameClock.elapsed_days + 0.1):
			break
		GameClock.elapsed_days += 1.0
	await wait(3.0)
	var me: String = GameState.local_player_id
	GameState.credits = maxi(GameState.credits, 1000000)
	for who: String in [friend, me]:
		CoopWalkers.stand(who, ClaimPatch.ground(Shuttle.TERMINAL_AT))
	await there("go_on_foot", [Shuttle.TERMINAL_AT])
	await wait(1.0)
	# The friend books for both.
	var party: Array = GameState.shuttle_party(friend)
	var total: int = Shuttle.haul_cost(zone, party.size(), GameState.free_haul_supplies(GameClock.elapsed_days), GameState.skill_perk("shuttle_fare", friend))["total"]
	say("--- to %s: %s books, party" % [name, friend], [party, await there("ask", ["book_long_haul", [zone, party, total]])])
	var hub: String = ZoneData.hub_scene(StringName(zone)).get_file().get_basename()
	var late: int = send("wait_place", [hub, 25.0])
	say("  on both screens: host, friend", [await wait_place(hub, 25.0), await answer(late)])
	if place_id() == hub:
		await _use_place(name)
	say("  home: friend, host", [await there("ask", ["shuttle_home"]), await ask("shuttle_home")])
	await wait(4.0)
	if GameState.shuttle_trips.has(me) or GameState.shuttle_trips.has(friend):
		say("  recovery flight: friend, host", [await there("ask", ["call_recovery_flight"]), await ask("call_recovery_flight")])
		GameClock.elapsed_days = floorf(GameClock.elapsed_days) + 1.26
		await wait(6.0)
	say("  home again: host, friend", [how(), await there("how")])
	await compare("after the trip to " + name)


func go_on_foot(at: Vector2) -> bool:
	CoopWalkers.went_out(at.x, at.y)
	await wait(0.6)
	var own: Node3D = body_of(GameState.local_player_id)
	if own != null:
		own.global_position = ClaimPatch.ground(at)
	return own != null


func scene_frostline() -> void:
	await _both_fly(MoonDepth.ZONE, "Frostline")


func scene_belt() -> void:
	await _both_fly(BeltDepth.ZONE, "belt hub")


## To `id` by the side door on this screen.
func by_door(door: String, to: String) -> String:
	var scene := get_tree().current_scene as WalkAreaScene
	if scene == null:
		return "not in a room: " + place_id()
	var end: Dictionary = SideRooms.end_in(SideRooms.door(door), scene.area.id)
	if end.is_empty():
		return "no such door in " + place_id()
	await walk_to(scene.area.cell_to_world(end["cell"]))
	scene._on_side_door(door)
	return "" if await wait_place(to) else "still at %s, '%s'" % [place_id(), _toast_now()]


## Out at the hatch of the Aquifer's crawl, from the hub's screen.
func into_crawl() -> String:
	get_tree().current_scene._enter_walk_hatch(AquiferCrawl.ID)
	return "" if await wait_place(AquiferCrawl.ID) else "still at " + place_id()


## To the Aquifer in the rovers and through its crawl, as far as the crawl.
func _to_the_crawl() -> void:
	await _home()
	await _mid_morning()
	in_the_dome([GameState.local_player_id, friend])
	await wait(1.0)
	var zone: String = AquiferDepth.ZONE
	say("--- to the Aquifer: host, friend", [await ask("fast_travel", [zone]), await there("ask", ["fast_travel", [zone]])])
	var path: String = SceneSwitcher.scene_for_zone(zone)
	var opened: int = send("open", [path])
	await open(path)
	await answer(opened)
	await wait(4.0)
	await _park_below(AquiferCrawl.hub_position())
	var theirs: Variant = await there("into_crawl")
	say("  into the crawl: friend, host", [theirs, await into_crawl()])


func _both_by(door: String, area_id: String) -> void:
	var theirs: Variant = await there("by_door", [door, area_id])
	say("  by %s: friend, host" % door, [theirs, await by_door(door, area_id)])
	say("  the host has the friend in there", CoopWalkers.is_in_area(friend, area_id))


## Needs both in their rovers, so it runs before the scenes that put them on foot.
func scene_hairbreadth() -> void:
	await _to_the_crawl()
	await _both_by(Hairbreadth.GATE, Hairbreadth.ID)
	await _use_place("Hairbreadth")
	await _both_by(TowerTop.STAIRS, TowerTop.ID)
	await _use_place("tower top")
	await _both_by(TowerTop.STAIRS, Hairbreadth.ID)
	await compare("after the tower")
	for screen: int in 2:  # the crawl's hatch up to the hub, then the hub's way out
		var left: int = send("up_to_hub")
		await up_to_hub()
		await answer(left)
	await _park_below(GameState.TUNNEL_EXIT)
	say("  out of the zone: friend, host", [await there("ask", ["leave_zone"]), await ask("leave_zone")])
	await _home()
	say("  on the farm: host, friend", [how(), await there("how")])
	await compare("after the brick town")


## Both are still on top of the tower at 02:00, when the crew carries everybody out. Needs the rovers too.
func scene_late() -> void:
	await _to_the_crawl()
	await _both_by(Hairbreadth.GATE, Hairbreadth.ID)
	await _both_by(TowerTop.STAIRS, TowerTop.ID)
	for hour: float in [0.0, 2.0]:
		new_phone()
		await there("new_phone")
		var at: float = TunnelRecall.at_hour(GameClock.get_day_index(), hour)
		GameClock.elapsed_days = at - 0.0005
		await _clock_at(at)
		await wait(5.0)
		say("--- %02d:00 on the tower: host, friend" % int(hour), [how(), await there("how")])
		say("  their phones: host, friend", [new_phone(), await there("new_phone")])
	await compare("after the crew came")


func up_to_hub() -> void:
	var scene: Node = get_tree().current_scene
	if scene is WalkAreaScene:
		scene._leave_outside()
		await wait(4.0)


## Both on the farm's screen and on the farm, wherever the scene before left them.
func _home() -> void:
	var opened: int = send("open_farm")
	await open_farm()
	await answer(opened)
	for who: String in [friend, GameState.local_player_id]:
		GameState._set_place(who, ZonePresence.FARM, 0)
	await wait(2.0)


func open_farm() -> void:
	if place_id() != "main_farm":
		await open(SceneSwitcher.FARM_SCENE)
		await wait(2.0)
	for page: Node in pages():  # the welcome a friend gets on their first visit
		await _shut(page, {"wrong": [], "did": []})


## The gem bench, the forge and the rest of the dome, clicked as on the screen.
func scene_dome() -> void:
	await _mid_morning()
	in_the_dome([GameState.local_player_id, friend])
	var opened: int = send("open", [SceneSwitcher.DOME_SCENE])
	await open(SceneSwitcher.DOME_SCENE)
	await answer(opened)
	await wait(3.0)
	await _use_place("dome")


## Gems and tools straight at the host's answers, the friend first and then both at once.
func scene_gems() -> void:
	in_the_dome([GameState.local_player_id, friend])
	kit(friend)
	await wait(2.0)
	await compare("after the friend got four stones")
	for who: String in [friend, GameState.local_player_id]:
		for action: String in ["clean_gem", "name_gem", "weigh_gem", "cut_gem"]:
			var row: Dictionary = Gems.pouch(GameState, who)[0]
			var words: Array = [0, Gems.stamp(row)]
			match action:
				"name_gem":
					words += [row.gem, roundi(Refractometer.edge(GameState, Refractometer.index_of(row)))]
				"weigh_gem":
					words += [Gems.tenths(row), roundi(CaratBalance.stone_level(GameState, row))]
				"cut_gem":
					words += ["large", roundi((GemCutting.best_angle(str(row.gem)) + GameState.get_sensor(GemCutting.ID).error) * 10.0), 90]
			say("  %s %s" % [who, action], await there("ask", [action, words]) if who == friend else await ask(action, words))
			await wait(0.5)
		await compare("after %s's gems" % who)
	var kind: String = Smithing.numbers()["kinds"].keys()[0]
	for turn: int in 2:
		var asked: int = send("ask", ["forge_tool", [kind, 800, 220, 80]])
		var mine: Array = await ask("forge_tool", [kind, 800, 220, 80])
		say("  both forge: host, friend", [mine, await answer(asked)])
	await compare("after forging")
	var tool_of: Callable = func(who: String) -> int: return int(Smithing.rows(GameState, who)[0].id) if not Smithing.rows(GameState, who).is_empty() else 0
	for what: String in ["test_tool", "carry_tool"]:
		var number: int = send("ask", [what, [tool_of.call(friend)]])
		var own: Array = await ask(what, [tool_of.call(GameState.local_player_id)])
		say("  both %s: host, friend" % what, [own, await answer(number)])
	await compare("after testing and carrying")
	var stone: String = Gems.stamp(Gems.pouch(GameState, friend)[0])
	say("  friend sets a gem, takes it out, gives the tool", [await there("ask", ["set_gem", [tool_of.call(friend), stone]]),
		await there("ask", ["unset_gem", [tool_of.call(friend)]]), await there("ask", ["give_tool", [tool_of.call(friend), GameState.local_player_id]])])
	await compare("after the gem in the tool")
	# The same stone of the show case for both.
	stone = ""
	for row: Dictionary in Gems.pouch(GameState, friend):
		if row.has("cut_tenths"):
			stone = Gems.stamp(row)
	say("  friend shows a gem", await there("ask", ["gem_case_put", [stone]]))
	await wait(0.5)
	await compare("after the gem in the case")
	stone = Gems.stamp(GemCase.stone(GameState, "ruby"))
	var took: int = send("ask", ["gem_case_take", ["ruby", stone]])
	say("  both take it: host, friend", [await ask("gem_case_take", ["ruby", stone]), await answer(took)])
	await compare("after the case")


## Midnight while the friend has each of the pages of this place open.
func scene_midnight() -> void:
	if not await _both_in(CircusFront.FRONT, "_ask_into_circus", [], CircusTank.ID):
		return
	for key: String in await there("spots"):
		var opened: Variant = await there("open_spot", [key])
		if not opened is Array or opened.is_empty():
			continue
		# Midnight is three quarters into the game's day. With two players the morning waits for the
		# last one to go to bed, so then both are put there, as the crew does at 02:00.
		var day: int = GameClock.get_day_index()
		GameClock.elapsed_days = float(day) - 0.25 - 0.0005
		await _clock_at(float(day) - 0.25)
		_report("friend", "00:00 with %s open" % [opened], await there_long("finish_pages"))
		opened = await there("open_spot", [key])
		for who: String in [friend, GameState.local_player_id]:
			CoopBeds.recall_to_bed(who)
		await _clock_at(float(day))
		_report("friend", "the new day with %s open" % [opened], await there_long("finish_pages"))
		say("  day before, then host, friend", [day, GameClock.get_day_index(), (await there("how"))["day"]])
		await compare("after the night at " + key)
	await _both_out()


## Until the host's clock has gone past `days`, and the friend has had time to hear of it.
func _clock_at(days: float) -> void:
	for i: int in 40:
		if GameClock.elapsed_days >= days:
			break
		await wait(0.5)
	await wait(3.0)


func open_spot(key: String) -> Array:
	for click: Clickable in _clicks():
		if _key(click) == key and RegEx.create_from_string(WAYS_OUT).search(click.hint) == null:
			await walk_to(click.global_position)
			click.activate()
			await wait(1.0)
			break
	return pages().map(_name_of)


## What is open is used and shut, as touch() does it.
func finish_pages() -> Dictionary:
	var out: Dictionary = {"wrong": [], "did": [], "phone": []}
	var pressed: Dictionary = {}
	for i: int in 4:
		if pages().is_empty():
			break
		var button: Button = _next_button(pages()[-1], pressed)
		if button == null:
			break
		pressed[button.text] = true
		out["did"].append("%s > %s" % [_name_of(pages()[-1]), button.text])
		button.pressed.emit()
		await wait(1.0)
	await _no_waiting(out)
	await _shut_all(out)
	await wait(0.5)
	if pages().is_empty() and RoverController.input_blocked:
		out["wrong"].append("no page is open and walking is locked")
	out["phone"] = new_phone()
	return out


## The friend's line goes dead in the middle of something in the tank, and they come back.
func scene_drop() -> void:
	for how_gone: String in ["leaves", "link lost"]:
		if not await _both_in(CircusFront.FRONT, "_ask_into_circus", [], CircusTank.ID):
			return
		var names: Array = []
		for key: String in await there("spots"):
			names = await there("open_spot", [key])
			if not names.is_empty():
				break
		say("--- %s with this open" % how_gone, names)
		if how_gone == "leaves":
			await there("leave_first")
		else:
			link("gone 25")
			await wait(27.0)
		await wait(2.0)
		say("  gone: host, friend", [CoopSession.players, await there("how")])
		await there("leave_first")
		await wait(1.0)
		say("  back", await _come_back())
		say("  host, friend", [how(), await there("how")])
		await compare("after coming back")
		await go_out()
		CoopWalkers.stand(friend, ClaimPatch.ground(CircusFront.FRONT))
		await there("go_on_foot", [CircusFront.FRONT])
		start_watch("body", friend)
		await there("hold", [["rover_forward"], 3.0])
		say("  the friend walks, host's screen", seen("body"))
