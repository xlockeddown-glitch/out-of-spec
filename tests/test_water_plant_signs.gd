extends RefCounted
## Slice 390: the Polar caps signpost no longer hides behind the pump house or the water plant,
## in either look, and no other sign moved (classic spot or cute drawn spot).

const Look := preload("res://tests/helpers/look.gd")
const POLAR := &"polar_caps"
## Where the other signs stood before slice 390 (their x, z), so a stray move shows. Before this
## slice the cute look drew each of them at this same spot too (checked against the slice-389 scripts).
const OTHERS: Dictionary[StringName, Vector2] = {
	&"lab_quarter": Vector2(-17.6, 2.5), &"badlands": Vector2(24.56, -0.92), &"basalt_ridge": Vector2(34.0, -5.0),
	&"landing_field": Vector2(13.0, 19.6), &"flooded_aquifer": Vector2(-42.37816, -4.467742),
	&"valles_marineris": Vector2(42.39945, 5.78307), &"olympus_caves": Vector2(6.707108, 39.77818),
	&"colony_mine": Vector2(19.56925, -23.63385), &"frost_flats": Vector2(8.809269, -23.161926),
	&"ice_caves": Vector2(-0.77262974, -46.88992),
}


func _entry(id: StringName) -> Dictionary:
	for entry: Dictionary in ExitSignposts.signs():
		if entry["id"] == id:
			return entry
	return {}


func _check_look(cute: bool) -> String:
	var polar: Dictionary = _entry(POLAR)
	if polar.is_empty():
		return "no Polar caps sign"
	var at: Vector2 = DrawnPosts.exit_sign(polar) if cute else polar["at"]
	if RiverPumpSite.sign_blocked(at):
		return "the Polar caps sign stands in the pump station's margin at %s (cute %s)" % [at, cute]
	if RiverPumpSite.covers(at, 1.0):
		return "the Polar caps sign touches the station or the plant pad at %s" % [at]
	if WestRiver.shore_m(at) < WestRiver.PROPS_M:
		return "the Polar caps sign stands in the river margin at %s" % [at]
	# It is still the sign you meet on the way out: on the near bank, before the bridge.
	if at.x < WestRiver.bridge_at().x:
		return "the Polar caps sign is across the river at %s" % [at]
	var direction: Vector2 = polar["direction"]
	if direction.distance_to(Vector2(-0.776114, 0.630593)) > 0.001:
		return "the Polar caps sign no longer points along its road"
	for id: StringName in OTHERS:
		var other: Dictionary = _entry(id)
		if other.is_empty():
			return "the %s sign is gone" % id
		if (other["at"] as Vector2).distance_to(OTHERS[id]) > 0.01:
			return "the %s sign moved to %s" % [id, other["at"]]
		if cute and DrawnPosts.exit_sign(other).distance_to(OTHERS[id]) > 0.01:
			return "the cute look draws the %s sign at %s" % [id, DrawnPosts.exit_sign(other)]
	return ""


func test_polar_caps_sign_is_out_from_behind_the_pump_house_in_both_looks() -> String:
	for cute: bool in [true, false]:
		var problem: String = str(Look.with_look(cute, func() -> String: return _check_look(cute)))
		if problem != "":
			return problem
	return ""
