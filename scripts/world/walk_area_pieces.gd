class_name WalkAreaPieces
extends RefCounted
## The scene side of the puzzle pieces of a walk area (slice 322): heater, lamp, mirror, receiver,
## ladder and winch, the beam, the thaw clock, the looks (icicles, lights, sky, raised alcove). The
## logic is WalkAreaState's; changes the farm keeps go through FarmCommands' `pull_walk_lever`
## (it works a mirror, a ladder, a winch or a frozen door by id), which also pays the XP (WalkAreaXp). Every look is a [PLACEHOLDER].

const HEATER_COLOR := Color(0.95, 0.45, 0.15)
const LAMP_COLOR := Color(1.0, 0.92, 0.45)
const MIRROR_COLOR := Color(0.75, 0.88, 0.95)
const RECEIVER_COLOR := Color(0.35, 0.90, 0.55)
const LADDER_COLOR := Color(0.60, 0.45, 0.25)
const WINCH_COLOR := Color(0.55, 0.55, 0.60)
const ICICLE_COLOR := Color(0.78, 0.92, 1.0)
const BEAM_COLOR := Color(1.0, 0.95, 0.55)

var scene: WalkAreaScene
var nodes: Dictionary = {}
var clicks: Dictionary = {}
var _beam: Node3D
var _planks: Dictionary = {}
var _noses: Dictionary = {}
## Piece id -> the prop drawn for it, which shows how the piece stands.
var _shown: Dictionary[String, Node3D] = {}
var _beam_key: String = ""
var _thaw_busy: bool = false
var _thaw_refused: Dictionary = {}


func _init(for_scene: WalkAreaScene) -> void:
	scene = for_scene


func _area() -> WalkArea:
	return scene.area


func _state() -> WalkAreaState:
	return scene.state


## Builds the looks and every piece. Called once, after the floor and walls.
func build(root: Node3D) -> void:
	var area: WalkArea = _area()
	_build_looks(root)
	_beam = Node3D.new()
	_beam.name = "Beam"
	root.add_child(_beam)
	for piece: Dictionary in area.pieces:
		if not str(piece["kind"]) in ["heater", "lamp", "mirror", "receiver", "ladder", "winch"]:
			continue  # slice 321's mechanisms are built by WalkAreaScene
		var id: String = str(piece["id"])
		var at: Vector3 = area.cell_to_world(piece["cell"])
		var prop := Node3D.new()
		prop.position = at
		root.add_child(prop)
		nodes[id] = prop
		match str(piece["kind"]):
			"heater":
				var look: Node3D = CaveProps.build("heater", Vector3.ZERO, Vector3(0.6, 0.5, 0.6), HEATER_COLOR)
				prop.add_child(look)
				_shown[id] = look
				prop.add_child(TunnelLook.label("HEATER", Vector3(0.0, 1.1, 0.0), HEATER_COLOR))
				clicks[id] = scene._click(at, "Heater: press %s to pick it up." % Controls.prompt(&"interact"), use.bind(id), "mechanism:" + id)
			"lamp":
				var look: Node3D = CaveProps.build("beam_lamp", Vector3.ZERO, Vector3(0.5, 0.8, 0.5), LAMP_COLOR)
				prop.add_child(look)
				_shown[id] = look
				var way: Vector2i = WalkAreaState.DIRS[int(piece["dir"])]
				if CaveProps.is_model(look):
					look.rotation.y = atan2(way.x, way.y)
				prop.add_child(TunnelLook.label("LAMP", Vector3(0.0, 1.3, 0.0), LAMP_COLOR))
				var glow := OmniLight3D.new()
				glow.position = Vector3(0.0, 0.9, 0.0)
				glow.light_color = LAMP_COLOR
				glow.omni_range = 4.0
				prop.add_child(glow)
			"mirror":
				var look: Node3D = CaveProps.build("mirror", Vector3.ZERO, Vector3(0.5, 0.9, 0.5), MIRROR_COLOR)
				prop.add_child(look)
				_shown[id] = look
				prop.add_child(TunnelLook.label("MIRROR", Vector3(0.0, 1.5, 0.0), MIRROR_COLOR))
				var nose: MeshInstance3D = TunnelLook.part(TunnelLook.box(Vector3(0.3, 0.3, 0.3)), Vector3(0.0, 1.0, 0.0), TunnelLook.flat_mat(LAMP_COLOR))
				prop.add_child(nose)
				_noses[id] = nose
				if CaveProps.is_model(look):
					CaveProps.undraw(nose)
				clicks[id] = scene._click(at, "Mirror: press %s to turn it." % Controls.prompt(&"interact"), use.bind(id), "mechanism:" + id)
			"receiver":
				var look: Node3D = CaveProps.build("receiver", Vector3.ZERO, Vector3(0.7, 0.7, 0.7), RECEIVER_COLOR)
				prop.add_child(look)
				_shown[id] = look
				prop.add_child(TunnelLook.label("RECEIVER", Vector3(0.0, 1.2, 0.0), RECEIVER_COLOR))
			"ladder":
				var look: Node3D = CaveProps.build("drop_ladder", Vector3.ZERO, Vector3(0.9, 0.12, 0.9), LADDER_COLOR)
				prop.add_child(look)
				_shown[id] = look
				prop.add_child(TunnelLook.label("LADDER (raised)", Vector3(0.0, 1.4, 0.0), LADDER_COLOR))
				clicks[id] = scene._click(at, "Ladder: press %s to let it down." % Controls.prompt(&"interact"), use.bind(id), "mechanism:" + id)
				_build_planks(root, id, piece, "rungs", LADDER_COLOR, 0.2)
			"winch":
				var look: Node3D = CaveProps.build("winch", Vector3.ZERO, Vector3(0.7, 0.9, 0.7), WINCH_COLOR)
				prop.add_child(look)
				_shown[id] = look
				prop.add_child(TunnelLook.label("WINCH", Vector3(0.0, 1.5, 0.0), WINCH_COLOR))
				clicks[id] = scene._click(at, "Winch: press %s to crank it." % Controls.prompt(&"interact"), use.bind(id), "mechanism:" + id)
				_build_planks(root, id, piece, "bridge", WINCH_COLOR, 0.08)
	refresh()


