class_name GeraldPot
extends Node3D
## The lamp stays steady. Only watering and lettering the tag change the model.

const Q := preload("res://scripts/quest/gerald_quest.gd")
const CLAY := Color("#d45835")
const LIP := Color("#ff9356")
const STEM := Color("#69ad35")
const GOLD := Color("#ffb938")
const ENAMEL := Color("#247479")
const TAG := Vector3(0, 0.48, 0.68)
const SOIL_M := 0.87
const TILT := Vector3(-22, 0, -4)

var plant := MeshInstance3D.new()
var tag := Label3D.new()
var _thirsty := false

func _ready() -> void:
	position = Q.stop()
	rotation_degrees.y = 45
	RoundKit.node(self, "PotAndLamp", "gerald_clay", _pot)
	add_child(plant)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.19, 0.38)
	light.light_color = Color("#ffcf83")
	light.light_energy = 0.72
	light.omni_range = 3.6
	add_child(light)
	tag.font = preload("res://assets/fonts/patrickhand/PatrickHand-Regular.ttf")
	tag.font_size = 64
	tag.pixel_size = 0.00195
	tag.outline_size = 0
	tag.modulate = Color("#482539")
	tag.rotation_degrees = TILT
	tag.position = TAG + tag.basis.z * 0.045
	add_child(tag)
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[Q.ID]
	visible = row.stage != ""
	var up: bool = row.stage in ["watered", "named"]
	if up and _thirsty and not GameSettings.reduced_effects():
		create_tween().tween_method(_lift, 0.5, 1.0, 2.5).set_trans(Tween.TRANS_SINE)
	_thirsty = row.stage == "why"
	plant.mesh = RoundKit.made("gerald_up_" + str(up), _seedling.bind(up))
	tag.text = Q.line(row.pick) if row.pick in Q.PICKS else ""

# The stem stays in the soil while the leaves come up.
func _lift(part: float) -> void:
	plant.scale.y = part
	plant.position.y = SOIL_M * (1.0 - part)

static func _pot(k: RoundKit) -> void:
	k.can(0.53, 0.6, 0.15, CLAY)
	k.can(0.45, 0.63, 0.66, CLAY, Vector3.UP * 0.1)
	k.can(0.67, 0.68, 0.19, LIP, Vector3.UP * 0.69)
	k.ring(0.59, 0.035, GOLD, Vector3.UP * 0.65)
	k.can(0.59, 0.58, 0.04, Color("#543036"), Vector3.UP * 0.86)
	for i: int in 13:
		var at := Vector3(0.29 + 0.16 * sin(i * 4.0), 0.9, 0).rotated(Vector3.UP, i * 2.4)
		k.ball(Vector3(0.11, 0.065, 0.09), Color("#98503b") if i % 3 else Color("#ffefd5"), at)
	k.box(Vector3(1.02, 0.31, 0.08), Color("#fff0c1"), TAG, TILT, 0.04)
	for side: int in [-1, 1]:
		k.ball(Vector3.ONE * 0.055, GOLD, TAG + Vector3(0.46, -0.032, 0.04) * Vector3(side, side, 1))
	k.can(0.29, 0.25, 0.14, ENAMEL, Vector3(-0.83, 0, -0.38))
	k.tube(RoundKit.curve([Vector3(-0.83, 0.1, -0.38), Vector3(-0.83, 2.36, -0.38),
		Vector3(-0.66, 2.83, -0.32), Vector3(-0.15, 2.93, -0.17), Vector3(0, 2.73, -0.14)]), 0.065, ENAMEL)
	k.can(0.47, 0.19, 0.33, ENAMEL, Vector3(0, 2.46, -0.14), Vector3.ZERO, 24)
	k.ring(0.46, 0.06, Color("#ffd15a"), Vector3(0, 2.47, -0.14), Vector3.ZERO, 24, RoundKit.GLOW)
	k.ball(Vector3(0.71, 0.39, 0.71), Color("#ffec96"), Vector3(0, 2.37, -0.14), Vector3.ZERO, 20, RoundKit.GLOW)

static func _seedling(k: RoundKit, up: bool) -> void:
	var joint := Vector3(0.03, 1.62, 0) if up else Vector3(0.24, 1.38, 0)
	var neck := Vector3(-0.06, 1.22, 0)
	k.tube(RoundKit.curve([Vector3.UP * 0.87, neck, joint]), 0.052, STEM, 8, 0.64)
	for i: int in 4:
		var side := 1 if i % 2 else -1
		var start := neck if i < 2 else joint
		var angle := (24 + i * 4 if up else -54 + i * 5) * side
		var length := 0.51 if i < 2 else 0.66
		var color := Color("#65c344") if i < 2 else Color("#78ce45")
		k.frame = RoundKit.pose(start, Vector3(0, 0, angle))
		k.ball(Vector3(length, 0.31, 0.39), color, Vector3(side * length * 0.54, 0, 0))
		k.tube(RoundKit.curve([Vector3.ZERO, Vector3(side * length * 0.27, 0.088, 0.12),
			Vector3(side * length * 0.56, 0.1, 0.15), Vector3(side * length * 0.87, 0.072, 0.105)]), 0.017, STEM, 6, 0.45)
	k.frame = RoundKit.pose(joint, Vector3(0, 0, 0 if up else -61))
	var curl: Array[Vector3] = [Vector3.ZERO, Vector3(-0.04, 0.2, 0)]
	for i: int in 29:
		var angle := PI - i * 0.26
		var r := 0.16 - i * 0.004
		curl.append(Vector3(0.12 + r * cos(angle), 0.37 + r * sin(angle), 0))
	k.tube(curl, 0.028, Color("#abdc45"), 8, 0.5)
