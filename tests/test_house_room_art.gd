extends RefCounted
## Measure the installed art, including the sides that come out in the close view.

const Visit := preload("res://tests/test_dome_walk.gd")
const CELL: float = HouseWing.CELL_M
const TALL: float = HouseWing.STOREY_M
const EPS: float = 0.0001


class Drawing extends RefCounted:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var glow := PackedVector3Array()
	var faces := PackedVector3Array()

	func add(part: MeshInstance3D, again: MeshInstance3D) -> String:
		if part == null or not part.is_visible_in_tree():
			return "Missing or hidden mesh."
		var mesh := part.mesh
		if not mesh is ArrayMesh or mesh.get_surface_count() == 0 or again == null or again.mesh != mesh:
			return "%s needs a shared, nonempty mesh." % part.name
		var used: Array[Material] = []
		for surface: int in mesh.get_surface_count():
			var paint := part.get_active_material(surface) as StandardMaterial3D
			if paint == null or used.has(paint) or again.get_active_material(surface) != paint:
				return "%s repeats a material or lost it on the second visit." % part.name
			used.append(paint)
			var data: Array = mesh.surface_get_arrays(surface)
			if data[Mesh.ARRAY_NORMAL] == null or data[Mesh.ARRAY_INDEX] == null or data[Mesh.ARRAY_COLOR] == null:
				return "Incomplete surface on %s." % part.name
			var local: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			if local.is_empty() or normals.size() != local.size() or indices.is_empty() or indices.size() % 3 != 0:
				return "Missing faces or normals on %s." % part.name
			var points: PackedVector3Array = part.global_transform * local
			for i: int in points.size():
				if not points[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length() - 1.0) > 0.001:
					return "Bad vertex or normal on %s at %s." % [part.name, points[i]]
			vertices.append_array(points)
			colors.append_array(data[Mesh.ARRAY_COLOR] as PackedColorArray)
			for index: int in indices:
				faces.append(points[index])
			if paint.emission_enabled or paint.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
				glow.append_array(points)
		return ""


func test_rooms_at_every_size_and_both_stair_landings() -> String:
	var saved: Dictionary = GameState.house_state
	var problem := ""
	for tier: int in House.TIER_PRICES.size():
		GameState.house_state = House.default_state()
		GameState.house_state["tier"] = tier
		if tier == 3:
			var bought: Dictionary = {}
			for id: String in House.BOUGHT_ROOMS:
				bought[id] = {"by": GameState.local_player_id, "day": 1}
			GameState.house_state["rooms"] = bought
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.own_world_3d = true
		(Engine.get_main_loop() as SceneTree).root.add_child(viewport)
		var wing := HouseWing.new()
		var again := HouseWing.new()
		viewport.add_child(wing)
		viewport.add_child(again)
		problem = _wing(wing, again, tier)
		viewport.free()
		if problem != "":
			problem = "Tier %d, %s" % [tier, problem]
			break
	GameState.house_state = saved
	return problem


func _wing(wing: HouseWing, again: HouseWing, tier: int) -> String:
	var rooms := wing._rooms_root
	if not wing.has_node("Ghost") or not wing.has_node("Tag") or not wing.has_node("HouseDoor/Title"):
		return "Missing door sign, ghost or tag."
	var floors := House.floors(GameState.house_state)
	var light_count := 0
	for child: Node3D in rooms.get_children():
		if not child.has_meta(&"floor") or not floors.has(child.get_meta(&"floor")):
			return "No floor for %s." % child.name
	for number: int in floors:
		var id := House.bought_room(number)
		light_count += 4 if id == "cellar" else 6 if id == "long_room" else 2
		var key := "Floor%d" % number if id.is_empty() else "Room_" + id
		var root := rooms.get_node_or_null(key) as Node3D
		if root == null or root.get_meta(&"floor") != number or root.has_meta(&"outside"):
			return "Missing or misplaced " + key
		var close := root.get_node_or_null("Close") as Node3D
		if id.is_empty() and (close == null or close.visible or not close.has_node("Sides")):
			return "%s needs hidden sides." % key
		wing.view_floor(number)
		wing.refresh()
		if rooms.get_node(key) != root or not root.is_visible_in_tree() or (close != null and not close.is_visible_in_tree()):
			return "Opening or refreshing changed " + key
		for child: Node3D in rooms.get_children():
			if child.visible != (child.get_meta(&"floor") == number and not child.has_meta(&"outside")):
				return "%s has the wrong visibility on %s." % [child.name, key]
		var size: Dictionary = floors[number]
		var cells := Vector2i(int(size["w"]), int(size["h"]))
		var problem := _room(wing, again, root, number, id, cells)
		if problem != "":
			return key + " " + problem
		wing.restore_camera()
		if root.visible != id.is_empty() or (close != null and close.visible):
			return "Wrong dome view for " + key
	if rooms.find_children("*", "Light3D", true, false).size() != light_count:
		return "Unexpected light outside the room shells."
	return _outside(wing, again, tier)


