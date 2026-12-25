class_name LabTowerKinds
extends RefCounted
## The four Lab Quarter comms towers (slice 317), one kind per pad so each reads apart by
## its outline, height and LED colour. Kind LATTICE is the existing voxel model
## (lab_quarter_antenna.glb); the others have models of their own (lab_quarter_<kind>.glb).
## If one of those is missing, a stand-in is built here from VOXEL_M cubes in the lab
## palette (grey-blue plate, slate, dark steel) with one LED colour each. Every kind stands
## inside the antenna footprint (FOOT_VOXELS square), base at 0, centred on the origin.
## From the spot index alone, so host and guest show the same towers; nothing saved or sent.
## All sizes and colours [PLACEHOLDER].

enum Kind { LATTICE, RADAR, MAST, RELAY }

const VOXEL_M: float = 0.15
const FOOT_VOXELS: int = 10
## The tower kind on each Lab Quarter pad, by ROAD_SPOTS index.
const BY_SPOT: Array[Kind] = [Kind.LATTICE, Kind.RADAR, Kind.MAST, Kind.RELAY]
## Height in voxels of each kind (LATTICE: the glb's 36 layers).
const HEIGHT_VOXELS: Dictionary[Kind, int] = {
	Kind.LATTICE: 36,
	Kind.RADAR: 19,
	Kind.MAST: 54,
	Kind.RELAY: 25,
}
## Each kind's LED colour (LATTICE: the glb's teal T1).
const ACCENT: Dictionary[Kind, Color] = {
	Kind.LATTICE: Color("38e1c6"),
	Kind.RADAR: Color("f5a623"),
	Kind.MAST: Color("c45cff"),
	Kind.RELAY: Color("4ce07a"),
}
const LATTICE_MODEL: String = "lab_quarter_antenna"

# The lab palette (lab_quarter_antenna sheet) plus a pale dish white.
const B1 := Color("5b6e82")
const B2 := Color("435263")
const B3 := Color("798ea3")
const M1 := Color("2e3844")
const S1 := Color("1d222b")
const W1 := Color("c9d3dc")

const _FACES: Array[Vector3i] = [
	Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD,
]

static var _meshes: Dictionary[Kind, ArrayMesh] = {}
static var _body: StandardMaterial3D
static var _leds: Dictionary[Kind, StandardMaterial3D] = {}


static func kind_for(spot: int) -> Kind:
	return BY_SPOT[spot % BY_SPOT.size()]


static func height_m(kind: Kind) -> float:
	return HEIGHT_VOXELS[kind] * VOXEL_M


## Adds the kind's tower under `piece` and returns it. Every mesh keeps the dressing's
## far-view range.
static func build(piece: Node3D, kind: Kind) -> Node3D:
	if kind == Kind.LATTICE:
		return LandmarkDressing.model(piece, LATTICE_MODEL, VOXEL_M)
	var file := "lab_quarter_" + str(Kind.keys()[kind]).to_lower()
	var model := LandmarkDressing.model(piece, file, VOXEL_M)
	if model != null:
		model.name = "Tower_%s" % Kind.keys()[kind]
		return model
	var tower := MeshInstance3D.new()
	tower.name = "Tower_%s" % Kind.keys()[kind]
	tower.mesh = mesh(kind)
	tower.visibility_range_end = LandmarkDressing.RANGE_M
	piece.add_child(tower)
	return tower


## The voxel cells of a built kind: Vector3i (x, y up, z) in 0..FOOT_VOXELS-1 across,
## to colour. LATTICE has none (it is the glb).
static func voxels(kind: Kind) -> Dictionary[Vector3i, Color]:
	var v: Dictionary[Vector3i, Color] = {}
	match kind:
		Kind.RADAR:
			_radar(v)
		Kind.MAST:
			_mast(v)
		Kind.RELAY:
			_relay(v)
	return v


static func mesh(kind: Kind) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var v: Dictionary[Vector3i, Color] = voxels(kind)
	var accent: Color = ACCENT[kind]
	var out := ArrayMesh.new()
	for led: bool in [false, true]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any: bool = false
		for cell: Vector3i in v:
			if (v[cell] == accent) != led:
				continue
			for face: Vector3i in _FACES:
				if v.has(cell + face):
					continue
				_quad(surface, cell, face, v[cell])
				any = true
		if any:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.commit_to_arrays())
			out.surface_set_material(out.get_surface_count() - 1, _led(kind) if led else _body_material())
	_meshes[kind] = out
	return out


