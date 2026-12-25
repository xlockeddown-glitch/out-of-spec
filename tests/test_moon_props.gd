extends RefCounted
## The moons' and the belt's props (slice 495): each one mesh built in code, shared by every
## hub that stands one, with no collision of its own, over old pieces that stay for their names and solids but are not seen.

const Look: GDScript = preload("res://tests/helpers/look.gd")
## Where each hub puts its new props (names are the look nodes MoonProps adds).
const PLACES: Dictionary = {
	"res://scenes/phobos_hub.tscn": ["StationLook", "DeskLook", "HatchLook", "ConsoleDesk/ConsoleLook", "UtilityProps/CrateLook", "UtilityProps/CrateStackLook"],
	"res://scenes/deimos_hub.tscn": ["HabLook", "PodLook", "LoneChair", "DeepHatchLook", "CacheDress", "ConsoleDesk/ConsoleLook", "UtilityProps/CrateLook", "UtilityProps/CrateStackLook"],
	"res://scenes/belt_hub.tscn": ["HabLook", "ShopLook", "GateLook", "CanLook", "BenchLook", "ConsoleDesk/ConsoleLook"],
	"res://scenes/moon_hub.tscn": ["IceShopLook", "IceHatchLook", "ShelterLook", "BoardLook", "CanLook", "BenchLook", "ConsoleDesk/ConsoleLook"],
}
## What each hub is called in MoonProps.PIECES, and which scene builds it.
const HUBS: Dictionary = {
	&"phobos": "res://scenes/phobos_hub.tscn", &"deimos": "res://scenes/deimos_hub.tscn", &"belt": "res://scenes/belt_hub.tscn",
	&"hullabaloo": "res://scenes/hullabaloo_hub.tscn", &"frostline": "res://scenes/moon_hub.tscn", &"own_moon": "res://scenes/own_moon_hub.tscn",
}
## Which node says each piece of the table is there.
const PIECE_NODES: Dictionary = {
	&"console": "ConsoleDesk/ConsoleLook", &"station": "StationLook", &"desk": "DeskLook", &"hatch": "HatchLook|DeepHatchLook", &"crates": "UtilityProps/CrateLook",
	&"hab": "HabLook", &"pod": "PodLook", &"chair": "LoneChair", &"cache": "CacheDress", &"shop": "ShopLook", &"gate": "GateLook",
	&"can": "CanLook", &"bench": "BenchLook",
	&"ice_shop": "IceShopLook", &"ice_hatch": "IceHatchLook", &"shelter": "ShelterLook", &"board": "BoardLook",
}
## The old things each look node stands in for, whose footprint it may reach past by MoonProps.MARGIN_M (scene -> look -> old nodes),
## and the little solids it brings along, which it may reach past by only a hair.
const OLD: Dictionary = {
	"res://scenes/phobos_hub.tscn": {
		"StationLook": [["Station"], []], "DeskLook": [["ResearchDesk"], []], "HatchLook": [["HatchPlate"], []],
		"ConsoleDesk/ConsoleLook": [["Desk"], []],
	},
	"res://scenes/deimos_hub.tscn": {
		"HabLook": [["HabSkirt", "HabBody"], []], "PodLook": [["PodShell"], []], "LoneChair": [["PodShell"], []],
		"DeepHatchLook": [["DeepHatchPlate"], []], "CacheDress": [["CrateA", "CrateB", "CrateC"], []], "ConsoleDesk/ConsoleLook": [["Desk"], []],
	},
	"res://scenes/belt_hub.tscn": {
		"HabLook": [["HabBody"], ["BarrelWestSolid", "BarrelEastSolid"]], "ShopLook": [["ShopCounter"], []], "GateLook": [["ClaimHatch"], []],
		"CanLook": [["CanPlinth"], []], "BenchLook": [["BalanceBench"], []], "ConsoleDesk/ConsoleLook": [["Desk"], []],
	},
	"res://scenes/moon_hub.tscn": {
		"IceShopLook": [["ShopCounter"], []], "IceHatchLook": [["DepthHatch"], []], "BoardLook": [["BoardPanel"], []],
		"ShelterLook": [["ShelterFloor", "ShelterBack", "ShelterWest", "ShelterEast", "ShelterLintel"], []],
		"CanLook": [["CanPlinth"], []], "BenchLook": [["BalanceBench"], []], "ConsoleDesk/ConsoleLook": [["Desk"], []],
	},
}
## The old pieces standing unseen on each deck, by name, and how many unnamed flat ones lie with them. A piece missing here is
## one that is seen; the cache's open lid comes and goes with the day, so it is left out.
const UNSEEN: Dictionary = {
	&"phobos": [["Crater", "DeckPlate", "HatchLid", "HatchPlate", "ResearchDesk", "ResearchScreen", "Station", "StationDome", "StationDoor"], 3],
	&"deimos": [["Crater", "DeckPlate", "DeepHatchCollar", "DeepHatchLid", "DeepHatchPlate", "Dust", "HabBody", "HabDish", "HabDoor", "HabPortA", "HabRoof", "HabSkirt",
		"PodGlass", "PodShell", "PodWarmth"], 5],
	&"belt": [["BalanceBench", "BalanceMass", "BalanceSpring", "CanBody", "CanPlinth", "CanWindow", "ClaimHatch", "DeckPlate", "DeckRock", "HabBody", "HabDish", "HabDoor",
		"HabMast", "HabRoof", "HabWindow", "RedTag", "RimEast", "RimNorth", "RimSouth", "RimWest", "ScaleHook", "ShopCounter", "Shop_anchor_line", "Shop_shielded_bag",
		"Shop_suit_clip"], 0],
	&"frostline": [["BalanceBench", "BalanceMass", "BalanceSpring", "BoardTrim", "CanBody", "CanPlinth", "CanWindow", "DeckPlate", "DeckRock", "DepthHatch", "RedTag",
		"RimEast", "RimNorth", "RimSouth", "RimWest", "ScaleHook", "ShelterBack", "ShelterEast", "ShelterFloor", "ShelterLintel", "ShelterWest", "ShopCounter",
		"Shop_heater", "Shop_ice_cleats", "Shop_shielded_bag"], 0],
}
## Where each hub's console desk stands (its middle), and the one box that stops the walker there.
const CONSOLE_AT: Dictionary = {
	&"phobos": Vector3(-6.0, 0.5, 3.0), &"deimos": Vector3(-6.0, 0.5, 3.0), &"belt": Vector3(-6.0, 0.5, 3.0), &"frostline": Vector3(-6.0, 0.5, 3.0),
	&"hullabaloo": Vector3(16.829, 0.500, -12.021), &"own_moon": Vector3(-10.400, 3.743, 5.600),
}
const CONSOLE_SIZE := Vector3(1.4, 1.0, 0.7)
## The only solids the props bring along: hub -> name -> [middle, drum radius, drum height].
const EXTRA_SOLIDS: Dictionary = {
	&"belt": { "BarrelWestSolid": [Vector3(6.5, 0.475, -8.95), 0.42, 0.95], "BarrelEastSolid": [Vector3(13.5, 0.425, -8.9), 0.4, 0.85] },
}
## The chair stands beside the pod, clear of the path to it.
const CHAIR_AT := Vector3(17.16, 0.0, -2.0)
## The cache on Deimos: its middle, and the old crates and straps that stand in for a missing model file.
const CACHE_AT := Vector3(10.0, 0.0, -8.0)
const CACHE_OLD: Dictionary = {
	"CrateA": Vector3(9.3, 0.5, -8.0), "CrateB": Vector3(10.7, 0.45, -7.8), "CrateC": Vector3(10.65, 0.4, -8.85), "CacheDress": Vector3(10.0, 0.0, -8.0),
}
## The ship on the long-haul decks, and the gantry past its far side from where you land, so it hides none of it.
const SHIP_AT := Vector3(-14.0, 0.0, 1.0)
const GANTRY_AT := Vector3(-21.2, 2.0, 1.0)
const GANTRY_SIZE := Vector3(0.6, 4.0, 5.0)
## The ground, and how far above it a prop's lowest point may sit (the cache dressing wraps crates, so it starts higher).
const GROUND_SLACK_M: float = 0.06
const TALLEST_M: float = 8.0
## Two parts count as touching when their boxes come within this of each other (a hair, so a 1 cm gap fails).
const TOUCH_M: float = 0.002
## A door, window, glass or rim seen from the front must stand at least this proud of what it sits on.
const PROUD_M: float = 0.015
## The doors, windows, glass and rims meant to be seen from the front, each with what it sits on, by the part's middle (the prop's
## frame): [prop, in front (middle), behind (middle), the way the front faces].
const FACES: Array = [
	["station", Vector3(0.0, 1.95, 3.75), Vector3(0.0, 1.35, 3.69), Vector3(0, 0, 1)],
	["station", Vector3(0.0, 1.35, 3.69), Vector3(0.0, 1.5, 3.55), Vector3(0, 0, 1)],
	["belt_hab", Vector3(-1.9, 1.5, 2.755), Vector3(-1.9, 1.05, 2.71), Vector3(0, 0, 1)],
	["belt_hab", Vector3(-1.9, 1.05, 2.71), Vector3(-1.9, 1.15, 2.6), Vector3(0, 0, 1)],
	["belt_hab", Vector3(1.0, 2.0, 2.68), Vector3(1.0, 2.0, 2.56), Vector3(0, 0, 1)],
	["belt_hab", Vector3(3.745, 1.6, -0.9), Vector3(3.72, 1.6, -0.9), Vector3(1, 0, 0)],
	["belt_hab", Vector3(3.72, 1.6, -0.9), Vector3(3.34, 1.5, 0.0), Vector3(1, 0, 0)],
]


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(path: String) -> PhobosHub:
	var hub: PhobosHub = (load(path) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	return hub


func _drop(node: Node) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.free()


func test_the_cute_look_stands_each_prop_with_no_collision() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for path: String in PLACES:
			var hub: PhobosHub = _open(path)
			for node_path: String in PLACES[path]:
				var node := hub.get_node_or_null(node_path) as MeshInstance3D
				if node == null or node.mesh == null:
					problem = "%s: %s is missing." % [path, node_path]
				elif not node.find_children("*", "CollisionObject3D", true, false).is_empty():
					problem = "%s: %s has collision." % [path, node_path]
			_drop(hub)
		return problem) as String


