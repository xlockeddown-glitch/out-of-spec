extends RefCounted
## Slice 390: the Polar caps signpost no longer hides behind the pump house or the water plant,
## and no other sign moved, neither its spot in the game nor the spot where it is drawn.

const POLAR := &"polar_caps"
## Where the other signs stood before slice 390 (their x, z), so a stray move shows. The Badlands sign has
## since moved past the drive to Bram's bay.
const OTHERS: Dictionary[StringName, Vector2] = {
	&"lab_quarter": Vector2(-17.6, 2.5), &"badlands": Vector2(36.16, -2.12), &"basalt_ridge": Vector2(34.0, -5.0),
	&"landing_field": Vector2(13.0, 19.6), &"flooded_aquifer": Vector2(-42.37816, -4.467742),
	&"valles_marineris": Vector2(42.39945, 5.78307), &"olympus_caves": Vector2(6.707108, 39.77818),
	&"colony_mine": Vector2(19.56925, -23.63385), &"frost_flats": Vector2(8.809269, -23.161926),
	&"ice_caves": Vector2(-0.77262974, -46.88992),
}
## A sign drawn beside its spot, not on it: the walk to the south road crosses the Olympus sign's own spot.
const DRAWN: Dictionary[StringName, Vector2] = {&"olympus_caves": Vector2(5.783228, 40.16086)}
## Where each built sign's foot is: its spot, and the height of the ground there.
const FEET: Dictionary[StringName, Vector3] = {
	&"lab_quarter": Vector3(-17.6, 0.0, 2.5), &"badlands": Vector3(36.16, -0.0156, -2.12), &"basalt_ridge": Vector3(34.0, -0.0039, -5.0),
	&"landing_field": Vector3(13.0, 0.0, 19.6), &"flooded_aquifer": Vector3(-42.3782, -0.049, -4.4677),
	&"valles_marineris": Vector3(42.3994, 0.1704, 5.7831), &"olympus_caves": Vector3(5.7832, 0.0374, 40.1609),
	&"colony_mine": Vector3(19.5693, 0.0, -23.6339), &"frost_flats": Vector3(8.8093, 0.0, -23.1619),
	&"ice_caves": Vector3(-0.7726, -0.312, -46.8899), &"polar_caps": Vector3(-45.2033, -0.2005, -0.5224),
}


func _entry(id: StringName) -> Dictionary:
	for entry: Dictionary in ExitSignposts.signs():
		if entry["id"] == id:
			return entry
	return {}


func _spot_problem(at: Vector2, called: String) -> String:
	if RiverPumpSite.sign_blocked(at):
		return "the Polar caps sign stands in the pump station's margin at %s (%s)" % [at, called]
	if RiverPumpSite.covers(at, 1.0):
		return "the Polar caps sign touches the station or the plant pad at %s (%s)" % [at, called]
	if WestRiver.shore_m(at) < WestRiver.PROPS_M:
		return "the Polar caps sign stands in the river margin at %s (%s)" % [at, called]
	# It is still the sign you meet on the way out: on the near bank, before the bridge.
	if at.x < WestRiver.bridge_at().x:
		return "the Polar caps sign is across the river at %s (%s)" % [at, called]
	return ""


func test_polar_caps_sign_is_out_from_behind_the_pump_house() -> String:
	var polar: Dictionary = _entry(POLAR)
	if polar.is_empty():
		return "no Polar caps sign"
	for spot: Array in [[polar["at"], "its spot"], [DrawnPosts.exit_sign(polar), "drawn"]]:
		var problem: String = _spot_problem(spot[0], spot[1])
		if problem != "":
			return problem
	var direction: Vector2 = polar["direction"]
	if direction.distance_to(Vector2(-0.776114, 0.630593)) > 0.001:
		return "the Polar caps sign no longer points along its road"
	for id: StringName in OTHERS:
		var other: Dictionary = _entry(id)
		if other.is_empty():
			return "the %s sign is gone" % id
		if (other["at"] as Vector2).distance_to(OTHERS[id]) > 0.01:
			return "the %s sign moved to %s" % [id, other["at"]]
		if DrawnPosts.exit_sign(other).distance_to(DRAWN.get(id, OTHERS[id])) > 0.01:
			return "the %s sign is drawn at %s" % [id, DrawnPosts.exit_sign(other)]
	return ""


## Every sign as it is built: its foot on the ground, its board and its name well over it.
func test_every_built_sign_stands_on_the_ground() -> String:
	var signs := ExitSignposts.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(signs)
	signs.build({})
	var problem: String = _built_problem(signs)
	signs.free()
	return problem


func _built_problem(signs: ExitSignposts) -> String:
	var found: int = 0
	for post: Node in signs.get_children():
		found += int(String(post.name).begins_with("Sign_"))
	if found != FEET.size():
		return "%d signs are built, not %d" % [found, FEET.size()]
	for id: StringName in FEET:
		var post := signs.get_node_or_null("Sign_%s" % id) as Node3D
		if post == null:
			return "the %s sign isn't built" % id
		if post.global_position.distance_to(FEET[id]) > 0.002:
			return "the %s sign's foot is at %s, not at %s" % [id, post.global_position, FEET[id]]
		var ground_m: float = CuteNearLook._ground_m(Vector2(FEET[id].x, FEET[id].z))
		if absf(post.global_position.y - ground_m) > 0.01:
			return "the %s sign's foot is %.2f m off the drawn ground" % [id, post.global_position.y - ground_m]
		var board := post.get_node_or_null("Board") as MeshInstance3D
		var title := post.get_node_or_null("Billboard") as Label3D
		if board == null or title == null or not board.is_visible_in_tree() or not title.is_visible_in_tree():
			return "the %s sign has no board or no name" % id
		var box: AABB = board.global_transform * board.mesh.get_aabb()
		if box.position.y - ground_m < 0.95 or absf(title.global_position.y - ground_m - 2.4) > 0.01:
			return "the %s sign is buried: its board starts %.2f m up, its name is %.2f m up" % [id, box.position.y - ground_m, title.global_position.y - ground_m]
	return ""
