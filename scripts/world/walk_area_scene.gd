class_name WalkAreaScene
extends Node3D
## Builds any WalkArea (slice 320): floor, walls, doors, lever and cache clickables, the
## exit hatch, a HUD with the stamina bar and the area's hazard readouts, and the player's
## walker at Mars gravity (PhobosWalker with MoonGravity.MARS). The logic is WalkAreaState's,
## the farm's lever and loot are GameState's (via FarmCommands). A look is [PLACEHOLDER].
##
## The rover is not touched while this scene is up: whoever opened the area stored its pose
## in ZoneDepth.arrive_at (see `begin`), and the exit swaps back to the area's `exit_scene`.

const SCENE_PATH: String = "res://scenes/walk_area.tscn"
const REACH_M: float = WalkArea.REACH_M
const TOAST_SECONDS: float = 3.0
## Vent visit rewards and map unlock [PLACEHOLDER].
const EXPLORE_CELLS: int = 20
const EXPLORE_XP: int = 1
const MAP_LEVEL: int = 5
const MAP_XP: int = 3
const REFILL_XP: int = 1
const FAN_XP: int = 2
const FAR_XP: int = 5
## How fast a walker's speed eases on ice, m/s^2: low, so it slides on [PLACEHOLDER].
const SLICK_ACCEL: float = 3.0
const FLOOR_COLOR := Color(0.55, 0.42, 0.33)
const WALL_COLOR := Color(0.36, 0.28, 0.24)
const DOOR_COLOR := Color(0.55, 0.40, 0.16)
const LEVER_COLOR := Color(0.80, 0.30, 0.20)
const CACHE_COLOR := Color(0.25, 0.60, 0.70)
## Crawlspace dressing and lighting [PLACEHOLDER].
const WATER := Color(0.12, 0.54, 0.66, 0.58)
const WATER_TILE := Vector3(2, 0.04, 2)
const LEDGE_LIP := Vector3(2, 0.08, 0.18)
const CRACK_STRIP := Vector3(1.5, 0.025, 0.07)
const HATCH_COLOR := Color(0.70, 0.62, 0.20)
const PUZZLE_COLOR := Color(0.85, 0.65, 0.25)
const AIR_COLOR := Color(0.40, 0.75, 0.95)
const PLATE_COLOR := Color(0.60, 0.55, 0.50)
const SWITCH_COLOR := Color(0.55, 0.85, 0.45)

## Which area to build; set by `begin` before the swap here.
static var area_id: String = ""

var area: WalkArea
var state: WalkAreaState
var walker: PhobosWalker
var camera: IsoCamera
var stamina := Stamina.new()
var lever_clicks: Dictionary = {}
var cache_clicks: Dictionary = {}
var cache_nodes: Dictionary = {}
var deposit_clicks: Dictionary = {}
var door_bodies: Dictionary = {}
var piece_nodes: Dictionary = {}
var piece_clicks: Dictionary = {}
var flood_bodies: Array[StaticBody3D] = []
var keypad: HBoxContainer
var _keypad_piece: Dictionary = {}
var valve_labels: Dictionary = {}
var hatch_click: Clickable
var vent_map: VentMap
var mapped: bool = false
var _vents := VentLook.new()
## Slice 322: the puzzle pieces' scene side.
var pieces: WalkAreaPieces
## Player id -> the model a friend in this area is shown with.
var friends: Dictionary = {}
## Where scene swaps go; only tests set it.
var change_scene: Callable = Callable()

var _root: Node3D
var _hint: Label
var _readout: Label
var _bar: StaminaBar
var _toast_left: float = 0.0
var _busy: bool = false
var _leaving: bool = false
var _refresh_s: float = 0.0
var _torch: OmniLight3D
var _keep_pose: Transform3D
var _env: Environment
var _cell: Vector2i = Vector2i(-1, -1)
var _levels_seen: Array[int] = []


## Called by the place that opens an area: remembers which, and the rover's parked pose, which
## the scene it returns to puts the rover back at. Nothing of the rover's own state is touched.
static func begin(for_area: String, rover_pose: Transform3D) -> void:
	area_id = for_area
	ZoneDepth.arrive_at = rover_pose
	ZoneDepth.arrive_pending = true


func _ready() -> void:
	get_viewport().physics_object_picking = true
	area = WalkArea.get_area(area_id)
	if area == null:
		area = WalkArea.get_area(MineCrawl.ID)
	state = GameState.walk_area_state(area.id)
	_build_environment()
	_build_floor_and_walls()
	_build_props()
	_build_walker()
	_build_hud()
	_readout.text = readout_text()
	_toast(area.title)


func _exit_tree() -> void:
	CoopWalkers.leave_area(GameState.local_player_id)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"swap_scene"):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not RoverController.input_blocked and not QuestsUI.other_panel_open(get_tree()):
		get_viewport().set_input_as_handled()
		use_nearest()