func test_the_hubs_share_one_mesh_and_one_painted_material() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var first: PhobosHub = _open("res://scenes/phobos_hub.tscn")
		var second: PhobosHub = _open("res://scenes/phobos_hub.tscn")
		var a := first.get_node("StationLook") as MeshInstance3D
		var b := second.get_node("StationLook") as MeshInstance3D
		if a.mesh != b.mesh:
			problem = "two hubs each built their own station."
		elif a.mesh.surface_get_material(0) != MoonKit.paint():
			problem = "the station does not use the shared painted material."
		_drop(first)
		_drop(second)
		return problem) as String


func test_the_consoles_keep_their_solid_and_the_own_moon_keeps_its_console() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for path: String in PLACES:
			var hub: PhobosHub = _open(path)
			var desk := hub.get_node("ConsoleDesk/Desk") as MeshInstance3D
			if desk.visible or desk.find_children("*", "StaticBody3D", true, false).size() != 1:
				problem = "%s: the console's solid changed." % path
			_drop(hub)
		var own := OwnMoonHub.new()
		if own._prop_family() != &"":
			problem = "the own moon's console would change."
		own.free()
		return problem) as String


func test_the_old_pieces_stay_unseen_under_the_new_ones() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for hub_id: StringName in UNSEEN:
			var path: String = HUBS[hub_id]
			var hub: PhobosHub = _open(path)
			var hidden: Array[String] = []
			var unnamed: int = 0
			for child: Node in hub.get_children():
				if not child is Node3D or (child as Node3D).visible or child.name == &"CacheOpened":
					continue
				if not String(child.name).begins_with("@"):
					hidden.append(String(child.name))
				elif child is MeshInstance3D:
					unnamed += 1
			hidden.sort()
			var row: Array = UNSEEN[hub_id]
			if hidden != Array(row[0], TYPE_STRING, &"", null) or unnamed != int(row[1]):
				problem = "%s: unseen are %s and %d unnamed." % [hub_id, hidden, unnamed]
			# Every old piece a new one stands in for is still there, unseen but for the board's panel and the cache's crates.
			for look_name: String in (OLD[path] as Dictionary):
				for old_name: String in ((OLD[path] as Dictionary)[look_name] as Array)[0]:
					var old_node := hub.find_child(old_name, true, false) as Node3D
					if old_node == null:
						problem = "%s: the old %s is gone." % [hub_id, old_name]
					elif old_node.visible != (old_name == "BoardPanel" or old_name.begins_with("Crate")):
						problem = "%s: the old %s is %s." % [hub_id, old_name, "seen" if old_node.visible else "unseen"]
			_drop(hub)
		return problem) as String


