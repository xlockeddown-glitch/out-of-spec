extends Node3D
## A soft heap of damp sand laid right on the terrain. No physics body or input surface.

## The sand found another shelf, so the cleared ground must follow it.
signal moved

const Rules := preload("res://scripts/world/sand_castles.gd")
const RED := Color("#cf6948")
const LIGHT := Color("#f6a569")
const WET := Color("#ae5038")
const CREAM := Color("#ffe2a0")
const TEAL := Color("#318e90")
var center := Vector2.INF
var castles := Node3D.new()
var crabs: Array[Node3D] = []
const COLORS := [Color("#ee5343"), TEAL, Color("#ffd944"), Color("#8970df"), Color("#72b952"), Color("#ff87ba")]
# Corners of each flag in Rules.FLAGS order, one unit wide with y down. outline() rounds them.
# Every corner can be seen from (0.42, 0), so a flag is a fan around that point.
const CLOTH := [
	[Vector2(0, -0.5), Vector2(1.05, 0), Vector2(0, 0.5)],
	[Vector2(0, -0.43), Vector2(0.95, -0.43), Vector2(0.95, 0.43), Vector2(0, 0.43)],
	[Vector2(0, -0.45), Vector2(1.05, -0.45), Vector2(0.62, 0), Vector2(1.05, 0.45), Vector2(0, 0.45)],
	[Vector2(0.5, -0.55), Vector2(1.02, 0), Vector2(0.5, 0.55), Vector2(-0.02, 0)],
	[Vector2(0.32, -0.5), Vector2(0.68, -0.5), Vector2(0.68, -0.18), Vector2(1, -0.18), Vector2(1, 0.18), Vector2(0.68, 0.18),
		Vector2(0.68, 0.5), Vector2(0.32, 0.5), Vector2(0.32, 0.18), Vector2(0, 0.18), Vector2(0, -0.18), Vector2(0.32, -0.18)],
	[Vector2(0.5, -0.24), Vector2(0.7, -0.5), Vector2(0.98, -0.42), Vector2(1.02, -0.06), Vector2(0.5, 0.52),
		Vector2(-0.02, -0.06), Vector2(0.02, -0.42), Vector2(0.3, -0.5)],
]
const FLAG_HEART := Vector2(0.42, 0)
# Rings of sand from the middle to the rim: how far out, and how high above the ground.
const HEAP := [Vector2(0, 0.05), Vector2(0.14, 0.07), Vector2(0.26, 0.045), Vector2(0.38, 0.07), Vector2(0.5, 0.045),
	Vector2(0.62, 0.07), Vector2(0.72, 0.06), Vector2(0.8, 0.12), Vector2(0.87, 0.15), Vector2(0.94, 0.09), Vector2(1, -0.06)]
const AROUND := 48