func _room(wing: HouseWing, again: HouseWing, root: Node3D, number: int, id: String, cells: Vector2i) -> String:
	var origin := wing.to_global(HouseWing._floor_at(number))
	var art := Drawing.new()
	var parts := root.find_children("*", "GeometryInstance3D", true, false)
	if parts.size() != (2 if id.is_empty() else 1):
		return "needs one shell and separate sides only for the close view."
	for part: Node in parts:
		var other := again.get_node_or_null(wing.get_path_to(part)) as MeshInstance3D
		var error := art.add(part as MeshInstance3D, other)
		if error != "":
			return error
	if art.faces.size() >= 3 * 12000:
		return "costs %d triangles." % (art.faces.size() / 3)
	var lamps: Array[Vector3] = []
	var problem := _lights(root, origin, number, id, Vector2(cells) * CELL, lamps)
	if problem != "":
		return problem
	var lit: Dictionary[Vector3, bool] = {}
	for p: Vector3 in art.glow:
		var found := false
		for lamp: Vector3 in lamps:
			if p.distance_to(lamp) <= 0.25:
				lit[lamp] = true
				found = true
				break
		if not found:
			return "has a glow away from its light at %s." % p
	if lit.size() != lamps.size():
		return "is missing a lamp's glow."
	if id == "sun_room" and not _clear_panes(parts[0] as MeshInstance3D):
		return "needs see-through panes and nothing else see-through."
	var rail := 0.442 if id == "sun_room" else 0.84 if id == "long_room" or number == 2 else -1.0
	return _surfaces(art, origin, cells, lamps, rail)


## Only the glossy panes let the sky show; the frame and floor stay solid.
func _clear_panes(shell: MeshInstance3D) -> bool:
	var clear := 0
	for i: int in shell.mesh.get_surface_count():
		var paint := shell.get_active_material(i) as StandardMaterial3D
		var pane := shell.mesh.surface_get_material(i) == RoundKit._material(RoundKit.GLASS)
		if pane != (paint.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA):
			return false
		clear += int(pane)
	return clear == 1


func _matches(node: Node, at: Vector3, energy: float, reach: float, tint: Color) -> bool:
	var light := node as OmniLight3D
	return light != null and light.is_visible_in_tree() and light.global_position.distance_to(at) < EPS \
		and is_equal_approx(light.light_energy, energy) and is_equal_approx(light.omni_range, reach) \
		and light.light_color.is_equal_approx(tint)


func _lights(root: Node3D, origin: Vector3, number: int, id: String, size: Vector2, lamps: Array[Vector3]) -> String:
	var lights := root.find_children("*", "Light3D", true, false)
	var front := origin + Vector3(size.x * 0.5, TALL * 0.7, size.y + 2.5)
	var count := 3 if id == "cellar" else 5 if id == "long_room" else 0
	if lights.size() != (2 if id == "sun_room" else 1 + count):
		return "has %d lights." % lights.size()
	var fill: Node
	for node: Node in lights:
		if _matches(node, front, 0.7, size.x + 4.0, Color("#ffeedd")):
			fill = node
	if fill == null:
		return "lost the front light."
	lights.erase(fill)
	if id.is_empty():
		var upper := root.get_parent().get_node_or_null("Light%d" % number)
		var at := origin + Vector3(size.x * 0.5, TALL - 0.4, size.y * 0.5)
		if fill.get_parent() != root.get_node("Close") or not _matches(upper, at, 0.7, 6.0, Color.WHITE) \
				or upper.get_meta(&"floor", -1) != number or upper.has_meta(&"outside"):
			return "lost its tier light or the light under Close."
	if id == "sun_room" and not _matches(lights[0], origin + Vector3(size.x * 0.5, TALL + 0.6, size.y * 0.6), 1.7, 9.0, Color("#fff1d8")):
		return "lost sunlight."
	for i: int in count:
		var cellar := id == "cellar"
		var x := size.x * (i + 0.5) / count
		var at := origin + (Vector3(x, TALL - 0.5, 0.75) if cellar else Vector3(x, TALL - 0.3, 1.1))
		for node: Node in lights:
			if _matches(node, at, 1.1 if cellar else 0.9, 5.0 if cellar else 4.0, Color("#ffcf94") if cellar else Color("#ffe2ad")):
				lamps.append((node as OmniLight3D).global_position)
		if lamps.size() != i + 1:
			return "wrong lamp at %s." % at
	return ""


