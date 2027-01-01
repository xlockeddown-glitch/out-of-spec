class_name PhobosDeep2
extends Node3D
## Phobos depth 2 ("Station deck 2", slice 270): rooms under Station deck 1, laid out
## from PhobosDepth2.layout(world_seed, day), reseeded at 06:00.
## Its finds look like deck 1's and are taken the same way, through
## the host. Presence stays at depth 1. A new day renews it as on deck 1.

const SCENE_PATH: String = "res://scenes/phobos_deep2.tscn"
const GRACE_S: float = PhobosHub.GRACE_S
const NUMBER_SEGMENTS: Array[String] = ["abcdef", "bc", "abged", "abgcd", "fgbc"]
const TOAST_SECONDS: float = PhobosHub.TOAST_SECONDS

var walker: PhobosWalker
var camera: IsoCamera
var lift_up_click: Clickable
var find_clicks: Array[Clickable] = []
var find_nodes: Array[Node3D] = []
var find_ids: Array[String] = []
var layout_data: Dictionary = {}
var dusty: bool = true
var lamps: Array[OmniLight3D] = []

var _deck_root: Node3D
var _hint: Label
var _near_use: NearUse
var _clock: Label
var _toast_left: float = 0.0
var _built_day: int = -1
var _seen_trip: bool = false
var _since_s: float = 0.0
var _leaving: bool = false
var _asking: bool = false
var _busy: bool = false
## Where scene swaps go; only tests set it (the real swap calls SceneSwitcher.go_to).
var change_scene: Callable = Callable()


func _ready() -> void:
	get_viewport().physics_object_picking = true
	_build_deck(GameClock.get_day_index())
	_build_environment()
	_build_walker()
	_build_hud()
	GameState.shuttle_trips_changed.connect(_on_trips_changed)
	GameState.phobos_finds_changed.connect(_show_finds)
	GameState.loadouts_changed.connect(_dress_walker)
	GameState.phone_message.connect(_toast)
	_seen_trip = _has_trip()
	add_child(PlaceSounds.build(self))
	dusty = GameState.is_phobos_dusty(GameState.local_player_id)
	if dusty and _seen_trip:
		_toast(PhobosDepth2.DUSTY_TEXT)


func _exit_tree() -> void:
	if GameState.shuttle_trips_changed.is_connected(_on_trips_changed):
		GameState.shuttle_trips_changed.disconnect(_on_trips_changed)
	if GameState.phobos_finds_changed.is_connected(_show_finds):
		GameState.phobos_finds_changed.disconnect(_show_finds)
	if GameState.loadouts_changed.is_connected(_dress_walker):
		GameState.loadouts_changed.disconnect(_dress_walker)
	if GameState.phone_message.is_connected(_toast):
		GameState.phone_message.disconnect(_toast)


func _input(event: InputEvent) -> void:
	if PlaytestNotes.is_typing():
		return
	if event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var day: int = GameClock.get_day_index()
	if day != _built_day:
		_build_deck(day)
		if walker != null:
			walker.position = PhobosDepth2.cell_to_world(PhobosDepth2.START_CELL)
		if _seen_trip:
			FarmCommands.request(&"enter_phobos_deep")
	dusty = GameState.is_phobos_dusty(GameState.local_player_id)
	_clock.text = "%s   %s CR   %s   [%s]" % [GameClock.format_now(), SP811.integer(GameState.credits), PhobosDepth2.TITLE_TEXT, "DUSTY" if dusty else "CLEAN"]
	if _toast_left > 0.0:
		_toast_left -= delta
	else:
		_hint.text = _near_use.line(PhobosDepth2.AMBIENT_HINT)
	if not _seen_trip and not _asking:
		_since_s += delta
		if _since_s > GRACE_S:
			_trip_not_seen()


func _has_trip() -> bool:
	var trip: Variant = GameState.shuttle_trips.get(GameState.local_player_id)
	return trip is Dictionary and str((trip as Dictionary).get("moon", "")) == Shuttle.PHOBOS


func _on_trips_changed() -> void:
	if _has_trip():
		_seen_trip = true
	elif _seen_trip:
		_go_home()


func _go_home() -> void:
	if _leaving:
		return
	_leaving = true
	_swap_to(SceneSwitcher.FARM_SCENE)


