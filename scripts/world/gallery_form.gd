extends RoundKit
## Sizes and colours are [PLACEHOLDER].

const P := MaybeYardProps
const DEEP := Color("#4889b9")
const ICE := Color("#91daf4")
const PALE := Color("#d3edf4")


func join(root: Node3D) -> void:
	var solid := JoinedParts.solid(root)
	var tool := SurfaceTool.new()
	tool.append_from(solid.mesh, 0, Transform3D.IDENTITY)
	tool.append_from(mesh(), 0, Transform3D.IDENTITY)
	solid.mesh = tool.commit()


func cluster(at: Vector3, seed: int) -> void:
	if seed % 5 in [1, 4]:
		return
	var count: int = 2 + seed % 3
	for i: int in count:
		var angle: float = i * TAU / count + seed * 1.7
		var way := Vector3(cos(angle), 0, sin(angle))
		var height: float = 1.27 + 0.32 * sin(seed * 4 + i) + (0.92 if i == 0 else 0.0)
		var base := at + way * 0.28 - Vector3.UP * 0.62
		var lean := way * (0.12 + 0.32 * absf(sin(seed + i)))
		crystal(base, Vector3.UP * height + lean, 0.33 if i == 0 else 0.24)


# Six faces, with a deep foot and a short, light cut at the tip.
func crystal(base: Vector3, axis: Vector3, width: float) -> void:
	var rows: Array[PackedVector3Array] = []
	for cut: Vector2 in [Vector2(0, 0), Vector2(0, 0.84), Vector2(0.38, 1),
			Vector2(0.81, 0.87), Vector2(1, 0)]:
		var row := PackedVector3Array()
		for j: int in 6:
			var angle: float = j * PI / 3 + 0.2
			row.append(base + axis * cut.x + Vector3(cos(angle), 0, sin(angle)) * width * cut.y)
		rows.append(row)
	skin(rows, [DEEP, DEEP, ICE, PALE], true, MATTE, false, false, false, true)


func pit_edge(at: Vector3, side: Vector2i, seed: int) -> void:
	var out := Vector3(side.x, 0, side.y)
	var across := out.cross(Vector3.UP)
	for i: int in 6:
		var wobble: float = sin(seed * 7 + i * 4)
		var foot := at + out * (0.79 + 0.024 * wobble) + across * (i - 2.5) * 0.32
		crystal(foot - Vector3.UP * 0.23, Vector3(0, 0.55 + 0.12 * wobble, 0), 0.18)
