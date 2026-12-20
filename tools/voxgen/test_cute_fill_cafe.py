"""Checks for the café models (slice 369)."""
import pytest

import cute_fill_cafe as cafe


def test_models_sit_on_the_ground_and_stay_small() -> None:
    for model in cafe.build():
        low, high = model.bounds()
        assert abs(float(low[1])) < 1e-6
        assert float(high[0] - low[0]) < 1.1 and 0.3 < float(high[1]) < 0.7
        assert {c for colours in model.parts.values() for c in colours} <= cafe.PALETTE


def test_refuses_shipped_assets_and_silent_overwrite(tmp_path) -> None:
    with pytest.raises(SystemExit):
        cafe.main(["--out", str(cafe.SHIPPED)])
    cafe.main(["--out", str(tmp_path)])
    first = {p.name: p.read_bytes() for p in tmp_path.glob("*.glb")}
    assert len(first) == 2
    with pytest.raises(SystemExit):
        cafe.main(["--out", str(tmp_path)])
    cafe.main(["--out", str(tmp_path), "--force"])
    assert first == {p.name: p.read_bytes() for p in tmp_path.glob("*.glb")}
