extends RefCounted
## Slice 1196: two scales, one plank, one goat. The rules alone, two players over the wire, and the real town.

const Q := preload("res://scripts/quest/weigh_goat_quest.gd")
const Town := preload("res://tests/test_twelve_hundred_tall.gd")
const Net := preload("res://tests/test_burrow_coop.gd")
const Press := preload("res://tests/test_frostline_clock.gd")
const ID := Q.ID
const LEFT := Q.MIDDLE + Vector2(-Q.HALF_M, 0)
const RIGHT := Q.MIDDLE + Vector2(Q.HALF_M, 0)
const TASKS: Array[Array] = [
	[&"side_step", "talk", Q.MUNGO_AT, "asked"],
	[&"side_read", 0, LEFT, "asked"],
	[&"side_read", 1, RIGHT, "asked"],
	[&"side_answer", 4.0, LEFT, "checked"],
	[&"side_read", 2, RIGHT, "checked"],
	[&"side_step", "play", RIGHT, "laid"],
	[&"side_step", "open", LEFT, "laid"],
	[&"side_step", "serve", RIGHT, "laid"],
	[&"side_step", "open", LEFT, "noted"],
	[&"side_answer", 52.0, LEFT, "weighed"],
	[&"side_choose", "middle", Q.MUNGO_AT, "chosen"],
]
## What the buttons on the cards say, and what presses them.
const BUTTONS: Dictionary[String, String] = {"talk": "help", "0": "put", "1": "put", "2": "try", "play": "lay", "middle": "middle"}
const MODES: Array[String] = ["keyboard", "pad", "mouse"]
var keys := preload("res://tests/test_side_card_ui.gd").new()
var town := Town.TownTest.new()
var net := Net.new()


func _offer(farm: Node) -> void:
	Town.Offers._before_weighing(farm)
	farm.side_quests()


func _play_to(farm: Node, who: String, stage: String) -> String:
	for task: Array in TASKS:
		if farm.side_state[ID].stage == stage:
			return ""
		Town.stand(farm, who, task[2])
		var reply: Dictionary = farm.call(task[0], ID, task[1], who)
		if not reply.ok or farm.side_state[ID].stage != task[3]:
			return "Could not play %s: %s." % [task, reply]
	return "" if farm.side_state[ID].stage == stage else "Never reached " + stage


func test_the_numbers_come_from_the_scales() -> String:
	var per: float = Q.tuning("crate_kg") / TASKS[3][1]
	if per != 6.0 or Q.tuning("per_number") != TASKS[3][1] or Q.goat_kg() != TASKS[9][1]:
		return "The crate or the goat has another weight."
	var seen: Array[Vector2] = []
	for i: int in Q.MOMENTS:
		var both := Q.dials(i)
		if (both.x + both.y - Q.tuning("plank")) * Q.tuning("per_number") != 52.0 or both in seen:
			return "Moment %d gives another goat: %s." % [i, both]
		if absf(WeighPlank.x_for(both.x)) > WeighPlank.WALK_M + 0.01 or not WeighPlank.dials_for(WeighPlank.x_for(both.x)).is_equal_approx(both):
			return "She can't stand where the dials say %s." % both
		seen.append(both)
	for day: int in Q.tuning("things").size():
		var thing := Q.today(day)
		if minf(thing.left, thing.right) < Q.tuning("plank") / 2.0 or maxf(thing.left, thing.right) > WeighPlank.MAX_MARK or "{" in Q.today_line(day):
			return "The dials can't show %s." % thing
	return ""


