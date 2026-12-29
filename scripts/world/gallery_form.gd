extends RoundKit
## Shared gallery crystal, pit-edge, and tuning-tube base forms (slice 931).
## `crawl_marks.gd` calls `crystal` and `tuning_tubes.gd` calls `tube_base`: keep both signatures.

const P := preload("res://scripts/world/maybe_yard_props.gd")
const ROCK_FOOT := Color("#554957")
const ROCK_RIM := Color("#6b5962")
const ROCK_FLOOR := Color("#8f6f66")
const DEEP_BASE := Color("#305e8c")
const DEEP := Color("#4889b9")
const ICE := Color("#91daf4")
const PALE := Color("#d3edf4")

var _rock: TriangleMesh


# The shared ground rolls down behind the crest and into the pit.
func _seat(at: Vector3) -> float:
	if _rock == null:
		return at.y
	var hit: Dictionary = _rock.intersect_ray(Vector3(at.x, 8, at.z), Vector3.DOWN)
	return hit.position.y - 0.045 if not hit.is_empty() else at.y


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
		Vector2(0.56, 0.86),
		Vector2(0.80, 0.56),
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


# Natural cave-rock pit rim with small crystal groups leaning gently over the hole.
func pit_edge(at: Vector3, side: Vector2i, mix: int) -> void:
	var area := WalkArea.get_area(LowerGallery.ID)
	var cell := area.world_to_cell(at)
	var out := Vector3(side.x, 0, side.y)
	var across := out.cross(Vector3.UP)
	var rows: Array[PackedVector3Array] = []
	for s: int in 7:
		var edge := at + out + across * ((s - 3) * 0.27)
		var inward := -out
		var bump: float = 0.048 * sin(mix * 3.7 + s * 1.55) + 0.025 * cos(mix * 1.9 - s * 1.1)
		var end_row: bool = s == 0 or s == 6
		if end_row:
			# Share the full end profile. Miter corners toward the pit, leaving straight joins square.
			var step := Vector2i(-side.y, side.x) * signi(s - 3)
			var along := Vector3(step.x, 0, step.y)
			edge = at + out + along
			if area.char_at(cell + step) != WalkArea.LEDGE:
				inward -= along
			elif area.char_at(cell + step + side) == WalkArea.LEDGE:
				inward += along
		var h: float = 0.185 if end_row else 0.23 + bump
		var outer := edge + inward * (0.06 if end_row else 0.06 - 0.025 * cos(mix * 1.7 + s * 1.1))
		var crest := edge + inward * (0.25 if end_row else 0.25 - 0.035 * sin(mix * 2.1 + s * 1.3))
		var inner := edge + inward * (0.40 if end_row else 0.43)
		rows.append(PackedVector3Array([
			outer + Vector3.UP * minf(-0.35, _seat(outer)),
			outer + Vector3.UP * 0.035,
			crest + Vector3.UP * h,
			inner + Vector3.UP * (h * 0.72),
			inner - Vector3.UP * 0.20,
		]))
	skin(rows, [ROCK_FOOT, ROCK_FLOOR, ROCK_RIM, ROCK_RIM, ROCK_FOOT], true, MATTE, false, false, true)

	# One larger leaning crystal and one or two companions per side.
	var group_u: float = -0.44 if (mix % 2 == 0) else 0.42
	var specs: Array = [
		[group_u, 0.72, 0.50, 0.14, -0.11],
		[group_u + (0.24 if group_u < 0.0 else -0.24), 0.75, 0.45, 0.11, -0.06],
	]
	if mix % 3 == 0:
		specs.append([group_u + (-0.21 if group_u < 0.0 else 0.21), 0.74, 0.40, 0.09, -0.04])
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
