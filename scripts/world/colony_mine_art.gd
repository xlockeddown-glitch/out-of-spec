class_name ColonyMineArt
extends RefCounted
## The first shift's tools. Local +Z faces the yard, Y zero is the floor.
## The same little five-petal punch turns up on their tags and tool cases.

const IRON := Color("#494052")
const STEEL := Color("#83788a")
const PLUM := Color("#774459")
const LEATHER := Color("#774532")
const WOOD := Color("#ae6a45")
const HONEY := Color("#d79562")
const CLAY := Color("#c26947")
const COPPER := Color("#e5ab73")
const LINEN := Color("#f6dfba")
const TWINE := Color("#d9b381")
const SAGE := Color("#92a575")
const PINE := Color("#526754")
const FRONT := Vector3(90, 0, 0)
const ACROSS := Vector3(0, 0, -90)


static func _flower(k: RoundKit, at: Vector3, radius: float) -> void:
	for i: int in 5:
		var angle: float = TAU * i / 5.0
		var stem := Vector3(-sin(angle), cos(angle), 0)
		k.ball(Vector3(0.59, 0.96, 0.32) * radius, LINEN, at + stem * radius * 0.55, Vector3(0, 0, rad_to_deg(angle)), 6)
	k.ball(Vector3(0.72, 0.72, 0.4) * radius, COPPER, at + Vector3.BACK * radius * 0.1, Vector3.ZERO, 7)


## Salvaged runners, a bundle of three sawn props and a punched tally on the front.
static func add_shoring(crate: Node3D) -> void:
	var art := Node3D.new()
	art.name = CaveProps.ART
	art.set_meta(CaveProps.KIND, "prop_crate")
	art.set_meta(CaveProps.SHOWN, 0.0)
	crate.add_child(art)
	RoundKit.node(art, "Body", "mine_shoring", _shoring)


static func _shoring(k: RoundKit) -> void:
	for z: float in [-0.34, 0.34]:
		k.box(Vector3(1.34, 0.13, 0.18), IRON, Vector3(0, 0.065, z), Vector3.ZERO, 0.08)
	k.box(Vector3(1.42, 0.105, 1.05), LEATHER, Vector3(0, 0.15, 0), Vector3.ZERO, 0.1)
	k.box(Vector3(1.13, 0.48, 0.79), LEATHER, Vector3(0, 0.42, 0), Vector3.ZERO, 0.09)
	for i: int in 3:
		k.box(Vector3(1.2, 0.159, 0.87), HONEY if i == 2 else WOOD, Vector3(0, 0.274 + 0.164 * i, 0), Vector3.ZERO, 0.08, 0.023)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			k.box(Vector3(0.135, 0.56, 0.145), PLUM, Vector3(side * 0.568, 0.445, end * 0.411), Vector3.ZERO, 0.053)
			for y: float in [0.27, 0.61]:
				k.ball(Vector3(0.06, 0.06, 0.044), COPPER, Vector3(side * 0.568, y, end * 0.483), Vector3.ZERO, 6)
	for i: int in 3:
		var x: float = (i - 1) * 0.33
		var long: float = 0.49 if i == 1 else 0.45
		MineProps.timber(k, Vector3(x, 0.796, -long), Vector3(x, 0.796, long), 0.15)
	for z: float in [-0.26, 0.26]:
		k.tube([Vector3(-0.565, 0.64, z), Vector3(-0.48, 0.84, z), Vector3(-0.36, 0.933, z),
			Vector3(0, 0.946, z), Vector3(0.36, 0.933, z), Vector3(0.48, 0.84, z), Vector3(0.565, 0.64, z)], 0.033, TWINE, 8)
	k.box(Vector3(0.33, 0.24, 0.044), PINE, Vector3(-0.09, 0.48, 0.447), Vector3(0, 0, -9), 0.018, 0.012)
	_flower(k, Vector3(-0.09, 0.48, 0.47), 0.087)
	k.can(0.028, 0.022, 0.035, COPPER, Vector3(-0.202, 0.573, 0.45), FRONT, 8)


static func add_fan_crate(crate: Node3D) -> void:
	RoundKit.node(crate, "FanKit", "mine_fan_kit", _fan_crate)