func test_every_hint_and_hour() -> String:
	var early: String = Town.Duel.new()._with(func(farm: Node, _who: String) -> String:
		Town.Offers._before_survey(farm)
		farm.side_quests()
		return "Offered before Fizz has his poster." if farm.quest_state.has(ID) else "")
	if early != "":
		return early
	return Town.Duel.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm)
		for stage: String in ["asked", "noted"]:
			farm.side_state[ID] = SideCase.EMPTY.duplicate()
			var why := _play_to(farm, who, stage)
			if why != "":
				return why
			var wrong := {24.0: "hint_split", 6.0: "hint_split", 3.0: "hint_crate"} if stage == "asked" \
				else {60.0: "hint_plank", 56.0: "hint_half", 13.0: "hint_numbers", 15.0: "hint_numbers", 40.0: "hint_goat"}
			if stage == "asked":
				if farm.side_answer(ID, 4.0, who).ok:
					return "Answered before the crate was on both scales."
				for side: int in 2:
					if not farm.side_read(ID, side, who).ok:
						return "The crate stayed on the ground."
			for value: float in wrong:
				var then: float = GameClock.elapsed_days
				var reply: Dictionary = farm.side_answer(ID, value, who)
				var hint := Q.line(wrong[value])
				if reply.ok or reply.line != hint or hint not in Q.card(farm.side_state[ID], 0).lines or "{" in hint:
					return "Wrong hint for %s: %s." % [value, reply]
				if absf(GameClock.elapsed_days - then - SideCase.WRONG_DAYS) > 1e-9:
					return "Wrong cost for %s." % value
		return "")


func test_alone_with_mungo_and_saved_at_every_step() -> String:
	return Town.Duel.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm)
		var xp: int = farm.lab_xp
		var start: float = GameClock.elapsed_days
		for task: Array in TASKS:
			Town.stand(farm, who, Vector2(0, -12))
			var before: Dictionary = farm.side_state[ID].duplicate(true)
			if farm.call(task[0], ID, task[1], who).ok or farm.side_state[ID] != before:
				return "Played from across the town at %s." % [task]
			Town.stand(farm, who, task[2])
			farm.player_places[who] = [ZonePresence.FARM, 0]
			if farm.call(task[0], ID, task[1], who).ok or farm.side_state[ID] != before:
				return "Played from the farm at %s." % [task]
			Town.stand(farm, who, task[2])
			var reply: Dictionary = farm.call(task[0], ID, task[1], who)
			if not reply.ok or farm.side_state[ID].stage != task[3]:
				return "Could not play %s: %s." % [task, reply]
			if task[1] in Q.CALLS and not reply.line.contains("MUNGO"):
				return "Mungo should read the other dial: " + reply.line
			var copy: Node = Town.Offers.new()._farm()
			var issue: String = copy.farm_from_dict(Town.Offers.new()._saved(farm))
			if issue == "" and copy.side_state != farm.side_state:
				issue = "Lost progress on load."
			copy.free()
			if issue != "":
				return "%s at %s" % [issue, task]
		if not QuestEngine.is_done(farm, ID) or farm.lab_xp != xp + 80 or GameClock.elapsed_days != start:
			return "Wrong ending, reward or time."
		GameClock.elapsed_days += 1
		return "" if not farm.side_choose(ID, "front", who).ok else "Changed yesterday's photo.")


func test_wrong_ends_of_the_plank() -> String:
	return Town.Duel.new()._with(func(farm: Node, who: String) -> String:
		_offer(farm)
		var why := _play_to(farm, who, "laid")
		if why != "":
			return why
		Town.stand(farm, who, RIGHT + Vector2(2.0, 0))
		if farm.side_step(ID, "open", who).ok:
			return "Read the left dial from the far end."
		for verb: String in ["talk", "play", "paint", ""]:
			if farm.side_step(ID, verb, who).ok:
				return "Took %s in the middle of weighing." % [verb]
		return "")


## Calls out at a given time, which the wire can't do.
func _call(farm: Node, who: String, side: int, now: int) -> String:
	Q._who = who
	var said := Q.call_out(farm, farm.side_state[ID], side, now)
	farm.side_state[ID] = said.row
	return said.line


