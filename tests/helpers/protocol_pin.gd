extends RefCounted
## The CoopSession.PROTOCOL the tests expect. A protocol bump changes this number and
## scripts/autoload/CoopSession.gd, nothing else: tools/raise_protocol.py sets both when
## slices join a batch. Keep it a literal: reading it from
## CoopSession would let the two never disagree.

const EXPECTED: int = 271