## One console, one box: the old desk's. The own moon keeps the plain console, all of it seen; every other hub has the new one only.
func test_each_console_is_one_solid_and_only_the_own_moons_old_one_is_seen() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for hub_id: StringName in HUBS:
			var hub: PhobosHub = _open(HUBS[hub_id] as String)
			var plain: bool = hub_id == &"own_moon"
			var desk_at: Vector3 = CONSOLE_AT[hub_id]
			var pieces: int = 0
			for child: Node in hub.get_node("ConsoleDesk").get_children():
				if child is MeshInstance3D and child.name != &"ConsoleLook":
					pieces += 1
					if (child as MeshInstance3D).visible != plain:
						problem = "%s: the console's old %s is %s." % [hub_id, child.name, "unseen" if plain else "seen"]
			if pieces != 10:
				problem = "%s: the old console has %d pieces." % [hub_id, pieces]
			var look := hub.get_node_or_null("ConsoleDesk/ConsoleLook") as MeshInstance3D
			if (look == null) != plain or (look != null and not look.is_visible_in_tree()):
				problem = "%s: the new console is wrong." % hub_id
			var boxes: Array[CollisionShape3D] = []
			for body: Node in hub.find_children("*", "StaticBody3D", true, false):
				for holder: Node in body.find_children("*", "CollisionShape3D", true, false):
					var away: Vector3 = (holder as Node3D).global_position - desk_at
					if Vector2(away.x, away.z).length() < 1.5:
						boxes.append(holder as CollisionShape3D)
			if boxes.size() != 1:
				problem = "%s: %d solids stand at the console." % [hub_id, boxes.size()]
			elif boxes[0].global_position.distance_to(desk_at) > 0.002 or not (boxes[0].shape is BoxShape3D) or not (boxes[0].shape as BoxShape3D).size.is_equal_approx(CONSOLE_SIZE):
				problem = "%s: the console's solid changed." % hub_id
			_drop(hub)
		return problem) as String