func test_two_players_read_together() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		CoopSession.players.assign(net._host_end.players)
		var a: String = farm.local_player_id
		var b: String = net._id(guest)
		var why := _play_to(farm, a, "laid")
		if why != "":
			return why
		Town.stand(farm, a, LEFT)
		Town.stand(farm, b, RIGHT)
		var ms: int = Q.tuning("window_ms")
		if _call(farm, a, 0, 1000) != Q.line("wait") or Q.moments(farm.side_state[ID].found) != 0:
			return "The first one should wait for the friend."
		if _call(farm, b, 1, 1000 + ms + 1) != Q.line("late"):
			return "Too late must count as too late."
		if _call(farm, a, 0, 1000 + ms + 200) != Q.said(0) or Q.moments(farm.side_state[ID].found) != 1:
			return "Two calls close together are one reading."
		if _call(farm, a, 0, 9000) != Q.line("wait") or not _call(farm, a, 0, 9900).contains("MUNGO"):
			return "Calling twice with no answer should bring Mungo."
		if _call(farm, a, 0, 20000) != Q.line("wait"):
			return "Mungo answered a friend's turn."
		# The friend goes home in the middle; the one who stays is not left waiting.
		farm.player_places[b] = [ZonePresence.FARM, 0]
		if not _call(farm, a, 1, 20100).contains("MUNGO") or farm.side_state[ID].stage != "noted":
			return "The one who stayed got stuck."
		return "")


func test_two_players_at_the_same_dial() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		CoopSession.players.assign(net._host_end.players)
		var a: String = farm.local_player_id
		var b: String = net._id(guest)
		var why := _play_to(farm, a, "laid")
		if why != "":
			return why
		Town.stand(farm, a, LEFT)
		Town.stand(farm, b, LEFT)
		if _call(farm, a, 0, 1000) != Q.line("wait"):
			return "The first one should wait for the friend."
		if not _call(farm, b, 0, 1500).contains("MUNGO") or Q.moments(farm.side_state[ID].found) != 1:
			return "Two players at one dial wait for each other for ever."
		return "")


func test_over_the_wire() -> String:
	return net._play(func(farm: Node, guest: Node) -> String:
		_offer(farm)
		CoopSession.players.assign(net._host_end.players)
		var host: String = farm.local_player_id
		var who: String = net._id(guest)
		farm.player_places[host] = [ZonePresence.FARM, 0]
		for i: int in TASKS.size():
			var task: Array = TASKS[i]
			Town.stand(farm, who, Vector2(100, 100))
			var before: Dictionary = farm.side_state[ID].duplicate(true)
			var no: Variant = net._ask(guest, task[0], [ID, task[1]])
			if not no is Dictionary or no.ok or before != farm.side_state[ID]:
				return "Played from too far away at %s." % [task]
			Town.stand(farm, who, task[2])
			if i == 7:
				# The host walks up and reads the left dial while the guest reads the right one.
				Town.stand(farm, host, LEFT)
				var first: Dictionary = farm.side_step(ID, "open", host)
				if first.line != Q.line("wait"):
					return "The host didn't wait: %s." % first
			var reply: Variant = net._ask(guest, task[0], [ID, task[1]])
			if not reply is Dictionary or not reply.ok or farm.side_state[ID].stage != task[3]:
				return "The guest stopped at %s with %s." % [task, reply]
			if i == 7:
				if reply.line != Q.said(1):
					return "The pair wasn't read together: " + reply.line
				farm.player_places[host] = [ZonePresence.FARM, 0]
				var late: Node = net._join()
				if late == null or late.commands.state.side_state[ID] != farm.side_state[ID]:
					return "A late friend missed the two readings."
				var gone: String = net._id(late)
				late.leave()
				if not net._both(func() -> bool: return gone not in net._host_end.players):
					return "The late friend could not leave."
				CoopSession.players.assign(net._host_end.players)
		net._host_sync.send_farm()
		if not net._both(func() -> bool: return guest.commands.state.side_state[ID] == farm.side_state[ID] and QuestEngine.is_done(guest.commands.state, ID)):
			return "The guest missed the end."
		return "")


func _stand(hub: HullabalooHub, at: Vector2) -> void:
	hub.walker.position = HullabalooTown.spot(at)
	hub.camera.global_position = hub.camera._desired_position()
	CoopWalkers.moon_moved(Shuttle.HULLABALOO, hub.walker.position, 0, 0)


