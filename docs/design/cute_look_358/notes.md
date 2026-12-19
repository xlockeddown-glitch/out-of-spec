# 358 cute creatures

Cute redraws (0.05 m voxels, half-scale GLB root so world size is unchanged) of hen, goat, rabbit and live tarantula in `assets/voxels_cute/`.
`wild_animals.gd` now routes through `CuteLook.model_path`, so OFF is unchanged.
Regenerate: `python tools/voxgen/gen_cute_sheets.py && python tools/voxgen/build_cute_creatures.py`.
Close-up: `tools/cute_creature_closeup.gd` -> `before.png` / `after.png`.

## Rating (creatures only, Astra rubric /50, target 42)
Astra 6.3 image review was not available (image routes retired; router rotation answered with other models).
- Grok 4.7: BEFORE 19, AFTER 31.
- Claude Fable 5.2: BEFORE 20, AFTER 35 (criterion 5 = 6, below the floor of 7).

## Still missing
- Tarantula lost its separate banded legs (weakest); goat reads as sheep (needs beard, back-curved horns); rabbit feet detached.
- No 3D models exist for Banded Regolith Runner, Bram, Masa or other crew; cobalt/redknee/brazilian/curlyhair tarantula rigs not redone.
