extends RefCounted

const World: GDScript = preload("res://tests/test_claim_world.gd")
const SkipRound: GDScript = preload("res://scripts/ui/skipping_round.gd")
const BottleView: GDScript = preload("res://scripts/world/bottle_view.gd")
const GnatView: GDScript = preload("res://scripts/world/gnat_view.gd")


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
	var live := DisplayServer.get_name() != "headless"
	var poses: Array = [signs.rings.get_instance_transform(0), signs.rings.get_instance_transform(1)] if live else []
	for i: int in 12:
		if signs.rings.visible_instance_count != 2 or signs.sparks.visible_instance_count != 0:
			problem = "Reduced effects left a moving sparkle or took away the ring."
		for ring: int in (2 if live else 0):
			if signs.rings.get_instance_transform(ring) != poses[ring]:
				problem = "A still ring moved between ticks."
		signs._process(0.25)
	# Only the sparkle branch of the shader may read the clock.
	var sparkle := PickupGlint.INK.find("if (sparkle) {")
	var close := PickupGlint.INK.find("\n\t}\n", sparkle)
	var rest := PickupGlint.INK.substr(0, sparkle) + PickupGlint.INK.substr(close)
	if sparkle < 0 or close < 0 or rest.contains("TIME") or not PickupGlint.INK.substr(sparkle, close - sparkle).contains("TIME"):
		problem = "The still ring must not animate with the clock."
	signs.free()
	GameSettings.set_reduced_effects(before)
	return problem


func test_ring_lies_on_a_slope_and_flat_floors_stay_flat() -> String:
	var flat := PickupGlint.tilt(Vector2(3, 4), func(_at: Vector2) -> float: return 2.0)
	if not flat.is_equal_approx(Vector3.UP):
		return "Level ground must keep the ring flat."
	var hill := PickupGlint.tilt(Vector2(3, 4), func(at: Vector2) -> float: return 0.5 * at.x - 0.25 * at.y)
	if not hill.is_equal_approx(Vector3(-0.5, 1.0, 0.25).normalized()):
		return "The slope's upward direction was wrong: %s" % hill
	var tilted := PickupGlint.pose_at(Vector3(1, 2, 3), hill, 1.8)
	var level := PickupGlint.pose_at(Vector3(5, 2, 3), Vector3.UP, 2.1)
	if not tilted.basis.y.normalized().is_equal_approx(hill) or not tilted.origin.is_equal_approx(Vector3(1, 2, 3) + hill * 0.065):
		return "The ring did not lie along the slope."
	if not level.basis.y.normalized().is_equal_approx(Vector3.UP) or not level.origin.is_equal_approx(Vector3(5, 2.065, 3)):
		return "A flat ring must stay level, just above the floor."
	return ""


func test_farm_rings_follow_the_ground() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var paused := GameClock.paused
	GameClock.paused = true
	GameClock.elapsed_days = GameClock.elapsed_at_hour(4, 12.0)
	GameState.forage_taken = {}
	GameState.skip_day = {}
	var farm: Node = await world._open_farm()
	var marks := Marks.new(64, farm._show_pickups)
	var problem := ""
	var steep: int = 0
	var packet := ZoneDepth.find_in({"finds": farm._forage.left}, "packet_0")
	await world._stand(packet.at)
	marks.refresh()
	for find: Dictionary in farm._forage.left:
		var spot := _near(marks, find.at)
		if spot == Vector2.INF:
			continue
		var want := ForageView.lean(find.at)
		steep += int(want.y < 0.999)
		if not marks.leans[spot].is_equal_approx(want):
			problem = "A forage ring ignored the ground under it."
	for site: Vector2 in farm._skipping.beach.sites:
		var lean: Vector3 = SkipRound.View._lean(site)
		steep += int(lean.y < 0.999)
		var spot := _near(marks, site)
		if spot != Vector2.INF and not marks.leans[spot].is_equal_approx(lean):
			problem = "A shore stone's ring ignored the slope."
	if problem == "" and steep == 0:
		problem = "No marked spot lay on a slope, so nothing was checked."
	marks.free()
	world._end_farm(farm)
	world._put_back(saved)
	GameClock.paused = paused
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
	var leans: Dictionary[Vector2, Vector3] = {}

	func mark(at: Vector3, foot: Vector2, selected: bool, ring_only: bool = false, up: Vector3 = Vector3.UP) -> void:
		var spot := Vector2(at.x, at.z)
		spots[spot] = ring_only
		leans[spot] = up
		if selected:
			chosen.append(spot)
		super.mark(at, foot, selected, ring_only, up)

	func clear() -> void:
		super.clear()
		spots.clear()
		chosen.clear()
		leans.clear()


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


