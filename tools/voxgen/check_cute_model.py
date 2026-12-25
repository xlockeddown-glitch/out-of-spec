"""Check a voxel-scale MeshModel against its recorded classic contract before export."""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np


@lru_cache(maxsize=1)
def _contracts():
    path = Path(__file__).resolve().parent / "model_contracts.json"
    return json.loads(path.read_text(encoding="utf-8"))


def check_classic(model):
    contract = _contracts()[model.name]
    names = [contract["root"], *contract["parts"]]
    assert [model.name, *sorted(model.parts)] == names, (model.name, names, sorted(model.parts))
    expected = (np.asarray(contract["min"], dtype=float),
                np.asarray(contract["max"], dtype=float))
    bounds = model.bounds()
    assert np.allclose(bounds, expected, rtol=0, atol=1e-5), (model.name, bounds, expected)
