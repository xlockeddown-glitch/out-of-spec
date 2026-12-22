class_name Inspectable
extends Clickable
## A placed prop the player can inspect (Ryan, 2026-11-22: "Inspect on click").
## Hover shows the prop's name; a click emits `inspected` with its name and
## description from data/props.json. Needs a CollisionShape3D child, like any
## Clickable. Scene roots connect `inspected` to their log or toast.

signal inspected(text: String)

const GROUP: StringName = &"inspectable"

## Key in data/props.json.
@export var prop_id: String = ""
## How far a wide prop reaches from its middle, m: on foot, that much further off is still beside it.
var reach_m: float = 0.0
## Where it is a box, not a round prop: half its width and depth, m (x, z). Reach is then measured to the box.
var half_m: Vector2 = Vector2.ZERO


## How far (x, z) `from` is from this prop, m: to its middle, less reach_m; or to its box edge if it has one.
func away_from(from: Vector2) -> float:
	var at := Vector2(global_position.x, global_position.z)
	if half_m != Vector2.ZERO:
		var out := Vector2(maxf(absf(from.x - at.x) - half_m.x, 0.0), maxf(absf(from.y - at.y) - half_m.y, 0.0))
		return out.length()
	return maxf(from.distance_to(at) - reach_m, 0.0)


func _ready() -> void:
	add_to_group(GROUP)
	hint = display_name(prop_id)
	clicked.connect(func() -> void: inspected.emit(inspect_text(prop_id)))


static func display_name(id: String) -> String:
	return str(DataManager.get_value(&"props", id + "/display_name", id))


## "Name: description", or just the name when the prop has no description.
static func inspect_text(id: String) -> String:
	var description: String = str(DataManager.get_value(&"props", id + "/description", ""))
	var title: String = display_name(id)
	return title if description.is_empty() else "%s: %s" % [title, description]
