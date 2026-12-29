extends RefCounted
## Far-site fittings. Measure the triangles the camera sees, including the
## nested post fittings, the low pitch on the decks and every local cap.

const EPS := 0.0002
const CRAWLS: Dictionary[String, Vector2i] = {
	LavaHub.ZONE: LavaCrawl.HUB_HATCH_CELL, MineDepth.ZONE: MineCrawl.HUB_HATCH_CELL,
	AquiferDepth.ZONE: AquiferCrawl.HUB_HATCH_CELL, IceDepth.ZONE: IceCrawl.HUB_HATCH_CELL,
	VallesDepth.ZONE: VallesCrawl.HUB_HATCH_CELL, OlympusDepth.ZONE: OlympusCrawl.HUB_HATCH_CELL,
	PolarDepth.ZONE: PolarCrawl.HUB_HATCH_CELL,
}
const DECKS: Array[String] = ["deimos_hub", "belt_hub", "moon_hub"]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _pieces(parent: Node) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	for piece: MeshInstance3D in parent.find_children("*", "MeshInstance3D", true, false):
		if piece.is_visible_in_tree() and piece.name != &"SupportArch":
			pieces.append(piece)
	return pieces


func _points(piece: MeshInstance3D) -> PackedVector3Array:
	return piece.global_transform * piece.mesh.get_faces()


func _bottom(piece: MeshInstance3D) -> float:
	var low := INF
	for p: Vector3 in _points(piece):
		low = minf(low, p.y)
	return low


func _counts(parent: Node, meshes: int, bodies: int, lights: int) -> String:
	if _pieces(parent).size() != meshes:
		return "%s has %d visible pieces, expected %d." % [parent.name, _pieces(parent).size(), meshes]
	if parent.find_children("*", "CollisionObject3D", true, false).size() != bodies \
			or parent.find_children("*", "CollisionShape3D", true, false).size() != bodies:
		return "%s changed the collision or click shapes." % parent.name
	if parent.find_children("*", "Light3D", true, false).size() != lights:
		return "%s changed the lights." % parent.name
	return ""


func _mesh_problem(piece: MeshInstance3D) -> String:
	var mesh := piece.mesh as ArrayMesh
	if mesh == null or mesh.get_surface_count() != 1:
		return "%s needs a single merged mesh." % piece.name
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if points.is_empty() or normals.size() != points.size() or faces.is_empty() or faces.size() % 3 != 0:
		return "Missing vertices, normals or triangles on %s." % piece.name
	for n: Vector3 in normals:
		if not n.is_finite() or absf(n.length() - 1.0) > 0.001:
			return "Bad normal on %s." % piece.name
	for i: int in range(0, faces.size(), 3):
		var a: int = faces[i]
		var b: int = faces[i + 1]
		var c: int = faces[i + 2]
		var outward := (points[c] - points[a]).cross(points[b] - points[a])
		if not outward.is_finite() or outward.dot(normals[a] + normals[b] + normals[c]) <= 0:
			return "%s has a reversed or empty face at %d." % [piece.name, i]
	return ""


func _twice(first: Node, second: Node) -> String:
	var pieces := _pieces(first)
	var again := _pieces(second)
	if pieces.size() != again.size() or pieces.is_empty():
		return "Different builds of %s." % first.name
	for i: int in pieces.size():
		var problem := _mesh_problem(pieces[i])
		if problem != "":
			return problem
		if pieces[i].mesh != again[i].mesh or _points(pieces[i]) != _points(again[i]):
			return "%s did not reuse the same mesh in the same place." % pieces[i].name
	return ""


func _triangles(parent: Node) -> int:
	var total := 0
	for piece: MeshInstance3D in _pieces(parent):
		total += piece.mesh.get_faces().size() / 3
	return total


func _camp(zone: String) -> CampProps:
	var camp := CampProps.new(zone)
	_root().add_child(camp)
	camp.show_open(true)
	return camp


func _board(zone: String, seed: int) -> Node3D:
	var board := LavaHubProps.board_node("FARM NOTICE BOARD" if zone == NoticeBoard.FARM else "NOTICE BOARD")
	var cell := LavaHub.BOARD_CELL
	match zone:
		MineDepth.ZONE:
			cell = MineDepth.SIGN_CELL
			MineLook.add_sign_trim(board)
		AquiferDepth.ZONE:
			cell = AquiferDepth.SIGN_CELL
			AquiferLook.add_sign_trim(board)
		IceDepth.ZONE:
			cell = IceDepth.SIGN_CELL
			IceLook.add_sign_trim(board)
		VallesDepth.ZONE:
			cell = VallesDepth.plan_for(seed)["sign"]
			VallesLook.add_sign_trim(board)
		OlympusDepth.ZONE:
			cell = OlympusDepth.plan_for(seed)["sign"]
			OlympusLook.add_sign_trim(board)
		PolarDepth.ZONE:
			cell = PolarDepth.plan_for(seed)["sign"]
			PolarLook.add_sign_trim(board)
	if zone == NoticeBoard.FARM:
		board.position = NoticeBoard.FARM_POSITION
	else:
		board.position = TunnelRock.at_in(ZoneDepth.grid_for(0, seed, 1, zone), cell)
	_root().add_child(board)
	return board


