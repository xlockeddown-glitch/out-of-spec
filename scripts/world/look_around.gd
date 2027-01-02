extends RefCounted
## Local scenery for the farm's last Look verb. No scene objects per point.

const FILE: String = "res://data/look_around.json"
const CELL: float = 8.0
const SWITCH_M: float = 0.4
const AGAIN_M: float = 4.0
const AGAIN_MS: int = 20000
const SMALL: Array[String] = ["patch", "ground_cover", "pebbles_a", "pebbles_b",
	"env_hematite_blueberries", "env_greenhouse_moss_patch", "env_greenhouse_moss_patch_dormant",
	"env_dust_devil_track", "env_dust_devil_track_b", "env_dust_devil_track_c",
	"env_frost_patch", "scatter_pebbles_cluster", "snow_pebbles"]

var fixed: Dictionary[Vector2i, Array] = {}
var daily: Dictionary[Vector2i, Array] = {}
var words: Dictionary = {}
var kinds: Dictionary[String, String] = {}
var remarks: Dictionary = {}
var _spoken: Dictionary[String, int] = {}
var _looks: int = 0
var farm_seed: int
var day: int
var _order: Dictionary[String, Array] = {}
var _current: Dictionary = {}
var _quiet: Array[Dictionary] = []
var _reserved: Dictionary[Vector2i, bool] = {}
var _built: Dictionary[Vector2i, bool] = {}
var _world: Node3D
var _env: EnvDressing


func install(world: Node3D) -> void:
	_world = world
	world.tree_exiting.connect(_disconnect)
	_env = world.get_node("EnvDressing")
	_env.weather_changed.connect(weather)
	for change: Signal in [GameState.structures_changed, GameState.second_changed]:
		change.connect(_cover)
	GameState.farm_loaded.connect(_reload)
	GameState.world_seed_changed.connect(_reseed, CONNECT_DEFERRED)
	rebuild()


func _disconnect() -> void:
	for change: Signal in [GameState.structures_changed, GameState.second_changed]:
		change.disconnect(_cover)
	GameState.farm_loaded.disconnect(_reload)
	GameState.world_seed_changed.disconnect(_reseed)


func _reload() -> void:
	_current = {}
	_quiet.clear()
	fixed.clear()
	daily.clear()
	# A new seed replaces the drawings at the end of this frame.
	if farm_seed == GameState.world_seed:
		_env.refresh_day()
		rebuild()


func _reseed() -> void:
	if is_instance_valid(_world) and _world.is_inside_tree() and farm_seed != GameState.world_seed:
		rebuild()


func _cover() -> void:
	_built.clear()
	for origin: Vector2i in GameState.structures:
		var rec: Dictionary = GameState.structures[origin]
		for cell: Vector2i in Structures.footprint(origin, rec.kind, int(rec.get("rot", 0))):
			_built[cell] = true
	for cell: Vector2i in PingCase.pod_cells(PingCase.of(GameState.second_state)) + NanaCase.kept_cells(NanaCase.of(GameState.second_state)):
		_built[cell] = true


