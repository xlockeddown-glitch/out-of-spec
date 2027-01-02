extends RefCounted
## Slice 349: wayfinding. The errand hint gives the pad's distance and compass
## direction, the farm's landmarks carry floating name labels, and every road sign
## has a camera-facing copy of its board text.

const ORIGIN := Vector2(10.0, -4.0)
## The voxel dome and coffee truck these labels were set by, in their own voxels, as measured from the files
## before those went: the dome's top, and boxes that hold every corner the truck had.
const OLD_DOME_TOP: float = 38.0
const OLD_TRUCK: Array[AABB] = [
	AABB(Vector3(-9.0, 0.0, -22.0), Vector3(18.0, 14.0, 1.0)),  # nose
	AABB(Vector3(-10.0, 0.0, -21.0), Vector3(20.0, 22.0, 2.0)),  # windscreen
	AABB(Vector3(-11.0, 0.0, -19.0), Vector3(22.0, 26.0, 4.0)),  # cab
	AABB(Vector3(-9.0, 0.0, -17.0), Vector3(18.0, 29.0, 9.0)),  # cab roof
	AABB(Vector3(-9.0, 0.0, -18.0), Vector3(10.0, 39.0, 10.0)),  # hood
	AABB(Vector3(-11.0, 0.0, -15.0), Vector3(22.0, 14.0, 7.0)),  # sides of the cab
	AABB(Vector3(-11.0, 0.0, -8.0), Vector3(22.0, 30.0, 25.0)),  # sides
	AABB(Vector3(-10.0, 0.0, -8.0), Vector3(20.0, 30.0, 27.0)),  # roof
	AABB(Vector3(9.0, 0.0, -5.0), Vector3(6.0, 36.0, 21.0)),  # awning
	AABB(Vector3(-1.0, 0.0, 3.0), Vector3(4.0, 43.0, 9.0)),  # straw
	AABB(Vector3(-7.0, 0.0, -3.0), Vector3(14.0, 41.0, 13.0)),  # cup and glass
	AABB(Vector3(-9.0, 0.0, 10.0), Vector3(18.0, 36.0, 6.0)),  # crates
	AABB(Vector3(-9.0, 0.0, 15.0), Vector3(17.0, 34.0, 4.0)),  # rack
	AABB(Vector3(-11.0, 0.0, 16.0), Vector3(22.0, 29.0, 6.0)),  # tail
]

var _nodes: Array[Node] = []


func _cleanup() -> void:
	for node: Node in _nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()
	_nodes.clear()


func test_bearing_word_names_all_eight_directions() -> String:
	# x east, z south: north is -z.
	var want: Dictionary[String, Vector2] = {
		"N": Vector2(0.0, -10.0),
		"NE": Vector2(10.0, -10.0),
		"E": Vector2(10.0, 0.0),
		"SE": Vector2(10.0, 10.0),
		"S": Vector2(0.0, 10.0),
		"SW": Vector2(-10.0, 10.0),
		"W": Vector2(-10.0, 0.0),
		"NW": Vector2(-10.0, -10.0),
	}
	for word: String in want:
		var got: String = PlaceBearing.bearing_word(ORIGIN, ORIGIN + want[word])
		if got != word:
			return "%s from the start reads '%s', want '%s'" % [want[word], got, word]
	# Just inside a sector's edge still reads as that sector (22.5 degrees each side).
	if PlaceBearing.bearing_word(Vector2.ZERO, Vector2(3.0, -10.0)) != "N":
		return "17 degrees east of north should still read N"
	if PlaceBearing.bearing_word(Vector2.ZERO, Vector2(5.0, -10.0)) != "NE":
		return "27 degrees east of north should read NE"
	return ""


func test_bearing_word_is_empty_at_zero_distance() -> String:
	var got: String = PlaceBearing.bearing_word(ORIGIN, ORIGIN)
	return "" if got == "" else "The same point reads '%s', want ''" % got