## The barrels and the lone chair stand on one deck each, at their own spots; the chair's solid is the pod's, never one of its own.
func test_the_extra_solids_and_the_chair_stand_on_their_own_deck_only() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for hub_id: StringName in HUBS:
			var hub: PhobosHub = _open(HUBS[hub_id] as String)
			var wanted: Dictionary = EXTRA_SOLIDS.get(hub_id, {})
			for extra: String in ["BarrelWestSolid", "BarrelEastSolid", "LoneChairSolid"]:
				var body := hub.find_child(extra, true, false) as StaticBody3D
				if (body != null) != wanted.has(extra):
					problem = "%s: %s is %s." % [hub_id, extra, "missing" if body == null else "there"]
				elif body != null:
					var row: Array = wanted[extra]
					var holders: Array[Node] = body.find_children("*", "CollisionShape3D", true, false)
					var drum: CylinderShape3D = (holders[0] as CollisionShape3D).shape as CylinderShape3D if holders.size() == 1 else null
					if drum == null or not is_equal_approx(drum.radius, row[1]) or not is_equal_approx(drum.height, row[2]):
						problem = "%s: %s changed its shape." % [hub_id, extra]
					elif not (holders[0] as Node3D).global_position.is_equal_approx(row[0]):
						problem = "%s: %s moved to %s." % [hub_id, extra, (holders[0] as Node3D).global_position]
			var chair := hub.find_child("LoneChair", true, false) as Node3D
			if (chair != null) != (hub_id == &"deimos"):
				problem = "%s: the lone chair is %s." % [hub_id, "missing" if chair == null else "there"]
			elif chair != null and not chair.global_position.is_equal_approx(CHAIR_AT):
				problem = "%s: the lone chair moved to %s." % [hub_id, chair.global_position]
			_drop(hub)
		return problem) as String


func test_the_gantry_stands_past_the_ship_and_never_before_it() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for hub_id: StringName in [&"belt", &"frostline"]:
			var hub: BeltHub = _open(HUBS[hub_id] as String) as BeltHub
			var gantry := hub.get_node("DockGantry") as MeshInstance3D
			var solids: Array[Node] = gantry.find_children("*", "CollisionShape3D", true, false)
			if not hub.shuttle.global_position.is_equal_approx(SHIP_AT):
				problem = "%s: the ship moved to %s." % [hub_id, hub.shuttle.global_position]
			elif not gantry.global_position.is_equal_approx(GANTRY_AT):
				problem = "%s: the gantry moved to %s." % [hub_id, gantry.global_position]
			elif solids.size() != 1 or not (solids[0] as Node3D).global_position.is_equal_approx(GANTRY_AT) or not ((solids[0] as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(GANTRY_SIZE):
				problem = "%s: the gantry's solid changed." % hub_id
			# The old box is drawn no more: two posts and a header in its place.
			elif gantry.mesh != null or gantry.find_children("*", "MeshInstance3D", true, false).size() < 3:
				problem = "%s: the gantry is not the framed one." % hub_id
			var signs: int = 0
			for child: Node in hub.get_children():
				if child is Label3D and (child as Label3D).text == "DOCK":
					signs += 1
					if not (child as Label3D).position.is_equal_approx(GANTRY_AT + Vector3(0.0, 2.9, 0.0)):
						problem = "%s: the dock's sign moved to %s." % [hub_id, (child as Label3D).position]
			if signs != 1:
				problem = "%s: %d dock signs." % [hub_id, signs]
			_drop(hub)
		return problem) as String


## The cache is always seen as one thing: its model where the file is there, else the old crates with their straps, in the same place.
func test_the_cache_stands_with_or_without_its_model_file() -> String:
	var files: String = CaveProps.folder
	var problem: String = _cache_problem(true)
	if problem == "":
		CaveProps.folder = "res://no_such_folder/"
		CaveProps._read.clear()
		problem = _cache_problem(false)
	CaveProps.folder = files
	CaveProps._read.clear()
	return problem


func _cache_problem(has_file: bool) -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open("res://scenes/deimos_hub.tscn")
		var art := hub.get_node_or_null("CacheArt") as Node3D
		if (art != null) != has_file:
			problem = "the cache's model is %s." % ("missing" if has_file else "there with no file")
		elif has_file and (not art.position.is_equal_approx(CACHE_AT) or not _is_drawn(art.get_node("Body"))):
			problem = "the cache's model is not seen at its place."
		for old_name: String in CACHE_OLD:
			var old := hub.get_node_or_null(old_name) as Node3D
			if old == null or not old.position.is_equal_approx(CACHE_OLD[old_name]):
				problem = "the cache's %s is not at its place." % old_name
			elif _is_drawn(old) == has_file:
				problem = "the cache's %s is %s." % [old_name, "drawn through the model" if has_file else "not drawn, so nothing stands there"]
		_drop(hub)
		return problem) as String


func _is_drawn(node: Node) -> bool:
	var piece := node as MeshInstance3D
	return piece != null and piece.mesh != null and piece.is_visible_in_tree() and piece.layers != 0


## The pod's solid grows only by the chair's reach, to the east: the intended size, so any other widening fails.
func test_the_pod_solid_grows_only_as_far_as_the_chair() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open("res://scenes/deimos_hub.tscn")
		var box := _pod_box(hub)
		if box == null:
			problem = "the pod's solid is missing."
		elif not box.size.is_equal_approx(Vector3(POD_WIDTH_M + MoonProps.CHAIR_REACH_M, 1.6, POD_DEPTH_M)):
			problem = "the pod's solid is %s." % box.size
		else:
			var holder := _pod_holder(hub)
			if not is_equal_approx(holder.position.x, MoonProps.CHAIR_REACH_M * 0.5) or not is_zero_approx(holder.position.z):
				problem = "the pod's solid is moved to %s." % holder.position
		_drop(hub)
		return problem) as String