static func _quad(surface: SurfaceTool, cell: Vector3i, face: Vector3i, tint: Color) -> void:
	var n := Vector3(face)
	# Two axes across the face, ordered so the winding faces out (Godot: clockwise front).
	var u := Vector3(face.y, face.z, face.x).abs()
	var w: Vector3 = n.cross(u)
	var middle: Vector3 = (Vector3(cell) + Vector3(0.5, 0.5, 0.5) + n * 0.5
		- Vector3(FOOT_VOXELS * 0.5, 0.0, FOOT_VOXELS * 0.5))
	var corners: Array[Vector3] = [
		middle + (-u - w) * 0.5, middle + (u - w) * 0.5, middle + (u + w) * 0.5, middle + (-u + w) * 0.5,
	]
	surface.set_color(tint)
	surface.set_normal(n)
	for k: int in [0, 2, 1, 0, 3, 2]:
		surface.add_vertex(corners[k] * VOXEL_M)


static func _body_material() -> StandardMaterial3D:
	if _body == null:
		_body = StandardMaterial3D.new()
		_body.vertex_color_use_as_albedo = true
		_body.vertex_color_is_srgb = true
		_body.roughness = 0.85
	return _body


static func _led(kind: Kind) -> StandardMaterial3D:
	if not _leds.has(kind):
		var led := StandardMaterial3D.new()
		led.vertex_color_use_as_albedo = true
		led.vertex_color_is_srgb = true
		led.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_leds[kind] = led
	return _leds[kind]


## Fills the box from `a` to `b` (both inclusive).
static func _box(v: Dictionary[Vector3i, Color], a: Vector3i, b: Vector3i, tint: Color) -> void:
	for y: int in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for z: int in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
			for x: int in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
				v[Vector3i(x, y, z)] = tint


## The shared base plate: a full slab with dark corner bolts and a slate deck on top.
static func _plate(v: Dictionary[Vector3i, Color]) -> void:
	_box(v, Vector3i(0, 0, 0), Vector3i(9, 0, 9), B2)
	for corner: Vector3i in [Vector3i(0, 0, 0), Vector3i(9, 0, 0), Vector3i(0, 0, 9), Vector3i(9, 0, 9)]:
		v[corner] = M1
	_box(v, Vector3i(1, 1, 1), Vector3i(8, 1, 8), B1)


## Short and stout: a boxy plinth, a wide deck and a pale radome, amber LEDs.
static func _radar(v: Dictionary[Vector3i, Color]) -> void:
	_plate(v)
	_box(v, Vector3i(2, 2, 2), Vector3i(7, 8, 7), B2)
	for post: Vector2i in [Vector2i(2, 2), Vector2i(7, 2), Vector2i(2, 7), Vector2i(7, 7)]:
		_box(v, Vector3i(post.x, 2, post.y), Vector3i(post.x, 8, post.y), M1)
	_box(v, Vector3i(4, 2, 2), Vector3i(5, 5, 2), S1)  # hatch on the front
	_box(v, Vector3i(3, 7, 2), Vector3i(6, 7, 2), B3)  # vent strip
	_box(v, Vector3i(0, 9, 0), Vector3i(9, 9, 9), B3)
	_box(v, Vector3i(1, 10, 1), Vector3i(8, 10, 8), M1)
	for y: int in range(11, 18):
		for z: int in range(10):
			for x: int in range(10):
				var off := Vector3(x - 4.5, (y - 10.5) * 0.66, z - 4.5)
				if off.length() <= 4.6:
					v[Vector3i(x, y, z)] = W1
	_box(v, Vector3i(1, 11, 4), Vector3i(1, 11, 5), B3)  # seam band
	_box(v, Vector3i(8, 11, 4), Vector3i(8, 11, 5), B3)
	var amber: Color = ACCENT[Kind.RADAR]
	for corner: Vector3i in [Vector3i(0, 10, 0), Vector3i(9, 10, 0), Vector3i(0, 10, 9), Vector3i(9, 10, 9)]:
		v[corner] = amber
	_box(v, Vector3i(4, 18, 4), Vector3i(5, 18, 5), amber)