func test_line_gives_name_distance_and_direction() -> String:
	# 3-4-5 times 6.6: 33 m up and to the right is north-east-ish (east 19.8, north 26.4 is NE).
	var got: String = PlaceBearing.line("Field cal pad", Vector2.ZERO, Vector2(23.3345, -23.3345))
	if got != "Field cal pad: 33 m NE":
		return "Got '%s', want 'Field cal pad: 33 m NE'" % got
	var south: String = PlaceBearing.line("Pad", Vector2(2.0, 2.0), Vector2(2.0, 9.4))
	if south != "Pad: 7 m S":
		return "Got '%s', want 'Pad: 7 m S'" % south
	var here: String = PlaceBearing.line("Pad", ORIGIN, ORIGIN)
	if here != "Pad: here":
		return "At the place itself got '%s', want 'Pad: here'" % here
	var close: String = PlaceBearing.line("Pad", ORIGIN, ORIGIN + Vector2(0.2, 0.0))
	if close != "Pad: here":
		return "0.2 m away got '%s', want 'Pad: here' (never '0 m')" % close
	return ""


func test_errand_line_only_on_the_way_out_with_show_the_way_off() -> String:
	GameSettings.set_show_the_way(true)
	if PlaceBearing.errand_line(GameState.TRACTOR_JOB_RUN, true, Vector2.ZERO, GameState.tractor_errand_at()) != "":
		return "The arrow gives the distance: the line should be away"
	GameSettings.set_show_the_way(false)
	var problem: String = _errand_line_problem()
	GameSettings.set_show_the_way(true)
	return problem


func _errand_line_problem() -> String:
	var gs: Node = GameState
	var from := Vector2.ZERO
	var pad: Vector2 = gs.tractor_errand_at()
	if pad != StationLayout.FIELD_CAL_PAD:
		return "The errand place is %s, want the field cal pad" % pad
	var want: String = "The pad is %d m away." % roundi(from.distance_to(pad))
	if want == "The pad is 0 m away.":
		return "The errand line reads '%s'" % want
	for job: int in range(gs.TRACTOR_JOB_WALK, gs.TRACTOR_JOB_DONE + 1):
		var shows: bool = job <= gs.TRACTOR_JOB_PICK_UP
		var got: String = PlaceBearing.errand_line(job, true, from, pad)
		if got != (want if shows else ""):
			return "Job step %d gives '%s', want '%s'" % [job, got, want if shows else ""]
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, false, from, pad) != "":
		return "A guest should get no errand line"
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, true, Vector2.INF, pad) != "":
		return "A player who is not on foot should get no errand line"
	if PlaceBearing.errand_line(gs.TRACTOR_JOB_RUN, true, from, Vector2.INF) != "":
		return "An unknown errand place should give no errand line"
	return ""


func test_errand_line_replaces_only_the_rover_distance_caption() -> String:
	var away: String = "%s 12 m away." % FarmWalkers.AWAY_PREFIX
	if away != "The rover is 12 m away.":
		return "The rover-distance caption changed: '%s'" % away
	var gs: Node = GameState
	for job: int in range(gs.TRACTOR_JOB_WALK, gs.TRACTOR_JOB_DONE):
		if not PlaceBearing.drops_caption(job, true, away):
			return "The rover distance should step aside at errand step %d" % job
	if PlaceBearing.drops_caption(gs.TRACTOR_JOB_DONE, true, away) or PlaceBearing.drops_caption(gs.TRACTOR_JOB_RUN, false, away):
		return "The rover distance should stay with no errand, and for a guest"
	if PlaceBearing.drops_caption(gs.TRACTOR_JOB_RUN, true, gs.TRACTOR_LOCK_TEXT) or not PlaceBearing.drops_caption(gs.TRACTOR_JOB_FIT, true, gs.TRACTOR_LOCK_TEXT):
		return "What the tractor lacks should be said until the part is in hand"
	return ""


