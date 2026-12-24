extends RefCounted
## Slice 517: small fixes, set four. The names in the glass house can be read, a guest on
## Deimos sees what the host opens, and Fan Nine can be opened late.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const CavePropsTest: GDScript = preload("res://tests/test_cave_props.gd")
const BedUiTest: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const SoilTest: GDScript = preload("res://tests/test_burrow_soil.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")
const Q6: GDScript = preload("res://tests/test_pucker_q6.gd")
const Q6Coop: GDScript = preload("res://tests/test_pucker_q6_coop.gd")
const Net: GDScript = preload("res://tests/test_pucker_coop.gd")

const SCREEN_HIGH_PX: float = 1080.0
const LEAST_CAPITAL_PX: float = 12.0
const EDGE_M: float = 0.02
## A player's face is this high over the floor.
const FACE_M: float = 1.3
const HOST: String = "player_1"
const GUEST: String = "player_2"
## What a visit changes in GameState that no save holds.
const VISIT_FIELDS: Array[String] = ["local_player_id", "player_places", "bad_air_until", "maybe_holder", "hut_holder",
	"well_crew", "_on_deimos_deck", "_deimos_wiped"]

var _scene: Node = null


# --- The name tags in the glass house ----------------------------------------------------

func test_the_names_in_the_glass_house_can_be_read() -> String:
	var looks: CavePropsTest = CavePropsTest.new()
	var house: BedUiTest = BedUiTest.new()
	return await looks._with_props(func() -> String:
		var from: String = BurrowEndProps.folder
		for models: bool in [true, false]:
			BurrowEndProps.folder = from if models else CavePropsTest.NOWHERE
			var why: String = await house._in_the_house("beds", func(world: ClaimWorld, scene: WalkAreaScene) -> String:
				var porch := world._tree().get_first_node_in_group(BurrowEndRoom.GROUP).get_node("Porch") as BurrowEndProps
				return await _read_the_tags(world, scene) if porch.modelled() == models else "The porch is the wrong one.")
			BurrowEndProps.folder = from
			if why != "":
				return "%s its models: %s" % ["With" if models else "Without", why]
		return "")