static func _fan_crate(k: RoundKit) -> void:
	for x: float in [-0.26, 0.26]:
		k.box(Vector3(0.107, 0.085, 0.51), IRON, Vector3(x, 0.0425, 0), Vector3.ZERO, 0.05)
	k.box(Vector3(0.74, 0.34, 0.6), PINE, Vector3(0, 0.214, 0), Vector3.ZERO, 0.105, 0.069)
	k.box(Vector3(0.752, 0.058, 0.614), IRON, Vector3(0, 0.354, 0), Vector3.ZERO, 0.105)
	k.box(Vector3(0.775, 0.108, 0.64), SAGE, Vector3(0, 0.408, 0), Vector3.ZERO, 0.11)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(0.079, 0.133, 0.048), COPPER, Vector3(side * 0.24, 0.343, 0.303))
		k.ball(Vector3(0.04, 0.04, 0.025), IRON, Vector3(side * 0.24, 0.312, 0.324), Vector3.ZERO, 6)
	# The folded leather pull, and spare fan tipped up in its cradle.
	k.tube([Vector3(-0.14, 0.245, 0.282), Vector3(-0.102, 0.18, 0.308),
		Vector3(0.102, 0.18, 0.308), Vector3(0.14, 0.245, 0.282)], 0.022, HONEY, 8)
	k.box(Vector3(0.35, 0.105, 0.23), PLUM, Vector3(0, 0.49, 0))
	k.frame = RoundKit.pose(Vector3(0, 0.646, 0), Vector3(-22, 0, 0))
	_rotor(k, 0.192)


static func add_running_fan(fan: Node3D) -> void:
	RoundKit.node(fan, "Blower", "mine_blower", _blower)


static func _blower(k: RoundKit) -> void:
	for x: float in [-0.192, 0.192]:
		k.box(Vector3(0.133, 0.104, 0.49), IRON, Vector3(x, 0.052, 0), Vector3.ZERO, 0.06)
		k.rod(Vector3(x, 0.08, -0.12), Vector3(x, 0.31, 0), 0.041, CLAY)
	k.box(Vector3(0.467, 0.09, 0.278), CLAY, Vector3(0, 0.106, 0), Vector3.ZERO, 0.083)
	# A bent carry bail with a length of old tool grip still wrapped around it.
	k.tube([Vector3(-0.15, 0.54, -0.04), Vector3(-0.115, 0.634, -0.04),
		Vector3(0.115, 0.634, -0.04), Vector3(0.15, 0.54, -0.04)], 0.019, STEEL, 8)
	k.rod(Vector3(-0.085, 0.634, -0.04), Vector3(0.085, 0.634, -0.04), 0.029, TWINE)
	k.frame = RoundKit.pose(Vector3(0, 0.365, 0), Vector3(-12, 0, 0))
	_rotor(k, 0.25)


## Swept vanes under two guard hoops. One replacement vane is still bare copper.
static func _rotor(k: RoundKit, r: float) -> void:
	var base: Transform3D = k.frame
	k.lathe([Vector2(0, -0.127), Vector2(r * 0.65, -0.118), Vector2(r, -0.067),
		Vector2(r, 0.057), Vector2(r * 0.9, 0.072), Vector2(r * 0.83, 0.028), Vector2(0, 0.028)],
		[IRON, PINE, SAGE, LINEN, STEEL, IRON], Vector3.ZERO, FRONT, 20)
	for i: int in 5:
		k.frame = base * RoundKit.pose(Vector3.ZERO, Vector3(0, 0, i * 72 + 13))
		k.ball(Vector3(0.42 * r, 0.78 * r, 0.041), COPPER if i == 1 else LINEN,
			Vector3(0.075 * r, 0.432 * r, 0.046), Vector3(0, 0, -22), 10)
		k.rod(Vector3(0, 0.15 * r, 0.092), Vector3(0, 0.96 * r, 0.072), 0.008, LEATHER, 6)
	k.frame = base
	k.ring(r * 0.93, 0.019, CLAY, Vector3(0, 0, 0.07), FRONT, 20)
	k.ring(r * 0.615, 0.009, COPPER, Vector3(0, 0, 0.082), FRONT, 16)
	k.can(r * 0.246, r * 0.2, 0.091, CLAY, Vector3(0, 0, 0.022), FRONT, 10)
	k.ball(Vector3(0.06, 0.06, 0.038), LINEN, Vector3(0, 0, 0.111), Vector3.ZERO, 8)


static func add_hatch(parent: Node3D, at: Vector3, vent: bool) -> void:
	if vent:
		RoundKit.node(parent, "VentCover", "mine_vent_cover", _cover.bind(true), at)
	else:
		RoundKit.node(parent, "CrawlCover", "mine_crawl_cover", _cover.bind(false), at)