func test_place_labels_name_every_landmark_plaza_and_the_dome_at_their_spots() -> String:
	var want: Dictionary[String, Vector2] = {
		"FIELD CAL PAD": StationLayout.FIELD_CAL_PAD,
		"BADLANDS": BiomeData.marker(&"badlands"),
		"LANDING GANTRY": Vector2(0.0, LandingDressing.GANTRY_Z_M),
		"BRAM'S STALL": StationLayout.site_at("bram_bay"),
		"RIVER PUMP": RiverPumpSite.HOUSE_AT,
		"DOME": PlaceLabels.DOME_AT + PlaceLabels.DOME_FRONT,
		"STATION SQUARE": Vector2(6.0, 32.0),
		"SCIENCE PLAZA": Vector2(-40.0, -60.0),
		"WORKS YARD": Vector2(6.0, -43.0),
		"MARKET SQUARE": Vector2(-14.0, 88.0),
		"EAST POST": Vector2(90.0, 28.0),
		StationProjects.word("title"): StationProjects.board_at(),
		"FOOTBRIDGE": Footbridge.MIDDLE,
	}
	# A plaza added to the layout data gets its name without a change here.
	for plaza: Dictionary in StationLayout.plazas():
		want[str(plaza["name"]).to_upper()] = StationLayout.point(plaza["at"])
	var entries: Array[Dictionary] = PlaceLabels.entries()
	if entries.size() != want.size():
		return "%d entries, want %d" % [entries.size(), want.size()]
	for entry: Dictionary in entries:
		var entry_name: String = entry["name"]
		if not want.has(entry_name):
			return "Unexpected label '%s'" % entry_name
		var at: Vector2 = entry["at"]
		if at == Vector2.INF or at.distance_to(want[entry_name]) > 0.01:
			return "%s is at %s, want %s" % [entry_name, at, want[entry_name]]
		want.erase(entry_name)
	if not want.is_empty():
		return "Missing labels: %s" % ", ".join(want.keys())
	# The gantry's label stands between its posts, and Bram's by the bay node at (16, -2).
	if absf(LandingDressing.GANTRY_X_M) < 1.0:
		return "The gantry's posts are not either side of x = 0"
	var bram: Vector2 = StationLayout.site_at("bram_bay")
	if bram.distance_to(Vector2(16.0, -2.0)) > 8.0:
		return "Bram's label at %s is not by his bay at (16, -2)" % bram
	return ""


func test_the_dome_label_sits_on_the_dome_in_the_farm_scene() -> String:
	var farm: Node = (load("res://scenes/main_farm.tscn") as PackedScene).instantiate()
	var airlock := farm.get_node("WorldView/WorldViewport/World/Airlock") as Node3D
	var lab := airlock.get_node("Lab") as Node3D
	var at: Vector3 = airlock.transform * lab.position
	var scale_m: float = float(lab.get(&"model_scale"))
	var path: String = str(lab.get(&"model_path"))
	farm.free()
	if Vector2(at.x, at.z).distance_to(PlaceLabels.DOME_AT) > 0.1:
		return "The dome stands at %s, its label at %s" % [at, PlaceLabels.DOME_AT]
	var file: String = "res://assets/voxels_cute/" + path.get_file()
	var model: Node = (load(file) as PackedScene).instantiate()
	var drawn_top: float = 0.0
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		drawn_top = maxf(drawn_top, ((node as MeshInstance3D).transform * (node as MeshInstance3D).mesh.get_aabb()).end.y * scale_m)
	model.free()
	for top: float in [drawn_top, OLD_DOME_TOP * scale_m]:
		# On the picture the name is on the glass, not above the top, where it hung under Bram's
		# feet behind the dome. It hangs before the dome's front, so its own height says nothing.
		var front: Vector2 = PlaceLabels.DOME_AT + PlaceLabels.DOME_FRONT
		var seen: float = _on_screen(Vector3(front.x, PlaceLabels.DOME_HEIGHT_M, front.y)).y
		var foot: float = _on_screen(Vector3(at.x, 0.0, at.z)).y
		var cap: float = _on_screen(Vector3(at.x, top, at.z)).y
		if top < 5.0 or seen > cap - 1.0 or seen < foot:
			return "%s goes from %.1f to %.1f m on the picture and its label sits at %.1f m, not on the dome" % [file, foot, cap, seen]
	return ""


## Where `at` lands on the farm camera's picture (m right, m up): IsoCamera is orthographic at a fixed angle.
func _on_screen(at: Vector3) -> Vector2:
	var camera := IsoCamera.new()
	var turned := Basis.from_euler(Vector3(deg_to_rad(camera.pitch_deg), deg_to_rad(camera.yaw_deg), 0.0))
	camera.free()
	return Vector2(at.dot(turned.x), at.dot(turned.y))


