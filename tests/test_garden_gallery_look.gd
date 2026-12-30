extends RefCounted

const W := preload("res://scripts/world/winter_garden.gd")
const G := preload("res://scripts/world/lower_gallery.gd")
const Art := preload("res://scripts/world/lower_gallery_art.gd")
const Garden := preload("res://scripts/world/garden_form.gd")
const Yard := preload("res://tests/test_maybe_yard.gd")
const P := preload("res://scripts/world/maybe_yard_props.gd")


func _paint(c: Color, target: Color) -> bool:
	return absf(c.r - target.r) + absf(c.g - target.g) + absf(c.b - target.b) < 0.014


func test_beds() -> String:
	var area := WalkArea.get_area(W.ID)
	var root := WinterGardenRoom._fixed_scenery(area)
	var shut: Array = root.get_node("Solid").mesh.surface_get_arrays(0)
	var open: Array = root.get_node("Flowers/Solid").mesh.surface_get_arrays(0)
	root.free()
	for bed: Rect2i in W.BEDS:
		var center: Vector3 = area.cell_to_world(bed.position) + Vector3(1, 0, 1)
		var sleeping: int = 0
		var grown: int = 0
		var cups := PackedVector3Array()
		var petals := PackedVector3Array()
		var greens: Dictionary = {}
		var crowns := PackedVector3Array()
		for state: int in 2:
			var arrays: Array = shut if state == 0 else open
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for i: int in points.size():
				var p: Vector3 = points[i] - center
				var c: Color = colors[i]
				var leaf: bool = _paint(c, Garden.LEAF) or _paint(c, Garden.STEM)
				if not leaf and state == 0:
					continue
				if not W.BEDS.any(func(b: Rect2i) -> bool: return b.has_point(area.world_to_cell(points[i]))):
					return "A plant escaped the beds."
				if not bed.has_point(area.world_to_cell(points[i])):
					continue
				if maxf(absf(p.x), absf(p.z)) > 1.68:
					return "A plant crosses the inside of the rim."
				if state == 0:
					sleeping += 1
					continue
				grown += 1
				if _paint(c, P.RED) or _paint(c, P.BRICK):
					cups.append(p)
				elif _paint(c, P.CREAM):
					petals.append(p)
				elif leaf:
					var spot := Vector2i(roundi(p.x), roundi(p.z))
					greens[spot] = maxf(greens.get(spot, 0.0), p.y)
					if _paint(c, Garden.LEAF):
						crowns.append(p)
		if sleeping < 20 or grown < 4 * sleeping:
			return "The bed needs sleeping sprouts and a fuller second growth."
		# Tall cups, flat flowers and low leafy heads.
		if cups.is_empty() or petals.is_empty() or not greens.values().any(func(y: float) -> bool: return y > 0.9 and y < 1.21):
			return "A bed lost a kind of plant."
		for i: int in 9:
			var mix: int = i + bed.position.x
			var kind: int = mix % 4
			if kind < 2:
				continue
			@warning_ignore("integer_division")
			var row: int = i / 3
			var head := Vector3(i % 3 - 1 + 0.08 * sin(i) + 0.1 * sin(mix), 1.41 - kind * 0.14 + 0.1 * cos(mix), row - 1 + 0.08 * cos(mix))
			var crown := PackedVector3Array()
			for p: Vector3 in crowns:
				if absf(p.y - head.y) < 0.16 and Vector2(p.x - head.x, p.z - head.z).length() < 0.21:
					crown.append(p)
			# A bare stem with a few leaf tips is no head.
			var width: float = 0.2 if kind == 2 else 0.34
			if crown.size() < 14 or minf(_bounds(crown).size.x, _bounds(crown).size.z) < width:
				return "A leafy plant lost its head."
		if _bounds(cups).size.y < 0.36 or _bounds(petals).size.y > 0.35:
			return "Tulips and potato flowers lost their different profiles."
	return ""