func test_shared_meshes_and_worst_room_budget() -> String:
	var first := _camp(LavaHub.ZONE)
	var second := _camp(LavaHub.ZONE)
	var problem := _twice(first, second)
	var budget := _triangles(first)
	first.show_open(false)
	if not _pieces(first).is_empty():
		problem = "The closed camp still shows its gear."
	first.free()
	second.free()
	var most := 0
	for zone: String in [NoticeBoard.FARM, LavaHub.ZONE, AquiferDepth.ZONE, IceDepth.ZONE, MineDepth.ZONE]:
		var a := _board(zone, 0)
		var b := _board(zone, 0)
		if problem == "":
			problem = _twice(a, b)
		most = maxi(most, _triangles(a))
		a.free()
		b.free()
	var hub := LavaHubProps.new()
	_root().add_child(hub)
	hub.show_placed([])
	var pad := hub.spot_node(LavaHub.spot_ids()[0]).get_node("BeaconSocket") as MeshInstance3D
	for id: String in LavaHub.spot_ids():
		var spot := hub.spot_node(id)
		budget += _triangles(spot)
		var socket := spot.get_node("BeaconSocket") as MeshInstance3D
		if problem == "" and socket.mesh != pad.mesh:
			problem = "The sockets do not share their casting."
	hub.free()
	if budget + most >= 40000:
		return "Camp, largest board and three sockets cost %d triangles." % (budget + most)
	return problem


