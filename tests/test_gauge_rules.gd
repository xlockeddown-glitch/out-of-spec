extends "res://tests/coop_net.gd"
## The gauge arithmetic the well (slice 384) and later the river pump read through.


func test_shown_adds_the_error_and_snaps() -> String:
	if not is_equal_approx(GaugeRules.shown(120.0, 17.3), 137.0):
		return "A whole-kPa gauge snaps 137.3 to 137, got %s." % GaugeRules.shown(120.0, 17.3)
	if not is_equal_approx(GaugeRules.shown(120.0, 0.004, 0.01), 120.0):
		return "A 0.01 resolution keeps 120.00, got %s." % GaugeRules.shown(120.0, 0.004, 0.01)
	if not is_equal_approx(GaugeRules.shown(120.0, -3.26, 0.0), 116.74):
		return "No resolution means no snapping."
	return ""


func test_shown_stays_on_the_scale() -> String:
	if GaugeRules.shown(5.0, -20.0) != 0.0:
		return "Below 0 holds at 0."
	if GaugeRules.shown(240.0, 30.0) != GaugeRules.FULL_SCALE_KPA:
		return "Past full scale holds at full scale."
	return ""


func test_band_ends_count_as_in() -> String:
	if GaugeRules.band_state(110.0, 110.0, 130.0) != GaugeRules.IN or GaugeRules.band_state(130.0, 110.0, 130.0) != GaugeRules.IN:
		return "Both ends of the band are in."
	if GaugeRules.band_state(109.9, 110.0, 130.0) != GaugeRules.LOW:
		return "Just under is low."
	if GaugeRules.band_state(130.1, 110.0, 130.0) != GaugeRules.HIGH:
		return "Just over is high."
	return ""


func test_trim_brings_the_gauge_to_the_reference() -> String:
	var untrimmed: float = GaugeRules.shown(120.0, 18.0)
	var trim: float = GaugeRules.trim_for(untrimmed, 120.04)
	if not GaugeRules.agree(GaugeRules.shown(120.0, 18.0 + trim), 120.04, 1.0):
		return "After the trim the gauge agrees with the reference."
	if GaugeRules.agree(untrimmed, 120.04, 3.0):
		return "An 18 kPa error does not agree within 3."
	return ""


func test_classes_load() -> String:
	# Compiles every slice 384 script, so a parse error fails here rather than in the game.
	for path: String in ["res://scripts/quest/well_rig.gd", "res://scripts/world/well_site.gd",
			"res://scripts/ui/well_ui.gd", "res://scripts/ui/pressure_dial.gd"]:
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			return "%s did not load." % path
	return ""
