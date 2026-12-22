extends RefCounted
## The CoopSession.PROTOCOL the tests expect. A protocol bump changes this number and
## scripts/autoload/CoopSession.gd, nothing else. Keep it a literal: reading it from
## CoopSession would let the two never disagree.

const EXPECTED: int = 170
