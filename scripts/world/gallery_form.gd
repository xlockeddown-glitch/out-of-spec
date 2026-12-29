extends RoundKit
## Shared gallery crystal, pit-edge, and tuning-tube base forms (slice 931).
## `crawl_marks.gd` calls `crystal` and `tuning_tubes.gd` calls `tube_base`: keep both signatures.

const P := preload("res://scripts/world/maybe_yard_props.gd")
const ROCK_FOOT := Color("#554957")
const ROCK_RIM := Color("#6b5962")
const ROCK_FLOOR := Color("#8f6f66")
const DEEP_BASE := Color("#305e8c")
const DEEP := Color("#4889b9")
const MID_BLUE := Color("#6cb5da")
const ICE := Color("#91daf4")
const PALE := Color("#d3edf4")


func cluster(at: Vector3, mix: int) -> void:
	if mix % 5 in [1, 4]:
		return
	var count: int = 2 + mix % 3
	for i: int in count:
		var angle: float = i * TAU / count + mix * 1.7
		var way := Vector3(cos(angle), 0, sin(angle))
		var hero: bool = i == 0
		var height: float = (1.92 + 0.34 * sin(mix * 3.1)) if hero else (0.78 + 0.28 * sin(mix * 4.0 + i * 1.9))
		var reach: float = 0.14 if hero else (0.30 + 0.08 * sin(mix + i))
		var base := at + way * reach - Vector3.UP * 0.62
		var lean := way * ((0.14 + 0.18 * absf(sin(mix * 1.3))) if hero else (0.22 + 0.26 * absf(sin(mix + i * 1.7))))
		crystal(base, Vector3.UP * height + lean, (0.41 if hero else 0.20 + 0.04 * (i % 2)))


# Tapered, soft-edged crystal emerging from a rounded cave-rock foot in several colour steps.
# Built as one connected closed shape with a flat horizontal underside so wall-crystal tests hold.
func crystal(base: Vector3, axis: Vector3, width: float) -> void:
	var rows: Array[PackedVector3Array] = []
	var cuts: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.0, 1.15),
		Vector2(0.22, 1.00),
		Vector2(0.60, 0.85),
		Vector2(0.86, 0.48),
		Vector2(1.0, 0.0),
	]
	for k: int in cuts.size():
		var cut: Vector2 = cuts[k]
		var row := PackedVector3Array()
		for j: int in 6:
			var angle: float = j * PI / 3.0 + 0.22 + 0.07 * sin(j * 2.1 + width * 9.0)
			var w: float = width * cut.y * (1.0 + 0.08 * cos(j * 2.0))
			row.append(base + axis * cut.x + Vector3(cos(angle), 0, sin(angle)) * w)
		rows.append(row)
	skin(rows, [ROCK_FOOT, DEEP_BASE, DEEP, ICE, PALE], true, MATTE, false, false, false, true)


# Natural cave-rock pit rim with varied small crystal groups leaning gently over the hole
# and calmer rocky stretches between them. Keeps every half-metre guarded (>0.16m, 0.55..0.99m).
func pit_edge(at: Vector3, side: Vector2i, mix: int) -> void:
	var out := Vector3(side.x, 0, side.y)
	var across := out.cross(Vector3.UP)
	# 1. Low continuous rounded cave-rock lip along the pit edge (out in [0.58, 0.97], y up to 0.25).
	var rows: Array[PackedVector3Array] = []
	for s: int in 7:
		var u: float = lerpf(-0.975, 0.975, s / 6.0)
		var end_taper: float = smoothstep(0.84, 0.975, absf(u))
		var bump: float = 0.048 * sin(mix * 3.7 + s * 1.55) + 0.025 * cos(mix * 1.9 - s * 1.1)
		var h: float = lerpf(0.23 + bump, 0.185, end_taper)
		var r_in: float = 0.57 + 0.03 * end_taper
		var r_mid: float = 0.75 + 0.035 * sin(mix * 2.1 + s * 1.3)
		var r_out: float = 0.94 + 0.025 * cos(mix * 1.7 + s * 1.1) - 0.03 * end_taper
		var center := at + across * u
		var row := PackedVector3Array([
			center + out * r_out - Vector3.UP * 0.14,
			center + out * r_out + Vector3.UP * 0.035,
			center + out * r_mid + Vector3.UP * h,
			center + out * r_in + Vector3.UP * (h * 0.72),
			center + out * r_in - Vector3.UP * 0.20,
		])
		rows.append(row)
	for cap_side: int in [-1, 1]:
		var cap := PackedVector3Array()
		var cu := at + across * (cap_side * 0.985) + out * 0.75 + Vector3.UP * 0.04
		for _j: int in 5:
			cap.append(cu)
		if cap_side < 0:
			rows.push_front(cap)
		else:
			rows.append(cap)
	skin(rows, [ROCK_FOOT, ROCK_FLOOR, ROCK_RIM, ROCK_RIM, ROCK_FOOT], true, MATTE, false, false, true)

	# 2. One cozy asymmetric crystal group per pit side (1 larger leaning crystal + 1-2 tiny companions),
	# leaving calmer rocky stretches along the rest of the rim.
	var group_u: float = -0.44 if (mix % 2 == 0) else 0.42
	var specs: Array = [
		[group_u, 0.72, 0.50, 0.14, -0.11],
		[group_u + (0.24 if group_u < 0.0 else -0.24), 0.75, 0.34, 0.11, -0.06],
	]
	if mix % 3 == 0:
		specs.append([group_u + (-0.21 if group_u < 0.0 else 0.21), 0.74, 0.28, 0.09, -0.04])
	for sp: Array in specs:
		var u: float = sp[0]
		var r: float = sp[1]
		var h: float = sp[2]
		var w: float = sp[3]
		var lean_in: float = sp[4]
		var foot := at + out * r + across * u - Vector3.UP * 0.08
		var axis := Vector3.UP * h + out * lean_in + across * (0.04 * sin(mix + u * 5.0))
		crystal(foot, axis, w)


static func tube_base(i: int) -> Vector3:
	var note: int = i >> 1 if i < 6 else i - 3
	return Vector3((i - 3.5) * 0.19, 1.8 - TuneQuest.LENGTHS[note] * 2.9, 0)