func _read_the_tags(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var room := world._tree().get_first_node_in_group(BurrowEndRoom.GROUP) as BurrowEndRoom
	if room == null:
		return "The house has no room."
	var camera: IsoCamera = scene.camera
	var boards: Array[PackedVector2Array] = []
	var solid: Array[MeshInstance3D] = []
	for i: int in BurrowSoil.KINDS.size():
		var bay: Node3D = room.get_node("Bay%d" % (i + 1))
		var tag: Node3D = bay.get_node("Tag")
		var labels: Array[Node] = tag.find_children("*", "Label3D", true, false)
		if not tag.is_visible_in_tree() or labels.size() != 1:
			return "Bed %d is right and should show one name." % (i + 1)
		var label: Label3D = labels[0]
		var named: String = _one_line(Substrates.species_name(BurrowSoil.KINDS[i]))
		if _one_line(label.text) != named:
			return "Bed %d says '%s', not '%s'." % [i + 1, label.text, named]
		var board: MeshInstance3D = _widest(tag)
		var why: String = _one_tag(camera, bay, board, label)
		if why != "":
			return "Bed %d: %s" % [i + 1, why]
		var hull: PackedVector2Array = _hull(camera, board)
		for j: int in boards.size():
			if not Geometry2D.intersect_polygons(boards[j], hull).is_empty():
				return "The tags of beds %d and %d overlap on the screen." % [j + 1, i + 1]
		boards.append(hull)
		solid.append(board)
	var swapped: String = _names_follow_their_beds(room)
	if swapped != "":
		return swapped
	var hidden: String = _hidden_person(scene, solid)
	if hidden != "":
		return hidden
	for i: int in BurrowSoil.KINDS.size():
		for part: Node3D in room.get_node("Bay%d/Dug" % (i + 1)).get_children():
			if _is_behind(boards, camera, part.global_position):
				return "A tag hides the dug patch of bed %d." % (i + 1)

	for kind: String in BurrowSoil.KINDS:
		GameState.burrow_end_state["homes"][kind] = {"count": BurrowHomes.MAX_COUNT, "day": GameClock.get_day_index() - 1, "walk": -1.0}
	GameState.burrow_end_state["stage"] = "settled"
	GameState.burrow_end_changed.emit()
	await world._frames(3)
	for i: int in BurrowSoil.KINDS.size():
		var home: Node = room.get_node_or_null("Bay%d/Home" % (i + 1))
		if home == null:
			return "Nobody moved into bed %d." % (i + 1)
		var those: Array[Node] = home.find_children("Young*", "", false, false)
		if those.size() != BurrowHomes.MAX_COUNT:
			return "Bed %d has %d young." % [i + 1, those.size()]
		those.append(home.get_node("Door"))
		for one: Node3D in those:
			if _is_behind(boards, camera, one.global_position):
				return "A tag hides %s of bed %d." % [one.name, i + 1]

	# Home from the walk, each at her own door. Some sit right before the board, so depth counts here.
	for kind: String in BurrowSoil.KINDS:
		GameState.burrow_end_state["homes"][kind]["walk"] = GameClock.elapsed_days - 3.0
	GameState.burrow_end_changed.emit()
	await world._frames(3)
	for i: int in BurrowSoil.KINDS.size():
		var home: Node = room.get_node("Bay%d/Home" % (i + 1))
		var ends: Array[Node] = home.find_children("Young*", "", false, false)
		var doors: Array[Node] = home.find_children("Mouth*", "", false, false)
		if doors.size() != BurrowHomes.MAX_COUNT or not doors.all(func(door: Node3D) -> bool: return door.visible):
			return "The young of bed %d are not home yet." % (i + 1)
		for one: Node3D in ends + doors:
			if _is_covered(solid, camera, one.global_position):
				return "A tag hides %s of bed %d at the end of the walk." % [one.name, i + 1]

	GameState.burrow_end_state = SoilTest.new()._book("met")
	GameState.burrow_end_changed.emit()
	for i: int in BurrowSoil.KINDS.size():
		if (room.get_node("Bay%d/Tag" % (i + 1)) as Node3D).visible:
			return "Bed %d is not right yet and should show no name." % (i + 1)
	return ""


## A name as it reads, however its lines break.
func _one_line(text: String) -> String:
	return PlayerText.glue(text).replace("\n", " ")


## Takes one kind's bed away at a time: its name goes, and the other five stay.
func _names_follow_their_beds(room: BurrowEndRoom) -> String:
	var bays: Dictionary = GameState.burrow_end_state["bays"]
	for kind: String in BurrowSoil.KINDS:
		var bed: Variant = bays[kind]
		bays.erase(kind)
		GameState.burrow_end_changed.emit()
		var gone: Array[String] = []
		for i: int in BurrowSoil.KINDS.size():
			for label: Label3D in room.get_node("Bay%d/Tag" % (i + 1)).find_children("*", "Label3D", true, false):
				if not label.is_visible_in_tree():
					gone.append(_one_line(label.text))
		bays[kind] = bed
		GameState.burrow_end_changed.emit()
		if gone != [_one_line(Substrates.species_name(kind))]:
			return "Without the bed of '%s' these names go: %s." % [kind, gone]
	return ""


## Wherever a player can stand on the floor, the face shows over the tags. "" when it does.
func _hidden_person(scene: WalkAreaScene, boards: Array[MeshInstance3D]) -> String:
	var area: WalkArea = scene.area
	var half: float = WalkArea.CELL_M * 0.5
	for row: int in area.rows.size():
		for column: int in area.rows[row].length():
			var cell := Vector2i(column, row)
			if area.char_at(cell) != WalkArea.FLOOR:
				continue
			var middle: Vector3 = area.cell_to_world(cell)
			for x: float in [-half, -half * 0.5, 0.0, half * 0.5, half]:
				for z: float in [-half + Walker.RADIUS_M, 0.0, half - Walker.RADIUS_M]:
					if _is_covered(boards, scene.camera, middle + Vector3(x, FACE_M, z)):
						return "A tag hides the face of a player at %s." % (middle + Vector3(x, 0, z))
	return ""


## True when a board stands between `at` and the camera.
func _is_covered(boards: Array[MeshInstance3D], camera: IsoCamera, at: Vector3) -> bool:
	return boards.any(func(board: MeshInstance3D) -> bool:
		var back: Transform3D = board.global_transform.affine_inverse()
		return board.get_aabb().intersects_segment(back * at, back * (at + camera.global_basis.z * 30.0)) != null)


func _one_tag(camera: IsoCamera, bay: Node3D, board: MeshInstance3D, label: Label3D) -> String:
	var high: float = _capital_px(camera, label)
	if high < LEAST_CAPITAL_PX:
		return "a capital of '%s' is %.1f pixels high." % [label.text, high]
	var words: AABB = label.get_aabb()
	if words.size.x <= 0.0 or words.size.y <= 0.0:
		return "the name was not drawn."
	var face: AABB = board.get_aabb()
	var to_board: Transform3D = board.global_transform.affine_inverse() * label.global_transform
	var to_bay: Transform3D = bay.global_transform.affine_inverse() * board.global_transform
	var most: float = BurrowEndRoom.BAY_M * 0.5 - EDGE_M
	for corner: int in 8:
		var at: Vector3 = to_board * words.get_endpoint(corner)
		if at.x < face.position.x + EDGE_M or at.x > face.end.x - EDGE_M or at.y < face.position.y + EDGE_M or at.y > face.end.y - EDGE_M:
			return "'%s' runs off its board at %s." % [label.text, at]
		var edge: Vector3 = to_bay * face.get_endpoint(corner)
		if absf(edge.x) > most or absf(edge.z) > most:
			return "the board leaves its bay at %s." % edge
	return ""


## How high a capital H of `label` is on a screen 1080 pixels high.
func _capital_px(camera: IsoCamera, label: Label3D) -> float:
	var font: Font = label.font if label.font != null else ThemeDB.fallback_font
	var server: TextServer = TextServerManager.get_primary_interface()
	var rid: RID = font.get_rids()[0]
	var glyph: int = server.font_get_glyph_index(rid, label.font_size, "H".unicode_at(0), 0)
	var points: PackedVector3Array = server.font_get_glyph_contours(rid, label.font_size, glyph).get("points", PackedVector3Array())
	if points.is_empty():
		return 0.0
	var low: float = INF
	var top: float = -INF
	for point: Vector3 in points:
		low = minf(low, point.y)
		top = maxf(top, point.y)
	var upright: Vector3 = label.global_basis.y * (top - low) * label.pixel_size
	return absf(upright.dot(camera.global_basis.y)) * SCREEN_HIGH_PX / camera.ortho_size_m


func _widest(tag: Node3D) -> MeshInstance3D:
	var best: MeshInstance3D = null
	for part: MeshInstance3D in tag.find_children("*", "MeshInstance3D", true, false):
		if best == null or part.get_aabb().size.x > best.get_aabb().size.x:
			best = part
	return best


## Where `at` is on a screen 1080 pixels high, from its middle. The camera has no perspective.
func _on_screen(camera: IsoCamera, at: Vector3) -> Vector2:
	var away: Vector3 = at - camera.global_position
	return Vector2(away.dot(camera.global_basis.x), -away.dot(camera.global_basis.y)) * SCREEN_HIGH_PX / camera.ortho_size_m


func _hull(camera: IsoCamera, board: MeshInstance3D) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner: int in 8:
		points.append(_on_screen(camera, board.global_transform * board.get_aabb().get_endpoint(corner)))
	return Geometry2D.convex_hull(points)


func _is_behind(boards: Array[PackedVector2Array], camera: IsoCamera, at: Vector3) -> bool:
	return boards.any(func(hull: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(_on_screen(camera, at), hull))


# --- Deimos from a guest's side ----------------------------------------------------------

func test_a_guest_in_the_hub_sees_the_host_open_the_cache() -> String:
	return _as_guest(707070, _watch_the_cache)


func test_a_guest_in_the_deep_sees_the_hosts_crate_go() -> String:
	return _as_guest(818181, _watch_the_crates)


## Runs `check` with the props' models and again with none to be found, with a host's farm of its own, and this game's farm as the guest's copy.
func _as_guest(world_seed: int, check: Callable) -> String:
	var models: String = CaveProps.folder
	for whole: bool in [true, false]:
		CaveProps.folder = models if whole else CavePropsTest.NOWHERE
		var why: String = _one_visit(world_seed, check)
		CaveProps.folder = models
		if why != "":
			return "%s: %s" % ["With models" if whole else "Without models", why]
	return ""


func _one_visit(world_seed: int, check: Callable) -> String:
	var farm: Dictionary = bytes_to_var(var_to_bytes(SaveGame.snapshot()))
	var farm_open: bool = SaveGame.farm_open
	var open_path: String = SaveGame.open_path
	var open_scene: String = SaveGame.open_scene
	var clock: Array = [GameClock.elapsed_days, GameClock.seconds_per_day, GameClock.paused]
	var in_bed: Array[String] = CoopBeds.in_bed.duplicate()
	var was_guest: bool = FarmCommands.guest
	var visit: Dictionary = {}
	for field: String in VISIT_FIELDS:
		var value: Variant = GameState.get(field)
		visit[field] = value.duplicate(true) if value is Dictionary else value

	FarmCommands.guest = false
	GameClock.elapsed_days = 5.25
	var host: GameStateScript = GameStateScript.new()
	host.build_registry()
	host.lab_gates_kept = [DeimosDepth.DEEP_GATE]
	host.set_world_seed(world_seed)
	host.local_player_id = HOST
	for who: String in [HOST, GUEST]:
		host.player_places[who] = [Shuttle.DEIMOS, 0]
	# Kestrel's proof, for the cache's padlock.
	host.action_counts[HOST] = {"reached_deimos": {"count": 1, "xp": 0}}
	var present: Array[String] = [HOST]
	QuestEngine.update(host, present)
	GameState.local_player_id = GUEST
	var out: Variant = check.call(host)

	if _scene != null:
		_scene.get_parent().remove_child(_scene)
		_scene.free()
		_scene = null
	host.free()
	FarmCommands.guest = false
	GameState.local_player_id = visit["local_player_id"]
	var problem: String = SaveGame.restore(farm)
	for field: String in VISIT_FIELDS:
		GameState.set(field, visit[field])
	SaveGame.farm_open = farm_open
	SaveGame.open_path = open_path
	SaveGame.open_scene = open_scene
	GameClock.elapsed_days = clock[0]
	GameClock.seconds_per_day = clock[1]
	GameClock.paused = clock[2]
	CoopBeds.in_bed.assign(in_bed)
	FarmCommands.guest = was_guest
	if not out is String:
		return "The test stopped early."
	return out if out != "" or problem == "" else "The farm was not put back: %s" % problem


## The host's whole farm goes to the guest, as CoopSync sends it. `day` is the host's clock.
func _send(host: GameStateScript, day: float) -> String:
	var guests: float = GameClock.elapsed_days
	FarmCommands.guest = false
	GameClock.elapsed_days = day
	var bytes: PackedByteArray = FarmSync.capture(host)
	GameClock.elapsed_days = guests
	FarmCommands.guest = true
	return FarmSync.update(bytes)


## The host's own turn, on the host's own machine.
func _host_turn(turn: Callable) -> Variant:
	FarmCommands.guest = false
	var said: Variant = turn.call()
	FarmCommands.guest = true
	return said


func _open(path: String) -> Node:
	_scene = (load(path) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(_scene)
	return _scene


## `who` comes in anew: the host on the host's machine, anyone else as a guest.
func _come_in(who: String, path: String) -> Node:
	_scene.get_parent().remove_child(_scene)
	_scene.free()
	FarmCommands.guest = who != HOST
	GameState.local_player_id = who
	var place: Node = _open(path)
	FarmCommands.guest = true
	GameState.local_player_id = GUEST
	return place


func _watch_the_cache(host: GameStateScript) -> String:
	# Kestrel's quest is done with the day before's cache, so nothing but the cache changes today.
	host.open_cache(HOST)
	var present: Array[String] = [HOST]
	QuestEngine.update(host, present)
	var why: String = _send(host, 6.25)
	if why != "":
		return "The guest did not get the farm: %s" % why
	var hub: DeimosHub = _open(SceneSwitcher.DEIMOS_SCENE) as DeimosHub
	why = _cache_looks(hub, false)
	if why != "":
		return "Before: %s" % why
	_host_turn(func() -> String: return host.open_cache(HOST))
	if not host.deimos_cache_opened_today():
		return "The host could not open the cache."
	why = _cache_looks(hub, false)
	if why != "":
		return "Before the host's word came: %s" % why
	why = _send(host, 6.25)
	if why == "":
		why = _cache_looks(hub, true)
	if why != "":
		return "After the host opened it: %s" % why
	for who: String in [HOST, GUEST]:
		hub = _come_in(who, SceneSwitcher.DEIMOS_SCENE) as DeimosHub
		why = _cache_looks(hub, true)
		if why != "":
			return "%s, coming in late: %s" % [who, why]
		var inside := hub._cache_art.get_node(^"Inside") as Node3D if hub._cache_art != null else null
		if inside != null and not inside.visible:
			return "%s, coming in late, sees the model shut." % who
	why = _send(host, 7.25)
	if why == "":
		why = _cache_looks(hub, false)
	return "" if why == "" else "The next day: %s" % why


func _cache_looks(hub: DeimosHub, opened: bool) -> String:
	if (hub.get_node("CachePadlock") as Node3D).visible == opened or hub._cache_trim_lock.visible == opened:
		return "the padlock should be %s." % ["gone" if opened else "on"]
	if (hub.get_node("CacheOpened") as Node3D).visible != opened:
		return "the cache should look %s." % ["open" if opened else "shut"]
	var art: Node3D = hub._cache_art
	if (art != null) != (CaveProps.folder != CavePropsTest.NOWHERE):
		return "the cache's model is there: %s." % (art != null)
	if art != null and art.get_meta(CaveProps.WANTED) != float(opened):
		return "the cache's model should be %s." % ["open" if opened else "shut"]
	if ("opened today" in hub.cache_click.hint) != opened:
		return "the hint says '%s'." % hub.cache_click.hint
	return ""


func _watch_the_crates(host: GameStateScript) -> String:
	var day: int = GameClock.get_day_index()
	var now: float = GameClock.elapsed_days
	var why: String = host.enter_deimos_deep(HOST)
	if why != "":
		return "The host could not go down: %s" % why
	var id: String = ""
	for crate: Dictionary in DeimosDepth.layout(host.world_seed, day)["crates"]:
		if not crate["locked"]:
			id = crate["id"]
			break
	why = _send(host, now)
	if why != "":
		return "The guest did not get the farm: %s" % why
	var deep: DeimosDeep = _open(DeimosDeep.SCENE_PATH) as DeimosDeep
	if deep.crate_ids.size() < 2 or not id in deep.crate_ids:
		return "The guest's deck has crates %s, and the host's '%s'." % [deep.crate_ids, id]
	why = _crates_look(deep, "")
	if why != "":
		return "Before: %s" % why
	why = _host_turn(func() -> String: return host.open_deimos_crate(id, day, HOST))
	if why != "" or not id in host.deimos_crates_opened_today():
		return "The host could not open '%s': %s" % [id, why]
	why = _send(host, now)
	if why == "":
		why = _crates_look(deep, id)
	if why != "":
		return "After the host opened '%s': %s" % [id, why]
	for who: String in [HOST, GUEST]:
		why = _crates_look(_come_in(who, DeimosDeep.SCENE_PATH) as DeimosDeep, id)
		if why != "":
			return "%s, coming in late: %s" % [who, why]
	return ""


## Every crate is there and can be clicked, but not `gone`, and only a locked one shows a lock.
func _crates_look(deep: DeimosDeep, gone: String) -> String:
	for i: int in deep.crate_ids.size():
		var there: bool = deep.crate_ids[i] != gone
		var click: Clickable = deep.crate_clicks[i]
		if deep.crate_nodes[i].visible != there:
			return "crate '%s' should be %s." % [deep.crate_ids[i], "there" if there else "gone"]
		if click.visible != there or click.enabled != there or (click.collision_layer != 0) != there:
			return "a click on crate '%s' should %s." % [deep.crate_ids[i], "work" if there else "do nothing"]
		var art: Node = deep.crate_nodes[i].get_node_or_null(^"Art")
		if (art != null) != (CaveProps.folder != CavePropsTest.NOWHERE):
			return "crate '%s' has a model: %s." % [deep.crate_ids[i], art != null]
		var lock := (art if art != null else deep.crate_nodes[i]).get_node_or_null(^"Lock") as Node3D
		if (lock != null and lock.visible) != deep.crate_locked[i]:
			return "crate '%s' shows the wrong lock (locked %s)." % [deep.crate_ids[i], deep.crate_locked[i]]
	return ""


# --- Fan Nine, opened late ---------------------------------------------------------------

func test_fan_nine_waits_for_the_level_and_then_plays_through() -> String:
	var t: Q6 = Q6.new()
	return t._with(func() -> String: return _wait_for_the_level(t))


func test_fan_nine_opens_late_from_every_mark() -> String:
	var t: Q6 = Q6.new()
	return t._with(func() -> String:
		var rows: Array = [["log", {"probes": ["7"]}], ["door", {"fan_off": true}]]
		for mark: String in PuckerCase.ORDER.slice(PuckerCase.ORDER.find("q5")):
			rows.append([mark, {}])
		for row: Array in rows:
			GameClock.elapsed_days = GameClock.elapsed_at_hour(3, 7.0)
			var why: String = _open_late(t, row[0], row[1])
			if why != "":
				return "%s: %s" % [row, why]
		return "")


func test_fan_nine_opens_for_both_while_a_guest_is_in() -> String:
	var c: Q6Coop = Q6Coop.new()
	c._net = Net.new()
	return c._net._play(func(farm: GameStateScript, guest: Node) -> String: return _open_for_both(c, farm, guest))


## A farm at `mark` with One Drop at a Time done and the lab one level short.
func _too_low(t: Q6, mark: String, extra: Dictionary = {}) -> GameStateScript:
	var gs: GameStateScript = t._farm(33)
	var before: Array[String] = [Q6.UP, Q6.TEN, Q6.STONE, Q6.LAKE, Q6.DROP]
	t._done_before(gs, before)
	gs.pucker_state = {"mark": mark, "day": GameClock.get_day_index()}
	gs.pucker_state.merge(extra.duplicate(true), true)
	return gs


## The lab gets to level 34. The second look lets what else opened then settle.
func _level_up(gs: GameStateScript) -> void:
	gs.lab_xp = gs.xp_for_level(34)
	gs.update_quests()
	gs.update_quests()


func _points(gs: GameStateScript, who: String) -> int:
	return int((gs.quest_points.get(who, {}) as Dictionary).get(Q6.FAN, 0))


## Does what is left of the quest, whatever the mark. Returns the first refusal, or "".
func _finish(t: Q6, gs: GameStateScript) -> String:
	for i: int in 10:
		var job: String = ""
		var value: String = ""
		match gs.pucker_stage:
			"q5":
				job = "log"
				value = "9"
			"log":
				job = "probe"
				for id: String in PuckerCase.DRAINS:
					if value == "" and not id in gs.pucker_state.get("probes", []):
						value = id
			"drains":
				job = "door"
				value = "9"
			"door":
				job = "gate" if gs.pucker_state.get("fan_off", false) else "fan"
			_:
				return ""
		var why: String = t._do(gs, job, value)
		if why != "":
			return "%s '%s' was refused: %s" % [job, value, why]
	return "Fan Nine never ends: %s." % gs.pucker_state


## Looks again, then saves and loads: nothing is paid twice.
func _pays_no_more(t: Q6, gs: GameStateScript) -> String:
	var xp: int = gs.lab_xp
	gs.update_quests()
	var loaded: GameStateScript = t._farm()
	var why: String = loaded.farm_from_dict(t._save(gs))
	if why != "":
		return "The save did not load: %s" % why
	loaded.update_quests_on_load()
	loaded.update_quests()
	for farm: GameStateScript in [gs, loaded]:
		if _points(farm, Q6.ME) != 1 or farm.lab_xp != xp or int(t._entry(farm, Q6.FAN).get("done", -1)) < 0:
			return "Paid again or lost: %d points, %d lab XP more." % [_points(farm, Q6.ME), farm.lab_xp - xp]
	return ""


func _wait_for_the_level(t: Q6) -> String:
	var gs: GameStateScript = _too_low(t, "q5")
	gs.update_quests()
	if gs.quest_state.has(Q6.FAN):
		return "Fan Nine opened at lab level 33."
	var kept: Dictionary = t._save(gs)
	var now: float = GameClock.elapsed_days
	for row: Array in [["log", "9"], ["probe", "4"], ["door", "9"], ["fan", ""], ["gate", ""]]:
		var got: String = t._do(gs, row[0], row[1])
		if got != PuckerCase.line("not_asked"):
			return "%s before the quest was answered '%s'." % [row, got]
		if t._save(gs) != kept or GameClock.elapsed_days != now:
			return "%s was refused and changed something." % [row]
	_level_up(gs)
	var entry: Dictionary = t._entry(gs, Q6.FAN)
	if entry.is_empty() or int(entry["done"]) >= 0 or not entry["steps_done"].is_empty():
		return "At level 34 Fan Nine should open with nothing done: %s." % entry
	var xp: int = gs.lab_xp
	var why: String = _finish(t, gs)
	if why != "":
		return why
	if int(entry["done"]) < 0 or _points(gs, Q6.ME) != 1 or gs.lab_xp - xp != 130:
		return "Want 130 lab XP and 1 point, got %d and %d: %s." % [gs.lab_xp - xp, _points(gs, Q6.ME), entry]
	return _pays_no_more(t, gs)


func _open_late(t: Q6, mark: String, extra: Dictionary) -> String:
	var gs: GameStateScript = t._farm(33)
	var why: String = gs.farm_from_dict(t._save(_too_low(t, mark, extra)))
	if why != "":
		return "the save did not load: %s" % why
	gs.update_quests_on_load()
	if gs.quest_state.has(Q6.FAN):
		return "Fan Nine opened at lab level 33."
	_level_up(gs)
	var entry: Dictionary = t._entry(gs, Q6.FAN)
	if entry.is_empty():
		return "Fan Nine did not open at level 34."
	var at: int = PuckerCase.ORDER.find(mark)
	var ticked: Array = Q6.STEPS.filter(func(step: String) -> bool: return PuckerCase.ORDER.find(step) <= at)
	if entry["steps_done"] != ticked:
		return "opened with %s done, not %s." % [entry["steps_done"], ticked]
	var all_done: bool = ticked.size() == Q6.STEPS.size()
	if (int(entry["done"]) >= 0) != all_done:
		return "done should be %s: %s." % [all_done, entry]
	# Counted from the level's own XP, so what the opening pays is seen too.
	var paid: int = gs.lab_xp - gs.xp_for_level(34)
	if paid != (130 if all_done else 0):
		return "opening it paid %d lab XP." % paid
	var xp: int = gs.lab_xp
	why = _finish(t, gs)
	if why != "":
		return why
	if int(entry["done"]) < 0 or _points(gs, Q6.ME) != 1:
		return "it was not finished and paid: %s, %d points." % [entry, _points(gs, Q6.ME)]
	if gs.lab_xp - xp != (0 if all_done else 130):
		return "playing the rest gave %d lab XP." % (gs.lab_xp - xp)
	return _pays_no_more(t, gs)


func _open_for_both(c: Q6Coop, farm: GameStateScript, guest: Node) -> String:
	var copy: GameStateScript = guest.commands.state
	var chair: Vector2 = PuckerCase.ODILE_AT
	for id: String in Q6Coop.DONE_BEFORE:
		farm.quest_state[id] = {"accepted": 1, "steps_done": [], "base": {}, "shown": {}, "players": [farm.local_player_id], "done": 1}
	farm.pucker_state = {"mark": "q5", "day": GameClock.get_day_index()}
	farm.lab_xp = farm.xp_for_level(33)
	FarmCommands.guest = false
	farm.update_quests()
	var why: String = c._agree(farm, copy, "q5")
	if why != "":
		return why
	if farm.quest_state.has(Q6.FAN) or copy.quest_state.has(Q6.FAN):
		return "Fan Nine opened at lab level 33."
	var got: String = c._guest_does(guest, chair, "log", "9")
	if got != PuckerCase.line("not_asked"):
		return "Before the quest the guest was answered '%s'." % got

	FarmCommands.guest = false
	_level_up(farm)
	why = c._agree(farm, copy, "q5")
	if why != "":
		return why
	if not farm.quest_state.has(Q6.FAN) or not copy.quest_state.has(Q6.FAN):
		return "At level 34 Fan Nine should be open for both."
	var xp: int = farm.lab_xp
	# Who, where, the job, its value and the mark after it.
	for row: Array in [
		["guest", chair, "log", "9", "log"],
		["guest", c._pipe("4"), "probe", "4", "log"],
		["host", c._pipe("7"), "probe", "7", "log"],
		["guest", c._pipe("9"), "probe", "9", "drains"],
		["guest", chair, "door", "9", "door"],
		["host", c._door(), "fan", "", "door"],
		["guest", c._door(), "gate", "", "q6"],
	]:
		got = c._guest_does(guest, row[1], row[2], row[3]) if row[0] == "guest" else c._host_does(farm, row[1], row[2], row[3])
		why = c._agree(farm, copy, row[4]) if got == "" else "refused: %s" % got
		if why != "":
			return "The %s's %s '%s': %s" % [row[0], row[2], row[3], why]

	for time: String in ["At the end", "After another look"]:
		if int(farm.quest_state[Q6.FAN]["done"]) < 0 or farm.lab_xp - xp != 130:
			return "%s Fan Nine should be done for 130 lab XP, got %d." % [time, farm.lab_xp - xp]
		for who: String in [farm.local_player_id, copy.local_player_id]:
			for side: GameStateScript in [farm, copy]:
				if _points(side, who) != 1:
					return "%s %s has %d quest points on the %s's side, not 1." % [time, who, _points(side, who), "host" if side == farm else "guest"]
		FarmCommands.guest = false
		farm.update_quests()
		why = c._agree(farm, copy, "q6")
		if why != "":
			return why
	return ""
