class_name MoonProps
extends RefCounted
## The moons' and the belt's props in the cute look, each one mesh built in code (see MoonKit) and shared
## by every place that stands one. One family a place: Phobos is the tidy old mining works (slate and
## amber), Deimos is quiet and spare (enamel and terracotta), the belt is patched together from salvage.
## The old boxes stay where they were, unseen, so footprints, solids, click areas and node names do not move.

const FAMILY: Dictionary = {
	&"phobos": {
		"wall": MoonLook.PHOBOS_STATION, "trim": MoonLook.PHOBOS_STATION_TRIM, "dark": MoonLook.DARK_METAL,
		"accent": Color8(227, 154, 46), "lid": Color(0.40, 0.43, 0.49), "dust": Color(0.31, 0.32, 0.35),
	},
	&"deimos": {
		"wall": MoonLook.DEIMOS_HAB_BODY, "trim": ScopeTheme.ENAMEL_INSET, "dark": MoonLook.DEIMOS_CRATER,
		"accent": MoonLook.DEIMOS_HAB_SKIRT, "lid": ScopeTheme.ENAMEL_TOP, "dust": MoonLook.DEIMOS_DUST,
	},
	&"belt": {
		"wall": Color(0.55, 0.57, 0.60), "trim": Color(0.43, 0.44, 0.46), "dark": Color(0.20, 0.19, 0.19),
		"accent": Color8(47, 167, 154), "lid": Color(0.72, 0.70, 0.62), "dust": Color(0.37, 0.33, 0.30),
	},
}
## Which place gets which new prop (slice 495): a choice, not an accident of the class chain. The keys are what each hub's
## `_prop_hub()` says. Hullabaloo takes the console only: the town is drawn in the comic look, so the new console is the one
## prop that fits it. Frostline Base takes the console, the can and the bench, and has a shop, a hatch, a shelter, a board and rocks
## of its own (slice 500, FrostlineProps).
## The player's own moon takes nothing.
const PIECES: Dictionary = {
	&"phobos": [&"console", &"station", &"desk", &"hatch", &"crates"],
	&"deimos": [&"console", &"hab", &"pod", &"chair", &"hatch", &"cache", &"crates"],
	&"belt": [&"console", &"hab", &"shop", &"gate", &"can", &"bench"],
	&"hullabaloo": [&"console"],
	&"frostline": [&"console", &"can", &"bench", &"ice_shop", &"ice_hatch", &"shelter", &"board", &"ice_rocks"],
	&"own_moon": [],
}
## How far a new prop may stand out past the old solid it replaced: the walker's radius, so nobody is stopped by air.
const MARGIN_M: float = 0.3
## Parts lower than this are a step the walker climbs over, and may reach further than the margin.
const STEP_M: float = 0.2

## Deimos: the folding chair sits against the pod's +x side (the pod's solid is 1.6 wide), and its little solid (the chair and the
## thermos) is a box in the pod's frame.
const CHAIR_OFFSET := Vector3(1.16, 0.0, 0.5)
const CHAIR_REACH_M := 0.72
## The belt shop's sign, over the awning's top edge (the old sign stood at 2.2, across the awning).
const SHOP_LABEL_Y: float = 2.85

const RUST: Color = Color8(169, 84, 47)
const PATCH_CREAM: Color = Color8(217, 201, 160)
const PATCH_TEAL: Color = Color8(62, 142, 134)
const STEEL: Color = Color8(106, 124, 140)
const CACTUS: Color = Color8(94, 154, 92)
const BLOOM: Color = Color8(232, 113, 141)
const SOCK_RED: Color = Color8(212, 85, 58)

static var _built: Dictionary = {}
## The box round each part of every built mesh (key as in `_built`), kept for the tests.
static var _part_boxes: Dictionary = {}


# --- Placing --------------------------------------------------------------------

## Puts a built mesh in the scene as a plain node, with no collision.
static func place(parent: Node3D, node_name: String, mesh: Mesh, at: Vector3, yaw_deg: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	return node


## Hides the old box and keeps whatever collision hangs on it.
static func hide_old(parent: Node, names: Array) -> void:
	for piece_name: String in names:
		var piece := parent.get_node_or_null(piece_name) as Node3D
		if piece != null:
			piece.visible = false


## Empties every drawn piece under a detail group (its lights and its place stay), for groups whose pieces the
## hub shows and hides later.
static func empty_detail(group: Node) -> void:
	if group == null:
		return
	for child: Node in group.get_children():
		var piece := child as MeshInstance3D
		if piece != null:
			piece.mesh = null


## A box part given rounded edges in place (its collision is its own and stays).
static func soften(piece: Node, round_m: float = 0.06) -> void:
	var node := piece as MeshInstance3D
	if node == null or not node.mesh is BoxMesh:
		return
	var size: Vector3 = (node.mesh as BoxMesh).size
	node.mesh = CuteLook.box_mesh(size, clampf(round_m / minf(size.x, minf(size.y, size.z)), 0.02, 0.45))


## Whether the hub named `hub_id` gets the piece (see PIECES).
static func gets(hub_id: StringName, piece: StringName) -> bool:
	return PIECES.has(hub_id) and (PIECES[hub_id] as Array).has(piece)


## The hub's own name for the table, or none if it has no `_prop_hub`.
static func _hub_id(hub: Node) -> StringName:
	return hub.call("_prop_hub") if hub.has_method("_prop_hub") else &""


## A plain solid, in the scene next to a prop that needs one (layer 1, the same as every other wall).
static func add_solid(parent: Node3D, node_name: String, at: Vector3, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.position = at
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


## The chair and the thermos stand against the pod's east side, so the pod's own solid reaches out to cover them (its box grows by
## CHAIR_REACH_M towards the chair; no new body or shape, which the hubs' pinned counts would not allow).
static func _widen_pod_solid(hub: Node3D) -> void:
	var shell := hub.get_node_or_null("PodShell") as Node3D
	if shell == null:
		return
	for body: Node in shell.get_children():
		if body is StaticBody3D:
			for collider: Node in body.get_children():
				var shape_node := collider as CollisionShape3D
				if shape_node != null and shape_node.shape is BoxShape3D:
					var box := shape_node.shape as BoxShape3D
					box.size = Vector3(box.size.x + CHAIR_REACH_M, box.size.y, box.size.z)
					shape_node.position.x += CHAIR_REACH_M * 0.5
					return


static func _box_shape(size: Vector3) -> BoxShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	return shape


static func _cylinder_shape(radius: float, height: float) -> CylinderShape3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return shape


static func _family(family: StringName) -> Dictionary:
	return FAMILY[family] as Dictionary


static func _cached(key: String) -> ArrayMesh:
	return _built[key] as ArrayMesh if _built.has(key) else null


static func _keep(key: String, kit: MoonKit) -> ArrayMesh:
	var mesh: ArrayMesh = kit.finish()
	_built[key] = mesh
	_part_boxes[key] = kit.part_boxes()
	return mesh


## Radial placement for a part on a ring: turns the part so its x axis runs outward.
static func _ring_at(radius: float, angle: float, y: float) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)


## A point `offset` from `centre` on a part tilted about x by `tilt_deg`.
static func _tilted(centre: Vector3, offset: Vector3, tilt_deg: float) -> Vector3:
	return centre + Basis.from_euler(Vector3(deg_to_rad(tilt_deg), 0.0, 0.0)) * offset


# --- Phobos ---------------------------------------------------------------------

## The old station, 22 x 4.4 x 7 about its own middle on the ground: modules with sleeves, an amber band,
## framed lit windows, an airlock with a step, a dome with a mast and a front pipe.
static func station() -> ArrayMesh:
	if _built.has("station"):
		return _cached("station")
	var f: Dictionary = _family(&"phobos")
	var wall: Color = f["wall"]
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var amber: Color = f["accent"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(0.0, 0.22, 0.0), Vector3(22.4, 0.44, 7.4), dark, 0.16)
	k.box(Vector3(0.0, 2.3, 0.0), Vector3(21.8, 3.9, 6.9), wall, 0.5)
	k.box(Vector3(0.0, 3.5, 0.0), Vector3(22.0, 0.2, 7.1), amber, 0.08)
	k.box(Vector3(0.0, 4.25, 0.0), Vector3(21.2, 0.4, 6.3), trim, 0.16)
	for x: float in [-10.6, -6.4, -2.3, 2.3, 6.4, 10.6]:
		k.box(Vector3(x, 2.28, 0.0), Vector3(0.55, 3.95, 7.15), trim, 0.2)
	# Windows on the front: a dark frame, a sill, the lit glass and a soft rain streak under it.
	for x: float in [-8.3, -4.5, 4.5, 8.3]:
		k.box(Vector3(x, 2.55, 3.47), Vector3(1.75, 1.08, 0.2), dark, 0.22)
		k.box(Vector3(x, 2.0, 3.55), Vector3(1.95, 0.1, 0.3), trim, 0.04)
		k.box(Vector3(x, 2.55, 3.56), Vector3(1.4, 0.76, 0.12), MoonLook.WINDOW_GLOW, 0.2, 0.0, 0.75)
		k.box(Vector3(x, 1.5, 3.46), Vector3(1.1, 0.7, 0.04), wall.darkened(0.1), 0.02)
	# The two ends have windows too.
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.6, 1.6]:
			k.box(Vector3(side * 10.95, 2.55, z), Vector3(0.2, 1.08, 1.75), dark, 0.22)
			k.box(Vector3(side * 11.03, 2.55, z), Vector3(0.12, 0.76, 1.4), MoonLook.WINDOW_GLOW, 0.2, 0.0, 0.75)
	# The airlock: a deep frame, the door, a lamp over it and the step.
	k.box(Vector3(0.0, 1.5, 3.55), Vector3(2.7, 3.0, 0.34), trim, 0.2)
	k.box(Vector3(0.0, 1.35, 3.69), Vector3(1.95, 2.5, 0.14), dark, 0.24)
	k.box(Vector3(0.0, 1.95, 3.75), Vector3(0.85, 0.52, 0.08), MoonLook.WINDOW_GLOW, 0.15, 0.0, 0.75)
	k.box(Vector3(0.0, 3.06, 3.7), Vector3(1.0, 0.16, 0.12), MoonLook.WINDOW_GLOW, 0.06, 0.0, 0.75)
	k.box(Vector3(0.0, 0.08, 4.2), Vector3(2.9, 0.16, 1.1), dark, 0.07)
	# Bolts along the amber band.
	for i: int in range(-10, 11, 2):
		if absf(float(i)) < 0.5:
			continue
		k.ball(Vector3(float(i) + 0.5, 3.5, 3.58), 0.07, trim, 6)
	# A pipe along the front foot on little brackets, with a valve.
	k.rod(Vector3(-10.0, 0.95, 3.66), Vector3(-3.4, 0.95, 3.66), 0.13, MoonLook.PHOBOS_MARS)
	for x: float in [-9.2, -6.4, -3.9]:
		k.box(Vector3(x, 0.5, 3.6), Vector3(0.16, 0.9, 0.2), dark, 0.05)
	k.rod(Vector3(-6.4, 0.95, 3.64), Vector3(-6.4, 1.2, 3.64), 0.04, STEEL, 6)
	k.ball(Vector3(-6.4, 1.22, 3.64), 0.15, amber, 8)
	# The dome, its collar, a mast and its lamp.
	k.can(Vector3(6.0, 4.4, 0.0), 2.05, 0.36, trim, 0.1, 16)
	k.can(Vector3(6.0, 4.74, 0.0), 1.9, 0.1, amber, 0.03, 16)
	k.dome(Vector3(6.0, 4.84, 0.0), 1.75, 1.3, MoonLook.PHOBOS_WING, 16, 5)
	k.rod(Vector3(6.0, 6.0, 0.0), Vector3(6.0, 7.35, 0.0), 0.07, STEEL)
	k.box(Vector3(6.0, 6.8, 0.0), Vector3(1.4, 0.1, 0.1), amber, 0.04)
	k.ball(Vector3(6.0, 7.55, 0.0), 0.2, MoonLook.SCREEN_GLOW, 8, 0.7)
	# Roof: a vent box with slats and a short stack.
	k.box(Vector3(-6.5, 4.705, -0.5), Vector3(1.7, 0.55, 1.1), trim, 0.14)
	for z: float in [-0.8, -0.5, -0.2]:
		k.box(Vector3(-6.5, 4.995, z), Vector3(1.4, 0.06, 0.1), dark, 0.02)
	# Roof seams and a pair of skylights, so the top (what the camera sees most) has panels and not a plain slab.
	for x: float in [-8.0, -4.0, 0.0, 4.0]:
		k.box(Vector3(x, 4.46, 0.0), Vector3(0.08, 0.05, 6.2), dark, 0.015)
	k.box(Vector3(0.0, 4.46, -1.7), Vector3(21.0, 0.05, 0.08), dark, 0.015)
	for x: float in [-1.8, 1.4]:
		k.box(Vector3(x, 4.54, 1.5), Vector3(1.5, 0.22, 1.2), dark, 0.1)
		k.box(Vector3(x, 4.655, 1.5), Vector3(1.2, 0.05, 0.9), MoonLook.SCREEN_GLOW.darkened(0.15), 0.02, 0.0, 0.5)
	k.box(Vector3(10.2, 4.52, 2.2), Vector3(0.9, 0.15, 0.9), amber, 0.06)
	k.can(Vector3(-9.0, 4.43, -1.5), 0.38, 1.02, trim, 0.1)
	k.can(Vector3(-9.0, 5.43, -1.5), 0.5, 0.14, amber, 0.05)
	return _keep("station", k)


