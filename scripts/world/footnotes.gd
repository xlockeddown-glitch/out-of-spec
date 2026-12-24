class_name Footnotes
extends Node3D
## The Footnotes: the field beside Ta-Dah where all its asterisks lead. HullabalooTown.build calls it,
## HullabalooTown.hold lets the walker in. Places are in the town's axes (right, away).

const MIDDLE := Vector2(18.6, -39.9)
const RADIUS_M := 17.0
const GATE := Vector2(15, -33)
const TOWER := Vector2(23.5, -44)
const POLE := Vector2(19, -36)
const DENT := Vector2(28, -32)
const BOOTH := Vector2(8, -34)
const LANDING := Vector2(20.5, -8)
const LAUNCH := Vector2(23.5, -39.5)
const SPOTS: Dictionary[String, Vector2] = {
	"Star Gate": Vector2(13, -33), "Field of Small Signs": Vector2(13, -44),
	"The Tower": Vector2(23.5, -47.5), "The Dent": DENT, "The Photo Booth": Vector2(8, -35.5),
}
const BY_POLE := Vector2(19, -37)
const NOTES: Array[String] = [
	"*in good weather", "*goat costs extra", "*on a tall stool", "*ask a shorter friend",
	"*not counting socks", "*while stocks nap", "*hat adds extra", "*not including the bottom",
]
const READ: Array[Vector2] = [
	Vector2(7, -42.5), Vector2(15, -44.5), Vector2(9, -45), Vector2(17, -46.5),
	Vector2(11, -47.5), Vector2(19, -48.5), Vector2(9, -50), Vector2(15, -50.5),
]
## Crags near the edge: degrees from the right, and size.
const CRAGS: Array[Vector2] = [Vector2(-124, 0.82), Vector2(-164, 1.25), Vector2(-60, 0.95), Vector2(-92, 0.72), Vector2(-9, 1.2), Vector2(157, 1.15)]
const PATCHES: Array[Vector2] = [Vector2(4.6, -39), Vector2(10.5, -38.8), Vector2(8, -30.5), Vector2(20.5, -29.5), Vector2(15.5, -36.3),
	Vector2(32.4, -45.5), Vector2(31.4, -38.6), Vector2(15.8, -52.6)]
## Pale slabs: where, and how wide.
const SLABS: Array[Vector3] = [Vector3(14.5, -29.5, 2.2), Vector3(6.5, -38.8, 2.4), Vector3(12, -47, 3.4), Vector3(21, -33, 2.0),
	Vector3(24.5, -50.5, 3.0), Vector3(31, -42, 2.6), Vector3(17.5, -41, 2.6), Vector3(8, -32, 2.2)]
## Too low, or too deep under a roof, for a shadow to show.
const FLAT: Array[String] = ["Floor", "Slabs", "Bowl", "Trail", "Craters", "Pebbles", "Hats"]
## Past the edge, where nobody gets.
const OUT_OF_REACH: Array[String] = ["Shelves", "Steps", "FarMesa", "FarSpire"]

# Keep the transforms too. A headless MultiMesh may discard its buffer.
var copies: Dictionary[String, Array] = {}


