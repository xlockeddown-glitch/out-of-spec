class_name FrostlineLamps
extends Node3D
## A short row between the two walks to the suit rail. Only the box and first lamp take a click.

const BRASS := Color8(232, 156, 56)
const GOLD := Color8(255, 214, 102)
const BRONZE := Color8(137, 70, 32)
const INK := Color8(57, 26, 73)
const PINK := Color8(242, 44, 112)
const MINT := Color8(85, 255, 149)
var writing: Label3D

func _ready() -> void:
	position = GlowQuest.AT
	for i: int in 4:
		var at := Vector3(1.18, 0, -0.6) + Vector3(1.25, 0, -0.8) * i
		var lamp := RoundKit.node(self, "Tube" + str(i), "path_lamp", _lamp, at)
		var pool := OmniLight3D.new()
		pool.light_color = MINT
		pool.light_energy = 1.6
		pool.omni_range = 1.65
		pool.position.y = 0.62
		lamp.add_child(pool)
	var box := RoundKit.node(self, "Box", "lamp_box", _box, Vector3.ZERO, Vector3(0, 45, 0))
	box.scale = Vector3(0.9, 1, 0.8)
	writing = MaybeYardProps.words(box, "", Vector3(0, 0.54, 0.36), INK, 0.00245)
	writing.font = ScopeTheme.body_font()
	writing.font_size = 54
	writing.width = 440
	writing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameState.side_changed.connect(refresh)
	refresh()

func refresh() -> void:
	var pick: String = GameState.side_state[GlowQuest.ID].pick
	writing.text = GlowQuest.words(pick) if pick in GlowQuest.PICKS else "GLOWS FOR A THOUSAND YEARS"

static func _lamp(k: RoundKit) -> void:
	k.can(0.4, 0.37, 0.16, FrostlineProps.DARK)
	k.can(0.36, 0.26, 0.29, BRASS, Vector3.UP * 0.11)
	k.can(0.28, 0.28, 0.09, BRONZE, Vector3.UP * 0.32)
	k.ring(0.26, 0.055, GOLD, Vector3.UP * 0.43)
	k.can(0.19, 0.19, 0.92, MINT, Vector3.UP * 0.43, Vector3.ZERO, 24, 0.06, RoundKit.GLOW)
	k.ball(Vector3.ONE * 0.38, MINT, Vector3.UP * 1.3, Vector3.ZERO, 20, RoundKit.GLOW)
	k.can(0.27, 0.26, 0.11, BRASS, Vector3.UP * 1.29)
	k.ring(0.24, 0.035, GOLD, Vector3.UP * 1.39)
	for side: int in [-1, 1]:
		k.rod(Vector3(0.23 * side, 0.39, 0), Vector3(0.23 * side, 1.36, 0), 0.034, BRONZE)
		k.ball(Vector3.ONE * 0.095, GOLD, Vector3(0.23 * side, 1.34, 0.1))
	k.ball(Vector3(0.042, 0.75, 0.044), Color.WHITE, Vector3(0.04, 0.89, 0.185), Vector3.ZERO, 10, RoundKit.GLOW)
	k.ball(Vector3(0.49, 0.21, 0.34), FrostKit.SNOW, Vector3(-0.17, 0.12, 0.28))

static func _box(k: RoundKit) -> void:
	k.box(Vector3(1.27, 1.32, 0.66), PINK, Vector3.UP * 0.66, Vector3.ZERO, 0.07)
	k.box(Vector3(1.31, 0.15, 0.68), GOLD, Vector3.UP * 1.27)
	k.box(Vector3(1.14, 0.8, 0.04), Color8(255, 239, 187), Vector3(0, 0.54, 0.33))
	for side: int in [-1, 1]:
		for i: int in 3:
			k.box(Vector3(0.07, 0.17, 0.04), GOLD, Vector3(0.44 * side, 1.07, 0.33), Vector3(0, 0, i * 60))
		k.box(Vector3(0.04, 1.09, 0.18), GOLD, Vector3(0.63 * side, 0.61, 0))
