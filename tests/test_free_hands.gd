extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const KnockUIScript: GDScript = preload("res://scripts/ui/knock_ui.gd")


func test_fish_then_actions_host_and_guest() -> String:
	return _play(_fish_then_actions)


func _fish_then_actions(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var pool: Vector2 = _frost_pool_center(farm.world_seed)
	var stone_at: Vector2 = KnockStones.place(farm, 0, day)
	var shape_at: Vector2 = OldShapes.sites(farm.world_seed, day)[0]
	var finds: Array[Dictionary] = Forage.current(farm.world_seed)
	if finds.is_empty():
		return "No forage finds for day."
	var find_id: String = str(finds[0].id)
	var find_at: Vector2 = finds[0].at

	for id: String in [ME, who]:
		farm.fishing_poles[id] = {"kind": "spare"}
		_walk(id, pool)
		# 1. Cast & land a fish.
		var bite: Dictionary = farm.fish_bite("frost_hole", id) if id == ME else _ask(guest, &"fish_bite", ["frost_hole"])
		if not bool(bite.get("ok", false)):
			return "%s bite 1 failed: %s" % [id, bite]
		(farm._fish_bites[id] as Dictionary)["t"] = int((farm._fish_bites[id] as Dictionary)["t"]) - 10000
		var landed: Dictionary = farm.fish_reel(900, id) if id == ME else _ask(guest, &"fish_reel", [900])
		if not bool(landed.get("ok", false)):
			return "%s reel failed: %s" % [id, landed]
		if id not in farm._angling:
			return "%s _angling was not recorded." % id

		# 2. Cast & slip (too fast reel drops bite and counts as slipped).
		farm._fish_last_bite[id] = int(farm._fish_last_bite.get(id, 0)) - 10000
		var bite2: Dictionary = farm.fish_bite("frost_hole", id) if id == ME else _ask(guest, &"fish_bite", ["frost_hole"])
		if not bool(bite2.get("ok", false)):
			return "%s bite 2 failed: %s" % [id, bite2]
		var slip: Dictionary = farm.fish_reel(100, id) if id == ME else _ask(guest, &"fish_reel", [100])
		if bool(slip.get("ok", false)):
			return "%s fast reel should have slipped." % id

		# 3. Cast & close/cancel.
		farm._fish_last_bite[id] = int(farm._fish_last_bite.get(id, 0)) - 10000
		var bite3: Dictionary = farm.fish_bite("frost_hole", id) if id == ME else _ask(guest, &"fish_bite", ["frost_hole"])
		if not bool(bite3.get("ok", false)):
			return "%s bite 3 failed: %s" % [id, bite3]
		if id == ME:
			farm.fish_cancel(id)
		else:
			_ask(guest, &"fish_cancel", [])

		# Now hands are free while _angling still holds memory. Knock, brush, gather must all work.
		_walk(id, stone_at)
		var k: Dictionary = farm.knock_start(0, day, 0, id) if id == ME else _ask(guest, &"knock_start", [0, day, 0])
		if not bool(k.get("ok", false)):
			return "%s knock after fishing refused: %s" % [id, k]
		if id == ME:
			farm.knock_cancel(k.ticket, id)
		else:
			_ask(guest, &"knock_cancel", [k.ticket])

		_walk(id, shape_at)
		var s: Dictionary = farm.shape_start(0, day, 0, id) if id == ME else _ask(guest, &"shape_start", [0, day, 0])
		if not bool(s.get("ok", false)):
			return "%s shape after fishing refused: %s" % [id, s]
		if id == ME:
			farm.shape_cancel(s.ticket, id)
		else:
			_ask(guest, &"shape_cancel", [s.ticket])

		_walk(id, find_at)
		var f: Dictionary = farm.forage_start(find_id, day, 0, false, id) if id == ME else _ask(guest, &"forage_start", [find_id, day, 0, false])
		if not bool(f.get("ok", false)):
			return "%s forage after fishing refused: %s" % [id, f]
		if id == ME:
			farm.forage_cancel(find_id, id)
		else:
			_ask(guest, &"forage_cancel", [find_id])
		if id not in farm._angling:
			return "%s _angling was cleared unexpectedly." % id

	# HandMining check after fishing (on host & guest in mine_crawl).
	var mine_area := WalkArea.get_area("mine_crawl")
	var mine_node: Dictionary = {}
	for n: Dictionary in mine_area.nodes:
		if n.kind != "green":
			mine_node = n
			break
	if not mine_node.is_empty():
		var spot: Vector3 = mine_area.cell_to_world(mine_node.cell)
		for id: String in [ME, who]:
			farm.walkers_node.in_area[id] = {"area": "mine_crawl", "pose": [spot.x, spot.y, spot.z, 0.0, 0.0]}
			var m: Dictionary = HandMining.start(farm, "mine_crawl", mine_node.id, 0, id)
			if not bool(m.get("ok", false)):
				return "%s mine after fishing refused: %s" % [id, m]
			farm._mining.erase(id)
			farm.walkers_node.in_area.erase(id)
	return ""


func test_true_hand_refusals() -> String:
	return _play(_true_refusals)


func _true_refusals(farm: GameStateScript, _guest: Node) -> String:
	var day: int = GameClock.get_day_index()
	var pool: Vector2 = _frost_pool_center(farm.world_seed)
	var stone_at: Vector2 = KnockStones.place(farm, 0, day)
	farm.fishing_poles[ME] = {"kind": "spare"}

	# 1. Line in water refuses with reel message.
	_walk(ME, pool)
	var bite: Dictionary = farm.fish_bite("frost_hole", ME)
	if not bool(bite.get("ok", false)):
		return "Could not get bite for refusal test: %s" % bite
	_walk(ME, stone_at)
	var r_line: Dictionary = farm.knock_start(0, day, 0, ME)
	if bool(r_line.get("ok", false)) or str(r_line.get("reason", "")) != "Reel in your line first.":
		return "Expected line refusal, got: %s" % r_line
	farm.fish_cancel(ME)

	# 2. Cup in hand refuses with drink message.
	farm.walkers_node._cups[ME] = Time.get_ticks_msec()
	var r_cup: Dictionary = farm.knock_start(0, day, 0, ME)
	if bool(r_cup.get("ok", false)) or str(r_cup.get("reason", "")) != "Finish your drink first.":
		return "Expected cup refusal, got: %s" % r_cup
	farm.walkers_node.drop_cup(ME)

	# 3. Another stone refuses with other stone message.
	var k0: Dictionary = farm.knock_start(0, day, 0, ME)
	if not bool(k0.get("ok", false)):
		return "First stone failed: %s" % k0
	var stone1_at: Vector2 = KnockStones.place(farm, 1, day)
	_walk(ME, stone1_at)
	var r_stone: Dictionary = farm.knock_start(1, day, 0, ME)
	if bool(r_stone.get("ok", false)) or str(r_stone.get("reason", "")) != "Finish the other stone first.":
		return "Expected other stone refusal, got: %s" % r_stone
	farm.knock_cancel(k0.ticket, ME)
	return ""


func test_knock_ui_refusal_title() -> String:
	var ui: Control = KnockUIScript.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		ui.free()
		return "No scene tree."
	tree.root.add_child(ui)
	ui.start(0, GameClock.get_day_index())
	var title_text: String = ui._title.text
	ui.queue_free()
	if title_text != "Knock-knock stone":
		return "Expected Knock-knock stone title, got: %s" % title_text
	return ""


func _frost_pool_center(world_seed: int) -> Vector2:
	var pools: Dictionary = FrostDressing.feature_footprints(world_seed)
	for label: String in pools:
		if label.begins_with("FrozenPool"):
			return (pools[label] as Rect2).get_center()
	return Vector2.ZERO
