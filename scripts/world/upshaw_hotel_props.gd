class_name UpshawHotelProps
extends Node3D
## No new prompts or bodies. The clocks hang between the plate and the wall lamp,
## with a narrow serving shelf against the same wall. The lobby uses the tension
## gauge already on the drum, with the mirror between its cream face and pointer.
const Art := ElevatorLobbyArt
var bobs: Array[MeshInstance3D] = []
var warmer: MeshInstance3D
var stool: MeshInstance3D
var strip: MeshInstance3D


func hotel() -> void:
	name = "PenhallowSideboard"
	position = Vector3(5.63, 0.0, -4.99)
	RoundKit.node(self, "BreakfastClocks", "penhallow_nine_cases", _cases)
	for side: int in [-1, 1]:
		bobs.append(RoundKit.node(self, "HallBob" if side < 0 else "DiningBob",
			"penhallow_nine_bob", _bob, Vector3(side * 0.44, 2.17, 0.17)))
	warmer = RoundKit.node(self, "LeopoldWarmer", "penhallow_jam_bath", _bath)
	warmer.visible = false


func lobby() -> void:
	name = "UpshawReadingSeat"
	strip = RoundKit.node(self, "NeedleMirror", "upshaw_tension_mirror", _mirror,
		Vector3(0.34, 0.485, 0.675) + Vector3(0, sin(deg_to_rad(25)), cos(deg_to_rad(25))) * 0.054, Vector3(-25, 0, 0))
	stool = RoundKit.node(self, "MerrittSeat", "upshaw_claret_stool", _seat, Vector3(-0.10, 0, 1.42))
	stool.visible = false
	strip.visible = false


func show_book(farm: Node) -> void:
	if stool != null:
		var stage := SideCase.stage_of(farm, UpshawStoolMark.ID)
		stool.visible = stage != ""
		stool.position.x = 0.34 if stage == "straight" else -0.10
		strip.visible = stage in ["lean", "aligned", "stool", "straight"]
		return
	warmer.visible = SideCase.stage_of(farm, PenhallowWindowJam.ID) == "pouring"
	var row: Dictionary = farm.side_state[PenhallowDoubleNine.ID]
	var fixed: bool = row.stage in ["check", "together"]
	var elapsed := PenhallowDoubleNine.seconds(row)
	for i: int in 2:
		var count := PenhallowDoubleNine.ticks(elapsed, i == 1, fixed)
		bobs[i].rotation.z = 0.0 if GameSettings.reduced_effects() else sin(PI * count) * 0.32
		bobs[i].scale.y = PenhallowDoubleNine.bob_length(i == 1, fixed)


static func _cases(kit: RoundKit) -> void:
	for x: float in [-0.44, 0.44]:
		var face := Vector3(x, 2.23, 0.16)
		kit.box(Vector3(0.62, 1.03, 0.15), Art.WALNUT, Vector3(x, 1.92, 0.08), Vector3.ZERO, 0.07)
		kit.can(0.36, 0.36, 0.12, Art.WINE, face, Art.LYING_X, 20)
		kit.can(0.30, 0.30, 0.03, Art.CREAM, face + Vector3.BACK * 0.12, Art.LYING_X, 20)
		var hub := face + Vector3.BACK * 0.16
		kit.rod(hub, hub + Vector3.LEFT * 0.16, 0.023, Art.WALNUT_DARK)
		kit.rod(hub, hub + Vector3.UP * 0.23, 0.018, Art.WALNUT_DARK)
		kit.ball(Vector3.ONE * 0.07, Art.BRASS, hub)
	kit.box(Vector3(1.55, 0.11, 0.38), Art.WALNUT, Vector3(0, 0.91, 0.19), Vector3.ZERO, 0.12)
	for x: float in [-0.56, 0.56]:
		kit.rod(Vector3(x, 0.62, 0.02), Vector3(x, 0.88, 0.29), 0.055, Art.BRASS_DARK)


static func _bob(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.DOWN * 0.68, 0.023, Art.BRASS)
	kit.ball(Vector3(0.20, 0.20, 0.07), Art.BRASS_LIGHT, Vector3.DOWN * 0.56)


static func _bath(kit: RoundKit) -> void:
	kit.box(Vector3(1.06, 0.14, 0.35), Art.SAGE, Vector3(0, 1.04, 0.19), Vector3.ZERO, 0.14)
	for i: int in 3:
		var foot := Vector3((i - 1) * 0.32, 1.08, 0.19)
		kit.can(0.13, 0.125, 0.23, Art.WINE if i == 1 else Art.TERRA, foot)
		kit.can(0.14, 0.14, 0.06, Art.BRASS_LIGHT, foot + Vector3.UP * 0.22)
		kit.ball(Vector3(0.14, 0.10, 0.035), Art.CREAM, foot + Vector3(0, 0.12, 0.12))


static func _mirror(kit: RoundKit) -> void:
	kit.box(Vector3(0.15, 0.037, 0.004), Art.STEEL, Vector3.ZERO, Vector3.ZERO, 0.002)
	kit.rod(Vector3(-0.05, -0.013, 0.003), Vector3(-0.03, 0.013, 0.003), 0.004, Color.WHITE)


static func _seat(kit: RoundKit) -> void:
	kit.can(0.24, 0.26, 0.08, Art.BRASS_DARK, Vector3.UP * 0.38)
	kit.ball(Vector3(0.54, 0.16, 0.54), Art.WINE, Vector3.UP * 0.47)
	for i: int in 3:
		var leg := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		kit.rod(leg * 0.23, leg * 0.15 + Vector3.UP * 0.41, 0.033, Art.WALNUT)