func _bounds(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point: Vector3 in points:
		box = box.expand(point)
	return box


func test_furrows() -> String:
	var area := WalkArea.get_area(W.ID)
	var root := WinterGardenRoom._fixed_scenery(area)
	var arrays: Array = root.get_node("Solid").mesh.surface_get_arrays(0)
	root.free()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for bed: Rect2i in W.BEDS:
		var soil := PackedVector3Array()
		var ridges := PackedVector3Array()
		var rim: float = 0
		for i: int in points.size():
			var p: Vector3 = points[i]
			if not bed.has_point(area.world_to_cell(p)):
				continue
			if _paint(colors[i], Garden.SOIL) or _paint(colors[i], Garden.LOAM):
				soil.append(p)
				if _paint(colors[i], Garden.LOAM):
					ridges.append(p)
			elif _paint(colors[i], P.CREAM) and p.y < 0.75:
				rim = maxf(rim, p.y)
		if soil.is_empty() or _bounds(soil).end.y >= rim:
			return "Soil must lie below the lip."
		# The light rows alone span at least 5 cm, excluding loose clods.
		if ridges.is_empty() or _bounds(ridges).size.y < 0.05:
			return "The planted rows are flat."
	return ""


func _gallery() -> Mesh:
	var root := LowerGalleryRoom._fixed_scenery(WalkArea.get_area(G.ID))
	var mesh: Mesh = root.get_node("Solid").mesh
	root.free()
	return mesh


func _view() -> Vector3:
	var camera := IsoCamera.new()
	var dir := Basis.from_euler(Vector3(camera.pitch_deg, camera.yaw_deg, 0) * PI / 180).z
	camera.free()
	return dir


func test_crystals() -> String:
	var area := WalkArea.get_area(G.ID)
	var faces := _gallery().get_faces()
	var wall := PackedVector3Array()
	var edges: Dictionary = {}
	var feet: Array[Vector3] = []
	var heights: Dictionary = {}
	var leans: Dictionary = {}
	var reaches: Dictionary = {}
	var clusters: Dictionary = {}
	for i: int in range(0, faces.size(), 3):
		var a: Vector3 = faces[i]
		var b: Vector3 = faces[i + 1]
		var c: Vector3 = faces[i + 2]
		if not a.is_finite() or not b.is_finite() or not c.is_finite():
			return "Gallery vertices must be finite."
		var cell := area.world_to_cell(a)
		if cell.x != 0 and cell.y != 0:
			continue
		wall.append_array(PackedVector3Array([a, b, c]))
		for pair: Array in [[a, b], [b, c], [c, a]]:
			if not edges.has(pair[0]):
				edges[pair[0]] = []
			if pair[1] in edges[pair[0]]:
				return "A crystal face is turned inward."
			edges[pair[0]].append(pair[1])
		# Consistent winding plus a downward bottom makes the shell face outward.
		if a.y == b.y and b.y == c.y:
			if (c - a).cross(b - a).y >= 0:
				return "The foot of a crystal faces inward."
			if a not in feet:
				feet.append(a)
				clusters[cell] = clusters.get(cell, 0) + 1
	var seen: Dictionary = {}
	for foot: Vector3 in feet:
		var pending: Array[Vector3] = [foot]
		var tip: Vector3 = foot
		while not pending.is_empty():
			var p: Vector3 = pending.pop_back()
			if seen.has(p):
				continue
			seen[p] = true
			if p.y > tip.y:
				tip = p
			for next: Vector3 in edges[p]:
				if not edges.has(next) or p not in edges[next]:
					return "A crystal has an open edge."
				pending.append(next)
		var rise := tip - foot
		if rise.y <= 0:
			return "A crystal has no point above its foot."
		heights[roundi(rise.y * 100)] = true
		leans[roundi(100 * rise.x / rise.y)] = true
		reaches[roundi(100 * Vector2(rise.x, rise.z).length())] = true
	if seen.size() != edges.size():
		return "A piece of crystal has no foot."
	if clusters.size() < 4 or heights.size() < 4 or leans.size() < 4 or reaches.size() < 4:
		return "The crystal clusters lack different rises and leans."
	for n: int in clusters.values():
		if n < 2 or n > 4:
			return "Each cluster needs two to four crystals."
	var mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = wall
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var crystals := mesh.generate_triangle_mesh()
	var dir := _view()
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if area.char_at(cell) != WalkArea.FLOOR:
				continue
			for height: float in [0.9, 1.5]:
				if not crystals.intersect_ray(area.cell_to_world(cell) + Vector3.UP * height, dir).is_empty():
					return "A crystal obscures the gallery at %s." % cell
	return ""


func test_pit_edges() -> String:
	var area := WalkArea.get_area(G.ID)
	var points := _gallery().get_faces()
	var sample := Node3D.new()
	CrawlGround.lay(sample, area, null)
	var ground := (sample.get_node("CrawlGround") as MeshInstance3D).mesh
	sample.free()
	# The boulders are part of the ground's mesh, laid last: laid again on their own, they tell which part.
	var added := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	PitStones.lay(area, added, normals, tints, PackedInt32Array())
	for point: Vector3 in added:
		if area.char_at(area.world_to_cell(point)) != WalkArea.LEDGE:
			return "A rim stone spills out of the pit at %s." % point
	var arrays: Array = ground.surface_get_arrays(0)
	var all: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var rest: int = all.size() - added.size()
	if added.is_empty() or rest < 0 or all.slice(rest) != added:
		return "The rim stones are not the end of the ground's mesh."
	# Every triangle that uses no stone's vertex.
	var faces := PackedVector3Array()
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in range(0, order.size(), 3):
		if maxi(order[i], maxi(order[i + 1], order[i + 2])) < rest:
			faces.append_array(PackedVector3Array([all[order[i]], all[order[i + 1]], all[order[i + 2]]]))
	var rock: Array = []
	rock.resize(Mesh.ARRAY_MAX)
	rock[Mesh.ARRAY_VERTEX] = faces
	var bare := ArrayMesh.new()
	bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rock)
	# The lip must sit on the rock itself, not on a stone's top; a stone may still hide a crystal.
	var bank := bare.generate_triangle_mesh()
	var covering := ground.generate_triangle_mesh()
	var stones := PackedVector3Array()
	for point: Vector3 in all:
		if point.y > 0.16 and area.char_at(area.world_to_cell(point)) == WalkArea.LEDGE:
			stones.append(point)
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			if area.char_at(cell) != WalkArea.LEDGE:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if area.char_at(cell + d) == WalkArea.LEDGE:
					continue
				var covered: Dictionary = {}
				var seated: Dictionary = {}
				for point: Vector3 in stones:
					var offset: Vector3 = point - area.cell_to_world(cell)
					var along: float = offset.z * d.x - offset.x * d.y
					if offset.x * d.x + offset.z * d.y > 0.55 and absf(along) <= 1.0:
						covered[mini(3, floori((along + 1) * 2))] = true
				for point: Vector3 in points:
					var offset: Vector3 = point - area.cell_to_world(cell)
					var out: float = offset.x * d.x + offset.z * d.y
					var along: float = offset.z * d.x - offset.x * d.y
					# A rim mitred round the bank's own corner ends a little past its cell.
					if out < 0.55 or out > 1.35 or absf(along) > (1.1 if out <= 1 else 1.0):
						continue
					if out > 1:
						return "A pit edge protrudes into another cell."
					var span: int = clampi(floori((along + 1) * 2), 0, 3)
					# Only the outer foot reaches this far toward the bank.
					if out > 0.9 and point.y < 0:
						var hit: Dictionary = bank.intersect_ray(Vector3(point.x, 1, point.z), Vector3.DOWN)
						if hit.is_empty() or point.y > hit.position.y:
							return "Pit lip floats above the bank at %s." % point
						seated[span] = true
				if covered.size() < 4:
					return "A pit has an unguarded side."
				if seated.size() < 3:
					return "A pit edge is missing its foot."
	return _pit_crystals(area, covering)


