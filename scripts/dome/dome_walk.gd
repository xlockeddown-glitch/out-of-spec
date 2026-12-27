class_name DomeWalk
extends Node3D
## A flat floor in this view only. The outdoor Walker reports positions and steps off
## vehicles, so share its body dimensions, pace and clothes, never its physics tick.

const ARRIVAL := Vector3(0, 0, -2.75)
const FLOOR := Rect2(-6.85, -3.85, 13.7, 9.85)
const FOLLOW: float = 7.0
var model := WalkerModel.new(GameState.local_player_id)
var camera: Camera3D
var closeup: TankCloseup
var facing := Vector2.DOWN
var _pending: bool = false
var _rest: bool = true
var hint_left: float = 0.0
var _solids: Dictionary[Node3D, Rect2] = {}
var _cover: Dictionary[GeometryInstance3D, AABB] = {}
var _faded: Dictionary[GeometryInstance3D, float] = {}


func _ready() -> void:
	name = "DomeWalk"
	camera = get_parent().get_node("Camera3D")
	closeup = get_parent().get_node("TankCloseup")
	add_child(model)
	GameState.loadouts_changed.connect(_dress)
	GameState.farm_loaded.connect(_arrive)
	# Keep hearing pause even when the rest of the scene stops.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# The room projects the station name and the verb onto this frame's view.
	process_priority = get_parent().process_priority - 1
	model.process_mode = Node.PROCESS_MODE_PAUSABLE
	_measure()
	get_tree().node_removed.connect(_forget)
	get_parent().get_node("LabFloor").child_entered_tree.connect(_changed)
	get_parent().get_node("CertificateWall").child_entered_tree.connect(_changed)
	_arrive()
	_stations()
	if GameSettings.first_dome_visit(GameState.local_player_id):
		hint_left = 7.0


func _changed(_node: Node) -> void:
	if not _pending:
		_pending = true
		_measure.call_deferred()


func _forget(node: Node) -> void:
	if node is Label3D:
		_cards.erase(node)
	if node is GeometryInstance3D:
		_solids.erase(node)
		_cover.erase(node)
		_faded.erase(node)
	if node is Clickable:
		stations.erase(node)
		_marks.erase(node)
		if node == target:
			target = null


func _dress() -> void:
	var who: String = GameState.local_player_id
	model.dress_suit(who)
	model.set_loadout(GameState.loadout_of(who)["parts"])
	model.set_coat_color(GameState.lab_coat_color(who))


func _arrive() -> void:
	position = ARRIVAL
	facing = Vector2.DOWN
	model.rotation.y = PI
	_rest = true
	_dress()
	follow(0.0)


## Read the actual drawn bases once. A hidden stand comes back at the same place
## when its spider comes home. Nothing here participates in mouse or NPC physics.
func _measure() -> void:
	_pending = false
	_restore()
	_solids.clear()
	_cover.clear()
	for child: Node in get_parent().get_children():
		var root: Node = child
		if root == self or not root is Node3D or root is NpcView or root is WalkerModel:
			continue
		if root is HouseWing:
			root = root.get_node("HouseDoor")
		if root.name == &"Room":
			root = root.get_node("RoomModel/AirlockArt") if root.has_node("RoomModel/AirlockArt") else get_parent().get_node("Airlock")
		var parts: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
		if root is GeometryInstance3D:
			parts.append(root)
		for node: Node in parts:
			var part := node as GeometryInstance3D
			if part.layers == 0 or part.is_queued_for_deletion() or part is Label3D:
				continue
			if root is TransferSpot and not (root as TransferSpot)._tray.is_ancestor_of(part):
				continue
			var box: AABB = part.global_transform * part.get_aabb()
			if part is CSGBox3D:
				var size_m: Vector3 = (part as CSGBox3D).size
				box = part.global_transform * AABB(-size_m / 2.0, size_m)
			if box.size.x > FLOOR.size.x or box.end.y < 0.1:
				continue
			if box.end.y > 1.1 and box.size.length() > 0.2:
				_cover[part] = box.grow(0.16)
			if box.position.y < 0.35 and box.size.y > 0.1:
				_solids[part] = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)


