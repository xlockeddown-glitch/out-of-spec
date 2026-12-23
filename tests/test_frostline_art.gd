extends RefCounted
## Frostline Base's own props (slice 500): in the right hub only, over the same solids, clear of signs and of every way to walk,
## with goods that differ to the eye and stand where they are clicked.

const Look: GDScript = preload("res://tests/helpers/look.gd")
const FROSTLINE: String = "res://scenes/moon_hub.tscn"
const OTHERS: Array[String] = [
	"res://scenes/phobos_hub.tscn", "res://scenes/deimos_hub.tscn", "res://scenes/belt_hub.tscn", "res://scenes/hullabaloo_hub.tscn", "res://scenes/own_moon_hub.tscn",
]
const NODES: Array[String] = ["IceShopLook", "IceHatchLook", "ShelterLook", "BoardLook"]
## A sign's painted line needs this much clear air under its middle.
const SIGN_CLEAR_M: float = 0.2
## Two goods look different when the mean of their paint is this far apart.
const COLOUR_APART: float = 0.12


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _open(path: String) -> PhobosHub:
	var hub := (load(path) as PackedScene).instantiate() as PhobosHub
	_root().add_child(hub)
	return hub


func _drop(node: Node) -> void:
	_root().remove_child(node)
	node.free()


## Every drawn corner of a look node in the hub's frame, with its paint. Leaves out corners no triangle uses.
func _corners(hub: Node3D, node_name: String) -> Array:
	var out: Array = []
	var node := hub.get_node(node_name) as MeshInstance3D
	for surface: int in range(node.mesh.get_surface_count()):
		var arrays: Array = node.mesh.surface_get_arrays(surface)
		# A lit surface has no paint of its own: it counts as the warm light it gives.
		var paint: Variant = arrays[Mesh.ARRAY_COLOR]
		var seen: Dictionary = {}
		for index: int in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			if not seen.has(index):
				seen[index] = true
				out.append([node.transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)[index], (paint as PackedColorArray)[index] if paint != null else FrostlineProps.WARM])
	return out


func test_only_frostline_gets_its_props() -> String:
	return Look.with_look(true, func() -> String:
		var problem: String = ""
		var own: Array[Mesh] = [FrostlineProps.shop(), FrostlineProps.hatch(), FrostlineProps.shelter(), FrostlineProps.board()]
		for kind: int in range(FrostlineProps.ROCK_KINDS):
			own.append(FrostlineProps.rock(kind))
		for path: String in OTHERS:
			var hub: PhobosHub = _open(path)
			for node: Node in hub.find_children("*", "MeshInstance3D", true, false):
				if own.has((node as MeshInstance3D).mesh):
					problem = "%s has Frostline's %s." % [path, node.name]
			_drop(hub)
		var home: PhobosHub = _open(FROSTLINE)
		for node_name: String in NODES:
			if home.get_node_or_null(node_name) == null:
				problem = "Frostline has no %s." % node_name
		_drop(home)
		return problem) as String


func test_the_goods_stand_where_they_are_clicked_and_differ() -> String:
	return Look.with_look(true, func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open(FROSTLINE)
		var corners: Array = _corners(hub, "IceShopLook")
		var paints: Array[Color] = []
		for child: Node in hub.get_children():
			if not String(child.name).begins_with("Shop_"):
				continue
			var spot: Vector3 = (child as Node3D).position
			var sum := Color(0.0, 0.0, 0.0, 0.0)
			var count: int = 0
			for corner: Array in corners:
				var off: Vector3 = (corner[0] as Vector3) - spot
				# From just over the mat up, inside the click area's 0.6 m each way, short of the snowman and the lamp.
				if off.y > -0.19 and absf(off.x) < 0.42 and off.z > -0.3 and off.z < 0.6:
					sum += corner[1] as Color
					count += 1
			if count < 100:
				problem = "nothing stands where %s is clicked." % child.name
			else:
				paints.append(sum / float(count))
		if problem == "" and paints.size() != 3:
			problem = "%d goods, not three." % paints.size()
		for i: int in range(paints.size()):
			for j: int in range(i):
				var apart: float = Vector3(paints[i].r - paints[j].r, paints[i].g - paints[j].g, paints[i].b - paints[j].b).length()
				if apart < COLOUR_APART:
					problem = "goods %d and %d look alike (%.2f apart)." % [j, i, apart]
		_drop(hub)
		return problem) as String