## Same iron frame, hinge pins and fold-flat pull. Timber over the crawl, louvers over the ducts.
static func _cover(k: RoundKit, vent: bool) -> void:
	k.box(Vector3(1.8, 0.074, 1.8), LEATHER, Vector3(0, 0.037, 0), Vector3.ZERO, 0.28)
	k.box(Vector3(1.75, 0.052, 1.75), COPPER, Vector3(0, 0.067, 0), Vector3.ZERO, 0.255)
	k.box(Vector3(1.56, 0.056, 1.56), IRON, Vector3(0, 0.077, 0), Vector3.ZERO, 0.2)
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			k.can(0.036, 0.031, 0.033, LINEN, Vector3(0.758 * side, 0.082, 0.758 * end), Vector3.ZERO, 6)
		k.box(Vector3(0.232, 0.045, 0.28), PLUM, Vector3(side * 0.46, 0.122, -0.657))
		k.can(0.054, 0.054, 0.32, HONEY, Vector3(side * 0.46 - 0.16, 0.118, -0.772), ACROSS, 10)
	if vent:
		for i: int in 7:
			k.box(Vector3(1.33, 0.065, 0.125), SAGE if i != 2 else STEEL, Vector3(0, 0.115, (i - 3) * 0.177),
				Vector3(-14, 0, 0), 0.052, 0.021)
		for x: float in [-0.45, 0.45]:
			k.box(Vector3(0.073, 0.076, 1.26), PINE, Vector3(x, 0.138, 0))
	else:
		for i: int in 5:
			k.box(Vector3(0.269, 0.065, 1.36), WOOD if i % 2 else HONEY, Vector3((i - 2) * 0.277, 0.103, 0),
				Vector3.ZERO, 0.067, 0.017)
		for z: float in [-0.465, 0.418]:
			k.box(Vector3(1.384, 0.054, 0.118), LEATHER, Vector3(0, 0.139, z))
			for x: float in [-0.55, 0.55]:
				k.can(0.031, 0.027, 0.033, COPPER, Vector3(x, 0.149, z), Vector3.ZERO, 7)
	# Cream whipping on the end you lift, worn through in the middle.
	k.box(Vector3(0.5, 0.073, 0.205), PLUM, Vector3(0, 0.129, 0.618), Vector3.ZERO, 0.077)
	k.tube([Vector3(-0.162, 0.144, 0.56), Vector3(-0.162, 0.194, 0.663),
		Vector3(0.162, 0.194, 0.663), Vector3(0.162, 0.144, 0.56)], 0.028, COPPER, 8)
	for x: float in [-0.12, 0.04]:
		k.can(0.037, 0.037, 0.08, LINEN, Vector3(x, 0.194, 0.663), ACROSS, 8)


static func add_charge(parent: Node3D, safe: bool, tint: Color) -> void:
	var key: String = "mine_capped" if safe else "mine_wired"
	RoundKit.node(parent, "Bundle", key, _charge.bind(safe, tint))


## Still tied with the shift's boot leather. The loose leads go away under broad end caps.
static func _charge(k: RoundKit, safe: bool, tint: Color) -> void:
	for p: Vector2 in [Vector2(-0.058, 0.067), Vector2(0.058, 0.067), Vector2(0, 0.16)]:
		k.can(0.057, 0.057, 0.326, tint, Vector3(p.x, p.y, -0.163), FRONT, 10, 0.009)
		k.can(0.044, 0.038, 0.018, tint.lightened(0.22), Vector3(p.x, p.y, 0.154), FRONT, 10)
	for z: float in [-0.093, 0.093]:
		k.box(Vector3(0.241, 0.047, 0.058), LEATHER, Vector3(0, 0.0235, z))
		k.tube([Vector3(-0.105, 0.026, z), Vector3(-0.112, 0.083, z), Vector3(-0.052, 0.193, z),
			Vector3(0, 0.212, z), Vector3(0.052, 0.193, z), Vector3(0.112, 0.083, z),
			Vector3(0.105, 0.026, z)], 0.018, TWINE, 8)
	if safe:
		for z: float in [-0.17, 0.17]:
			k.box(Vector3(0.25, 0.068, 0.234), IRON, Vector3(0, 0.122, z), FRONT, 0.089, 0.022)
			k.box(Vector3(0.182, 0.036, 0.045), LINEN, Vector3(0, 0.122, z + signf(z) * 0.027), FRONT)
	else:
		for side: float in [-1.0, 1.0]:
			var end := Vector3(side * 0.073, 0.275 + side * 0.027, 0.31)
			k.tube(RoundKit.curve([Vector3(0, 0.16, 0.15), Vector3(side * 0.03, 0.186, 0.23),
				Vector3(side * 0.047, 0.251, 0.26), end], 3), 0.014, IRON if side > 0 else LINEN, 7)
			k.rod(end - Vector3.BACK * 0.006, end + Vector3(side * 0.035, 0, 0.05), 0.009, COPPER, 6)


