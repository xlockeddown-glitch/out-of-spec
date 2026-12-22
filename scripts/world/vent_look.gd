class_name VentLook
extends RefCounted
## [PLACEHOLDER] duct equipment. Only the grate material changes during a visit.

const THIN := Color("657fa1")
const GRATE := Color("404950")
const WARN := Color("ff831a")
const ON := Color("ffdddd")
const HOUSING := Color("222831")
const BLADE := Color("96a7b6")
const TANK := Color("70edaf")
const TERMINAL := Color("ffd571")
const LABEL_UP := Vector3(0, 1.65, 0)
const TANK_SIZE := Vector3(0.48, 1.12, 0.48)
const SCREEN_SIZE := Vector3(0.94, 0.72, 0.28)
const CASE_SIZE := Vector3(1.95, 1.45, 1.95)
const BLADE_SIZE := Vector3(0.26, 0.08, 0.72)

var grate: StandardMaterial3D = TunnelLook.flat_mat_unique(GRATE)


func floor_mat(area: WalkArea, cell: Vector2i, base: Material) -> Material:
	if cell in area.blast.get("cells", []):
		return grate
	return TunnelLook.flat_mat(THIN) if area.thin_air.has(cell) else base


func phase(value: String) -> void:
	grate.albedo_color = ON if value == "on" else WARN if value == "warn" else GRATE
	grate.emission_enabled = value != "off"
	grate.emission = Color.RED if value == "on" else WARN


static func fan(body: Node3D) -> void:
	body.add_child(TunnelLook.part(TunnelLook.box(CASE_SIZE), Vector3.ZERO, TunnelLook.flat_mat(HOUSING)))
	for i: int in 4:
		var angle: float = i * TAU / 4.0
		var at := Vector3(0, CASE_SIZE.y / 2.0, 0.45)
		var blade := TunnelLook.part(TunnelLook.box(BLADE_SIZE), at.rotated(Vector3.UP, angle), TunnelLook.flat_mat(BLADE))
		blade.rotation.y = angle
		body.add_child(blade)
	body.add_child(TunnelLook.label("FAN", Vector3.UP, BLADE))


static func equipment(root: Node3D, area: WalkArea) -> void:
	if not area.blast.is_empty():
		var cells: Array = area.blast.cells
		var middle: Vector3 = area.cell_to_world(cells.front()).lerp(area.cell_to_world(cells.back()), 0.5)
		root.add_child(TunnelLook.warning("VENT BLAST", middle + LABEL_UP, WARN))
	for cell: Vector2i in area.air_refills:
		var at: Vector3 = area.cell_to_world(cell)
		root.add_child(TunnelLook.part(TunnelLook.box(TANK_SIZE), at + Vector3.UP * TANK_SIZE.y / 2.0, TunnelLook.flat_mat(TANK)))
		root.add_child(TunnelLook.label("AIR REFILL", at + LABEL_UP, TANK))
	for piece: Dictionary in area.pieces:
		var at: Vector3 = area.cell_to_world(piece.cell)
		match piece.kind:
			"thin_air":
				root.add_child(TunnelLook.warning("THIN AIR", at + LABEL_UP, THIN.lightened(0.4)))
			"map":
				root.add_child(TunnelLook.part(TunnelLook.box(SCREEN_SIZE), at + Vector3.UP * SCREEN_SIZE.y / 2.0, TunnelLook.flat_mat(TERMINAL)))
				root.add_child(TunnelLook.label("MAP TERMINAL", at + LABEL_UP, TERMINAL))
