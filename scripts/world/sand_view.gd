extends Node3D
## A strip of damp sand laid right on the terrain. No physics body or input surface.

const Rules := preload("res://scripts/world/sand_castles.gd")
const RED := Color("#cf6948")
const LIGHT := Color("#f6a569")
const WET := Color("#ae5038")
const CREAM := Color("#ffe2a0")
const TEAL := Color("#318e90")
var center := Vector2.INF


func _ready() -> void:
	for changed: Signal in [GameState.terrain_changed, GameState.structures_changed, GameState.stone_changed,
			GameState.crops_changed, GameState.farm_loaded, GameState.world_seed_changed]:
		changed.connect(refresh)
	refresh()


func refresh() -> void:
	var site: Vector2 = Rules.site(GameState)
	if site == center:
		return
	center = site
	for child: Node in get_children():
		child.free()
	if not site.is_finite():
		return
	position = Vector3(site.x, 0, site.y)
	var kit := RoundKit.new()
	var rows: Array[PackedVector3Array] = []
	var shades: Array[Color] = []
	for z: int in 31:
		var line := PackedVector3Array()
		for x: int in 31:
			var p := Vector2(x - 15, z - 15) * 0.2
			var rim: Vector2 = p.clampf(-2.2, 2.2)
			p = rim + (p - rim).limit_length(0.8)
			var wave: float = sin(p.y * 8 + sin(p.x * 2))
			var lift: float = 0.045 + 0.018 * wave if mini(mini(x, z), mini(30 - x, 30 - z)) > 0 else -0.045
			line.append(Vector3(p.x, Terrain.height(site + p, GameState.dug) + lift, p.y))
		rows.append(line)
		shades.append(RED.lerp(LIGHT, 0.17 + 0.09 * sin(z * 1.6)))
	kit.skin(rows, shades, false, RoundKit.MATTE, false, true)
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