## The only fittings over the grid are the high lamp shades and their narrow arms.
## Keep the chandelier's stem and ceiling plate free at every two-cell center.
func _fitting(p: Vector3, origin: Vector3, lamps: Array[Vector3]) -> bool:
	var local := p - origin
	var foot := Vector2(local.x, local.z)
	var nearest := (foot / CELL).round() * CELL
	if local.y < 2.145 or (local.y < 2.555 and foot.distance_to(nearest) < (0.094 if local.y > 2.5 else 0.019)):
		return false
	for lamp: Vector3 in lamps:
		var off := p - lamp
		if absf(off.x) <= 0.021 and local.y > TALL - 0.09 and off.z <= 0.12:
			return true
		if lamps.size() == 3:
			if absf(off.x) < 0.116 and absf(off.z - 0.1) < 0.116 and off.y >= 0.045:
				return true
		elif absf(off.x) < 0.26 and absf(off.z) < 0.12 and off.y > -0.045:
			return true
	return false


## Cast at cell interiors too. A rim at the right height can hide a sunken center.
func _face(faces: PackedVector3Array, at: Vector3, axis: Vector3) -> float:
	var best := -INF
	var start := at + axis * 0.06
	var end := at - axis * 0.42
	for i: int in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if at.x < minf(a.x, minf(b.x, c.x)) or at.x > maxf(a.x, maxf(b.x, c.x)):
			continue
		if (c - a).cross(b - a).dot(axis) <= 0.0:
			continue
		var hit: Variant = Geometry3D.segment_intersects_triangle(start, end, a, b, c)
		if hit is Vector3:
			best = maxf(best, ((hit as Vector3) - at).dot(axis))
	return best


func _surfaces(art: Drawing, origin: Vector3, cells: Vector2i, lamps: Array[Vector3], rail: float) -> String:
	var size := Vector2(cells) * CELL
	var high := PackedFloat32Array()
	high.resize(cells.x * cells.y)
	high.fill(-INF)
	var crest := -INF
	var lightest_dark := 0.0
	var darkest_light := 1.0
	for i: int in art.vertices.size():
		var point := art.vertices[i]
		var p := point - origin
		if p.x <= EPS or p.x >= size.x - EPS or p.z >= size.y:
			continue
		if p.z <= 0.04 + EPS:
			if p.z > 0.02 + EPS and p.y > 0.15 and p.y < 2.25 and absf(p.y - rail) > 0.07:
				return "extra relief on the hanging face at %s." % p
			crest = maxf(crest, p.y)
			continue
		if _fitting(point, origin, lamps):
			continue
		var cell := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		var index := cell.x + cells.x * cell.y
		high[index] = maxf(high[index], p.y)
		if p.y > 0.005:
			return "intrudes above a cell at %s." % p
		if absf(p.y) < EPS:
			if (cell.x + cell.y) % 2 == 0:
				darkest_light = minf(darkest_light, art.colors[i].v)
			else:
				lightest_dark = maxf(lightest_dark, art.colors[i].v)
	if darkest_light - lightest_dark < 0.03:
		return "lost the two-tone grid."
	if absf(crest - TALL) > 0.005:
		return "wall ends at %s." % crest
	for x: int in cells.x:
		for y: int in cells.y:
			var at := origin + Vector3(x + 0.49, 0, y + 0.47) * CELL
			if absf(high[x + cells.x * y]) > 0.005 or absf(_face(art.faces, at, Vector3.UP)) > 0.005:
				return "uneven floor on cell %d,%d." % [x, y]
		for height: float in [0.3, 0.98, 1.4, 1.83, 2.12]:
			for fraction: float in [0.19, 0.5, 0.81]:
				var at := origin + Vector3((x + fraction) * CELL, height, 0)
				var z := _face(art.faces, at, Vector3.BACK)
				if absf(z) > 0.02 + EPS:
					return "wall face %s at %s." % [z, at]
	return ""


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box


## A real edge of the carried mesh must cut a triangle in its support.
func _touches(carried: MeshInstance3D, support: MeshInstance3D) -> bool:
	var top: PackedVector3Array = carried.global_transform * carried.mesh.get_faces()
	var base: PackedVector3Array = support.global_transform * support.mesh.get_faces()
	var limits := _bounds(top).grow(EPS)
	for i: int in range(0, base.size(), 3):
		var a := base[i]
		var b := base[i + 1]
		var c := base[i + 2]
		if not limits.intersects(AABB(a, Vector3.ZERO).expand(b).expand(c).grow(EPS)):
			continue
		for j: int in range(0, top.size(), 3):
			for edge: int in 3:
				if Geometry3D.segment_intersects_triangle(top[j + edge], top[j + (edge + 1) % 3], a, b, c) != null:
					return true
	return false


