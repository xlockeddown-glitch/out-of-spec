extends Node3D

const PAINT := Color("#f28638")
const LIP := Color("#ffd474")
const STEEL := Color("#59617c")
const HOSE := Color("#34364e")
const DURATION := 0.8
const BITE := 0.26
const TIP := 0.43
var arm: MeshInstance3D
var scoop: MeshInstance3D
var soil: MeshInstance3D
var crumbs: MeshInstance3D
var dip := 0.0


func _ready() -> void:
	scale = Vector3.ONE * CuteLook.rover_scale
	arm = RoundKit.node(self, "Arms", "digger_lift", _arms, Vector3(0, 0.47, -1.19))
	scoop = RoundKit.node(arm, "Bucket", "digger_bucket", _bucket, Vector3(0, 0, -0.72))
	soil = RoundKit.node(self, "Soil", "digger_clod", func(k: RoundKit) -> void:
		k.ball(Vector3(0.54, 0.32, 0.35), CuteLook.CLAY)
		k.ball(Vector3(0.28, 0.23, 0.24), CuteLook.RIM, Vector3(0.17, 0.06, 0)))
	crumbs = RoundKit.node(self, "Dust", "digger_dust", func(k: RoundKit) -> void:
		for i: int in 7:
			k.ball(Vector3.ONE * (0.09 + 0.03 * (i % 3)), CuteLook.SAND, Vector3((i - 3) * 0.2, 0.17 * sin(i * 4.0), 0.16 * cos(i))))
	pose(0, false)


func _arms(k: RoundKit) -> void:
	for side: int in [-1, 1]:
		var x := side * 0.32
		var pin := Vector3(x, 0, -0.72)
		k.tube(RoundKit.curve([Vector3(x, 0, 0.06), Vector3(x, 0.08, -0.28), pin]), 0.083, PAINT, 10)
		k.rod(Vector3(x, 0, -0.06), pin, 0.035, STEEL)
		for end: Vector3 in [Vector3(x, 0, 0), pin]:
			k.can(0.11, 0.11, 0.18, STEEL, end + Vector3.LEFT * 0.09, Vector3(0, 0, -90))
			k.ball(Vector3(0.08, 0.13, 0.13), LIP, end + Vector3.RIGHT * side * 0.09)
	k.tube(RoundKit.curve([Vector3(0, 0, 0), Vector3(0, 0.3, -0.19), Vector3(0.13, 0.27, -0.43), Vector3(0.29, 0, -0.66)]), 0.036, HOSE, 10)


func _bucket(k: RoundKit) -> void:
	# Sweep a rounded, hollow scoop from cheek to cheek.
	var rows: Array[PackedVector3Array] = []
	for x: float in [-0.66, -0.61, 0.61, 0.66]:
		var rim := PackedVector3Array()
		for i: int in 13:
			var a := i * PI / 16.0
			rim.append(Vector3(x, 0.07 - 0.27 * sin(a), 0.27 * cos(a) - 0.29))
		rows.append(rim)
	k.skin(rows, [PAINT], false, RoundKit.MATTE, false, true)
	for side: int in [-1, 1]:
		k.ball(Vector3(0.13, 0.39, 0.54), PAINT, Vector3(side * 0.64, -0.02, -0.24), Vector3(-20, 0, 0))
	k.rod(rows[0][0], rows[-1][0], 0.05, LIP)
	k.rod(rows[0][-1], rows[-1][-1], 0.054, STEEL)
	for i: int in 4:
		var x := (i - 1.5) * 0.33
		k.ball(Vector3(0.17, 0.13, 0.29), LIP, Vector3(x, -0.13, -0.53), Vector3(-12, 0, 0))
		k.ball(Vector3(0.11, 0.06, 0.1), CuteLook.RIM, Vector3(x, -0.135, -0.62))


func pose(t: float, fill: bool) -> void:
	var still := GameSettings.reduced_effects()
	var down := smoothstep(0, BITE, t) - smoothstep(0.39, 0.69, t)
	var curl := smoothstep(BITE, 0.47, t) - smoothstep(0.54, DURATION, t)
	if fill and not still:
		down += 0.82 * (smoothstep(0.54, 0.64, t) - smoothstep(0.64, DURATION, t))
		curl = -0.54 * curl
	arm.rotation.x = 0.21 - 0.49 * down
	scoop.rotation.x = -arm.rotation.x + (0.0 if still else 0.69 * curl - 0.15 * down)
	dip = 0.0 if still else -0.035 * down
	var dust := (t - (TIP if fill else BITE)) / 0.24
	crumbs.visible = not still and dust >= 0 and dust < 1
	if crumbs.visible:
		crumbs.position = Vector3(0, 0.15 + dust * (1.0 - dust), -2.35)
		crumbs.scale = Vector3.ONE * (1.0 - dust)
	var u := smoothstep(0.31 if fill else 0.54, TIP if fill else DURATION, t)
	soil.visible = not still and t >= (0.17 if fill else BITE) and u < 1.0
	if soil.visible:
		var start := arm.transform * scoop.transform * Vector3(0, 0, -0.3)
		soil.position = start.lerp(Vector3(0 if fill else 1.18, 0, -2.28), u) + Vector3.UP * u * (1 - u)
		soil.scale = Vector3.ONE * (1.0 - 0.99 * smoothstep(0.65, 1, u))
