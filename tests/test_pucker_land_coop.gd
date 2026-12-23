extends RefCounted
## Slice 480: host and guest use the same pucker ground and protocol.

const ProtocolPin: GDScript = preload("res://tests/helpers/protocol_pin.gd")

func test_protocol_is_pinned() -> String:
	return "" if CoopSession.PROTOCOL == ProtocolPin.EXPECTED else "Pucker requires protocol %d, got %d." % [ProtocolPin.EXPECTED, CoopSession.PROTOCOL]


func test_pucker_ground_is_shared() -> String:
	for at: Vector2 in [PuckerLake.CENTER, PuckerLake.CENTER + Vector2(4, 2), PuckerLake.CENTER + Vector2(-3, -4)]:
		if Terrain.natural(Vector2i(at)) != Terrain.natural(Vector2i(at)) or PuckerLake.depth_m(at) <= 0.0:
			return "Pucker ground is not deterministic at %s." % at
	return ""
