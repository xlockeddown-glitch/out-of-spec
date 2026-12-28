extends "res://tests/coop_farm.gd"
## Dot's counter on a farm that was there before it, and the buyers' page under real keys (slice 833).

signal reply(answer: Variant)

const ME := GameState.HOST_PLAYER_ID
const MARKET := preload("res://tests/test_fish_market.gd")
const PAGE := "res://scripts/ui/buyer_page.gd"
const OWN := Vector2i(6, 16)
const SPARE := Vector2i(0, 16)
const SPARE_EDGE := Vector2i(0, 17)
## Farms whose first draw has ore on the counter's own spot, and on its spare one.
const OWN_SEED: int = 6
const SPARE_SEED: int = 276


func _old_farm(seed_value: int) -> GameStateScript:
	var gs: GameStateScript = GameStateScript.new()
	gs.build_registry()
	gs.set_world_seed(seed_value)
	return gs


func _load(gs: GameStateScript) -> String:
	return gs.farm_from_dict(bytes_to_var(var_to_bytes(gs.farm_to_dict())))


func _live(gs: GameStateScript) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Vector2i in OrePocket.cells(gs.world_seed) + gs.new_pockets:
		if not gs.found_pockets.has(cell):
			out.append(cell)
	return out


func test_ore_under_the_counter_moves_and_no_other_does() -> String:
	var gs := _old_farm(OWN_SEED)
	var before := _live(gs)
	var ore: int = gs.crystal_ore
	var why := "" if OWN in before else "The seed has no ore there: pick another."
	why += _load(gs)
	var after := _live(gs)
	before.erase(OWN)
	if after.size() != before.size() + 1 or not before.all(func(cell: Vector2i) -> bool: return cell in after):
		why += "Other ore moved or some was lost: %s, then %s. " % [before, after]
	for cell: Vector2i in after:
		if cell in [OWN, SPARE, SPARE_EDGE]:
			why += "Ore still lies where the counter can stand: %s. " % cell
	var fresh: Vector2i = gs.new_pockets[0] if gs.new_pockets.size() == 1 else OWN
	if gs.crystal_ore != ore or gs.pocket_pending.has(OWN):
		why += "Moving it should neither pay nor grow a second one. "
	var saved := gs.farm_to_dict()
	why += _load(gs)
	if gs.new_pockets != [fresh] or gs.found_pockets != saved.found_pockets:
		why += "The next load moved it again. "
	var guest := _old_farm(1)
	FarmCommands.guest = true
	why += guest.farm_from_dict(saved)
	FarmCommands.guest = false
	if _live(guest) != _live(gs):
		why += "A guest sees other ore than the host. "
	guest.free()
	if gs.dig(Vector3i(OWN.x, 0, OWN.y)) == "" or gs.dig(Vector3i(fresh.x, 0, fresh.y)) != "" or gs.crystal_ore != ore + OrePocket.ORE:
		why += "The moved ore could not be dug up at %s. " % fresh
	gs.free()
	return why


func test_a_guest_leaves_moving_ore_to_the_host() -> String:
	var gs := _old_farm(OWN_SEED)
	var held := FarmCommands.guest
	FarmCommands.guest = true
	var why := gs.farm_from_dict(gs.farm_to_dict())
	gs.stone_changed.emit()
	FarmCommands.guest = held
	if not gs.found_pockets.is_empty() or not gs.new_pockets.is_empty():
		why += "The guest moved ore on its own."
	gs.free()
	return why


func test_grown_ore_under_the_counter_moves_in_place() -> String:
	var gs := _old_farm(1)
	var cells := OrePocket.cells(1)
	for i: int in 2:
		gs.found_pockets[cells[i]] = true
	var other := OrePocket.replacement(1, cells[0], gs.dug, gs.found_pockets, gs.new_pockets, gs.stone_pieces)
	gs.new_pockets.assign([OWN, other])
	var why := _load(gs)
	if gs.new_pockets.size() != 2 or gs.new_pockets[0] in [OWN, SPARE, SPARE_EDGE, other] or gs.new_pockets[1] != other or gs.found_pockets.size() != 2:
		why += "Wrong ore after the load: %s." % [gs.new_pockets]
	gs.free()
	return why