func test_no_sign_is_covered_and_no_way_is_blocked() -> String:
	return Look.with_look(true, func() -> String:
		var problem: String = ""
		var hub: PhobosHub = _open(FROSTLINE)
		for node_name: String in NODES:
			var at: Vector3 = (hub.get_node(node_name) as Node3D).position
			var corners: Array = _corners(hub, node_name)
			for child: Node in hub.get_children():
				var sign_label := child as Label3D
				if sign_label == null or Vector2(sign_label.position.x - at.x, sign_label.position.z - at.z).length() > 2.5:
					continue
				for corner: Array in corners:
					var off: Vector3 = (corner[0] as Vector3) - sign_label.position
					# In front of the sign, or level with it, at its own height.
					if off.y > -SIGN_CLEAR_M and off.z > -0.05 and absf(off.x) < 1.35:
						problem = "%s reaches into the sign %s." % [node_name, sign_label.text]
					# Nothing of the board's frame stands before its painted words.
					if node_name == "BoardLook" and sign_label.position.y < 2.0 and off.z > -0.05 and absf(off.x) < 1.3 and off.y > -1.1:
						problem = "the board's frame covers its words."
			if node_name == "ShelterLook":
				for corner: Array in corners:
					var inside: Vector3 = (corner[0] as Vector3) - at
					if inside.y > MoonProps.STEP_M and inside.y < 1.9 and absf(inside.x) < 2.05 and inside.z > -1.65:
						problem = "something stands in the shelter's room or its way in, at %s." % inside
		_drop(hub)
		return problem) as String


## The same solids in the same places with either look, and each loose rock fills the box of the voxel rock it stands in for.
func test_solids_and_rock_sizes_match_the_classic_look() -> String:
	var classic: Array = Look.with_look(false, _solids_and_rocks) as Array
	var cute: Array = Look.with_look(true, _solids_and_rocks) as Array
	for key: String in (classic[0] as Dictionary):
		if (cute[0] as Dictionary).get(key) != (classic[0] as Dictionary)[key]:
			return "the solid %s changed." % key
	if classic[2] != 0 or cute[2] != _rock_count(cute):
		return "%d of %d rocks are ice rocks in the cute look, %d in the plain one." % [cute[2], _rock_count(cute), classic[2]]
	if cute[3] != "":
		return "%s brings a solid of its own." % cute[3]
	var before: Array = classic[1]
	var after: Array = cute[1]
	if before.size() < 5 or before.size() != after.size():
		return "%d rocks before, %d after." % [before.size(), after.size()]
	for i: int in range(before.size()):
		var old: AABB = before[i]
		var now: AABB = after[i]
		if now.get_center().distance_to(old.get_center()) > old.size.length() * 0.15 or now.size.length() > old.size.length() * 1.2 or now.size.length() < old.size.length() * 0.7:
			return "rock %d is %s where the old one was %s." % [i, now, old]
	return ""


func _rock_count(found: Array) -> int:
	return (found[1] as Array).size()


## The solids, the boxes of the rocks, how many of them are ice rocks, and the first new prop that has a solid in it.
func _solids_and_rocks() -> Array:
	var hub: PhobosHub = _open(FROSTLINE)
	var solids: Dictionary = {}
	for old_name: String in ["ShopCounter", "DepthHatch", "ShelterBack", "ShelterWest", "ShelterEast"]:
		for holder: Node in hub.get_node(old_name).find_children("*", "CollisionShape3D", true, false):
			solids[old_name] = [(holder as Node3D).global_transform, ((holder as CollisionShape3D).shape as BoxShape3D).size]
	var ice: Array[Mesh] = []
	for kind: int in range(FrostlineProps.ROCK_KINDS):
		ice.append(FrostlineProps.rock(kind))
	var icy: int = 0
	var rocks: Array[AABB] = []
	for child: Node in hub.get_node("DeckDressing").get_children():
		if String(child.name).begins_with("DeckRock"):
			var piece := child as MeshInstance3D
			if piece == null:
				piece = child.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			rocks.append(piece.global_transform * piece.mesh.get_aabb())
			icy += int(ice.has(piece.mesh))
	var solid_look: String = ""
	for look_name: String in ["IceShopLook", "IceHatchLook", "ShelterLook", "BoardLook"]:
		var look: Node = hub.find_child(look_name, true, false)
		if look != null and not look.find_children("*", "CollisionObject3D", true, false).is_empty():
			solid_look = look_name
	_drop(hub)
	return [solids, rocks, icy, solid_look]
