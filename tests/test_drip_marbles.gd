extends RefCounted

const World := preload("res://tests/test_claim_world.gd")
const Farm := preload("res://scripts/autoload/GameState.gd")
const Mode := MinigameSettings.Mode
const ME := GameState.HOST_PLAYER_ID

static func answer(row: Dictionary) -> int:
	var picks := 1
	for i: int in row.bumps.size():
		if row.bumps[i] == 0:
			picks = (picks << 3) | i
			if picks >= 512:
				break
	return picks

func test_every_deal() -> String:
	for world: int in 40:
		for day: int in range(1, 21):
			for slot: int in DripMarbles.COUNT:
				for mode: int in Mode.values():
					var level := 1 if world % 2 else 25
					var row := MarbleRing.deal(world, day, slot, level, mode)
					if row != MarbleRing.deal(world, day, slot, level, mode) or row.rarity not in MugCall.TIERS:
						return "The deal changed."
					if row.bumps.size() != (8 if mode == Mode.SHARP else 6) or row.bumps.count(0) < 3:
						return "Not enough round drip marbles."
					if row.period != (6.0 if mode == Mode.RELAXED else 4.0) or row.blur != (0.7 if mode == Mode.RELAXED else 1.0):
						return "Wrong drip rhythm."
					if row.star >= 0 and row.bumps[row.star] != 0:
						return "The star can't fit."
					var picks := answer(row)
					if not MarbleRing.accepts(row, mode, 0 if mode == Mode.OFF else picks):
						return "No solution."
					var bump: int = row.bumps.find_custom(func(n: int) -> bool: return n > 0)
					for bad: int in [picks >> 3, picks | 1024, (picks & ~7) | bump, (picks & ~7) | ((picks >> 3) & 7)]:
						if MarbleRing.accepts(row, mode, bad):
							return "Accepted a short, long, lumpy or repeated roll."
	return ""

func test_places_and_prompts() -> String:
	var world := World.new()
	var saved := world._saved()
	var old := WalkAreaScene.area_id
	var arrival := WalkAreaScene.arrive_cell
	GameState.local_player_id = ME
	GameState.set_world_seed(384)
	GameState.marble_days = {}
	GameState.animals_met = {}
	var problem := ""
	for id: String in DripMarbles.AREAS:
		WalkAreaScene.area_id = id
		GameState.walk_areas[id] = {}
		var scene := (load(WalkAreaScene.SCENE_PATH) as PackedScene).instantiate() as WalkAreaScene
		GameState.get_tree().root.add_child(scene)
		problem = _places(scene)
		scene.free()
		if problem != "":
			break
	WalkAreaScene.area_id = old
	WalkAreaScene.arrive_cell = arrival
	world._put_back(saved)
	return problem

func _places(scene: WalkAreaScene) -> String:
	var area := scene.area
	var view := scene.marbles
	var pal := "player_2"
	CoopWalkers.pick_shown.emit(pal, area.id, DripMarbles.ID, "roll", Mode.STANDARD)
	scene._show_friend(pal, [view.position.x, 0.0, view.position.z, 0.0, 0.0], 0)
	var friend: WalkerModel = scene.friends[pal]
	var crouched: bool = friend.marble_turn.get("find", {}).get("at") == view.position
	CoopWalkers.pick_shown.emit(pal, area.id, DripMarbles.ID, "", Mode.STANDARD)
	if not crouched or not friend.marble_turn.is_empty():
		return "The friend's crouch missed its start or end."
	var sites: Dictionary = DripMarbles.SITES[view.slot]
	var seen := {}
	var shares := {}
	for day: int in range(1, 41):
		if day == 21 and area.id == MineCrawl.ID:
			GameState.walk_areas[area.id] = {"levers": ["l0"]}
			scene.refresh()
		GameClock.elapsed_days = GameClock.elapsed_at_hour(day, 12)
		scene.cave_meeting.layout()
		scene._on_deposit_day(day)
		var cell := view.cell
		if area.id == MineCrawl.ID and day < 21:
			if view.visible or cell != DripMarbles.NONE:
				return "A mine bowl showed before the door opened."
			continue
		if cell not in Meetings._open_cells(area, sites.keys(), scene.state) or cell == scene.cave_meeting.meeting.get("cell"):
			return "Blocked or reserved bowl in %s on day %d." % [area.id, day]
		if area.char_at(cell + sites[cell]) != WalkArea.WALL:
			return "No rock behind the drip."
		for spec: Dictionary in Meetings.CAVES.values() + Meetings.ROOMS.values():
			if spec.area == area.id and cell in spec.cells:
				return "Used a meeting spare."
		if area.id in Fishing.AREA_SPOT_CELLS and cell == Fishing.AREA_SPOT_CELLS[area.id][1]:
			return "Used the pool."
		if area.id == SingingCave.ID and (cell in SingingCave.STONES or (cell.x in SingingCave.DOOR_CELLS and cell.y >= 9)):
			return "Blocked the entrance or a listening stone."
		if not seen.has(cell):
			var problem := _art(scene)
			if problem != "":
				return "%s %s: %s" % [area.id, cell, problem]
			seen[cell] = true
		# Again for each meeting layout, whose own prompt may win the same floor.
		var layout := [cell, scene.cave_meeting.meeting.get("cell")]
		if not shares.has(layout):
			shares[layout] = _offered(scene)
			if shares[layout] < 10:
				return "%s %s: its prompt shows on only %d%% of the floor beside it." % [area.id, cell, shares[layout]]
		# Try both sides of the walking line, inside the capsule clearance.
		var offered := false
		for x: float in [-0.64, 0.0, 0.64]:
			for z: float in [-0.64, 0.0, 0.64]:
				scene.walker.position = area.cell_to_world(cell) + Vector3(x, 0, z)
				scene.marbles = null
				var before := scene.nearest_target()
				scene.marbles = view
				var after := scene.nearest_target()
				# A cave job shares the floor with the bowl: the nearer of the two takes the key.
				var job := CaveJobs.prompt_target(scene.cave_jobs)
				if not job.is_empty() and before.get("call") == job.call and scene._dist(view.position) <= scene._dist(job.at):
					before = {}
				if not before.is_empty() and (before.hint != after.get("hint") or before.get("call") != after.get("call")):
					return "Changed %s." % before.hint
				if before.is_empty() and str(after.get("hint", "")).contains("drip marbles") and after.has("call"):
					offered = true
		if not offered:
			return "No free approach in %s at %s on day %d." % [area.id, cell, day]
	return "" if seen.size() == sites.size() and seen.size() >= 3 else "Missing a site in " + area.id

