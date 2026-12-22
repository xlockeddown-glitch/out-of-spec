class_name TankSilk
extends RefCounted
## The silk in a tank: the web in its back left corner, which thickens until there is a spool's worth, and
## the mat a tarantula lies on to molt. Plain shapes; Terrarium says when. Every number is a [PLACEHOLDER].

const COLOR := Color(0.93, 0.92, 0.88)
## Where the web starts, high in the corner, and where its long threads end: in half shares of the
## tank's inside from its middle, and in height over the floor. Inside the round glass of the cute look.
const TOP := Vector3(-0.34, 0.9, -0.34)
const ENDS: Array[Vector3] = [Vector3(0.2, 0.72, -0.78), Vector3(-0.2, 0.34, -0.9), Vector3(-0.6, 0.14, -0.6),
	Vector3(-0.88, 0.34, -0.2), Vector3(-0.8, 0.72, 0.2)]
## How much farther out the square tanks' glass is.
const SQUARE: float = 1.25
## Rows of short threads between the long ones.
const ROWS: int = 3
const THREADS: int = 5 + ROWS * 4
const THICK_M: float = 0.007
## A mat's radius in her leg spans, and its height in metres.
const MAT_SPANS: float = 0.52
const MAT_M: float = 0.012


static func _material() -> StandardMaterial3D:
	var silk := StandardMaterial3D.new()
	silk.albedo_color = COLOR
	silk.roughness = 0.9
	return silk


## The web's threads in the tank's parent, in the order she spins them.
static func threads(tank: ModelSlot) -> Array[Transform3D]:
	var half: Vector3 = TankRoom.inside(tank) * Vector3(0.5, 1.0, 0.5)
	if not CuteLook.enabled() or tank.model_path.ends_with("/sentinel_crib.glb"):
		half *= Vector3(SQUARE, 1.0, SQUARE)
	var middle: Vector3 = tank.position + Vector3(0.0, TankRoom.floor_y(tank), 0.0)
	var corner: Vector3 = middle + TOP * half
	var ends := PackedVector3Array()
	for end: Vector3 in ENDS:
		ends.append(middle + end * half)
	var out: Array[Transform3D] = []
	for end: Vector3 in ends:
		out.append(_thread(corner, end))
	for row: int in ROWS:
		var along: float = (row + 1.0) / (ROWS + 0.4)
		for i: int in ends.size() - 1:
			out.append(_thread(corner.lerp(ends[i], along), corner.lerp(ends[i + 1], along)))
	return out


## The whole web. Show part of it with thicken().
static func web(tank: ModelSlot) -> MultiMeshInstance3D:
	var all: Array[Transform3D] = threads(tank)
	var strand := BoxMesh.new()
	strand.size = Vector3(THICK_M, THICK_M, 1.0)
	strand.material = _material()
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = strand
	mesh.instance_count = all.size()
	for i: int in all.size():
		mesh.set_instance_transform(i, all[i])
	var out := MultiMeshInstance3D.new()
	out.name = "Web"
	out.multimesh = mesh
	thicken(out, 0)
	return out


## How many threads there are at this progress, 0.0 to 1.0.
static func spun(progress: float) -> int:
	return clampi(floori(progress * THREADS + 0.001), 0, THREADS)


static func thicken(of_web: MultiMeshInstance3D, count: int) -> void:
	of_web.visible = count > 0
	of_web.multimesh.visible_instance_count = count


static func _thread(from: Vector3, to: Vector3) -> Transform3D:
	var along: Vector3 = to - from
	return Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.normalized().y) < 0.99 else Vector3.RIGHT)
		* Basis.from_scale(Vector3(1.0, 1.0, along.length())), (from + to) / 2.0)


## The mat, for one of this leg span. Its top is at its own origin.
static func mat(span: float) -> MeshInstance3D:
	var sheet := CylinderMesh.new()
	sheet.top_radius = span * MAT_SPANS
	sheet.bottom_radius = span * MAT_SPANS
	sheet.height = MAT_M
	sheet.radial_segments = 8
	sheet.rings = 0
	sheet.material = _material()
	var out := MeshInstance3D.new()
	out.name = "MoltMat"
	out.mesh = sheet
	return out