func _picked(hub: HullabalooHub, at: Vector3) -> Object:
	var pixel := hub.camera.unproject_position(at)
	var start := hub.camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(start, start + hub.camera.project_ray_normal(pixel) * hub.camera.far, 8)
	ray.collide_with_areas = true
	return hub.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")


func _card_of(hub: HullabalooHub) -> SideCardUI:
	for child: Node in hub.get_children():
		if child is SideCardUI and not child.is_queued_for_deletion():
			return child
	return null


func _town(hub: HullabalooHub, _left: Array[String]) -> String:
	var plank := hub.weigh_plank
	# A mouse left lying over the town would win over whoever stands nearest.
	hub.get_tree().root.physics_object_picking = false
	Clickable.hovered = null
	if plank.visible or plank.clicks[0].enabled or plank.solids[0].collision_layer or plank.weighing():
		return "The scales arrived before the offer."
	# Somebody may be walking right where the scales appear.
	var inside: Array[Vector3] = [HullabalooTown.spot(LEFT, 0.05), HullabalooTown.spot(RIGHT, 0.05), HullabalooTown.spot(Q.MUNGO_AT, 0.05)]
	_offer(GameState)
	if not plank.visible or not plank.clicks[0].enabled or not plank.solids[0].collision_layer:
		return "No scales after the offer."
	var tree := Engine.get_main_loop() as SceneTree
	for at: Vector3 in inside:
		var free := false
		for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			hub.walker.velocity = Vector3.ZERO
			hub.walker.global_position = at
			await tree.physics_frame
			await tree.physics_frame
			for i: int in 120:
				hub.walker.walk(way, 1.0 / 60.0)
			free = free or hub.walker.global_position.distance_to(at) > 2.0
		if not free:
			return "A walker is stuck at %s when the scales appear." % at
	var cells: Dictionary[Vector2, bool] = await town._walkable(hub, true)
	for key: String in hub._spots():
		var near: float = town._go_to(hub, key, cells)
		if near > HullabalooHub.NEAR_M:
			return "Blocked route to %s (%.1f m)." % [key, near]
	var stands: Dictionary[Clickable, Vector2] = {plank.clicks[0]: LEFT + Vector2(-0.6, -1.6), plank.clicks[1]: RIGHT + Vector2(0.6, -1.6),
		plank.mungo_click: Q.MUNGO_AT + Vector2(-0.4, -1.5)}
	for click: Clickable in stands:
		_stand(hub, stands[click])
		await town._frames()
		if hub._keyboard_pick() != click:
			return "No prompt at %s, but at %s." % [click.name, hub._keyboard_pick()]
		if _picked(hub, click.global_position) != click:
			return "Can't point at %s." % click.name
	var pressed := 0
	for task: Array in TASKS:
		var row: Dictionary = GameState.side_state[ID]
		var talk: bool = task[2] == Q.MUNGO_AT
		var side := int(task[2] == RIGHT)
		var click: Clickable = plank.mungo_click if talk else plank.clicks[side]
		_stand(hub, stands[click])
		click.activate()
		await town._frames()
		var page := _card_of(hub)
		if task[1] is String and task[1] in Q.CALLS:
			if page != null or Q.moments(GameState.side_state[ID].found) == 0:
				return "The dial wasn't read at %s." % [task]
			var both := Q.dials(Q.moments(GameState.side_state[ID].found) - 1)
			for i: int in 2:
				if not plank.bubbles[i].visible or plank.bubbles[i].text != Q.number(both[i]):
					return "Dial %d shows '%s' after %s." % [i, plank.bubbles[i].text, task]
		else:
			if page == null:
				return "No card at %s." % [task]
			var outside: String = Town.TownTest.TextSize.new()._outside(page)
			if outside != "":
				return outside
			page._hold_until = 0
			if task[0] == &"side_answer":
				if not page.describe.call(GameState.side_state[ID]).get("cost", false):
					return "No word about the hour a wrong answer costs."
				await page._send(task[0], task[1])
				await town._frames()
			else:
				pressed += 1
				var why: String = await Press.new()._use_button(page, Q.line(BUTTONS[str(task[1])]), MODES[pressed % 3])
				if why != "":
					return "%s at %s, by %s." % [why, task, MODES[pressed % 3]]
			if is_instance_valid(page):
				page.free()
		if GameState.side_state[ID].stage != task[3]:
			return "The town stopped at %s (%s)." % [task, row]
		var up: bool = task[3] in ["laid", "noted"]
		if plank.goat.visible != up or hub.goat_boards.goat.visible == up or plank.plank.visible != (task[3] not in ["asked", "checked"]):
			return "Asterisk is in the wrong place at %s." % [task]
		if up:
			plank.walk(0.5, false)
			var dials := plank.marks()
			if absf(dials.x + dials.y - 15.0) > 1e-4:
				return "The dials stopped adding up: %s." % dials
	if plank.photo.visible or not plank.mungo.visible:
		return "The photo hangs there before they've flown."
	GameClock.elapsed_days += 1
	plank.refresh()
	if not plank.photo.visible or plank.mungo.visible or plank.mungo_click.enabled or not plank.photo.get_node("Middle").visible or plank.photo.get_node("Front").visible:
		return "The wrong photo, or Mungo is still here."
	var shown := 0
	for look: String in plank.things:
		shown += int(plank.things[look].visible)
	return "" if shown == 1 else "Nothing new on the plank."


