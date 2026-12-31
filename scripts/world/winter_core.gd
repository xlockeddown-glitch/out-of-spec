extends Node3D
## The clear sleeve and its sample stay in place when the crew hangs up the bag.
const Q := preload("res://scripts/quest/which_winter_quest.gd")
const INK := Color8(52, 70, 106)
const SNOW := Color("#EBFAFF")
const FROST := Color("#89D9F4")
const RED := Color("#D33A26")
const HIDE := Color("#8E462E")
const CANVAS := Color("#E69D58")
const BRASS := Color("#FFC449")
var _mail: MeshInstance3D

func _ready() -> void:
	name = "WinterCore"
	position = Q.stop(GameState.world_seed)
	RoundKit.node(self, "Sample", "winter_sample", _sample)
	var tube := CylinderMesh.new()
	tube.top_radius = 0.39
	tube.bottom_radius = 0.39
	tube.height = 2.68
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.7, 0.95, 1, 0.15)
	glass.roughness = 0.12
	add_child(TunnelLook.part(tube, Vector3.UP * 1.55, glass))
	_mail = RoundKit.node(self, "LetterBox", "winter_mail", _letter_box)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var stage: String = GameState.side_state[Q.ID].stage
	visible = stage != ""
	_mail.visible = stage == "opened"

static func _sample(k: RoundKit) -> void:
	k.can(0.5, 0.45, 0.23, INK)
	k.can(0.35, 0.35, 2.7, FROST, Vector3.UP * 0.2, Vector3.ZERO, 24, 0.04, RoundKit.GLASS)
	for y: float in [0.2, 2.84]:
		k.can(0.43, 0.43, 0.14, INK, Vector3.UP * y)
		k.ring(0.43, 0.024, BRASS, Vector3.UP * (y + 0.06))
	var bands: Array = Q.core().lines
	for i: int in bands.size():
		var y := 2.48 - 0.44 * i
		var thick := 0.17 if bands[i] == "storm" else 0.018 if bands[i] == "thaw" else 0.062
		var tint := RED if bands[i] == "storm" else INK if bands[i] == "thaw" else HIDE
		k.can(0.36, 0.36, thick, tint, Vector3.UP * y, Vector3.ZERO, 24, 0)
		k.can(0.352, 0.352, 0.18, SNOW, Vector3.UP * (y - 0.18), Vector3.ZERO, 24, 0.035)
		for j: int in 6:
			var bubble := Vector3.FORWARD.rotated(Vector3.UP, j + i) * 0.343
			k.ball(Vector3.ONE * 0.048, SNOW, bubble + Vector3.UP * (y + 0.2 + 0.04 * (j % 2)))

static func _letter_box(k: RoundKit) -> void:
	# The little pennant points to the bag level, below the last dusty line.
	k.rod(Vector3(-0.26, 0.51, 0), Vector3(-0.94, 0.51, 0), 0.028, INK)
	k.box(Vector3(0.44, 0.32, 0.05), BRASS, Vector3(-0.71, 0.68, 0))
	k.ball(Vector3.ONE * 0.09, RED, Vector3(-0.95, 0.51, 0))
	k.rod(Vector3(0.3, 2.31, 0), Vector3(1.1, 2.31, 0), 0.052, INK)
	k.ball(Vector3.ONE * 0.17, BRASS, Vector3(1.08, 2.31, 0))
	k.frame = RoundKit.pose(Vector3(1, 1.18, 0), Vector3(0, 24, -6))
	k.tube(RoundKit.curve([Vector3(-0.39, 0.3, 0), Vector3(-0.19, 1.14, 0), Vector3(0.03, 1.13, 0), Vector3(0.4, 0.3, 0)]), 0.05, HIDE)
	k.box(Vector3(0.94, 0.92, 0.47), CANVAS, Vector3.ZERO, Vector3.ZERO, 0.22, 0.15)
	k.box(Vector3(0.97, 0.2, 0.51), HIDE, Vector3.UP * 0.38)
	k.ball(Vector3(0.78, 0.06, 0.34), INK, Vector3.UP * 0.47)
	k.box(Vector3(0.57, 0.32, 0.036), SNOW, Vector3(0, 0.12, 0.25))
	for side: int in [-1, 1]:
		k.rod(Vector3(side * 0.25, 0.25, 0.275), Vector3(0, 0.09, 0.275), 0.017, RED)
	k.ball(Vector3(0.11, 0.11, 0.04), RED, Vector3(0, 0.09, 0.28))
	k.box(Vector3(0.32, 0.22, 0.04), HIDE, Vector3(-0.17, -0.21, 0.23), Vector3(0, 0, 12))
	for i: int in 4:
		k.ball(Vector3(0.03, 0.067, 0.03), BRASS, Vector3(-0.28 + i * 0.07, -0.165 + i * 0.015, 0.255))
