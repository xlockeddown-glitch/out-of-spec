extends "res://tests/coop_farm.gd"

const ME := GameState.HOST_PLAYER_ID
const KnockUIScript: GDScript = preload("res://scripts/ui/knock_ui.gd")


func test_fish_then_actions_host_and_guest() -> String:
	return _play(_fish_then_actions)


## Runs a farm call for the host, or asks for it as the guest.
func _go(farm: GameStateScript, guest: Node, id: String, action: StringName, args: Array) -> Variant:
	if id == ME:
		return farm.callv(action, args + [id])
	return _ask(guest, action, args)


func _cast(farm: GameStateScript, guest: Node, id: String) -> String:
	farm._fish_last_bite[id] = int(farm._fish_last_bite.get(id, 0)) - 10000
	var bite: Variant = _go(farm, guest, id, &"fish_bite", [Fishing.WEST_RIVER])
	return "" if bite is Dictionary and bool(bite.get("ok", false)) else "%s cast failed: %s" % [id, bite]


func _fish_then_actions(farm: GameStateScript, guest: Node) -> String:
	var who: String = guest.commands.state.local_player_id
	var day: int = GameClock.get_day_index()
	var pool: Vector2 = _lake()
	var stone_at: Vector2 = KnockStones.place(farm, 0, day)
	var shape_at: Vector2 = OldShapes.sites(farm.world_seed, day)[0]
	var finds: Array[Dictionary] = Forage.for_day(farm.world_seed, day)
	var find_id: String = str(finds[0].id)
	var find_at: Vector2 = finds[0].at
	for id: String in [ME, who]:
		farm.fishing_poles[id] = {"kind": "spare"}
		_walk(id, pool)
		# 1. Landed. The page is still open, so the line is still out: that refuses, in words.
		var problem: String = _cast(farm, guest, id)
		if problem != "":
			return problem
		(farm._fish_bites[id] as Dictionary)["t"] = int((farm._fish_bites[id] as Dictionary)["t"]) - 10000
		var landed: Variant = _go(farm, guest, id, &"fish_reel", [900])
		if not (landed is Dictionary and bool(landed.get("ok", false))):
			return "%s reel failed: %s" % [id, landed]
		if id not in farm._angling:
			return "%s _angling was not recorded." % id
		_walk(id, stone_at)
		var held: Dictionary = farm.knock_start(0, day, 0, id)
		if bool(held.get("ok", false)) or str(held.reason) != "Reel in your line first.":
			return "%s knock with the landed line still out: %s" % [id, held]
		# Walking away from the water ends it (the page closes itself, the host's tick says the same).
		farm.walkers_node.tick(Time.get_ticks_msec())
		if farm.walkers_node.hands_busy(id):
			return "%s hands still busy after leaving the water." % id
		var k: Dictionary = farm.knock_start(0, day, 0, id)
		if not bool(k.get("ok", false)):
			return "%s knock after landing refused: %s" % [id, k]
		farm.knock_cancel(k.ticket, id)
		# 2. Slipped: a reel that comes too fast drops the bite and the line with it.
		_walk(id, pool)
		problem = _cast(farm, guest, id)
		if problem != "":
			return problem
		var slip: Variant = _go(farm, guest, id, &"fish_reel", [100])
		if slip is Dictionary and bool(slip.get("ok", false)):
			return "%s fast reel should have slipped." % id
		if farm.walkers_node.hands_busy(id) or id in farm._fish_bites:
			return "%s hands busy after a slip." % id
		# 3. Closed page.
		problem = _cast(farm, guest, id)
		if problem != "":
			return problem
		_go(farm, guest, id, &"fish_cancel", [])
		if farm.walkers_node.hands_busy(id) or id in farm._fish_bites:
			return "%s hands busy after closing the page." % id
		# 4. Lost connection with a line out.
		problem = _cast(farm, guest, id)
		if problem != "":
			return problem
		farm.walkers_node._go_in(id)
		if id in farm._fish_bites or farm.walkers_node.hands_busy(id):
			return "%s hands busy after the connection dropped." % id
		_walk(id, stone_at)
		# Hands are free while _angling still holds its memory: knock, brush and gather all work.
		k = farm.knock_start(0, day, 0, id) if id == ME else _ask(guest, &"knock_start", [0, day, 0])
		if not bool(k.get("ok", false)):
			return "%s knock after fishing refused: %s" % [id, k]
		farm.knock_cancel(k.ticket, id)
		_walk(id, shape_at)
		var s: Dictionary = farm.shape_start(0, day, 0, true, id) if id == ME else _ask(guest, &"shape_start", [0, day, 0, true])
		if not bool(s.get("ok", false)):
			return "%s shape after fishing refused: %s" % [id, s]
		farm.shape_cancel(id)
		_walk(id, find_at)
		var f: Dictionary = farm.forage_start(find_id, day, 0, true, id) if id == ME else _ask(guest, &"forage_start", [find_id, day, 0, true])
		if not bool(f.get("ok", false)):
			return "%s forage after fishing refused: %s" % [id, f]
		farm.forage_cancel(id)
		if id not in farm._angling:
			return "%s _angling was cleared unexpectedly." % id
	# Mining by hand after fishing, host and guest.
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
	var pool: Vector2 = _lake()
	var stone_at: Vector2 = KnockStones.place(farm, 0, day)
	farm.fishing_poles[ME] = {"kind": "spare"}

	# 1. Line in water refuses with reel message.
	_walk(ME, pool)
	var bite: Dictionary = farm.fish_bite(Fishing.WEST_RIVER, ME)
	if not bool(bite.get("ok", false)):
		return "Could not get bite for refusal test: %s" % bite
	_walk(ME, stone_at)
	var r_line: Dictionary = farm.knock_start(0, day, 0, ME)
	if bool(r_line.get("ok", false)) or str(r_line.get("reason", "")) != "Reel in your line first.":
		return "Expected line refusal, got: %s" % r_line
	var find: Dictionary = Forage.for_day(farm.world_seed, day)[0]
	_walk(ME, find.at)
	var r_find: Dictionary = farm.forage_start(str(find.id), day, 0, true, ME)
	if bool(r_find.get("ok", false)) or str(r_find.get("reason", "")) != "Reel in your line first." or farm.take_forage(str(find.id), day, ME) != "Reel in your line first.":
		return "Expected line refusal at a find, got: %s" % r_find
	_walk(ME, stone_at)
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
	# A second stone beside the first: the turn in hand is for another slot.
	farm._knocking[ME].slot = 1
	var r_stone: Dictionary = farm.knock_start(0, day, 0, ME)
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
	# Free it now: a page left in the tree hides the prompts in the next test file.
	ui.free()
	if title_text != "Knock-knock stone":
		return "Expected Knock-knock stone title, got: %s" % title_text
	return ""


func _lake() -> Vector2:
	var end: Vector3 = WestRiver.LINE[WestRiver.LINE.size() - 1]
	return Vector2(end.x, end.y)
