class_name ProjectPart
extends RefCounted
## The heavy part two players lift at the end of a stage (StationProjects.hold). It lies at the site on two
## trestles once everything has been brought; while one player holds an end, that end is up. Look only.

const WOOD := FootbridgeLook.LOG
const TRESTLE := FootbridgeLook.LOG_DARK
const LONG_M: float = 2.4


## [] while there is nothing to lift at `id`, else [stage, whether an end is up]. Pegs and bellows are no lift.
static func state(farm: Node, id: String) -> Array:
	if not StationProjects.is_ready(farm, id) or StationProjects.act_now(farm) != StationProjects.LIFT:
		return []
	return [int(farm.station_projects.stage), farm.project_hold.get("id", "") == id]


static func build(id: String, stage: int, held: bool) -> Node3D:
	var out := Node3D.new()
	out.name = "ProjectPart"
	RoundKit.node(out, "Trestles", "project_trestles", _trestles)
	var part := Node3D.new()
	part.name = "Lifted"
	part.position = Vector3(-LONG_M * 0.36, 0.56, 0.0)
	part.rotation_degrees.z = 20.0 if held else 0.0
	out.add_child(part)
	RoundKit.node(part, "Part", "project_part_%s_%d" % [id, stage], _part.bind(id, stage), Vector3(LONG_M * 0.36, 0.0, 0.0))
	return out


static func _trestles(k: RoundKit) -> void:
	for x: float in [-LONG_M * 0.36, LONG_M * 0.36]:
		k.rod(Vector3(x, 0.47, -0.36), Vector3(x, 0.47, 0.36), 0.05, WOOD)
		for z: float in [-0.25, 0.25]:
			for lean: float in [-0.17, 0.17]:
				k.rod(Vector3(x, 0.48, z), Vector3(x + lean, -0.06, z * 1.3), 0.038, TRESTLE)


static func _part(k: RoundKit, id: String, stage: int) -> void:
	match [id, stage]:
		[StationProjects.FOOTBRIDGE, 0]:
			k.box(Vector3(LONG_M, 0.07, 0.6), FootbridgeLook.BOARD[1], Vector3.ZERO, Vector3.ZERO, 0.08)
			k.ball(Vector3(1.05, 0.66, 0.74), FootbridgeLook.STONE[2], Vector3(0, 0.32, 0), Vector3(0, 12, 0), 14)
			for x: float in [-0.25, 0.25]:
				k.ring(0.37, 0.03, FootbridgeLook.ROPE, Vector3(x, 0.3, 0), Vector3(0, 0, 90), 18)
		[StationProjects.FOOTBRIDGE, 1]:
			k.tube([Vector3(-LONG_M * 0.6, 0.06, 0), Vector3(0, 0.12, 0), Vector3(LONG_M * 0.6, 0.06, 0)], 0.14, WOOD, 12)
			for x: float in [-0.9, -0.82, 0.82, 0.9]:
				k.ring(0.15, 0.03, FootbridgeLook.ROPE, Vector3(x, 0.09, 0), Vector3(0, 0, 90), 12)
		[StationProjects.FOOTBRIDGE, 2]:
			for z: float in [-0.16, 0.16]:
				k.tube([Vector3(-LONG_M * 0.6, 0.02, z), Vector3(0, 0.1, z), Vector3(LONG_M * 0.6, 0.02, z)], 0.065, FootbridgeLook.BOARD[1], 10)
			FootbridgeLook.lantern(k, Vector3(0.0, 0.27, 0.0), 0.15)
		[StationProjects.LAMP_LINE, 0]:
			k.tube([Vector3(-LONG_M * 0.6, 0.05, 0), Vector3(LONG_M * 0.6, 0.05, 0)], 0.085, LampLineLook.POST, 12)
			k.ball(Vector3(0.24, 0.24, 0.24), LampLineLook.CAP, Vector3(LONG_M * 0.62, 0.05, 0))
		[StationProjects.LAMP_LINE, 1]:
			k.can(0.4, 0.4, 0.07, FootbridgeLook.BOARD[1], Vector3(-0.24, 0.42, 0), Vector3(0, 0, -90), 18)
			k.can(0.4, 0.4, 0.07, FootbridgeLook.BOARD[1], Vector3(0.2, 0.42, 0), Vector3(0, 0, -90), 18)
			for i: int in 6:
				k.ring(0.28, 0.04, LampLineLook.CABLE, Vector3(-0.15 + i * 0.068, 0.42, 0), Vector3(0, 0, 90), 16)
			k.box(Vector3(LONG_M, 0.06, 0.5), FootbridgeLook.BOARD[3], Vector3.ZERO, Vector3.ZERO, 0.08)
		[StationProjects.KETTLE_ROOM, 0]:
			k.box(Vector3(LONG_M, 0.07, 0.6), FootbridgeLook.BOARD[1], Vector3.ZERO, Vector3.ZERO, 0.08)
			k.ring(0.3, 0.04, FootbridgeLook.ROPE, Vector3(0, 0.07, 0), Vector3.ZERO, 20)
			k.frame.origin = Vector3(0, 0.08, 0)
			KettleRoomLook.kettle(k)
			k.frame.origin = Vector3.ZERO
			k.ball(Vector3(0.32, 0.13, 0.32), KettleRoomLook.KETTLE_LIGHT, Vector3(0, 0.53, 0), Vector3.ZERO, 18)
			k.ball(Vector3.ONE * 0.1, KettleRoomLook.CORAL, Vector3(0, 0.62, 0), Vector3.ZERO, 12)
		[StationProjects.KETTLE_ROOM, 1]:
			for i: int in 7:
				k.rod(Vector3(-0.96 + i * 0.32, 0.03, -0.1), Vector3(-0.96 + i * 0.32, 1.02, -0.1), 0.045, KettleRoomLook.POST)
			for band: int in 7:
				var line: Array[Vector3] = []
				for s: int in 25:
					line.append(Vector3(-1.08 + s * 0.09, 0.13 + band * 0.135, -0.1 + cos(PI * s * 0.28) * (0.06 if band % 2 == 0 else -0.06)))
				k.tube(line, 0.075, KettleRoomLook.REED[band % 3], 8)
			k.tube([Vector3(-1.1, 1.08, -0.1), Vector3(1.1, 1.08, -0.1)], 0.075, KettleRoomLook.CORAL, 10)
		[StationProjects.PICNIC_SPOT, 0]:
			PicnicSpotLook.table_top(k, Vector3(0, 0.08, 0))
		[StationProjects.PICNIC_SPOT, 2]:
			k.box(Vector3(LONG_M, 0.07, 0.6), FootbridgeLook.BOARD[1], Vector3.ZERO, Vector3.ZERO, 0.08)
			k.frame.origin = Vector3(0, 0.05, 0)
			PicnicSpotLook.basket(k)
			k.frame.origin = Vector3.ZERO
		_:
			k.tube([Vector3(-LONG_M * 0.58, 0.05, 0), Vector3(LONG_M * 0.58, 0.05, 0)], 0.05, WOOD, 10)
			for i: int in 5:
				LampLineLook.lamp(k, Vector3(-0.92 + i * 0.46, 0.0, 0.0), 0.62, false)
