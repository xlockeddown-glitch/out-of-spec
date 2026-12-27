extends RefCounted

const World: GDScript = preload("res://tests/test_claim_world.gd")


func test_strength_falls_with_distance_and_only_the_prompt_wins() -> String:
	var near := PickupGlint.strength(5.0, false)
	var middle := PickupGlint.strength(12.0, false)
	var far := PickupGlint.strength(35.0, false)
	if not (near > middle and middle > 0.5 and far < 0.2 and far > 0.0):
		return "The ring must fade from clear nearby to faint in the distance."
	if PickupGlint.strength(Forage.REACH_M, true) <= near:
		return "The selected find should stand out from closer neighbours."
	return ""


func test_reduced_effects_keeps_only_still_rings() -> String:
	var before := GameSettings.reduced_effects()
	GameSettings.set_reduced_effects(false)
	var signs := PickupGlint.new(2, func(batch: PickupGlint) -> void:
		batch.mark(Vector3.ZERO, Vector2.ZERO, true)
		batch.mark(Vector3.RIGHT, Vector2.ZERO, false, true))
	World.new()._tree().root.add_child(signs)
	signs.refresh()
	var problem := ""
	if signs.rings.visible_instance_count != 2 or signs.sparks.visible_instance_count != 1:
		problem = "The print needs only a ring and the other find needs both."
	GameSettings.set_reduced_effects(true)
	for i: int in 12:
		if signs.rings.visible_instance_count != 2 or signs.sparks.visible_instance_count != 0:
			problem = "Reduced effects left a moving sparkle or took away the ring."
		signs._process(0.25)
	signs.free()
	GameSettings.set_reduced_effects(before)
	return problem


func test_two_batches_five_updates_and_a_clean_load() -> String:
	var calls: Array[int] = [0]
	var signs := PickupGlint.new(48, func(batch: PickupGlint) -> void:
		calls[0] += 1
		for i: int in 48:
			batch.mark(Vector3.RIGHT * i, Vector2.ZERO, false))
	World.new()._tree().root.add_child(signs)
	for frame: int in 60:
		signs._process(1.0 / 60.0)
	var problem := ""
	if signs.get_child_count() != 2 or signs.rings.visible_instance_count != 48 or calls[0] != 5:
		problem = "Expected two shared drawings and five updates, got %d and %d." % [signs.get_child_count(), calls[0]]
	GameState.farm_loaded.emit()
	if signs.rings.visible_instance_count or signs.sparks.visible_instance_count:
		problem = "Old signs survived loading a farm."
	signs.free()
	return problem


# Record the same inputs the two batches use, including on a headless renderer.
class Marks extends PickupGlint:
	var spots: Dictionary[Vector2, bool] = {}
	var chosen: Array[Vector2] = []

	func mark(at: Vector3, foot: Vector2, selected: bool, ring_only: bool = false) -> void:
		var spot := Vector2(at.x, at.z)
		spots[spot] = ring_only
		if selected:
			chosen.append(spot)
		super.mark(at, foot, selected, ring_only)

	func clear() -> void:
		super.clear()
		spots.clear()
		chosen.clear()


func test_local_pickups_and_guest_removal() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var paused := GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12.0)
	GameState.forage_taken = {}
	GameState.skip_day = {}
	GameState.bottle_post = {}
	GameState.pucker_state.mark = "q7"
	var farm: Node = await world._open_farm()
	var marks := Marks.new(64, farm._show_pickups)
	var problem := await _farm(world, farm, marks)
	marks.free()
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
	return problem


