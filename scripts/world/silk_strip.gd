class_name SilkStrip
extends Node3D
## A strip of spider silk on a short peg (slice 607). It leans along its own X: -1 is into the hill, +1 is
## out of it. The hour decides, so every friend sees the same. Sizes and tints are [PLACEHOLDER].

const LONG_M: float = 0.5
const WIDE_M: float = 0.1
const PEG_M: float = 0.45
const LEAN_RAD: float = 0.95
const TURN_H: float = 0.25  # It turns over from this long before noon to this long after.
const STEPS: int = 20
const SILK := Color("#f7f1e2")
const PEG := Color("#a8764c")

static var _made: Dictionary[int, Mesh] = {}
var still: bool = false  # Hangs in a gap that hasn't been measured yet.
var _shown: float = 0.0
var _part: MeshInstance3D


static func lean(hour: float) -> float:
	var h: float = fposmod(hour, 24.0)
	if h < 6.0 or h >= 18.0:
		return 0.0
	return smoothstep(12.0 - TURN_H, 12.0 + TURN_H, h) * 2.0 - 1.0


func wanted() -> float:
	return 0.0 if still else lean(GameClock.get_hour())


func _init() -> void:
	name = "SilkStrip"
	_part = UmbraCamp._finish(self, _draw(0.0), "Silk")
	_show(0.0)


func _ready() -> void:
	_show(wanted())


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var calm: bool = GameSettings.reduced_effects()
	_show(wanted() if calm else move_toward(_shown, wanted(), delta * 0.7))
	# About the peg, so the peg itself never seems to move.
	_part.rotation.x = 0.0 if calm else 0.07 * absf(_shown) * sin(Time.get_ticks_msec() * 0.006)


func _show(amount: float) -> void:
	_shown = amount
	var key: int = roundi(amount * STEPS)
	if not _made.has(key):
		var st: SurfaceTool = _draw(key / float(STEPS))
		st.generate_normals()
		_made[key] = st.commit()
	_part.mesh = _made[key]


## The peg comes out of the rock on the -X side, and the silk hangs from its end.
static func _draw(amount: float) -> SurfaceTool:
	var st: SurfaceTool = UmbraCamp._begin()
	UmbraCamp._tube(st, Vector3(-PEG_M, 0.02, 0), Vector3(0.05, 0.02, 0), Vector2.ONE * 0.028, PEG, 6)
	var at := Vector3.ZERO
	for i: int in 8:
		# Stiff at the knot, freer toward the end.
		var angle: float = amount * LEAN_RAD * minf(1.0, (i + 1) / 4.0)
		var next: Vector3 = at + Vector3(sin(angle), -cos(angle), 0) * LONG_M / 8.0
		var side := Vector3(0, 0, WIDE_M * 0.5)
		var tint: Color = SILK.darkened(0.06 * (i % 2))
		UmbraCamp._tri(st, at - side, at + side, next + side, tint)
		UmbraCamp._tri(st, at - side, next + side, next - side, tint)
		at = next
	return st