func clear_at(at: Vector2, radius: float = Walker.RADIUS_M) -> bool:
	if not FLOOR.grow(-radius).has_point(at):
		return false
	for part: Node3D in _solids:
		if is_instance_valid(part) and part.is_visible_in_tree():
			var box: Rect2 = _solids[part]
			if at.distance_squared_to(at.clamp(box.position, box.end)) < radius * radius:
				return false
	return true


func blocked() -> bool:
	return not camera.current or closeup.is_away() or PlaytestNotes.is_typing() or RoverController.input_blocked \
		or VerbPrompt.screen_held(get_tree()) or SceneSwitcher.is_airlock_pending() or FastTravel.pending


func _physics_process(delta: float) -> void:
	model.speed_mps = 0.0
	if blocked():
		_rest = true
		return
	var keys: Vector2 = Pads.walk_axes()
	if _rest:
		_rest = not keys.is_zero_approx()
		return
	var to: Vector3 = Walker.heading(keys, camera.global_basis)
	var here := Vector2(position.x, position.z)
	# A cabinet, crate or tank can appear where we were standing.
	if not clear_at(here):
		here = _free_spot(here)
	if to != Vector3.ZERO:
		mouse = false
		facing = Vector2(to.x, to.z).normalized()
		model.rotation.y = atan2(-to.x, -to.z)
		var speed: float = Walker.speed_for(Pads.running()) * MealBuffs.factor(MealBuffs.MOVE_SPEED, GameState.local_player_id)
		var step := Vector2(to.x, to.z) * speed * delta
		var count: int = maxi(1, ceili(step.length() / 0.1))
		for i: int in count:
			for along: Vector2 in [Vector2(step.x, 0.0), Vector2(0.0, step.y)]:
				var next: Vector2 = here + along / count
				if clear_at(next):
					here = next
		model.speed_mps = here.distance_to(Vector2(position.x, position.z)) / delta
	position = Vector3(here.x, 0.0, here.y)


func _free_spot(here: Vector2) -> Vector2:
	for ring: int in range(1, 25):
		for way: int in 16:
			var spot: Vector2 = here + Vector2.from_angle(way * TAU / 16.0) * ring * 0.1
			if clear_at(spot):
				return spot
	return Vector2(ARRIVAL.x, ARRIVAL.z)


func _process(delta: float) -> void:
	if get_tree().paused:
		sign.hide()
		_rest = true
		return
	if not blocked():
		hint_left = maxf(0.0, hint_left - delta)
	_attention(delta)
	var tank: Clickable = closeup.tank_shown()
	if tank != _reading:
		_reading = tank
		for line: Label3D in _cards:
			line.layers = 1 if tank != null and line.get_parent() == tank.get_parent() else 0
	model.visible = not closeup.is_away() and not CoopWalkers.pet_poses.has(GameState.local_player_id)
	follow(delta)


func follow(delta: float) -> void:
	if closeup.is_away() or not camera.current:
		_restore()
		return
	# Look through the open end of the arch. Keep the original pitch and stay
	# inside the arch's shoulders even when the walker hugs a side wall.
	var goal := Vector3(clampf(position.x * 0.76, -3.25, 3.25),
		clampf(4.02 - 0.2 * position.z, 3.25, 4.02), maxf(6.32, position.z + 5.35))
	var weight: float = 1.0 if delta == 0.0 or GameSettings.reduced_effects() else 1.0 - exp(-FOLLOW * delta)
	camera.position = camera.position.lerp(goal, weight)
	var head: Vector3 = global_position + Vector3.UP * 1.38
	for part: GeometryInstance3D in _cover:
		if not is_instance_valid(part):
			continue
		var box: AABB = _cover[part]
		if box.intersects_segment(head, camera.global_position) and part.is_visible_in_tree():
			if not _faded.has(part):
				_faded[part] = part.transparency
				part.transparency = 0.84
		elif _faded.has(part):
			part.transparency = _faded[part]
			_faded.erase(part)


