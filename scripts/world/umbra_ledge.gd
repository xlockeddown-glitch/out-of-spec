class_name UmbraLedge
extends Node3D
## Loveday's Ledge. Grid, fittings and deck positions are [PLACEHOLDER].

const ID := "umbra_ledge"
const ROOM := "phobos:umbra_ledge"
const DOOR := "umbra_rope"
const LAND := Vector2i(5, 6)
const ROPE := Vector2i(5, 7)
const START := Vector3(0, 0, 4)
const LIMIT := Vector2(9, 7)
const POST := Vector3(-25, 0, -6)


static func line(key: String) -> String:
	return str(DataManager.get_value(UmbraCase.TABLE, "ledge/" + key, ""))


static func build() -> WalkArea:
	var area := WalkArea.new()
	area.id = ID
	area.title = line("title")
	area.no_hatch = true
	area.pets_allowed = false
	area.spawn_cell = LAND
	area.hatch_cell = ROPE
	area.rows = PackedStringArray(["###########", "##.......##", "#.........#", "#.........#",
		"#.........#", "#.........#", "#.........#", "##.......##", "###########"])
	return area


static func door() -> Dictionary:
	return {"id": DOOR, "ends": [
		{"area": Shuttle.PHOBOS, "spot": POST, "land": POST + Vector3(1, 0, 1), "text": line("there")},
		{"area": ID, "cell": ROPE, "land": LAND, "text": line("back")}]}


const CORD := Color("#e5aa71")
const IRON := Color("#435264")
const BRASS := Color("#e28748")
const CUE := Vector3(-9, 0, -7.5)
static var returning: bool = false
var scene: WalkAreaScene
var seen: bool = false
var asking: bool = false
var grace: float = 0.0


static func deck() -> Dictionary:
	return SideRooms.end_in(SideRooms.door(DOOR), Shuttle.PHOBOS)


static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	UmbraCamp._tube(st, a, b, Vector2.ONE * r, color, 6)


static func _rope(parent: Node3D, start: Vector3, step: Vector3) -> void:
	var st := UmbraCamp._begin()
	for i: int in 3:
		var p: Vector3 = start + step * i
		var head: Vector3 = p + Vector3.UP * 1.22
		var knee: Vector3 = p + Vector3(0, 0.65, 0.12)
		_bar(st, p, knee, 0.09, IRON)
		_bar(st, knee, head, 0.08, IRON)
		_bar(st, p, p + Vector3.UP * 0.12, 0.24, BRASS)
		for j: int in 3:
			var knot := head - Vector3.UP * (j - 1) * 0.075
			_bar(st, knot, knot + Vector3.UP * 0.065, 0.14, CORD)
		if i == 2:
			break
		var last := head
		for j: int in range(1, 7):
			var t := j / 6.0
			var next := head + step * t - Vector3.UP * t * (1.0 - t) * 1.25
			_bar(st, last, next, 0.05, CORD)
			last = next
	UmbraCamp._finish(parent, st, "GuideRope")


static func trail(i: int) -> Vector3:
	var p := CUE.lerp(deck().spot, i / 9.0)
	p.z -= sin(PI * i / 9.0) * 2.8
	return p


## Do this after both the scatter and the trail have made all their draws.
static func _clear_feet(hub: PhobosHub, at: Vector3) -> void:
	var site := AABB(at + Vector3(-4.4, -1, -0.5), Vector3(6, 3, 2))
	for rock: MeshInstance3D in hub.get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		if site.intersects(rock.global_transform * rock.get_aabb()):
			rock.hide()
	for batch: MultiMeshInstance3D in hub.find_children("*", "MultiMeshInstance3D", true, false):
		if batch.get_parent().name != &"ZoneScatter":
			continue
		var multi := batch.multimesh
		for i: int in multi.instance_count:
			if site.intersects(multi.get_instance_transform(i) * multi.mesh.get_aabb()):
				multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.DOWN * 20))


static func mount(hub: PhobosHub) -> Clickable:
	var at: Vector3 = deck().spot
	var hint: String = deck().text
	_clear_feet(hub, at)
	_rope(hub, at, Vector3.LEFT * 2)
	hub.add_child(hub._label(hint, at + Vector3.UP * 1.85, CORD))
	hub.add_child(hub._label(line("title"), CUE + Vector3.UP * 1.3, CORD))
	var beads := UmbraCamp._begin()
	for i: int in 9:
		var p := trail(i)
		_bar(beads, p, p + Vector3.UP * 0.12, 0.18, CORD)
	UmbraCamp._finish(hub, beads, "RopeTrail")
	var click := hub._clickable(Clickable.new(), at + Vector3.UP, Vector3(2, 2.4, 1.6), hint, line("verb"),
		func() -> bool: return refusal(hub) == "")
	click.name = "LedgeRope"
	click.clicked.connect(enter.bind(hub))
	return click