func _process(delta: float) -> void:
	_refresh_s += delta
	if _refresh_s >= 0.5:
		_refresh_s = 0.0
		refresh()
	tick_hazards(delta)
	_close_keypad_if_away()
	pieces.tick(delta)
	track_cell()
	_bar.set_stamina(stamina)
	_readout.text = readout_text()
	CoopWalkers.area_moved(area.id, walker.global_position, walker.rotation.y, walker.model.speed_mps)
	_show_friends(delta)
	if _toast_left > 0.0:
		_toast_left -= delta
	else:
		var hovered: Clickable = Clickable.hovered
		_hint.text = hovered.hint if hovered != null and hovered.hint != "" else "[%s] use   [%s] run" % [Controls.prompt(&"interact"), Controls.prompt(&"walk_run")]


## The hazard clocks one tick: each does something only where the area has it.
func tick_hazards(delta: float) -> void:
	if _leaving:  # one "Out of air" toast, not one a frame until the scene swaps
		return
	var cell: Vector2i = area.world_to_cell(walker.global_position)
	state.tick_clock(delta)
	state.tick_air_at(delta, cell)
	if vent_map != null and vent_map.visit(cell) and vent_map.visited.size() % EXPLORE_CELLS == 0:
		_skill_xp("navigation", EXPLORE_XP)
		_skill_xp("spelunking", EXPLORE_XP)
	if not area.blast.is_empty():
		_vents.phase(state.blast_phase())
		if state.blast_hits(cell):
			walker.global_position = area.cell_to_world(area.blast.reset)
			walker.velocity = Vector3.ZERO
			_toast("Vent blast! Blown back out of the corridor.")
	state.tick_cold(delta)
	if state.air_out():
		_toast("Out of air. You climb back up.")
		leave()
	elif state.cold_out():
		_toast("Too cold. You climb back up.")
		leave()
	elif state.is_fall(area.world_to_cell(walker.global_position)):
		walker.global_position = area.cell_to_world(area.spawn_cell)
		walker.velocity = Vector3.ZERO
		_toast("You fell and landed back at the start.")


func readout_text() -> String:
	var parts: Array[String] = []
	if area.has_hazard("air"):
		parts.append("AIR %d s" % ceili(state.air_left_s()))
	if area.thin_air.has(area.world_to_cell(walker.global_position)):
		parts.append("THIN AIR")
	if area.has_hazard("cold"):
		parts.append("COLD %d s" % ceili(state.cold_left_s()))
	if area.has_hazard("air") and not area.refills.is_empty():
		parts.append("REFILLS %d" % state.refills_left())
	if area.has_hazard("dark") or not area.dark_cells.is_empty() and area.is_dark_cell(area.world_to_cell(walker.global_position)):
		parts.append("DARK")
	if area.has_hazard("falls"):
		parts.append("LEDGES")
	if state.carrying:
		parts.append("CARRYING HEATER")
	var level: int = area.level_of(area.world_to_cell(walker.global_position))
	if level >= 0:
		parts.append(str(area.levels[level]["name"]))
	return "   ".join(parts)


## Re-reads the saved lever and cache state (it can change through the host) and shows it.
func refresh() -> void:
	state = _merged(GameState.walk_area_state(area.id))
	for door_id: String in door_bodies:
		var open: bool = state.door_open(door_id)
		var body: Node3D = door_bodies[door_id]
		body.visible = not open
		for child: Node in body.get_children():
			if child is CollisionShape3D:
				(child as CollisionShape3D).disabled = open
	for body: StaticBody3D in flood_bodies:
		body.visible = not state.door_open(area.flood_gate)
		body.collision_layer = 1 if body.visible else 0
	for piece_id: String in piece_nodes:
		var piece := area.piece_in(piece_id)
		var at := area.cell_to_world(state.piece_cell(piece))
		piece_nodes[piece_id].position = at
		piece_clicks[piece_id].position = at + Vector3.UP
	for cache_id: String in cache_nodes:
		var gone: bool = state.is_looted(cache_id)
		(cache_nodes[cache_id] as Node3D).visible = not gone
		var click: Clickable = cache_clicks[cache_id]
		click.enabled = not gone
		click.collision_layer = 0 if gone else 8
	var day := floori(GameClock.elapsed_days)
	for node: Dictionary in area.nodes:
		var click: Clickable = deposit_clicks[node.id]
		click.visible = HandMining.available(state, node, day)
		click.enabled = click.visible
		click.collision_layer = 8 if click.visible else 0
	if pieces != null:
		pieces.refresh()
	_refresh_valves()


## The hazard clocks are this visit's; the lever and loot are the farm's.
func _merged(fresh: WalkAreaState) -> WalkAreaState:
	state.copy_visit_to(fresh)
	fresh.refills_used = state.refills_used
	return fresh