## The old research desk (1.6 x 0.9 x 0.8) with a dim CRT, a keyboard, an amber lamp and a small cactus in a mug.
static func phobos_desk() -> ArrayMesh:
	if _built.has("phobos_desk"):
		return _cached("phobos_desk")
	var f: Dictionary = _family(&"phobos")
	var wall: Color = f["wall"]
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(0.0, 0.05, 0.0), Vector3(1.62, 0.1, 0.78), dark, 0.04)
	k.box(Vector3(0.0, 0.45, 0.0), Vector3(1.5, 0.72, 0.7), trim, 0.08)
	for x: float in [-0.36, 0.36]:
		k.box(Vector3(x, 0.46, 0.355), Vector3(0.62, 0.5, 0.04), wall, 0.03)
		k.box(Vector3(x, 0.55, 0.38), Vector3(0.22, 0.05, 0.04), f["accent"], 0.02)
	k.box(Vector3(0.0, 0.85, 0.0), Vector3(1.7, 0.1, 0.86), wall.lightened(0.05), 0.05)
	# The monitor: a fat rounded body, a dim glass, a stand.
	k.box(Vector3(0.0, 1.25, -0.16), Vector3(0.88, 0.64, 0.5), Color(0.82, 0.8, 0.74), 0.13)
	k.box(Vector3(0.0, 1.25, 0.1), Vector3(0.68, 0.46, 0.06), MoonLook.SCREEN_GLOW.darkened(0.4), 0.1, 0.0, 0.32)
	k.box(Vector3(0.0, 0.98, -0.16), Vector3(0.36, 0.16, 0.3), Color(0.7, 0.68, 0.62), 0.05)
	k.box(Vector3(0.0, 0.92, 0.22), Vector3(0.6, 0.05, 0.2), dark, 0.03)
	# An amber desk lamp.
	k.can(Vector3(0.62, 0.9, -0.2), 0.1, 0.05, dark, 0.02)
	k.rod(Vector3(0.62, 0.94, -0.2), Vector3(0.62, 1.3, -0.12), 0.02, dark, 6)
	k.ball(Vector3(0.62, 1.32, -0.1), 0.09, f["accent"], 8, 0.8)
	# The joke: a little cactus in a mug, a pink flower on top.
	k.can(Vector3(-0.58, 0.9, 0.12), 0.1, 0.15, Color8(198, 98, 64), 0.025, 10)
	k.can(Vector3(-0.58, 1.05, 0.12), 0.055, 0.2, CACTUS, 0.025, 8)
	k.can(Vector3(-0.66, 1.12, 0.12), 0.03, 0.1, CACTUS, 0.012, 6)
	k.ball(Vector3(-0.58, 1.27, 0.12), 0.035, BLOOM, 6)
	return _keep("phobos_desk", k)


# --- The consoles ------------------------------------------------------------------

## A console desk, standing on the ground, in the place's colours.
static func console(family: StringName) -> ArrayMesh:
	var key: String = "console_%s" % family
	if _built.has(key):
		return _cached(key)
	var f: Dictionary = _family(family)
	var wall: Color = f["wall"]
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var accent: Color = f["accent"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(0.0, 0.07, 0.0), Vector3(1.56, 0.14, 0.86), dark, 0.05)
	k.box(Vector3(0.0, 0.52, 0.0), Vector3(1.36, 0.76, 0.64), wall, 0.12)
	k.box(Vector3(0.0, 0.5, 0.325), Vector3(1.0, 0.5, 0.04), trim, 0.03)
	k.box(Vector3(0.0, 0.34, 0.35), Vector3(1.38, 0.07, 0.08), accent, 0.025)
	k.box(Vector3(0.0, 0.62, 0.36), Vector3(0.26, 0.05, 0.05), accent, 0.02)
	# The keypad deck leans toward whoever stands there; lit keys in two colours.
	var deck := Vector3(0.0, 1.0, 0.1)
	k.box(deck, Vector3(1.3, 0.1, 0.56), trim, 0.05, 0.0, 0.0, Vector3(14.0, 0.0, 0.0))
	for i: int in range(5):
		var at: Vector3 = _tilted(deck, Vector3(-0.46 + 0.23 * float(i), 0.07, 0.1), 14.0)
		k.can(at, 0.05, 0.035, MoonLook.SCREEN_GLOW if i % 2 == 0 else accent, 0.012, 8, 0.7, Color(0, 0, 0, 0), 0.0, Vector3(14.0, 0.0, 0.0))
	# The screen: a thick rounded bezel and the lit glass inside it, leaning back.
	var face := Vector3(0.0, 1.46, -0.2)
	k.box(face, Vector3(1.3, 0.8, 0.14), dark, 0.1, 0.0, 0.0, Vector3(-12.0, 0.0, 0.0))
	k.box(_tilted(face, Vector3(0.0, 0.0, 0.075), -12.0), Vector3(1.04, 0.56, 0.04), MoonLook.SCREEN_GLOW, 0.06, 0.0, 0.75, Vector3(-12.0, 0.0, 0.0))
	for i: int in range(3):
		var bar: float = 0.5 - 0.1 * float(i)
		k.box(_tilted(face, Vector3(-0.18 + 0.1 * float(i), 0.14 - 0.12 * float(i), 0.1), -12.0), Vector3(bar, 0.045, 0.02),
			MoonLook.SCREEN_GLOW.lightened(0.55), 0.01, 0.0, 0.9, Vector3(-12.0, 0.0, 0.0))
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(side * 0.72, 0.62, 0.0), Vector3(0.08, 0.62, 0.5), accent, 0.03)
	# An uplink mast with a small lit tip.
	k.rod(Vector3(0.6, 1.8, -0.24), Vector3(0.6, 2.2, -0.24), 0.025, STEEL, 6)
	k.ball(Vector3(0.6, 2.26, -0.24), 0.07, MoonLook.SCREEN_GLOW, 8, 0.7)
	if family == &"belt":
		# Salvage: a bolted rust patch on the side and a mismatched door.
		k.box(Vector3(0.0, 0.5, 0.35), Vector3(0.5, 0.42, 0.03), RUST, 0.03)
		k.box(Vector3(-0.5, 0.78, 0.34), Vector3(0.32, 0.26, 0.03), PATCH_CREAM, 0.03)
		for p: Vector2 in [Vector2(-0.2, 0.66), Vector2(0.2, 0.66), Vector2(-0.2, 0.34), Vector2(0.2, 0.34)]:
			k.ball(Vector3(p.x, p.y - 0.02, 0.37), 0.025, dark, 6)
	return _keep(key, k)


