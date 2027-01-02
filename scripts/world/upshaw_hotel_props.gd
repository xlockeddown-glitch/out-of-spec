class_name UpshawHotelProps
extends Node3D
## No new prompts or bodies. The clocks hang on both sides of the speaking tube, between
## the plate and the wall lamp, with a narrow serving shelf below its mouth. The lobby uses the tension
## gauge already on the drum, with the mirror between its cream face and pointer.
## Merritt's stool is always there, and the last step of her job moves it.
const Art := preload("res://scripts/world/elevator_lobby_art.gd")
## From the middle of the shelf to each clock, and the height of their faces.
const APART := 0.54
const FACE_Y := 2.13
var bobs: Array[MeshInstance3D] = []
## Two for each clock: the hour hand and the minute hand.
var hands: Array[MeshInstance3D] = []
var warmer: MeshInstance3D
var stool: MeshInstance3D
var strip: MeshInstance3D


func hotel() -> void:
	name = "PenhallowSideboard"
	position = Vector3(5.97, 0.0, -4.99)
	RoundKit.node(self, "BreakfastClocks", "penhallow_nine_cases", _cases)
	for side: int in [-1, 1]:
		bobs.append(RoundKit.node(self, "HallBob" if side < 0 else "DiningBob",
			"penhallow_nine_bob", _bob, Vector3(side * APART, FACE_Y, 0.17)))
		for long: bool in [false, true]:
			var hand := RoundKit.node(self, "MinuteHand" if long else "HourHand",
				"penhallow_nine_minute" if long else "penhallow_nine_hour", _hand.bind(long), Vector3(side * APART, FACE_Y, 0.24))
			hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hands.append(hand)
	warmer = RoundKit.node(self, "LeopoldWarmer", "penhallow_jam_bath", _bath)
	warmer.visible = false


func lobby() -> void:
	name = "UpshawReadingSeat"
	strip = RoundKit.node(self, "NeedleMirror", "upshaw_tension_mirror", _mirror,
		Vector3(0.34, 0.485, 0.675) + Vector3(0, sin(deg_to_rad(25)), cos(deg_to_rad(25))) * 0.054, Vector3(-25, 0, 0))
	stool = RoundKit.node(self, "MerrittSeat", "upshaw_claret_stool", _seat, Vector3(-0.10, 0, 1.42))
	strip.visible = false


func show_book(farm: Node) -> void:
	if stool != null:
		var stage := SideCase.stage_of(farm, UpshawStoolMark.ID)
		stool.position.x = 0.34 if stage == "straight" else -0.10
		strip.visible = stage in ["lean", "aligned", "stool", "straight"]
		return
	warmer.visible = SideCase.stage_of(farm, PenhallowWindowJam.ID) == "pouring"
	var row: Dictionary = farm.side_state[PenhallowDoubleNine.ID]
	var fixed: bool = row.stage in ["check", "together"]
	var elapsed := PenhallowDoubleNine.seconds(row)
	for i: int in 2:
		var count := PenhallowDoubleNine.ticks(elapsed, i == 1, fixed)
		bobs[i].rotation.z = 0.0 if GameSettings.reduced_effects() else sin(PI * count) * 0.2
		bobs[i].scale.y = PenhallowDoubleNine.bob_length(i == 1, fixed)
		var hour := GameClock.get_hour() + (PenhallowDoubleNine.ahead(fixed) / 60.0 if i == 1 else 0.0)
		hands[i * 2].rotation.z = -TAU * hour / 12.0
		hands[i * 2 + 1].rotation.z = -TAU * hour


static func _cases(kit: RoundKit) -> void:
	for side: int in [-1, 1]:
		var face := Vector3(side * APART, FACE_Y, 0.14)
		kit.box(Vector3(0.46, 0.95, 0.15), Art.WALNUT, Vector3(face.x, 1.85, 0.08), Vector3.ZERO, 0.07)
		kit.can(0.31, 0.31, 0.07, Art.WINE if side < 0 else Art.SAGE, face, Art.LYING_X, 28)
		kit.can(0.25, 0.25, 0.02, Art.CREAM, face + Vector3.BACK * 0.065, Art.LYING_X, 28)
		kit.ball(Vector3.ONE * 0.06, Art.BRASS, face + Vector3.BACK * 0.095)
	kit.box(Vector3(1.55, 0.11, 0.38), Art.WALNUT, Vector3(0, 0.57, 0.19), Vector3.ZERO, 0.12)
	for x: float in [-0.56, 0.56]:
		kit.rod(Vector3(x, 0.28, 0.02), Vector3(x, 0.54, 0.29), 0.055, Art.BRASS_DARK)


static func _hand(kit: RoundKit, long: bool) -> void:
	kit.rod(Vector3.ZERO, Vector3.UP * (0.20 if long else 0.13), 0.018 if long else 0.023, Art.WALNUT_DARK)


static func _bob(kit: RoundKit) -> void:
	kit.rod(Vector3.ZERO, Vector3.DOWN * 0.62, 0.023, Art.BRASS)
	kit.ball(Vector3(0.20, 0.20, 0.07), Art.BRASS_LIGHT, Vector3.DOWN * 0.56, Vector3.ZERO, 18)


static func _bath(kit: RoundKit) -> void:
	kit.box(Vector3(1.06, 0.14, 0.35), Art.SAGE, Vector3(0, 0.70, 0.19), Vector3.ZERO, 0.14)
	for i: int in 3:
		var foot := Vector3((i - 1) * 0.32, 0.74, 0.19)
		kit.can(0.13, 0.125, 0.23, Art.WINE if i == 1 else Art.TERRA, foot)
		kit.can(0.14, 0.14, 0.06, Art.BRASS_LIGHT, foot + Vector3.UP * 0.22)
		kit.ball(Vector3(0.14, 0.10, 0.035), Art.CREAM, foot + Vector3(0, 0.12, 0.12))


static func _mirror(kit: RoundKit) -> void:
	kit.box(Vector3(0.15, 0.037, 0.004), Art.STEEL.lightened(0.5), Vector3.ZERO, Vector3.ZERO, 0.002)


static func _seat(kit: RoundKit) -> void:
	kit.can(0.24, 0.26, 0.08, Art.BRASS_DARK, Vector3.UP * 0.38, Vector3.ZERO, 24)
	kit.ball(Vector3(0.54, 0.16, 0.54), Art.WINE, Vector3.UP * 0.47, Vector3.ZERO, 24)
	for i: int in 3:
		var leg := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3)
		kit.rod(leg * 0.23, leg * 0.15 + Vector3.UP * 0.41, 0.033, Art.WALNUT)