func test_ore_on_the_spot_not_in_use_stays() -> String:
	var why := ""
	# The counter is on its own spot: the spare one is plain ground.
	var gs := _old_farm(SPARE_SEED)
	var spare: Vector2i = SPARE if SPARE in OrePocket.cells(SPARE_SEED) else SPARE_EDGE
	var before := _live(gs)
	why += _load(gs)
	if spare not in before or _live(gs) != before:
		why += "Ore on the spare spot moved with nothing on it. "
	var ore: int = gs.crystal_ore
	if gs.dig(Vector3i(spare.x, 0, spare.y)) != "" or gs.crystal_ore != ore + OrePocket.ORE:
		why += "Ore on the free spare spot could not be dug. "
	gs.free()
	# An older wall sends the counter to the spare spot, on top of that ore.
	gs = _old_farm(SPARE_SEED)
	gs.stone_pieces[OWN] = StonePieces.WALL
	why += _load(gs)
	if Fishing.counter(gs) != Fishing.FALLBACK or spare in _live(gs) or gs.new_pockets.size() != 1:
		why += "Ore under the counter's spare spot stayed. "
	gs.free()
	# The same wall on a farm with ore under it: it stays until the counter comes back.
	gs = _old_farm(OWN_SEED)
	gs.stone_pieces[OWN] = StonePieces.WALL
	why += _load(gs)
	if OWN not in _live(gs):
		why += "Ore under the wall moved though the counter is not there. "
	var told: Array[int] = [0]
	gs.pockets_changed.connect(func() -> void: told[0] += 1)
	why += gs.place_stone(Vector3i(OWN.x, 0, OWN.y), StonePieces.TAKE_UP)
	if Fishing.counter(gs) != Fishing.DINER or OWN in _live(gs) or gs.new_pockets.size() != 1 or told[0] != 1:
		why += "The counter came back on top of the ore. "
	gs.free()
	return why


func test_the_spare_spot_is_used_for_a_hole_and_for_stone() -> String:
	var why := ""
	for old: String in ["dug", "stone_pieces"]:
		var gs := _old_farm(1)
		if Fishing.counter(gs) != Fishing.DINER:
			why += "The counter starts on its own spot. "
		gs.get(old)[OWN] = 1 if old == "dug" else StonePieces.PAD
		why += _load(gs)
		if Fishing.counter(gs) != Fishing.FALLBACK or not gs.get(old).has(OWN):
			why += "%s: the counter should make way and leave it there. " % old
		if gs.dig_problem(SPARE) != Fishing.COUNTER_CLEAR or gs.dig_problem(SPARE_EDGE) != Fishing.COUNTER_CLEAR:
			why += "%s: the wrong ground is kept for the counter. " % old
		gs.stone = 50
		for spot: Vector2i in [SPARE, SPARE_EDGE]:
			if gs.place_stone(Vector3i(spot.x, 0, spot.y), StonePieces.PAD) != Fishing.COUNTER_CLEAR or gs.stone_pieces.has(spot):
				why += "%s: stone can be built into the counter. " % old
			if Structures.site_problem(spot, gs.world_seed) != Fishing.COUNTER_CLEAR:
				why += "%s: a building can stand on the counter's spare spot. " % old
		gs.free()
	return why


## Only the spot the counter stands on is solid.
# Left out after the roll, so no other prop or daily find moves (test_mug_trays pins those).
func test_no_near_prop_stands_in_the_counter() -> String:
	for at: Vector2 in [Fishing.DINER, Fishing.FALLBACK]:
		var edge: float = Fishing.COUNTER_HALF.x + 0.3
		if MapFillNear._visible_site({"at": at + Vector2(edge - 0.01, 0), "radius": 0.3}) or not MapFillNear._visible_site({"at": at + Vector2(edge + 0.01, 0), "radius": 0.3}):
			return "Wrong ground is kept free at %s." % at
	for world: int in [5, 53, 57]:
		for piece: Dictionary in MapFillNear.layout(world):
			if Fishing.covers_counter(piece.at, piece.radius):
				return "%s stands in the counter in seed %d." % [piece.kind, world]
	return ""