func _restore() -> void:
	for part: GeometryInstance3D in _faded:
		if is_instance_valid(part):
			part.transparency = _faded[part]
	_faded.clear()


# --- One name above the action ------------------------------------------------

var stations: Array[Clickable] = []
var sign := ZoomLabel.new()
var target: Clickable
var mouse: bool = true
var _marks: Dictionary[Clickable, Label3D] = {}
var _mark_wait: float = 0.0
var _cards: Array[Label3D] = []
var _reading: Clickable


func _stations() -> void:
	get_parent().get_node("Kestrel/Label").hide()
	get_parent().get_node("PlanBoard/Sub").hide()
	LabFloor.dress(sign, ScopeTheme.INK)
	sign.hide()
	add_child(sign)
	for node: Node in get_parent().find_children("*", "Clickable", true, false):
		_track(node)
	for node: Node in get_parent().find_children("*", "Label3D", true, false):
		_track(node)
	get_tree().node_added.connect(_track)
	var feeder: FeederBox = get_parent().get_node("FeederBox")
	var board: CorkBoard = get_parent().get_node("CorkBoard")
	_mark(feeder.box_click)
	_mark(feeder.tap_click)
	_mark(get_parent().get_node("TransferSpot").tray_click)
	_mark(board.click, 0.55)
	# The status card already announces this spool. Its click appears with it.
	_mark(get_parent().get_node("%SpoolPickup"), 0.45).show()


func _mark(item: Clickable, height: float = 1.12) -> Label3D:
	var mark := Label3D.new()
	mark.text = "!"
	mark.font_size = 42
	mark.position = Vector3.UP * height
	ZoomLabel.dress(mark, ScopeTheme.AMBER)
	mark.hide()
	item.add_child(mark)
	_marks[item] = mark
	return mark


func _track(node: Node) -> void:
	if not (node is Clickable or node is Label3D) or not get_parent().is_ancestor_of(node):
		return
	if node is Clickable:
		stations.append(node)
	elif node is GuestTanks.CardLine or node.get_parent().get_parent() is ShowTanks:
		# Let the letters fit their boards as the lens moves. Read them up close.
		_cards.append(node)
		(node as Label3D).layers = 0
	elif node != sign and node is ZoomLabel and node.is_in_group(ZoomLabel.GROUP):
		var label := node as Label3D
		label.hide()
		label.visibility_changed.connect(label.hide)


func _attention(delta: float) -> void:
	_mark_wait -= delta
	if _mark_wait > 0.0:
		return
	_mark_wait = FeederBox.LOOK_S
	var feeder: FeederBox = get_parent().get_node("FeederBox")
	_marks[feeder.box_click].visible = not SpiderCare.hungry(GameState).is_empty()
	_marks[feeder.tap_click].visible = SpiderCare.water_is_due(GameState)
	_marks[get_parent().get_node("TransferSpot").tray_click].visible = GameState.transfer_stage in ["draft", "case"]
	var board: CorkBoard = get_parent().get_node("CorkBoard")
	_marks[board.click].visible = GameState.credential_stage == FormC1.POSTED


## Use the center of the first hit shape, including those whose parent is the
## room itself. Stacked shelves and frames have separate rows on the floor.
func point(item: Clickable) -> Vector3:
	var at: Vector3 = closeup.pointer.pick_point(item)
	if item.get_parent() is Terrarium and at.y > 2.5:
		at.z -= (at.y - 3.0) * 0.48
	elif item.get_parent().get_parent() is CertificateWall:
		at.z -= (at.y - 2.25) * 0.75
	return at


