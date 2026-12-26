extends RefCounted


func test_guard_band_and_mpe_boundaries() -> String:
	var sensor: DriftingSensor = DriftingSensor.from_config("rover_steering_encoder")
	# Steering MPE is 4.0°. Its 80 % acceptance limit is 3.2°.
	for direction: float in [-1.0, 1.0]:
		if sensor.band_for(direction * 3.20) != DriftingSensor.Band.IN_BAND:
			return "The 80 percent acceptance limit must be in band."
		if sensor.band_for(direction * 3.21) != DriftingSensor.Band.GUARDBAND:
			return "Just beyond 80 percent must be in the guard band."
		if sensor.band_for(direction * 4.00) != DriftingSensor.Band.GUARDBAND:
			return "The MPE itself must still be in the guard band."
		if sensor.band_for(direction * 4.01) != DriftingSensor.Band.OUT_OF_TOLERANCE:
			return "Just beyond the MPE must be out of tolerance."
	return ""


func test_zero_reports_as_found_and_as_left() -> String:
	var sensor: DriftingSensor = DriftingSensor.from_config("rover_steering_encoder")
	sensor.error = -4.25
	var reading: Dictionary = sensor.zero()
	if reading.get("as_found") != -4.25:
		return "Expected the original signed error as found: %s" % reading
	if reading.get("as_left") != sensor.error:
		return "Expected the applied residual as left: %s" % reading
	# The random residual is valid on either side of zero. Allow float rounding at the endpoints.
	if absf(sensor.error) > 0.2 and not is_equal_approx(absf(sensor.error), 0.2):
		return "As-left residual exceeded the configured bound: %s" % sensor.error
	return ""


func test_overdue_starts_after_due_day() -> String:
	var sensor: DriftingSensor = DriftingSensor.new()
	if not sensor.is_overdue(1):
		return "A fresh sensor with due day zero must be overdue on day one."
	sensor.cal_due_day = 5
	if sensor.is_overdue(4) or sensor.is_overdue(5) or not sensor.is_overdue(6):
		return "Day five is still valid; day six is overdue."
	return ""


func test_unit_grades_match_the_clock_and_both_sticker_limits() -> String:
	var factors: Dictionary = {"Ungraded": 1.0, "Standard": 1.0, "Good": 0.98,
		"Fine": 0.95, "Reference": 0.90, "Once-in-a-Sol": 0.85}
	for grade: String in factors:
		var tire: DriftingSensor = DriftingSensor.from_config("rover_tire_pressure")
		tire.first_grade = grade
		var factor: float = factors[grade]
		var daily: float = 0.138 * factor
		var wear: float = 0.000345 * factor
		tire.advance_days(2.25)
		if absf(tire.error) != daily * 2.25:
			return "Day drift changed for " + grade
		tire.add_usage(345.0)
		if absf(tire.error) != daily * 2.25 + wear * 345.0:
			return "Usage drift changed for " + grade
		if tire.daily_drift_rate != 0.138 or tire.to_dict().usage_drift_rate != 0.000345:
			return "A grade rewrote the hardware rates."
		var room: float = tire.acceptance_ratio * tire.mpe - tire.as_left_residual
		var limit: int = floori(room / (daily + 300.0 * wear))
		if tire.interval_limit_days(2, 40, 300.0) != limit:
			return "Predicted due day disagrees for " + grade
		tire.cal_interval_days = limit
		var metres: float = floorf((room - daily * limit) / wear / 50.0 + 1e-6) * 50.0
		if tire.distance_limit() != metres:
			return "Distance sticker disagrees for " + grade
		tire.error = tire._sign * tire.as_left_residual
		tire.advance_days(limit)
		tire.add_usage(metres)
		if absf(tire.error) > tire.acceptance_ratio * tire.mpe + 1e-10:
			return "Drift outran the sticker for " + grade
	return ""