# --- Hatches -----------------------------------------------------------------------

## A round deck hatch: a collar with hazard ticks and bolts, a dark well, a lid with a wheel. About 2.4 wide.
static func hatch(family: StringName) -> ArrayMesh:
	var key: String = "hatch_%s" % family
	if _built.has(key):
		return _cached(key)
	var f: Dictionary = _family(family)
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var accent: Color = f["accent"]
	var lid: Color = f["lid"]
	var k := MoonKit.new(f["dust"])
	k.can(Vector3.ZERO, 1.28, 0.14, trim, 0.07, 18)
	k.can(Vector3(0.0, 0.08, 0.0), 1.02, 0.08, dark, 0.03, 18)
	k.can(Vector3(0.0, 0.1, 0.0), 0.92, 0.14, lid, 0.06, 18)
	k.dome(Vector3(0.0, 0.24, 0.0), 0.8, 0.1, lid.lightened(0.07), 18, 3)
	var spoke: Color = dark.lightened(0.12)
	k.box(Vector3(0.0, 0.36, 0.0), Vector3(0.9, 0.06, 0.1), spoke, 0.025)
	k.box(Vector3(0.0, 0.36, 0.0), Vector3(0.9, 0.06, 0.1), spoke, 0.025, 90.0)
	k.can(Vector3(0.0, 0.3, 0.0), 0.15, 0.1, accent, 0.04, 10)
	for i: int in range(4):
		k.ball(_ring_at(0.45, TAU * float(i) / 4.0, 0.37), 0.065, spoke, 6)
	for i: int in range(12):
		var a: float = TAU * float(i) / 12.0 + 0.13
		k.box(_ring_at(1.16, a, 0.15), Vector3(0.2, 0.05, 0.11), accent if i % 2 == 0 else dark, 0.02, -rad_to_deg(a) + 90.0)
	for i: int in range(8):
		k.ball(_ring_at(0.98, TAU * float(i) / 8.0 + 0.2, 0.2), 0.045, trim.darkened(0.25), 6)
	return _keep(key, k)


# --- Crates --------------------------------------------------------------------------

## A shipping crate with strap bands, corner nubs, a lid seam and a handle slot. Sits on the ground.
static func crate(family: StringName, size: Vector3) -> ArrayMesh:
	var key: String = "crate_%s_%.2f_%.2f_%.2f" % [family, size.x, size.y, size.z]
	if _built.has(key):
		return _cached(key)
	var k := MoonKit.new((_family(family)["dust"]) as Color)
	var body: Color = MoonLook.CRATE_DEIMOS if family == &"deimos" else MoonLook.CRATE_PHOBOS
	var band: Color = MoonLook.CRATE_DEIMOS_TRIM if family == &"deimos" else MoonLook.CRATE_PHOBOS_TRIM
	_crate_into(k, Vector3.ZERO, size, body, band)
	return _keep(key, k)


## Two crates, the second smaller and turned on top of the first.
static func crate_stack(family: StringName) -> ArrayMesh:
	var key: String = "crate_stack_%s" % family
	if _built.has(key):
		return _cached(key)
	var k := MoonKit.new((_family(family)["dust"]) as Color)
	var body: Color = MoonLook.CRATE_DEIMOS if family == &"deimos" else MoonLook.CRATE_PHOBOS
	var band: Color = MoonLook.CRATE_DEIMOS_TRIM if family == &"deimos" else MoonLook.CRATE_PHOBOS_TRIM
	_crate_into(k, Vector3.ZERO, Vector3(1.15, 0.78, 0.90), body, band)
	_crate_into(k, Vector3(0.06, 0.78, -0.04), Vector3(0.84, 0.56, 0.68), body.lightened(0.06), STEEL, 14.0)
	return _keep(key, k)


static func _crate_into(k: MoonKit, at: Vector3, size: Vector3, body: Color, band: Color, yaw: float = 0.0) -> void:
	var turn: Basis = Basis.from_euler(Vector3(0.0, deg_to_rad(yaw), 0.0))
	var base: Vector3 = at + Vector3(0.0, size.y * 0.5, 0.0)
	var r: float = minf(0.08, minf(size.x, size.z) * 0.12)
	k.box(base, size, body, r, yaw)
	for sx: float in [-0.3, 0.3]:
		k.box(base + turn * Vector3(size.x * sx, 0.0, 0.0), Vector3(0.1, size.y + 0.04, size.z + 0.04), band, 0.03, yaw)
	k.box(base + turn * Vector3(0.0, size.y * 0.5 - 0.1, 0.0), Vector3(size.x + 0.025, 0.05, size.z + 0.025), band.darkened(0.15), 0.02, yaw)
	k.box(base + turn * Vector3(0.0, size.y * 0.06, size.z * 0.5), Vector3(0.3, 0.07, 0.04), body.darkened(0.35), 0.02, yaw)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.ball(base + turn * Vector3(sx * (size.x * 0.5 - 0.02), size.y * 0.5 - 0.02, sz * (size.z * 0.5 - 0.02)), 0.07, band, 6)


## Straps, corner studs and a handle slot over the three cache crates (their own boxes stay, softened, for the lid and
## the lock to sit on). Local to the cache's spot.
static func cache_dress() -> ArrayMesh:
	if _built.has("cache_dress"):
		return _cached("cache_dress")
	var k := MoonKit.new(MoonLook.DEIMOS_DUST)
	var band: Color = ScopeTheme.TERRA
	var crates: Array = [
		[Vector3(-0.7, 0.5, 0.0), Vector3(1.2, 1.0, 1.0)],
		[Vector3(0.7, 0.45, 0.2), Vector3(1.0, 0.9, 1.0)],
		[Vector3(0.65, 0.4, -0.85), Vector3(1.1, 0.8, 0.9)],
	]
	for entry: Array in crates:
		var at: Vector3 = entry[0]
		var size: Vector3 = entry[1]
		for sx: float in [-0.28, 0.28]:
			k.box(at + Vector3(size.x * sx, -0.02, 0.0), Vector3(0.1, size.y * 0.92, size.z + 0.05), band, 0.03)
		k.box(at + Vector3(0.0, -size.y * 0.3, size.z * 0.5), Vector3(0.34, 0.07, 0.05), MoonLook.DARK_METAL, 0.02)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.ball(at + Vector3(sx * (size.x * 0.5 - 0.03), size.y * 0.5 - 0.06, sz * (size.z * 0.5 - 0.03)), 0.07, ScopeTheme.ENAMEL_LIP, 6)
	return _keep("cache_dress", k)


# --- Deimos --------------------------------------------------------------------------

## The test pod (1.6 x 1.6 x 2.6 on its skids, nose to +z): a capsule with thermal bands, two round windows, a
## heater glow at the foot and a beacon. Beside it, the joke: one folding chair and a thermos, looking at Mars.
static func pod() -> ArrayMesh:
	if _built.has("pod"):
		return _cached("pod")
	var f: Dictionary = _family(&"deimos")
	var wall: Color = MoonLook.CREAM
	var accent: Color = f["accent"]
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	for x: float in [-0.5, 0.5]:
		k.box(Vector3(x, 0.07, 0.0), Vector3(0.22, 0.14, 2.3), dark, 0.06)
	for z: float in [-0.7, 0.7]:
		k.box(Vector3(0.0, 0.2, z), Vector3(1.24, 0.12, 0.2), dark, 0.05)
	var centre := Vector3(0.0, 0.88, 0.0)
	var profile := PackedVector2Array()
	var radius: float = 0.78
	var half_len: float = 1.3
	var cap: int = 5
	for i: int in range(cap + 1):
		var a: float = -0.5 * PI + 0.5 * PI * float(i) / float(cap)
		profile.append(Vector2(radius * cos(a), -half_len + radius + radius * sin(a)))
	for i: int in range(1, cap + 1):
		var a: float = 0.5 * PI * float(i) / float(cap)
		profile.append(Vector2(radius * cos(a), half_len - radius + radius * sin(a)))
	k.lathe(centre, profile, wall, [], 18, 0.0, 1.0, Vector3(90.0, 0.0, 0.0))
	for z: float in [-0.5, 0.05, 0.6]:
		k.can(centre + Vector3(0.0, 0.0, z - 0.05), 0.8, 0.1, accent, 0.03, 18, 0.0, Color(0, 0, 0, 0), 1.0, Vector3(90.0, 0.0, 0.0))
	# Round windows: a pale frame ring and the fogged glass, on the nose and on the +x flank.
	k.can(centre + Vector3(0.0, 0.14, 1.17), 0.36, 0.09, MoonLook.PHOBOS_HULL, 0.03, 14, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(90.0, 0.0, 0.0))
	k.can(centre + Vector3(0.0, 0.14, 1.2), 0.28, 0.07, MoonLook.POD_GLASS, 0.02, 14, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(90.0, 0.0, 0.0))
	k.can(centre + Vector3(0.7, 0.12, 0.25), 0.26, 0.09, MoonLook.PHOBOS_HULL, 0.03, 12, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(0.0, 0.0, -90.0))
	k.can(centre + Vector3(0.76, 0.12, 0.25), 0.2, 0.07, MoonLook.WINDOW_GLOW, 0.02, 12, 0.7, Color(0, 0, 0, 0), 0.0, Vector3(0.0, 0.0, -90.0))
	k.box(Vector3(0.0, 0.13, 1.5), Vector3(1.0, 0.07, 0.4), MoonLook.WINDOW_GLOW, 0.03, 0.0, 0.75)
	k.rod(centre + Vector3(0.0, 0.76, -0.65), centre + Vector3(0.0, 1.0, -0.65), 0.03, STEEL, 6)
	k.ball(centre + Vector3(0.0, 1.06, -0.65), 0.1, MoonLook.SCREEN_GLOW, 8, 0.7)
	return _keep("pod", k)