func test_the_free_spot_is_not_solid() -> String:
	var why := ""
	for at: Vector2 in [Fishing.DINER, Fishing.FALLBACK]:
		var gs := _old_farm(1)
		if at == Fishing.FALLBACK:
			gs.stone_pieces[OWN] = StonePieces.PAD
		var free_spot: Vector2 = Fishing.FALLBACK if at == Fishing.DINER else Fishing.DINER
		for solids: Array[Rect2] in [GolfCart.solids_for(gs), Structures.fixed_solids(1, [], Fishing.counter(gs))]:
			if not solids.has(Fishing.counter_box(at)) or solids.has(Fishing.counter_box(free_spot)):
				why += "Wrong solids with the counter at %s. " % at
		gs.free()
	return why


## Nobody may be stuck in the counter when an older farm loads.
func test_nobody_stands_in_the_counter_after_a_load() -> String:
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var why := ""
	for at: Vector2 in [Fishing.DINER, Fishing.FALLBACK]:
		for turn: float in [0.0, 0.6, PI / 2]:
			var gs := _old_farm(1)
			if at == Fishing.FALLBACK:
				gs.stone_pieces[OWN] = StonePieces.PAD
			var pose := Transform3D(Basis(Vector3.UP, turn), ClaimPatch.ground(at + Vector2(0.2, 0.1)))
			var ids: Array = gs.rover_transforms.keys().filter(func(id: Variant) -> bool: return id != GameStateScript.TUNNEL_ROVER and not gs.rover_is_away(id))
			if ids.is_empty():
				ids = [GameStateScript.ROVER]
			gs.rover_transforms[ids[0]] = pose
			gs.carts[ME] = {"at": pose, "used": 1.0}
			CoopWalkers.out.clear()
			CoopWalkers.out[ME] = [at.x, 0.0, at.y, 0.0, 1.0]
			why += _load(gs)
			var box := Fishing.counter_box(at)
			var plan := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
			var rover: Transform3D = gs.rover_transforms[ids[0]]
			if RiverSave._touches(plan, Vector2(rover.origin.x, rover.origin.z), 0.0, rover.basis):
				why += "Rover stuck at %s, turned %.1f. " % [at, turn]
			if Vector2(rover.origin.x, rover.origin.z).distance_to(at) > 5.0:
				why += "Rover sent far away. "
			var foot: Array = CoopWalkers.out[ME]
			if RiverSave._touches(plan, Vector2(foot[0], foot[2]), 0.0, null) or Vector2(foot[0], foot[2]).distance_to(at) > 5.0:
				why += "Walker stuck at %s or sent far away: %s. " % [at, foot]
			var cart: Transform3D = gs.carts[ME].at
			if not cart.origin.is_finite() or GolfCart.flat(cart.origin).distance_to(at) > 8.0 or not GolfCart.clear(gs, ME, cart, GolfCart.solids_for(gs)):
				why += "Cart stuck at %s: %s. " % [at, cart.origin]
			gs.free()
	CoopWalkers.out.clear()
	CoopWalkers.out.merge(held_out)
	return why


func test_legendary_fish_are_not_for_the_counters() -> String:
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		var rare := ""
		for id: StringName in Fishing.species_ids():
			if Fishing.species(id).rarity == "legendary" and not Fishing.species(id).get("release", false):
				rare = id
				break
		MARKET.new()._give(gs, ME, rare)
		_walk(ME, Fishing.counter(gs) + Vector2.LEFT * 1.5)
		var credits: int = gs.credits
		var deal := gs.sell_to_buyer("diner", "fish:" + rare, 1, 0, GameClock.get_day_index(), ME)
		if rare == "" or deal.ok or deal.reason != "Sell that one by phone." or gs.credits != credits or Fishing.basket_count(gs, ME) != 1:
			return "Dot took a legendary fish: %s %s." % [rare, deal]
		return "Maple took a legendary fish." if Fishing.counter_quote(gs, ME, "truck", "fish:" + rare).ok else ""
	)