func rebuild() -> void:
	farm_seed = GameState.world_seed
	fixed.clear()
	daily.clear()
	_quiet.clear()
	_current = {}
	_cover()
	_reserved = UmbraCamp.cells().duplicate()
	_reserved.merge(CupboardCrack.cells())
	_reserved.merge(SnowBank.cells())
	_reserved.merge(SnowPlay.cells())
	_reserved.merge(Structures.Lots.cells())
	read_words(FILE)
	if words.is_empty():
		return
	for id: StringName in FarmBoulders.ROCKS:
		var rock: Dictionary = add(fixed, "farm_boulder", FarmBoulders.position_of(id), FarmBoulders.half_size(id))
		rock.rock = id
	for piece: Dictionary in BigScatter.props(farm_seed):
		var size: Vector3 = piece.size
		add(fixed, piece.kind, piece.at, Vector2(size.x, size.z) * 0.5, piece.cells)
	for rock: Vector2i in HillDressing.rocks():
		add(fixed, "mesa", Vector2(rock), HillDressing.rock_half_m(rock))
	for plant: HillDressing.Placed in HillDressing.plants(farm_seed):
		var key: String = "plateau_poppy" if plant.plant == HillDressing.Plant.POPPY else "mesa_scrub_bush"
		add(fixed, key, Vector2(plant.at.x, plant.at.z), Vector2.ONE * plant.half_m())
	for piece: Dictionary in (_world.get_node("MapFillNear") as MapFillNear).pieces:
		var key: String = String(piece.kind).trim_prefix("cute_fill_")
		if key not in SMALL:
			var half: Vector2 = MapFillNear.SIZE[key] * (piece.scale * 0.5)
			add(fixed, key, piece.at, half, MapFillNear._cells(piece.at, piece.radius), piece.turn)
	var outer: OuterFill = _world.get_node("OuterFill")
	for piece: Dictionary in outer.pieces:
		if not outer.on_trail(piece):
			add(fixed, piece.model, piece.at, Vector2.ONE * piece.radius, piece.cells)
	for signpost: Dictionary in ExitSignposts.signs():
		add(fixed, "road_sign", DrawnPosts.exit_sign(signpost), Vector2.ONE * ExitSignposts.FOOTPRINT_HALF_M)
	for art: Node in _world.get_tree().get_nodes_in_group(&"road_landmarks"):
		if _world.is_ancestor_of(art):
			for foot: Rect2 in art.get_meta(&"road_feet"):
				add(fixed, "road_landmark", foot.get_center(), foot.size * 0.5)
	for i: int in RelayArchLandmarks.CLUTTER.size():
		add(fixed, RelayArchLandmarks.CLUTTER[i].kind, RelayArchLandmarks.clutter_at(i), RelayArchLandmarks.clutter_half(i))
	for feet: Dictionary in [FrostDressing.landmark_footprints(), LabQuarterDressing.landmark_footprints(),
			BasaltDressing.landmark_footprints(), LandingDressing.landmark_footprints(), FarmYard.landmark_footprints()]:
		for label: String in feet:
			if label.begins_with("Taxi_") or label.begins_with("Pad_") or label == "RobotBay":
				continue
			var foot: Rect2 = feet[label]
			if label.begins_with("Crate_") or label.begins_with("Tools_"):
				if FarmBoulders.ROCKS.keys().any(func(id: StringName) -> bool:
					return foot.intersects(LandmarkDressing.footprint(FarmBoulders.position_of(id), FarmBoulders.half_size(id)))):
					continue
			add(fixed, label.get_slice("_", 0), foot.get_center(), foot.size * 0.5)
	add(fixed, "RelayMast", Terrain.RELAY, Vector2.ONE * SatelliteRelay.TOWER_HALF_M)
	_environment(fixed, _env.permanent)
	weather()


func weather() -> void:
	_order.clear()
	_spoken.clear()
	_looks = 0
	day = GameClock.get_day_index()
	daily.clear()
	_environment(daily, _env.seasonal)
	_environment(daily, _env.beacons)


func _environment(grid: Dictionary, props: Array[Dictionary]) -> void:
	for piece: Dictionary in props:
		var at: Vector2 = piece.at
		if piece.model in SMALL or CupboardCrack.covers(at, EnvDressing.CAMP_GAP_M) \
				or Structures.Lots.covers(at, EnvDressing.CAMP_GAP_M) or SnowBank.covers(at, EnvDressing.CAMP_GAP_M) or SnowPlay.covers(at, EnvDressing.CAMP_GAP_M) or UmbraCamp.covers(at, EnvDressing.CAMP_GAP_M) \
				or Fishing.covers_bench(at, EnvDressing.CAMP_GAP_M):
			continue
		var half: Vector2 = _env.half_sizes[piece.model] * EnvDressing.draw_scale(piece)
		add(grid, piece.model, at, half, [Terrain.cell_at(at)], piece.yaw)


func add(grid: Dictionary, key: String, at: Vector2, half: Vector2, cells: Array = [], turn: float = 0.0) -> Dictionary:
	if not kinds.has(key):
		return {}
	for cell: Vector2i in cells:
		if _reserved.has(cell):
			return {}
	if cells.is_empty():
		var footprint: Dictionary[Vector2i, bool] = {}
		SurfaceScatter._mark_box(footprint, at, half)
		cells = footprint.keys()
	var point: Dictionary = {"kind": kinds[key], "at": at, "half": half, "cells": cells, "turn": turn}
	# Index the whole box, even where it crosses a cell boundary.
	var span: Vector2 = half if turn == 0.0 else Vector2.ONE * half.length()
	for x: int in range(floori((at.x - span.x) / CELL), floori((at.x + span.x) / CELL) + 1):
		for z: int in range(floori((at.y - span.y) / CELL), floori((at.y + span.y) / CELL) + 1):
			grid.get_or_add(Vector2i(x, z), []).append(point)
	return point


func _standing(point: Dictionary) -> bool:
	if point.has("rock") and GameState.is_boulder_broken(point.rock):
		return false
	if point.kind == "poppy" and EnvScatter.season_for_day(day) == &"winter":
		return false
	for cell: Vector2i in point.cells:
		if GameState.dug.has(cell) or GameState.stone_pieces.has(cell) or _built.has(cell):
			return false
	return true


static func distance(point: Dictionary, at: Vector2) -> float:
	var offset: Vector2 = (at - point.at).rotated(point.turn)
	return (offset.abs() - point.half).maxf(0.0).length()


