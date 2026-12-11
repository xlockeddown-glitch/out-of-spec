extends RefCounted
## Slice 287: zone readability. Station labels on the Phobos deck show only when the walker is
## near, hub labels face the camera, and the colours that make the dark zones readable keep a
## minimum contrast where they are defined in code. Thresholds are [PLACEHOLDER].


static func _lum(c: Color) -> float:
	return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b


static func _ratio(a: Color, b: Color) -> float:
	var hi: float = maxf(_lum(a), _lum(b)) + 0.05
	var lo: float = minf(_lum(a), _lum(b)) + 0.05
	return hi / lo


func test_station_label_distance_rule() -> String:
	var walker := Vector3(10.0, 0.0, 10.0)
	if not PhobosDeep.label_near(Vector3(10.0 + PhobosDeep.LABEL_SHOW_M - 0.5, 3.0, 10.0), walker):
		return "label inside the radius must show (height ignored)"
	if PhobosDeep.label_near(Vector3(10.0 + PhobosDeep.LABEL_SHOW_M + 0.5, 0.0, 10.0), walker):
		return "label outside the radius must hide"
	return ""


func test_hub_labels_face_the_camera() -> String:
	for script: GDScript in [PhobosHub, DeimosHub, BeltHub, BeltClaim]:
		var hub: Node = script.new()
		var label: Label3D = hub.call("_label", "X", Vector3.ZERO, 24, Color.WHITE)
		var ok: bool = label.billboard == BaseMaterial3D.BILLBOARD_ENABLED
		label.free()
		hub.free()
		if not ok:
			return "%s hub label is not a billboard" % script.resource_path
	return ""


func test_phobos_deck_walls_are_lighter_and_edged() -> String:
	if _ratio(MoonLook.PHOBOS_DECK_WALL, MoonLook.TUNNEL_SKY) < 2.0:
		return "walls vanish against the background"
	if _ratio(MoonLook.PHOBOS_DECK_EDGE, MoonLook.PHOBOS_DECK_WALL) < 2.0:
		return "wall top edge does not stand out from the wall face"
	return ""


func test_belt_claim_rock_reads_against_sky() -> String:
	if _ratio(BeltClaim.CLAIM_ROCK, BeltHub.DECK_SKY) < 5.0:
		return "claim rock too close to sky"
	if BeltClaim.CLAIM_ROCK.v <= BeltHub.DECK_ROCK.v:
		return "claim rock must be lighter than the hub rock"
	return ""


func test_aquifer_floor_wall_pool_contrast() -> String:
	if _ratio(AquiferLook.FLOOR_SLICK, AquiferLook.WET_ROCK_DARK) < 1.6:
		return "floor does not separate from wall"
	if _ratio(AquiferLook.POOL_SHORE, AquiferLook.WATER_DEEP) < 3.0:
		return "pool shore band does not separate from deep water"
	if _ratio(AquiferLook.FLOOR_SLICK, AquiferLook.WATER_DEEP) < 1.4:
		return "deep pool blends into the floor"
	if _ratio(AquiferLook.POOL_LABEL, AquiferLook.WATER_DEEP) < 4.0:
		return "pool label unreadable on the water"
	return ""
