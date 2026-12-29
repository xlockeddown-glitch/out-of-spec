class_name Reliability
extends RefCounted
## How good the farm's calibration intervals are, and how likely a pass is a false one: the numbers and
## words of ReliabilityUI. It reads the calibration records and changes nothing: no interval, no
## verdict, nothing saved. An instrument's true error is never asked for, only what was found.
##
## Observed end-of-period reliability: found in tolerance / came back, of the traceable calibrations that
## were on time, after at least half the interval (the farm's own rule, "interval_evidence"). A verdict on
## TODAY's interval takes only those that had been in use for half of it to all of it: one that passed
## after 5 days says little about an interval of 11, and one that failed after 9 says little against 4.
## A failure shortens the interval at once, so it often leaves that group while shorter passes stay: the share
## leans to the good side, and the page says so.
##
## False accept risk: the probability that the true error e is outside ±MPE AND the error found y is inside
## the acceptance limit ±A. That is the joint (unconditional) probability, for the population of
## calibrations like this one, not for the one result:
##   P = 2 × ∫[MPE, ∞) φ(e; σ) × (Φ((A − e) / u) − Φ((−A − e) / u)) de
##   e ~ N(0, σ), y = e + the measurement's error ~ N(0, u), u = U / k from the record
##   σ = √(s² − w²): s is the root mean square of the errors found. It holds the error of each measurement
##   too, so w, the root mean square of those records' own u, is taken out
##
## Numbers and words marked so are [PLACEHOLDER] until Ryan approves them.

## [PLACEHOLDER] The farm's goal: this share in tolerance at the end of the interval.
const GOAL: float = 0.95
## [PLACEHOLDER] No figure and no verdict on fewer records.
const FEWEST: int = 5
## [PLACEHOLDER] The chance that each limit of the range is wrong: 5 % on either side, so a 90 % range.
const TAIL: float = 0.05
## [PLACEHOLDER] The farm's goal for the false accept risk: this or less.
const RISK_GOAL: float = 0.02
## Steps of Simpson's rule in false_accept(). Even.
const STEPS: int = 400

## [PLACEHOLDER] verdicts on an interval, in the order the page lists them.
const TOO_LONG: String = "TOO LONG"
const COULD_GROW: String = "COULD BE LONGER"
const GOOD: String = "GOOD"
const GOOD_SO_FAR: String = "GOOD SO FAR"
const TOO_FEW: String = "CAN'T TELL YET"
const VERDICTS: Array[String] = [TOO_LONG, COULD_GROW, GOOD, GOOD_SO_FAR, TOO_FEW]

## [PLACEHOLDER] Why a record is not counted, in the order they are said.
const UNTRACEABLE: String = "not traceable"
const RECALLED: String = "recalled"
const LATE: String = "late"
const ADJUSTED: String = "adjusted in between"
const EARLY: String = "too early"
const REASONS: Array[String] = [UNTRACEABLE, RECALLED, LATE, ADJUSTED, EARLY]


# --- The mathematics: pure functions --------------------------------------------------

## The standard normal distribution function. The error function is Abramowitz and Stegun 7.1.26,
## good to 1.5e-7.
static func normal(z: float) -> float:
	var x: float = absf(z) / sqrt(2.0)
	var t: float = 1.0 / (1.0 + 0.3275911 * x)
	var tail: float = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-x * x)
	return 1.0 - tail / 2.0 if z >= 0.0 else tail / 2.0


## The spread of errors about zero: their root mean square.
static func spread(errors: Array[float]) -> float:
	if errors.is_empty():
		return 0.0
	var sum: float = 0.0
	for error: float in errors:
		sum += error * error
	return sqrt(sum / errors.size())


## The spread of the true errors: what is left of the spread found once the measurement's own standard
## uncertainty is taken out. 0 when the measurement could be all of it.
static func true_spread(found: float, u: float) -> float:
	return sqrt(maxf(found * found - u * u, 0.0))


