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
const CORD := Color("#e5aa71")
const IRON := Color("#435264")
const BRASS := Color("#e28748")
const CUE := Vector3(-9, 0, -7.5)
const DECK_STEP := Vector3(-2, 0, 0)
const SHELF_STEP := Vector3(1.26, 0, 0.22)

static var returning: bool = false
static var _return_end: float = -1.0
const Show := preload("res://scripts/world/umbra_show.gd")
var performance: Show
var ring := UmbraRing.new()
var staff: Clickable
var scene: WalkAreaScene
var coop: CoopUI
var seen: bool = false
var asking: bool = false
var grace: float = 0.0
var body := StaticBody3D.new()
var lamps: Array[Vector3] = []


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


static func deck() -> Dictionary:
	return SideRooms.end_in(SideRooms.door(DOOR), Shuttle.PHOBOS)


static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float, color: Color) -> void:
	UmbraCamp._tube(st, a, b, Vector2.ONE * r, color, 6)


static func _rope(parent: Node3D, start: Vector3, step: Vector3) -> void:
	var st := UmbraCamp._begin()
	var previous := Vector3.ZERO
	for i: int in 3:
		var p: Vector3 = start + step * i
		if parent is UmbraLedge:
			p.y = height(p.x, p.z) - 0.04
			(parent as UmbraLedge)._solid(p + Vector3.UP * 0.63, Vector3(0.2, 1.31, 0.24))
		var head: Vector3 = p + Vector3.UP * 1.22
		var knee: Vector3 = p + Vector3(0, 0.65, 0.12)
		_bar(st, p, knee, 0.09, IRON)
		_bar(st, knee, head, 0.08, IRON)
		_oval(st, p + Vector3.UP * 0.05, Vector3(0.24, 0.12, 0.24), BRASS)
		_oval(st, head + Vector3.UP * 0.15, Vector3.ONE * 0.11, BRASS)
		for j: int in 3:
			var knot := head - Vector3.UP * (j - 1) * 0.075
			_bar(st, knot, knot + Vector3.UP * 0.065, 0.14, CORD)
		if i == 0:
			previous = head
			continue
		var last := previous
		for j: int in range(1, 7):
			var t := j / 6.0
			var next := previous.lerp(head, t) - Vector3.UP * t * (1.0 - t) * 1.25
			_bar(st, last, next, 0.05, CORD)
			last = next
		previous = head
	UmbraCamp._finish(parent, st, "GuideRope")


static func trail(i: int) -> Vector3:
	var p := CUE.lerp(deck().spot, i / 9.0)
	p.z -= sin(PI * i / 9.0) * 2.8
	return p


## Filter only after the original draws. A MultiMesh cannot report its transforms headless.
static func _overlaps(box: AABB) -> bool:
	var at: Vector3 = deck().spot
	if AABB(at + Vector3(-4.32, -1, -0.42), Vector3(5.88, 3, 2)).intersects(box):
		return true
	for i: int in 9:
		if box.grow(0.2).has_point(trail(i)):
			return true
	return false


static func clear_of_rope(prop: Dictionary) -> bool:
	var size := Vector3(ZoneScatter.RECIPES[prop.kind][1]) / ZoneScatter.PARTS
	var pose := ZoneScatter.transform_of(prop, ZoneScatter.MOON_GRID_SIZE)
	return not _overlaps(pose * AABB(-size * 0.5, size))


static func mount(hub: PhobosHub) -> Clickable:
	var at: Vector3 = deck().spot
	var hint: String = deck().text
	for rock: MeshInstance3D in hub.get_node("RegolithScatter").find_children("*", "MeshInstance3D", true, false):
		if _overlaps(rock.transform * rock.get_aabb()):
			rock.hide()
	_rope(hub, at, DECK_STEP)
	hub.add_child(hub._label(hint, at + Vector3.UP * 1.85, CORD))
	# Above the second bead, clear of the notice board at the largest text size.
	hub.add_child(hub._label(line("title"), trail(1) + Vector3.UP * 1.7, CORD))
	var beads := UmbraCamp._begin()
	for i: int in 9:
		var p := trail(i)
		_oval(beads, p, Vector3(0.18, 0.14, 0.18), CORD)
	_beads(hub, beads, "RopeTrail")
	var click := hub._clickable(Clickable.new(), at + Vector3.UP, Vector3(2, 2.4, 1.6), hint, line("verb"),
		func() -> bool: return refusal(hub) == "")
	_cover_rope(click, DECK_STEP * 2)
	click.name = "LedgeRope"
	click.clicked.connect(enter.bind(hub))
	return click