## One folding chair and a thermos, a short way off, both turned the same way.
static func lone_chair() -> ArrayMesh:
	if _built.has("lone_chair"):
		return _cached("lone_chair")
	var k := MoonKit.new(MoonLook.DEIMOS_DUST)
	var frame: Color = STEEL
	var seat: Color = MoonLook.DEIMOS_HAB_SKIRT
	for sx: float in [-0.26, 0.26]:
		k.rod(Vector3(sx, 0.0, 0.26), Vector3(sx, 0.52, -0.2), 0.022, frame, 6)
		k.rod(Vector3(sx, 0.0, -0.26), Vector3(sx, 0.52, 0.2), 0.022, frame, 6)
		k.rod(Vector3(sx, 0.52, 0.2), Vector3(sx, 0.95, 0.3), 0.022, frame, 6)
	k.box(Vector3(0.0, 0.53, 0.0), Vector3(0.6, 0.04, 0.46), seat, 0.02)
	k.box(Vector3(0.0, 0.8, 0.27), Vector3(0.6, 0.3, 0.04), seat, 0.02, 0.0, 0.0, Vector3(-12.0, 0.0, 0.0))
	k.can(Vector3(-0.44, 0.0, 0.1), 0.07, 0.3, MoonLook.PHOBOS_HULL, 0.03, 10)
	k.can(Vector3(-0.44, 0.3, 0.1), 0.065, 0.06, MoonLook.DEIMOS_HAB_SKIRT, 0.02, 10)
	return _keep("lone_chair", k)


## The outpost hab: a smooth drum on a terracotta skirt with a brass band, soft ribs, an arched door with an awning,
## round windows, a low dome roof and a dish. Sits on the ground at the hab's middle.
static func deimos_hab() -> ArrayMesh:
	if _built.has("deimos_hab"):
		return _cached("deimos_hab")
	var f: Dictionary = _family(&"deimos")
	var wall: Color = f["wall"]
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var accent: Color = f["accent"]
	var k := MoonKit.new(f["dust"])
	k.can(Vector3.ZERO, 4.62, 1.42, accent, 0.2, 28, 0.0, accent.lightened(0.05))
	k.can(Vector3(0.0, 1.36, 0.0), 4.68, 0.13, MoonLook.PAD_STRIPE, 0.04, 28)
	k.can(Vector3(0.0, 1.42, 0.0), 4.42, 2.0, wall, 0.26, 28, 0.0, wall.lightened(0.05))
	k.can(Vector3(0.0, 3.38, 0.0), 3.55, 0.16, trim, 0.06, 24)
	k.dome(Vector3(0.0, 3.5, 0.0), 3.3, 1.0, wall.lightened(0.06), 24, 5)
	for i: int in range(8):
		var a: float = TAU * float(i) / 8.0 + 0.2
		k.box(_ring_at(4.42, a, 2.4), Vector3(0.22, 1.9, 0.4), trim, 0.09, -rad_to_deg(a))
	# The door: a deep arch frame, a dark leaf, a small step and an awning, at the south west of the front.
	var door_a: float = deg_to_rad(105.0)
	var door_yaw: float = -rad_to_deg(door_a)
	k.box(_ring_at(4.45, door_a, 1.28), Vector3(0.4, 2.3, 1.4), trim, 0.18, door_yaw)
	k.box(_ring_at(4.6, door_a, 1.16), Vector3(0.2, 2.0, 1.0), dark, 0.2, door_yaw)
	k.box(_ring_at(4.7, door_a, 1.7), Vector3(0.14, 0.4, 0.5), MoonLook.WINDOW_GLOW, 0.08, door_yaw, 0.7)
	k.box(_ring_at(4.55, door_a, 2.5), Vector3(0.5, 0.12, 1.7), accent, 0.05, door_yaw)
	k.box(_ring_at(4.95, door_a, 0.07), Vector3(0.9, 0.14, 1.6), dark, 0.06, door_yaw)
	# Round windows round the front, framed in pale metal, lit warm.
	for deg: float in [20.0, 45.0, 68.0, 140.0]:
		var a: float = deg_to_rad(deg)
		var spin := Vector3(90.0, 90.0 - deg, 0.0)
		k.can(_ring_at(4.36, a, 2.5), 0.42, 0.18, MoonLook.PHOBOS_HULL, 0.05, 14, 0.0, Color(0, 0, 0, 0), 0.0, spin)
		k.can(_ring_at(4.48, a, 2.5), 0.31, 0.1, MoonLook.WINDOW_GLOW, 0.02, 14, 0.7, Color(0, 0, 0, 0), 0.0, spin)
	# The dish on a short arm, with a lit tip.
	k.rod(Vector3(0.0, 4.4, 0.0), Vector3(0.0, 5.05, 0.0), 0.09, STEEL, 8)
	k.lathe(Vector3(0.0, 5.05, 0.0), PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.45, 0.0), Vector2(0.9, 0.14), Vector2(0.93, 0.2), Vector2(0.5, 0.12), Vector2(0.0, 0.03)]),
		MoonLook.CREAM, [], 16, 0.0, 0.0, Vector3(-24.0, 0.0, 0.0))
	k.rod(Vector3(0.0, 5.1, 0.0), Vector3(0.0, 5.65, 0.3), 0.03, STEEL, 6)
	k.ball(Vector3(0.0, 5.68, 0.32), 0.08, MoonLook.SCREEN_GLOW, 6, 0.7)
	return _keep("deimos_hab", k)


# --- The belt ----------------------------------------------------------------------------

## The outpost hab (7 x 3.2 x 5), patched together: mismatched panels with bolts, a corrugated roof, a chimney
## made from an engine nozzle, a round-framed door and window and a dish. The joke: one sock on the mast.
static func belt_hab() -> ArrayMesh:
	if _built.has("belt_hab"):
		return _cached("belt_hab")
	var f: Dictionary = _family(&"belt")
	var wall: Color = f["wall"]
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(0.0, 0.18, 0.0), Vector3(7.4, 0.36, 5.4), dark, 0.12)
	k.box(Vector3(0.0, 1.78, 0.0), Vector3(7.0, 2.9, 5.0), wall, 0.4)
	# A bolted-on module at the east end, in another grey.
	k.box(Vector3(3.34, 1.5, 0.0), Vector3(0.72, 2.3, 4.4), trim.lightened(0.1), 0.22)
	# The east module: seams, a porthole and a bolted plate, so its side is not a bare wall.
	k.box(Vector3(3.71, 1.5, 0.0), Vector3(0.06, 0.1, 4.0), dark, 0.02)
	k.box(Vector3(3.72, 2.0, 1.0), Vector3(0.06, 0.9, 1.1), PATCH_CREAM, 0.03)
	k.can(Vector3(3.68, 1.6, -0.9), 0.36, 0.08, trim.darkened(0.2), 0.03, 14, 0.0, Color(0, 0, 0, 0), 0.0, Vector3(0.0, 0.0, -90.0))
	k.can(Vector3(3.70, 1.6, -0.9), 0.26, 0.09, MoonLook.WINDOW_GLOW, 0.02, 14, 0.7, Color(0, 0, 0, 0), 0.0, Vector3(0.0, 0.0, -90.0))
	for dz: float in [-1.0, 1.0]:
		for dy: float in [0.55, 1.1]:
			k.ball(Vector3(3.75, 2.0 + (dy - 0.8) * 0.8, 1.0 + dz * 0.45), 0.03, dark, 6)
	for z: float in [-1.6, 0.0, 1.6]:
		k.box(Vector3(3.34, 0.75, z), Vector3(0.78, 0.06, 0.1), dark, 0.02)
	# Patches over the front wall, each with its bolts.
	var patches: Array = [
		[Vector3(-2.3, 2.5, 2.52), Vector3(1.9, 1.1, 0.07), RUST],
		[Vector3(0.1, 2.9, 2.52), Vector3(1.2, 0.6, 0.07), PATCH_CREAM],
		[Vector3(2.4, 0.95, 2.52), Vector3(1.8, 1.1, 0.07), PATCH_TEAL],
		[Vector3(-0.7, 0.85, 2.52), Vector3(1.3, 0.9, 0.07), Color8(142, 138, 124)],
	]
	for patch: Array in patches:
		var at: Vector3 = patch[0]
		var size: Vector3 = patch[1]
		k.box(at, size, patch[2] as Color, 0.03)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				k.ball(at + Vector3(sx * (size.x * 0.5 - 0.1), sy * (size.y * 0.5 - 0.1), 0.05), 0.04, dark, 6)
	# The roof: a rounded slab with corrugation ribs and a rim.
	k.box(Vector3(0.0, 3.35, 0.0), Vector3(7.5, 0.3, 5.5), dark, 0.12)
	for i: int in range(8):
		k.box(Vector3(-3.0 + 0.86 * float(i), 3.57, 0.0), Vector3(0.3, 0.14, 5.1), trim, 0.06)
	# Chimney: a short pipe topped with a bell, an old engine nozzle.
	k.can(Vector3(-2.2, 3.5, -1.2), 0.3, 0.8, trim, 0.08, 12)
	k.lathe(Vector3(-2.2, 4.3, -1.2), PackedVector2Array([Vector2(0.28, 0.0), Vector2(0.26, 0.1), Vector2(0.5, 0.65), Vector2(0.55, 0.7), Vector2(0.4, 0.7)]),
		RUST, [RUST, RUST, MoonLook.DARK_METAL, dark], 14)
	k.ball(Vector3(-2.2, 5.12, -1.2), 0.16, Color(0.8, 0.8, 0.82), 8)
	# The door, set in a round frame with a rope handle and a step.
	k.box(Vector3(-1.9, 1.15, 2.6), Vector3(1.5, 2.3, 0.28), RUST.darkened(0.1), 0.18)
	k.box(Vector3(-1.9, 1.05, 2.71), Vector3(1.1, 2.0, 0.10), dark, 0.2)
	k.box(Vector3(-1.9, 1.5, 2.755), Vector3(0.5, 0.5, 0.08), MoonLook.WINDOW_GLOW, 0.2, 0.0, 0.7)
	k.can(Vector3(-1.9, 0.0, 3.35), 0.6, 0.14, dark, 0.05, 12)
	# The window: a mismatched amber frame with warm glass.
	k.box(Vector3(1.0, 2.0, 2.56), Vector3(1.9, 1.1, 0.16), Color8(201, 138, 58), 0.2)
	k.box(Vector3(1.0, 2.0, 2.68), Vector3(1.6, 0.8, 0.1), MoonLook.WINDOW_GLOW, 0.2, 0.0, 0.7)
	k.box(Vector3(1.0, 2.0, 2.75), Vector3(0.07, 0.82, 0.05), Color8(201, 138, 58), 0.02)
	# A pair of barrels beside the door, and a coil of hose.
	k.can(Vector3(-3.5, 0.0, 3.05), 0.42, 0.95, RUST, 0.1, 12, 0.0, trim)
	k.can(Vector3(-3.5, 0.5, 3.05), 0.435, 0.1, dark, 0.03, 12)
	k.can(Vector3(3.5, 0.0, 3.1), 0.4, 0.85, PATCH_TEAL, 0.1, 12, 0.0, trim)
	# The dish: a shallow bowl on a short arm, a feed horn and the mast.
	k.rod(Vector3(1.0, 3.5, 0.0), Vector3(1.0, 4.35, 0.0), 0.07, dark, 8)
	k.lathe(Vector3(1.0, 4.35, 0.0), PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.35, 0.0), Vector2(0.7, 0.12), Vector2(0.72, 0.18), Vector2(0.4, 0.1), Vector2(0.0, 0.03)]),
		MoonLook.CREAM, [], 14, 0.0, 0.0, Vector3(-30.0, 0.0, 0.0))
	k.rod(Vector3(1.0, 4.4, 0.0), Vector3(1.0, 5.0, 0.35), 0.03, dark, 6)
	k.ball(Vector3(1.0, 5.02, 0.37), 0.07, MoonLook.SCREEN_GLOW, 6, 0.7)
	# The joke: a single sock drying on a short whip aerial.
	k.rod(Vector3(-0.6, 3.5, -1.0), Vector3(-0.6, 4.9, -1.0), 0.03, STEEL, 6)
	k.rod(Vector3(-0.6, 4.85, -1.0), Vector3(-0.2, 4.85, -1.0), 0.025, STEEL, 6)
	k.box(Vector3(-0.2, 4.64, -1.0), Vector3(0.14, 0.4, 0.12), Color8(239, 230, 210), 0.04)
	k.box(Vector3(-0.2, 4.78, -1.0), Vector3(0.15, 0.08, 0.13), SOCK_RED, 0.02)
	k.box(Vector3(-0.1, 4.48, -1.0), Vector3(0.22, 0.11, 0.12), Color8(239, 230, 210), 0.04)
	return _keep("belt_hab", k)