## The box a floating label's `text` fills on that picture, sized as VerbPrompt sizes it.
func _label_box(text: String, at: Vector3) -> Rect2:
	var camera := IsoCamera.new()
	var glyph_m: float = TunnelLook.LABEL_FONT_SIZE * TunnelLook.LABEL_PIXEL_SIZE * clampf(camera.ortho_size_m / LabelZoom.REF_ORTHO_M, 1.0, LabelZoom.MAX_SCALE)
	camera.free()
	var lines: PackedStringArray = text.split("\n")
	var longest: int = 0
	for line: String in lines:
		longest = maxi(longest, line.length())
	var size := Vector2(longest * 0.6, lines.size() * 1.2) * glyph_m
	return Rect2(_on_screen(at) - size * 0.5, size)


## The iced coffee truck's own shape is measured, parked at each plaza it stops at, and the boxes the voxel
## truck filled with it: the label was set to clear those.
func test_a_plaza_name_floats_clear_of_the_coffee_truck_parked_there() -> String:
	var none: Dictionary[Vector2i, int] = {}
	var model: Node = (load("res://assets/voxels_cute/" + CoffeeTruckView.TRUCK_MODEL.get_file()) as PackedScene).instantiate()
	var points: PackedVector3Array = []
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for i: int in mesh_node.mesh.get_surface_count():
			for corner: Vector3 in mesh_node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				points.append((mesh_node.transform * corner) * CoffeeTruckView.BODY_SCALE)
	model.free()
	if points.is_empty():
		return "The truck's model has no shape to measure"
	# Every voxel corner on each box, so none of the old truck's own corners is left out.
	for box: AABB in OLD_TRUCK:
		for x: int in range(int(box.position.x), int(box.end.x) + 1):
			for z: int in range(int(box.position.z), int(box.end.z) + 1):
				points.append(Vector3(x, box.end.y, z) * CoffeeTruckView.BODY_SCALE)
	var checked: int = 0
	for entry: Dictionary in PlaceLabels.entries():
		for stop: Dictionary in CoffeeTruck.stops():
			if str(stop["name"]).to_upper() != str(entry["name"]):
				continue
			checked += 1
			var at: Vector2 = entry["at"]
			var box: Rect2 = _label_box(entry["name"], Vector3(at.x, Terrain.height(at, none) + float(entry["height_m"]), at.y))
			var park: Vector2 = stop["at"]
			var stands := Transform3D(Basis(Vector3.UP, float(stop["yaw"]) + PI), Vector3(park.x, Terrain.height(park, none), park.y))
			var top: float = -INF
			for point: Vector3 in points:
				var seen: Vector2 = _on_screen(stands * point)
				if seen.x >= box.position.x and seen.x <= box.end.x:
					top = maxf(top, seen.y)
			if box.position.y < top:
				return "%s covers the parked truck by %.2f m" % [entry["name"], top - box.position.y]
	return "" if checked >= 5 else "Only %d plazas had the truck, want 5" % checked


## The box a sign's board fills on that picture.
func _board_box(foot: Vector3, yaw: float, post_m: float, board: Vector3) -> Rect2:
	var middle: Vector3 = foot + Vector3.UP * (post_m - board.y * 0.5 - 0.05)
	var out := Rect2(_on_screen(middle), Vector2.ZERO)
	for x: float in [-0.5, 0.5]:
		for y: float in [-0.5, 0.5]:
			out = out.expand(_on_screen(middle + Basis(Vector3.UP, yaw) * Vector3(board.x * x, board.y * y, 0.0)))
	return out


## A spot on the bare ground, `up_m` over it.
func _over(at: Vector2, up_m: float) -> Vector3:
	var none: Dictionary[Vector2i, int] = {}
	return Vector3(at.x, Terrain.height(at, none) + up_m, at.y)


