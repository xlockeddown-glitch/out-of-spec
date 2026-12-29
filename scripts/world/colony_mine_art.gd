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