func _trip_not_seen() -> void:
	if not FarmCommands.guest:
		_go_home()
		return
	_asking = true
	var problem: Variant = await FarmCommands.request(&"report_place", [Shuttle.PHOBOS, 0])
	_asking = false
	_since_s = 0.0
	if not is_inside_tree() or _has_trip():
		return
	if str(problem) == Shuttle.text("not_away_text"):
		_go_home()


func _swap_to(path: String) -> void:
	if change_scene.is_valid():
		change_scene.call(path)
	else:
		SceneSwitcher.go_to(path)


# --- Build ----------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = MoonLook.TUNNEL_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MoonLook.CONDUIT_AMBIENT
	env.ambient_light_energy = 1.05
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	add_child(world_env)
	_light_rooms()


## One omni lamp over the middle of every room (and the trunk), so no room is dark [PLACEHOLDER].
func _light_rooms() -> void:
	for lamp: OmniLight3D in lamps:
		if is_instance_valid(lamp):
			remove_child(lamp)
			lamp.free()
	lamps.clear()
	var spots: Array[Rect2i] = [PhobosDepth2.ARRIVAL_ROOM, PhobosDepth2.TRUNK]
	for slot: Vector2i in PhobosDepth2.ROOM_SLOTS:
		spots.append(Rect2i(slot, PhobosDepth2.ROOM_SIZE))
	for i: int in spots.size():
		var room: Rect2i = spots[i]
		var mid: Vector3 = PhobosDepth2.cell_to_world(room.position) + Vector3(float(room.size.x - 1), 0.0, float(room.size.y - 1)) * 0.5 * PhobosDepth2.CELL_M
		var lamp := OmniLight3D.new()
		lamp.name = "DeckLight_%d" % i
		lamp.position = mid + Vector3(0.0, 3.0, 0.0)
		lamp.light_color = MoonLook.TUNNEL_WARM_LIGHT
		lamp.light_energy = MoonLook.TUNNEL_LIGHT_ENERGY
		lamp.omni_range = 12.0
		add_child(lamp)
		lamps.append(lamp)


func _build_deck(day: int) -> void:
	if _deck_root != null and is_instance_valid(_deck_root):
		_deck_root.get_parent().remove_child(_deck_root)
		_deck_root.free()
	find_clicks.clear()
	find_nodes.clear()
	find_ids.clear()

	_built_day = day
	layout_data = PhobosDepth2.layout(GameState.world_seed, day)
	var grid: PackedStringArray = layout_data["grid"]

	_deck_root = Node3D.new()
	_deck_root.name = "StationDeck2"
	add_child(_deck_root)

	var floor_body := StaticBody3D.new()
	floor_body.name = "DeckFloor"
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(float(PhobosDepth2.WIDTH) * PhobosDepth2.CELL_M + 2.0, 1.0, float(PhobosDepth2.HEIGHT) * PhobosDepth2.CELL_M + 2.0)
	floor_shape.shape = floor_box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	_deck_root.add_child(floor_body)

	var cell_m: float = PhobosDepth2.CELL_M
	var wall_h: float = PhobosDepth2.WALL_HEIGHT_M

	DeepDeckLook.add(_deck_root, grid, cell_m, wall_h, 0.75, MoonLook.PHOBOS_DEEP2)
	_dress_rooms(day)
	for y: int in PhobosDepth2.HEIGHT:
		var line: String = grid[y]
		for x: int in PhobosDepth2.WIDTH:
			var cell := Vector2i(x, y)
			var at: Vector3 = PhobosDepth2.cell_to_world(cell)
			if line[x] != "." and _touches_floor(grid, cell):
				var body := StaticBody3D.new()
				body.input_ray_pickable = false
				body.collision_layer = 1
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(cell_m, wall_h, cell_m)
				shape.shape = box
				body.position = at + Vector3(0.0, wall_h * 0.5, 0.0)
				body.add_child(shape)
				_deck_root.add_child(body)

	lift_up_click = _build_lift_up(PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL))
	lift_up_click.clicked.connect(_on_lift_up)
	NearUse.offer(lift_up_click, "Go up", "ride the lift up to Station deck 1", _in_reach.bind(PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL)))
	_build_finds(day)