func _ready() -> void:
	for changed: Signal in [GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed,
			GameState.crops_changed, GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(refresh)
	GameState.castles_changed.connect(draw_castles)
	GameState.farm_loaded.connect(draw_castles)
	refresh()


func refresh() -> void:
	var site: Vector2 = Rules.site(GameState)
	if site == center:
		return
	center = site
	moved.emit()
	if castles.get_parent():
		remove_child(castles)
	for child: Node in get_children():
		child.free()
	add_child(castles)
	draw_castles()
	if not site.is_finite():
		return
	position = Vector3(site.x, 0, site.y)
	var kit := RoundKit.new()
	var rows: Array[PackedVector3Array] = []
	var shades: Array[Color] = []
	for step: Vector2 in HEAP:
		var ring := PackedVector3Array()
		for i: int in AROUND:
			var angle := TAU * i / AROUND
			var p := Vector2.from_angle(angle) * reach(angle) * step.x
			var bump: float = 0.03 * sin(angle * 5 + 1) if step.x > 0.75 and step.x < 1 else 0.0
			ring.append(Vector3(p.x, Terrain.height(site + p, GameState.dug) + step.y + bump, p.y))
		rows.append(ring)
		shades.append(RED.lerp(LIGHT, 0.1 if rows.size() % 2 else 0.26))
	kit.skin(rows, shades, true, RoundKit.MATTE, false, true)
	# Little spilled heaps break up the rim.
	for i: int in 9:
		var angle := TAU * (i + 0.35 * sin(i * 2.4)) / 9
		var p := Vector2.from_angle(angle) * reach(angle) * 0.93
		var wide: float = 0.3 + 0.12 * sin(i * 1.7)
		kit.ball(Vector3(wide, wide * 0.5, wide), RED.lerp(LIGHT, 0.2 + 0.1 * (i % 3)),
				Vector3(p.x, Terrain.height(site + p, GameState.dug) + 0.07, p.y), Vector3.ZERO, 8)
	var bed := MeshInstance3D.new()
	bed.mesh = kit.mesh()
	add_child(bed)
	RoundKit.node(self, "Pail", "sand_pail", _tools, Vector3(0, Terrain.height(center, GameState.dug), 0))


static func _tools(kit: RoundKit) -> void:
	kit.lathe([Vector2.ZERO, Vector2(0.23,0), Vector2(0.32,0.48), Vector2(0.29,0.5),
		Vector2(0.2,0.09), Vector2(0,0.09)], [TEAL, TEAL, CREAM, TEAL.darkened(0.3), WET])
	kit.ring(0.32, 0.042, CREAM, Vector3.UP * 0.48)
	kit.ring(0.31, 0.026, CREAM, Vector3(0,0.38,0), Vector3(90,0,0))
	kit.box(Vector3(0.26,0.08,0.09), LIGHT, Vector3(0,0.69,0))
	kit.frame = RoundKit.pose(Vector3(0.46,0,0), Vector3(0,15,-12))
	kit.box(Vector3(0.23,0.3,0.07), TEAL, Vector3.UP * 0.13)
	kit.can(0.04,0.04,0.56, CREAM, Vector3.UP * 0.2)
	kit.ring(0.1,0.035,TEAL,Vector3.UP * 0.83, Vector3(90,0,0))


func target() -> Dictionary:
	if not Rules.near(GameState, GameState.local_player_id, center):
		return {}
	var words := "Build a sand castle"
	if GameState.sand_castles.get("plots", {}).size() == 4:
		words = Rules.next_free(GameState.sand_castles)
	return {"at": position + Vector3.UP * (Terrain.height(center, GameState.dug) + 1),
			"verb": words, "action": &"interact", "castle": true}


## How far the sand reaches at `angle`: a soft square with a wobbly rim, inside the 6 m plot.
static func reach(angle: float) -> float:
	var way := Vector2.from_angle(angle).abs()
	return (2.78 + 0.09 * sin(angle * 3 + 0.6) + 0.07 * sin(angle * 7)) / pow(pow(way.x, 4) + pow(way.y, 4), 0.25)


## A flag's edge with soft corners, for both the castle and the page.
static func outline(index: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners: Array = CLOTH[index]
	for i: int in corners.size():
		var at: Vector2 = corners[i]
		var before: Vector2 = at.move_toward(corners[i - 1], minf(0.2, at.distance_to(corners[i - 1]) * 0.48))
		var next: Vector2 = corners[(i + 1) % corners.size()]
		var after: Vector2 = at.move_toward(next, minf(0.2, at.distance_to(next) * 0.48))
		for step: float in [0.0, 0.33, 0.67, 1.0]:
			out.append(before.lerp(at, step).lerp(at.lerp(after, step), step))
	return out


static func _flag(kit: RoundKit, base: Vector3, index: int, scale_m: float) -> void:
	kit.can(0.034 * scale_m, 0.03 * scale_m, 0.84 * scale_m, CREAM, base)
	kit.ball(Vector3.ONE * 0.108 * scale_m, CREAM, base + Vector3.UP * 0.84 * scale_m)
	kit.rod(base + Vector3.UP * 0.74 * scale_m, base + Vector3(0.34, 0.74, 0) * scale_m, 0.018 * scale_m, CREAM)
	# A plump little cushion with a wave in it.
	var rows: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2(0, 0.045), Vector2(0.72, 0.04), Vector2(0.93, 0.024), Vector2(1, 0), Vector2(0.93, -0.024), Vector2(0.72, -0.04), Vector2(0, -0.045)]:
		var ring := PackedVector3Array()
		for edge: Vector2 in outline(index):
			var p := FLAG_HEART.lerp(edge, step.x)
			ring.append(base + Vector3(0.05 + p.x * 0.48, 0.52 - p.y * 0.48, step.y + 0.03 * sin(p.x * 6)) * scale_m)
		rows.append(ring)
	kit.skin(rows, [COLORS[index]])


func draw_castles() -> void:
	crabs.clear()
	for node: Node in castles.get_children():
		node.free()
	if not center.is_finite():
		return
	var plots: Dictionary = GameState.sand_castles.get("plots", {})
	for slot: int in plots:
		var offset := Vector2(-1.44 if slot % 2 == 0 else 1.44, -1.44 if slot < 2 else 1.44)
		var tower := MeshInstance3D.new()
		castles.add_child(tower)
		tower.position = Vector3(offset.x, Terrain.height(center + offset, GameState.dug) + 0.04, offset.y)
		tower.mesh = castle(plots[slot])
		tower.scale.y = 1 - plots[slot].age * 0.24
		if Rules.surprise(GameState.world_seed, plots[slot].born, slot) == 2:
			crabs.append(RoundKit.node(tower, "Crab", "sand_crab", _crab, Vector3(0, 0.2, 0.94)))
	set_process(not crabs.is_empty())


func _process(_delta: float) -> void:
	for crab: Node3D in crabs:
		crab.visible = false
		for who: String in CoopWalkers.out:
			var at := crab.global_position
			if ClaimCase.foot_of(GameState, who).distance_to(Vector2(at.x, at.z)) < 3:
				crab.visible = true
				break


static func _crab(kit: RoundKit) -> void:
	kit.ball(Vector3(0.35, 0.24, 0.28), TEAL)
	for side: float in [-1, 1]:
		kit.ball(Vector3.ONE * 0.11, CREAM, Vector3(side * 0.08, 0.13, 0.08))
		kit.ball(Vector3.ONE * 0.06, WET.darkened(0.65), Vector3(side * 0.08, 0.14, 0.12))
		kit.ball(Vector3(0.16, 0.14, 0.13), TEAL, Vector3(side * 0.19, 0.03, 0.09))


static func castle(row: Dictionary) -> ArrayMesh:
	var kit := RoundKit.new()
	kit.can(1.02, 0.88, 0.32, WET, Vector3.DOWN * 0.2, Vector3.ZERO, 12)
	var y := 0.1
	var lean := 0.0
	for i: int in 3:
		var grade := int(row.parts[i])
		var h := 0.18 if grade == 0 else 0.4
		var r := (0.74 - i * 0.13) * (1.0 if grade == 1 else 1.19)
		lean += (0.13 if i % 2 == 0 else -0.18) if grade == 0 else 0.0
		var tint := RED.lerp(LIGHT, 0.36 + 0.23 * i)
		kit.frame = RoundKit.pose(Vector3(lean, y, 0))
		if row.shape == 0:
			kit.can(r, r - 0.05, h, tint, Vector3.ZERO, Vector3.ZERO, 12)
		elif row.shape == 1:
			kit.box(Vector3(r * 1.7, h, r * 1.7), tint, Vector3.UP * h * 0.5)
		else:
			_star(kit, r, h, tint)
		if grade == 2:
			kit.ball(Vector3(r, 0.36, 0.42), tint, Vector3(0, 0.2, r * 0.87))
		y += h - 0.02
	kit.frame = RoundKit.pose(Vector3(lean, y, 0))
	for i: int in 8:
		var angle := TAU * i / 8
		var point := Vector2.from_angle(angle) * 0.34
		if row.shape == 1:
			point = point.sign() * 0.32 if i % 2 else point
		if row.shape != 2:
			kit.box(Vector3(0.18, 0.2, 0.18), LIGHT, Vector3(point.x, 0.07, point.y))
	_flag(kit, Vector3.ZERO, row.flag, 1)
	var places := [Vector3(-0.9, 0, 0.06), Vector3(0.9, 0, 0.06), Vector3(0, 0, -0.9)]
	for i: int in row.friends.size():
		var part: int = row.friends.values()[i]
		kit.frame = RoundKit.pose(places[i])
		if part >= 6:
			kit.can(0.32, 0.27, 0.8, LIGHT, Vector3.DOWN * 0.1, Vector3.ZERO, 10)
			kit.can(0.32, 0.32, 0.13, RED, Vector3.UP * 0.6)
		else:
			kit.box(Vector3(0.3, 0.56, 1.12), RED, Vector3.UP * 0.18, Vector3(0, 90 if i == 2 else 0, 0))
		_flag(kit, Vector3.UP * (0.7 if part >= 6 else 0.42), part % 6, 0.7)
	return kit.mesh()


static func _star(kit: RoundKit, radius: float, h: float, tint: Color) -> void:
	var rings: Array[PackedVector3Array] = []
	for step: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0.94, h - 0.045), Vector2(0.85, h), Vector2(0, h)]:
		var ring := PackedVector3Array()
		for i: int in 10:
			var p := Vector2.from_angle(TAU * i / 10 - PI / 2) * radius * step.x * (1.25 if i % 2 == 0 else 0.65)
			ring.append(Vector3(p.x, step.y, p.y))
		rings.append(ring)
	kit.skin(rings, [tint], true, RoundKit.MATTE, false, false, false, true)