## The reference set travelled like a little lunch tin. Keep the lid, bail, latch and both
## replaceable straps separate on the find. The two straps share a single casting.
static func add_case(parent: Node3D) -> void:
	RoundKit.node(parent, "Enamel", "mine_enamel", _tin)
	RoundKit.node(parent, "Lid", "mine_lid", _lid)
	RoundKit.node(parent, "Bail", "mine_bail", _bail)
	RoundKit.node(parent, "LeftStrap", "mine_strap_left_right", _strap, Vector3(-0.235, 0, 0))
	RoundKit.node(parent, "RightStrap", "mine_strap_left_right", _strap, Vector3(0.235, 0, 0))
	RoundKit.node(parent, "CaseLatch", "mine_latch", _latch, Vector3(0, 0.36, 0.27))


static func _tin(k: RoundKit) -> void:
	for x: float in [-0.235, 0.235]:
		k.box(Vector3(0.13, 0.082, 0.396), LEATHER, Vector3(x, 0.041, 0), Vector3.ZERO, 0.059)
	k.box(Vector3(0.71, 0.315, 0.498), CLAY, Vector3(0, 0.194, 0), Vector3.ZERO, 0.11, 0.068)
	k.box(Vector3(0.73, 0.055, 0.52), PLUM, Vector3(0, 0.313, 0), Vector3.ZERO, 0.113)
	_flower(k, Vector3(-0.112, 0.183, 0.249), 0.067)


static func _lid(k: RoundKit) -> void:
	k.box(Vector3(0.746, 0.11, 0.532), LINEN, Vector3(0, 0.38, 0), Vector3.ZERO, 0.115)
	k.box(Vector3(0.627, 0.069, 0.404), HONEY, Vector3(0, 0.416, 0), Vector3.ZERO, 0.1)


static func _bail(k: RoundKit) -> void:
	k.tube([Vector3(-0.146, 0.43, 0), Vector3(-0.135, 0.512, 0), Vector3(-0.097, 0.54, 0),
		Vector3(0.097, 0.54, 0), Vector3(0.135, 0.512, 0), Vector3(0.146, 0.43, 0)], 0.022, COPPER, 8)
	k.can(0.036, 0.036, 0.174, PLUM, Vector3(-0.087, 0.54, 0), ACROSS, 10)


static func _strap(k: RoundKit) -> void:
	k.box(Vector3(0.398, 0.068, 0.55), LEATHER, Vector3(0, 0.26, 0), Vector3(0, 0, 90), 0.079, 0.014)
	for z: float in [-0.269, 0.269]:
		k.ball(Vector3(0.046, 0.046, 0.037), COPPER, Vector3(0, 0.16, z), Vector3.ZERO, 7)


static func _latch(k: RoundKit) -> void:
	k.box(Vector3(0.142, 0.051, 0.148), COPPER, Vector3(0, -0.015, 0), FRONT, 0.043)
	k.can(0.049, 0.04, 0.033, IRON, Vector3(0, -0.024, 0.016), FRONT, 10)
	k.ball(Vector3(0.039, 0.054, 0.026), TunnelLook.BRASS, Vector3(0, -0.024, 0.049), Vector3.ZERO, 8, RoundKit.GLOW)


static func add_gear(parent: Node3D) -> void:
	RoundKit.node(parent, "Satchel", "mine_satchel", _satchel)
	RoundKit.node(parent, "Bedroll", "mine_bedroll", _bedroll, Vector3(-0.057, 0.403, -0.062), Vector3(0, 5, 4))
	RoundKit.node(parent, "Flask", "mine_flask", _flask, Vector3(0.24, 0, 0.115))