## E: the nearest thing in reach.
func use_nearest() -> void:
	var best: Callable = Callable()
	var best_d: float = REACH_M
	for lever: Dictionary in area.levers:
		var d: float = _dist(area.cell_to_world(lever["cell"]))
		if d <= best_d:
			best_d = d
			best = _on_lever.bind(str(lever["id"]))
	for cache: Dictionary in area.caches:
		if not state.is_looted(str(cache["id"])):
			var d: float = _dist(area.cell_to_world(cache["cell"]))
			if d <= best_d:
				best_d = d
				best = _on_cache.bind(str(cache["id"]))
	for piece: Dictionary in area.pieces:
		if not piece_nodes.has(piece.get("id", "")):
			continue
		var d := _dist(area.cell_to_world(state.piece_cell(piece)))
		if d <= best_d:
			best_d = d
			best = _on_piece.bind(piece)
	for cell: Vector2i in area.air_refills:
		var d: float = _dist(area.cell_to_world(cell))
		if d <= best_d:
			best_d = d
			best = _refill
	if vent_map != null and not mapped:
		for piece: Dictionary in area.pieces:
			if piece.kind == "map":
				var d: float = _dist(area.cell_to_world(piece.cell))
				if d <= best_d:
					best_d = d
					best = _reveal_map
	for piece: Dictionary in pieces.usable():
		var d: float = _dist(area.cell_to_world(piece["cell"]))
		if d <= best_d:
			best_d = d
			best = pieces.use.bind(str(piece["id"]))
	for piece: Array in _puzzle_pieces():
		var d2: float = _dist(piece[0])
		if d2 <= best_d:
			best_d = d2
			best = piece[1]
	for node: Dictionary in area.nodes:
		if HandMining.available(state, node, floori(GameClock.elapsed_days)):
			var distance := _dist(area.cell_to_world(node.cell))
			if distance <= best_d:
				best_d = distance
				best = _on_deposit.bind(node)
	var hatch_d: float = _dist(area.cell_to_world(area.hatch_cell))
	if hatch_d <= best_d:
		best = _on_hatch
	if best.is_valid():
		best.call()


func _refill() -> void:
	if state.air_used_s > 0.0:
		_skill_xp("suit_ops", REFILL_XP)
	state.refill_air()
	_toast("Suit air topped up.")


func _reveal_map(pickup: bool = true) -> void:
	mapped = true
	vent_map.mapped = true
	vent_map.queue_redraw()
	if pickup:
		_skill_xp("navigation", MAP_XP)
		_toast("Vent map revealed.")


func _dist(at: Vector3) -> float:
	return Vector2(walker.global_position.x - at.x, walker.global_position.z - at.z).length()


func _near(at: Vector3) -> bool:
	if _dist(at) <= REACH_M:
		return true
	_toast("Too far.")
	return false


