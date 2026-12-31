extends MeshInstance3D
## On the reserved ground in the northeast corner behind the shelter.
## No solid or separate stop. Everything is done beside Ferro.
const AT := Vector2(-79.35, -8.7)
const STEEL := Color("#32516b")
const ENAMEL := Color("#56b8b3")
const CREAM := Color("#fff1ca")
const GOLD := Color("#ffbf35")
const PATCHES := [Color("#ea483b"), GOLD, Color("#764dac"), Color("#94d956")]

func _init() -> void:
	name = "CampTank"
	mesh = RoundKit.made("camp_tank_lean", _build.bind(false, ""))

func _ready() -> void:
	position = ClaimPatch.ground(AT)
	rotation_degrees.y = 45
	add_child(TunnelLook.label(TankQuest.line("sign"), Vector3.UP * 2.0, LavaHubProps.CYAN))
	GameState.side_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var row: Dictionary = GameState.side_state[TankQuest.ID]
	var level: bool = row.stage in ["jacked", "chosen"]
	var key := "camp_tank_" + (str(row.pick) if level else "lean")
	mesh = RoundKit.made(key, _build.bind(level, row.pick))

static func _build(k: RoundKit, level: bool, pick: String) -> void:
	var t := TankQuest.tune()
	var length: float = t.length_m
	var drop := TankQuest.rise() / 100.0
	var fall := 0.0 if level else drop
	var angle := -rad_to_deg(asin(fall / length))
	var feet := length * 0.5 - 0.1
	for side: int in [-1, 1]:
		# The far foot is sunk until the tank is level.
		var bottom := -fall if side == 1 else 0.0
		var at := Vector3(side * feet, bottom, 0)
		k.box(Vector3(0.18, 0.52, 0.55), STEEL, at + Vector3.UP * 0.23)
		k.box(Vector3(0.24, 0.09, 0.64), GOLD, at + Vector3.UP * 0.045)
		if level and side == 1:
			# The stone fills the hole, its top just clear of the soil.
			k.box(Vector3(0.47, drop + 0.06, 0.82), Color("#ac9c97"), Vector3(feet, -drop * 0.5 - 0.01, 0))
	k.frame = RoundKit.pose(Vector3(0, 0.46 - fall * 0.5, 0), Vector3(0, 0, angle))
	k.box(Vector3(length, 0.8, 0.88), ENAMEL, Vector3.UP * 0.39, Vector3.ZERO, 0.14)
	for y: float in [0.02, 0.78]:
		k.box(Vector3(length + 0.06, 0.1, 0.94), CREAM, Vector3.UP * y, Vector3.ZERO, 0.14)
	k.can(0.3, 0.29, 0.08, STEEL, Vector3.UP * 0.83)
	k.can(0.27, 0.27, 0.08, GOLD, Vector3.UP * 0.89)
	k.box(Vector3(0.23, 0.1, 0.08), STEEL, Vector3.UP * 0.96)
	# Brass tap and a blue column behind a bright glass highlight.
	k.tube([Vector3(0.76, 0.19, 0.4), Vector3(0.76, 0.19, 0.64), Vector3(0.76, 0.07, 0.64)], 0.055, GOLD)
	k.can(0.09, 0.09, 0.06, PATCHES[0], Vector3(0.76, 0.27, 0.55))
	var depth: float = (TankQuest.depth() if level else t.near_cm) / 100.0
	k.box(Vector3(0.22, 0.78, 0.08), STEEL, Vector3(-0.76, 0.38, 0.47))
	k.box(Vector3(0.14, 0.7, 0.06), CREAM, Vector3(-0.76, 0.36, 0.51))
	k.box(Vector3(0.14, depth, 0.06), Color("#197eda"), Vector3(-0.76, depth * 0.5, 0.53))
	k.rod(Vector3(-0.8, 0.06, 0.566), Vector3(-0.8, 0.68, 0.566), 0.009, Color.WHITE)
	for i: int in range(1, 7):
		k.square_box(Vector3(0.048, 0.014, 0.014), STEEL, Vector3(-0.71, i * 0.1, 0.566))
	for i: int in PATCHES.size():
		if pick == "badge" and i == 0:
			continue
		var at := Vector3(-0.42 + i * 0.31, 0.33 + (i % 2) * 0.16, 0.45)
		k.box(Vector3(0.27, 0.27, 0.045), GOLD if pick == "paint" else PATCHES[i], at)
		for side: int in [-1, 1]:
			k.ball(Vector3.ONE * 0.043, CREAM, at + Vector3(0.088 * side, 0.088 * side, 0.023))