## Asks for a sale with one old number and the rest right. Nothing may be sold, and then the right numbers must work.
func _stale(sold_first: int, change: Array[int]) -> String:
	return _play(func(gs: GameStateScript, _guest: Node) -> String:
		for i: int in 3 + sold_first:
			MARKET.new()._give(gs, ME, "canal_chub")
		_walk(ME, Fishing.counter(gs) + Vector2.LEFT * 1.5)
		var day: int = GameClock.get_day_index()
		for i: int in sold_first:
			if not gs.sell_to_buyer("diner", "fish:canal_chub", 3 + sold_first - i, i, day, ME).ok:
				return "The first sale failed."
		var credits: int = gs.credits
		var old := gs.sell_to_buyer("diner", "fish:canal_chub", 3 + change[0], sold_first + change[1], day + change[2], ME)
		if old.ok or gs.credits != credits or Fishing.basket_count(gs, ME) != 3:
			return "An old order went through: %s." % old
		return "" if gs.sell_to_buyer("diner", "fish:canal_chub", 3, sold_first, day, ME).ok else "The right order was refused."
	)


func test_an_old_day_is_refused() -> String:
	return _stale(0, [0, 0, -1])


func test_an_old_held_count_is_refused() -> String:
	return _stale(0, [1, 0, 0]) + _stale(0, [-1, 0, 0])


func test_an_old_sold_count_is_refused() -> String:
	return _stale(1, [0, -1, 0])


## --- The page, in a window, with real events. ---

func _tap(event: InputEvent) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	for down: bool in [true, false]:
		var one: InputEvent = event.duplicate()
		one.pressed = down
		root.push_input(one, true)
	await MARKET.new()._frames(1)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	await _tap(event)


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	await _tap(event)


func _words_on(page: Node) -> String:
	return page._message.text


func _focus() -> Button:
	return (Engine.get_main_loop() as SceneTree).root.gui_get_focus_owner() as Button


func _focus_words() -> String:
	return _focus().text if _focus() != null else "nothing"


## The button of a row, by its tag.
func _row(page: Node, thing: String) -> Button:
	for button: Button in page._rows.find_children("*", "Button", true, false):
		if button.get_meta(PadPlace.KEY, "") == thing:
			return button
	return null


## A page at the counter on the real farm, with whatever `fill` puts in the bag.
func _at_page(fill: Callable, body: Callable) -> String:
	var market := MARKET.new()
	var bag := market._empty_bag()
	var out: Dictionary = CoopWalkers.out.duplicate(true)
	var clock: float = GameClock.elapsed_days
	var paused: bool = GameClock.paused
	var guest: bool = FarmCommands.guest
	var remote: Callable = FarmCommands.remote
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 12.0)
	FarmCommands.guest = false
	var me: String = GameState.local_player_id
	var at := Fishing.counter(GameState) + Vector2.LEFT * 1.5
	CoopWalkers.out[me] = [at.x, 0.0, at.y, 0.0, 0.0]
	fill.call(me, market)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var holder := Node.new()
	root.add_child(holder)
	load(PAGE).open(holder, "diner")
	await market._frames(2)
	var page: Node = holder.get_child(0)
	var result: Variant = await body.call(page, me)
	reply.emit(null)
	holder.free()
	await market._frames(1)
	FarmCommands.cancel_wait()
	FarmCommands.remote = remote
	FarmCommands.guest = guest
	GameClock.elapsed_days = clock
	GameClock.paused = paused
	CoopWalkers.out.clear()
	CoopWalkers.out.merge(out)
	market._put_back(bag)
	return result if result is String else "The test stopped early."


func _many_kinds(me: String, market: RefCounted) -> void:
	var count := 0
	for id: StringName in Fishing.species_ids():
		var rec := Fishing.species(id)
		if rec.rarity == "legendary" or rec.get("release", false) or id == Fishing.plate(GameState, me).kind:
			continue
		market._give(GameState, me, id)
		count += 1
		if count == 9:
			return