## The marked spot near this ground point, or the origin when none is. The real batch must hold the same count.
func _near(marks: Marks, at: Vector2) -> Vector2:
	marks.refresh()
	for spot: Vector2 in marks.spots:
		if spot.distance_to(at) < 0.2:
			return spot
	return Vector2.INF


func _ringed(marks: Marks, at: Vector2) -> bool:
	return _near(marks, at) != Vector2.INF


## True when the farm's own batch (refreshed only by signals) shows what the pickups say.
func _agrees(marks: Marks, farm: Node) -> bool:
	marks.refresh()
	return farm._glints.rings.visible_instance_count == marks.spots.size()


# Everything below reads the farm's own batch and relies on the change signals to refresh it.
func _other_finds(world: World, farm: Node, marks: Marks, who: String) -> String:
	var signs: PickupGlint = farm._glints
	var slots: int = SurveyNails.COUNT + BottleView.Rules.HOURS.size() + SkipRound.View.Rules.COUNT + GnatView.TIPS.size()
	for spec: Dictionary in Forage.KINDS.values():
		slots += spec.spots
	if signs.rings.instance_count < slots or signs.sparks.instance_count < slots:
		return "The farm batch is smaller than everything that can be marked."
	var nails: SurveyNailsView = farm._nails
	var site := nails.sites[0]
	await world._stand(site)
	if _ringed(marks, site):
		return "A buried nail gave itself away without the finder."
	CoopWalkers.finders[who] = true
	nails.sample(site)
	var drawn := _ringed(marks, site)
	GameState.nails_changed.emit()
	var agreed := _agrees(marks, farm)
	CoopWalkers.finders.erase(who)
	if not drawn:
		return "Five lamps did not show a nail."
	if not agreed:
		return "The nail signal left the farm batch stale."
	await world._stand(Vector2(-49, 29))
	farm._bottles.reset()
	var mail: Vector3 = farm._bottles.bottles[0].position
	var bottle := Vector2(mail.x, mail.z)
	if not _ringed(marks, bottle):
		return "No sign under the unread bottle."
	var chart: Node = farm._hud.get_parent().find_child("BottleChart", true, false)
	chart.open()
	var open_ring := _ringed(marks, bottle)
	chart.dismiss()
	if chart.page.visible or open_ring or not _ringed(marks, bottle):
		return "The bottle chart open should hide the sign, and closing it bring it back."
	chart.waiting = true
	var waiting_ring := _ringed(marks, bottle)
	chart.waiting = false
	if waiting_ring:
		return "A bottle waiting on the host still had a sign."
	farm._bottles.day -= 1
	var stale := _ringed(marks, bottle)
	farm._bottles.day += 1
	if stale:
		return "Yesterday's bottle kept its sign after midnight."
	farm._glints.refresh()  # the batch as it stood, so only the signal can change it
	GameState.bottle_post = {"total": 1, "readers": {who: PackedInt32Array([12])}}
	GameState.bottles_changed.emit()
	if not _agrees(marks, farm):
		return "The signal did not refresh the farm batch."
	if _ringed(marks, bottle):
		return "The local reader's bottle stayed marked."
	var beach: Node3D = farm._skipping.beach
	var stone: Vector2 = beach.sites[0]
	await world._stand(stone)
	if not _ringed(marks, stone):
		return "The flat stone was not marked."
	farm._skipping.slot = 0
	var timed := _ringed(marks, stone)
	farm._skipping.slot = -1
	if timed:
		return "The timing bar was up and a stone still had a ring."
	farm._glints.refresh()  # the batch as it stood, so only the signal can change it
	GameState.skip_day = {"day": 4, "slots": {0: [who]}}
	GameState.skipping_changed.emit()
	if not _agrees(marks, farm):
		return "The signal did not refresh the farm batch."
	if _ringed(marks, stone):
		return "A pocketed stone still had a ring."
	var other: Vector2 = beach.sites[1]
	await world._stand(Vector2(92.0, -100.25))
	if not beach.target().has("throw"):
		return "Setup: the held stone should be ready to throw at the edge."
	if _ringed(marks, other):
		return "The key throws the held stone, so no beach stone should have a ring."
	GameState.skip_day = {}
	var fly: Vector2 = farm._gnats.spots[0]
	if _ringed(marks, fly):
		return "A gnat was marked without a jar."
	farm._glints.refresh()  # the batch as it stood, so only the signal can change it
	GameState.gnat_jars[who] = {"day": 4, "mask": 0, "seen": 0}
	GameState.gnats_changed.emit()
	if not _agrees(marks, farm):
		return "The signal did not refresh the farm batch."
	if not _ringed(marks, fly):
		return "The jar did not reveal a catchable gnat."
	farm._glints.refresh()  # the batch as it stood, so only the signal can change it
	GameState.gnat_jars[who].mask = 1
	GameState.gnats_changed.emit()
	var caught := _ringed(marks, fly)
	GameState.gnat_jars.erase(who)
	return "A caught gnat was still marked." if caught else ""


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
	if mine._glints.rings.visible_instance_count != 1:
		problem = "The open path did not reveal the cache."
	var open_state: Dictionary = GameState.walk_areas[MineCrawl.ID].duplicate(true)
	GameState.loot_walk_cache(MineCrawl.ID, "c0")
	if mine._glints.rings.visible_instance_count:
		problem = "The looted cache was still marked."
	var looted_state: Dictionary = GameState.walk_areas[MineCrawl.ID].duplicate(true)
	# A guest hears about the host's lever and loot through the sync, not by asking the scene.
	var sync: Node = (load("res://scripts/autoload/CoopSync.gd") as GDScript).new()
	sync.farm = GameState
	sync._has_farm = true
	var refused: String = sync._take({"walk_area": {"id": MineCrawl.ID, "state": open_state}})
	var back: int = mine._glints.rings.visible_instance_count
	refused += sync._take({"walk_area": {"id": MineCrawl.ID, "state": looted_state}})
	var gone: int = mine._glints.rings.visible_instance_count
	sync.free()
	if refused != "" or back != 1 or gone != 0:
		problem = "The guest's sign did not follow the host's cache. %s %d %d" % [refused, back, gone]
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