func _build_finds(day: int) -> void:
	var group := Node3D.new()
	group.name = "Finds"
	_deck_root.add_child(group)
	for find: Dictionary in layout_data["finds"]:
		var fid: String = str(find["id"])
		var kind: String = str(find["kind"])
		var at: Vector3 = PhobosDepth2.cell_to_world(find["cell"])
		var prop: Node3D = PhobosDeep.find_prop(fid, kind, at)
		group.add_child(prop)
		var click: Clickable = PhobosDeep.find_click(fid, kind, at)
		click.clicked.connect(_on_find_clicked.bind(at, find, day))
		NearUse.offer(click, "Take", PhobosDeep.find_do(kind), _find_near.bind(find["cell"]))
		group.add_child(click)
		find_nodes.append(prop)
		find_clicks.append(click)
		find_ids.append(fid)
	_show_finds()


func _touches_floor(grid: PackedStringArray, cell: Vector2i) -> bool:
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = cell + side
		if n.y >= 0 and n.y < PhobosDepth2.HEIGHT and n.x >= 0 and n.x < PhobosDepth2.WIDTH and grid[n.y][n.x] == ".":
			return true
	return false


func _build_lift_up(at: Vector3) -> Clickable:
	var root := Node3D.new()
	root.name = "LiftUpProp"
	root.position = at
	_deck_root.add_child(root)
	WayUpBeacon.add_at(root, WayUpBeacon.HATCH_OFFSET)
	ServiceTunnelLook.fixed(root, &"Cage", _lift)
	root.add_child(TunnelLook.label("UP TO DECK 1", Vector3(0.0, 2.2, 0.0), MoonLook.SCREEN_GLOW))

	var click := Clickable.new()
	click.name = "LiftUp"
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = PhobosDepth2.LIFT_UP_HINT
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 2.6, 2.2)
	shape.shape = box
	click.add_child(shape)
	click.position = at + Vector3(0.0, 1.2, 0.0)
	_deck_root.add_child(click)
	return click


func _dress_rooms(day: int) -> void:
	var marks := ServiceTunnelLook.new()
	var fittings := ServiceTunnelLook.new()
	var grid: PackedStringArray = layout_data["grid"]
	var reserved: Array[Vector2i] = [PhobosDepth2.LIFT_CELL, PhobosDepth2.START_CELL]
	for find: Dictionary in layout_data["finds"]:
		reserved.append(find["cell"])
	var rooms: Array[Rect2i] = [PhobosDepth2.ARRIVAL_ROOM]
	rooms.append_array(layout_data["rooms"])
	for i: int in rooms.size():
		var room: Rect2i = rooms[i]
		var pick: int = MoonLook.hash_int(room.position.x, room.position.y, day)
		_threshold(marks, grid, room, i)
		var free: Array[Vector2i] = ZoneDepth.floor_cells(grid, room)
		for cell: Vector2i in reserved:
			free.erase(cell)
		# Some shifts open the whole north edge. Follow the approach to its first bulkhead.
		var mounts: Array[Vector2i] = []
		for cell: Vector2i in free:
			if grid[cell.y - 1][cell.x] != ".":
				mounts.append(cell)
		if mounts.is_empty():
			for x: int in range(room.position.x, room.end.x):
				var y: int = room.position.y
				while grid[y - 1][x] == ".":
					y -= 1
				if PhobosDepth2.TRUNK.position.y <= y and y < room.position.y:
					mounts.append(Vector2i(x, y))
		var mount: Vector2i = mounts[(pick >> 8) % mounts.size()]
		var wall: Vector3 = PhobosDepth2.cell_to_world(mount) + Vector3.FORWARD * PhobosDepth2.CELL_M * 0.5
		# Close enough together that neither hangs in the air where the bulkhead's corner is rounded away.
		var offset := Vector3(0.57 if pick % 2 == 0 else -0.57, 1.64, 0.0)
		_fixture(fittings, wall + offset, i)
		_fixture(fittings, wall + Vector3(-offset.x, offset.y, 0), (i + 1) % rooms.size())
		# Paint and the drain go on whole plates. Two are needed; the tests try every room shape.
		free = free.filter(func(cell: Vector2i) -> bool: return not DeepDeckLook.has_grate(cell))
		var drain: Vector2i = free.pop_at(pick % free.size())
		_drain(marks, PhobosDepth2.cell_to_world(drain))
		_chalk(marks, PhobosDepth2.cell_to_world(free[(pick >> 5) % free.size()]))
	_tracks(marks, day)
	marks.attach(_deck_root, &"FloorPaint")
	fittings.attach(_deck_root, &"WallFittings")