func _plate_fish(me: String, market: RefCounted) -> void:
	var order := Fishing.plate(GameState, me)
	for i: int in order.count + 1:
		market._give(GameState, me, order.kind)


func test_turning_pages_keeps_the_place() -> String:
	return await _at_page(_many_kinds, func(page: Node, _me: String) -> String:
		if _focus_words() != "Close":
			return "The page should open on Close, not %s." % _focus_words()
		var next := _row(page, "next")
		if next == null:
			return "No second page to turn to."
		next.grab_focus()
		await _key(KEY_ENTER)
		if page._page != 1 or _focus_words() != "Next":
			return "After Next by key: page %d, on %s." % [page._page, _focus_words()]
		await _pad(JOY_BUTTON_A)
		if page._page != 2 or _focus_words() != "Back":
			return "The last page has no Next, so Back: page %d, on %s." % [page._page, _focus_words()]
		await _pad(JOY_BUTTON_A)
		if page._page != 1 or _focus_words() != "Back":
			return "After Back by pad: page %d, on %s." % [page._page, _focus_words()]
		await _key(KEY_ENTER)
		if page._page != 0 or _focus_words() != "Next":
			return "The first page has no Back, so Next: page %d, on %s." % [page._page, _focus_words()]
		await _pad(JOY_BUTTON_B)
		await MARKET.new()._frames(1)
		return "" if not is_instance_valid(page) or page.is_queued_for_deletion() else "B did not close the page."
	)


func test_a_plate_needs_a_second_press() -> String:
	return await _at_page(_plate_fish, func(page: Node, me: String) -> String:
		var order := Fishing.plate(GameState, me)
		var credits: int = GameState.credits
		_row(page, "plate:" + order.kind).grab_focus()
		await _key(KEY_ENTER)
		if GameState.credits != credits or "Press again." not in _words_on(page):
			return "The first press should only ask: %s" % _words_on(page)
		await _pad(JOY_BUTTON_A)
		if GameState.credits != credits + order.credits or Fishing.basket_count(GameState, me) != 1 or not _words_on(page).begins_with("Sold for"):
			return "The second press should sell the plate: %s" % _words_on(page)
		# The plate is filled, and no habit press may sell the last fish.
		await _pad(JOY_BUTTON_A)
		return "" if Fishing.basket_count(GameState, me) == 1 else "A third press sold another fish."
	)


func test_a_new_day_forgets_the_first_press() -> String:
	return await _at_page(_plate_fish, func(page: Node, me: String) -> String:
		var order := Fishing.plate(GameState, me)
		var credits: int = GameState.credits
		_row(page, "plate:" + order.kind).grab_focus()
		await _key(KEY_ENTER)
		if page._armed.is_empty():
			return "The first press should ask."
		GameClock.elapsed_days += 1.0
		await MARKET.new()._frames(2)
		if not page._armed.is_empty() or page._day != GameClock.get_day_index() or "Press again." in _words_on(page):
			return "The page still asks about yesterday's plate."
		if _focus() == null:
			return "The new day left the pad with no place."
		await _key(KEY_ENTER)
		return "" if GameState.credits == credits and Fishing.basket_count(GameState, me) == order.count + 1 else "One press sold across dawn."
	)


