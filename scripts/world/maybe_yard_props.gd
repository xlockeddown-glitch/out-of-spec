class_name MaybeYardProps
extends RefCounted
## The things in the Test Yard (slice 604), one function each, so slice 623 can swap the art of
## one without touching the rest. Each returns a node with its middle on the floor. A piece that
## stops a walker is a group of its own: its drawn parts and the solid that fits them.
## Sizes and colors are [PLACEHOLDER].

const CREAM := Color("#fff0ce")
const WOOD := Color("#935435")
const BRICK := Color("#c9705a")
const BRASS := Color("#e7aa47")
const TEAL := Color("#369c98")
const STEEL := Color("#9fb0b4")
const RUST := Color("#a8603c")
const CLOUD := Color("#8d9bb8")
const RED := Color("#c34843")
const INK := Color("#453443")
const LAMP := Color("#ffb35c")
const SOLID_M: float = 1.6  ## Tall enough that nobody hops over.
const PLANS: Dictionary[String, String] = {
	"plan_umbrella": "SHOE UMBRELLA", "plan_ladder": "LADDER FOR ONE LEG", "plan_silence": "A LOUDER SILENCE",
}


static var _sphere: SphereMesh
static var _drums: Dictionary[Vector3, CylinderMesh] = {}


static func _part(into: Node3D, mesh: Mesh, at: Vector3, tint: Color, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := TunnelLook.part(mesh, at, TunnelLook.flat_mat(tint), turn)
	into.add_child(part)
	return part


static func box(into: Node3D, at: Vector3, size: Vector3, tint: Color, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return _part(into, CuteLook.box_mesh(size), at, tint, turn)


static func ball(into: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if _sphere == null:
		_sphere = TunnelLook.sphere(0.5)
		_sphere.radial_segments = 14
		_sphere.rings = 7
	var part := _part(into, _sphere, at, tint)
	part.scale = size
	return part


## `top` is the radius at the upper end, when it differs.
static func drum(into: Node3D, at: Vector3, radius: float, height: float, tint: Color, turn: Vector3 = Vector3.ZERO, top: float = -1.0) -> MeshInstance3D:
	var key := Vector3(radius, height, top)
	if not _drums.has(key):
		var mesh := TunnelLook.cylinder(radius, height)
		mesh.top_radius = radius if top < 0.0 else top
		mesh.radial_segments = 16 if radius > 0.3 else 8
		mesh.rings = 0
		_drums[key] = mesh
	return _part(into, _drums[key], at, tint, turn)


static func _glow(part: MeshInstance3D, tint: Color, energy: float) -> void:
	part.material_override = TunnelLook.glow_mat(tint, energy)


## Two eyes that look along +Z.
static func _eyes(into: Node3D, at: Vector3, apart: float, size: float) -> void:
	for side: float in [-1.0, 1.0]:
		ball(into, at + Vector3(side * apart, 0, 0), Vector3(size, size * 1.3, size * 0.5), INK)


static func _group(into: Node3D, named: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var group := Node3D.new()
	group.name = named
	group.position = at
	into.add_child(group)
	return group


static func _solid(into: Node3D, form: Shape3D) -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = form
	shape.position = Vector3.UP * SOLID_M * 0.5
	body.add_child(shape)
	into.add_child(body)


static func solid_box(into: Node3D, wide: float, deep: float) -> void:
	var form := BoxShape3D.new()
	form.size = Vector3(wide, SOLID_M, deep)
	_solid(into, form)


static func solid_drum(into: Node3D, radius: float) -> void:
	var form := CylinderShape3D.new()
	form.radius = radius
	form.height = SOLID_M
	_solid(into, form)


static func words(into: Node3D, text: String, at: Vector3, tint: Color, pixel: float, turn: Vector3 = Vector3.ZERO) -> Label3D:
	var label := Label3D.new()
	label.text = PlayerText.glue(text)
	label.font_size = 64
	label.pixel_size = pixel
	label.outline_size = 0
	label.modulate = tint
	label.position = at
	label.rotation_degrees = turn
	into.add_child(label)
	return label


# --- The four spots -----------------------------------------------------------------

## A round oven that looks worried, with a mast for its cloud.
static func cloud_oven() -> Node3D:
	var root := Node3D.new()
	root.name = "CloudOven"
	var oven := _group(root, "Oven")
	drum(oven, Vector3(0, 0.2, 0), 1.2, 0.4, BRICK, Vector3.ZERO, 1.12)
	ball(oven, Vector3(0, 0.95, 0), Vector3(2.25, 2.2, 2.25), CREAM)
	drum(oven, Vector3(0, 0.95, 0.95), 0.66, 0.34, BRASS, Vector3(90, 0, 0))
	_glow(drum(oven, Vector3(0, 0.95, 1.0), 0.52, 0.34, LAMP, Vector3(90, 0, 0)), LAMP, 1.1)
	_eyes(oven, Vector3(0, 1.72, 0.76), 0.24, 0.17)
	for side: float in [-1.0, 1.0]:
		box(oven, Vector3(side * 0.24, 1.9, 0.66), Vector3(0.24, 0.05, 0.1), WOOD, Vector3(0, 0, side * -20.0))
	drum(oven, Vector3(0.55, 2.1, -0.4), 0.16, 0.7, BRICK, Vector3(0, 0, -9))
	drum(oven, Vector3(-0.72, 2.0, -0.7), 0.06, 3.7, WOOD, Vector3(0, 0, 4))
	box(oven, Vector3(-0.42, 3.8, -0.4), Vector3(1.3, 0.1, 0.1), WOOD, Vector3(0, -45, 0))
	solid_drum(oven, 1.18)
	return root


## The small cloud over the oven. It hangs from its own middle, which is what it swings on.
static func storm_cloud() -> Node3D:
	var root := Node3D.new()
	root.name = "StormCloud"
	drum(root, Vector3(0, -0.3, 0), 0.015, 0.6, INK)
	for lump: Array in [[Vector3(0, -0.85, 0), 0.8], [Vector3(-0.42, -0.95, 0.03), 0.58], [Vector3(0.44, -0.93, 0), 0.62],
			[Vector3(0.14, -0.72, -0.12), 0.6], [Vector3(-0.18, -0.98, 0.2), 0.5]]:
		ball(root, lump[0], Vector3(lump[1], lump[1] * 0.75, lump[1] * 0.8), CLOUD)
	_eyes(root, Vector3(0.05, -0.86, 0.35), 0.13, 0.09)
	for side: float in [-1.0, 1.0]:
		box(root, Vector3(0.05 + side * 0.14, -0.74, 0.35), Vector3(0.15, 0.03, 0.05), INK, Vector3(0, 0, side * -22.0))
	box(root, Vector3(0.05, -1.0, 0.42), Vector3(0.13, 0.03, 0.04), INK)
	return root


## Two tubs side by side, and the rack of what went in.
static func dip_baths() -> Node3D:
	var root := Node3D.new()
	root.name = "DipBaths"
	for hot: int in 2:
		var tint: Color = RED if hot == 1 else TEAL
		var tub := _group(root, "HotTub" if hot == 1 else "WarmTub", Vector3(hot * 2.4 - 1.2, 0, 0))
		drum(tub, Vector3(0, 0.42, 0), 0.78, 0.8, tint, Vector3.ZERO, 0.94)
		drum(tub, Vector3(0, 0.8, 0), 0.98, 0.12, CREAM)
		drum(tub, Vector3(0, 0.84, 0), 0.82, 0.08, tint.lightened(0.55))
		_eyes(tub, Vector3(0, 0.55, 0.86), 0.2, 0.13)
		box(tub, Vector3(0, 0.34, 0.82), Vector3(0.24 if hot == 1 else 0.12, 0.05, 0.08), INK, Vector3(0, 0, 14.0 * hot))
		box(tub, Vector3(0, 1.0, -0.82), Vector3(0.1, 1.5, 0.1), WOOD)
		var tilt := Vector3(0, 0, 5.0 - hot * 9.0)
		box(tub, Vector3(0, 1.62, -0.8), Vector3(1.1, 0.46, 0.08), CREAM, tilt)
		words(tub, "100 °C" if hot == 1 else "20 °C", Vector3(0, 1.62, -0.75), INK, 0.0042, tilt)
		solid_drum(tub, 0.98)
	var rack := _group(root, "Rack", Vector3(-3.1, 0, -0.3))
	for side: float in [-1.0, 1.0]:
		box(rack, Vector3(side * 0.42, 0.6, 0), Vector3(0.1, 1.2, 0.45), WOOD, Vector3(0, 0, side * 3.0))
	for shelf: int in 2:
		box(rack, Vector3(0, 0.45 + shelf * 0.5, 0), Vector3(0.86, 0.06, 0.45), WOOD)
		for sample: int in 3:
			var tint: Color = [TEAL, BRASS, RED, CLOUD, CREAM, RUST][shelf * 3 + sample]
			drum(rack, Vector3(sample * 0.26 - 0.26, 0.6 + shelf * 0.5, 0.05), 0.09, 0.24, tint, Vector3(0, 0, sample * 6.0 - 5.0), 0.07)
	solid_box(rack, 0.95, 0.46)
	return root


## The little handles and pastries share a lighter mesh so both clouds still fit.
static var _small: SphereMesh

static func _bead(into: Node3D, at: Vector3, size: Vector3, tint: Color) -> void:
	if _small == null:
		_small = TunnelLook.sphere(0.5)
		_small.radial_segments = 8
		_small.rings = 3
	_part(into, _small, at, tint).scale = size


## Keep the paint and tea together, so the cups move with the spokes after the catch.
static func tea_tray() -> Node3D:
	var root := Node3D.new()
	root.name = "TeaTray"
	var leg: Node3D = _group(root, "Pedestal")
	drum(leg, Vector3.UP * 0.11, 0.68, 0.22, TEAL, Vector3.ZERO, 0.43)
	drum(leg, Vector3.UP * 0.5, 0.25, 0.7, RUST, Vector3.ZERO, 0.16)
	solid_drum(leg, 1.09)
	var top: Node3D = _group(leg, "Top", Vector3.UP * 0.94)
	ball(top, Vector3.DOWN * 0.09, Vector3(2.18, 0.28, 2.18), BRASS)
	drum(top, Vector3.ZERO, 1.01, 0.12, CREAM)
	drum(top, Vector3.UP * 0.06, 0.97, 0.02, TEAL.lerp(CREAM, 0.64)).name = "Blur"
	var paint: Node3D = _group(top, "Spokes")
	var stripe := PlaneMesh.new()
	stripe.size = Vector2(0.96, 0.09)
	for i: int in TrayQuest.SPOKES:
		var angle: float = TAU * i / TrayQuest.SPOKES
		_part(paint, stripe, Vector3(0.49, 0.066, 0).rotated(Vector3.UP, angle), TEAL, Vector3(0, rad_to_deg(angle), 0))
	var tea: Node3D = _group(top, "Tea", Vector3.UP * 0.08)
	_bead(tea, Vector3(0, 0.24, 0), Vector3(0.58, 0.5, 0.56), BRICK)
	drum(tea, Vector3(0, 0.46, 0), 0.19, 0.07, BRASS, Vector3.ZERO, 0.1)
	_bead(tea, Vector3(0, 0.54, 0), Vector3.ONE * 0.14, TEAL)
	drum(tea, Vector3(0.32, 0.33, 0), 0.11, 0.36, BRICK, Vector3(0, 0, -45), 0.06)
	_bead(tea, Vector3(-0.29, 0.31, 0), Vector3(0.27, 0.28, 0.09), BRASS)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(0.56 * side, 0.1, 0.34)
		drum(tea, at, 0.1, 0.2, TEAL, Vector3.ZERO, 0.15)
		drum(tea, at + Vector3.UP * 0.1, 0.12, 0.01, WOOD)
		_bead(tea, at + Vector3.RIGHT * 0.15, Vector3(0.12, 0.13, 0.07), TEAL)
	drum(tea, Vector3(0, 0.02, -0.63), 0.27, 0.04, RUST)
	for x: float in [-0.11, 0.11]:
		_bead(tea, Vector3(x, 0.11, -0.63), Vector3(0.21, 0.15, 0.23), BRASS)
	JoinedParts.solid(tea)
	var lamp: Node3D = _group(root, "Lamp", Vector3.RIGHT * 2.9)
	drum(lamp, Vector3.UP * 0.12, 0.42, 0.24, TEAL, Vector3.ZERO, 0.32)
	drum(lamp, Vector3.UP * 0.9, 0.11, 1.4, BRASS)
	solid_drum(lamp, 0.42)
	var face: Node3D = _group(lamp, "Face", Vector3.UP * 1.62)
	face.rotation_degrees = Vector3(-30, 45, 0)
	_glow(ball(face, Vector3.ZERO, Vector3(1.08, 1.06, 0.84), LAMP), LAMP, 1.1)
	for x: float in [-0.15, 0.15]:
		_bead(face, Vector3(x, 0.16, 0.39), Vector3(0.09, 0.12, 0.05), INK)
	_bead(face, Vector3(0, -0.12, 0.38), Vector3(0.8, 0.48, 0.16), CREAM)
	words(face, "", Vector3(0, -0.12, 0.47), INK, 0.006).name = "Dial"
	var crumbs: Node3D = _group(root, "Crumbs")
	_bead(crumbs, Vector3.UP * 0.1, Vector3(0.38, 0.23, 0.35), BRASS)
	for i: int in 5:
		drum(crumbs, Vector3(0.19 + i * 0.035, 0.04, 0).rotated(Vector3.UP, i * 2.4), 0.06, 0.08, RUST)
	return root


## A kitchen for thimbles: one long counter with all a cook needs on it, very small.
static func thimble_stove() -> Node3D:
	var root := Node3D.new()
	root.name = "ThimbleStove"
	var counter := _group(root, "Counter")
	box(counter, Vector3(0, 0.36, 0), Vector3(5.0, 0.72, 0.5), TEAL)
	box(counter, Vector3(0, 0.76, 0), Vector3(5.2, 0.08, 0.56), CREAM)
	for door: int in 4:
		bead(counter, Vector3(door * 1.2 - 1.6, 0.45, 0.25), Vector3(0.09, 0.09, 0.06), BRASS)
	drum(counter, Vector3(0, 1.02, 0), 0.24, 0.44, RED, Vector3.ZERO, 0.2)
	drum(counter, Vector3(0, 1.26, 0), 0.22, 0.05, INK)
	_glow(bead(counter, Vector3(0, 0.98, 0.2), Vector3(0.2, 0.14, 0.08), LAMP), LAMP, 1.0)
	for side: float in [-1.0, 1.0]:
		bead(counter, Vector3(side * 0.07, 1.13, 0.21), Vector3(0.05, 0.065, 0.025), INK)
	drum(counter, Vector3(0.16, 1.55, -0.1), 0.04, 0.6, INK, Vector3(0, 0, 6))
	for pan: int in 5:
		drum(counter, Vector3(0.6 + pan * 0.36, 0.84, 0.05), 0.12 - pan * 0.014, 0.08, STEEL)
		box(counter, Vector3(0.6 + pan * 0.36, 0.86, 0.17), Vector3(0.03, 0.02, 0.16), INK)
	for shelf: int in 2:
		box(counter, Vector3(-1.5, 1.2 + shelf * 0.38, -0.12), Vector3(1.9, 0.05, 0.22), WOOD, Vector3(0, 0, 1.5 - shelf * 3.0))
		for at: int in 8:
			var tint: Color = [STEEL, BRASS, RED][(at + shelf) % 3]
			drum(counter, Vector3(at * 0.22 - 2.27, 1.3 + shelf * 0.38, -0.1), 0.065, 0.14, tint, Vector3.ZERO, 0.045)
	for side: float in [-1.0, 1.0]:
		box(counter, Vector3(-1.5 + side * 0.9, 1.2, -0.16), Vector3(0.06, 0.86, 0.1), WOOD)
	solid_box(counter, 5.2, 0.56)
	_table(root)
	return root


# Small round details on the stove and the string above it share a lighter mesh.
static var _small_sphere: SphereMesh

static func bead(into: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	if _small_sphere == null:
		_small_sphere = TunnelLook.sphere(0.5)
		_small_sphere.radial_segments = 8
		_small_sphere.rings = 2
	var part: MeshInstance3D = _part(into, _small_sphere, at, tint)
	part.scale = size
	return part


static func _table(root: Node3D) -> void:
	var table: Node3D = _group(root, "Table", Vector3(1.92, 0, 1.12))
	drum(table, Vector3.UP * 0.38, 0.31, 0.76, TEAL, Vector3.ZERO, 0.14)
	drum(table, Vector3.UP * 0.78, 0.53, 0.1, BRASS)
	drum(table, Vector3.UP * 0.85, 0.51, 0.06, CREAM)
	solid_drum(table, 0.53)
	for side: float in [-1.0, 1.0]:
		var cup: Node3D = _group(table, "Left" if side < 0 else "Right", Vector3(side * 0.18, 0.88, -side * 0.18))
		drum(cup, Vector3.UP * 0.1, 0.12, 0.2, TEAL if side < 0 else RED, Vector3.ZERO, 0.17)
		drum(cup, Vector3.UP * 0.21, 0.18, 0.035, BRASS)
		drum(cup, Vector3.UP * 0.23, 0.14, 0.01, Color("#b55021"))
	var stool: Node3D = _group(root, "Stool", Vector3(2.22, 0, 0.58))
	for side: float in [-1.0, 1.0]:
		drum(stool, Vector3(side * 0.34, 0.4, 0), 0.09, 0.8, WOOD)
	bead(stool, Vector3.UP * 0.82, Vector3(1.34, 0.24, 0.58), RED)
	solid_box(stool, 1.34, 0.58)
	var hook: Node3D = _group(root, "Hook", Vector3(-1.75, 1.66, 0.32))
	box(hook, Vector3.UP * 0.43, Vector3(1.82, 0.38, 0.06), CREAM)
	words(hook, SoupQuest.line("plate") % SoupQuest.HOOK, Vector3(0, 0.43, 0.04), INK, 0.004)
	drum(hook, Vector3(0, 0.25, 0), 0.05, 0.25, BRASS, Vector3(90, 0, 0))
	drum(hook, Vector3(0, -0.09, 0.09), 0.065, 0.69, CREAM)
	drum(hook, Vector3(0, -0.26, 0.15), 0.025, 0.35, RED)
	bead(hook, Vector3(0, -0.43, 0.1), Vector3.ONE * 0.2, RED)


# A ribbon of silk in the camera's plane. The letters use heavier thread.
static func _thread(web: Node3D, points: PackedVector2Array, width: float) -> void:
	for i: int in range(1, points.size()):
		var a := Vector3(points[i - 1].x, points[i - 1].y, 0)
		var b := Vector3(points[i].x, points[i].y, 0)
		var silk := QuadMesh.new()
		silk.size = Vector2(a.distance_to(b) + width * 0.55, width)
		_part(web, silk, (a + b) * 0.5, CREAM).rotation.z = (points[i] - points[i - 1]).angle()

static func review() -> Node3D:
	var web := Node3D.new()
	web.name = "Review"
	web.position = Vector3(10.28, 1.94, -10.43)
	web.rotation_degrees = Vector3(-35.264, 45, 0)
	var loop := PackedVector2Array()
	var rim := PackedVector2Array()
	for i: int in 13:
		var v: Vector2 = Vector2.from_angle(i * TAU / 12.0)
		loop.append(Vector2(-0.24, 0) + v * Vector2(0.16, 0.24))
		rim.append(v * Vector2(0.64, 0.42))
		if i % 2 == 0 and i < 12:
			_thread(web, [rim[i] * 0.75, rim[i] * 1.44], 0.018)
	_thread(web, rim, 0.018)
	_thread(web, loop, 0.047)
	_thread(web, [Vector2(0.09, -0.24), Vector2(0.09, 0.24)], 0.047)
	_thread(web, [Vector2(0.4, 0.24), Vector2(0.09, -0.02), Vector2(0.4, -0.24)], 0.047)
	var silk: MeshInstance3D = JoinedParts.solid(web)
	silk.material_override = TunnelLook.glow_mat(Color("#fff6e5"), 1.2)
	return web


# --- The heap, and what is off the ways ---------------------------------------------

## Machines that did not make it out of the yard.
static func machine_heap() -> Node3D:
	var root := Node3D.new()
	root.name = "MachineHeap"
	var boiler := _group(root, "Boiler", Vector3(-0.35, 0, -0.45))
	drum(boiler, Vector3(0, 0.72, 0), 0.7, 1.9, RUST, Vector3(0, 0, 90))
	for end: float in [-1.0, 1.0]:
		ball(boiler, Vector3(end * 0.95, 0.72, 0), Vector3(0.5, 1.4, 1.4), BRASS)
	drum(boiler, Vector3(-0.4, 1.45, 0), 0.14, 0.4, INK, Vector3(0, 0, 18), 0.24)
	solid_box(boiler, 2.4, 1.4)
	var robot := _group(root, "Robot", Vector3(1.15, 0, 0.35))
	# A round robot, sat down for good: one eye open, one shut, and a leg out in front.
	ball(robot, Vector3(0, 0.52, -0.05), Vector3(1.12, 1.08, 1.0), CLOUD)
	drum(robot, Vector3(0, 0.5, 0.4), 0.24, 0.16, CREAM, Vector3(90, 0, 0))
	drum(robot, Vector3(0, 0.5, 0.46), 0.05, 0.16, RED, Vector3(90, 0, 0))
	drum(robot, Vector3(0.03, 1.02, -0.05), 0.3, 0.12, BRASS, Vector3(0, 0, -8))
	ball(robot, Vector3(0.07, 1.34, -0.02), Vector3(0.86, 0.68, 0.74), CREAM)
	ball(robot, Vector3(-0.1, 1.4, 0.32), Vector3(0.2, 0.24, 0.1), INK)
	box(robot, Vector3(0.24, 1.32, 0.32), Vector3(0.2, 0.05, 0.06), INK, Vector3(0, 0, -16))
	box(robot, Vector3(0.05, 1.18, 0.35), Vector3(0.18, 0.04, 0.05), INK, Vector3(0, 0, -10))
	drum(robot, Vector3(0.2, 1.78, -0.05), 0.025, 0.36, INK, Vector3(0, 0, -24))
	ball(robot, Vector3(0.28, 1.96, -0.05), Vector3(0.17, 0.17, 0.17), RED)
	for side: float in [-1.0, 1.0]:
		drum(robot, Vector3(side * 0.5, 0.5, 0.15), 0.09, 0.62, STEEL, Vector3(-12, 0, side * 14.0))
		ball(robot, Vector3(side * 0.5, 0.17, 0.22), Vector3(0.24, 0.24, 0.24), BRASS)
		drum(robot, Vector3(side * 0.25, 0.14, 0.34), 0.12, 0.36, STEEL, Vector3(90, 0, side * 10.0), 0.15)
	solid_box(robot, 1.2, 1.1)
	var gears := _group(root, "Gears", Vector3(-0.45, 0, 1.05))
	for gear: int in 3:
		var wide: float = 0.8 - gear * 0.17
		var tint: Color = [BRASS, STEEL, RED][gear]
		var up: float = 0.14 + gear * 0.25
		drum(gears, Vector3(0, up, 0), wide - 0.08, 0.22, tint)
		for tooth: int in 8:
			var turn: float = TAU * tooth / 8.0
			box(gears, Vector3(cos(turn) * (wide - 0.1), up, sin(turn) * (wide - 0.1)), Vector3(0.2, 0.18, 0.2), tint, Vector3(0, -rad_to_deg(turn), 0))
	box(gears, Vector3(0.1, 1.15, 0.05), Vector3(0.07, 0.8, 0.07), WOOD, Vector3(0, 0, -6))
	box(gears, Vector3(0.14, 1.42, 0.12), Vector3(1.1, 0.46, 0.06), CREAM, Vector3(0, 0, -6))
	words(gears, "IT WORKED.\nONCE.", Vector3(0.14, 1.42, 0.16), INK, 0.0026, Vector3(0, 0, -6))
	solid_drum(gears, 0.8)
	return root


## A plate of scones on a stool, behind the oven since Tuesday.
static func scones() -> Node3D:
	var root := Node3D.new()
	root.name = "Scones"
	var stool := _group(root, "Stool")
	drum(stool, Vector3(0, 0.25, 0), 0.32, 0.5, WOOD, Vector3.ZERO, 0.24)
	drum(stool, Vector3(0, 0.53, 0), 0.34, 0.06, WOOD)
	drum(stool, Vector3(0, 0.58, 0), 0.24, 0.04, CREAM, Vector3.ZERO, 0.3)
	for scone: Vector3 in [Vector3(-0.11, 0.66, 0.05), Vector3(0.12, 0.66, 0.07), Vector3(0.01, 0.66, -0.12), Vector3(0.01, 0.77, 0.01)]:
		ball(stool, scone, Vector3(0.21, 0.14, 0.19), BRASS)
		ball(stool, scone + Vector3(0.02, 0.05, 0.02), Vector3(0.08, 0.05, 0.08), RUST)
	solid_drum(stool, 0.34)
	return root


## One plan on the left wall; it faces +X. The drawing is small shapes, not paint.
static func plan(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	root.rotation_degrees = Vector3(0, 90, 3.0 - PLANS.keys().find(id) * 3.0)
	box(root, Vector3(0, 1.45, -0.05), Vector3(1.6, 1.3, 0.08), WOOD)
	box(root, Vector3(0, 1.45, 0), Vector3(1.44, 1.14, 0.03), Color("#5f86ad"))
	match id:
		"plan_umbrella":
			box(root, Vector3(0.02, 1.33, 0.03), Vector3(0.5, 0.13, 0.03), CREAM)
			box(root, Vector3(-0.15, 1.44, 0.03), Vector3(0.18, 0.14, 0.03), CREAM)
			box(root, Vector3(-0.15, 1.6, 0.03), Vector3(0.03, 0.24, 0.02), CREAM)
			ball(root, Vector3(-0.15, 1.74, 0.03), Vector3(0.6, 0.2, 0.04), CREAM)
		"plan_ladder":
			box(root, Vector3(0, 1.58, 0.03), Vector3(0.05, 0.64, 0.03), CREAM, Vector3(0, 0, -8))
			for rung: int in 4:
				box(root, Vector3(0.05 + rung * 0.02, 1.36 + rung * 0.14, 0.03), Vector3(0.28, 0.04, 0.03), CREAM)
		"plan_silence":
			drum(root, Vector3(0, 1.58, 0.04), 0.09, 0.4, CREAM, Vector3(0, 0, 90), 0.2)
			for wave: int in 3:
				box(root, Vector3(-0.32 - wave * 0.1, 1.58, 0.03), Vector3(0.03, 0.2 + wave * 0.12, 0.02), CREAM)
	words(root, PLANS[id], Vector3(0, 1.06, 0.03), CREAM, 0.0016)
	box(root, Vector3(0.4, 1.76, 0.07), Vector3(0.5, 0.28, 0.02), CREAM, Vector3(0, 0, 14))
	words(root, "NO", Vector3(0.4, 1.76, 0.09), RED, 0.0042, Vector3(0, 0, 14))
	return root


# --- Ways in and out ------------------------------------------------------------------

## The door to the shed, from the yard. Faces +Z.
static func back_door() -> Node3D:
	var root := Node3D.new()
	root.name = "BackDoor"
	box(root, Vector3(0, 1.1, -0.12), Vector3(1.9, 2.3, 0.14), WOOD, Vector3(0, 0, 1.5))
	box(root, Vector3(0, 1.0, -0.04), Vector3(1.45, 2.0, 0.1), TEAL, Vector3(0, 0, 1.5))
	ball(root, Vector3(0.52, 1.0, 0.04), Vector3(0.14, 0.14, 0.14), BRASS)
	box(root, Vector3(0, 1.62, 0.02), Vector3(1.0, 0.36, 0.05), CREAM, Vector3(0, 0, -4))
	words(root, "TO THE SHED", Vector3(0, 1.62, 0.06), INK, 0.0021, Vector3(0, 0, -4))
	return root


## The way out: a low gate, so it hides nobody who stands behind it.
static func gate() -> Node3D:
	var root := Node3D.new()
	root.name = "Gate"
	for side: float in [-1.0, 1.0]:
		drum(root, Vector3(side * 0.95, 0.55, 0), 0.1, 1.1, WOOD, Vector3(0, 0, side * 4.0))
		ball(root, Vector3(side * 0.95, 1.13, 0), Vector3(0.26, 0.22, 0.26), BRASS)
	for slat: int in 5:
		box(root, Vector3(slat * 0.34 - 0.68, 0.48, 0), Vector3(0.22, 0.72 + 0.08 * (slat % 2), 0.07), TEAL if slat % 2 == 0 else CREAM)
	box(root, Vector3(0, 0.5, 0.06), Vector3(1.7, 0.42, 0.06), CREAM, Vector3(0, 0, 3))
	words(root, "TO THE PAD", Vector3(0, 0.5, 0.1), INK, 0.003, Vector3(0, 0, 3))
	return root


## The same gate from the farm: tall, shut, and with a solid. Faces +Z.
static func farm_gate() -> Node3D:
	var root := Node3D.new()
	root.name = "YardGate"
	for side: float in [-1.0, 1.0]:
		drum(root, Vector3(side * 1.05, 1.1, 0), 0.13, 2.2, WOOD)
		ball(root, Vector3(side * 1.05, 2.25, 0), Vector3(0.34, 0.3, 0.34), BRASS)
	for slat: int in 6:
		box(root, Vector3(slat * 0.36 - 0.9, 0.95, 0), Vector3(0.32, 1.7 + 0.12 * (slat % 2), 0.1), TEAL if slat % 2 == 0 else CREAM)
	box(root, Vector3(0, 1.3, 0.09), Vector3(1.8, 0.62, 0.07), CREAM, Vector3(0, 0, -3))
	words(root, MaybeYard.FARM_SIGN, Vector3(0, 1.3, 0.14), INK, 0.0026, Vector3(0, 0, -3))
	solid_box(root, 2.4, 0.3)
	return root