static func _threshold(s: ServiceTunnelLook, grid: PackedStringArray, room: Rect2i, number: int) -> void:
	var south: bool = number == 0
	var row: int = room.end.y if south else room.position.y - 1
	var step: int = -1 if south else 1
	var doors: Array[Vector2i] = []
	for x: int in range(room.position.x, room.end.x):
		if grid[row][x] == "." and grid[row + step][x] == ".":
			doors.append(Vector2i(x, row))
	var mid: Vector3 = PhobosDepth2.cell_to_world(doors[floori((doors.size() - 1) * 0.5)])
	s.sill(mid + Vector3(0, 0.019, step * 1.26), 2.64, MoonLook.PHOBOS_DEEP2["trim"])
	# Stencil both digits on the passage side, clear even when a find is just inside.
	for i: int in 2:
		var at: Vector3 = mid + Vector3((i - 0.5) * 0.94, 0.022, step * 0.26)
		var segments: String = NUMBER_SEGMENTS[0 if i == 0 else number + 1]
		var corners: Array[Vector3] = [
			Vector3(-0.31, 0, -0.57), Vector3(0.31, 0, -0.57), Vector3(0.31, 0, 0),
			Vector3(0.31, 0, 0.57), Vector3(-0.31, 0, 0.57), Vector3(-0.31, 0, 0)]
		for j: int in 7:
			if "abcdefg"[j] in segments:
				var a: Vector3 = corners[j if j < 6 else 5]
				var b: Vector3 = corners[(j + 1) % 6 if j < 6 else 2]
				s.stroke(at + a, at + b, 0.14, MoonLook.CREAM)


static func _drain(s: ServiceTunnelLook, at: Vector3) -> void:
	s.panel(at + Vector3.UP * 0.012, Vector2(1.47, 0.84), 0.14, 0.0, MoonLook.PHOBOS_WING, Vector3.UP)
	s.panel(at + Vector3.UP * 0.015, Vector2(1.31, 0.69), 0.1, 0.0, MoonLook.DARK_METAL, Vector3.UP)
	for i: int in 9:
		var bar: Vector3 = at + Vector3((i - 4) * 0.14, 0.019, 0)
		s.stroke(bar + Vector3.FORWARD * 0.35, bar + Vector3.BACK * 0.35, 0.061, MoonLook.STEEL)


## The outline of a wrench from the maintenance crew's tool board.
static func _chalk(s: ServiceTunnelLook, at: Vector3) -> void:
	var line: Array[Vector2] = [Vector2(-0.89, -0.21), Vector2(-0.57, -0.36), Vector2(-0.31, -0.12),
			Vector2(0.53, -0.12), Vector2(0.76, -0.23), Vector2(0.94, 0), Vector2(0.76, 0.23),
			Vector2(0.53, 0.12), Vector2(-0.31, 0.12), Vector2(-0.57, 0.36), Vector2(-0.89, 0.21),
			Vector2(-0.60, 0.1), Vector2(-0.60, -0.1)]
	for i: int in line.size():
		var a: Vector2 = line[i].rotated(-0.56)
		var b: Vector2 = line[(i + 1) % line.size()].rotated(-0.56)
		s.stroke(at + Vector3(a.x, 0.018, a.y), at + Vector3(b.x, 0.018, b.y), 0.058, MoonLook.CREAM.darkened(0.16))


static func _tracks(s: ServiceTunnelLook, day: int) -> void:
	var trunk: Rect2i = PhobosDepth2.TRUNK
	var start: Vector3 = PhobosDepth2.cell_to_world(trunk.get_center()) + Vector3.UP * 0.012
	for side: float in [-1.0, 1.0]:
		for i: int in 29:
			var bit: int = MoonLook.hash_int(i, int(side), day)
			var at: Vector3 = start + Vector3(side * (1.12 + 0.014 * (bit % 6)), 0, (i - 14) * 0.29)
			var worn: Color = MoonLook.PHOBOS_DEEP2["floor"]
			s.stroke(at, at + Vector3.BACK * (0.16 + (bit % 4) * 0.035), 0.14 + (bit % 5) * 0.023, worn.lightened(0.09 + (bit % 7) * 0.02))