func test_a_prop_is_built_the_same_twice_and_stays_light() -> String:
	var problem: String = ""
	var crate_size := Vector3(1.0, 0.7, 0.8)
	var builders: Dictionary = {
		"station": MoonProps.station, "desk": MoonProps.phobos_desk, "pod": MoonProps.pod, "chair": MoonProps.lone_chair,
		"deimos_hab": MoonProps.deimos_hab, "belt_hab": MoonProps.belt_hab, "shop": MoonProps.belt_shop,
		"gate": MoonProps.claim_gate, "can": MoonProps.belt_can, "bench": MoonProps.belt_bench, "cache": MoonProps.cache_dress,
		"console phobos": MoonProps.console.bind(&"phobos"), "console deimos": MoonProps.console.bind(&"deimos"),
		"console belt": MoonProps.console.bind(&"belt"),
		"hatch phobos": MoonProps.hatch.bind(&"phobos"), "hatch deimos": MoonProps.hatch.bind(&"deimos"),
		"crate phobos": MoonProps.crate.bind(&"phobos", crate_size), "crate deimos": MoonProps.crate.bind(&"deimos", crate_size),
		"crate stack phobos": MoonProps.crate_stack.bind(&"phobos"), "crate stack deimos": MoonProps.crate_stack.bind(&"deimos"),
		"ice shop": FrostlineProps.shop, "ice hatch": FrostlineProps.hatch, "shelter": FrostlineProps.shelter, "ice board": FrostlineProps.board,
		"ice rock 0": FrostlineProps.rock.bind(0), "ice rock 1": FrostlineProps.rock.bind(1), "ice rock 2": FrostlineProps.rock.bind(2),
	}
	for key: String in builders:
		MoonProps._built.clear()
		MoonProps._part_boxes.clear()
		var first: Mesh = (builders[key] as Callable).call()
		var tris: int = MoonKit.triangles(first)
		MoonProps._built.clear()
		MoonProps._part_boxes.clear()
		var second: Mesh = (builders[key] as Callable).call()
		# A console has a lit screen, a lit strip and two lit lamps besides its painted surface.
		var surfaces: int = 5 if key.begins_with("console") else 4
		if MoonKit.triangles(second) != tris or not _same_arrays(first, second):
			problem = "%s is not built the same twice." % key
		elif tris <= 0 or tris > 20000:
			problem = "%s has %d triangles." % [key, tris]
		elif first.get_surface_count() > surfaces:
			problem = "%s has %d surfaces." % [key, first.get_surface_count()]
	return problem


func test_each_hub_gets_exactly_the_pieces_the_table_says() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for hub_id: StringName in HUBS:
			var hub: PhobosHub = _open(HUBS[hub_id] as String)
			if hub._prop_hub() != hub_id:
				problem = "%s names itself %s." % [HUBS[hub_id], hub._prop_hub()]
			for piece: StringName in PIECE_NODES:
				var there: bool = false
				for node_path: String in (PIECE_NODES[piece] as String).split("|"):
					there = there or hub.get_node_or_null(node_path) != null
				if there != MoonProps.gets(hub_id, piece):
					problem = "%s: %s is %s but the table says %s." % [hub_id, piece, "there" if there else "missing", "yes" if MoonProps.gets(hub_id, piece) else "no"]
			_drop(hub)
		return problem) as String


## Since slice 500 Frostline has a shop of its own: the old counter and goods are unseen, their solid and click areas unchanged.
func test_frostline_has_its_own_shop_and_keeps_its_sign() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open("res://scenes/moon_hub.tscn")
		var counter := hub.get_node_or_null("ShopCounter") as Node3D
		var stall := hub.get_node_or_null("IceShopLook") as MeshInstance3D
		if stall == null or not stall.is_visible_in_tree() or counter == null or counter.visible:
			problem = "Frostline's own shop does not stand in for the old counter."
		elif counter.find_children("*", "StaticBody3D", true, false).size() != 1:
			problem = "Frostline's shop counter lost its solid."
		var goods: int = 0
		for child: Node in hub.get_children():
			if String(child.name).begins_with("Shop_") and child is Node3D:
				goods += 1
				if (child as Node3D).visible:
					problem = "Frostline's old %s shows through its new goods." % child.name
		if goods != 3:
			problem = "Frostline has %d shop goods." % goods
		var sign_found: bool = false
		for child: Node in hub.get_children():
			var label := child as Label3D
			if label != null and counter != null and absf(label.position.x - counter.position.x) < 0.01 and absf(label.position.z - counter.position.z) < 0.01 and label.position.y > 1.0:
				sign_found = true
				if not is_equal_approx(label.position.y, 2.2):
					problem = "Frostline's shop sign moved to %.2f." % label.position.y
		if not sign_found:
			problem = "Frostline's shop sign is gone."
		for name: String in ["ShopLook", "HabLook", "GateLook"]:
			if hub.get_node_or_null(name) != null:
				problem = "Frostline got %s." % name
		_drop(hub)
		var own: PhobosHub = _open("res://scenes/own_moon_hub.tscn")
		if not (own.get_node("ConsoleDesk/Desk") as MeshInstance3D).visible or own.get_node_or_null("ConsoleDesk/ConsoleLook") != null:
			problem = "the own moon's console changed."
		_drop(own)
		return problem) as String