## The shop counter (5.4 x 1 x 1.2) from three mismatched crates under a striped awning, with the three pieces of
## gear on top (a case, a lamp, a coil) where the click areas are.
static func belt_shop() -> ArrayMesh:
	if _built.has("belt_shop"):
		return _cached("belt_shop")
	var f: Dictionary = _family(&"belt")
	var trim: Color = f["trim"]
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	var fronts: Array[Color] = [Color(0.72, 0.70, 0.62), RUST, PATCH_TEAL]
	for i: int in range(3):
		var x: float = -1.82 + 1.82 * float(i)
		k.box(Vector3(x, 0.47, 0.0), Vector3(1.74, 0.94, 1.12), fronts[i], 0.1)
		k.box(Vector3(x, 0.5, 0.57), Vector3(1.2, 0.5, 0.04), fronts[i].darkened(0.18), 0.03)
		for sx: float in [-1.0, 1.0]:
			k.ball(Vector3(x + sx * 0.78, 0.8, 0.58), 0.045, dark, 6)
	k.box(Vector3(0.0, 1.0, 0.0), Vector3(5.6, 0.12, 1.4), Color8(139, 107, 74), 0.05)
	# The awning: two poles and a sagging striped panel in four colours.
	for sx: float in [-1.0, 1.0]:
		k.rod(Vector3(sx * 2.6, 1.0, -0.5), Vector3(sx * 2.6, 2.05, -0.5), 0.05, STEEL, 6)
	var stripes: Array[Color] = [PATCH_CREAM, RUST, PATCH_CREAM, PATCH_TEAL]
	for i: int in range(4):
		k.box(Vector3(-2.1 + 1.4 * float(i), 2.0, -0.18), Vector3(1.42, 0.07, 1.4), stripes[i], 0.03, 0.0, 0.0, Vector3(-9.0, 0.0, 0.0))
	# Gear: a tool case with a handle, a lantern, a coil of cable.
	k.box(Vector3(-1.82, 1.25, 0.0), Vector3(0.62, 0.4, 0.38), Color8(201, 138, 58), 0.07)
	k.box(Vector3(-1.82, 1.47, 0.0), Vector3(0.26, 0.06, 0.1), dark, 0.025)
	k.can(Vector3(0.0, 1.06, 0.0), 0.2, 0.34, trim, 0.05, 12)
	k.ball(Vector3(0.0, 1.5, 0.0), 0.16, MoonLook.WINDOW_GLOW, 10, 0.8)
	k.can(Vector3(0.0, 1.43, 0.0), 0.22, 0.05, dark, 0.02, 12)
	for i: int in range(3):
		k.can(Vector3(1.82, 1.06 + 0.11 * float(i), 0.0), 0.28, 0.12, PATCH_CREAM if i != 1 else RUST, 0.04, 14)
	return _keep("belt_shop", k)


## The claim gate (2.6 wide, 2 tall, 1.4 deep): two round posts, a hazard-striped lintel, a dark hatch with
## three bars and a lit sign strip. Sits on the ground.
static func claim_gate() -> ArrayMesh:
	if _built.has("claim_gate"):
		return _cached("claim_gate")
	var f: Dictionary = _family(&"belt")
	var wall: Color = f["wall"]
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(0.0, 0.1, 0.0), Vector3(2.7, 0.2, 1.4), dark, 0.08)
	for sx: float in [-1.0, 1.0]:
		k.can(Vector3(sx * 1.05, 0.0, 0.0), 0.3, 1.85, wall, 0.1, 12, 0.0, wall.lightened(0.1))
		k.can(Vector3(sx * 1.05, 0.5, 0.0), 0.33, 0.12, dark, 0.04, 12)
	k.box(Vector3(0.0, 1.8, 0.0), Vector3(2.7, 0.4, 1.1), wall.lightened(0.05), 0.12)
	for i: int in range(6):
		k.box(Vector3(-1.1 + 0.44 * float(i), 1.8, 0.56), Vector3(0.24, 0.3, 0.05), f["accent"] if i % 2 == 0 else dark, 0.02, 0.0, 0.0, Vector3(0.0, 0.0, 14.0))
	k.box(Vector3(0.0, 0.85, 0.05), Vector3(1.55, 1.4, 0.8), dark, 0.12)
	for i: int in range(3):
		k.box(Vector3(0.0, 0.5 + 0.38 * float(i), 0.45), Vector3(1.4, 0.07, 0.07), Color(0.5, 0.5, 0.52), 0.03)
	k.box(Vector3(0.0, 1.58, 0.58), Vector3(1.0, 0.08, 0.06), MoonLook.SCREEN_GLOW, 0.025, 0.0, 0.7)
	return _keep("claim_gate", k)


## The sealed can on its plinth (plinth 2.2 x 0.5 x 2.2, can 1.6 x 1.4 x 1.6): a tin drum with a seam, a wax-sealed lid
## and a warm round window.
static func belt_can() -> ArrayMesh:
	if _built.has("belt_can"):
		return _cached("belt_can")
	var f: Dictionary = _family(&"belt")
	var dark: Color = f["dark"]
	var tin: Color = Color(0.62, 0.64, 0.66)
	var k := MoonKit.new(f["dust"])
	k.lathe(Vector3.ZERO, PackedVector2Array([Vector2(1.25, 0.0), Vector2(1.18, 0.5), Vector2(0.0, 0.5)]), Color(0.27, 0.25, 0.24), [], 12)
	for i: int in range(8):
		k.ball(_ring_at(1.05, TAU * float(i) / 8.0 + 0.2, 0.52), 0.06, dark, 6)
	k.can(Vector3(0.0, 0.5, 0.0), 0.86, 1.4, tin, 0.12, 20, 0.0, Color(0.74, 0.76, 0.78))
	k.can(Vector3(0.0, 0.62, 0.0), 0.875, 0.1, RUST, 0.03, 20)
	k.can(Vector3(0.0, 1.62, 0.0), 0.875, 0.1, RUST, 0.03, 20)
	k.box(Vector3(0.0, 1.15, 0.0), Vector3(0.05, 1.2, 1.76), tin.darkened(0.12), 0.015)
	k.can(Vector3(0.0, 1.9, 0.0), 0.34, 0.07, SOCK_RED, 0.03, 12)
	k.ball(Vector3(0.0, 1.92, 0.0), 0.12, SOCK_RED.lightened(0.1), 8)
	k.box(Vector3(0.0, 1.25, 0.88), Vector3(0.96, 0.58, 0.09), Color8(201, 138, 58), 0.2)
	k.box(Vector3(0.0, 1.25, 0.94), Vector3(0.74, 0.38, 0.07), MoonLook.WINDOW_GLOW, 0.17, 0.0, 0.75)
	return _keep("belt_can", k)