func _on_lever(lever_id: String) -> void:
	var lever: Dictionary = area.lever_in(lever_id)
	if _busy or lever.is_empty() or not _near(area.cell_to_world(lever["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"pull_walk_lever", [area.id, lever_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) == "" and _is_fan(lever.door):
		_skill_xp("suit_ops", FAN_XP)
		_toast("Fan shut off.")
		return
	_toast(str(problem) if str(problem) != "" else "A door grinds open somewhere.")


func _on_cache(cache_id: String) -> void:
	var cache: Dictionary = area.cache_in(cache_id)
	if _busy or cache.is_empty() or not _near(area.cell_to_world(cache["cell"])):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"loot_walk_cache", [area.id, cache_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
	elif cache.reward.has("pickup"):
		_toast("Spare breaker collected.")
	elif cache.reward.has("items"):
		_toast("Collected " + ", ".join(cache.reward.items.keys()).replace("_", " ") + ".")
	else:
		_toast(WalkPuzzles.reward_text(cache["reward"]))
		# No scavenging XP here: GameState.loot_walk_cache awards it once (WalkAreaXp), for guests too.
		if not (cache["reward"] as Dictionary).get("standards", []).is_empty() or not (cache["reward"] as Dictionary).get("decor", []).is_empty():
			_skill_xp("archaeology", 1)  # slice 319 skill: a rare standard or decor found.
		if area.id == VentMaze.ID and cache_id == "c4":
			_skill_xp("scavenging", FAR_XP)  # the far cache pays more


func _on_deposit(node: Dictionary) -> void:
	if _busy or not _near(area.cell_to_world(node.cell)):
		return
	_busy = true
	var problem: Variant = await FarmCommands.request(&"walk_mine_node", [area.id, node.id])
	_busy = false
	refresh()
	_toast(str(problem) if problem != "" else "Collected %d %s." % [int(node.count), FabRules.material_name(node.reward)])


func _on_piece(piece: Dictionary) -> void:
	if _busy or not _near(area.cell_to_world(state.piece_cell(piece))):
		return
	if piece.kind == "note":
		_toast(piece.text)
	elif piece.kind == "keypad" and not state.door_open(piece.door):
		_open_keypad(piece)
	else:
		_submit_piece(piece, "")


func _open_keypad(piece: Dictionary) -> void:
	if is_instance_valid(keypad):
		return
	keypad = HBoxContainer.new()
	$UI.add_child(keypad)
	keypad.position = Vector2(16, 96)
	var digits: Array[Button] = []
	for index: int in 3:
		var digit := Button.new()
		digit.text = "0"
		keypad.add_child(digit)
		digits.append(digit)
		digit.pressed.connect(func() -> void: digit.text = str((int(digit.text) + 1) % 10))
	var enter := Button.new()
	enter.text = "Enter"
	keypad.add_child(enter)
	enter.pressed.connect(func() -> void:
		keypad.queue_free()
		_submit_piece(piece, digits[0].text + digits[1].text + digits[2].text))
	var cancel := Button.new()
	cancel.text = "Cancel"
	keypad.add_child(cancel)
	cancel.pressed.connect(keypad.queue_free)
	_keypad_piece = piece
	digits[0].grab_focus()


## Esc closes the keypad (so does walking out of its reach).
func _close_keypad_if_away() -> void:
	if not is_instance_valid(keypad) or keypad.is_queued_for_deletion():
		return
	if Input.is_action_just_pressed(&"ui_cancel") or _dist(area.cell_to_world(state.piece_cell(_keypad_piece))) > REACH_M:
		keypad.queue_free()


func _submit_piece(piece: Dictionary, value: String) -> void:
	if _busy or not _near(area.cell_to_world(state.piece_cell(piece))):
		return
	_busy = true
	var reply: Variant = await FarmCommands.request(&"use_walk_piece", [area.id, piece.id, value])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(reply) != "":
		_toast(str(reply))
	elif state.door_open(piece.door):
		_toast("Hall drained." if piece.kind == "valve" else "Door open.")
	else:
		_toast("Pressure rising." if piece.kind == "valve" else "The sled moves along its track.")


func _on_hatch() -> void:
	if _near(area.cell_to_world(area.hatch_cell)):
		leave()


## Up the hatch: back to the scene that opened this one, where the rover waits as it was left.
func leave() -> void:
	if _leaving:
		return
	_leaving = true
	var path: String = area.exit_scene if area.exit_scene != "" else SceneSwitcher.FARM_SCENE
	if change_scene.is_valid():
		change_scene.call(path)
	else:
		SceneSwitcher.go_to(path)


# Stamina XP: the host counts every walker's steps here as on the farm
# (CoopWalkers.area_moved / area_walked -> GameState.add_walk_distance), so a
# guest never gives itself XP.

# --- Puzzles, levels and air (slice 323) --------------------------------------------

## Everything E works on besides levers, caches and the hatch: [world spot, Callable] pairs.
func _puzzle_pieces() -> Array[Array]:
	var found: Array[Array] = []
	for ladder: Dictionary in area.ladders:
		found.append([area.cell_to_world(ladder["cell"]), _on_ladder.bind(str(ladder["id"]))])
	for refill: Dictionary in area.refills:
		found.append([area.cell_to_world(refill["cell"]), _on_refill.bind(str(refill["id"]))])
	for valve: Dictionary in area.valves:
		found.append([area.cell_to_world(valve["cell"]), _on_valve.bind(str(valve["id"]))])
	for pulled: Dictionary in area.pair_switches:
		found.append([area.cell_to_world(pulled["cell"]), _on_switch.bind(str(pulled["id"]))])
	return found


## Climbing: the walker is set at the ladder's other end (a ladder is two cells, 4 m, apart).
func _on_ladder(ladder_id: String) -> void:
	var ladder: Dictionary = area.ladder_in(ladder_id)
	if ladder.is_empty() or not _near(area.cell_to_world(ladder["cell"])):
		return
	walker.global_position = area.cell_to_world(ladder["to_cell"])
	walker.velocity = Vector3.ZERO
	track_cell()


## Air station: refills the air, a few times a visit (the count is this visit's, not saved).
func _on_refill(refill_id: String) -> void:
	var refill: Dictionary = area.refill_in(refill_id)
	if refill.is_empty() or not _near(area.cell_to_world(refill["cell"])):
		return
	var problem: String = state.use_refill()
	if problem != "":
		_toast(problem)
		return
	_toast("Air refilled. %d refills left here." % state.refills_left())
	_skill_xp("suit_ops", 1)  # slice 319 skill: a refill used.


func _on_valve(valve_id: String) -> void:
	var valve: Dictionary = area.valve_in(valve_id)
	if _busy or valve.is_empty() or not _near(area.cell_to_world(valve["cell"])):
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"turn_walk_valve", [area.id, valve_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
		return
	_toast("Steam door open." if state.solved.size() > was_open.size() else "Valve at %d." % int(state.valve_pos.get(valve_id, 0)))
	if state.solved.size() > was_open.size():
		_skill_xp("electrics", 1)  # slice 319 skill: a valve door solved.


func _on_switch(switch_id: String) -> void:
	var pulled: Dictionary = area.switch_in(switch_id)
	if _busy or pulled.is_empty() or not _near(area.cell_to_world(pulled["cell"])):
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"pull_walk_switch", [area.id, switch_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
		return
	var solved: bool = state.solved.size() > was_open.size()
	_toast("Both switches held. The door opens for good." if solved else "Switch held for %d s. Pull the other one." % int(WalkPuzzles.HOLD_S))
	if solved:
		_skill_xp("bypass", 1)  # slice 319 skill: a switch door solved.


## A step onto a plate cell (called as the walker moves): the host checks the order.
func _on_plate(plate_id: String) -> void:
	if _busy:
		return
	_busy = true
	var was_open: Array[String] = state.solved.duplicate()
	var problem: Variant = await FarmCommands.request(&"step_walk_plate", [area.id, plate_id])
	_busy = false
	if not is_inside_tree():
		return
	refresh()
	if str(problem) != "":
		_toast(str(problem))
	elif state.solved.size() > was_open.size():
		_toast("The plates lock. A door opens.")
		_skill_xp("bypass", 1)  # slice 319 skill: a plate door solved.
	else:
		_toast("Click.")


## Per tick: when the walker moves to a new cell, light, level and plates follow.
func track_cell() -> void:
	var cell: Vector2i = area.world_to_cell(walker.global_position)
	if cell == _cell:
		return
	_cell = cell
	var reach: float = state.light_reach_at(cell)
	_torch.omni_range = reach
	_env.ambient_light_energy = 0.35 if area.is_dark_cell(cell) or area.has_hazard("dark") else 0.8
	var level: int = area.level_of(cell)
	if level >= 0 and not level in _levels_seen:
		_levels_seen.append(level)
		_toast(str(area.levels[level]["name"]))
		_skill_xp("spelunking", 1)  # slice 319 skill: each level entered.
		if _levels_seen.size() > 1:
			_skill_xp("navigation", 1)  # slice 319 skill: a new level by ladder.
	for plate: Dictionary in area.plates:
		if plate["cell"] == cell:
			_on_plate(str(plate["id"]))


func _build_puzzle_props() -> void:
	for level: Dictionary in area.levels:
		_root.add_child(TunnelLook.label(str(level["name"]), area.cell_to_world(Vector2i(area.width() / 2, int(level["rows_from"]) + 1)) + Vector3(0.0, 2.0, 0.0), level["tint"]))
	for ladder: Dictionary in area.ladders:
		var at: Vector3 = area.cell_to_world(ladder["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.7, 2.2, 0.15)), at + Vector3(0.0, 1.1, 0.0), TunnelLook.flat_mat(PUZZLE_COLOR)))
		_root.add_child(TunnelLook.label("LADDER", at + Vector3(0.0, 2.6, 0.0), PUZZLE_COLOR))
		_click(at, "Ladder: press %s. %s" % [Controls.prompt(&"interact"), str(ladder["text"])], _on_ladder.bind(str(ladder["id"])))
	for refill: Dictionary in area.refills:
		var at: Vector3 = area.cell_to_world(refill["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.6, 1.2, 0.6)), at + Vector3(0.0, 0.6, 0.0), TunnelLook.flat_mat(AIR_COLOR)))
		_root.add_child(TunnelLook.label("AIR", at + Vector3(0.0, 1.7, 0.0), AIR_COLOR))
		_click(at, "Air station: press %s to refill your air (a few times a visit)." % Controls.prompt(&"interact"), _on_refill.bind(str(refill["id"])))
	for valve: Dictionary in area.valves:
		var at: Vector3 = area.cell_to_world(valve["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.5, 0.8, 0.5)), at + Vector3(0.0, 0.4, 0.0), TunnelLook.flat_mat(PUZZLE_COLOR)))
		var tag: Label3D = TunnelLook.label("VALVE", at + Vector3(0.0, 1.4, 0.0), PUZZLE_COLOR)
		_root.add_child(tag)
		valve_labels[str(valve["id"])] = tag
		_click(at, "Steam valve: press %s to turn it one step." % Controls.prompt(&"interact"), _on_valve.bind(str(valve["id"])))
	for plate: Dictionary in area.plates:
		var at: Vector3 = area.cell_to_world(plate["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.4, 0.06, 1.4)), at + Vector3(0.0, 0.03, 0.0), TunnelLook.flat_mat(PLATE_COLOR)))
		_root.add_child(TunnelLook.label("PLATE", at + Vector3(0.0, 0.8, 0.0), PLATE_COLOR))
	for pulled: Dictionary in area.pair_switches:
		var at: Vector3 = area.cell_to_world(pulled["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.3, 1.0, 0.3)), at + Vector3(0.0, 0.5, 0.0), TunnelLook.flat_mat(SWITCH_COLOR)))
		_root.add_child(TunnelLook.label("SWITCH", at + Vector3(0.0, 1.6, 0.0), SWITCH_COLOR))
		_click(at, "Switch: press %s. Hold both at once (%d s)." % [Controls.prompt(&"interact"), int(WalkPuzzles.HOLD_S)], _on_switch.bind(str(pulled["id"])))


## Valve readings follow the saved positions.
func _refresh_valves() -> void:
	for valve_id: String in valve_labels:
		(valve_labels[valve_id] as Label3D).text = "VALVE %d/%d" % [int(state.valve_pos.get(valve_id, 0)), int(area.valve_in(valve_id)["states"]) - 1]


## One small XP call through slice 319's hook (WalkAreaXp, the one helper); skips a skill id that is missing, so a rename never crashes.
func _skill_xp(skill_id: String, points: int) -> void:
	if CoopSession.is_guest():  # the host owns skills; a guest's XP for its own solves is a follow-up
		return
	WalkAreaXp.award(skill_id, points, GameState.local_player_id, GameState)


# --- Co-op ------------------------------------------------------------------------

func _show_friends(delta: float) -> void:
	var poses: Dictionary = CoopWalkers.area_poses(area.id)
	for player_id: Variant in friends.keys():
		if not poses.has(player_id) or player_id == GameState.local_player_id:
			(friends[player_id] as Node).queue_free()
			friends.erase(player_id)
	for player_id: Variant in poses:
		if player_id != GameState.local_player_id:
			_show_friend(str(player_id), poses[player_id], delta)


func _show_friend(player_id: String, pose: Array, delta: float) -> void:
	var at: Vector3 = CoopWalkers.spot(pose)
	var share: float = 1.0 - exp(-FarmWalkers.SMOOTH_PER_S * delta)
	if not friends.has(player_id):
		var made := WalkerModel.new()
		add_child(made)
		friends[player_id] = made
		share = 1.0
		made.set_suit(WalkerModel.suit_for(player_id, CoopSession.players))
		made.set_name_tag(player_id)
	var model: WalkerModel = friends[player_id]
	if model.position.distance_to(at) > FarmWalkers.JUMP_M:
		share = 1.0
	model.position = model.position.lerp(at, share)
	model.rotation.y = lerp_angle(model.rotation.y, pose[3], share)
	model.speed_mps = pose[4]


# --- Build ------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# `look` (slice 322) wins; `theme` (slice 321: fog, cracks, accent) fills what it leaves out.
	env.background_color = area.look.get("bg", area.theme.get("fog", Color(0.03, 0.03, 0.04)))
	if area.theme.has("fog"):
		env.fog_enabled = true
		env.fog_light_color = area.theme.fog
		env.fog_density = area.theme.fog_density
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = area.look.get("ambient", area.theme.get("ambient", Color(0.55, 0.50, 0.46)))
	# The dark hazard takes the ambient light away [PLACEHOLDER].
	env.ambient_light_energy = 0.35 if area.has_hazard("dark") else float(area.look.get("ambient_energy", 0.8))
	var world_env := WorldEnvironment.new()
	world_env.name = "Sky"
	world_env.environment = env
	_env = env
	add_child(world_env)


func _build_floor_and_walls() -> void:
	_root = Node3D.new()
	_root.name = "Area_" + area.id
	add_child(_root)
	var size := Vector3(float(area.width()) * WalkArea.CELL_M + 2.0, 1.0, float(area.height()) * WalkArea.CELL_M + 2.0)
	_root.add_child(_box_body("Floor", size, Vector3(0.0, -0.5, 0.0)))
	var floor_mat: Material = TunnelLook.flat_mat(area.look.get("floor", area.theme.get("floor", FLOOR_COLOR)))
	var level_mats: Array[Material] = []
	for level: Dictionary in area.levels:
		level_mats.append(TunnelLook.flat_mat(level["tint"]))
	var wall_mat: Material = TunnelLook.flat_mat(area.look.get("wall", area.theme.get("wall", WALL_COLOR)))
	var chasm_mat: Material = TunnelLook.flat_mat(Color(0.05, 0.03, 0.03))
	for y: int in area.height():
		for x: int in area.width():
			var cell := Vector2i(x, y)
			var at: Vector3 = area.cell_to_world(cell)
			if area.char_at(cell) == WalkArea.WALL:
				if _touches_floor(cell):
					_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M)), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0), wall_mat))
					_root.add_child(_box_body("Wall", Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0)))
			else:
				_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(WalkArea.CELL_M, 0.1, WalkArea.CELL_M)), at + Vector3(0.0, -0.05, 0.0), _vents.floor_mat(area, cell, chasm_mat if area.char_at(cell) == WalkArea.LEDGE else (level_mats[area.level_of(cell)] if area.level_of(cell) >= 0 else floor_mat))))

				_dress_cell(cell, at)


func _dress_cell(cell: Vector2i, at: Vector3) -> void:
	var tile := area.char_at(cell)
	# A ledge is a drop over the chasm (slice 322) unless the area has a theme (slice 321), where it is liquid with a lip.
	if tile in ["~", "F"] or (tile == "v" and not area.theme.is_empty()):
		var water := TunnelLook.flat_mat_unique(WATER)
		water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var surface := TunnelLook.part(TunnelLook.box(WATER_TILE), at + Vector3.UP * 0.08, water)
		if tile == "F":
			var barrier := _box_body("Flood", Vector3(2, 1.5, 2), at + Vector3.UP * 0.75)
			surface.position -= barrier.position
			barrier.add_child(surface)
			_root.add_child(barrier)
			flood_bodies.append(barrier)
		else:
			_root.add_child(surface)
		if tile == "v":
			_root.add_child(TunnelLook.part(TunnelLook.box(LEDGE_LIP), at + Vector3(0, 0.11, 0.9), TunnelLook.flat_mat(area.theme.get("accent", CACHE_COLOR))))
	elif area.theme.has("cracks") and (cell.x + cell.y) % 3 == 0:
		_root.add_child(TunnelLook.part(TunnelLook.box(CRACK_STRIP), at, TunnelLook.glow_mat(area.theme.accent, 1.5), Vector3(0, 32, 0)))


func _touches_floor(cell: Vector2i) -> bool:
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if area.char_at(cell + side) != WalkArea.WALL:
			return true
	return false


func _box_body(node_name: String, size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	return body


func _is_fan(door_id: String) -> bool:
	for door: Dictionary in area.doors:
		if door.id == door_id:
			return door.get("look", "") == "fan"
	return false


func _build_props() -> void:
	for piece: Dictionary in area.pieces:
		if not piece.has("label"):
			continue
		var at := area.cell_to_world(state.piece_cell(piece))
		var accent: Color = area.theme.get("accent", CACHE_COLOR)
		var prop := Node3D.new()
		prop.position = at
		var size := Vector3(0.9, 0.8, 0.8) if piece.kind == "block" else Vector3(0.5, 0.8, 0.35)
		prop.add_child(TunnelLook.part(TunnelLook.box(size), Vector3.UP * 0.4, TunnelLook.flat_mat(accent)))
		prop.add_child(TunnelLook.label(piece.label, Vector3.UP * 1.4, accent))
		_root.add_child(prop)
		piece_nodes[piece.id] = prop
		piece_clicks[piece.id] = _click(at, piece.label, _on_piece.bind(piece))
		if piece.kind == "block":
			var pad := area.cell_to_world(piece.pad)
			_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.6, 0.09, 1.6)), pad, TunnelLook.flat_mat(accent)))
			_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(absf(pad.x - at.x) + 1, 0.06, 0.22)), (at + pad) / 2, TunnelLook.flat_mat(accent)))
	VentLook.equipment(_root, area)
	for door: Dictionary in area.doors:
		var at: Vector3 = area.cell_to_world(door["cell"])
		var body: StaticBody3D = _box_body("Door_" + str(door["id"]), Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M), at + Vector3(0.0, WalkArea.WALL_H_M / 2.0, 0.0))
		if door.get("look", "") == "fan":
			VentLook.fan(body)
		else:
			body.add_child(TunnelLook.part(TunnelLook.box(Vector3(WalkArea.CELL_M, WalkArea.WALL_H_M, WalkArea.CELL_M * 0.4)), Vector3.ZERO, TunnelLook.flat_mat(Color(0.7, 0.88, 1.0) if str(door.get("kind", "")) == "frozen" else DOOR_COLOR)))
			if str(door.get("kind", "")) == "frozen":
				body.add_child(TunnelLook.label("FROZEN", Vector3(0.0, 1.4, 0.0), Color(0.7, 0.88, 1.0)))
		_root.add_child(body)
		door_bodies[str(door["id"])] = body
	for lever: Dictionary in area.levers:
		var at: Vector3 = area.cell_to_world(lever["cell"])
		_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.3, 1.0, 0.3)), at + Vector3(0.0, 0.5, 0.0), TunnelLook.flat_mat(LEVER_COLOR)))
		var fan: bool = _is_fan(lever.door)
		var hint: String = "Fan switch: press %s to shut the fan off" if fan else "Lever: press %s to pull it."
		_root.add_child(TunnelLook.label("FAN SWITCH" if fan else "LEVER", at + Vector3(0.0, 1.6, 0.0), LEVER_COLOR))
		lever_clicks[str(lever["id"])] = _click(at, hint % Controls.prompt(&"interact"), _on_lever.bind(str(lever["id"])))
	for node: Dictionary in area.nodes:
		var at := area.cell_to_world(node.cell)
		var click := _click(at, "Mine %s · Hand Mining %d" % [node.display_name, int(node.min_level)], _on_deposit.bind(node))
		var mesh := MeshInstance3D.new()
		var crystal := PrismMesh.new()
		crystal.size = Vector3(0.55, 0.65, 0.55)
		var material := StandardMaterial3D.new()
		var colors := {"ore": Color("c9956d"), "crystal": Color("a689df"), "ice": Color("8fdbeb")}
		material.albedo_color = colors[node.kind]
		mesh.mesh = crystal
		mesh.material_override = material
		mesh.position.y = -0.65
		click.add_child(mesh)
		deposit_clicks[node.id] = click
	for cache: Dictionary in area.caches:
		var at: Vector3 = area.cell_to_world(cache["cell"])
		var prop := Node3D.new()
		prop.position = at
		prop.add_child(TunnelLook.part(TunnelLook.box(Vector3(0.9, 0.6, 0.6)), Vector3(0.0, 0.3, 0.0), TunnelLook.flat_mat(CACHE_COLOR)))
		prop.add_child(TunnelLook.label(cache.get("label", "CACHE"), Vector3(0.0, 1.2, 0.0), CACHE_COLOR))
		_root.add_child(prop)
		cache_nodes[str(cache["id"])] = prop
		cache_clicks[str(cache["id"])] = _click(at, "Cache: press %s to open it." % Controls.prompt(&"interact"), _on_cache.bind(str(cache["id"])))
	pieces = WalkAreaPieces.new(self)
	pieces.build(_root)
	_build_puzzle_props()
	var hatch_at: Vector3 = area.cell_to_world(area.hatch_cell)
	_root.add_child(TunnelLook.part(TunnelLook.box(Vector3(1.6, 0.08, 1.6)), hatch_at + Vector3(0.0, 0.04, 0.0), TunnelLook.flat_mat(HATCH_COLOR)))
	_root.add_child(TunnelLook.label(area.exit_text.to_upper(), hatch_at + Vector3(0.0, 1.8, 0.0), HATCH_COLOR))
	hatch_click = _click(hatch_at, "%s: press %s." % [area.exit_text, Controls.prompt(&"interact")], _on_hatch)
	refresh()


