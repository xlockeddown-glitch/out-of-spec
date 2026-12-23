extends RefCounted
## Slice 517: small fixes, set four. The names in the glass house can be read.

const ClaimWorld: GDScript = preload("res://tests/test_claim_world.gd")
const CavePropsTest: GDScript = preload("res://tests/test_cave_props.gd")
const BedUiTest: GDScript = preload("res://tests/test_burrow_bed_ui.gd")
const SoilTest: GDScript = preload("res://tests/test_burrow_soil.gd")

const SCREEN_HIGH_PX: float = 1080.0
const LEAST_CAPITAL_PX: float = 12.0
const EDGE_M: float = 0.02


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