## The weighing bench (2 x 0.9 x 1) with a top plank on two crates, a coil spring with its mass, and the hook post.
static func belt_bench() -> ArrayMesh:
	if _built.has("belt_bench"):
		return _cached("belt_bench")
	var f: Dictionary = _family(&"belt")
	var dark: Color = f["dark"]
	var k := MoonKit.new(f["dust"])
	k.box(Vector3(-0.62, 0.39, 0.0), Vector3(0.7, 0.78, 0.86), RUST, 0.09)
	k.box(Vector3(0.62, 0.39, 0.0), Vector3(0.7, 0.78, 0.86), PATCH_TEAL, 0.09)
	for sx: float in [-0.62, 0.62]:
		k.box(Vector3(sx, 0.4, 0.44), Vector3(0.4, 0.36, 0.03), dark, 0.02)
	k.box(Vector3(0.0, 0.84, 0.0), Vector3(2.1, 0.12, 1.1), Color8(139, 107, 74), 0.05)
	# Inertial balance: a coil spring (stacked rings) with a squat mass on top.
	for i: int in range(5):
		k.can(Vector3(0.4, 0.9 + 0.06 * float(i), 0.0), 0.08, 0.065, STEEL, 0.01, 8)
	k.can(Vector3(0.4, 1.17, 0.0), 0.2, 0.16, Color(0.7, 0.72, 0.74), 0.05, 12)
	# Hanging scale: a post with a hook.
	k.rod(Vector3(-0.5, 0.9, 0.0), Vector3(-0.5, 1.75, 0.0), 0.04, dark, 6)
	k.rod(Vector3(-0.5, 1.75, 0.0), Vector3(-0.3, 1.75, 0.0), 0.03, dark, 6)
	k.ball(Vector3(-0.3, 1.69, 0.0), 0.07, MoonLook.WINDOW_GLOW, 8, 0.6)
	return _keep("belt_bench", k)


# --- Dressing a place -----------------------------------------------------------------------------

## The console, in the place's colours: the old boxes (and the unseen solid) stay, the new body stands over them.
static func dress_console(root: Node3D, family: StringName) -> void:
	for child: Node in root.get_children():
		var piece := child as MeshInstance3D
		if piece != null:
			piece.visible = false
	place(root, "ConsoleLook", console(family), Vector3.ZERO)
	CuteLook.add_blob_shadow(root, Vector2(0.95, 0.6), 0.4)


## Phobos: the station, its research desk with the cactus and the round hatch.
static func dress_phobos(hub: Node3D, desk_at: Vector3, hatch_at: Vector3) -> void:
	var id: StringName = _hub_id(hub)
	if gets(id, &"station"):
		hide_old(hub, ["Station", "StationDoor", "StationDome"])
		empty_detail(hub.get_node_or_null("StationDetail"))
		var station_look: MeshInstance3D = place(hub, "StationLook", station(), Vector3(2.0, 0.0, -14.0))
		CuteLook.add_blob_shadow(station_look, Vector2(12.6, 4.6), 0.35)
	if gets(id, &"desk"):
		hide_old(hub, ["ResearchDesk", "ResearchScreen"])
		var desk_look: MeshInstance3D = place(hub, "DeskLook", phobos_desk(), desk_at)
		CuteLook.add_blob_shadow(desk_look, Vector2(1.1, 0.7), 0.4)
	if gets(id, &"hatch"):
		hide_old(hub, ["HatchPlate", "HatchLid"])
		empty_detail(hub.get_node_or_null("HatchTrim"))
		place(hub, "HatchLook", hatch(&"phobos"), hatch_at)


## Deimos: the drum hab, the pod with the lone chair, the round deep hatch and softened cache crates.
static func dress_deimos(hub: Node3D, hab_at: Vector3, pod_at: Vector3, hatch_at: Vector3) -> void:
	var id: StringName = _hub_id(hub)
	if gets(id, &"hab"):
		hide_old(hub, ["HabSkirt", "HabBody", "HabRoof", "HabDish", "HabDoor", "HabPortA"])
		empty_detail(hub.get_node_or_null("HabDetail"))
		var hab_look: MeshInstance3D = place(hub, "HabLook", deimos_hab(), hab_at)
		CuteLook.add_blob_shadow(hab_look, Vector2(5.4, 5.4), 0.32)
	if gets(id, &"pod"):
		hide_old(hub, ["PodShell", "PodGlass", "PodWarmth"])
		empty_detail(hub.get_node_or_null("PodTrim"))
		var pod_look: MeshInstance3D = place(hub, "PodLook", pod(), pod_at)
		CuteLook.add_blob_shadow(pod_look, Vector2(1.2, 1.7), 0.4)
	if gets(id, &"chair"):
		# Against the pod's side, turned to Mars; the pod's solid reaches out over it so nobody walks through the chair or the thermos.
		var chair_at: Vector3 = pod_at + CHAIR_OFFSET
		var chair: MeshInstance3D = place(hub, "LoneChair", lone_chair(), chair_at, -90.0)
		CuteLook.add_blob_shadow(chair, Vector2(0.6, 0.5), 0.35)
		_widen_pod_solid(hub)
	if gets(id, &"hatch"):
		hide_old(hub, ["DeepHatchPlate", "DeepHatchLid", "DeepHatchCollar"])
		place(hub, "DeepHatchLook", hatch(&"deimos"), hatch_at)
	if gets(id, &"cache"):
		var cache_look: MeshInstance3D = place(hub, "CacheDress", cache_dress(), Vector3(10.0, 0.0, -8.0))
		CuteLook.add_blob_shadow(cache_look, Vector2(1.9, 1.5), 0.35)
		for piece_name: String in ["CrateA", "CrateB", "CrateC", "CacheLidShut", "CacheLidOpen", "CacheWarmLiner", "CachePadlock", "CacheLatchOpen"]:
			var piece: Node = hub.find_child(piece_name, true, false)
			soften(piece, 0.08)
		var trim: Node = hub.get_node_or_null("CacheTrim")
		if trim != null:
			for child: Node in trim.get_children():
				soften(child, 0.03)


## The belt: the patched hab, the shop, the claim gate, the sealed can and the weighing bench. Whatever the hub's
## table entry leaves out stays as it was (Frostline Base has its own, in FrostlineProps).
static func dress_belt(hub: Node3D, hab_at: Vector3, shop_at: Vector3, gate_at: Vector3, can_at: Vector3, bench_at: Vector3) -> void:
	var id: StringName = _hub_id(hub)
	if gets(id, &"hab") and hub.has_node("HabBody"):
		hide_old(hub, ["HabBody", "HabRoof", "HabDoor", "HabWindow", "HabDish", "HabMast"])
		var hab_look: MeshInstance3D = place(hub, "HabLook", belt_hab(), hab_at)
		CuteLook.add_blob_shadow(hab_look, Vector2(4.6, 3.6), 0.35)
		# The two barrels by the hab are out in the open, so each has a solid of its own.
		add_solid(hub, "BarrelWestSolid", hab_at + Vector3(-3.5, 0.475, 3.05), _cylinder_shape(0.42, 0.95))
		add_solid(hub, "BarrelEastSolid", hab_at + Vector3(3.5, 0.425, 3.1), _cylinder_shape(0.4, 0.85))
	if gets(id, &"shop"):
		hide_old(hub, ["ShopCounter"])
		for child: Node in hub.get_children():
			if String(child.name).begins_with("Shop_") and child is Node3D:
				(child as Node3D).visible = false
		var shop_look: MeshInstance3D = place(hub, "ShopLook", belt_shop(), shop_at)
		CuteLook.add_blob_shadow(shop_look, Vector2(3.2, 1.2), 0.35)
		# The sign goes above the awning, not across it.
		for child: Node in hub.get_children():
			var label := child as Label3D
			if label != null and label.position.is_equal_approx(shop_at + Vector3(0.0, 2.2, 0.0)):
				label.position = shop_at + Vector3(0.0, SHOP_LABEL_Y, 0.0)
	if gets(id, &"gate") and hub.has_node("ClaimHatch"):
		hide_old(hub, ["ClaimHatch"])
		var gate_look: MeshInstance3D = place(hub, "GateLook", claim_gate(), gate_at)
		CuteLook.add_blob_shadow(gate_look, Vector2(1.7, 1.0), 0.4)
	if gets(id, &"can") and hub.has_node("CanBody"):
		hide_old(hub, ["CanPlinth", "CanBody", "CanWindow"])
		var can_look: MeshInstance3D = place(hub, "CanLook", belt_can(), can_at)
		CuteLook.add_blob_shadow(can_look, Vector2(1.5, 1.5), 0.4)
	if gets(id, &"bench") and hub.has_node("BalanceBench"):
		hide_old(hub, ["BalanceBench", "BalanceSpring", "BalanceMass", "ScaleHook"])
		var bench_look: MeshInstance3D = place(hub, "BenchLook", belt_bench(), bench_at)
		CuteLook.add_blob_shadow(bench_look, Vector2(1.3, 0.8), 0.4)


