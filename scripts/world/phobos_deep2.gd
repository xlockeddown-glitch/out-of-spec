class_name PhobosDeep2
extends Node3D
## Phobos depth 2 ("Station deck 2", slice 270): rooms under Station deck 1, built from
## boxes (no art files, palette constants only), laid out from PhobosDepth2.layout(world_seed,
## day), reseeded at 06:00. Its finds look like deck 1's and are taken the same way, through
## the host. Presence stays at depth 1: this scene never calls enter/leave_phobos_deep.

const SCENE_PATH: String = "res://scenes/phobos_deep2.tscn"
const GRACE_S: float = PhobosHub.GRACE_S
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
	dusty = PhobosDeep.carried_dusty if FarmCommands.guest else GameState.is_phobos_dusty(GameState.local_player_id)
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
	if not FarmCommands.guest:
		dusty = GameState.is_phobos_dusty(GameState.local_player_id)
	_clock.text = "%s   %s CR   %s   [%s]" % [GameClock.format_now(), SP811.integer(GameState.credits), PhobosDepth2.TITLE_TEXT, "DUSTY" if dusty else "CLEAN"]
	if _toast_left > 0.0:
		_toast_left -= delta
	else:
		var hovered: Clickable = Clickable.hovered
		_hint.text = hovered.hint if hovered != null and hovered.hint != "" else PhobosDepth2.AMBIENT_HINT + "  " + PhobosWalker.hint_text()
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
	env.ambient_light_color = MoonLook.TUNNEL_AMBIENT
	env.ambient_light_energy = 0.85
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

	var floor_mat: Material = TunnelLook.flat_mat(MoonLook.TUNNEL_GRATE)
	var wall_mat: Material = TunnelLook.flat_mat(MoonLook.TUNNEL_WALL)
	var trim_mat: Material = TunnelLook.flat_mat(MoonLook.PHOBOS_STATION_TRIM)
	var cell_m: float = PhobosDepth2.CELL_M
	var wall_h: float = PhobosDepth2.WALL_HEIGHT_M

	for y: int in PhobosDepth2.HEIGHT:
		var line: String = grid[y]
		for x: int in PhobosDepth2.WIDTH:
			var cell := Vector2i(x, y)
			var at: Vector3 = PhobosDepth2.cell_to_world(cell)
			if line[x] == ".":
				_deck_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(cell_m, 0.10, cell_m)), at + Vector3(0.0, -0.05, 0.0), floor_mat))
			elif _touches_floor(grid, cell):
				# South-most wall row uses the lower cutaway height for a clear isometric view.
				var h: float = 0.75 if y >= PhobosDepth2.HEIGHT - 1 else wall_h
				_deck_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(cell_m, h, cell_m)), at + Vector3(0.0, h * 0.5, 0.0), wall_mat))
				if h >= wall_h:
					_deck_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(cell_m + 0.04, 0.14, cell_m + 0.04)), at + Vector3(0.0, h - 0.12, 0.0), trim_mat))
				var body := StaticBody3D.new()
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
	var rim_mat: Material = TunnelLook.flat_mat(MoonLook.HATCH_RIM)
	var dark_mat: Material = TunnelLook.flat_mat(MoonLook.DARK_METAL)
	root.add_child(TunnelLook.part(TunnelLook.box(Vector3(2.0, 0.10, 2.0)), Vector3(0.0, 0.05, 0.0), rim_mat))
	root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.5, 0.06, 1.5)), Vector3(0.0, 0.11, 0.0), dark_mat))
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
	walker.model.set_suit(WalkerModel.suit_for(GameState.local_player_id, CoopSession.players))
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
	_hint = Label.new()
	_hint.name = "HintLabel"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -96.0
	_hint.offset_left = 16.0
	_hint.add_theme_font_size_override(&"font_size", 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_hint)
	ui.add_child(ActionsMenuUI.new(ActionsMenuUI.SIGNAL_ACTIONS))


# --- Use ------------------------------------------------------------------------

func _near(at: Vector3) -> bool:
	if Vector2(walker.global_position.x - at.x, walker.global_position.z - at.z).length() <= PhobosDepth2.REACH_M:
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


## The host pays; the text names an amount only when the wallet moved by one this find can give.
func _on_find_clicked(at: Vector3, find: Dictionary, layout_day: int) -> void:
	if _busy or not _near(at):
		return
	_busy = true
	var before_cr: int = GameState.credits
	var problem: Variant = await FarmCommands.request(&"take_phobos_find", [str(find["id"]), layout_day])
	_busy = false
	if not is_inside_tree():
		return
	if str(problem) != "":
		_toast(str(problem))
		return
	_toast(PhobosDepth2.taken_text(str(find["kind"]), GameState.credits - before_cr, int(find["note"])))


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