## P(|true error| > mpe and |error found| <= limit), by Simpson's rule. See the top of the file.
static func false_accept(mpe: float, limit: float, sigma: float, u: float) -> float:
	if mpe <= 0.0 or limit <= 0.0 or sigma <= 0.0 or u <= 0.0:
		return 0.0
	# Past this either the instrument is never so far off, or the measurement always sees it.
	var width: float = 8.0 * minf(sigma, u)
	var step: float = width / STEPS
	var sum: float = 0.0
	for i: int in STEPS + 1:
		var e: float = mpe + step * i
		var density: float = exp(-0.5 * (e / sigma) * (e / sigma)) / (sigma * sqrt(TAU))
		var weight: float = 1.0 if i in [0, STEPS] else 4.0 if i % 2 == 1 else 2.0
		sum += weight * density * (normal((limit - e) / u) - normal((-limit - e) / u))
	return maxf(2.0 * sum * step / 3.0, 0.0)


## P(at most `failed` of `count` fail), when each fails with probability `q`.
static func at_most(failed: int, count: int, q: float) -> float:
	if failed >= count or q <= 0.0:
		return 1.0
	if failed < 0 or q >= 1.0:
		return 0.0
	var log_term: float = count * log(1.0 - q)
	var sum: float = exp(log_term)
	for i: int in failed:
		log_term += log(float(count - i) / float(i + 1)) + log(q) - log(1.0 - q)
		sum += exp(log_term)
	return minf(sum, 1.0)


## The exact binomial (Clopper-Pearson) limits of the reliability when `passed` of `count` were in
## tolerance: [lower, upper], each wrong with a chance of at most `tail`.
static func limits(passed: int, count: int, tail: float = TAIL) -> Array[float]:
	var failed: int = count - passed
	var lower: float = 0.0 if passed <= 0 else 1.0 - _solve(failed, count, tail)
	var upper: float = 1.0 if failed <= 0 else 1.0 - _solve(failed - 1, count, 1.0 - tail)
	return [lower, upper]


## The failure rate at which at_most(failed, count) is `chance`: it falls as the rate rises.
static func _solve(failed: int, count: int, chance: float) -> float:
	var low: float = 0.0
	var high: float = 1.0
	for i: int in 50:
		var middle: float = (low + high) / 2.0
		if at_most(failed, count, middle) > chance:
			low = middle
		else:
			high = middle
	return (low + high) / 2.0


## The verdict on an interval of which `passed` of `count` came back in tolerance. It is a test of the goal:
## only a range that lies wholly on one side of it proves anything. `at_longest`: the farm's rule has
## stopped this interval growing.
static func verdict(passed: int, count: int, at_longest: bool) -> String:
	if count < FEWEST:
		return TOO_FEW
	var range_of: Array[float] = limits(passed, count)
	if range_of[1] < GOAL:
		return TOO_LONG
	if range_of[0] > GOAL:
		return GOOD if at_longest else COULD_GROW
	return GOOD_SO_FAR if float(passed) / count >= GOAL else TOO_FEW


# --- The records ----------------------------------------------------------------------

## "" if the record counts as evidence for an interval, or one of REASONS.
static func left_out(record: Dictionary) -> String:
	if record.get("traceable") != true:
		return UNTRACEABLE
	if record.get("suspect") == true:
		return RECALLED
	if record.get("on_time") != true:
		return LATE
	if record.get("interval_evidence") != true:
		return ADJUSTED if record.get("half_run") == true else EARLY
	return ""


static func _is_whole(record: Dictionary) -> bool:
	for key: String in ["as_found", "mpe", "days_in_service"]:
		if not (record.get(key) is float or record.get(key) is int) or not is_finite(record[key]):
			return false
	return record.get("as_found_in_tolerance") is bool and float(record["mpe"]) > 0.0