## Eight pairs and two extra companions, each seen from its tip well down its body: a stone in front would leave a tip afloat.
func _pit_crystals(area: WalkArea, bank: TriangleMesh) -> String:
	var arrays: Array = _gallery().surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var pale: Array[Vector3] = []
	for i: int in points.size():
		if points[i].y > 0.3 and _paint(colors[i], preload("res://scripts/world/gallery_form.gd").PALE) \
				and area.char_at(area.world_to_cell(points[i])) == WalkArea.LEDGE:
			pale.append(points[i])
	pale.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
	var tips: Array[Vector3] = []
	for point: Vector3 in pale:
		if not tips.any(func(tip: Vector3) -> bool: return Vector2(tip.x - point.x, tip.z - point.z).length() < 0.12):
			tips.append(point)
	if tips.size() != 18:
		return "Expected 18 exposed pit crystal tips, found %d." % tips.size()
	for tip: Vector3 in tips:
		for down: float in [0.0, 0.15]:
			if not bank.intersect_ray(tip + Vector3.DOWN * down, _view()).is_empty():
				return "A stone hides the crystal at %s, %.2f m under its tip." % [tip, down]
	return ""


func test_pit_joins() -> String:
	var area := WalkArea.get_area(G.ID)
	var sample := Node3D.new()
	CrawlGround.lay(sample, area, null)
	var art := (sample.get_node("CrawlGround") as MeshInstance3D).mesh.generate_triangle_mesh()
	sample.free()
	var origin := area.cell_to_world(Vector2i(9, 6))
	# Probe both sides of the two straight seams and the inside turn.
	for delta: float in [-0.005, 0.005]:
		for at: Vector3 in [Vector3(1 + delta, 1, -0.75), Vector3(-0.75, 1, 1 + delta),
				Vector3(0.75 + delta, 1, 0.75)]:
			var hit: Dictionary = art.intersect_ray(origin + at, Vector3.DOWN)
			if hit.is_empty() or hit.position.y <= 0.12:
				return "Gap in the pit lip at %s." % at
	return ""