func _click(at: Vector3, hint: String, on_click: Callable) -> Clickable:
	var click := Clickable.new()
	click.collision_layer = 8
	click.collision_mask = 0
	click.hint = hint
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 1.6)
	shape.shape = box
	click.add_child(shape)
	click.position = at + Vector3(0.0, 1.0, 0.0)
	click.clicked.connect(on_click)
	_root.add_child(click)
	return click


func _build_walker() -> void:
	camera = IsoCamera.new()
	camera.name = "IsoCamera"
	camera.ortho_size_m = 14.0
	add_child(camera)
	walker = PhobosWalker.new()
	walker.name = "Walker"
	walker.moon = MoonGravity.MARS
	walker.edge_m = 1000.0
	walker.stamina = stamina
	walker.slick_accel = SLICK_ACCEL if area.slippery else 0.0
	walker.camera = camera
	add_child(walker)
	walker.position = area.cell_to_world(area.spawn_cell)
	walker.model.set_suit(WalkerModel.suit_for(GameState.local_player_id, CoopSession.players))
	_torch = OmniLight3D.new()
	_torch.name = "Torch"
	_torch.position = Vector3(0.0, 1.8, 0.0)
	_torch.omni_range = state.light_reach_m()
	_torch.light_energy = 3.0
	walker.add_child(_torch)
	camera.target = walker
	camera.current = true