## What the log says of one instrument whose interval is `interval` days today:
## { "count", "passed": on time; "near", "near_passed": of those, used for half of today's interval to all of it;
## "errors": the errors found on time; "noise": the RMS of the standard uncertainties they were found with; "at_longest"; "verdict"; "left_out": reason -> how many;
## "pass": the newest sound pass, or {} }
static func of(log: Array[Dictionary], instrument_id: String, interval: int, by_distance: bool = false) -> Dictionary:
	var errors: Array[float] = []
	var noise: Array[float] = []
	var out: Dictionary = { "count": 0, "passed": 0, "near": 0, "near_passed": 0, "errors": errors, "at_longest": false,
		"left_out": {}, "pass": {} }
	for record: Dictionary in log:
		if record.get("instrument_id") != instrument_id or not _is_whole(record):
			continue
		if record.get("traceable") == true and record.get("suspect") != true and record.get("result") == CalUncertainty.PASS:
			out["pass"] = record
		var why: String = left_out(record)
		if why != "":
			out["left_out"][why] = int(out["left_out"].get(why, 0)) + 1
			continue
		var passed: int = 1 if record["as_found_in_tolerance"] else 0
		out["count"] += 1
		out["passed"] += passed
		errors.append(float(record["as_found"]))
		# Its own, since the standard or the operator can have been another. Without one nothing is taken out.
		var expanded: Variant = record.get("standard_uncertainty")
		noise.append(float(expanded) / CalUncertainty.coverage_factor() if (expanded is float or expanded is int) and is_finite(expanded) else 0.0)
		# A counted PASS always asks for a longer interval. One that got none is at its longest.
		out["at_longest"] = record.get("result") == CalUncertainty.PASS and int(record.get("interval_days", 0)) <= int(record.get("previous_interval_days", 0))
		# Half the distance also counts as half the use, however few days it took.
		var days: int = int(record["days_in_service"])
		if days <= interval and (days >= ceili(interval / 2.0) or (by_distance and record.get("half_distance") == true)):
			out["near"] += 1
			out["near_passed"] += passed
	out["noise"] = spread(noise)
	out["verdict"] = verdict(out["near_passed"], out["near"], out["at_longest"])
	return out


## The false accept risk of calibrations like `record`, a pass, for an instrument that came back with these
## errors, found with a standard uncertainty of `noise`: { "risk", "found": s, "true": σ, "u" }, or {} when there is not enough to say.
static func risk_of(record: Dictionary, errors: Array[float], noise: float) -> Dictionary:
	if record.is_empty() or errors.size() < FEWEST:
		return {}
	for key: String in ["standard_uncertainty", "acceptance_limit"]:
		if not (record.get(key) is float or record.get(key) is int) or not is_finite(record[key]) or float(record[key]) <= 0.0:
			return {}
	# The record's "standard_uncertainty" is the expanded one, U.
	var u: float = float(record["standard_uncertainty"]) / CalUncertainty.coverage_factor()
	var found: float = spread(errors)
	var sigma: float = true_spread(found, noise)
	return { "risk": false_accept(record["mpe"], record["acceptance_limit"], sigma, u), "found": found, "true": sigma, "u": u }


# --- Numbers as shown -----------------------------------------------------------------

## A probability in percent. It gets the decimals it needs to stay on its own side of every mark, so
## 199 of 200 never reads 100 %, and 2.004 % never reads 2 % beside a goal of 2 %.
static func percent(share: float, marks: Array[float], places: int = 0) -> String:
	while places < 4 and marks.any(func(mark: float) -> bool:
			var step: float = pow(10.0, -places)
			return not is_equal_approx(share, mark) and is_equal_approx(snappedf(share * 100.0, step), snappedf(mark * 100.0, step))):
		places += 1
	return "%s %%" % SP811.number(share * 100.0, places)


static func share_text(passed: int, count: int) -> String:
	return percent(float(passed) / count, [0.0, GOAL, 1.0])


## Two decimals are as fine as an estimate from so few calibrations deserves.
static func risk_text(risk: float) -> String:
	return "under 0.01 %" if risk < 0.0001 else percent(risk, [RISK_GOAL], 2 if risk < 0.01 else 1)