class Piece extends MoonKit:
	var frames: Array[Transform3D] = []
	var shapes: Array[Shape3D] = []

	func block(at: Vector3, size: Vector3, color: Color, roll: float = 0.0) -> void:
		var turn := Vector3(0, 0, roll)
		box(at, size, color, 0.08, 0, 0, turn)
		stop(at, size, turn)

	func stop(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
		var shape := BoxShape3D.new()
		shape.size = size
		shapes.append(shape)
		frames.append(RoundKit.pose(at, turn))

	func front(at: Vector3, size: Vector2, color: Color) -> void:
		var across := Vector3(size.x / 2, 0, 0)
		var up := Vector3(0, size.y / 2, 0)
		var normals := [Vector3.BACK, Vector3.BACK, Vector3.BACK]
		_tri(_matte, [at - across + up, at + across + up, at + across - up], normals, color, true, 0)
		_tri(_matte, [at - across + up, at + across - up, at - across - up], normals, color, true, 0)

	# The ink needs only a strip on the face of the board.
	func squiggle() -> void:
		var normals := [Vector3.BACK, Vector3.BACK, Vector3.BACK]
		var down := Vector3.DOWN * 0.06
		var a := Vector3(-0.64, 0.75, 0.108)
		for i: int in 7:
			var b := Vector3(-0.64 + (i + 1) * 0.18, 0.75 if i % 2 else 0.89, a.z)
			_tri(_matte, [a, b, b + down], normals, HullabalooTown.PLUM, true, 0)
			_tri(_matte, [a, b + down, a + down], normals, HullabalooTown.PLUM, true, 0)
			a = b

	## A long low shelf bent round the middle, with a ragged edge and pointed ends. Angles run from the right.
	func shelf(from: float, to: float, inside: float, outside: float, foot: float, top: float, side: Color, cap: Color) -> void:
		var before: Array[Vector3] = []
		for i: int in 41:
			var t := i / 40.0
			var angle := deg_to_rad(lerpf(from, to, t))
			var open := sqrt(clampf(minf(t, 1 - t) * 9, 0, 1))
			var near := lerpf((inside + outside) / 2, inside + 0.45 + 0.35 * sin(i * 0.96), open)
			var far := lerpf((inside + outside) / 2 + 0.05, outside + 0.9 * sin(i * 0.6) + 0.35 * sin(i * 1.33 + 1), open)
			var lip := minf(0.16, (far - near) / 4)
			var out := Vector3(cos(angle), 0, -sin(angle))
			var line: Array[Vector3] = [out * near + Vector3.UP * foot, out * (near + lip * 0.5) + Vector3.UP * (top - 0.1), out * (near + lip) + Vector3.UP * top,
				out * (far - lip) + Vector3.UP * top, out * (far - lip * 0.5) + Vector3.UP * (top - 0.1), out * far + Vector3.UP * foot]
			for j: int in 5 if i else 0:
				var way := Vector3.UP if j == 2 else (out * (-1 if j < 2 else 1) + Vector3.UP * 0.1).normalized()
				var tint := cap if j in [1, 2, 3] else side
				_tri(_matte, [before[j], before[j + 1], line[j + 1]], [way, way, way], tint, true, 0.6)
				_tri(_matte, [before[j], line[j + 1], line[j]], [way, way, way], tint, true, 0.6)
			before = line

	## A thin slab with a wavy edge, for the floor.
	func slab(radius: float, high: float, color: Color, wave: float, sides: int) -> void:
		for i: int in sides:
			var pair: Array[Vector3] = []
			for k: int in [i, (i + 1) % sides]:
				var turn := TAU * k / sides
				pair.append(Vector3(cos(turn), 0, sin(turn)) * radius * (1 - wave * (0.5 + 0.3 * sin(turn * 3 + 1) + 0.2 * sin(turn * 5))))
			var up := Vector3.UP * high
			var a: Vector3 = pair[0]
			var b: Vector3 = pair[1]
			var side := ((a + b).normalized() + Vector3.UP * 3).normalized()
			var lip := 1 - 0.05 / radius if radius > 1 else 0.985
			_tri(_matte, [up, a * lip + up, b * lip + up], [Vector3.UP, Vector3.UP, Vector3.UP], color, true, 0)
			_tri(_matte, [a * lip + up, a, b], [side, side, side], color, true, 0)
			_tri(_matte, [a * lip + up, b, b * lip + up], [side, side, side], color, true, 0)

	func drum(at: Vector3, radius: float, height: float) -> void:
		var shape := CylinderShape3D.new()
		shape.height = height
		shape.radius = radius
		shapes.append(shape)
		frames.append(Transform3D(Basis.IDENTITY, at))


static func center_xz() -> Vector2:
	var at := HullabalooTown.spot(MIDDLE)
	return Vector2(at.x, at.z)


static func build(town: HullabalooTown) -> void:
	var field := Footnotes.new()
	field.name = "Footnotes"
	town.add_child(field)
	_widen(town.get_node("Ground"))
	field._floor()
	field._rim()
	field._beyond()
	field._landmarks(town)
	field._signs(town)
	field._booth()
	field._trail()


## At 21:9 each corner reaches 28 m sideways and 20.8 m along the ground.
## Stretch the near half of the same disc, leaving the horizon behind Mars alone.
static func _widen(disc: MeshInstance3D) -> void:
	var arrays := disc.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i: int in points.size():
		var p := points[i]
		p.x *= 1.0 + 0.4 * clampf((p.z + disc.position.z) / 16.0, 0, 1)
		p.z += 0.3 * maxf(0, p.z)
		points[i] = p
	arrays[Mesh.ARRAY_VERTEX] = points
	var wide := ArrayMesh.new()
	wide.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	disc.mesh = wide


## One draw per set, with the same local frames for paint and collision.
func _place(title: String, piece: Piece, places: Array[Transform3D]) -> void:
	_set_down(title, piece.finish(), piece.shapes, piece.frames, places)


func _set_down(title: String, mesh: Mesh, shapes: Array[Shape3D], frames: Array[Transform3D], places: Array[Transform3D]) -> void:
	var body := StaticBody3D.new()
	body.name = title
	body.collision_mask = 0
	add_child(body)
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	copies[title] = places
	for i: int in places.size():
		crowd.set_instance_transform(i, places[i])
		for j: int in shapes.size():
			var hull := CollisionShape3D.new()
			hull.shape = shapes[j]
			hull.transform = places[i] * frames[j]
			body.add_child(hull)
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = crowd
	drawn.name = "Paint"
	if title in FLAT:
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if title == "Tower":
		OccluderFade.convert_mesh(crowd.mesh)
		body.input_ray_pickable = false  # Its card and the grip behind it have boxes of their own.
	body.add_child(drawn)


func _rim() -> void:
	var steps := Piece.new(HullabalooTown.GROUND)
	steps.stop(Vector3(0, 0.2, 0), Vector3(2.18, 0.4, 1.8))
	steps.box(Vector3(0, 0.16, 0), Vector3(2.18, 0.32, 1.8), HullabalooTown.RUST)
	steps.box(Vector3(0, 0.38, 0), Vector3(2.19, 0.04, 1.82), HullabalooTown.GROUND_HIGH)
	var arcs: Array[Transform3D] = []
	for i: int in 13:
		if i == 6:
			continue
		var angle := -121.0 + i * 7.5
		arcs.append(HullabalooTown._stand(MIDDLE + Vector2.from_angle(deg_to_rad(angle)) * 15, angle + 90))
	_place("Terraces", steps, arcs)
	# The town's own crags. Their walls are their own faces, so one bumps into just what one sees.
	var found: Dictionary = HullabalooTown.model("rocks")
	var kinds: Array[String] = ["far_spire", "crag_spire", "crag_mesa"]
	for kind: int in 3 if not found.is_empty() else 0:
		var rocks: Array[Transform3D] = []
		for i: int in range(kind, CRAGS.size(), 3):
			var crag := CRAGS[i]
			rocks.append(HullabalooTown._stand(MIDDLE + Vector2.from_angle(deg_to_rad(crag.x)) * 16.2, crag.x * 3, Vector3.ONE * crag.y))
		var mesh: Mesh = found[kinds[kind]]["mesh"]
		_set_down("Crags%d" % kind, mesh, [mesh.create_trimesh_shape()], [Transform3D.IDENTITY], rocks)
	var floor_kit := Piece.new(HullabalooTown.GROUND)
	floor_kit.slab(4.1, 0.036, HullabalooTown.FLOOR_ROSE.darkened(0.3), 0.04, 36)
	for i: int in 7:
		var angle := 0.42 + i * 1.91
		floor_kit.dome(Vector3(cos(angle), 0, sin(angle)) * 3.28, 0.24 + i * 0.03, 0.22, HullabalooTown.RUST, 8, 3)
	_place("Bowl", floor_kit, [HullabalooTown._stand(DENT)])
	for kind: int in 3:
		var lip := Piece.new(HullabalooTown.GROUND)
		var h := 0.54 + 0.17 * kind
		lip.block(Vector3(0, h / 2, 0), Vector3(1.92, h, 1.14), HullabalooTown.RUST)
		lip.box(Vector3(0, h - 0.08, 0), Vector3(1.94, 0.17, 1.18), HullabalooTown.GROUND_HIGH if kind else HullabalooTown.ORANGE)
		var lumps: Array[Transform3D] = []
		for i: int in range(kind, 16, 3):
			if i in [7, 8, 11, 12]:
				continue
			var angle := (i + 0.5) * 22.5
			lumps.append(HullabalooTown._stand(DENT + Vector2.from_angle(deg_to_rad(angle)) * (4.1 + 0.08 * kind), angle + 90))
		_place("Rim%d" % kind, lip, lumps)


func _landmarks(town: HullabalooTown) -> void:
	var star := Piece.new(HullabalooTown.GROUND)
	for roll: float in [-60, 60, 0]:
		star.block(Vector3(0, 1.5, 0), Vector3(0.46, 3, 0.38), HullabalooTown.MUSTARD, roll)
		star.box(Vector3(0, 1.5, 0.2), Vector3(0.28, 2.84, 0.06), HullabalooTown.CREAM, 0, 0, 0, Vector3(0, 0, roll))
	star.can(Vector3(0, 1.5, 0.16), 0.36, 0.14, HullabalooTown.MAGENTA, 0.035, 16, 0, HullabalooTown.MUSTARD, 1, Vector3(90, 0, 0))
	_place("Star", star, [HullabalooTown._stand(GATE)])
	# Face the narrow end into the sun. The top ends over the middle, so
	# the last ray starts there instead of another 1.8 meters out.
	var tower := Piece.new(HullabalooTown.GROUND)
	tower.block(Vector3(0, 4.95, 0), Vector3(3.56, 9.9, 3.56), HullabalooTown.TEAL)
	tower.block(Vector3(0.89, 10.95, 0), Vector3(1.78, 2.1, 3.56), HullabalooTown.CREAM)
	for y: float in [0.3, 1, 6, 9.7]:
		tower.box(Vector3(0, y, 0), Vector3(3.6, 0.26, 3.6), HullabalooTown.MUSTARD if y == 1 else HullabalooTown.CREAM)
	tower.box(Vector3(0.9, 11.7, 0), Vector3(1.8, 0.24, 3.6), HullabalooTown.MAGENTA)
	tower.box(Vector3(0, 8, 1.78), Vector3(3.54, 1.48, 0.04), HullabalooTown.MAGENTA)
	var face := HullabalooTown._stand(TOWER, HullabalooHub.SUN_DEG.y - HullabalooTown.TURN_DEG - 90)
	_place("Tower", tower, [face])
	var words := town._words("1200 TALL*", face * Vector3(0, 8, 1.81), 51, HullabalooTown.CREAM, self)
	words.basis = face.basis
	var pole := Piece.new(HullabalooTown.GROUND)
	pole.block(Vector3(0, 0.75, 0), Vector3(0.12, 1.5, 0.12), HullabalooTown.CREAM)
	for i: int in 3:
		pole.can(Vector3.UP * (0.5 * i), 0.092, 0.25, HullabalooTown.MAGENTA, 0.01, 8)
	_place("Pole", pole, [HullabalooTown._stand(POLE)])


func _signs(town: HullabalooTown) -> void:
	var written: Array[Transform3D] = []
	var scrawled: Array[Transform3D] = []
	for row: int in 4:
		for col: int in 6:
			var at := Vector2(7 + col * 2, -41.5 - row * 2.5) if col < 3 else Vector2(9 + col * 2, -43.5 - row * 2)
			var index := READ.find(at + Vector2.UP)
			if index >= 0:
				written.append(HullabalooTown._stand(at))
				var label := town._words(NOTES[index], HullabalooTown.spot_in(at, 0.95) + Vector3.BACK * 0.112, 32, HullabalooTown.INK, self)
				label.pixel_size = 0.0078
				label.width = 232
				label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			else:
				var drift := -0.8 if col == 5 and row == 0 else sin(col + row) * 0.24
				scrawled.append(HullabalooTown._stand(at + Vector2(0, drift), 5 + 8 * cos(col * row)))
	for wide: bool in [true, false]:
		var size := Vector2(1.94, 0.86) if wide else Vector2(1.66, 0.64)
		var middle := 0.9 if wide else 0.79
		var board := Piece.new(HullabalooTown.GROUND)
		board.block(Vector3(0, 0.28, 0), Vector3(0.14, 0.56, 0.14), HullabalooTown.WOOD)
		board.block(Vector3(0, middle, 0), Vector3(size.x, size.y, 0.16), HullabalooTown.MUSTARD)
		board.front(Vector3(0, middle, 0.09), size - Vector2(0.12, 0.12), HullabalooTown.CREAM)
		if not wide:
			board.squiggle()
		_place("Written" if wide else "Scrawled", board, written if wide else scrawled)


func _booth() -> void:
	var hut := Piece.new(HullabalooTown.GROUND)
	hut.block(Vector3(0, 1.6, -0.8), Vector3(4.4, 3.2, 0.2), HullabalooTown.TEAL)
	hut.block(Vector3(0, 3.12, 0), Vector3(4.6, 0.24, 2.1), HullabalooTown.CREAM)
	for side: float in [-1, 1]:
		hut.block(Vector3(2.1 * side, 1.5, 0), Vector3(0.2, 3, 1.8), HullabalooTown.MAGENTA)
	for i: int in 11:
		hut.box(Vector3((i - 5) * 0.42, 3.1, 0), Vector3(0.42, 0.38, 2.2), HullabalooTown.MAGENTA if i % 2 else HullabalooTown.CREAM)
	hut.block(Vector3(0, 0.25, 0), Vector3(3.2, 0.5, 0.72), HullabalooTown.WOOD)
	hut.box(Vector3(0, 0.46, 0), Vector3(3.3, 0.13, 0.78), HullabalooTown.MUSTARD)
	_place("Booth", hut, [HullabalooTown._stand(BOOTH)])
	# Three depths of brim, three crowns. The pegs sit behind the bands.
	var hats := Piece.new(HullabalooTown.GROUND)
	var colors: Array[Color] = [HullabalooTown.PLUM, HullabalooTown.ORANGE, HullabalooTown.MUSTARD,
		HullabalooTown.MAGENTA, HullabalooTown.SAGE, HullabalooTown.TEAL, HullabalooTown.INK, HullabalooTown.RUST, HullabalooTown.CREAM]
	for i: int in 9:
		var brim := 0.27 + (i % 3) * 0.055
		var at := Vector3(1.25 * (i % 3 - 1), 0.84 + 0.66 * (i / 3), -0.34)
		var crown := Vector2([0.26, 0.16, 0.02][i / 3], 0.29 + 0.06 * (i / 3))
		hats.drum(at + Vector3.UP * 0.16, 0.24, 0.32)
		hats.rod(at + Vector3(0, 0.1, -0.38), at + Vector3.UP * 0.1, 0.045, HullabalooTown.WOOD, 4)
		hats.lathe(at, PackedVector2Array([Vector2(brim, 0), Vector2(brim, 0.06), Vector2(0.23, 0.06), Vector2(0.23, 0.13), crown, Vector2(0, crown.y)]),
			colors[i], [colors[i], colors[i], HullabalooTown.INK if i % 2 else HullabalooTown.CREAM, colors[i]], 8)
	_place("Hats", hats, [HullabalooTown._stand(BOOTH)])


## The ways the footprints go, each from point to point. Nothing solid stands in one.
static func trails() -> Array[Array]:
	return [
		[Vector2(11, -26), SPOTS["Star Gate"], Vector2(11.2, -35.7), SPOTS["The Photo Booth"]],
		[Vector2(17, -25), Vector2(17, -32), DENT, Vector2(28, -43), Vector2(27, -47.5), SPOTS["The Tower"], Vector2(21, -51), Vector2(13, -51), SPOTS["Field of Small Signs"]],
		[SPOTS["Star Gate"], Vector2(13.4, -35), Vector2(16.5, -35.4), BY_POLE, Vector2(22, -36), Vector2(22, -32)],
		[SPOTS["Star Gate"], Vector2(12.5, -39), SPOTS["Field of Small Signs"]]]


func _trail() -> void:
	var found: Dictionary = HullabalooTown.model("ground")
	if found.is_empty():
		return
	var prints: Array[Transform3D] = []
	for route: Array in trails():
		for i: int in range(1, route.size()):
			var a: Vector2 = route[i - 1]
			var b: Vector2 = route[i]
			var n := ceili(a.distance_to(b) / 1.2)
			for j: int in n:
				prints.append(HullabalooTown._stand(a.lerp(b, (j + 0.5) / n), j * 97, Vector3(0.88 + (j % 3) * 0.1, 1, 1), 0.01))
	_loose("Trail", found["steps"]["mesh"], prints)
	var pits: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	var stones: Array[Transform3D] = []
	for i: int in PATCHES.size():
		var at := PATCHES[i]
		var size := 0.7 + (i % 4) * 0.16
		pits.append(HullabalooTown._stand(at, i * 50, Vector3(size, 1, size), 0.021))
		var beside := Vector2.from_angle(i * 2.4)
		stones.append(HullabalooTown._stand(at + beside.orthogonal() * (size + 0.3), i * 35, Vector3.ONE * (0.42 + (i % 4) * 0.08)))
		if i % 2:
			continue
		pebbles.append(HullabalooTown._stand(at + beside * (size + 0.55), i * 70, Vector3.ONE * (0.8 + (i % 3) * 0.2), 0.02))
		tufts.append(HullabalooTown._stand(at - beside * (size + 0.3), i * 110, Vector3.ONE * (0.64 + (i % 3) * 0.07)))
	_loose("Craters", found["craterlet"]["mesh"], pits)
	_loose("Pebbles", found["pebbles"]["mesh"], pebbles)
	_loose("Tufts", found["tuft"]["mesh"], tufts)
	var rocks: Dictionary = HullabalooTown.model("rocks")
	if not rocks.is_empty():
		_loose("Stones", rocks["stone"]["mesh"], stones)


## Things too low to stop anyone.
func _loose(title: String, mesh: Mesh, places: Array[Transform3D]) -> void:
	_set_down(title, mesh, [], [], places)


## The field has a deeper floor of its own, as the town has, with paler slabs lying on it.
func _floor() -> void:
	var base := Piece.new(HullabalooTown.GROUND)
	base.slab(16.9, 0.008, HullabalooTown.FLOOR_ROSE.darkened(0.12), 0.16, 72)
	_place("Floor", base, [HullabalooTown._stand(MIDDLE)])
	var pale := Piece.new(HullabalooTown.GROUND)
	pale.slab(1, 0.02, HullabalooTown.GROUND, 0.3, 22)
	var lying: Array[Transform3D] = []
	for slab: Vector3 in SLABS:
		lying.append(HullabalooTown._stand(Vector2(slab.x, slab.y), slab.x * 60, Vector3(slab.z, 1, slab.z * 0.8)))
	_place("Slabs", pale, lying)


## Past the edge the ground climbs in two ragged shelves, then goes on with the town's own rocks.
## Nobody gets there, so these stop nobody.
func _beyond() -> void:
	var shelves := Piece.new(HullabalooTown.GROUND)
	shelves.shelf(170, 420, RADIUS_M + 0.4, 23.4, 0, 0.5, HullabalooTown.RUST, HullabalooTown.GROUND_HIGH)
	shelves.shelf(177, 292, 19.2, 22.2, 0.5, 1.0, HullabalooTown.ORANGE, HullabalooTown.GROUND_HIGH.lerp(HullabalooTown.CREAM, 0.35))
	shelves.shelf(304, 412, 19.4, 22.0, 0.5, 1.15, HullabalooTown.ORANGE, HullabalooTown.GROUND_HIGH.lerp(HullabalooTown.CREAM, 0.35))
	_place("Shelves", shelves, [HullabalooTown._stand(MIDDLE)])
	var low := Piece.new(HullabalooTown.GROUND)
	low.slab(1, 0.4, HullabalooTown.GROUND_HIGH, 0.35, 16)
	var steps: Array[Transform3D] = []
	var rocks: Dictionary[String, Array] = {"far_mesa": [], "far_spire": []}
	var rng := RandomNumberGenerator.new()
	rng.seed = 602
	for i: int in 28:
		var out := rng.randf_range(27, 47)
		var at := MIDDLE + Vector2.from_angle(deg_to_rad(168 + i * 9.2)) * out
		var size := rng.randf_range(0.8, 2.3)
		if at.length() < 38 + size:
			continue
		if i % 3 == 0:
			steps.append(HullabalooTown._stand(at, i * 40, Vector3(size * 2, 1, size * 1.5)))
		else:
			rocks["far_mesa" if i % 2 else "far_spire"].append(HullabalooTown._stand(at, i * 77, Vector3.ONE * size))
	for i: int in 5:
		var at := MIDDLE + Vector2.from_angle(deg_to_rad(-38 + i * 16)) * (29.5 + i % 2 * 5)
		steps.append(HullabalooTown._stand(at, i * 65, Vector3(3.4 - i % 2, 1, 2.2)))
	_place("Steps", low, steps)
	var found: Dictionary = HullabalooTown.model("rocks")
	for kind: String in rocks if not found.is_empty() else {}:
		var where: Array[Transform3D] = []
		where.assign(rocks[kind])
		_loose(kind.to_pascal_case(), found[kind]["mesh"], where)


# Share the wire's paint surface so only the lettering needs separate draws.
func inscription(parent: Node3D, kit: MoonKit, pick: String, tip: Vector2) -> Array[Label3D]:
	var labels: Array[Label3D] = []
	if pick == "found":
		return labels
	if pick == "":
		kit.box(HullabalooTown.spot_in(tip, 0.032), Vector3(1.1, 0.04, 0.62), HullabalooTown.MUSTARD)
		return labels
	var town := get_parent() as HullabalooTown
	var face: Transform3D = copies["Tower"][0]
	var turn: float = rad_to_deg(face.basis.get_euler().y)
	var stamp := face * Vector3(0, 3.7, 1.82)
	kit.can(stamp, 1.34, 0.07, HullabalooTown.CREAM, 0.02, 28, 0, HullabalooTown.CREAM, 0, Vector3(90, turn, 0))
	kit.can(stamp + face.basis.z * 0.07, 1.22, 0.04, HullabalooTown.MAGENTA, 0.01, 28, 0, HullabalooTown.MAGENTA, 0, Vector3(90, turn, 0))
	var seal: Label3D = town._words("CHECKED.\n3 TIMES.", stamp + face.basis.z * 0.13, 44, HullabalooTown.CREAM, parent)
	seal.basis = face.basis
	labels.append(seal)
	if pick == "paint":
		kit.box(face * Vector3(0, 6.57, 1.83), Vector3(3.56, 1.18, 0.08), HullabalooTown.MAGENTA, 0.02, turn)
		var paint: Label3D = town._words("CENTIMETERS,\nAND PROUD", face * Vector3(0, 6.57, 1.89), 42, HullabalooTown.CREAM, parent)
		paint.basis = face.basis
		labels.append(paint)
	else:
		var at := face * Vector3(0, 0.6, 2.06)
		kit.box(at, Vector3(3.5, 1.2, 0.12), HullabalooTown.CREAM, 0.04, turn)
		var note: Label3D = town._words("*centimeters.", at + face.basis.z * 0.08, 50, HullabalooTown.INK, parent)
		note.basis = face.basis
		labels.append(note)
	return labels