func _farm(world: World, farm: Node, marks: Marks) -> String:
	var view: ForageView = farm._forage
	var signs: PickupGlint = farm._glints
	var who := GameState.local_player_id
	marks.refresh()
	if not marks.spots.is_empty():
		return "Driving showed pickups."
	var packet := ZoneDepth.find_in({"finds": view.left}, "packet_0")
	await world._stand(packet.at)
	marks.refresh()
	if marks.chosen != [packet.at] or world._verb(farm) != "Pick up lost seed packet":
		return "The real E prompt did not select just the packet."
	var stock := GameState.walk_collectibles.duplicate()
	GameState.walk_collectibles.seed_stock = WalkAreaState.COUNT_MAX
	marks.refresh()
	GameState.walk_collectibles = stock
	if marks.spots.has(packet.at):
		return "A full pack still advertised a seed packet."
	signs.refresh()
	var before := signs.rings.visible_instance_count
	if GameState.take_forage(packet.id, view.day, who) != "" or signs.rings.visible_instance_count != before - 1:
		return "The sign stayed after the packet was taken."
	# Put the old picture on screen, then deliver the host's new one through guest sync.
	var update := FarmSync.capture()
	GameState.forage_taken = {}
	GameState.forage_changed.emit()
	if signs.rings.visible_instance_count != before:
		return "Missing packet before the guest update."
	FarmCommands.guest = true
	var refused := FarmSync.update(update)
	FarmCommands.guest = false
	if refused != "" or signs.rings.visible_instance_count != before - 1:
		return "The guest kept the taken packet's sign. " + refused
	var seen: Array[String] = []
	for hour: float in [6.5, 22.0]:
		GameClock.elapsed_days = GameClock.elapsed_at_hour(4, hour)
		view.refresh()
		marks.refresh()
		for find: Dictionary in view.left:
			if marks.spots.get(find.at) != (find.kind == "print"):
				return "Wrong ring or sparkle for %s." % find.kind
			if find.kind not in seen:
				seen.append(find.kind)
	GameState.forage_taken = {"day": 4, "ids": Forage.TRAIL.slice(0, 3)}
	GameState.forage_changed.emit()
	marks.refresh()
	var heap := ZoneDepth.find_in({"finds": view.left}, "heap_0")
	if heap.is_empty() or marks.spots.get(heap.at) != false or seen.size() + 1 != Forage.KINDS.size():
		return "Incomplete forage coverage after following the prints. %s" % [seen]
	return await _other_finds(world, farm, marks, who)


func _other_finds(world: World, farm: Node, marks: Marks, who: String) -> String:
	var nails: SurveyNailsView = farm._nails
	var site := nails.sites[0]
	await world._stand(site)
	marks.refresh()
	if marks.spots.has(site):
		return "A buried nail gave itself away without the finder."
	CoopWalkers.finders[who] = true
	nails.sample(site)
	marks.refresh()
	CoopWalkers.finders.erase(who)
	if not marks.spots.has(site):
		return "Five lamps did not show a nail."
	await world._stand(Vector2(-49, 29))
	farm._bottles.reset()
	var mail: Vector3 = farm._bottles.bottles[0].position
	var bottle := Vector2(mail.x, mail.z)
	marks.refresh()
	if not marks.spots.has(bottle):
		return "No sign under the unread bottle."
	GameState.bottle_post = {"total": 1, "readers": {who: PackedInt32Array([12])}}
	GameState.bottles_changed.emit()
	marks.refresh()
	if marks.spots.has(bottle):
		return "The local reader's bottle stayed marked."
	var stone: Vector2 = farm._skipping.beach.sites[0]
	await world._stand(stone)
	marks.refresh()
	if not marks.spots.has(stone):
		return "The flat stone was not marked."
	GameState.skip_day = {"day": 4, "slots": {0: [who]}}
	GameState.skipping_changed.emit()
	marks.refresh()
	if marks.spots.has(stone):
		return "A pocketed stone still had a ring."
	var fly: Vector2 = farm._gnats.spots[0]
	if marks.spots.has(fly):
		return "A gnat was marked without a jar."
	GameState.gnat_jars[who] = {"day": 4, "mask": 0, "seen": 0}
	GameState.gnats_changed.emit()
	marks.refresh()
	if not marks.spots.has(fly):
		return "The jar did not reveal a catchable gnat."
	GameState.gnat_jars[who].mask = 1
	GameState.gnats_changed.emit()
	marks.refresh()
	GameState.gnat_jars.erase(who)
	return "A caught gnat was still marked." if marks.spots.has(fly) else ""


func test_walk_cache_behind_a_door_and_daily_sock() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var area := WalkAreaScene.area_id
	var rooms := preload("res://tests/test_airing_cupboard.gd").new()
	GameState.walk_areas = {}
	var mine := rooms._visit(MineCrawl.ID)
	var problem := ""
	if mine._glints.rings.visible_instance_count != 0:
		problem = "A locked cache was marked."
	GameState.pull_walk_lever(MineCrawl.ID, "l0")
	mine.refresh()
	if mine._glints.rings.visible_instance_count != 1:
		problem = "The open path did not reveal the cache."
	GameState.loot_walk_cache(MineCrawl.ID, "c0")
	mine.refresh()
	if mine._glints.rings.visible_instance_count:
		problem = "The looted cache was still marked."
	mine.free()
	problem += rooms.Vote.new()._settled(GameState, CoopWalkers, VoteCase.CHOICES[0])
	GameState.side_state[AiringCupboard.QUEST].stage = "open"
	var room := rooms._visit(AiringCupboard.ID)
	if room._glints.rings.visible_instance_count != 1:
		problem += " Only the loose sock should have a ring."
	GameState.odd_socks.day = floori(GameClock.elapsed_days)
	GameState.socks_changed.emit()
	if room._glints.rings.visible_instance_count:
		problem += " Yesterday's sock kept its sign."
	room.free()
	WalkAreaScene.area_id = area
	world._put_back(saved)
	return problem