func _tinted(kit: RoundKit, tint: Color) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for i: int in kit._points[RoundKit.MATTE].size():
		if kit._colors[RoundKit.MATTE][i] == tint:
			faces.append(kit._points[RoundKit.MATTE][i])
	return faces


func test_chimes() -> String:
	var art := Art.new()
	art.chimes()
	for point: Vector3 in _tinted(art, Art.BREAD) + _tinted(art, Art.LINEN):
		if point.y > 1.95:
			return "Hidden trim inside the cloth crest."
	var yoke := TriangleMesh.new()
	yoke.create_from_faces(_tinted(art, Art.CLAY))
	var caps := TriangleMesh.new()
	caps.create_from_faces(_tinted(art, Art.BARK))
	for i: int in 8:
		var at := art.frame * (Art.tube_base(i) + Vector3.RIGHT * 0.005)
		var wood: Dictionary = yoke.intersect_ray(Vector3(at.x, 1.75, at.z), Vector3.UP)
		var cap: Dictionary = caps.intersect_ray(Vector3(at.x, 2, at.z), Vector3.DOWN)
		if wood.is_empty() or cap.is_empty() or cap.position.y < wood.position.y:
			return "Tuning tube %d hangs below the yoke." % i
	return ""


func test_slide_trim() -> String:
	var art := Art.new()
	art.slide()
	for tint: Color in [Art.BREAD, Art.WALNUT]:
		var trim := _tinted(art, tint)
		if trim.is_empty():
			return "Missing slide trim."
		for point: Vector3 in trim:
			if Vector3(point.x, point.y, -point.z) not in trim:
				return "Slide lip colors differ at %s." % point
	return ""


func test_curtain_marks() -> String:
	var area := WalkArea.get_area(G.ID)
	var mesh := _gallery()
	var art := mesh.generate_triangle_mesh()
	var dir := _view()
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for n: int in range(1, 10):
		var origin := area.cell_to_world(G.CELLS[str(n)])
		var turn: float = PI / 2 if n in [6, 7] else 0.0
		var centers: Array[Vector3] = []
		for i: int in n:
			var mark := Vector3((i % 3 - 1) * 0.25, 1.25 - floori(i / 3.0) * 0.25, -0.56)
			centers.append(mark)
			var at := origin + mark.rotated(Vector3.UP, turn)
			var hit: Dictionary = art.intersect_ray(at + dir * 40, -dir)
			if hit.is_empty() or at.distance_to(hit.position) > 0.002:
				return "Hidden or missing mark on curtain %d." % n
		for point: Vector3 in points:
			var p := (point - origin).rotated(Vector3.UP, -turn)
			if absf(p.z + 0.56) > 0.001 or absf(p.x) > 0.81 or absf(p.y - 1) > 0.58:
				continue
			if not centers.any(func(at: Vector3) -> bool: return at.distance_to(p) <= 0.091):
				return "Extra mark on curtain %d." % n
	return ""


# Broad stripes alternate, and one swapped stripe tells the nine curtains apart.
func test_curtain_stripes() -> String:
	var area := WalkArea.get_area(G.ID)
	var arrays: Array = _gallery().surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order := PackedInt32Array(range(points.size()))
	if arrays[Mesh.ARRAY_INDEX] != null:
		order = arrays[Mesh.ARRAY_INDEX]
	for n: int in range(1, 10):
		var origin := area.cell_to_world(G.CELLS[str(n)])
		var turn: float = PI / 2 if n in [6, 7] else 0.0
		var seen: Dictionary = {}
		for i: int in range(0, order.size(), 3):
			var p := ((points[order[i]] + points[order[i + 1]] + points[order[i + 2]]) / 3 - origin).rotated(Vector3.UP, -turn)
			if absf(p.z + 0.8) > 0.16 or absf(p.x) > 0.84 or p.y < 0.35 or p.y > 1.15:
				continue
			var pale: bool = _paint(colors[order[i]], P.CREAM)
			if not pale and not _paint(colors[order[i]], preload("res://scripts/world/lower_gallery_room.gd").TINT[(n - 1) % 3]):
				continue  # A counting mark, not the cloth.
			# Triangle centers sit a third or two thirds across a column, with a little play for the sag.
			var col: float = p.x / (0.093 - 0.008 * (p.y - 0.1) / 1.6) + 9
			if absf(col - roundf(col * 3) / 3.0) > 0.06:
				return "Wrong pleat spacing on curtain %d." % n
			var stripe: int = floori(col / 2.0)
			if pale != ((stripe % 2 == 0) != (stripe == n - 1)):
				return "Wrong stripe %d on curtain %d." % [stripe, n]
			seen[stripe] = true
		if seen.size() != 9:
			return "Curtain %d shows %d of 9 stripes." % [n, seen.size()]
	return ""


