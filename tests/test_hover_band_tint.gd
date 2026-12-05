extends RefCounted
## The hover label is tinted by the band its text names (slice 88).

const MainFarmScript: GDScript = preload("res://scripts/main_farm.gd")


func test_each_band_gets_its_colour() -> String:
	for band: int in [DriftingSensor.Band.IN_BAND, DriftingSensor.Band.GUARDBAND, DriftingSensor.Band.OUT_OF_TOLERANCE]:
		var text := "Drift +2.70 %%, %s." % DriftingSensor.band_label(band)
		if MainFarmScript.hint_color(text) != DriftingSensor.band_color(band):
			return "Band %d text was not tinted its band colour." % band
	return ""


func test_plain_text_stays_ink() -> String:
	if MainFarmScript.hint_color("Click the tank") != ScopeTheme.INK:
		return "Text with no band was tinted."
	if MainFarmScript.hint_color("") != ScopeTheme.INK:
		return "Empty text was tinted."
	return ""
