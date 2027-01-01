class_name FarmMapGround
extends Control
## The farm map's picture: a little illustrated sheet of the land under FarmMapUI's markers.
## The shapes are worked out once (shapes(), in metres) and drawn once for each size, never per frame.
## It shows only land, water and the roads between places the map names, so it gives nothing away.

## [PLACEHOLDER] The paper round the land.
const BORDER_PX: float = 22.0
const CORNER_PX: int = 14
const WATER_CELLS: int = 120
const ROAD_M: float = 2.6
const ROAD_EDGE_M: float = 1.0
const RIM_M: float = 1.5
## As big as fits between the field and the east gate without hiding a road.
const DOME_M: float = 6.8
## The field is drawn a little larger than it is, so its rows can be seen.
const FIELD_M: float = 14.0
const SEED: int = 822

static var _shapes: Dictionary = {}
static var builds: int = 0
## How often any map drew its land, for the tests.
static var draws: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The land inside the paper border of a map `area` big.
static func land_rect(area: Vector2) -> Rect2:
	return Rect2(Vector2.ZERO, area).grow(-BORDER_PX)


## Where the field and the dome stand on a map with this `land`: no name is written over them.
static func pictures(land: Rect2) -> Array[Rect2]:
	var foot: Vector2 = _dome_foot()
	var out: Array[Rect2] = []
	for spot: Rect2 in [Rect2(-FIELD_M, -FIELD_M, FIELD_M * 2.0, FIELD_M * 2.0), Rect2(foot.x - DOME_M, foot.y - DOME_M, DOME_M * 2.0, DOME_M)]:
		var from: Vector2 = FarmMapUI.world_to_map(spot.position, land)
		out.append(Rect2(from, FarmMapUI.world_to_map(spot.end, land) - from))
	return out


static func _dome_foot() -> Vector2:
	return LabDome.CENTER + Vector2(4.0, -1.2)


static func land_color(biome: StringName) -> Color:
	var green: Color = ScopeTheme.SKILL_GROUPS["Farm"]
	match biome:
		&"farm":
			return green.lerp(ScopeTheme.ENAMEL_TOP, 0.38)
		&"lab_quarter":
			return green.lerp(ScopeTheme.SKILL_GROUPS["Lab"], 0.35).lerp(ScopeTheme.ENAMEL_TOP, 0.5)
		&"basalt_ridge":
			return ScopeTheme.SKILL_GROUPS["Social"].lerp(ScopeTheme.INK_DIM, 0.45).lerp(ScopeTheme.ENAMEL_TOP, 0.42)
		&"frost_flats":
			return ScopeTheme.SKILL_GROUPS["Lab"].lerp(ScopeTheme.INK, 0.78)
		&"landing_field":
			return ScopeTheme.SKILL_GROUPS["Field"].lerp(ScopeTheme.ENAMEL_TOP, 0.5)
		&"badlands":
			return ScopeTheme.SKILL_GROUPS["Craft"].lerp(ScopeTheme.ENAMEL_TOP, 0.35)
	return ScopeTheme.SKILL_GROUPS["Craft"].lerp(ScopeTheme.ENAMEL_TOP, 0.62)


## Everything the picture is made of, in metres (x, z), worked out on first use:
## lands [{color, rim, fill}], water [{shore, fill, deep}], roads [line], marks [{biome, at, size}].
static func shapes() -> Dictionary:
	if not _shapes.is_empty():
		return _shapes
	builds += 1
	var lands: Array[Dictionary] = []
	# The farm's own ground lies over its neighbours', so it goes last.
	var order: Array[StringName] = BiomeData.ids().duplicate()
	order.erase(&"farm")
	order.append(&"farm")
	for id: StringName in order:
		var reach: float = BiomeData.reach(id)
		var rim: PackedVector2Array = _inside(_blob(BiomeData.centre(id), reach + RIM_M, hash(String(id))))
		var fill: PackedVector2Array = _inside(_blob(BiomeData.centre(id), reach, hash(String(id))))
		if not fill.is_empty():
			lands.append({"color": land_color(id), "rim": rim, "fill": fill})
	var water: Array[Dictionary] = _water()
	var roads: Array[PackedVector2Array] = _roads()
	_shapes = {"lands": lands, "water": water, "roads": roads, "marks": _marks(roads)}
	return _shapes