## The two utility crate groups beside a station or hab: a stack and a single crate, each with a soft shadow.
static func add_crates(group: Node3D, family: StringName, stack_at: Vector3, stack_yaw: float, single_at: Vector3, single_yaw: float, single_size: Vector3) -> void:
	var stack: MeshInstance3D = place(group, "CrateStackLook", crate_stack(family), stack_at, stack_yaw)
	CuteLook.add_blob_shadow(stack, Vector2(0.9, 0.75), 0.35)
	var single: MeshInstance3D = place(group, "CrateLook", crate(family, single_size), single_at, single_yaw)
	CuteLook.add_blob_shadow(single, Vector2(single_size.x * 0.85, single_size.z * 0.85), 0.35)


## A continuous skin for worn stone, draped fabric and dust. Rows run from crown to
## foot, clockwise around +Y. A single point closes a ring without a seam at the pole.
class Contour extends MoonKit:
	var _last: int
	var _width: int
	var _first: int

	func point(p: Vector3, tint: Color) -> void:
		_matte.vertices.append(p)
		_matte.colours.append(tint)
		_matte.normals.append(Vector3.ZERO)

	func row(count: int, first: bool = false, loop: bool = true) -> void:
		var start: int = _matte.vertices.size() - count
		if first:
			_first = start
		else:
			var n: int = maxi(count, _width)
			for i: int in range(n if loop else n - 1):
				var j: int = (i + 1) % n
				var a: int = _last + i % _width
				var b: int = start + j % count
				if count > 1:
					_face(a, start + i, b)
				if _width > 1:
					_face(a, b, _last + j)
		_last = start
		_width = count

	## Record the continuous piece alongside the kit parts it supports.
	func end_part() -> void:
		_mark(_matte, _first)

	func _face(a: int, b: int, c: int) -> void:
		var v: PackedVector3Array = _matte.vertices
		var normal: Vector3 = (v[c] - v[a]).cross(v[b] - v[a]).normalized()
		_matte.indices.append_array([a, b, c])
		_matte.normals[a] += normal
		_matte.normals[b] += normal
		_matte.normals[c] += normal

	# Exact poles avoid slivers when the kit spins a tiny nonzero end radius.
	func ball(at: Vector3, radius: float, colour: Color, segments: int = 10, glow: float = 0.0) -> void:
		lathe(at, [Vector2(0, -radius), Vector2(0.72, -0.72) * radius, Vector2(radius, 0),
			Vector2(0.72, 0.72) * radius, Vector2(0, radius)], colour, [], segments, glow)

	func stripe(at: Vector3, width: float, depth: float, turn: float, tint: Color) -> void:
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.5, 0.5]:
				point(at + Vector3(width * x, 0, depth * z).rotated(Vector3.UP, turn), tint)
			row(2, x < 0, false)

	func finish() -> ArrayMesh:
		for i: int in _matte.normals.size():
			_matte.normals[i] = _matte.normals[i].normalized()
		return super.finish()

	## Fit the vertices themselves, since surveys read the untransformed mesh.
	func fit(size: Vector3, center: Vector3 = Vector3.ZERO) -> void:
		var bounds := AABB(_matte.vertices[0], Vector3.ZERO)
		for p: Vector3 in _matte.vertices:
			bounds = bounds.expand(p)
		var scale_by: Vector3 = size / bounds.size
		for i: int in _matte.vertices.size():
			_matte.vertices[i] = (_matte.vertices[i] - bounds.get_center()) * scale_by + center
			_matte.normals[i] /= scale_by


static func wheel(k: MoonKit, at: Vector3, tint: Color) -> void:
	k.lathe(at, [Vector2(0.16, 0), Vector2(0.2, -0.04), Vector2(0.24, 0), Vector2(0.2, 0.04), Vector2(0.16, 0)], tint, [], 12)
	k.can(at - Vector3.UP * 0.12, 0.069, 0.18, STEEL, 0.02, 8)
	for i: int in 3:
		k.rod(at, at + _ring_at(0.2, TAU * i / 3, 0), 0.026, tint, 6)


## Read the same alternating triangles as MoonGround, before its scattered pebbles.
class Relief:
	var grid := PackedVector3Array()
	var width: int
	var step: float

	func _init(hub: Node3D) -> void:
		var ground := hub.get_node_or_null("Relief") as MeshInstance3D
		if ground != null:
			grid = ground.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			while grid[width].z == grid[0].z:
				width += 1
			step = grid[width / 2 + 1].x

	func height(p: Vector3) -> float:
		if grid.is_empty():
			return 0.0
		var x: float = p.x / step + float(width / 2)
		var z: float = p.z / step + float(width / 2)
		var a: int = floori(z) * width + floori(x)
		var dx: float = x - floorf(x)
		var dz: float = z - floorf(z)
		var right: int = 1
		if (floori(z) + floori(x)) % 2:
			a += 1
			dx = 1.0 - dx
			right = -1
		if dx + dz > 1.0:
			return grid[a + width + right].y * (dx + dz - 1.0) + grid[a + width].y * (1.0 - dx) + grid[a + right].y * (1.0 - dz)
		return grid[a].y * (1.0 - dx - dz) + grid[a + right].y * dx + grid[a + width].y * dz

	## Follow the slope without changing a drift's surveyed XZ footprint.
	func seat(node: MeshInstance3D, drift: bool) -> void:
		var points: PackedVector3Array = node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var low: float = INF
		var high: float = -INF
		if drift:
			# The plane that lies closest to the ground all along the rim (least squares).
			var rim: Array[Vector3] = []
			var mean := Vector3.ZERO
			for p: Vector3 in points:
				if p.y < 0.001:
					rim.append(Vector3(p.x, height(node.transform * p), p.z))
					mean += rim[-1]
			mean /= rim.size()
			var xx: float = 0.0
			var zz: float = 0.0
			var xz: float = 0.0
			var xh: float = 0.0
			var zh: float = 0.0
			for p: Vector3 in rim:
				var d: Vector3 = p - mean
				xx += d.x * d.x
				zz += d.z * d.z
				xz += d.x * d.z
				xh += d.x * d.y
				zh += d.z * d.y
			var det: float = xx * zz - xz * xz
			node.basis.x.y = (xh * zz - zh * xz) / det
			node.basis.z.y = (zh * xx - xh * xz) / det
		for p: Vector3 in points:
			if p.y > 0.001:
				continue
			var at: Vector3 = node.transform * p
			var ground: float = height(at) - at.y
			low = minf(low, ground)
			high = maxf(high, ground)
		node.position.y += (low + high) * 0.5 - 0.001 if drift else low - 0.025


static func stone(which: int, body: Color, dust: Color) -> ArrayMesh:
	var key: String = "stone%d%s%s" % [which, body, dust]
	if _built.has(key):
		return _cached(key)
	var k := Contour.new(dust)
	for piece: int in (2 if which % 2 == 0 else 1):
		var at := Vector3.ZERO if piece == 0 else Vector3(0.45, 0, -0.25)
		var scale_by := Vector3.ONE if piece == 0 else Vector3(0.52, 0.58, 0.5)
		var n: int = 13 if piece == 0 else 8
		var cap: Color = body.lerp(dust.lightened(0.15), 0.68)
		k.point(at + Vector3(-0.09, 1, 0.04) * scale_by, cap)
		k.row(1, true)
		for j: int in 6:
			for i: int in n:
				var a: float = TAU * i / n
				var wobble: float = sin(which + a * 3) + 0.42 * cos(5 * a - which)
				var r: float = [0.22, 0.34, 0.43, 0.46, 0.49, 0.56][j]
				var y: float = [0.92, 0.78, 0.48, 0.29, 0.21, 0.0][j]
				var p: Vector3 = _ring_at(r * (1 + 0.09 * wobble), a, y)
				p.x = minf(p.x, 0.37 - 0.18 * y + 0.1 * p.z + (0.16 if j == 5 else 0.0))
				p.y *= 1.0 + 0.08 * wobble
				var tint: Color = [cap, body.lightened(0.08), body, body.darkened(0.15), dust, dust.darkened(0.2)][j]
				k.point(at + p * scale_by, tint)
			k.row(n)
		k.end_part()
	return _keep(key, k)


static func drift(body: Color, crest: Color) -> ArrayMesh:
	var key: String = "drift%s%s" % [body, crest]
	if _built.has(key):
		return _cached(key)
	var k := Contour.new(body)
	# A crescent: the wind climbs the long side to a wandering crest and drops off the short one, and the
	# two horns trail downwind. The skirt keeps the ground's tone, so no edge shows on the plain.
	for j: int in 13:
		var u: float = j / 6.0 - 1.0
		var tall: float = pow(1.0 - u * u, 0.8) * (1.0 + 0.12 * sin(5 * u + 1))
		var half: float = 0.09 + 0.33 * sqrt(1.0 - u * u) * (1.0 + 0.13 * sin(4 * u))
		var middle: float = 0.18 * u * u + 0.03 * sin(6 * u + 2)
		for i: int in 9:
			var v: float = [-1, -0.72, -0.44, -0.16, 0.1, 0.32, 0.5, 0.74, 1][i]
			var rise: float = tall * ([0, 0.2, 0.42, 0.62, 0.86, 1, 0.62, 0.17, 0][i] as float)
			# Two faint ripples ride the long side and fade toward the horns.
			rise += tall * 0.1 * sin(v * 13 + u * 3) if i in [1, 2, 3] else 0.0
			var tint: Color = body.lerp(crest, clampf(rise, 0, 1))
			if i in [6, 7]:
				tint = body.darkened(0.14 * tall)
			k.point(Vector3(u * 0.5, rise, middle + half * v), tint)
		k.row(9, j == 0, false)
	k.fit(Vector3.ONE, Vector3.UP * 0.5)
	k.end_part()
	return _keep(key, k)


static func tracks(k: MoonKit, at: Vector3, count: int, tint: Color) -> void:
	for i: int in count:
		var foot: Vector3 = at + Vector3(0.14 * (i % 2), 0, -0.24 * i)
		k.box(foot, Vector3(0.102, 0.005, 0.11), tint, 0.002, 12)
		k.box(foot + Vector3(0.02, 0, 0.093), Vector3(0.087, 0.005, 0.05), tint, 0.002, 12)