func test_the_belt_shop_sign_stands_over_the_awning() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open("res://scenes/belt_hub.tscn")
		var shop := hub.get_node("ShopLook") as MeshInstance3D
		var top: float = _vertices_in(shop, hub).y_max
		var found: bool = false
		for child: Node in hub.get_children():
			var label := child as Label3D
			if label != null and absf(label.position.x - shop.position.x) < 0.01 and label.position.y > shop.position.y + 1.5 and absf(label.position.z - shop.position.z) < 0.01:
				found = true
				if label.position.y < top + 0.4:
					problem = "the sign (%.2f) lies over the shop's top (%.2f)." % [label.position.y, top]
		if not found:
			problem = "the shop sign is gone."
		_drop(hub)
		return problem) as String


func test_every_new_prop_is_seen_grounded_in_place_and_not_oversized() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		for path: String in PLACES:
			var hub: PhobosHub = _open(path)
			for node_path: String in PLACES[path]:
				var node := hub.get_node_or_null(node_path) as MeshInstance3D
				if node == null:
					problem = "%s: %s is missing." % [path, node_path]
					continue
				var found: String = _stand_problem(hub, node, (OLD[path] as Dictionary).get(node_path, [[], []]) as Array)
				if found != "":
					problem = "%s: %s %s" % [path, node_path, found]
			for extra: String in ["BarrelWestSolid", "BarrelEastSolid"]:
				var extra_node: Node = hub.find_child(extra, true, false)
				if extra_node is StaticBody3D and ((extra_node as StaticBody3D).collision_layer != 1 or extra_node.find_children("*", "CollisionShape3D", false, false).size() != 1):
					problem = "%s: %s is not a plain solid." % [path, extra]

			_drop(hub)
		return problem) as String


func test_no_part_of_a_prop_floats_clear_of_the_rest() -> String:
	return Look.with_fresh_models(func() -> String:
		var problem: String = ""
		MoonProps._built.clear()
		MoonProps._part_boxes.clear()
		var supports: Array = []
		for path: String in PLACES:
			var hub: PhobosHub = _open(path)
			# The cache dressing is strapped to the three old cache crates, which are what holds it up.
			for crate_name: String in ["CrateA", "CrateB", "CrateC"]:
				var crate := hub.find_child(crate_name, true, false) as MeshInstance3D
				if crate != null and crate.mesh != null:
					var box: AABB = crate.mesh.get_aabb()
					supports.append(AABB(crate.global_position + box.position - Vector3(10.0, 0.0, -8.0), box.size))
			_drop(hub)
		var crate_size := Vector3(1.0, 0.7, 0.8)
		MoonProps.console(&"belt")
		MoonProps.crate(&"deimos", crate_size)
		if supports.size() != 3:
			problem = "the cache crates are not found."
		for key: String in MoonProps._part_boxes:
			var loose: int = _loose_parts(MoonProps._part_boxes[key] as Array, supports if key == "cache_dress" else [])
			if loose > 0:
				problem = "%s has %d part(s) floating clear of the rest:%s" % [key, loose, _loose_at]
		return problem) as String


## The check itself, shown against the old numbers: an east module, a barrel and an airlock door set out as they were before the fix
## reach past the old solids, and a part hung in the air is called loose. The fixed numbers pass the same checks.
func test_the_checks_fail_with_the_old_numbers() -> String:
	var problem: String = ""
	var hab_rect := Rect2(-3.5, -2.5, 7.0, 5.0)
	var station_rect := Rect2(-11.0, -3.5, 22.0, 7.0)
	var old_hab := MoonKit.new(Color.GRAY)
	old_hab.box(Vector3(3.55, 1.5, 0.0), Vector3(1.1, 2.3, 4.4), Color.GRAY, 0.22)
	old_hab.can(Vector3(3.5, 0.0, 3.1), 0.4, 0.85, Color.TEAL, 0.1, 12)
	var old_station := MoonKit.new(Color.GRAY)
	old_station.box(Vector3(0.0, 1.35, 3.85), Vector3(1.95, 2.5, 0.16), Color.GRAY, 0.24)
	old_station.rod(Vector3(-10.0, 0.95, 3.75), Vector3(-3.4, 0.95, 3.75), 0.13, Color.GRAY)
	var old_roof := MoonKit.new(Color.GRAY)
	old_roof.box(Vector3(0.0, 2.2, 0.0), Vector3(2.0, 4.4, 2.0), Color.GRAY, 0.1)
	old_roof.box(Vector3(0.0, 4.8, 0.0), Vector3(1.7, 0.55, 1.1), Color.GRAY, 0.14)
	var margin: float = MoonProps.MARGIN_M
	# The old valve ball and tool case, a hair clear of what holds them, and the old airlock, its door and glass behind the frame.
	var old_gap := MoonKit.new(Color.GRAY)
	old_gap.box(Vector3(0.0, 0.53, 0.0), Vector3(1.0, 1.06, 1.0), Color.GRAY, 0.05)
	old_gap.box(Vector3(0.0, 1.07 + 0.2, 0.0), Vector3(0.6, 0.4, 0.4), Color.GRAY, 0.05)
	var old_face := MoonKit.new(Color.GRAY)
	old_face.box(Vector3(0.0, 1.5, 3.6), Vector3(2.7, 3.0, 0.4), Color.GRAY, 0.2)
	old_face.box(Vector3(0.0, 1.35, 3.7), Vector3(1.95, 2.5, 0.16), Color.GRAY, 0.24)
	old_face.box(Vector3(0.0, 1.95, 3.76), Vector3(0.85, 0.52, 0.06), Color.GRAY, 0.15)
	var old_boxes: Array[AABB] = old_face.part_boxes()
	if _loose_parts(old_gap.part_boxes()) < 1:
		return "a case a centimetre over its counter passes the floating check."
	if _stands_proud(old_boxes[1], old_boxes[0], Vector3(0, 0, 1)) and _stands_proud(old_boxes[2], old_boxes[1], Vector3(0, 0, 1)):
		return "the old airlock (door and glass behind the frame) passes the front-face check."
	if _outside_count(old_hab.finish(), hab_rect, margin) < 1:
		problem = "the old belt hab (module, barrel) passes the footprint check."
	elif _outside_count(old_station.finish(), station_rect, margin) < 1:
		problem = "the old station (door, pipe) passes the footprint check."
	elif _loose_parts(old_roof.part_boxes()) < 1:
		problem = "a vent floating over the roof passes the floating check."
	return problem