## What a solved piece lays over its ledge cells: planks (the bridge) or rungs (the ladder).
func _build_planks(root: Node3D, id: String, piece: Dictionary, look: String, color: Color, height: float) -> void:
	var holder := Node3D.new()
	holder.name = "Planks_" + id
	for cell: Vector2i in piece.get("covers", []):
		var at: Vector3 = _area().cell_to_world(cell)
		var laid: Node3D = CaveProps.build(look, at, Vector3(WalkArea.CELL_M * 0.9, height, WalkArea.CELL_M * 0.9), color)
		var out: Vector2i = (cell - (piece["cell"] as Vector2i)).abs()
		if CaveProps.is_model(laid) and out.x > out.y:
			laid.rotation.y = PI / 2.0  # It runs out from the piece that lays it.
		holder.add_child(laid)
	root.add_child(holder)
	_planks[id] = holder


func _build_looks(root: Node3D) -> void:
	var area: WalkArea = _area()
	var look: Dictionary = area.look
	for entry: Dictionary in look.get("lights", []):
		var light := OmniLight3D.new()
		light.position = area.cell_to_world(entry["cell"]) + Vector3(0.0, 1.6, 0.0)
		light.light_color = entry["color"]
		light.omni_range = 7.0
		light.light_energy = 1.6
		root.add_child(light)
	if bool(look.get("sky", false)):
		var sun := DirectionalLight3D.new()
		sun.name = "SkyLight"
		sun.rotation_degrees = Vector3(-80.0, 20.0, 0.0)
		sun.light_color = Color(1.0, 0.82, 0.65)
		sun.light_energy = 1.1
		root.add_child(sun)
	if bool(look.get("icicles", false)) and not CuteLook.enabled():  # CrawlGround has its own.
		var mat: Material = TunnelLook.flat_mat(ICICLE_COLOR)
		for y: int in area.height():
			for x: int in area.width():
				var cell := Vector2i(x, y)
				if area.char_at(cell) == WalkArea.WALL and scene._touches_floor(cell) and (x * 7 + y * 13) % 3 == 0:
					var h: float = 0.5 + float((x + y) % 3) * 0.25
					root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.25, h, 0.25)), area.cell_to_world(cell) + Vector3(0.0, WalkArea.WALL_H_M + h / 2.0, 0.0), mat))
	if not area.high_cells.is_empty():
		var shelf: Material = TunnelLook.flat_mat(Color(0.85, 0.5, 0.35))
		for cell: Vector2i in area.high_cells if not CuteLook.enabled() else [] as Array[Vector2i]:
			root.add_child(TunnelLook.part(TunnelLook.box(Vector3(WalkArea.CELL_M, 0.06, WalkArea.CELL_M)), area.cell_to_world(cell) + Vector3(0.0, 0.03, 0.0), shelf))
		root.add_child(TunnelLook.label("HIGH ALCOVE", area.cell_to_world(area.high_cells[0]) + Vector3(0.0, 3.0, 0.0), Color(1.0, 0.8, 0.5)))