func test_the_town() -> String:
	var root := (Engine.get_main_loop() as SceneTree).root
	var held := [root.size, root.content_scale_size, root.content_scale_aspect]
	# Without a window the screen has no real size, and every card would stand outside it.
	root.size = Vector2i(1280, 720)
	GameSettings.fill(root)
	keys.root = root
	var why: String = await town._on(_town)
	root.size = held[0]
	root.content_scale_size = held[1]
	root.content_scale_aspect = held[2]
	return why


## She's led back to her pen when the farm is loaded at another step, and stands still for calm effects.
func _calm(hub: HullabalooHub, _left: Array[String]) -> String:
	_offer(GameState)
	GameState.side_state[ID].stage = "laid"
	GameState.side_changed.emit()
	var plank := hub.weigh_plank
	if not plank.weighing() or not plank.goat.visible:
		return "She isn't on the plank."
	plank._time = 0.0
	plank.walk(1.5, true)
	var at := plank.goat.position
	plank.walk(1.5, true)
	if plank.goat.position != at:
		return "She should stand still between steps."
	plank.walk(1.5, true)
	if plank.goat.position == at:
		return "She should be at her next place by now."
	GameState.side_state[ID].stage = "asked"
	GameState.farm_loaded.emit()
	return "" if hub.goat_boards.goat.visible and not plank.goat.visible else "She didn't go back to her pen."


func test_calm_and_loaded() -> String:
	return await town._on(_calm)


## The crate and the needle stay on the scale that was tried last, whichever one came first.
func _crate(hub: HullabalooHub, _left: Array[String]) -> String:
	_offer(GameState)
	var plank := hub.weigh_plank
	var row: Dictionary = GameState.side_state[ID]
	for order: Array in [[1, 0], [0, 1]]:
		row.stage = "asked"
		row.found = 0
		GameState.farm_loaded.emit()
		if plank.marks() != Vector2.ZERO or plank.crate.position.y > 0.0:
			return "The crate should stand on the ground first."
		for side: int in order:
			row.found |= 1 << side
			# A wrong answer changes the row again without moving the crate.
			for again: int in 2:
				GameState.side_changed.emit()
				var marks := plank.marks()
				if marks[side] != 6.0 or marks[1 - side] != 0.0 or signf(plank.crate.position.x) != (1.0 if side else -1.0):
					return "Order %s: the crate isn't on scale %d, and the dials show %s." % [order, side, marks]
	return ""


func test_the_crate_stays_where_it_was_put() -> String:
	return await town._on(_crate)