## Measure both faces at a joint, even on a slope or a vertical board.
func _span(piece: MeshInstance3D, at: Vector3, axis: Vector3 = Vector3.UP) -> Vector2:
	var points := _points(piece)
	var span := Vector2(INF, -INF)
	for i: int in range(0, points.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(at + axis * 3, at - axis * 3,
				points[i], points[i + 1], points[i + 2])
		if hit is Vector3:
			var depth := (hit as Vector3).dot(axis)
			span.x = minf(span.x, depth)
			span.y = maxf(span.y, depth)
	return span


func _joined(base: MeshInstance3D, above: MeshInstance3D, at: Vector3) -> bool:
	var low := _span(base, at)
	var high := _span(above, at)
	return high.x <= low.y + EPS and high.y >= low.x - EPS


## The entire entrance, lift and hatch cells are reserved, even beyond the doors.
func _clear(grid: PackedStringArray, p: Vector3, doors: Array[Vector2i]) -> bool:
	return p.y >= -EPS and TunnelRock.holds_in(grid, p) and not ZoneTrails.cell_at(grid, p) in doors


func _camp_problem(camp: CampProps, zone: String, grid: PackedStringArray, doors: Array[Vector2i]) -> String:
	var spot := camp.get_node("CampSpot") as Node3D
	var problem := _counts(spot, 5, 1, 1)
	if problem != "":
		return problem
	var at := Camp.position(zone)
	var body := camp._tent_body
	var shape := body.get_child(0) as CollisionShape3D
	var half := (shape.shape as BoxShape3D).size * 0.5
	var tent := spot.get_node("Canvas") as MeshInstance3D
	var mat := spot.get_node("Groundsheet") as MeshInstance3D
	var stove := spot.get_node("Stove") as MeshInstance3D
	var plate := spot.get_node("Hotplate") as MeshInstance3D
	for piece: MeshInstance3D in _pieces(spot):
		if piece.name in [&"Groundsheet", &"Bedroll", &"Stove"] and absf(_bottom(piece)) > EPS:
			return "%s is off the floor in %s." % [piece.name, zone]
		for p: Vector3 in _points(piece):
			var d := p - at
			if not _clear(grid, p, doors):
				return "%s enters a doorway, wall or ground at %s." % [zone, p]
			if piece == stove or piece == plate:
				if Vector2(d.x + 1.25, d.z - 0.9).length() > 0.22 or d.y >= 1.0:
					return "Stove reaches the path at %s." % p
			elif piece.name == &"Bedroll":
				if absf(d.x - 1.25) > 0.25 or absf(d.z) > 0.8 or d.y >= 1.0:
					return "Bedding reaches the path at %s." % p
			else:
				var excess := shape.to_local(p).abs() - half
				if excess[excess.max_axis_index()] > EPS:
					return "Tent reaches past its solid at %s." % p
	if not _joined(mat, tent, at + Vector3(0.31, 0, 0.24)):
		return "The fly is off the groundsheet."
	if not _joined(stove, plate, at + Vector3(-1.22, 0, 0.91)):
		return "The hotplate is off the stove."
	for side: float in [-1.0, 1.0]:
		var rim := plate.global_position + Vector3.RIGHT * side * 0.17
		if _span(plate, rim).y <= _span(stove, rim).y + EPS:
			return "The glowing rim is hidden beside the kettle."
	return ""


## The cord and pencil share a mesh with the brass arm and the band.
func _pencil_problem(band: MeshInstance3D, boot: MeshInstance3D) -> String:
	var data := band.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var cord := PackedVector3Array()
	var low := INF
	var top := Vector3(0, -INF, 0)
	var tip := Vector3(0, INF, 0)
	for i: int in points.size():
		var p := points[i]
		if colors[i].is_equal_approx(FarCampArt.TWINE):
			cord.append(p)
			low = minf(low, p.y)
		elif p.y < -0.05:  # Below the band, only the pencil remains.
			if p.y > top.y:
				top = p
			if p.y < tip.y:
				tip = p
			var d := boot.to_local(band.to_global(p))
			if d.y <= EPS or Vector2(d.x, d.z).length() <= 0.139:
				return "Wind log pencil touches the floor or boot."
	if top.y - tip.y < 0.35 or Vector2(top.x - tip.x, top.z - tip.z).length() > EPS:
		return "Wind log pencil does not hang tip down."
	for p: Vector3 in cord:
		if p.y <= low + EPS and top.y >= low - EPS and top.distance_to(p) <= 0.003:
			return ""
	return "Wind log pencil is off the bottom of its cord."


func _board_problem(board: Node3D, zone: String, grid: PackedStringArray, doors: Array[Vector2i]) -> String:
	var trimmed: bool = zone != NoticeBoard.FARM and zone != LavaHub.ZONE
	var trims: int = (4 if zone == AquiferDepth.ZONE else 3) if trimmed else 0
	var problem := _counts(board, 14 + trims, 0, 0)
	if problem != "":
		return problem
	var at := board.global_position
	var roof := board.get_node("RainHood") as MeshInstance3D
	var panel := board.get_node("Pinboard") as MeshInstance3D
	if not _joined(panel, roof, at + Vector3(0.05, 0, 0.017)):
		return "Roof off its panel in %s." % zone
	for sheet_name: String in ["StarMap", "WindLog"]:
		var sheet := board.get_node(sheet_name) as MeshInstance3D
		var sample := sheet.global_position + Vector3(0.12, 0.15, 0)
		var felt := _span(panel, sample, Vector3.BACK)
		var paper := _span(sheet, sample, Vector3.BACK)
		if paper.x >= felt.y - EPS or paper.y <= felt.y + EPS:
			return "%s does not sit in the felt in %s." % [sheet_name, zone]
	for post: String in ["WestPost", "EastPost"]:
		var boot := board.get_node(post + "/Boot") as MeshInstance3D
		var upright := board.get_node(post) as MeshInstance3D
		if absf(_bottom(boot)) > EPS or not _joined(boot, upright, boot.global_position + Vector3.RIGHT * 0.04):
			return "Unseated %s in %s." % [post, zone]
		for i: int in range(1, 4):
			var band := upright.get_node("Ferrule" + str(i)) as MeshInstance3D
			if not _joined(upright, band, upright.global_position + Vector3.RIGHT * 0.04):
				return "Loose %s on %s in %s." % [band.name, post, zone]
			if post == "EastPost" and i == 2:
				problem = _pencil_problem(band, boot)
				if problem != "":
					return problem
	var caps := 0
	var seat := roof
	for piece: MeshInstance3D in _pieces(board):
		if trimmed and piece.material_override != null and _bottom(piece) > 1.7:
			if not _joined(seat, piece, at + Vector3(0.11, 0, 0.004)):
				return "Loose cap on %s." % zone
			seat = piece
			caps += 1
		for p: Vector3 in _points(piece):
			var d := (p - at).abs()
			if p.y < -EPS or (not grid.is_empty() and not _clear(grid, p, doors)):
				return "%s board outside the hall at %s." % [zone, p]
			if d.x > 1.07 + EPS or d.z > (0.18 + EPS if trimmed else 0.14 + EPS) or p.y > 2.0:
				return "%s board reaches past its mounts at %s." % [zone, p]
			if zone == LavaHub.ZONE and d.x > 0.97 + EPS:
				return "Lava board reaches past the solid at %s." % p
	if trimmed and caps != trims - 2:
		return "Missing cap in %s." % zone
	return ""


func test_cave_camps_and_boards_in_every_outline() -> String:
	for zone: String in Camp.CELLS:
		var camp := _camp(zone)
		var seen: Dictionary = {}
		for seed: int in 120:
			var plan := ZoneDepth.hub_variant(zone, seed)
			if seen.has(plan):
				continue
			seen[plan] = true
			var grid := ZoneDepth.grid_for(0, seed, 1, zone)
			var board := _board(zone, seed)
			var doors: Array[Vector2i] = [ZoneDepth.UP_CELL, ZoneDepth.START_CELL, ZoneDepth.HUB_LIFT_CELL,
					ZoneDepth.hub_hatch_cell_for(zone, seed), CRAWLS[zone]]
			var problem := _camp_problem(camp, zone, grid, doors)
			if problem == "":
				problem = _board_problem(board, zone, grid, doors)
			board.free()
			if problem != "":
				camp.free()
				return problem
		camp.free()
		if ZoneDepth.has_hub_plans(zone) and seen.size() != ZoneDepth.HUB_PLANS:
			return "Missed an outline in %s." % zone
	var farm := _board(NoticeBoard.FARM, 0)
	var result := _board_problem(farm, NoticeBoard.FARM, PackedStringArray(), [])
	farm.free()
	return result


func test_socket_fit_and_repeated_placement() -> String:
	var hub := LavaHubProps.new()
	_root().add_child(hub)
	var problem := _socket_problem(hub)
	hub.free()
	return problem


func _socket_problem(hub: LavaHubProps) -> String:
	hub.show_placed(LavaHub.spot_ids())
	for id: String in LavaHub.spot_ids():
		var spot := hub.spot_node(id)
		if spot.has_node("BeaconSocket") or spot.find_children("*", "Light3D", true, false).size() != 1:
			return "The placed beacon at %s lost its light or still shows its socket." % id
	hub.show_placed([])
	hub.show_placed([])
	for id: String in LavaHub.spot_ids():
		var spot := hub.spot_node(id)
		var problem := _counts(spot, 1, 0, 0)
		if problem != "":
			return problem
		var socket := spot.get_node("BeaconSocket") as MeshInstance3D
		problem = _mesh_problem(socket)
		if problem != "":
			return problem
		if absf(_bottom(socket)) > EPS:
			return "Loose socket at %s." % id
		var at := LavaHub.spot_position(id)
		for p: Vector3 in _points(socket):
			if p.y > 0.22 or Vector2(p.x - at.x, p.z - at.z).length() > 0.82 or not TunnelRock.holds_in(TunnelRock.MAP, p):
				return "%s socket reaches the path or wall at %s." % [id, p]
	return ""


func test_deck_camps_clear_every_other_click_box() -> String:
	for deck: String in DECKS:
		var hub := (load("res://scenes/%s.tscn" % deck) as PackedScene).instantiate() as Node3D
		_root().add_child(hub)
		var problem := _deck_problem(hub)
		hub.free()
		if problem != "":
			return "%s: %s" % [deck, problem]
	return ""


func _deck_problem(hub: Node3D) -> String:
	var camp := hub.get_node("Camp") as CampProps
	camp.show_open(true)
	var problem := _counts(camp, 5, 0, 1)
	if problem != "":
		return problem
	var spot := camp.get_node("CampSpot") as Node3D
	var own := hub.get_node("CampClick") as Clickable
	var checked := 0
	var checked_camp := false
	var points := PackedVector3Array()
	for piece: MeshInstance3D in _pieces(spot):
		if not (hub is DeimosHub and piece == spot.get_child(0)):
			for vertex: Vector3 in _points(piece):
				if vertex.y < -EPS or vertex.y >= 1.0:
					return "%s is under the deck or at head height." % piece.name
		points.append_array(_points(piece))
	for shape: CollisionShape3D in hub.find_children("*", "CollisionShape3D", true, false):
		if not shape.get_parent() is Clickable or not shape.shape is BoxShape3D:
			continue
		checked += 1
		var half := (shape.shape as BoxShape3D).size * 0.5
		var camp_box: bool = shape.get_parent() == own
		checked_camp = checked_camp or camp_box
		for p: Vector3 in points:
			var d := shape.to_local(p).abs()
			var inside: bool = d.x <= half.x and d.z <= half.z
			if inside != camp_box:
				return "Camp at %s is on the wrong side of %s." % [p, shape.get_parent().name]
	if checked < 5 or not checked_camp:
		return "Missing deck click targets."
	return ""