## Aiming along a row should pick the thing straight ahead. The small advantage
## for a standing pick keeps two equally close things from trading places.
func nearest(here: Vector2, way: Vector2, keep: Clickable = null) -> Clickable:
	var best: Clickable
	var cost: float = INF
	for item: Clickable in stations:
		if not item.enabled or not item.is_visible_in_tree() or not item.input_ray_pickable:
			continue
		var at: Vector3 = point(item)
		var offset := Vector2(at.x, at.z) - here
		var distance: float = offset.length()
		if distance > WalkArea.REACH_M or way.dot(offset) < distance * 0.9:
			continue
		var score: float = distance + 4.0 * absf(way.cross(offset.normalized()))
		if item == keep:
			score -= 0.04
		if score < cost:
			cost = score
			best = item
	return best


func pick() -> Clickable:
	if blocked():
		_rest = true
		target = null
	else:
		target = nearest(Vector2(position.x, position.z), facing, target)
	return target


func station_name(item: Clickable) -> String:
	if item.name == &"SpoolPickup":
		return "SILK SPOOL"
	if item.name == &"FishTankClick":
		return "FISH TANK"
	if item.name == &"FabricationBench":
		return "FAB"
	if item.name == &"HydroponicTrays":
		return "TRAYS"
	if item.get_parent() is FastTravelConsole:
		return "FAST TRAVEL"
	if item.get_parent() is LoomConsole:
		return "LOOM"
	if item.get_parent() is ChetRadio:
		return "RADIO"
	if item.get_parent() is Terrarium and item.name != &"SpoolPickup" and item.hint != "Empty tank":
		var id: String = (item.get_parent() as Terrarium).species_id
		return SpiderCare.name_of(GameState, id if id != "" else SpiderCare.MAIN).to_upper()
	if item.get_parent() is HygrometerPanel:
		return "WALL HYGROMETER"
	if item.get_parent() is OldStandardsStand:
		return "OLD STANDARDS"
	if item.name == &"TrayClick":
		return item.hint.to_upper()
	var words: String = item.hint.get_slice(":", 0).trim_prefix("Look at the ").trim_prefix("Inspect the ").strip_edges()
	return (words if words != "" else VerbPrompt.verb_of(item)).to_upper()


func show_target(prompt: VerbPrompt, card: Control, silk: String) -> void:
	var item: Clickable = target
	var hover: Clickable = Clickable.hovered if mouse and not blocked() else null
	if hover != null and hover in stations and hover.is_visible_in_tree() and hover.enabled:
		item = hover
	sign.visible = item != null
	if item == null:
		prompt.clear()
		return
	var at: Vector3 = closeup.pointer.pick_point(item)
	var pixel: Vector2 = camera.unproject_position(at)
	var area: Rect2 = get_viewport().get_visible_rect().grow(-VerbPrompt.EDGE_PX)
	sign.text = station_name(item)
	sign.global_position = camera.project_position(pixel, 4.0)
	sign._fit(camera)
	var half: Vector2 = sign.box_on(camera).size * 0.5
	if item == target:
		prompt.point_at(pixel, silk if silk != "" else VerbPrompt.verb_of(item))
	else:
		prompt.clear()
	var below: float = prompt.size.y + 12.0 if prompt.visible else 0.0
	area.end.y -= 96.0 + below
	pixel.y -= VerbPrompt.LIFT_PX + below + half.y
	pixel = pixel.clamp(area.position + half, area.end - half)
	var group := Rect2(pixel - half, 2.0 * half + Vector2.DOWN * below)
	var head: Vector2 = camera.unproject_position(global_position + Vector3.UP * 1.8)
	if group.grow(80.0).has_point(head):
		pixel.y = maxf(area.position.y + half.y, head.y - 64.0 - below - half.y)
		group.position = pixel - half
	var cover: Rect2 = card.get_global_rect().grow(12.0)
	if group.grow(20.0).intersects(cover) or (prompt.visible and Rect2(pixel - Vector2(prompt.size.x / 2.0, 0), prompt.size).intersects(cover)):
		pixel.y = cover.end.y + half.y
	sign.global_position = camera.project_position(pixel, 4.0)
	if prompt.visible:
		prompt.position = Vector2(clampf(pixel.x - prompt.size.x * 0.5, area.position.x, area.end.x - prompt.size.x), pixel.y + half.y + 12.0)