## A guest never hears GameClock.day_started, only guest_time_shown.
func _guest_morning(hub: HullabalooHub, _left: Array[String]) -> String:
	_offer(GameState)
	GameState.side_state[ID].merge({"stage": "chosen", "pick": "front", "wait_until": float(GameClock.get_day_index())}, true)
	GameState.side_changed.emit()
	var plank := hub.weigh_plank
	if plank.photo.visible or not plank.mungo.visible:
		return "They left before the evening."
	GameClock.elapsed_days += 1
	GameClock.guest_time_shown.emit()
	if not plank.photo.visible or plank.mungo.visible or plank.mungo_click.enabled:
		return "The photo isn't up the next morning for a guest."
	for day: int in 2:
		var thing := Q.today(GameClock.get_day_index())
		if plank.marks() != Vector2(thing.left, thing.right) or not plank.things[thing.look].visible:
			return "A guest sees yesterday's thing on the plank."
		GameClock.elapsed_days += 1
		GameClock.guest_time_shown.emit()
	return ""


func test_a_guest_sees_the_next_morning() -> String:
	return await town._on(_guest_morning)


## Nobody walks through the plank, and everything can still be reached around it.
func _gap(hub: HullabalooHub, _left: Array[String]) -> String:
	_offer(GameState)
	var tree := Engine.get_main_loop() as SceneTree
	var start := HullabalooTown.spot(Q.MIDDLE + Vector2(0, -1.4), 0.05)
	var way := (HullabalooTown.spot(Q.MIDDLE, 0.05) - start).normalized()
	for stage: String in ["asked", "laid"]:
		GameState.side_state[ID].stage = stage
		GameState.side_changed.emit()
		hub.walker.velocity = Vector3.ZERO
		hub.walker.global_position = start
		await tree.physics_frame
		await tree.physics_frame
		for i: int in 60:
			hub.walker.walk(way, 1.0 / 60.0)
		var gone: float = (hub.walker.global_position - start).dot(way)
		if (gone > 1.4) != (stage == "asked"):
			return "At '%s' the walker got %.1f m between the scales." % [stage, gone]
	var cells: Dictionary[Vector2, bool] = await town._walkable(hub, true)
	for key: String in ["WeighLeft", "WeighRight", "WeighMungo"]:
		var near: float = town._go_to(hub, key, cells)
		if near > HullabalooHub.NEAR_M:
			return "The plank blocks the way to %s (%.1f m)." % [key, near]
	return ""


func test_nobody_walks_through_the_plank() -> String:
	return await town._on(_gap)


func test_laying_the_plank_moves_whoever_stands_in_the_gap() -> String:
	return await town._on(func(hub: HullabalooHub, _left: Array[String]) -> String:
		_offer(GameState)
		var tree := Engine.get_main_loop() as SceneTree
		var plank := hub.weigh_plank
		for z: float in [-0.2, 0.0, 0.3]:
			GameState.side_state[ID].stage = "asked"
			GameState.side_changed.emit()
			hub.walker.velocity = Vector3.ZERO
			hub.walker.global_position = plank.to_global(Vector3(0.1, 0.05, z))
			await tree.physics_frame
			GameState.side_state[ID].stage = "laid"
			GameState.side_changed.emit()
			var at := plank.to_local(hub.walker.global_position)
			if absf(at.z) < WeighPlank.GAP.z / 2.0 + Walker.RADIUS_M or absf(at.z) > 1.0:
				return "From %.1f the plank left the walker at %s." % [z, at]
			await tree.physics_frame
			await tree.physics_frame
			for i: int in 60:
				hub.walker.walk((plank.global_basis.z * signf(at.z)).normalized(), 1.0 / 60.0)
			if absf(plank.to_local(hub.walker.global_position).z) < 1.5:
				return "From %.1f the walker could not walk away." % z
			# News while it lies there moves nobody.
			var here := hub.walker.global_position
			GameState.side_changed.emit()
			if hub.walker.global_position != here:
				return "The walker was moved again."
		return "")