static func refusal(hub: PhobosHub) -> String:
	if hub._busy or hub._entering_deep or hub._leaving or SceneSwitcher.swap_pending():
		return "busy"
	if hub._moon() != Shuttle.PHOBOS or not UmbraRing.local().active:
		return Shuttle.text("not_away_text")
	if (hub.walker.global_position - Vector3(deck().spot)).slide(Vector3.UP).length() > PhobosHub.REACH_M:
		return Shuttle.text("hub_too_far")
	return ""


static func enter(hub: PhobosHub) -> void:
	var why := refusal(hub)
	if why != "":
		if why != "busy":
			hub._toast(why)
		return
	hub._leaving = true
	var previous := WalkAreaScene.area_id
	var cell := WalkAreaScene.arrive_cell
	WalkAreaScene.area_id = ID
	WalkAreaScene.arrive_cell = SideRooms.other_end(SideRooms.door(DOOR), Shuttle.PHOBOS).land
	if hub.change_scene.is_valid():
		hub.change_scene.call(WalkAreaScene.SCENE_PATH)
	else:
		SceneSwitcher.go_to(WalkAreaScene.SCENE_PATH, cancel_entry.bind(hub, previous, cell))


static func cancel_entry(hub: PhobosHub, previous: String, cell: Vector2i) -> void:
	WalkAreaScene.area_id = previous
	WalkAreaScene.arrive_cell = cell
	hub._leaving = false
	hub._on_trips_changed()


static func clear_return() -> void:
	returning = false
	if GameState.farm_loaded.is_connected(clear_return):
		GameState.farm_loaded.disconnect(clear_return)


static func take_return() -> Vector3:
	var land: Vector3 = deck().land if returning and UmbraRing.local().active else PhobosHub.ARRIVE_AT
	clear_return()
	return land


func open(parent: WalkAreaScene) -> void:
	scene = parent
	name = "Ledge"
	scene._root = self
	scene.add_child(self)
	scene.state = WalkAreaState.new(scene.area)
	scene.pieces = WalkAreaPieces.new(scene)
	scene._build_side_doors()
	scene._build_hud()
	var ui: Node = scene.get_node("UI")
	scene._bar.hide()
	ui.add_child(SkillsUI.new())
	ui.add_child(TagOutUI.new())
	ui.add_child(ToolRollUI.new())
	ui.add_child(PickerUI.new())
	ui.add_child(ControlsGuideUI.new())
	ui.add_child(QuestsUI.new())
	ui.add_child(CoopUI.new())
	ui.add_child(ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS + ActionsMenuUI.SIGNAL_ACTIONS))
	GameState.phone_message.connect(_phone)
	GameState.shuttle_trips_changed.connect(_trips_changed)
	_trips_changed()


func _phone(word: String) -> void:
	scene._toast(word.replace("\n", " "))


func _trips_changed() -> void:
	var row: Variant = GameState.shuttle_trips.get(GameState.local_player_id)
	if row is Dictionary and row.get("moon") == Shuttle.PHOBOS:
		seen = true
	elif seen:
		clear_return()
		_swap(SceneSwitcher.FARM_SCENE)


func tick(delta: float) -> void:
	if scene._leaving:
		return
	scene._readout.text = GameClock.format_now() + "   " + scene.area.title
	if scene._toast_left > 0:
		scene._toast_left -= delta
	else:
		scene._hint.text = scene._hint_target(delta).get("hint", PhobosWalker.hint_text())
	if seen or asking or SceneSwitcher.swap_pending():
		return
	grace += delta
	if grace < PhobosHub.GRACE_S:
		return
	grace = 0.0
	if FarmCommands.guest:
		asking = true
		var answer: Variant = await FarmCommands.request(&"report_place", [Shuttle.PHOBOS, 0])
		asking = false
		if not is_inside_tree() or seen or answer != Shuttle.text("not_away_text"):
			return
	_swap(SceneSwitcher.FARM_SCENE)


func back() -> void:
	if scene._busy or scene._leaving or SceneSwitcher.swap_pending() or not seen:
		return
	returning = true
	GameState.farm_loaded.connect(clear_return)
	_swap(SceneSwitcher.PHOBOS_SCENE)


func _swap(path: String) -> void:
	if scene._leaving:
		return
	scene._leaving = true
	if scene.change_scene.is_valid():
		scene.change_scene.call(path)
	else:
		SceneSwitcher.go_to(path, cancel)


func cancel() -> void:
	clear_return()
	scene._leaving = false
	seen = false
	grace = 0.0
	_trips_changed()
