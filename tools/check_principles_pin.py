#!/usr/bin/env python3
"""Check that the design principles match their pinned SHA-256."""
from __future__ import annotations

import hashlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PRINCIPLES = ROOT / "docs" / "design" / "DESIGN_PRINCIPLES.md"
EXPECTED_SHA256 = "3002b9d4f947c61d3bf83890c7a4609fca35b259b630f19af6997b7b2d7decf7"


def main() -> int:
    try:
        actual = hashlib.sha256(PRINCIPLES.read_bytes()).hexdigest()
    except OSError as exc:
        print(f"docs/design/DESIGN_PRINCIPLES.md: cannot read file: {exc}")
        print("Design principles pin check: 1 problem(s).")
        return 1
    if actual != EXPECTED_SHA256:
        print("docs/design/DESIGN_PRINCIPLES.md: SHA-256 mismatch.")
        print(f"Expected: {EXPECTED_SHA256}")
        print(f"Actual:   {actual}")
        print("If the change is approved, update EXPECTED_SHA256 in tools/check_principles_pin.py.")
        print("Design principles pin check: 1 problem(s).")
        return 1
    print("Design principles pin check: 0 problem(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