# --- The checks ----------------------------------------------------------------------------------

const POD_WIDTH_M: float = 1.6
const POD_DEPTH_M: float = 2.6


func _pod_holder(hub: Node3D) -> CollisionShape3D:
	var shell := hub.get_node_or_null("PodShell") as Node3D
	if shell == null:
		return null
	for shape_node: Node in shell.find_children("*", "CollisionShape3D", true, false):
		return shape_node as CollisionShape3D
	return null


func _pod_box(hub: Node3D) -> BoxShape3D:
	var holder: CollisionShape3D = _pod_holder(hub)
	return null if holder == null else holder.shape as BoxShape3D


## True when two builds have the same vertices and colours on every surface.
func _same_arrays(a: Mesh, b: Mesh) -> bool:
	if a.get_surface_count() != b.get_surface_count():
		return false
	for surface: int in range(a.get_surface_count()):
		var x: Array = a.surface_get_arrays(surface)
		var y: Array = b.surface_get_arrays(surface)
		if x[Mesh.ARRAY_VERTEX] != y[Mesh.ARRAY_VERTEX] or x[Mesh.ARRAY_COLOR] != y[Mesh.ARRAY_COLOR]:
			return false
	return true


## True when `front` stands at least PROUD_M past `behind` along `way`.
func _stands_proud(front: AABB, behind: AABB, way: Vector3) -> bool:
	return front.end.dot(way) >= behind.end.dot(way) + PROUD_M


## The part whose middle is nearest `middle` (within 1 cm), or an empty box.
func _part_at(boxes: Array, middle: Vector3) -> AABB:
	var best := AABB()
	var best_gap: float = 0.011
	for box: AABB in boxes:
		var gap: float = (box.get_center() - middle).length()
		if gap < best_gap:
			best_gap = gap
			best = box
	return best


func test_doors_windows_glass_and_rims_stand_proud_of_what_they_sit_on() -> String:
	var problem: String = ""
	MoonProps._built.clear()
	MoonProps._part_boxes.clear()
	MoonProps.station()
	MoonProps.belt_hab()
	for row: Array in FACES:
		var boxes: Array = MoonProps._part_boxes[row[0]] as Array
		var front: AABB = _part_at(boxes, row[1] as Vector3)
		var behind: AABB = _part_at(boxes, row[2] as Vector3)
		if front.size == Vector3.ZERO or behind.size == Vector3.ZERO:
			problem = "%s: a part of the face table is not found at %s or %s." % [row[0], row[1], row[2]]
		elif not _stands_proud(front, behind, row[3] as Vector3):
			problem = "%s: the part at %s is behind or level with the one at %s." % [row[0], row[1], row[2]]
	return problem

## Where a look node's vertices lie in the hub's frame.
class _Hull extends RefCounted:
	var points := PackedVector3Array()
	var y_min: float = INF
	var y_max: float = -INF


func _vertices_in(node: MeshInstance3D, hub: Node3D) -> _Hull:
	var hull := _Hull.new()
	var to_hub: Transform3D = hub.global_transform.affine_inverse() * node.global_transform
	var mesh: Mesh = node.mesh
	for surface: int in range(mesh.get_surface_count()):
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			var point: Vector3 = to_hub * vertex
			hull.points.append(point)
			hull.y_min = minf(hull.y_min, point.y)
			hull.y_max = maxf(hull.y_max, point.y)
	return hull


## How many vertices above the walk-over height lie outside `rect` grown by `margin`.
func _outside_count(mesh: Mesh, rect: Rect2, margin: float) -> int:
	var count: int = 0
	var grown: Rect2 = rect.grow(margin)
	for surface: int in range(mesh.get_surface_count()):
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			if vertex.y > MoonProps.STEP_M and not grown.has_point(Vector2(vertex.x, vertex.z)):
				count += 1
	return count