func nearest(at: Vector2, reach: float) -> Dictionary:
	var best: Dictionary = {}
	var best_m: float = reach
	var held_m: float = INF
	for x: int in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
		for z: int in range(floori((at.y - reach) / CELL), floori((at.y + reach) / CELL) + 1):
			for grid: Dictionary in [fixed, daily]:
				for point: Dictionary in grid.get(Vector2i(x, z), []):
					var gap: float = distance(point, at)
					if gap > reach or not _standing(point):
						continue
					if is_same(point, _current):
						held_m = gap
					if gap <= best_m:
						best = point
						best_m = gap
	if held_m > best_m + SWITCH_M:
		_current = best
	# Keep the inspected target in the contest. A second press shouldn't pick its neighbour.
	return {} if quiet(at) else _current


func quiet(at: Vector2) -> bool:
	for i: int in range(_quiet.size() - 1, -1, -1):
		var point: Dictionary = _quiet[i]
		if Time.get_ticks_msec() >= point.until or distance(point, at) >= AGAIN_M:
			_quiet.remove_at(i)
			point.erase("until")
	return _current.has("until")


func inspect(point: Dictionary, view: NpcView = null) -> String:
	point.until = Time.get_ticks_msec() + AGAIN_MS
	_quiet.append(point)
	var foot: Vector2 = ClaimCase.foot_of(GameState, GameState.local_player_id)
	return line_for(point.kind) + remark(view, foot)


func remark(view: NpcView, at: Vector2) -> String:
	_looks += 1
	if view == null or (_looks + farm_seed + day) % 4 != 0:
		return ""
	var hour: int = floori(GameClock.get_hour())
	var reach: float = 6.0
	var who: String = ""
	for id: String in view.shown_ids():
		var figure: NpcFigure = view.figure(id)
		if not remarks.has(id) or _spoken.get(id, -1) == hour or figure.is_queued_for_deletion():
			continue
		var pose: Dictionary = GameState.npc_pose(id)
		if pose.get("zone") != NpcRounds.FARM or pose.walking or figure.speed_mps > 0.0:
			continue
		var spot: Vector3 = figure.global_position
		var gap: float = at.distance_to(Vector2(spot.x, spot.z))
		if gap <= reach:
			who = id
			reach = gap
	if who == "":
		return ""
	var lines: Array = remarks[who]
	_spoken[who] = hour
	var pick: int = SurfaceScatter.cell_hash(farm_seed, day, hour, who.hash()) % lines.size()
	return "\n%s: %s" % [NpcRounds.display_name(who).to_upper(), lines[pick]]


func allowed(condition: String) -> bool:
	match condition:
		"night": return GameState.forage_night()
		"dawn": return Forage.dew_morning() >= 0 and not GameState.forage_night()
		"storm": return Weather.storm_on(farm_seed, day)
		"clear": return not Weather.storm_on(farm_seed, day)
	return condition == ""


## A skipped line keeps its place. A line we read goes to the back of the queue.
func line_for(kind: String) -> String:
	var row: Dictionary = words[kind]
	if not _order.has(kind):
		var lines: Array = row.lines
		var first: int = SurfaceScatter.cell_hash(farm_seed, day, kind.hash(), 766) % lines.size()
		_order[kind] = lines.slice(first) + lines.slice(0, first)
	var queue: Array = _order[kind]
	for i: int in queue.size():
		var line: Dictionary = queue[i]
		if allowed(line.get("when", "")):
			queue.remove_at(i)
			queue.append(line)
			return "%s: %s" % [row.name, line.text]
	return ""


## Only install the table once all the names, lines and voices are usable.
func read_words(path: String) -> void:
	words = {}
	kinds.clear()
	remarks = {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	var json: JSON = JSON.new()
	if file == null or json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return
	var rows: Variant = json.data.get("kinds")
	if not rows is Dictionary or rows.is_empty():
		return
	var names: Dictionary[String, String] = {}
	for kind: Variant in rows:
		var row: Variant = rows[kind]
		if not row is Dictionary or not row.get("name") is String or not row.get("keys") is Array \
				or not row.get("lines") is Array or row.lines.size() < 3:
			return
		if row.name.strip_edges().is_empty() or "[" in row.name or row["keys"].is_empty():
			return
		var always: int = 0
		for line: Variant in row.lines:
			if not line is Dictionary or not line.get("text") is String or line.text.strip_edges().is_empty() \
					or "[" in line.text or line.get("type") not in ["fact", "hint", "banter"] \
					or line.get("when", "") not in ["", "night", "dawn", "storm", "clear"]:
				return
			if not line.has("when"):
				always += 1
		if always < 2:
			return
		for key: Variant in row["keys"]:
			if not key is String or key.is_empty() or names.has(key):
				return
			names[key] = kind
	var voices: Variant = json.data.get("remarks")
	if not voices is Dictionary or not voices.has_all(["bram", "lin", "kestrel"]):
		return
	for lines: Variant in voices.values():
		if not lines is Array or lines.size() < 5:
			return
		for text: Variant in lines:
			if not text is String or "[" in text or text.strip_edges().is_empty():
				return
	remarks = voices
	kinds = names
	words = rows
