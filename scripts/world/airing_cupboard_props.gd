class_name AiringCupboardProps
extends Node3D

const INK := Color("#182236")
const PALE := Color("#e9d7ad")
const CORD := Color("#dbae71")
const RUST := Color("#994f3e")
const SOCK := Color("#d45150")

func stone(at: Vector3, size: Vector3, tint: Color, solid: bool = false) -> MeshInstance3D:
	var part: MeshInstance3D = TunnelLook.part(CuteLook.box_mesh(size, 0.21), at, TunnelLook.flat_mat(tint))
	add_child(part)
	if solid:
		ClaimPatch.solid(part, size, Vector3.DOWN * size.y / 2)
	return part

func bench(at: Vector3) -> void:
	stone(at + Vector3(0, 0.27, -0.98), Vector3(2.5, 0.58, 1.06), Color("#b7b596"), true)
	stone(at + Vector3(0, 0.54, -0.98), Vector3(2.65, 0.19, 1.17), PALE)

func five_gaps(at: Vector3) -> void:
	for i: int in 5:
		var p: Vector3 = at + Vector3((i - 2) * 0.92, 0.82, -0.94)
		var gap: MeshInstance3D = stone(p, Vector3(0.17, 1.45 + sin(i) * 0.32, 0.13), INK)
		gap.name = "Gap%d" % i
		gap.rotation.z = cos(i * 4) * 0.19
		if i == 3:
			var thread: MeshInstance3D = stone(p + Vector3(0.17, -0.08, 0.23), Vector3(0.039, 0.035, 0.61), PALE)
			thread.rotation.y = 0.6
			thread.rotation.x = 0.31
			var tug: Tween = thread.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			tug.tween_property(thread, "rotation:x", -0.12, 1.2)
			tug.tween_property(thread, "rotation:x", 0.31, 2.2)

func washing_lines() -> void:
	var st: SurfaceTool = UmbraCamp._begin()
	for i: int in 3:
		var start := Vector3(-15.82, 2.87, -5.8 + i * 1.25)
		var end := Vector3(-3.61 + i * 1.08, 2.73, -8.83)
		for k: int in 12:
			var a: Vector3 = start.lerp(end, k / 12.0) - Vector3.UP * sin(PI * k / 12) * 0.64
			var b: Vector3 = start.lerp(end, (k + 1) / 12.0) - Vector3.UP * sin(PI * (k + 1) / 12) * 0.64
			UmbraCamp._tube(st, a, b, Vector2.ONE * 0.031, PALE, 5)
	UmbraCamp._finish(self, st, "WashingLines")

func pea_trough(at: Vector3) -> void:
	stone(at + Vector3(0, 1.25, -1.23), Vector3(4.2, 2.6, 0.55), PALE)
	stone(at + Vector3(0, 0.28, -0.71), Vector3(3.15, 0.57, 0.59), RUST, true)
	stone(at + Vector3(0, 0.56, -0.71), Vector3(2.88, 0.055, 0.43), INK)
	for i: int in range(-2, 3):
		var hook: Vector3 = at + Vector3(i * 0.66, 1.64, -0.8)
		stone(hook, Vector3(0.09, 0.1, 0.36), RUST)
		stone(hook + Vector3(0, 0.07, 0.16), Vector3(0.09, 0.21, 0.09), RUST)

func rope(at: Vector3, top: Vector3) -> void:
	var st: SurfaceTool = UmbraCamp._begin()
	var anchor: Vector3 = top + Vector3(-1.18, 0, -0.46)
	UmbraCamp._tube(st, at + Vector3.UP * 0.14, anchor, Vector2.ONE * 0.064, CORD)
	for i: int in range(1, 10):
		var knot: Vector3 = at.lerp(anchor, i * 0.1)
		UmbraCamp._tube(st, knot, knot + Vector3.UP * 0.13, Vector2.ONE * 0.106, CORD)
	for i: int in 14:
		var p := Vector3(cos(i * TAU / 14), 0, sin(i * TAU / 14))
		UmbraCamp._tube(st, top + p, top + p + Vector3.UP * (0.35 + sin(i) * 0.13), Vector2(0.48, 0.42), Color("#50647b"))
		stone(at + p * (0.47 + 0.33 * sin(i)), Vector3(0.34, 0.19, 0.38) * (0.84 + cos(i) * 0.41), Color("#8ca3ad")).rotation.y = i
	UmbraCamp._finish(self, st, "Skylight")

func sock(at: Vector3) -> void:
	for i: int in 6:
		stone(at + Vector3(-0.14, 0.067, i * 0.12 - 0.32), Vector3(0.38, 0.13, 0.15), SOCK if i % 2 else PALE)
	stone(at + Vector3(0.1, 0.08, 0.34), Vector3(0.78, 0.16, 0.35), SOCK)
	stone(at + Vector3(0.45, 0.08, 0.34), Vector3(0.23, 0.16, 0.35), PALE)