## The boxes of every plaza sign, road sign and road sign's label on that picture, as [name, box].
## `drawn`: where they stand; else the layout's own spots, which the drawn ones start from.
func _sign_boxes(drawn: bool) -> Array[Array]:
	var out: Array[Array] = []
	for plaza: Dictionary in StationLayout.plazas():
		var at: Vector2 = DrawnPosts.plaza_sign(plaza) if drawn else StationPlazas.sign_at(plaza)
		var yaw: float = DrawnPosts.plaza_sign_yaw(plaza) if drawn else StationPlazas.sign_yaw(plaza)
		out.append(["the sign of %s" % plaza["name"], _board_box(_over(at, 0.0), yaw, StationPlazas.SIGN_POST_M, StationPlazas.BOARD_SIZE)])
	for entry: Dictionary in ExitSignposts.signs():
		var direction: Vector2 = entry["direction"]
		var at: Vector2 = DrawnPosts.exit_sign(entry) if drawn else entry["at"]
		out.append(["the road sign to %s" % entry["name"], _board_box(_over(at, 0.0), atan2(-direction.x, -direction.y), ExitSignposts.POST_HEIGHT_M, ExitSignposts.BOARD_SIZE)])
		out.append(["the road sign's label for %s" % entry["name"],
				_label_box(ExitSignposts.text_for(str(entry["name"]), entry["distance_m"]), _over(at, ExitSignposts.BILLBOARD_HEIGHT_M))])
	return out


## The first of `others` that a plaza's or the dome's name covers, or "".
func _covered(others: Array[Array]) -> String:
	var plazas: Array = StationLayout.plazas().map(func(plaza: Dictionary) -> String: return str(plaza["name"]).to_upper())
	var checked: int = 0
	for entry: Dictionary in PlaceLabels.entries():
		var mine: String = entry["name"]
		if mine != PlaceLabels.DOME_NAME and not mine in plazas:
			continue
		checked += 1
		var box: Rect2 = _label_box(mine, _over(entry["at"], entry["height_m"]))
		for other: Array in others:
			if other[0] != mine and box.intersects(other[1]):
				return "%s covers %s" % [mine, other[0]]
	return "" if checked == plazas.size() + 1 else "Only %d names were checked" % checked


func test_new_place_labels_cover_no_sign_and_no_other_label() -> String:
	var others: Array[Array] = _sign_boxes(true)
	others.append(["FARM NOTICE BOARD", _label_box("FARM NOTICE BOARD", NoticeBoard.FARM_POSITION + Vector3.UP * PlaceLabels.HEIGHT_M)])
	var names: Dictionary[String, bool] = {}
	for entry: Dictionary in PlaceLabels.entries():
		names[entry["name"]] = true
		others.append([entry["name"], _label_box(entry["name"], _over(entry["at"], entry["height_m"]))])
	if names.size() != PlaceLabels.entries().size():
		return "Two places share a name, so this can't tell their labels apart"
	return _covered(others)


## The layout's own sign spots stay in the open too: the drawn signs fall back to them.
func test_new_place_labels_keep_off_the_layouts_sign_spots() -> String:
	return _covered(_sign_boxes(false))


func test_place_labels_keep_clear_of_each_other() -> String:
	var entries: Array[Dictionary] = PlaceLabels.entries()
	for i: int in entries.size():
		for j: int in range(i + 1, entries.size()):
			var gap: float = (entries[i]["at"] as Vector2).distance_to(entries[j]["at"])
			if gap < 2.0:
				return "%s and %s are %.2f m apart, want 2 m or more" % [entries[i]["name"], entries[j]["name"], gap]
	return ""


func test_place_labels_build_billboards_above_the_ground() -> String:
	var node := PlaceLabels.new()
	_nodes.append(node)
	var none: Dictionary[Vector2i, int] = {}
	node.build(none)
	var entries: Array[Dictionary] = PlaceLabels.entries()
	var labels: Array[Label3D] = node.labels()
	var problem: String = ""
	if labels.size() != entries.size():
		problem = "%d labels built, want %d" % [labels.size(), entries.size()]
	for i: int in mini(labels.size(), entries.size()):
		var label: Label3D = labels[i]
		var at: Vector2 = entries[i]["at"]
		var want_y: float = Terrain.height(at, none) + float(entries[i]["height_m"])
		if problem != "":
			break
		if label.text != entries[i]["name"]:
			problem = "Label %d reads '%s', want '%s'" % [i, label.text, entries[i]["name"]]
		elif not label is ZoomLabel or label.billboard != BaseMaterial3D.BILLBOARD_ENABLED or not label.is_in_group(&"place_label"):
			problem = "%s is not the board's billboard label" % label.text
		elif label.position.distance_to(Vector3(at.x, want_y, at.y)) > 0.01:
			problem = "%s stands at %s, want %s" % [label.text, label.position, Vector3(at.x, want_y, at.y)]
		elif label.text == "LANDING GANTRY" and float(entries[i]["height_m"]) <= 5.0:
			problem = "The gantry's label does not clear its 5 m beams"
		elif float(entries[i]["height_m"]) < 2.4:
			problem = "%s floats at %.1f m, want about 2.5 m or more" % [label.text, float(entries[i]["height_m"])]
	_cleanup()
	return problem