## Shows what the saved state says: planks and rungs down, mirrors turned, the beam, spent pieces.
func refresh() -> void:
	var state: WalkAreaState = _state()
	var key: String = str(state.counters) + str(state.solved) + str(state.carrying)
	if key == _beam_key:
		return
	_beam_key = key
	for id: String in _planks:
		(_planks[id] as Node3D).visible = id in state.solved
	for id: String in nodes:
		var piece: Dictionary = _area().piece_in(id)
		match str(piece["kind"]):
			"heater":
				(nodes[id] as Node3D).visible = not state.carrying
				(clicks[id] as Clickable).enabled = not state.carrying
			"receiver":
				CaveProps.set_state(_shown[id], float(id in state.solved))
			"ladder", "winch":
				var done: bool = id in state.solved
				CaveProps.set_state(_shown[id], float(done) if piece["kind"] == "ladder" else float(int(piece.get("turns", WalkAreaState.WINCH_TURNS)) - state.winch_turns_left(id)))
				(clicks[id] as Clickable).enabled = not done
				(clicks[id] as Clickable).collision_layer = 0 if done else 8
			"mirror":
				var way: Vector2i = WalkAreaState.DIRS[state.mirror_turn(id)]
				CaveProps.set_state(_shown[id], float(state.mirror_turn(id)))
				(_noses[id] as Node3D).position = Vector3(float(way.x) * 0.5, 1.0, float(way.y) * 0.5)
	for child: Node in _beam.get_children():
		child.queue_free()
	var mat: Material = TunnelLook.flat_mat(BEAM_COLOR)
	for cell: Vector2i in state.trace_beam()["cells"]:
		_beam.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.4, 0.05, 0.4)), _area().cell_to_world(cell) + Vector3(0.0, 0.8, 0.0), mat))


## The pieces E can work: their ids and cells, for use_nearest.
func usable() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var state: WalkAreaState = _state()
	for piece: Dictionary in _area().pieces:
		match str(piece["kind"]):
			"heater":
				if not state.carrying:
					out.append(piece)
			"mirror":
				out.append(piece)
			"ladder", "winch":
				if not str(piece["id"]) in state.solved:
					out.append(piece)
	return out


## E on a piece.
func use(piece_id: String) -> void:
	var piece: Dictionary = _area().piece_in(piece_id)
	if scene._busy or piece.is_empty() or not scene._near(_area().cell_to_world(piece["cell"])):
		return
	var before: Array[String] = _state().solved.duplicate()
	scene._busy = true
	var problem: Variant = await FarmCommands.request(&"pull_walk_lever", [_area().id, piece_id])
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return
	scene._busy = false
	if str(problem) == "" and str(piece["kind"]) == "heater":
		_state().carrying = true # the host has recorded it; this is only the look
	scene.refresh()
	if str(problem) != "":
		scene._toast(str(problem))
		return
	scene._toast(_progress(piece, before))


func _progress(piece: Dictionary, before: Array[String]) -> String:
	var state: WalkAreaState = _state()
	var id: String = str(piece["id"])
	match str(piece["kind"]):
		"heater":
			return "You pick up the heater. Carry it to the frozen door."
		"mirror":
			var fresh: Array[String] = []
			for hit: String in state.trace_beam()["hits"]:
				if not hit in before and hit in state.solved:
					fresh.append(hit)
			if fresh.is_empty():
				return "The mirror turns."
			return "The beam strikes the %s. A door opens." % fresh[0]
		"ladder":
			return "The ladder rattles down."
		"winch":
			if id in state.solved:
				return "The bridge runs out across the gap."
			return "You crank the winch. %d more turns." % state.winch_turns_left(id)
	return ""


## One frame: a heater carried by a frozen door warms it; on a ladder the walker climbs.
func tick(delta: float) -> void:
	var state: WalkAreaState = _state()
	var area: WalkArea = _area()
	scene.walker.climbing = _on_ladder(area.world_to_cell(scene.walker.global_position))
	if _thaw_busy:
		return
	for door: Dictionary in area.doors:
		if str(door.get("kind", "")) != "frozen" or str(door["id"]) in state.solved:
			continue
		var at: Vector3 = area.cell_to_world(door["cell"])
		if scene._dist(at) > WalkAreaState.THAW_REACH_M:
			state.thaw_s.erase(str(door["id"]))
			_thaw_refused.erase(str(door["id"]))
			continue
		if _thaw_refused.has(str(door["id"])):
			continue # the host said no: not again until the walker steps away
		if state.heat_door(str(door["id"]), delta):
			_thaw(str(door["id"]))
		return


func _on_ladder(cell: Vector2i) -> bool:
	for piece: Dictionary in _area().pieces:
		if str(piece["kind"]) == "ladder" and str(piece["id"]) in _state().solved and cell in piece.get("covers", []):
			return true
	return false


func _thaw(door_id: String) -> void:
	_thaw_busy = true
	var problem: Variant = await FarmCommands.request(&"pull_walk_lever", [_area().id, door_id])
	_thaw_busy = false
	if not is_instance_valid(scene) or not scene.is_inside_tree():
		return
	if str(problem) == "":
		_state().carrying = false # the host spent it
	scene.refresh()
	_state().thaw_s.erase(door_id)
	if str(problem) != "":
		_thaw_refused[door_id] = true
		scene._toast(str(problem))
		return
	scene._toast("The ice melts. The door swings free.")
