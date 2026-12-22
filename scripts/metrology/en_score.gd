class_name EnScore
extends RefCounted
## The one rule for comparing two measurements of the same thing (proficiency testing):
## En = |x1 - x2| / sqrt(U1^2 + U2^2), both U expanded with k = 2. Up to 1 the two results agree
## within what they claim. A result with no uncertainty can't be compared, so it is refused.

## What score() gives for a pair that can't be compared.
const REFUSED: float = -1.0
const LIMIT: float = 1.0


## En of the two results, or REFUSED when a value isn't a number or a U isn't over zero.
static func score(x1: float, u1: float, x2: float, u2: float) -> float:
	for value: float in [x1, u1, x2, u2]:
		if not is_finite(value):
			return REFUSED
	if u1 <= 0.0 or u2 <= 0.0:
		return REFUSED
	return absf(x1 - x2) / sqrt(u1 * u1 + u2 * u2)


## Whether that En is satisfactory. A refused pair never is.
static func passes(en: float) -> bool:
	return is_finite(en) and en >= 0.0 and en <= LIMIT


## En for a player to read. One that fails never rounds down to look like a pass.
static func text(en: float) -> String:
	return SP811.number(ceilf(en * 10.0) / 10.0 if en > LIMIT else floorf(en * 10.0 + 1e-9) / 10.0, 1)