func test_a_late_answer_and_no_answer() -> String:
	return await _at_page(_many_kinds, func(page: Node, me: String) -> String:
		var asked: Array = []
		FarmCommands.guest = true
		FarmCommands.remote = func(_action: StringName, args: Array) -> Variant:
			asked.append(args)
			return await reply
		var kind: String = GameState.fish_bags[me].keys()[0]
		var thing := "fish:" + kind
		var deal := Fishing.counter_quote(GameState, me, "diner", thing)
		var credits: int = GameState.credits
		_row(page, thing).grab_focus()
		await _key(KEY_ENTER)
		if asked != [["diner", thing, deal.held, deal.before, GameClock.get_day_index()]] or _words_on(page) != "Waiting for the host.":
			return "Wrong question to the host: %s, %s" % [asked, _words_on(page)]
		await _pad(JOY_BUTTON_A)
		_row(page, "next").grab_focus()
		await _key(KEY_ENTER)
		if asked.size() != 1 or page._page != 0:
			return "The page moved on while it waited."
		_row(page, thing).grab_focus()
		reply.emit(null)
		await MARKET.new()._frames(1)
		if _words_on(page) != "No reply. Check your basket and credits." or GameState.credits != credits or not GameState.fish_bags[me].has(kind):
			return "No reply should sell nothing and say so: %s" % _words_on(page)
		if _focus() != _row(page, thing):
			return "No reply lost the pad's place: %s." % _focus_words()
		await _pad(JOY_BUTTON_A)
		if asked.size() != 2:
			return "The row did not open again."
		reply.emit(deal.duplicate(true))
		await MARKET.new()._frames(1)
		if _words_on(page) != "Sold for %s CR." % SP811.integer(deal.credits) or Fishing.sold_today(GameState, me).get(Fishing.sold_key(kind)) != 1:
			return "The late answer was not taken: %s" % _words_on(page)
		# Closed while it waits: the answer finds no page, and nothing breaks.
		for button: Button in page._rows.find_children("*", "Button", true, false):
			if not button.disabled and str(button.get_meta(PadPlace.KEY, "")).begins_with("fish:"):
				button.grab_focus()
				break
		await _key(KEY_ENTER)
		await _key(KEY_ESCAPE)
		reply.emit({"ok": false, "reason": "Too far."})
		await MARKET.new()._frames(2)
		return "" if asked.size() == 3 and not is_instance_valid(page) else "The page did not close while it waited."
	)


## In play the counter only ever comes back to its own spot, when an older hole or wall there goes.
## Whoever stands on it then must still be able to walk off, whichever way they go.
func test_a_walker_can_leave_when_the_counter_comes_back() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var stone: Dictionary[Vector2i, int] = GameState.stone_pieces.duplicate()
	var ore: Array = [GameState.found_pockets.duplicate(), GameState.new_pockets.duplicate(), GameState.pocket_pending.duplicate()]
	var held_out: Dictionary = CoopWalkers.out.duplicate(true)
	var why := ""
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		GameState.stone_pieces[OWN] = StonePieces.PAD
		var holder := Node3D.new()
		tree.root.add_child(holder)
		var ground := StaticBody3D.new()
		var flat := CollisionShape3D.new()
		var slab := BoxShape3D.new()
		slab.size = Vector3(40, 1, 40)
		flat.shape = slab
		ground.add_child(flat)
		holder.add_child(ground)
		var floor_at := ClaimPatch.ground(Fishing.DINER)
		ground.position = floor_at + Vector3.DOWN * 0.5
		var counter: StaticBody3D = load("res://scripts/world/diner_counter.gd").new()
		holder.add_child(counter)
		var walker := Walker.new()
		holder.add_child(walker)
		walker.set_physics_process(false)
		walker.global_position = floor_at + Vector3(0.05, 0.02, 0.05)
		await tree.physics_frame
		GameState.stone_pieces.erase(OWN)
		GameState.stone_changed.emit()
		if Vector2(counter.position.x, counter.position.z) != Fishing.DINER:
			why += "The counter did not come back. "
		for i: int in 90:
			await tree.physics_frame
			walker.walk(way, 1.0 / 60.0)
		var at := Vector2(walker.global_position.x, walker.global_position.z)
		if Fishing.counter_box(Fishing.DINER).grow(Walker.RADIUS_M - 0.05).has_point(at) or walker.global_position.y < floor_at.y - 0.5:
			why += "Going %s the walker is still in the counter, at %s. " % [way, walker.global_position]
		holder.free()
	GameState.stone_pieces = stone
	GameState.found_pockets.assign(ore[0])
	GameState.new_pockets.assign(ore[1])
	GameState.pocket_pending.assign(ore[2])
	GameState.stone_changed.emit()
	CoopWalkers.out.clear()
	CoopWalkers.out.merge(held_out)
	return why