static func _fixture(s: ServiceTunnelLook, at: Vector3, kind: int) -> void:
	var steel: Color = MoonLook.PHOBOS_WING
	var trim: Color = MoonLook.PHOBOS_DEEP2["trim"]
	var dark: Color = MoonLook.DARK_METAL
	var p: Vector3 = at + Vector3.BACK * 0.14
	match kind:
		0:
			for side: float in [-1.0, 1.0]:
				var rail: Vector3 = p + Vector3.RIGHT * side * 0.35
				s.pipe([rail + Vector3.DOWN * 0.95, rail + Vector3.UP * 0.95], 0.066, steel)
			for i: int in 5:
				var rung: Vector3 = p + Vector3.UP * (i - 2) * 0.37
				s.pipe([rung + Vector3.LEFT * 0.35, rung + Vector3.RIGHT * 0.35], 0.046, trim)
			s.panel(p + Vector3.BACK * 0.08, Vector2(0.93, 0.16), 0.07, 0.17, dark)
		1:
			s.panel(p, Vector2(0.99, 1.38), 0.14, 0.09, steel)
			s.panel(p + Vector3.BACK * 0.04, Vector2(0.78, 0.91), 0.1, 0.05, dark)
			for i: int in 3:
				var fuse: Vector3 = p + Vector3((i - 1) * 0.21, 0, 0.062)
				s.pipe([fuse + Vector3.DOWN * 0.28, fuse + Vector3.UP * 0.28], 0.045, trim if i == 1 else MoonLook.CREAM)
			s.panel(p + Vector3(0.2, 0.56, 0.03), Vector2(0.23, 0.082), 0.035, 0.034, MoonLook.SCREEN_GLOW)
		2:
			s.panel(p, Vector2(1.12, 1.18), 0.23, 0.09, steel)
			s.pipe([p, p + Vector3.BACK * 0.02], 0.48, dark, Vector3.UP, 16)
			var hub: Vector3 = p + Vector3.BACK * 0.052
			for i: int in 6:
				var angle: float = i * TAU / 6.0
				var blade := Vector3(cos(angle), sin(angle), 0)
				var tip: Vector3 = hub + blade * 0.4
				var sweep: Vector3 = blade.cross(Vector3.BACK)
				s.quad(hub, tip, tip + sweep * 0.14, hub + sweep * 0.19, Vector3.BACK, MoonLook.STEEL)
			s.pipe([hub, hub + Vector3.BACK * 0.035], 0.13, trim, Vector3.UP)
		3:
			s.pipe([p + Vector3(-0.37, -1.36, 0), p + Vector3(-0.37, 0.45, 0), p + Vector3(-0.29, 0.64, 0),
					p + Vector3(-0.14, 0.7, 0), p + Vector3(0.14, 0.7, 0), p + Vector3(0.29, 0.64, 0),
					p + Vector3(0.37, 0.45, 0), p + Vector3(0.37, -1.36, 0)], 0.083, trim)
			for side: float in [-1.0, 1.0]:
				var clamp_at: Vector3 = p + Vector3(side * 0.37, -0.44, 0)
				s.pipe([clamp_at, clamp_at + Vector3.UP * 0.17], 0.09, steel)


static func _lift(s: ServiceTunnelLook) -> void:
	var trim: Color = MoonLook.PHOBOS_DEEP2["trim"]
	s.panel(Vector3.UP * 0.08, Vector2(2.16, 2.16), 0.27, 0.1, trim, Vector3.UP)
	s.panel(Vector3.UP * 0.11, Vector2(1.94, 1.94), 0.21, 0.04, MoonLook.DARK_METAL, Vector3.UP)
	s.sill(Vector3(0, 0.12, 0.84), 1.74, trim)
	for i: int in 7:
		var x: float = (i - 3) * 0.23
		s.stroke(Vector3(x, 0.113, -0.65), Vector3(x, 0.113, 0.57), 0.17, MoonLook.STEEL)
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * 0.89, 0, -0.84)
		s.pipe([post, post + Vector3.UP * 2.59], 0.11, MoonLook.PHOBOS_WING)
		for y: float in [0.07, 2.36]:
			var joint: Vector3 = post + Vector3.UP * y
			s.pipe([joint, joint + Vector3.UP * 0.26], 0.156, trim)
	for y: float in [0.51, 1.08, 2.47]:
		s.pipe([Vector3(-0.89, y, -0.84), Vector3(0.89, y, -0.84)], 0.059, MoonLook.STEEL)
	var plate := Vector3(0.89, 1.41, -0.61)
	s.panel(plate, Vector2(0.42, 0.69), 0.1, 0.17, MoonLook.DARK_METAL)
	s.pipe([plate, plate + Vector3.BACK * 0.05], 0.127, MoonLook.SCREEN_GLOW, Vector3.UP)