## Canvas slumps left under the weight of the bedroll. Gather the cloth at the belt.
static func _satchel(k: RoundKit) -> void:
	var rows: Array[PackedVector3Array] = []
	# Height, half-width, half-depth, sideways shift.
	for section: Vector4 in [Vector4(0, 0, 0, 0), Vector4(0, 0.204, 0.149, 0),
			Vector4(0.062, 0.26, 0.192, 0), Vector4(0.16, 0.255, 0.187, -0.016),
			Vector4(0.2, 0.243, 0.179, -0.023), Vector4(0.272, 0.254, 0.19, -0.051),
			Vector4(0.36, 0.221, 0.155, -0.064), Vector4(0.387, 0, 0, -0.067)]:
		var row := PackedVector3Array()
		for j: int in 16:
			var angle: float = TAU * j / 16.0
			var puff: float = 1.0 + 0.052 * sin(5 * angle + section.x * 8)
			row.append(Vector3(section.w + section.y * cos(angle) * puff, section.x, section.z * sin(angle) * puff))
		rows.append(row)
	k.skin(rows, [LEATHER, PINE, SAGE, LEATHER, SAGE, PINE, SAGE])
	k.box(Vector3(0.303, 0.177, 0.121), CLAY, Vector3(-0.056, 0.189, 0.164), Vector3(0, 0, -6), 0.056)
	k.box(Vector3(0.327, 0.099, 0.099), HONEY, Vector3(-0.051, 0.255, 0.192), Vector3(0, 0, -6))
	for i: int in 5:
		var x: float = (i - 2) * 0.05
		var at := Vector3(x - 0.052, 0.236 - x * 0.105, 0.241)
		k.rod(at, at + Vector3(0.018, 0.009, 0), 0.005, LINEN, 5)
	k.ball(Vector3(0.052, 0.052, 0.023), PLUM, Vector3(-0.049, 0.181, 0.222), Vector3.ZERO, 8)


static func _bedroll(k: RoundKit) -> void:
	k.can(0.099, 0.106, 0.561, PLUM, Vector3(-0.28, 0, 0), ACROSS, 12)
	for x: float in [-0.186, 0.143]:
		k.can(0.115, 0.115, 0.051, LEATHER, Vector3(x, 0, 0), ACROSS, 12)
		k.box(Vector3(0.063, 0.052, 0.032), COPPER, Vector3(x + 0.025, 0, 0.112))
	k.ring(0.057, 0.012, HONEY, Vector3(0.28, 0, 0), ACROSS, 12)


static func _flask(k: RoundKit) -> void:
	k.lathe([Vector2(0, 0), Vector2(0.064, 0), Vector2(0.085, 0.028), Vector2(0.087, 0.148),
		Vector2(0.078, 0.184), Vector2(0.043, 0.209), Vector2(0.04, 0.238), Vector2(0, 0.238)],
		[IRON, STEEL, LINEN, TWINE, COPPER, LEATHER, LEATHER], Vector3.ZERO, Vector3.ZERO, 12)
	k.can(0.05, 0.049, 0.058, PLUM, Vector3(0, 0.223, 0), Vector3.ZERO, 10)
	k.ring(0.084, 0.01, LEATHER, Vector3(0, 0.072, 0), Vector3.ZERO, 12)


## The same old service bot if the imported heap is missing.
static func add_parts(parent: Node3D) -> void:
	if RobotArt.available(RobotArt.PARTS):
		RobotArt.add_parts(parent)
		return
	RoundKit.node(parent, "Frame", "mine_casing", _casing)
	RoundKit.node(parent, "Eyes", "mine_optics", _optics, Vector3(-0.062, 0.177, 0.161), Vector3(-14, 0, -8))
	RoundKit.node(parent, "Arm", "mine_arm", _arm)


static func _casing(k: RoundKit) -> void:
	k.box(Vector3(0.487, 0.151, 0.351), IRON, Vector3(-0.07, 0.0755, 0), Vector3.ZERO, 0.16)
	k.box(Vector3(0.503, 0.286, 0.375), STEEL, Vector3(-0.07, 0.191, 0), Vector3(0, 0, -8), 0.155, 0.096)
	k.can(0.064, 0.051, 0.098, COPPER, Vector3(-0.148, 0.297, 0), Vector3(0, 0, 8), 8)


static func _optics(k: RoundKit) -> void:
	k.box(Vector3(0.31, 0.102, 0.151), IRON, Vector3.ZERO, FRONT, 0.071)
	for x: float in [-0.069, 0.069]:
		k.can(0.042, 0.036, 0.031, TunnelLook.CRYSTAL, Vector3(x, 0, 0.036), FRONT, 10, 0.007, RoundKit.GLOW)


static func _arm(k: RoundKit) -> void:
	k.can(0.082, 0.064, 0.384, HONEY, Vector3(0.214, 0.091, -0.145), Vector3(90, 21, 0), 10)
	k.ball(Vector3(0.189, 0.17, 0.178), IRON, Vector3(0.322, 0.085, 0.195), Vector3.ZERO, 10)
	k.ring(0.082, 0.019, LEATHER, Vector3(0.232, 0.103, -0.095), Vector3(90, 21, 0), 10)