# How much of the floor within reach of the bowl offers it, past every other prompt there.
func _offered(scene: WalkAreaScene) -> int:
	var view := scene.marbles
	var spots := 0
	var offered := 0
	for x: int in range(-20, 21):
		for z: int in range(-20, 21):
			var at := Vector3(view.position.x, 0, view.position.z) + Vector3(x, 0, z) * 0.14
			var here := scene.area.world_to_cell(at)
			var off := at - scene.area.cell_to_world(here)
			if scene.area.char_at(here) != WalkArea.FLOOR or maxf(absf(off.x), absf(off.z)) > 0.64 \
					or at.distance_to(Vector3(view.position.x, 0, view.position.z)) > WalkArea.REACH_M:
				continue
			scene.walker.position = at
			spots += 1
			offered += int(str(scene.nearest_target().get("hint", "")).contains("drip marbles"))
	return offered * 100 / maxi(spots, 1)

func _art(scene: WalkAreaScene) -> String:
	var view := scene.marbles
	var faces := 0
	for part: MeshInstance3D in view.get_children():
		faces += part.mesh.get_faces().size()
	if faces > 9000 or view.find_children("*", "Light3D", true, false).size() or view.find_children("*", "CollisionObject3D", true, false).size():
		return "Over budget, lit or solid."
	var bowl := view.get_node("Bowl") as MeshInstance3D
	var points := bowl.global_transform * bowl.mesh.get_faces()
	var bounds := AABB(points[0], Vector3.ZERO)
	for v: Vector3 in points:
		bounds = bounds.expand(v)
	if maxf(bounds.size.x, bounds.size.z) >= 1.1 or bounds.size.y >= 0.35:
		return "Bowl too large."
	var ground := scene._root.get_node("CrawlGround") as MeshInstance3D
	var rock := ground.global_transform * ground.mesh.get_faces()
	var seated := false
	for i: int in range(0, rock.size(), 3):
		var tri := AABB(rock[i], Vector3.ZERO).expand(rock[i + 1]).expand(rock[i + 2])
		if not tri.intersects(bounds.grow(0.02)):
			continue
		if tri.end.y > 0.001 or absf(tri.position.y - bounds.position.y) > 0.02 or absf(tri.end.y - bounds.position.y) > 0.02:
			return "The bowl meets drawn rock or misses the floor."
		seated = true
	if scene.area.id == SingingCave.ID:
		var room := scene._root.get_node("SingingCaveRoom")
		for part: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
			if part.mesh and (part.global_transform * part.get_aabb()).intersects(bounds):
				return "Touches " + str(part.name)
	return "" if seated else "No floor."

func test_saved_book() -> String:
	var farm := Farm.new()
	farm._set_up_farm(384)
	var day := GameClock.get_day_index()
	var book := {"day": day, "done": {ME: [0, 3]}}
	farm.marble_days = book
	var data := farm.farm_to_dict()
	var problem := ""
	if farm.farm_from_dict(data) != "" or farm.marble_days != book:
		problem = "Reload lost today's bowls."
	data.erase("marble_days")
	if farm.farm_from_dict(data) != "" or not farm.marble_days.is_empty():
		problem = "Old save did not start empty."
	for bad: Variant in [null, [], {"day": day, "done": {ME: [4]}}, {"day": day, "done": {ME: [0, 0]}}]:
		data.marble_days = bad
		if farm.farm_from_dict(data) != "" or not farm.marble_days.is_empty():
			problem = "A bad book must load empty."
	farm.guest_ids["key"] = "player_2"
	farm.marble_days = book.duplicate(true)
	farm.marble_days.done["player_2"] = [1]
	var signals: Array[bool] = []
	farm.marble_days_changed.connect(func() -> void: signals.append(true), CONNECT_ONE_SHOT)
	farm._forget_a_guest([ME])
	if signals.size() != 1 or farm.marble_days != book:
		problem = "Forgetting one guest changed the wrong bowls."
	farm.new_farm()
	if not farm.marble_days.is_empty():
		problem = "Kept bowls across farms."
	farm.free()
	return problem