static func camp_patch() -> ArrayMesh:
	if _built.has("camp_patch"):
		return _cached("camp_patch")
	var k := Contour.new(MoonLook.CAMP_PATCH_COLOR)
	k.point(Vector3.UP * 0.018, MoonLook.CAMP_PATCH_COLOR)
	k.row(1, true)
	for j: int in 3:
		for i: int in 32:
			var a: float = TAU * i / 32
			var r: float = 2.56 + 0.53 * j + 0.13 * sin(a * 7) + 0.22 * cos(a * 3)
			k.point(_ring_at(r, a, -0.039 if j == 2 else 0.018), MoonLook.CAMP_PATCH_RIM if j == 1 else MoonLook.CAMP_PATCH_COLOR)
		k.row(32)
	k.end_part()
	for x: float in [-1.62, 0.76]:
		tracks(k, Vector3(x, 0.019, 2.48), 6, MoonLook.CAMP_PATCH_COLOR.darkened(0.32))
	for i: int in 9:
		var r: float = 0.068 + i * 0.006
		k.lathe(_ring_at(2.94 + 0.09 * sin(i), 1.2 * i, 0), [Vector2(r, -0.017), Vector2(0.78 * r, 0.036), Vector2(0, 0.048)], MoonLook.DEIMOS_RIM, [], 6)
	return _keep("camp_patch", k)


static func canvas() -> ArrayMesh:
	if _built.has("canvas"):
		return _cached("canvas")
	var k := Contour.new(MoonLook.CAMP_WINDBREAK_PANEL)
	var cord: Color = MoonLook.CAMP_WINDBREAK_STRIPE
	for face: int in 2:
		for j: int in 7:
			var y: float = [0.74, 0.69, 0.59, 0.52, 0.37, 0.11, 0.06][j]
			for i: int in 9:
				var x: float = (i - 4) * (0.25 if face else -0.25)
				var sag: float = (1.0 - x * x) * (0.08 + 0.1 * sin(4 * y))
				var p := Vector3(x, y - 0.28 * sag, sag - 0.05 * y + 0.005 * face)
				k.point(p, cord if j in [0, 2, 3, 6] else MoonLook.CAMP_WINDBREAK_PANEL)
			k.row(9, j == 0, false)
		k.end_part()
	for x: float in [-1, 1]:
		var bend := Vector3(x, 0.42, 0.01)
		k.rod(Vector3(x, -0.04, 0), bend, 0.045, STEEL)
		k.rod(bend, Vector3(x, 0.8, -0.05), 0.045, STEEL)
		for y: float in [0.09, 0.64, 0.71]:
			k.can(Vector3(x, y, -0.05 * y), 0.062, 0.05, cord, 0.015, 7)
	k.box(Vector3(-0.26, 0.24, 0.147), Vector3(0.28, 0.18, 0.035), PATCH_CREAM, 0.01, -6, 0, Vector3(-8, 0, 10))
	return _keep("canvas", k)


static func find_case(data: bool) -> ArrayMesh:
	var key: String = "data_case" if data else "padded_crate"
	if _built.has(key):
		return _cached(key)
	var k := Contour.new(MoonLook.PHOBOS_RIM)
	var amber: Color = FAMILY[&"phobos"]["accent"]
	if data:
		k.box(Vector3(0, 0.32, 0), Vector3(0.91, 0.66, 0.56), MoonLook.PHOBOS_STATION, 0.13)
		for s: float in [-1, 1]:
			for h: float in [0.112, 0.54]:
				k.box(Vector3(s * 0.387, h, 0), Vector3(0.2, 0.25, 0.63), STEEL, 0.088)
			k.rod(Vector3(s * 0.22, 0.62, 0), Vector3(s * 0.16, 0.81, 0), 0.045, amber)
		k.rod(Vector3(-0.18, 0.81, 0), Vector3(0.18, 0.81, 0), 0.049, amber)
		var tilt := Vector3(-32, 0, 0)
		k.box(Vector3(0, 0.44, 0.25), Vector3(0.65, 0.44, 0.19), MoonLook.DARK_METAL, 0.075, 0, 0, tilt)
		k.box(Vector3(0, 0.5, 0.33), Vector3(0.52, 0.28, 0.07), MoonLook.SCREEN_GLOW, 0.03, 0, 0.9, tilt)
	else:
		_crate_into(k, Vector3.ZERO, Vector3(0.95, 0.65, 0.85), MoonLook.CRATE_PHOBOS, STEEL)
		k.box(Vector3(0, 0.546, 0), Vector3(0.99, 0.068, 0.89), amber, 0.03)
		k.box(Vector3(0, 0.62, 0), Vector3(0.26, 0.13, 0.91), MoonLook.CRATE_PHOBOS_TRIM, 0.05)
		k.box(Vector3(0, 0.52, 0.45), Vector3(0.18, 0.2, 0.06), amber)
	return _keep(key, k)


static func wipe_stop() -> ArrayMesh:
	if _built.has("wipe_stop"):
		return _cached("wipe_stop")
	var k := MoonKit.new(MoonLook.DEIMOS_DUST)
	var trim: Color = MoonLook.DEIMOS_HAB_SKIRT
	var enamel: Color = MoonLook.DEIMOS_HAB_BODY
	k.lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.48, -0.02), Vector2(0.51, 0.06), Vector2(0.45, 0.13), Vector2(0.28, 0.19),
		Vector2(0.24, 0.53), Vector2(0.32, 0.67), Vector2(0.56, 0.9), Vector2(0.59, 1.03), Vector2(0.55, 1.09),
		Vector2(0.47, 1.09), Vector2(0.43, 0.96), Vector2(0.23, 0.8), Vector2(0, 0.8)]), enamel,
		[trim, trim, STEEL, enamel, trim, enamel, trim, trim, enamel, enamel, STEEL, MoonLook.DARK_METAL], 20)
	for s: float in [-1, 1]:
		k.rod(Vector3(s * 0.3, 0.84, -0.34), Vector3(s * 0.3, 1.32, -0.4), 0.038, STEEL)
	k.rod(Vector3(-0.35, 1.31, -0.4), Vector3(0.35, 1.31, -0.4), 0.043, trim)
	k.rod(Vector3(-0.27, 1.31, -0.4), Vector3(0.27, 1.31, -0.4), 0.134, PATCH_CREAM, 14)
	k.box(Vector3(0, 1.2, -0.26), Vector3(0.39, 0.26, 0.04), PATCH_CREAM, 0.016, 0, 0, Vector3(-15, 0, 0))
	k.box(Vector3(0, 0.72, 0.42), Vector3(0.72, 0.37, 0.22), trim, 0.09)
	k.box(Vector3(0, 0.73, 0.53), Vector3(0.56, 0.23, 0.07), MoonLook.SCREEN_GLOW, 0.03, 0, 0.85)
	k.box(Vector3(0, 0.07, 0.47), Vector3(0.74, 0.12, 0.4), STEEL)
	for i: int in 6:
		k.box(Vector3(0.1 * i - 0.25, 0.13, 0.5), Vector3(0.046, 0.022, 0.21), MoonLook.DARK_METAL)
	return _keep("wipe_stop", k)


static func ladder_hatch() -> ArrayMesh:
	if _built.has("ladder_hatch"):
		return _cached("ladder_hatch")
	var k := Contour.new(MoonLook.DEIMOS_DUST)
	k.box(Vector3.UP * 0.053, Vector3(2, 0.15, 2), MoonLook.HATCH_RIM, 0.065)
	k.box(Vector3.UP * 0.08, Vector3(1.64, 0.16, 1.64), MoonLook.DARK_METAL, 0.07)
	for s: float in [-1, 1]:
		for i: int in 3:
			k.can(Vector3(s * 0.9, 0.12, 0.8 * (i - 1)), 0.054, 0.05, STEEL, 0.015, 6)
		k.rod(Vector3(s * 0.34, 0.1, -0.5), Vector3(s * 0.34, 2.53, -0.5), 0.067, STEEL)
		k.ball(Vector3(s * 0.34, 2.53, -0.5), 0.072, MoonLook.PAD_STRIPE)
	for i: int in 6:
		var at := Vector3(0, 0.32 + 0.4 * i, -0.5)
		k.rod(at - Vector3.RIGHT * 0.34, at + Vector3.RIGHT * 0.34, 0.046, MoonLook.PAD_STRIPE)
	wheel(k, Vector3(0, 0.25, 0.18), SOCK_RED)
	return _keep("ladder_hatch", k)


static func cache_mat() -> ArrayMesh:
	if _built.has("cache_mat"):
		return _cached("cache_mat")
	var k := MoonKit.new(MoonLook.DEIMOS_DUST)
	for i: int in 12:
		k.box(Vector3(0, 0.012, (i - 5.5) * 0.25), Vector3(4, 0.067, 0.244), MoonLook.DEIMOS_DUST_LIGHT.darkened(0.04 * (i % 3)), 0.03)
	for x: float in [-1.77, 1.77]:
		k.box(Vector3(x, 0.019, 0), Vector3(0.085, 0.061, 3), PATCH_CREAM, 0.027)
	return _keep("cache_mat", k)


static func stake() -> ArrayMesh:
	if _built.has("stake"):
		return _cached("stake")
	var k := MoonKit.new(MoonLook.DEIMOS_DUST)
	k.can(Vector3.DOWN * 0.035, 0.04, 0.515, MoonLook.CAMP_STAKE_COLOR, 0.015, 7)
	k.can(Vector3.UP * 0.41, 0.065, 0.06, MoonLook.CAMP_WINDBREAK_STRIPE, 0.015, 7)
	return _keep("stake", k)