func test_door_opened_from_another_room_shows_its_cache() -> String:
	var world: World = World.new()
	var saved := world._saved()
	var area := WalkAreaScene.area_id
	var rooms := preload("res://tests/test_airing_cupboard.gd").new()
	GameState.walk_areas = {}
	var crawl := WalkArea.get_area(MineCrawl.ID)
	var levers := crawl.levers.duplicate(true)
	var door: Dictionary = crawl.door_in("d0")
	crawl.levers.clear()
	door["breaker"] = "far_room:b1"
	var mine := rooms._visit(MineCrawl.ID)
	var problem := ""
	if mine._glints.rings.visible_instance_count != 0:
		problem = "A door still waiting on a far breaker showed its cache."
	# The partner throws it in the other room, which never touches this room's own save.
	GameState.walk_areas["far_room"] = {"breakers": ["b1"]}
	mine.refresh()
	if mine._glints.rings.visible_instance_count != 1:
		problem += " The cache behind the linked door got no ring."
	mine.free()
	door.erase("breaker")
	crawl.levers.append_array(levers)
	WalkAreaScene.area_id = area
	world._put_back(saved)
	return problem


func test_powered_greens_get_a_ring_and_a_keyed_prompt() -> String:
	var held := SaveGame.snapshot()
	var why: String = await preload("res://tests/test_cupboard_lockers_look.gd").new()._check(ColonyRuin.UPPER_ID, _greens)
	SaveGame.restore(held)
	return why


func _greens(scene: WalkAreaScene) -> String:
	if scene._glints == null:
		return "Hydroponic plants need a batch of rings."
	var dark: int = scene._glints.rings.visible_instance_count
	scene.state.breakers.append("greenhouse")
	GameState.save_walk_area(ColonyRuin.UPPER_ID, scene.state)
	var plants: int = scene.area.nodes.size()
	if scene._glints.rings.visible_instance_count != dark + plants or scene._glints.rings.instance_count < dark + plants:
		return "Each powered plant needs a ring and a place in the batch (%d of %d)." % [scene._glints.rings.visible_instance_count, plants]
	var node: Dictionary = scene.area.nodes[0]
	scene.walker.position = scene.area.cell_to_world(node.cell)
	var pick: Dictionary = scene.nearest_target()
	if pick.get("pickup") != "deposit:" + node.id or not str(pick.get("hint")).begins_with("[%s] Pick" % Controls.prompt(&"interact")):
		return "The plant prompt must show the key and pick the plant ring. %s" % [pick]
	scene.state.node_taken_days[node.id] = floori(GameClock.elapsed_days)
	GameState.save_walk_area(ColonyRuin.UPPER_ID, scene.state)
	if scene._glints.rings.visible_instance_count != dark + plants - 1:
		return "A picked plant kept its ring."
	return ""
