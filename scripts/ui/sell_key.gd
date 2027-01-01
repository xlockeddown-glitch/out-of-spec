class_name SellKey
extends Button
## Slice 1071-D: the one big SELL button at the top of Bram's bay on the phone. It names what is in
## the bin and what Lin pays for the lot. It only draws and is pressed: main_farm sends the same
## command that the sell key always sent.

## How often the words are read again. The price follows Lin's mood, the seller's skills and the
## bin, and the seat and the device change without a signal of their own.
const READ_SECONDS: float = 0.25
## Kinds of goods named before the rest are only counted, so the button keeps its size.
const KINDS_NAMED: int = 3

var _wait: float = 0.0


func _ready() -> void:
	PressOnce.arm(self)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	focus_mode = Control.FOCUS_NONE
	add_theme_font_override(&"font", ScopeTheme.body_font())
	# The one lit key on the page while there is something to sell.
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var face := get_theme_stylebox(state).duplicate() as StyleBoxFlat
		if face != null:
			face.bg_color = ScopeTheme.TEAL.darkened(0.12) if state == &"pressed" else ScopeTheme.TEAL.lightened(0.25) if state == &"hover" else ScopeTheme.TEAL
			add_theme_stylebox_override(state, face)
	# The usual teal ring would not show on a teal key.
	var ring := get_theme_stylebox(&"focus").duplicate() as StyleBoxFlat
	if ring != null:
		ring.border_color = ScopeTheme.CARD_INK
		ring.set_border_width_all(4)
		ring.set_expand_margin_all(0.0)
		add_theme_stylebox_override(&"focus", ring)
	# Shut, it still has something to say, so its words stay easy to read.
	add_theme_color_override(&"font_disabled_color", ScopeTheme.CARD_INK_MUTED)
	GameState.crops_changed.connect(refresh)
	visibility_changed.connect(refresh)
	refresh()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and is_visible_in_tree():
		refresh()


func refresh() -> void:
	_wait = READ_SECONDS
	var problem: String = seat_problem()
	disabled = GameState.harvest_bin.is_empty() or problem != ""
	var now: String = words(problem)
	if text != now:
		text = now


## Why this player cannot sell from where they are, or "".
static func seat_problem() -> String:
	if CoopWalkers.is_riding(GameState.local_player_id):
		return CoopWalkers.RIDING_REFUSAL
	return "Get in the rover first." if CoopWalkers.on_foot() else ""


static func words(problem: String = "") -> String:
	if GameState.harvest_bin.is_empty():
		return "NOTHING TO SELL\nYour bin is empty. Harvest a ripe crop and bring it here."
	var total: String = SP811.integer(GameState.harvest_bin_value(GameState.local_player_id))
	if problem != "":
		return "LIN PAYS %s CR\n%s" % [total, problem]
	return "SELL TO LIN FOR %s CR  [%s]\n%s" % [total, Controls.short_prompt(&"sell_lin"), goods()]


## "6 × Dust Turnip, 2 × Egg", in the order the goods went into the bin.
static func goods() -> String:
	var counts: Dictionary[String, int] = {}
	for entry: Dictionary in GameState.harvest_bin:
		var item: String = GameState.gift_item_name(entry) if entry.has("gift_id") else str(GameState.crop(entry.crop_id).name)
		counts[item] = counts.get(item, 0) + 1
	var parts: PackedStringArray = []
	var others: int = 0
	for item: String in counts:
		if parts.size() < KINDS_NAMED:
			parts.append(("%s × %s" % [SP811.integer(counts[item]), item]).replace(" ", PlayerText.NO_BREAK_SPACE))
		else:
			others += counts[item]
	return ", ".join(parts) + (" and %s more" % SP811.integer(others) if others > 0 else "")