## Very tall and thin: a 2-voxel mast with collars, four stepped guy wires and three
## stacked panel arrays, violet LEDs.
static func _mast(v: Dictionary[Vector3i, Color]) -> void:
	_plate(v)
	_box(v, Vector3i(3, 2, 3), Vector3i(6, 2, 6), M1)
	_box(v, Vector3i(4, 3, 4), Vector3i(5, 51, 5), B1)
	for y: int in range(8, 52, 7):
		_box(v, Vector3i(3, y, 3), Vector3i(6, y, 6), M1)
	# Guy wires from the plate corners up to the collar at 15, as stepped voxel lines.
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(9, 0), Vector2i(0, 9), Vector2i(9, 9)]:
		var to := Vector2(3.0 if corner.x == 0 else 6.0, 3.0 if corner.y == 0 else 6.0)
		for step: int in range(14):
			var t: float = step / 13.0
			var at: Vector2 = Vector2(corner).lerp(to, t)
			v[Vector3i(roundi(at.x), 1 + roundi(t * 14.0), roundi(at.y))] = S1
		v[Vector3i(corner.x, 1, corner.y)] = M1  # anchor
	var violet: Color = ACCENT[Kind.MAST]
	for i: int in 3:
		var low: int = 25 + i * 8
		if i % 2 == 0:
			_box(v, Vector3i(2, low, 3), Vector3i(2, low + 4, 6), B3)
			_box(v, Vector3i(7, low, 3), Vector3i(7, low + 4, 6), B3)
			_box(v, Vector3i(3, low + 2, 4), Vector3i(6, low + 2, 5), M1)
			v[Vector3i(2, low + 4, 3)] = violet
		else:
			_box(v, Vector3i(3, low, 2), Vector3i(6, low + 4, 2), B3)
			_box(v, Vector3i(3, low, 7), Vector3i(6, low + 4, 7), B3)
			_box(v, Vector3i(4, low + 2, 3), Vector3i(5, low + 2, 6), M1)
			v[Vector3i(3, low + 4, 2)] = violet
	_box(v, Vector3i(4, 52, 4), Vector3i(5, 53, 5), violet)
	v[Vector3i(4, 20, 3)] = violet


## Wide and squat: an equipment cabinet carrying two short masts with dishes facing front
## and back, green LEDs.
static func _relay(v: Dictionary[Vector3i, Color]) -> void:
	_plate(v)
	_box(v, Vector3i(1, 2, 2), Vector3i(8, 9, 7), B2)
	_box(v, Vector3i(0, 10, 1), Vector3i(9, 10, 8), B3)
	for y: int in [4, 6]:
		_box(v, Vector3i(2, y, 1), Vector3i(7, y, 1), S1)  # front vents
		_box(v, Vector3i(2, y, 8), Vector3i(7, y, 8), S1)
	var green: Color = ACCENT[Kind.RELAY]
	for x: int in [2, 4, 6]:
		v[Vector3i(x, 8, 1)] = green
	_box(v, Vector3i(2, 11, 4), Vector3i(3, 19, 5), B1)
	_box(v, Vector3i(6, 11, 4), Vector3i(7, 19, 5), B1)
	_box(v, Vector3i(2, 15, 4), Vector3i(7, 15, 5), M1)  # tie bar
	_dish(v, Vector2(2.5, 21.0), 3, 0, 2)
	_dish(v, Vector2(6.5, 21.0), 6, 9, 7)
	v[Vector3i(2, 24, 4)] = green
	v[Vector3i(7, 24, 5)] = green


## A round dish in the x-y plane at depth `z`, its rim one step toward `rim_z` and its
## feed horn at `feed_z`.
static func _dish(v: Dictionary[Vector3i, Color], middle: Vector2, z: int, feed_z: int, rim_z: int) -> void:
	for y: int in range(roundi(middle.y) - 3, roundi(middle.y) + 3):
		for x: int in range(maxi(0, roundi(middle.x) - 3), mini(9, roundi(middle.x) + 3) + 1):
			var gap: float = Vector2(x + 0.5, y + 0.5).distance_to(middle + Vector2(0.5, 0.5))
			if gap <= 2.6:
				v[Vector3i(x, y, z)] = W1
			if gap > 1.9 and gap <= 2.6:
				v[Vector3i(x, y, rim_z)] = B3
	var hub := Vector3i(floori(middle.x + 0.5), roundi(middle.y), z)
	v[hub] = M1
	v[Vector3i(hub.x, hub.y, feed_z)] = S1
	v[Vector3i(hub.x, hub.y, floori((z + feed_z) * 0.5))] = M1