func test_every_signpost_has_a_billboard_with_its_board_text() -> String:
	var posts := ExitSignposts.new()
	_nodes.append(posts)
	var none: Dictionary[Vector2i, int] = {}
	posts.build(none)
	var problem: String = ""
	if ExitSignposts.signs().is_empty():
		problem = "No signs to check"
	for entry: Dictionary in ExitSignposts.signs():
		var id: StringName = entry["id"]
		var board_text: Label3D = posts.get_node_or_null("Sign_%s/Board/Text" % id) as Label3D
		var billboard: Label3D = posts.get_node_or_null("Sign_%s/%s" % [id, ExitSignposts.BILLBOARD_NAME]) as Label3D
		if board_text == null:
			problem = "%s lost its board text node" % id
		elif billboard == null:
			problem = "%s has no billboard label" % id
		elif billboard.text != board_text.text or billboard.text != posts.text_of(id) or posts.billboard_text_of(id) != billboard.text:
			problem = "%s: the billboard reads '%s', the board '%s'" % [id, billboard.text, board_text.text]
		elif billboard.text != ExitSignposts.text_for(str(entry["name"]), entry["distance_m"]):
			problem = "%s: the billboard is not the SP 811 sign text" % id
		elif not billboard is ZoomLabel or billboard.billboard != BaseMaterial3D.BILLBOARD_ENABLED:
			problem = "%s: the billboard is not a camera-facing label" % id
		elif absf(billboard.position.y - 2.4) > 0.3 or billboard.position.y <= ExitSignposts.POST_HEIGHT_M:
			problem = "%s: the billboard sits at %.2f m, want about 2.4 m above the post's foot" % [id, billboard.position.y]
		else:
			var want: Color = ExitSignposts.BILLBOARD_LIT if posts.is_lit(id) else ExitSignposts.BILLBOARD_UNLIT
			if not billboard.modulate.is_equal_approx(want):
				problem = "%s: the billboard's colour does not follow lit = %s" % [id, posts.is_lit(id)]
		if problem != "":
			break
	_cleanup()
	return problem


func test_signpost_billboards_grey_until_the_destination_opens() -> String:
	var xp: int = GameState.lab_xp
	var kept: Array[Dictionary] = GameState.audit_log.duplicate()
	var posts := ExitSignposts.new()
	_nodes.append(posts)
	var none: Dictionary[Vector2i, int] = {}
	var problem: String = ""
	var seen_lit: bool = false
	var seen_dark: bool = false
	for level: int in [1, 99]:
		GameState.lab_xp = GameState.xp_for_level(level)
		GameState.audit_log.clear()
		if level == 99:
			for i: int in 60:
				GameState.audit_log.append({})
		posts.build(none)
		for entry: Dictionary in ExitSignposts.signs():
			var id: StringName = entry["id"]
			var billboard: Label3D = posts.get_node("Sign_%s/%s" % [id, ExitSignposts.BILLBOARD_NAME]) as Label3D
			var lit: bool = posts.is_lit(id)
			seen_lit = seen_lit or lit
			seen_dark = seen_dark or not lit
			if not billboard.modulate.is_equal_approx(ExitSignposts.BILLBOARD_LIT if lit else ExitSignposts.BILLBOARD_UNLIT):
				problem = "%s at level %d: lit is %s but the billboard's colour is %s" % [id, level, lit, billboard.modulate]
	GameState.lab_xp = xp
	GameState.audit_log.assign(kept)
	_cleanup()
	if problem == "" and not (seen_lit and seen_dark):
		problem = "Expected both lit and dark signs across level 1 and level 99 (lit %s, dark %s)" % [seen_lit, seen_dark]
	return problem