func _build_walker() -> void:
	camera = IsoCamera.new()
	camera.name = "IsoCamera"
	camera.ortho_size_m = 20.0
	add_child(camera)
	walker = PhobosWalker.new()
	walker.name = "Walker"
	walker.moon = Shuttle.PHOBOS
	walker.camera = camera
	add_child(walker)
	walker.position = PhobosDepth2.cell_to_world(PhobosDepth2.START_CELL)
	_dress_walker()
	camera.target = walker
	camera.current = true
	MoonWalkers.join(self, func() -> String: return CoopWalkers.MOON_DECK_2, walker, walker.model)


func _dress_walker() -> void:
	if walker == null or walker.model == null:
		return
	walker.model.dress_suit(GameState.local_player_id)
	walker.model.set_loadout(GameState.loadout_of()["parts"])


func _build_hud() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	_clock = Label.new()
	_clock.name = "ClockLabel"
	_clock.position = Vector2(16.0, 12.0)
	_clock.add_theme_font_size_override(&"font_size", 22)
	ui.add_child(_clock)
	PhoneZoom.over_world(_clock)
	_hint = Label.new()
	_hint.name = "HintLabel"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -96.0
	_hint.offset_left = 16.0
	_hint.add_theme_font_size_override(&"font_size", 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.add_child(_hint)
	PhoneZoom.over_world(_hint)
	ui.add_child(ActionsMenuUI.new(ActionsMenuUI.SIGNAL_ACTIONS))
	_near_use = NearUse.join(self, walker, camera, _hint, func() -> bool: return _leaving)


# --- Use ------------------------------------------------------------------------

func _in_reach(at: Vector3) -> bool:
	return Vector2(walker.global_position.x - at.x, walker.global_position.z - at.z).length() <= PhobosDepth2.REACH_M


func _near(at: Vector3) -> bool:
	if _in_reach(at):
		return true
	_toast(PhobosDepth2.TOO_FAR_TEXT)
	return false


## Back up to deck 1, arriving at its lift. Presence never left depth 1, so nothing is told to the host.
func _on_lift_up() -> void:
	if _leaving or not _near(PhobosDepth2.cell_to_world(PhobosDepth2.LIFT_CELL)):
		return
	_leaving = true
	PhobosDeep.arrive_at_lift = true
	_swap_to(PhobosDeep.SCENE_PATH)


func _find_near(cell: Vector2i) -> bool:
	return PhobosDeep.find_in_reach(layout_data, cell, walker.global_position)


func _on_find_clicked(_at: Vector3, find: Dictionary, layout_day: int) -> void:
	if _busy:
		return
	if not PhobosDeep.find_in_reach(layout_data, find.cell, walker.global_position):
		_toast(PhobosDepth2.TOO_FAR_TEXT)
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"take_phobos_find", [str(find["id"]), layout_day])
	_busy = false
	if not is_inside_tree():
		return
	if str(problem) != "":
		_toast(str(problem))
		return
	dusty = GameState.is_phobos_dusty(GameState.local_player_id)
	var kind: String = find["kind"]
	_toast(PhobosDepth2.taken_text(kind, PhobosDepth2.reward_credits(kind, dusty), int(find["note"])))


func _show_finds() -> void:
	var taken: Array[String] = GameState.phobos_finds_taken_today()
	for i: int in find_nodes.size():
		var gone: bool = find_ids[i] in taken
		find_nodes[i].visible = not gone
		find_clicks[i].visible = not gone
		find_clicks[i].enabled = not gone
		find_clicks[i].collision_layer = 0 if gone else 8


func _toast(text: String) -> void:
	if _hint == null:
		return
	_hint.text = text
	_toast_left = maxf(TOAST_SECONDS, text.length() * 0.04)