## Keep the prompt and reach at the marked post. The rest of the cord takes clicks too.
static func _cover_rope(click: Clickable, span: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(span.length() + 0.6, 2.0, 0.8)
	shape.shape = box
	shape.position = span * 0.5
	shape.rotation.y = -atan2(span.z, span.x)
	click.add_child(shape)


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
	_return_end = -1.0
	if GameState.farm_loaded.is_connected(clear_return):
		GameState.farm_loaded.disconnect(clear_return)


static func take_return() -> Vector3:
	var land := PhobosHub.ARRIVE_AT
	if returning and UmbraRing.local().active and GameState.shuttle_trips[GameState.local_player_id].ends_at == _return_end:
		land = deck().land
	clear_return()
	return land


func open(parent: WalkAreaScene) -> void:
	scene = parent
	name = "Ledge"
	scene._root = self
	scene.add_child(self)
	# The picker also has lights in a preview viewport. Put ours first.
	ring.setup_light(scene)
	scene.state = WalkAreaState.new(scene.area)
	scene.pieces = WalkAreaPieces.new(scene)
	scene._build_side_doors()
	scene._build_hud()
	var ui: Node = scene.get_node("UI")
	scene._bar.hide()
	scene._side_door_clicks[DOOR].verb = line("verb")
	_cover_rope(scene._side_door_clicks[DOOR], SHELF_STEP * 2)
	ui.add_child(SkillsUI.new())
	ui.add_child(TagOutUI.new())
	ui.add_child(ToolRollUI.new())
	ui.add_child(PickerUI.new())
	ui.add_child(ControlsGuideUI.new())
	ui.add_child(QuestsUI.new())
	coop = CoopUI.new()
	coop.readable_when_small = true
	ui.add_child(coop)
	ui.add_child(ActionsMenuUI.new(ActionsMenuUI.PANEL_ACTIONS + ActionsMenuUI.SIGNAL_ACTIONS))
	GameState.phone_message.connect(_phone)
	GameState.shuttle_trips_changed.connect(_trips_changed)
	_trips_changed()
	_ground()
	_fittings()
	_walk()
	ring.setup(scene)
	tick(0.0)


func _phone(word: String) -> void:
	scene._toast(word.replace("\n", " "))


func _trips_changed() -> void:
	var row: Variant = GameState.shuttle_trips.get(GameState.local_player_id)
	var here: bool = row is Dictionary and row.get("moon") == Shuttle.PHOBOS
	scene._side_door_clicks[DOOR].enabled = here
	scene._hint_dirty = true
	if here:
		seen = true
	elif seen:
		clear_return()
		_swap(SceneSwitcher.FARM_SCENE)


func tick(delta: float) -> void:
	if scene._leaving:
		return
	# A friend can finish at camp while this player is still measuring.
	ring.suppressed = ring.suppressed or GameState._quest_open(UmbraQuests.WIDEST)
	staff.enabled = UmbraQuests.question(GameState) == UmbraQuests.STAFF and UmbraRing.local().active
	ring.seek()
	scene._readout.text = GameClock.format_now() + "   " + scene.area.title
	if scene._toast_left > 0:
		scene._toast_left -= delta
	else:
		var rope: Clickable = scene._side_door_clicks[DOOR]
		rope.hint = "%s: press %s." % [line("back"), Controls.prompt(&"interact")]
		var near := rope.enabled and scene._dist(rope.position) <= WalkArea.REACH_M
		scene._hint.text = rope.hint if near else PhobosWalker.hint_text()
		if staff.enabled:
			if UmbraWidest.at_staff(scene.walker.global_position):
				scene._hint.text = "[%s] %s" % [Controls.prompt(&"interact"), staff.verb]
			elif not near:
				scene._hint.text = UmbraWidest.line("find")
	if performance == null and ring.light.active and UmbraDark.available(GameState):
		performance = Show.new()
		add_child(performance)
		performance.open(self)
	if performance != null:
		performance.tick(delta)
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
		if not is_inside_tree() or seen or scene._leaving or answer != Shuttle.text("not_away_text"):
			return
	_swap(SceneSwitcher.FARM_SCENE)


func back() -> void:
	if scene._busy or scene._leaving or SceneSwitcher.swap_pending() or not seen:
		return
	var row: Dictionary = GameState.shuttle_trips.get(GameState.local_player_id, {})
	if row.get("moon") != Shuttle.PHOBOS:
		_trips_changed()
		return
	returning = true
	_return_end = row.get("ends_at", -1.0)
	GameState.farm_loaded.connect(clear_return)
	_swap(SceneSwitcher.PHOBOS_SCENE)


func _swap(path: String) -> void:
	if scene._leaving:
		return
	scene._leaving = true
	if scene.change_scene.is_valid():
		scene.change_scene.call(path)
	else:
		SceneSwitcher.go_to(path, cancel.bind(path))


func cancel(path: String = SceneSwitcher.PHOBOS_SCENE) -> void:
	clear_return()
	scene._leaving = false
	# A recall can arrive during a failed return. Keep that knowledge, but
	# give a failed farm load a grace period before trying it again.
	if path == SceneSwitcher.FARM_SCENE:
		seen = false
	grace = 0.0
	_trips_changed()


func _walk() -> void:
	scene.camera = IsoCamera.new()
	scene.camera.name = "IsoCamera"
	scene.camera.ortho_size_m = 22.6
	scene.camera.pitch_deg = -30
	scene.camera.yaw_deg = 0
	scene.camera.fade_occluders = false
	scene.add_child(scene.camera)
	scene.camera.position = Vector3.UP * 5.8 + scene.camera.basis.z * 40.0
	scene.camera.current = true
	var walker := PhobosWalker.new()
	scene.walker = walker
	walker.name = "Walker"
	walker.camera = scene.camera
	walker.moon = Shuttle.PHOBOS
	walker.floor_snap_length = 0.24
	walker.hold = hold
	scene.add_child(walker)
	var cell := WalkAreaScene.arrive_cell
	walker.position = scene.area.cell_to_world(cell if not scene.area.is_solid(cell) else scene.area.spawn_cell)
	walker.position.y = height(walker.position.x, walker.position.z)
	WalkAreaScene.arrive_cell = Vector2i(-1, -1)
	_dress()
	GameState.loadouts_changed.connect(_dress)
	MoonWalkers.join(scene, func() -> String: return ROOM, walker, walker.model)
	scene.add_child(PlaceSounds.build(scene))


func _dress() -> void:
	scene.walker.model.dress_suit(GameState.local_player_id)
	scene.walker.model.set_loadout(GameState.loadout_of()["parts"])


static func hold(raw: Vector2) -> Vector2:
	var edge := LIMIT - Vector2.ONE * 0.32
	var p := raw.clamp(-edge, edge)
	if absf(p.x) > 6.68 and absf(p.y) > 4.68:
		if absf(p.x) - 6.68 < absf(p.y) - 4.68:
			p.x = signf(p.x) * 6.68
		else:
			p.y = signf(p.y) * 4.68
	return p


static func height(x: float, z: float) -> float:
	var wave: float = z + 0.32 * x + sin(x * 0.62)
	var h: float = 0.53 + 0.12 * cos(wave * 1.6) + 0.08 * sin(2.1 * x - z)
	h += 0.48 * exp(-pow(wave + 3.6, 2)) * smoothstep(2, 7, absf(x))
	for center: Vector2 in [Vector2(-4, -1), Vector2(5, -2)]:
		var r := Vector2(x, z).distance_to(center)
		h += 0.16 * exp(-pow((r - 1.8) * 2, 2)) - 0.43 * exp(-r * r * 0.64)
	# A level landing so four people can step apart on the first hop.
	return maxf(0.08, h) * smoothstep(1.85, 4.2, Vector2(x, z - 4.0).length())


func _solid(at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)


## An irregular rolled edge beyond the walk, tucked back under the shelf.
func _ground() -> void:
	body.name = "Shelf"
	add_child(body)
	var st := UmbraCamp._begin()
	for j: int in 41:
		for i: int in 49:
			var x := (i - 24) * 0.5
			var z := (j - 20) * 0.5
			var h := height(x, z)
			var corner := smoothstep(10.8, 15.8, absf(x) + absf(z))
			var out := maxf(absf(x) - 9, absf(z) - 7) + corner * 1.5
			var bend := smoothstep(0, 2.8, out)
			var drop := smoothstep(1.2, 3, out)
			var p := Vector3(x, h - bend * 0.65 - drop * (3.8 + sin(x + z)), z)
			p.x += signf(x) * (bend * (sin(z * 1.7) * 0.68 + 0.45) - drop * 1.8)
			p.z += signf(z) * (bend * sin(0.85 * x + z) * 0.8 - drop * 1.9)
			var tint := Color("#50465a").lerp(Color("#b4a69c"), h * 0.87 + 0.06 * sin(x * 31 + z * 43))
			st.set_color(tint.darkened(drop * 0.98))
			st.add_vertex(p)
			if i > 0 and j > 0:
				var n := j * 49 + i
				for k: int in [50, 49, 0, 50, 0, 1]:
					st.add_index(n - k)
	var ground := UmbraCamp._finish(self, st, "CrawlGround")
	var surface := CollisionShape3D.new()
	surface.shape = ground.mesh.create_trimesh_shape()
	body.add_child(surface)
	_rocks()


## Squashed, slightly lobed stones and rounded caps, all in the same batch as their neighbours.
static func _oval(st: SurfaceTool, at: Vector3, size: Vector3, tint: Color, rough: float = 0.0) -> void:
	var row: Array[Vector3] = []
	for j: int in 5:
		var lat := PI * (j / 4.0 - 0.5)
		var prev := row
		row = []
		for i: int in 9:
			var a := i * TAU / 8.0
			var r := cos(lat) * (1 + rough * sin(3 * a + at.x + lat))
			row.append(at + Vector3(r * cos(a), sin(lat), r * sin(a)) * size)
			if i > 0 and j > 0:
				if j > 1:
					UmbraCamp._tri(st, prev[i - 1], prev[i], row[i], tint)
				if j < 4:
					UmbraCamp._tri(st, prev[i - 1], row[i], row[i - 1], tint)


func _rocks() -> void:
	var stones: Array[Vector4] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 568
	for j: int in scene.area.height():
		for i: int in scene.area.width():
			var cell := Vector2i(i, j)
			if not scene.area.is_solid(cell) or (i in [0, 10] and j in [0, 8]):
				continue
			var p := scene.area.cell_to_world(cell)
			p.y = height(p.x, p.z) - 0.24
			var rise := rng.randf_range(0.58, 0.84) if j >= 7 else rng.randf_range(0.83, 1.63)
			_solid(p + Vector3.UP * (rise - 0.84), Vector3(2.0, 1.5, 2.0))
			stones.append(Vector4(p.x, p.y, p.z, rise))
			# The next solid depends on the old shade draw and four draws of x, z and size.
			for roll: int in 13:
				rng.randf()
	RoundKit.node(self, "BrokenRim", "umbra_rim", UmbraLedgeArt.rim.bind(stones))


func _bench(x: float) -> void:
	var center := Vector3(x, 1.06, 2.05)
	_solid(center - Vector3.UP * 0.25, Vector3(3.38, 0.62, 0.76))
	var title := "BenchWest" if x < 0 else "BenchEast"
	RoundKit.node(self, title, "umbra_" + title, UmbraLedgeArt.bench.bind(center))


func raise_staff() -> void:
	if staff.enabled and not scene._busy and not scene._leaving:
		if UmbraWidest.at_staff(scene.walker.global_position):
			UmbraStaffUI.open_for(scene)
		else:
			scene._toast(UmbraMeters.line("too_far"))


func _fittings() -> void:
	_bench(-3.35)
	_bench(3.35)
	var tips: Array[Vector3] = []
	for i: int in 9:
		var x := (i - 4) * 1.62
		var tip := Vector3(x, 1.7, -6.5 + x * x * 0.009)
		if i > 0:
			_solid((tip + tips[-1]) * 0.5 - Vector3.UP * 0.56, Vector3(1.64, 1.18, 0.14))
		tips.append(tip)
	RoundKit.node(self, "Rail", "umbra_rail", UmbraLedgeArt.rail.bind(tips))
	var at := UmbraWidest.STAFF
	var foot := Vector3(at.x, height(at.x, at.y) - 0.12, at.y)
	staff = scene._click(foot, UmbraWidest.line("staff"), raise_staff)
	staff.verb = staff.hint
	_solid(foot + Vector3.UP * 1.25, Vector3(0.22, 2.5, 0.22))
	RoundKit.node(self, "Staff", "umbra_staff", UmbraLedgeArt.staff.bind(foot))
	_rope(self, scene.area.cell_to_world(ROPE), SHELF_STEP)
	_lamps()


func _lamps() -> void:
	for i: int in range(1, 21):
		var a := i * TAU / 21.0
		var p := Vector3(sin(a) * 7.25, 0, cos(a) * 4.8 - 0.8)
		p.y = height(p.x, p.z)
		lamps.append(p)
		_solid(p + Vector3.UP * 0.27, Vector3(0.33, 0.65, 0.33))
	RoundKit.node(self, "Hoods", "umbra_hoods", UmbraLedgeArt.hoods.bind(lamps))
	_glow(RoundKit.node(self, "Beads", "umbra_beads", UmbraLedgeArt.beads.bind(lamps)))


static func _beads(parent: Node3D, glow: SurfaceTool, title: String) -> void:
	_glow(UmbraCamp._finish(parent, glow, title))


static func _glow(beads: MeshInstance3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = CORD
	mat.emission_enabled = true
	mat.emission = Color("#ffc081")
	mat.emission_energy_multiplier = 0.78
	beads.material_override = mat