func _build_hud() -> void:
	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	_readout = Label.new()
	_readout.name = "HazardLabel"
	_readout.position = Vector2(16.0, 12.0)
	_readout.add_theme_font_size_override(&"font_size", 22)
	ui.add_child(_readout)
	_bar = StaminaBar.new()
	_bar.name = "StaminaBar"
	_bar.position = Vector2(16.0, 48.0)
	_bar.custom_minimum_size = Vector2(220.0, 18.0)
	_bar.size = Vector2(220.0, 18.0)
	ui.add_child(_bar)
	_hint = Label.new()
	_hint.name = "HintLabel"
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -96.0
	_hint.offset_left = 16.0
	_hint.add_theme_font_size_override(&"font_size", 20)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_hint)
	if area.id == VentMaze.ID:
		vent_map = VentMap.new(area)
		ui.add_child(vent_map)
		## Navigation level MAP_LEVEL reveals the map on arrival.
		if GameState.skill_level("navigation") >= MAP_LEVEL:
			_reveal_map(false)


func _toast(text: String) -> void:
	if _hint == null:
		return
	_hint.text = text
	_toast_left = TOAST_SECONDS


## The stamina bar: a drawn Control, filled by the fraction left, red while exhausted.
class StaminaBar extends Control:
	var fraction: float = 1.0
	var exhausted: bool = false

	func set_stamina(stamina: Stamina) -> void:
		if fraction != stamina.fraction() or exhausted != stamina.exhausted:
			fraction = stamina.fraction()
			exhausted = stamina.exhausted
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.6))
		var fill: Color = Color(0.85, 0.25, 0.20) if exhausted else Color(0.35, 0.80, 0.40)
		draw_rect(Rect2(Vector2(2.0, 2.0), Vector2((size.x - 4.0) * fraction, size.y - 4.0)), fill)