func _outside(wing: HouseWing, again: HouseWing, tier: int) -> String:
	var rooms := wing._rooms_root
	var art := Drawing.new()
	var frame := wing.get_node("HouseDoor/Frame") as MeshInstance3D
	var problem := art.add(frame, again.get_node("HouseDoor/Frame") as MeshInstance3D)
	if problem != "":
		return problem
	var names: Array[String] = []
	if tier >= 2:
		names.append("Stringers")
		for i: int in 6:
			names.append("Stair%d" % i)
	if tier >= 3:
		names.append("Ladder")
	for key: String in names:
		var part := rooms.get_node_or_null(key) as MeshInstance3D
		var number := 2 if key == "Ladder" else 1
		if part == null or not part.is_visible_in_tree() or part.get_meta(&"floor") != number or not part.get_meta(&"outside", false):
			return "Missing or misplaced " + key
		problem = art.add(part, again._rooms_root.get_node_or_null(key) as MeshInstance3D)
		if problem != "":
			return problem
	for part: Node in rooms.get_children():
		if part.has_meta(&"outside") and not names.has(String(part.name)):
			return "Unexpected fitting " + String(part.name)
	if art.faces.size() >= 3 * 8000:
		return "Door and stairs cost %d triangles." % (art.faces.size() / 3)
	if tier >= 2:
		var beams := rooms.get_node("Stringers") as MeshInstance3D
		for i: int in 6:
			var step := rooms.get_node("Stair%d" % i) as MeshInstance3D
			if step.mesh != (rooms.get_node("Stair0") as MeshInstance3D).mesh or not _touches(step, beams):
				return "Stair%d is loose or lost its shared mesh." % i
		for level: int in 2:
			if not _touches(beams, rooms.get_node("Floor%d/Shell" % level) as MeshInstance3D):
				return "The stairs miss floor %d." % level
	if tier >= 3:
		var ladder := rooms.get_node("Ladder") as MeshInstance3D
		for level: int in [1, 2]:
			if not _touches(ladder, rooms.get_node("Floor%d/Shell" % level) as MeshInstance3D):
				return "The ladder misses floor %d." % level
	return ""


func test_arch_click_and_walk_bounds_in_the_dome() -> String:
	var visit := Visit.new()
	return await visit._in_dome(func() -> String:
		var door := visit.dome.get_node("HouseWing/HouseDoor") as Node3D
		var title := door.get_node("Title") as Label3D
		var parts := door.find_children("*", "GeometryInstance3D", true, false)
		parts.erase(title)
		if parts.size() != 1 or not parts[0] is MeshInstance3D:
			return "The door needs one solid outline."
		var frame := parts[0] as MeshInstance3D
		var drawn := _bounds(frame.global_transform * frame.mesh.get_faces())
		var old := door.global_transform * AABB(Vector3(-0.125, 0, -0.65), Vector3(0.25, 2.4, 1.3))
		if not frame.is_visible_in_tree() or absf(drawn.position.y - old.position.y) > EPS:
			return "The door lost its footing."
		for axis: int in 3:
			if absf(drawn.position[axis] - old.position[axis]) > 0.03 or absf(drawn.end[axis] - old.end[axis]) > 0.03:
				return "Door outline %s shifted from %s." % [drawn, old]
		if title.text != "HOUSE" or title.billboard != BaseMaterial3D.BILLBOARD_ENABLED or title.global_position.y < drawn.end.y + 0.25:
			return "The arch crowds the title."
		var shapes := door.find_children("*", "CollisionShape3D", true, false)
		if shapes.size() != 1 or not shapes[0].get_parent() is Clickable:
			return "Expected one clickable door."
		var shape := shapes[0] as CollisionShape3D
		var box := shape.shape as BoxShape3D
		if box == null or not box.size.is_equal_approx(Vector3(0.6, 2.4, 1.3)):
			return "Door click box changed."
		var hit := shape.global_transform * AABB(-box.size * 0.5, box.size)
		if not hit.get_center().is_equal_approx(old.get_center()) or not hit.grow(EPS).encloses(drawn):
			return "A visible door edge is outside the click box."
		visit.walk._measure()
		var floor_box := Rect2(old.position.x, old.position.z, old.size.x, old.size.z)
		if not visit.walk._solids.has(frame) or not visit.walk._solids[frame].is_equal_approx(floor_box) \
				or not visit.walk._cover.has(frame) or not visit.walk._cover[frame].is_equal_approx(old.grow(0.16)):
			return "The walker measures a different solid or cover."
		return "")
