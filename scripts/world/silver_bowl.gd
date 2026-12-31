extends Node3D
## A shallow sideboard against the left wall between the corner and the shelter sign.
## Philippa holds the thermometer out for the player at her usual spot.

const A := preload("res://scripts/world/quiet_house_art.gd")
const Q := preload("res://scripts/quest/silver_bowl_quest.gd")
const SHINE := Color("#e4f2fa")
const COOL := Color("#7892ad")
const BOWL := Vector3(-0.02, 0.96, 0)
const METER := Vector3(-0.58, 1.24, 0.04)

var _tape: MeshInstance3D
var _digits := Label3D.new()

func _ready() -> void:
	name = "Sideboard"
	position = Vector3(-8.56, 0, -2.98)
	rotation_degrees.y = 90
	RoundKit.node(self, "Supper", "quiet_supper", _supper)
	_tape = RoundKit.node(self, "Tape", "quiet_tape", func(k: RoundKit) -> void:
		k.box(Vector3(0.21, 0.105, 0.022), A.INK, Vector3.ZERO, Vector3.ZERO, 0.008),
		BOWL + Vector3(-0.14, 0.21, 0.243), Vector3(28, -30, -6))
	_digits.position = METER + Vector3(-0.053, 0.035, 0.053)
	_digits.rotation_degrees = Vector3(-25, -45, 0)
	_digits.modulate = A.GREEN
	_digits.font_size = 56
	_digits.pixel_size = 0.0028
	_digits.outline_size = 0
	add_child(_digits)
	var steam := MaybeShed.Puffs.new()
	steam.position = BOWL + Vector3(-0.1, 0.36, 0.3)
	steam.scale = Vector3.ONE * 0.24
	for x: float in [-0.06, 0.06, 0.0]:
		steam.add_puff(Vector3(x, 0, 0), A.EYE_SHINE)
	# Thin enough to see the silver through it.
	var mist := TunnelLook.flat_mat_unique(Color(A.EYE_SHINE, 0.45))
	mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for puff: Node in steam.get_children():
		(puff as MeshInstance3D).material_override = mist
	add_child(steam)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	visible = row.stage != ""
	_tape.visible = row.stage not in ["", "asked", "pointed"]
	_digits.text = SP811.integer(Q.pointed(Q.tune().tape if _tape.visible else Q.tune().silver))

static func _supper(k: RoundKit) -> void:
	k.box(Vector3(1.64, 0.86, 0.61), A.SAGE_DARK, Vector3(0, 0.45, 0))
	for x: float in [-0.4, 0.4]:
		k.box(Vector3(0.75, 0.72, 0.05), A.SAGE_LIGHT, Vector3(x, 0.45, 0.32))
		k.ball(Vector3.ONE * 0.08, A.BRASS, Vector3(x * 0.32, 0.66, 0.37))
	k.box(Vector3(1.78, 0.1, 0.75), A.WOOD_LIGHT, Vector3(0, 0.91, 0))
	# Bands of carpet, shadow and lamplight on the curved silver.
	k.lathe([Vector2(0, 0), Vector2(0.16, 0), Vector2(0.14, 0.05), Vector2(0.21, 0.09),
		Vector2(0.26, 0.15), Vector2(0.293, 0.22), Vector2(0.31, 0.3), Vector2(0.31, 0.33)],
		[A.STEEL_DARK, SHINE, A.PANEL_SHADE, COOL, A.STEEL, SHINE, COOL], BOWL, Vector3.ZERO, 32, RoundKit.GLASS)
	k.ring(0.31, 0.018, SHINE, BOWL + Vector3.UP * 0.33)
	k.can(0.3, 0.3, 0.01, A.HONEY_DARK, BOWL + Vector3.UP * 0.32)
	k.frame = RoundKit.pose(BOWL + Vector3(0.02, 0.4, -0.04), Vector3(-10, 0, -3))
	k.lathe([Vector2(0.31, 0), Vector2(0.32, 0.02), Vector2(0.27, 0.04), Vector2(0.22, 0.09),
		Vector2(0.13, 0.12), Vector2(0, 0.13)], [COOL, SHINE, A.STEEL, SHINE, Color.WHITE], Vector3.ZERO, Vector3.ZERO, 32, RoundKit.GLASS)
	k.ball(Vector3(0.13, 0.085, 0.13), A.BRASS, Vector3.UP * 0.165)
	k.frame = RoundKit.pose(Vector3(0.58, 0.96, 0))
	k.can(0.18, 0.255, 0.19, A.WOOD, Vector3.ZERO)
	for i: int in 4:
		k.ring(0.2 + i * 0.018, 0.018, A.HONEY, Vector3.UP * (0.045 + i * 0.046))
	for i: int in 3:
		k.frame = RoundKit.pose(Vector3(0.58, 0.96, 0), Vector3(0, i * 120, 0))
		k.ball(Vector3(0.18, 0.32, 0.17), A.HONEY_DARK, Vector3(0, 0.22, 0.115), Vector3(25, 0, 0))
		for y: float in [0.25, 0.3]:
			k.rod(Vector3(-0.05, y, 0.21), Vector3(0.05, y + 0.016, 0.21), 0.012, A.CREAM)
	k.frame = Transform3D.IDENTITY
	k.can(0.125, 0.11, 0.05, A.DARK, Vector3(-0.66, 0.96, 0.125))
	k.frame = RoundKit.pose(METER, Vector3(-25, -45, 0))
	k.box(Vector3(0.13, 0.31, 0.1), A.DARK, Vector3(0, -0.17, 0))
	k.box(Vector3(0.35, 0.25, 0.14), A.ROSE, Vector3.ZERO)
	k.box(Vector3(0.29, 0.18, 0.014), A.INK, Vector3(0, 0, 0.071))