static func _blob(middle: Vector2, reach: float, turn: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var phase: float = float(absi(turn) % 628) * 0.01
	for i: int in 96:
		var angle: float = TAU * i / 96.0
		var wobble: float = sin(angle * 5.0 + phase) * 0.035 + sin(angle * 9.0 - phase) * 0.02
		out.append(middle + Vector2.from_angle(angle) * reach * (1.0 + wobble))
	return out


## `shape` cut to the land's square, its largest part.
static func _inside(shape: PackedVector2Array) -> PackedVector2Array:
	var half: float = float(Terrain.HALF_M)
	var square := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	var best := PackedVector2Array()
	for part: PackedVector2Array in Geometry2D.intersect_polygons(shape, square):
		if part.size() > best.size():
			best = part
	return best


static func _smooth(points: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var now: PackedVector2Array = points
	for turn: int in 2:
		var next := PackedVector2Array()
		var count: int = now.size()
		if not closed:
			next.append(now[0])
		for i: int in (count if closed else count - 1):
			var a: Vector2 = now[i]
			var b: Vector2 = now[(i + 1) % count]
			next.append(a.lerp(b, 0.25))
			next.append(a.lerp(b, 0.75))
		if not closed:
			next.append(now[count - 1])
		now = next
	return now


static func _water() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var step: float = float(Terrain.SIZE_M) / float(WATER_CELLS)
	var half := Vector2.ONE * float(Terrain.HALF_M)
	var wet := BitMap.new()
	wet.create(Vector2i(WATER_CELLS, WATER_CELLS))
	for y: int in WATER_CELLS:
		for x: int in WATER_CELLS:
			if Terrain.water_depth_m(Vector2(x + 0.5, y + 0.5) * step - half, true) > 0.0:
				wet.set_bit(x, y, true)
	for raw: PackedVector2Array in wet.opaque_to_polygons(Rect2i(0, 0, WATER_CELLS, WATER_CELLS), 1.0):
		var line := PackedVector2Array()
		for point: Vector2 in raw:
			line.append(point * step - half)
		line = _smooth(line, true)
		# A puddle this small is only a speck.
		if absf(_area(line)) < 30.0:
			continue
		if Geometry2D.is_polygon_clockwise(line):
			line.reverse()
		var shore: PackedVector2Array = _biggest(Geometry2D.offset_polygon(line, RIM_M, Geometry2D.JOIN_ROUND))
		out.append({"shore": _inside(shore), "fill": _inside(line), "deep": Geometry2D.offset_polygon(line, -2.2, Geometry2D.JOIN_ROUND)})
	return out


static func _biggest(parts: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for part: PackedVector2Array in parts:
		if best.is_empty() or absf(_area(part)) > absf(_area(best)):
			best = part
	return best


static func _area(shape: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return sum * 0.5


## The ends a road may have: a crossing, a district, or a place on the map's own list.
static func shows_road(row: Dictionary) -> bool:
	var named: Array[String] = []
	for entry: Dictionary in FarmMapUI.map_entries():
		named.append(str(entry.get("id", "")))
	for end: String in [str(row.get("from", "")), str(row.get("to", ""))]:
		if not (PathNetwork.is_junction(end) or BiomeData.has_biome(StringName(end)) or named.has(end)):
			return false
	return true


static func _roads() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for row: Dictionary in PathNetwork.paths():
		if shows_road(row):
			var line := PackedVector2Array(PathNetwork.line_of(row))
			if line.size() > 1:
				out.append(_smooth(line, false))
	return out


## Grass, dunes, rocks and snow, sprinkled the same way every time and clear of what matters.
static func _marks(roads: Array[PackedVector2Array]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dice := RandomNumberGenerator.new()
	dice.seed = SEED
	var busy: Array[Vector2] = [_dome_foot() + Vector2(0.0, -DOME_M * 0.5)]
	for entry: Dictionary in FarmMapUI.map_entries():
		if str(entry.get("kind", "")) != "people":
			var where: Dictionary = QuestGuide.where_is(str(entry.get("id", "")))
			if where.has("at"):
				busy.append(where["at"])
	var half: int = Terrain.HALF_M
	for z: int in range(-half + 7, half - 4, 11):
		for x: int in range(-half + 7, half - 4, 11):
			var at := Vector2(x + dice.randf_range(-3.5, 3.5), z + dice.randf_range(-3.5, 3.5))
			var big: float = dice.randf_range(0.8, 1.25)
			var clear: bool = maxf(absf(at.x), absf(at.y)) > FIELD_M + 4.0 and dice.randf() < 0.62
			for other: Vector2 in busy:
				clear = clear and at.distance_to(other) > 9.0
			for ring: int in 8:
				clear = clear and Terrain.water_depth_m(at + Vector2.from_angle(ring * TAU / 8.0) * 4.0, true) <= 0.0
			for road: PackedVector2Array in roads:
				for i: int in road.size() - 1:
					clear = clear and BiomeData.segment_gap(at, road[i], road[i + 1]) > 5.0
			if clear:
				out.append({"biome": BiomeData.biome_at(at), "at": at, "size": big})
	return out


# --- Drawing ------------------------------------------------------------------------------

func _draw() -> void:
	var land: Rect2 = land_rect(size)
	if land.size.x <= 0.0 or land.size.y <= 0.0:
		return
	draws += 1
	var made: Dictionary = shapes()
	var px: float = land.size.x / float(Terrain.SIZE_M)
	draw_rect(land, land_color(&""))
	draw_set_transform(land.get_center(), 0.0, Vector2(px, px))
	for shape: Dictionary in made["lands"]:
		var color: Color = shape["color"]
		_fill(shape["rim"], color.lerp(ScopeTheme.INK, 0.55))
		_fill(shape["fill"], color)
	for mark: Dictionary in made["marks"]:
		_draw_mark(mark["biome"], mark["at"], mark["size"])
	var blue: Color = ScopeTheme.SKILL_GROUPS["Lab"]
	for pool: Dictionary in made["water"]:
		_fill(pool["shore"], ScopeTheme.ENAMEL_TOP.lerp(ScopeTheme.INK, 0.4))
		_fill(pool["fill"], blue.lerp(ScopeTheme.INK, 0.25))
		for deep: PackedVector2Array in pool["deep"]:
			_fill(_inside(deep), blue)
	for line: PackedVector2Array in made["roads"]:
		_road(line, ROAD_M + ROAD_EDGE_M * 2.0, ScopeTheme.TERRA.lerp(ScopeTheme.ENAMEL_LIP, 0.65))
	for line: PackedVector2Array in made["roads"]:
		_road(line, ROAD_M, ScopeTheme.ENAMEL_TOP)
	_draw_field()
	_draw_dome(_dome_foot())
	draw_set_transform(Vector2.ZERO)
	_draw_paper()


## A shape with soft edges.
func _fill(shape: PackedVector2Array, color: Color) -> void:
	if shape.size() < 3:
		return
	draw_colored_polygon(shape, color)
	var edge: PackedVector2Array = shape.duplicate()
	edge.append(shape[0])
	draw_polyline(edge, color, 0.5, true)


func _road(line: PackedVector2Array, wide: float, color: Color) -> void:
	draw_polyline(line, color, wide, true)
	for end: Vector2 in [line[0], line[line.size() - 1]]:
		draw_circle(end, wide * 0.5, color, true, -1.0, true)


func _round_box(at: Rect2, corner: float, color: Color) -> void:
	var points := PackedVector2Array()
	var middle: Rect2 = at.grow(-corner)
	var corners: Array[Vector2] = [middle.end, Vector2(middle.position.x, middle.end.y), middle.position, Vector2(middle.end.x, middle.position.y)]
	for i: int in 4:
		for j: int in 7:
			points.append(corners[i] + Vector2.from_angle((i + j / 6.0) * PI * 0.5) * corner)
	_fill(points, color)


func _draw_field() -> void:
	var half: float = FIELD_M
	var soil: Color = ScopeTheme.TERRA_DARK.lerp(ScopeTheme.ENAMEL_LIP, 0.35)
	var plot := Rect2(-half, -half, half * 2.0, half * 2.0)
	_round_box(plot.grow(1.6), 4.0, ScopeTheme.ENAMEL_TOP)
	_round_box(plot, 3.0, soil)
	var leaf: Color = ScopeTheme.SKILL_GROUPS["Farm"]
	for row: int in 4:
		var z: float = -half + 4.0 + row * 6.6
		draw_line(Vector2(-half + 2.0, z + 1.2), Vector2(half - 2.0, z + 1.2), soil.darkened(0.22), 1.3, true)
		for i: int in 6:
			var at := Vector2(-half + 2.8 + i * 4.5, z)
			draw_circle(at + Vector2(-0.9, 0.0), 1.3, leaf.darkened(0.12), true, -1.0, true)
			draw_circle(at + Vector2(0.9, -0.3), 1.3, leaf.lightened(0.12), true, -1.0, true)


## The lab's dome from the side, standing on `foot`.
func _draw_dome(foot: Vector2) -> void:
	var glass: Color = ScopeTheme.TEAL.lerp(ScopeTheme.INK, 0.45)
	var frame: Color = ScopeTheme.CARD_OK.lerp(ScopeTheme.TEAL, 0.3)
	var shell := PackedVector2Array()
	for i: int in 25:
		shell.append(foot + Vector2.from_angle(PI + PI * i / 24.0) * DOME_M)
	_fill(shell, glass)
	for wide: float in [0.0, 0.5]:
		var rib := PackedVector2Array()
		for i: int in 25:
			var way: Vector2 = Vector2.from_angle(PI + PI * i / 24.0) * DOME_M
			rib.append(foot + Vector2(way.x * wide, way.y))
		draw_polyline(rib, frame, 0.5, true)
	draw_line(foot + Vector2(-DOME_M * 0.87, -DOME_M * 0.5), foot + Vector2(DOME_M * 0.87, -DOME_M * 0.5), frame, 0.5, true)
	draw_polyline(shell, frame, 0.9, true)
	draw_arc(foot, DOME_M * 0.78, PI * 1.12, PI * 1.32, 8, ScopeTheme.INK, 0.9, true)
	_round_box(Rect2(foot + Vector2(-DOME_M - 1.0, -0.6), Vector2(DOME_M * 2.0 + 2.0, 2.4)), 1.1, ScopeTheme.ENAMEL_TOP)
	draw_line(foot + Vector2(-DOME_M, 1.6), foot + Vector2(DOME_M, 1.6), ScopeTheme.ENAMEL_LIP, 0.4, true)


func _draw_mark(biome: StringName, at: Vector2, big: float) -> void:
	var ground: Color = land_color(biome)
	var dark: Color = ground.darkened(0.2)
	var light: Color = ground.lerp(ScopeTheme.INK, 0.65)
	match biome:
		&"farm", &"lab_quarter":
			var green: Color = ScopeTheme.SKILL_GROUPS["Farm"].darkened(0.12)
			for lean: float in [-1.0, 0.0, 1.0]:
				draw_line(at, at + Vector2(lean * 1.3, -2.2 + absf(lean) * 0.6) * big, green, 0.8, true)
		&"basalt_ridge":
			var peak := PackedVector2Array([at + Vector2(-3.0, 1.2) * big, at + Vector2(-0.6, -2.6) * big, at + Vector2(0.8, -2.2) * big, at + Vector2(3.0, 1.2) * big])
			_fill(peak, dark)
			_fill(PackedVector2Array([peak[0], peak[1], at + Vector2(-0.4, 1.2) * big]), light)
		&"frost_flats":
			for i: int in 3:
				var arm: Vector2 = Vector2.from_angle(PI * i / 3.0 + PI / 6.0) * 1.7 * big
				draw_line(at - arm, at + arm, ScopeTheme.SKILL_GROUPS["Lab"].lerp(ground, 0.35), 0.6, true)
		&"landing_field":
			draw_circle(at, 0.8 * big, dark, true, -1.0, true)
			draw_circle(at + Vector2(2.2, 0.9) * big, 0.5 * big, dark, true, -1.0, true)
		_:
			# A dune, or a round stone with the light on it.
			if big < 1.08:
				draw_arc(at, 3.0 * big, PI * 1.15, PI * 1.85, 10, dark.lerp(ground, 0.25), 0.8, true)
				draw_arc(at + Vector2(3.0, 1.2) * big, 2.0 * big, PI * 1.15, PI * 1.85, 10, dark.lerp(ground, 0.25), 0.8, true)
			else:
				draw_circle(at, 1.7 * big, dark, true, -1.0, true)
				draw_circle(at + Vector2(-0.4, -0.5) * big, 1.0 * big, ground.lerp(light, 0.5), true, -1.0, true)
				draw_circle(at + Vector2(2.6, 0.7) * big, 0.9 * big, dark, true, -1.0, true)


func _draw_paper() -> void:
	var sheet := StyleBoxFlat.new()
	sheet.draw_center = false
	sheet.border_color = ScopeTheme.ENAMEL_TOP
	sheet.set_border_width_all(int(BORDER_PX))
	sheet.set_corner_radius_all(int(BORDER_PX) + CORNER_PX)
	draw_style_box(sheet, Rect2(Vector2.ZERO, size))
	for ring: Array in [[BORDER_PX - 2.0, CORNER_PX + 2, 2, ScopeTheme.ENAMEL_LIP], [5.0, int(BORDER_PX) + CORNER_PX - 5, 1, ScopeTheme.ENAMEL_INSET]]:
		var trim := StyleBoxFlat.new()
		trim.draw_center = false
		trim.border_color = ring[3]
		trim.set_border_width_all(ring[2])
		trim.set_corner_radius_all(ring[1])
		draw_style_box(trim, Rect2(Vector2.ZERO, size).grow(-float(ring[0])))
