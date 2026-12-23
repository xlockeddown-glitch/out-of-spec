extends RefCounted
## Slice 517: small fixes, set four. The names in the glass house can be read, and a guest on
## Deimos sees what the host opens.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const CavePropsTest: GDScript = preload("res://tests/test_cave_props.gd")
const BedUiTest: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const SoilTest: GDScript = preload("res://tests/test_burrow_soil.gd")
const Look: GDScript = preload("res://tests/helpers/look.gd")
const GameStateScript: GDScript = preload("res://scripts/autoload/GameState.gd")

const SCREEN_HIGH_PX: float = 1080.0
const LEAST_CAPITAL_PX: float = 12.0
const EDGE_M: float = 0.02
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
	for cute: int in [1, 0]:
		var why: String = await looks._with_look(cute, func() -> String:
			return await house._in_the_house("beds", _read_the_tags))
		if why != "":
			return "%s look: %s" % ["Cute" if cute == 1 else "Plain", why]
	return ""


func _read_the_tags(world: ClaimWorld, scene: WalkAreaScene) -> String:
	var room := world._tree().get_first_node_in_group(BurrowEndRoom.GROUP) as BurrowEndRoom
	if room == null:
		return "The house has no room."
	var camera: IsoCamera = scene.camera
	var boards: Array[PackedVector2Array] = []
	for i: int in BurrowSoil.KINDS.size():
		var bay: Node3D = room.get_node("Bay%d" % (i + 1))
		var tag: Node3D = bay.get_node("Tag")
		var labels: Array[Node] = tag.find_children("*", "Label3D", true, false)
		if not tag.is_visible_in_tree() or labels.size() != 1:
			return "Bed %d is right and should show one name." % (i + 1)
		var label: Label3D = labels[0]
		var board: MeshInstance3D = _widest(tag)
		var why: String = _one_tag(camera, bay, board, label)
		if why != "":
			return "Bed %d: %s" % [i + 1, why]
		var hull: PackedVector2Array = _hull(camera, board)
		for j: int in boards.size():
			if not Geometry2D.intersect_polygons(boards[j], hull).is_empty():
				return "The tags of beds %d and %d overlap on the screen." % [j + 1, i + 1]
		boards.append(hull)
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

	GameState.burrow_end_state = SoilTest.new()._book("met")
	GameState.burrow_end_changed.emit()
	for i: int in BurrowSoil.KINDS.size():
		if (room.get_node("Bay%d/Tag" % (i + 1)) as Node3D).visible:
			return "Bed %d is not right yet and should show no name." % (i + 1)
	return ""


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


## Runs `check` in both looks with a host's farm of its own, and this game's farm as the guest's copy.
func _as_guest(world_seed: int, check: Callable) -> String:
	for cute: bool in [true, false]:
		var why: Variant = Look.with_look(cute, func() -> String: return _one_visit(world_seed, check))
		if why != "":
			return "%s look: %s" % ["Cute" if cute else "Plain", why]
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
	why = _send(host, 7.25)
	if why == "":
		why = _cache_looks(hub, false)
	return "" if why == "" else "The next day: %s" % why


func _cache_looks(hub: DeimosHub, opened: bool) -> String:
	if (hub.get_node("CachePadlock") as Node3D).visible == opened or hub._cache_trim_lock.visible == opened:
		return "the padlock should be %s." % ["gone" if opened else "on"]
	if (hub.get_node("CacheOpened") as Node3D).visible != opened:
		return "the cache should look %s." % ["open" if opened else "shut"]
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
	return "" if why == "" else "After the host opened '%s': %s" % [id, why]


## Every crate is there and can be clicked, but not `gone`.
func _crates_look(deep: DeimosDeep, gone: String) -> String:
	for i: int in deep.crate_ids.size():
		var there: bool = deep.crate_ids[i] != gone
		var click: Clickable = deep.crate_clicks[i]
		if deep.crate_nodes[i].visible != there:
			return "crate '%s' should be %s." % [deep.crate_ids[i], "there" if there else "gone"]
		if click.visible != there or click.enabled != there or (click.collision_layer != 0) != there:
			return "a click on crate '%s' should %s." % [deep.crate_ids[i], "work" if there else "do nothing"]
	return ""