# Props already on the floor may keep their places, including the overhead panes.
func _old_place(p: Vector3, area: WalkArea) -> bool:
	var cell := area.world_to_cell(p)
	if p.y <= 0.03 or area.char_at(cell) != WalkArea.FLOOR:
		return true
	if area.id == G.ID:
		if cell in [G.UP, G.OUT]:
			return true
		for key: String in G.CELLS:
			if cell != G.CELLS[key]:
				continue
			var local := p - area.cell_to_world(cell)
			if key.is_valid_int():
				return (local.x if key in "67" else local.z) < -0.49
			return true
		return false
	if p.z <= -8.8 or p.x <= -10.8 or (p.y >= 2.7 and (p.z < -7.4 or p.x < -9.4)):
		return true
	if cell in [W.HOUSE, W.FRONT, W.CELLS.crank, W.CELLS.photo]:
		return true
	if absf(p.z + 4) <= 2.91 and p.y <= 0.0451 and absf(p.x - roundf(p.x)) < 0.05:
		return true
	var flat := Vector2(p.x, p.z)
	return flat.distance_to(Vector2(7, 4.4)) < 0.85 or flat.distance_to(Vector2(8.35, 3.4)) < 0.75 or flat.distance_to(Vector2(10.28, 3.44)) < 0.8


func test_clear_floor() -> String:
	for id: String in [G.ID, W.ID]:
		var area := WalkArea.get_area(id)
		var root := LowerGalleryRoom._fixed_scenery(area) if id == G.ID else WinterGardenRoom._fixed_scenery(area)
		var why := ""
		for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var pose := JoinedParts._from(root, part)
			for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if not _old_place(pose * point, area):
					why = "New art on open floor in %s at %s." % [id, pose * point]
					break
		root.free()
		if why != "":
			return why
	return ""


func test_repeat_and_budget() -> String:
	var yard := Yard.new()
	return await yard._held(func() -> String:
		for id: String in [W.ID, G.ID]:
			var before: Array = []
			for pass_index: int in 2:
				if id == W.ID:
					WinterGardenRoom._scenery = null
				else:
					LowerGalleryRoom._scenery = null
				var scene: WalkAreaScene = yard._scene(id)
				# Let the cave ledges take their deferred paint before freeing the room.
				await yard._physics()
				var triangles: int = 0
				var draws: int = 0
				var surfaces: Array = []
				for part: MeshInstance3D in scene._root.find_children("*", "MeshInstance3D", true, false):
					@warning_ignore("integer_division")
					triangles += part.mesh.get_faces().size() / 3
					draws += part.mesh.get_surface_count()
					# Only the kept scenery has an owner. The dust in the sunbeam moves with the game clock.
					if part.owner != null and part.name in ["Solid", "Panes"]:
						surfaces.append([JoinedParts._from(scene._root, part), part.mesh.surface_get_arrays(0)])
				# A deposit that shines today carries one more draw, its glowing mark.
				var shines: int = scene._root.find_children("Shine", "", true, false).size()
				scene.free()
				if triangles > 60000:
					return "%s exceeds the triangle budget at %d." % [id, triangles]
				var original: int = 43 if id == W.ID else 7  # Four deposits and one pool in the gallery.
				if draws > original + 2 + shines:
					return "%s grew from %d to %d mesh surfaces." % [id, original, draws]
				if pass_index == 1:
					print("%s has %d triangles and %d mesh surfaces." % [id, triangles, draws])
					if surfaces.is_empty() or before != surfaces:
						return "%s changed on rebuilding." % id
				before = surfaces
		return "")
