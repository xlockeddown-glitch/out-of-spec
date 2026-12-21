# Slice 364 review responses

- Airlock — confirmed. The square erased the cap. A circular 5 m dome cut now leaves the diagonal approach visible at the door.
- Marker pads — confirmed. Badlands, Frost Flats, Basalt Ridge and Lab Quarter approached obliquely. Landing Field was axial. All use the same face-centred rule as named pads.
- Switch off — the original shader branch and ribbon builder are unchanged. A fresh OFF scene now has a regression check for ribbons and no field.
- Materials — the ground still owns the private material. Farm tiles and the biome map bypass paving.
- Sampling — texel centres, field range and dug-cell extent are unchanged. The smaller sweep covers the shoulder including its displacement.
- Gameplay routes — drawing still copies the ordered lines. Tests check that the originals survive every endpoint adjustment.
- Destination tests — added exact endpoints and unmasked field samples at the airlock, bay, board, Badlands, Frost Flats and terminal, plus the north-east farm exit.
- Ribbon tests — all 480 OFF vertices are checked against the nine expected sample rows, including the mitre, alongside the cross-section and colour checks.
- Plaza tests — added the 3 m floor and sampled both sides of Station Square’s baked western edge at 3.75 m.
- Terrain changes — a real dig, fill, saved pit reload and guest FarmSync update exercise the same paved texel. A separate Vulkan run checked the uploaded mask.
- Chiller — its centre sits 5.9 m from the dome centre, outside the circular cut and clear of the door approach. No extra cut is needed.
- Junctions — tightened the sweep and staggered the Badlands and field calibration joins to reduce merged areas.
- Shoulder — added world-space breakup and a directional lip, then softened the sunny edge after inspecting the close view.
- Plaza design — replaced rings with staggered rounded paving and a small inset diamond.
- Distance detail — larger compacted sand patches remain visible when fine grain fades.
- Equipment spur — the narrower apron meets the terminal screen and stops on its near side.
- Cost — one bake, three R8 maps and no new per-frame CPU work. The warm median fell from 101 ms to 76 ms.
- Verification — Godot 4.7.2 passed all 4,408 tests. SP 811 found zero problems. Shutdown resource leak counts matched round one.