## The ground footprint of an old node: its solid's box or drum if it has one, else its own mesh, in the hub's frame.
func _old_rects(hub: Node3D, node_name: String) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var node := hub.find_child(node_name, true, false) as Node3D
	if node == null:
		return rects
	var shapes: Array[Node] = node.find_children("*", "CollisionShape3D", true, false)
	if node is CollisionShape3D:
		shapes.append(node)
	for shape_node: Node in shapes:
		var holder := shape_node as CollisionShape3D
		rects.append(_rect_of(hub, holder.global_transform, holder.shape))
	if shapes.is_empty() and node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		rects.append(_rect_of(hub, node.global_transform, (node as MeshInstance3D).mesh))
	return rects


func _rect_of(hub: Node3D, xform: Transform3D, shape: Resource) -> Rect2:
	var middle := Vector3.ZERO
	var half := Vector3.ZERO
	if shape is BoxShape3D:
		half = (shape as BoxShape3D).size * 0.5
	elif shape is BoxMesh:
		half = (shape as BoxMesh).size * 0.5
	elif shape is CylinderShape3D:
		half = Vector3((shape as CylinderShape3D).radius, 0.0, (shape as CylinderShape3D).radius)
	elif shape is CylinderMesh:
		half = Vector3((shape as CylinderMesh).bottom_radius, 0.0, (shape as CylinderMesh).bottom_radius)
	elif shape is Mesh:
		# A softened box is a mesh of its own; its box is its footprint.
		var box: AABB = (shape as Mesh).get_aabb()
		middle = box.get_center()
		half = box.size * 0.5
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var to_hub: Transform3D = hub.global_transform.affine_inverse() * xform
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner: Vector3 = to_hub * (middle + Vector3(sx * half.x, 0.0, sz * half.z))
			low = low.min(Vector2(corner.x, corner.z))
			high = high.max(Vector2(corner.x, corner.z))
	return Rect2(low, high - low)


## What is wrong with a look node, or "": hidden, empty, floating, buried, reaching past the old solids (by the margin) or too tall.
func _stand_problem(hub: Node3D, node: MeshInstance3D, old: Array) -> String:
	if node.mesh == null or not node.is_visible_in_tree() or MoonKit.triangles(node.mesh) < 1:
		return "is hidden or empty."
	var hull: _Hull = _vertices_in(node, hub)
	var allowed: float = GROUND_SLACK_M if not String(node.name).begins_with("CacheDress") else 0.5
	if hull.y_min > allowed:
		return "floats %.2f m over the ground." % hull.y_min
	if hull.y_min < -0.03:
		return "is buried %.2f m." % -hull.y_min
	if hull.y_max - hull.y_min > TALLEST_M:
		return "is %.1f m tall." % (hull.y_max - hull.y_min)
	var old_names: Array = old[0]
	if old_names.is_empty():
		return ""
	var rects: Array[Rect2] = []
	for old_name: String in old_names:
		var found: Array[Rect2] = _old_rects(hub, old_name)
		if found.is_empty():
			return "has no old %s to measure against." % old_name
		for rect: Rect2 in found:
			rects.append(rect.grow(MoonProps.MARGIN_M))
	for solid_name: String in old[1]:
		var body := hub.get_node_or_null(solid_name) as StaticBody3D
		if body == null:
			return "is missing %s." % solid_name
		for shape_node: Node in body.find_children("*", "CollisionShape3D", false, false):
			var holder := shape_node as CollisionShape3D
			rects.append(_rect_of(hub, holder.global_transform, holder.shape).grow(0.05))
	var outside: int = 0
	var worst: float = 0.0
	var worst_at := Vector3.ZERO
	for point: Vector3 in hull.points:
		if point.y <= MoonProps.STEP_M:
			continue
		var inside: bool = false
		var nearest: float = INF
		for rect: Rect2 in rects:
			if rect.has_point(Vector2(point.x, point.z)):
				inside = true
				break
			var dx: float = maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0)
			var dz: float = maxf(maxf(rect.position.y - point.z, point.z - rect.end.y), 0.0)
			nearest = minf(nearest, Vector2(dx, dz).length())
		if not inside:
			outside += 1
			if nearest > worst:
				worst = nearest
				worst_at = point
	if outside > 0:
		return "has %d vertices past the old solid's footprint plus the margin (worst %.2f m, at %s)." % [outside, worst, worst_at]
	return ""


## How many part boxes touch neither the ground nor, through other parts, the rest.
var _loose_at: String = ""


func _loose_parts(boxes: Array, supports: Array = []) -> int:
	var count: int = boxes.size()
	var reached: Array[bool] = []
	reached.resize(count)
	var frontier: Array[int] = []
	for i: int in range(count):
		reached[i] = (boxes[i] as AABB).position.y <= 0.03
		for support: AABB in supports:
			reached[i] = reached[i] or support.grow(TOUCH_M).intersects(boxes[i] as AABB)
		if reached[i]:
			frontier.append(i)
	while not frontier.is_empty():
		var at: int = frontier.pop_back()
		for i: int in range(count):
			if not reached[i] and (boxes[at] as AABB).grow(TOUCH_M).intersects(boxes[i] as AABB):
				reached[i] = true
				frontier.append(i)
	var loose: int = 0
	_loose_at = ""
	for i: int in range(count):
		if not reached[i]:
			loose += 1
			_loose_at = "%s %s" % [_loose_at, boxes[i]]
	return loose
