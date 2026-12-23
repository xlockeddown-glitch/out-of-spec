extends RefCounted
## The moons' and the belt's props in the cute look (slice 495): each one mesh built in code, shared by every
## hub that stands one, with no collision of its own, and the classic look untouched.

const Look: GDScript = preload("res://tests/helpers/look.gd")
## Where each hub puts its new props (names are the look nodes MoonProps adds).
const PLACES: Dictionary = {
	"res://scenes/phobos_hub.tscn": ["StationLook", "DeskLook", "HatchLook", "ConsoleDesk/ConsoleLook", "UtilityProps/CrateLook"],
	"res://scenes/deimos_hub.tscn": ["HabLook", "PodLook", "LoneChair", "DeepHatchLook", "ConsoleDesk/ConsoleLook", "UtilityProps/CrateLook"],
	"res://scenes/belt_hub.tscn": ["HabLook", "ShopLook", "GateLook", "CanLook", "BenchLook", "ConsoleDesk/ConsoleLook"],
}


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
	return Look.with_look(true, func() -> String:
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
	return Look.with_look(true, func() -> String:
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
	return Look.with_look(true, func() -> String:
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


func test_the_classic_look_has_none_of_it() -> String:
	return Look.with_look(false, func() -> String:
		var problem: String = ""
		for path: String in PLACES:
			var hub: PhobosHub = _open(path)
			for node_path: String in PLACES[path]:
				if hub.get_node_or_null(node_path) != null:
					problem = "%s: %s shows in the classic look." % [path, node_path]
			if not (hub.get_node("ConsoleDesk/Desk") as MeshInstance3D).visible:
				problem = "%s: the classic console is hidden." % path
			_drop(hub)
		return problem) as String


func test_a_prop_is_built_the_same_twice_and_stays_light() -> String:
	var problem: String = ""
	var builders: Dictionary = {
		"station": MoonProps.station, "desk": MoonProps.phobos_desk, "pod": MoonProps.pod, "chair": MoonProps.lone_chair,
		"deimos_hab": MoonProps.deimos_hab, "belt_hab": MoonProps.belt_hab, "shop": MoonProps.belt_shop,
		"gate": MoonProps.claim_gate, "can": MoonProps.belt_can, "bench": MoonProps.belt_bench,
	}
	for key: String in builders:
		var first: Mesh = (builders[key] as Callable).call()
		var tris: int = MoonKit.triangles(first)
		MoonProps._built.clear()
		var second: Mesh = (builders[key] as Callable).call()
		if MoonKit.triangles(second) != tris:
			problem = "%s is not built the same twice." % key
		elif tris <= 0 or tris > 20000:
			problem = "%s has %d triangles." % [key, tris]
		elif first.get_surface_count() > 4:
			problem = "%s has %d surfaces." % [key, first.get_surface_count()]
	return problem
