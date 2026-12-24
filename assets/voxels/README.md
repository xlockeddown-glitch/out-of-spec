# assets/voxels

First-pass models are generated: run `python tools/voxgen/build_models.py`, which writes the `.glb` files here and editable MagicaVoxel sources in `source/`. Hand-refined exports (.glb preferred, or .gltf) replace them under the same names. Use these exact file names and they swap in automatically. Each greybox sits under a `ModelSlot` (or checks the path itself), so no scene or code edits are needed.

| File | Replaces | Notes |
|---|---|---|
| `tractor.glb` | Rover greybox (`Rover/VisualRoot`) | Origin at ground level, center of the wheelbase, front facing −Z. Collision stays on `Rover/CollisionShape3D`. |
| `fuel_can.glb` | Right hand of each on-foot walker or rear right rack of its tractor (including lent tractors) | 0.05 m voxels, 0.4 × 0.5 × 0.2 m, origin at base center. Built by `tools/voxgen/build_fuel.py`. |
| `fuel_dipstick.glb` | At the tractor tank beside the hood, briefly on the dipping player’s screen | 0.05 m voxels, 0.8 m tall, origin at bottom tip. Built by `tools/voxgen/build_fuel.py`. |
| `bram_fuel_stand.glb` | East of Bram's bay on the farm (`BramFuelStand/Model`), facing +Z | 0.1 m voxels, 1.4 × 1.6 × 0.8 m, origin at ground level, open side facing +Z. Built by `tools/voxgen/build_fuel.py`. |
| `farm_fuel_tank.glb` | Diesel tank on the farm | 0.05 m voxels, 2.0 × 1.4 × 1.1 m, origin at base center, front facing +Z. The outlet faces +X toward the pump. Built by `tools/voxgen/build_fuel.py`. |
| `farm_fuel_pump.glb` | Fuel pump on the farm | 0.05 m voxels, 0.6 × 1.5 × 0.5 m, origin at base center, blank meter facing +Z. Built by `tools/voxgen/build_fuel.py`. |
| `prover_can.glb` | Test measure at the farm fuel pump | 0.05 m voxels, 0.4 × 0.55 × 0.4 m, origin at base center, sight glass facing +Z. Built by `tools/voxgen/build_fuel.py`. |
| `bram_bay.glb` | Bram and his scrapyard bay (`BramBay/Visual`) | Open side faces +Z. The trade zone is the 5 m × 5 m `BramBay/Shape`. |
| `tractor_wide.glb` | Tractor after Bram's wide treads | Same origin as `tractor.glb`; swapped in when the treads are bought. |
| `ore_fissure.glb` | Crystal ore fissure greybox (`OreFissure`) | 1.6 m across; hidden while mined. |
| `terrarium.glb` | Tank, substrate, hygrometer pod, lamp hood (`Terrarium/TankModel`) | Leave the hygrometer LED out; the game drives it. |
| `substrate_frontier_moss.glb` | Damp frontier moss & slate, placed in the dome tanks when a player lays it | 0.05 m voxels, 1.2 × 0.2 × 0.8 m, same origin as `terrarium.glb`. Built by `tools/voxgen/build_substrates.py`. |
| `substrate_rust_sand.glb` | Dry rust sand & shale, placed in the dome tanks when a player lays it | 0.05 m voxels, 1.2 × 0.1 × 0.8 m, same origin as `terrarium.glb`. Built by `tools/voxgen/build_substrates.py`. |
| `curlyhair.glb` | Earlier spider model, replaced in the terrarium by `live_tarantula.glb` (not placed in the game; still in the dev model gallery) | Center origin. |
| `drop_pod.glb` | Pod hull, nose, hatch (`DropPod/PodModel`) | OuterFill in Landing Field (cute look). Also the laundry pod of the Groundfall camp (`GroundfallCamp`, slice 416). |
| `lab_quarter_antenna.glb` | Comms antennas on the Lab Quarter relay-road pads (`LabQuarterDressing`) | |
| `lab_quarter_pad.glb` | Pale equipment pads beside the Lab Quarter relay road (`LabQuarterDressing`) | |
| `maybe_shed.glb` | The Maybe, Lab Quarter shed | 0.1 m voxels, 7.0 × 5.0 × 6.2 m, origin at ground level, door facing −Z. The game adds the sign text and smoke. Built by `tools/voxgen/build_maybe.py` (slice 376). |
| `maybe_chute.glb` | Parcel chute inside the shed | 0.05 m voxels, 1.8 × 2.2 × 1.2 m, origin at floor level, flat back at +Z. Built by `tools/voxgen/build_maybe.py` (slice 376). |
| `maybe_robot.glb` | Mural robot inside the shed | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z. Built by `tools/voxgen/build_maybe.py` (slice 376). The cute look has a modelled one, a painter on a rail cart with the new robots' face, from `tools/voxgen/robot501_painter.py` (slice 501); `MaybeRoom.painter` puts the classic one back if a part is missing. |
| `marmalade_rover.glb` | Roz’s stranded truck and wax puddle in the Marmalade Patch | 0.1 m voxels, 6.0 × 2.2 × 6.0 m, origin at ground center, facing −Z. Open wax to the south (+Z) and west (−X). The glowing parts are `emit_wax` and `emit_lights`. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `claim_board.glb` | Marmalade Patch notice board and hanging scale | 0.05 m voxels, 2.6 × 2.4 × 0.8 m, origin at ground center, facing −Z. The blank 1.0 × 0.95 m map face is centered at (0.2, 1.325, −0.15) m. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `claim_stake.glb` | Marmalade Patch survey stake and pennant | 0.05 m voxels, 0.7 × 1.7 × 0.7 m, origin at ground center, facing −Z. The blank 0.45 × 0.2 m name plate is centered at (0.075, 0.7, −0.35) m. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `coffee_truck.glb` | The Ice Point, Maple’s iced coffee truck, on the station roads | 0.1 m voxels, 2.6 × 4.0 × 4.4 m, origin at ground center, facing −Z, serving hatch on +X. No wheels in the model: the game adds six `coffee_wheel.glb`. The glowing parts are `emit_headlamps` and `emit_lamp`. Built by `tools/voxgen/build_coffee.py` (slice 425). |
| `coffee_wheel.glb` | Wheel of The Ice Point | 0.05 m voxels, 0.42 m radius, 0.3 m wide, origin at the hub, turns about X. Built by `tools/voxgen/build_coffee.py` (slice 425). |
| `coffee_vendor.glb` | Maple Brimble at the hatch of The Ice Point | 0.05 m voxels, 1.2 × 1.9 × 0.9 m, origin at the feet, facing −Z. The parts `head` and `arm_wave` turn at the neck and the right shoulder. Built by `tools/voxgen/build_coffee.py` (slice 425). |
| `coffee_stop.glb` | Timetable post at each stop of The Ice Point | 0.05 m voxels, 0.7 × 2.5 × 0.7 m, origin at ground center, blank board facing −Z. Built by `tools/voxgen/build_coffee.py` (slice 425). |
| `coffee_cup.glb` | Iced coffee in the hand and in the order game | 0.05 m voxels, 0.25 × 0.45 × 0.25 m, origin at the foot. Built by `tools/voxgen/build_coffee.py` (slice 425). |
| `sighting_mark.glb` | Marmalade Patch drive-on aiming spot | 0.05 m voxels, 3.2 × 1.1 × 3.6 m, origin at ground center. Drive toward −Z along the arrow. The blank 0.8 × 0.35 m plate faces +Z at (1.15, 0.875, −1.35) m. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `check_post.glb` | Marmalade Patch survey target | 0.05 m voxels, 0.6 × 2.6 × 0.6 m, origin at ground center. The bullseye faces +Z at (0, 2.3, 0.15) m. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `patch_sign.glb` | Marmalade Patch flag and wooden sign | 0.05 m voxels, 1.6 × 4.2 × 0.6 m, origin at ground center. The blank 1.4 × 0.7 m board face points toward −Z at (0, 1.85, −0.3) m. Built by `tools/voxgen/build_marmalade.py` (slice 381). |
| `well_rig.glb` | Marmalade Patch drill rig on its steel base plate | 0.05 m voxels, 3.0 × 3.4 × 3.0 m, origin at ground center. The drill bit point meets the ground at the origin. Built by `tools/voxgen/build_rig.py` (slice 384). |
| `well_pipe.glb` | Marmalade Patch drill pipe section | 0.05 m voxels, 0.3 × 1.0 × 0.3 m, origin at the foot of the section; sections stack on a 1.0 m pitch with matching flush ends. Built by `tools/voxgen/build_rig.py` (slice 384). |
| `well_gauge.glb` | Marmalade Patch well gauge, dial and valve wheel | 0.05 m voxels, 0.8 × 1.5 × 0.5 m, origin at ground center. The blank dial face is centred at (0, 1.10, −0.20) m (the game draws the needle there), and the valve handwheel turns about +X with its rim at (0.30, 0.55, 0) m. Reused by the river pump (slice 389). Built by `tools/voxgen/build_rig.py` (slice 384). |
| `river_pump_house.glb` | River pump house with its pump, west river | 0.05 m voxels, 4.0 × 3.2 × 2.5 m, origin at ground center, open side facing −Z. Pipe flanges at x ±2.0 m, y 0.25, z −0.7. Built by `tools/voxgen/build_river_pump.py` (slice 389). |
| `river_pump_wheel.glb` | Pump house flywheel, turned by the game | 0.05 m voxels, 0.15 × 0.6 × 0.6 m, origin at its center, turns about X. Goes at (−0.675, 0.9, −0.15) m in the house. Built by `tools/voxgen/build_river_pump.py` (slice 389). |
| `river_pipe.glb` | River pipe line, straight length | 0.05 m voxels, 2.0 × 0.45 × 0.5 m along X, flanges at both ends, pipe center y 0.25 m, origin at ground center. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `river_pipe_dive.glb` | River pipe line, end that goes underground | 0.05 m voxels, 1.0 × 0.45 × 0.6 m, flange at −X, goes into the ground toward +X. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `river_flow_meter.glb` | Flow meter in the river pipe line | 0.05 m voxels, 1.0 × 1.15 × 0.65 m, facing −Z. The game writes the digits in the blank window at (0, 0.85, −0.25) m. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `river_weigh_tank.glb` | Open tank on a platform scale, for proving the flow meter | 0.05 m voxels, 1.85 × 2.25 × 1.95 m. Tank floor y 0.3, rim y 1.2, inside radius 0.6 m; blank dial at (0.55, 1.7, 0.5) m facing −Z. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `river_outfall.glb` | End of the river pipe line, pouring into a stone basin | 0.05 m voxels, 1.6 × 1.6 × 1.4 m, flange at −X. Mouth at (0.2, 1.0, 0) m facing down, water level y 0.075 m. The game adds the water. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `river_plant_filter.glb` | Clean water cartridge filter, placed by `RiverPumpSite` (slice 390) | 0.05 m voxels, 1.0 × 1.9 × 0.87 m, origin at ground center, facing −Z. Inlet at (−0.50, 0.25, 0.15) m, outlet at (0.50, 0.25, 0) m. Blank pressure-drop dial at (0, 1.30, −0.42) m, 0.34 m across. The game draws the needle. Built by Astra with `tools/voxgen/build_river_plant.py` (slice 390). |
| `river_plant_panel.glb` | Clean water PLC cabinet, placed by `RiverPumpSite` (slice 390) | 0.05 m voxels, 1.1 × 1.9 × 0.55 m, origin at ground center, facing −Z. Blank screen at (0, 1.35, −0.28) m, 0.60 × 0.36 m. Blank mA window at (0, 0.70, −0.28) m, 0.30 × 0.12 m. Built by Astra with `tools/voxgen/build_river_plant.py` (slice 390). |
| `river_plant_tank.glb` | Clean water tank with level sensor and dipstick port, placed by `RiverPumpSite` (slice 390) | 0.05 m voxels, 1.85 × 2.3 × 1.9 m, origin at ground center, facing −Z. Blank level window at (0, 1.10, −0.82) m, 0.30 × 0.20 m. Outlet at (1.0, 0.25, 0) m. Built by Astra with `tools/voxgen/build_river_plant.py` (slice 390). |
| `river_pipe_tee.glb` | Feed tee for the clean water plant, placed by RiverPumpSite (slice 390) | 0.05 m voxels, 1.0 × 0.45 × 1.5 m, origin at ground center. Flanges at (±0.5, 0.25, 0) and (0, 0.25, −0.75) m. Built by Astra with `tools/voxgen/build_river_plant_small.py` (slice 390). |
| `river_plant_drum.glb` | Waste drum for the clean water plant, placed by RiverPumpSite (slice 390); also Bram's own two drums beside BNH's buying meter, placed by BuyingMeter (slice 407) | 0.05 m voxels, 0.7 × 1.0 × 0.7 m, origin at ground center. Scale facing −Z, hose flange on +X at y 0.2 m, separate `water` mesh with surface at y 0.6 m. Built by Astra with `tools/voxgen/build_river_plant_small.py` (slice 390). |
| `river_spout.glb` | Filling arm clamped on the river pipe, over the weigh tank | 0.05 m voxels, 0.55 × 1.7 × 2.85 m, origin on the ground under the clamp. Mouth at (0, 1.35, −2.4) m facing down. Built by `tools/voxgen/build_river_pipes.py` (slice 389). |
| `barrel_pump.glb` | Marmalade Patch pump over the capped well | 0.05 m voxels, 1.4 × 1.7 × 1.4 m, origin at ground center, facing −Z. The beam pivot is at (0, 1.5, 0) m. The outlet faces −X at (−0.70, 1.20, 0.30) m. Built by `tools/voxgen/build_barrel.py` (slice 385). |
| `barrel_beam.glb` | Nodding beam for the well pump | 0.05 m voxels, 1.2 × 0.35 × 0.25 m, origin at the pivot center, facing −Z. The beam rocks ±12° about Z at (0, 1.5, 0) m on the pump, with the horse-head at −X and counterweight at +X. Built by `tools/voxgen/build_barrel.py` (slice 385). |
| `barrel_tank.glb` | Marmalade Patch wax tank on its weighing platform | 0.05 m voxels, 1.6 × 2.1 × 1.6 m, origin at ground center, facing −Z. The blank 0.5 m dial face is centred at (0, 1.0, −0.75) m (the game draws the needle there). The filler neck and front weight hook are on the +X side. Built by `tools/voxgen/build_barrel.py` (slice 385). |
| `barrel_weight.glb` | Brass 50 kg test weight for the wax tank scale; also stands by BNH's buying meter, placed by BuyingMeter (slice 407) | 0.05 m voxels, 0.3 × 0.4 × 0.3 m, origin at ground center, blank stamp plate facing −Z. Built by `tools/voxgen/build_barrel.py` (slice 385). |
| `buying_meter.glb` | BNH's buying meter, placed by BuyingMeter (slice 407) | 0.05 m voxels, 1.6 × 2.2 × 1.0 m, origin at ground center, facing −Z. The blank 1.4 × 1.2 m sticker panel is centred at (0, 1.0, −0.50) m and the dark 1.0 × 0.3 m name strip at (0, 1.8, −0.50) m. Built by `tools/voxgen/build_short_measure.py` (slice 407). |
| `bram_bench.glb` | Bram's garden bench, placed by BuyingMeter (slice 407) | 0.05 m voxels, 1.8 × 1.2 × 0.7 m, origin at ground center, facing −Z. The seat is 0.45 m high. The blank 1.4 × 0.35 m cream plaque for the dedication is centred at (0, 0.9, +0.10) m. Built by `tools/voxgen/build_short_measure.py` (slice 407). |
| `maybe_heater.glb` | Greenhouse heater inside the shed | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z, flat back at +Z. Built by `tools/voxgen/build_maybe.py` (slice 377). |
| `maybe_cannon.glb` | Seed cannon inside the shed | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z, flat back at +Z. Built by `tools/voxgen/build_maybe.py` (slice 377). |
| `maybe_door.glb` | The Noon Door machine in the shed, placed in `scripts/world/maybe_room.gd` | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z, flat back at +Z. Built by `tools/voxgen/build_maybe.py` (slice 378). |
| `maybe_scale.glb` | Duel scale machine in the shed (The Great Turnip Duel), placed in `scripts/world/maybe_room.gd`; also Bram's own scale beside BNH's buying meter, placed by BuyingMeter (slice 407) | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z, flat back at +Z. Built by `tools/voxgen/build_maybe.py` (slice 378). |
| `maybe_choir.glb` | Thermometer choir (The Maybe, slice 379) | 0.05 m voxels, 1.4 × 1.6 × 1.2 m, origin at floor level, facing −Z, flat back at +Z. Empty cushion top centered at (0, 0.30, −0.45) m. Built by `tools/voxgen/build_maybe.py`. |
| `maybe_kettle.glb` | Teal whistling kettle (The Maybe, slice 379) | 0.025 m voxels, 0.55 × 0.50 × 0.40 m, origin at foot level, spout pointing +X. Built by `tools/voxgen/build_maybe.py`. |
| `maybe_old_thermometer.glb` | Professor Pell’s brass thermometer (The Maybe, slice 379) | 0.025 m voxels, 0.175 × 0.50 × 0.10 m, upright with origin at base center, facing −Z, flat back at +Z. A pale gap breaks the red thread. Built by `tools/voxgen/build_maybe.py`. |
| `woodlands_generator.glb` | Rusted generator terminal overgrown with ivy, 3.0 m × 2.2 m × 2.2 m (Landing Field scrapyard) | 0.2 m voxels, origin at ground level. |
| `city_farm_pumping_engine.glb` | City-farm pumping engine on a cracked concrete pad with rust, weeds and stacked pallets (Landing Field scrapyard) | 0.2 m voxels, origin at ground level. |
| `aud1t.glb` | AUD-1T drone (`DropPod/AUD1T/DroneModel`) | Center origin. The game bobs it. |
| `relay_mast.glb` | Mast and dish (`SatelliteRelay/MastModel`) | Model the spool bay empty; the spool is game-driven. |
| `boulder_a.glb` … `boulder_d.glb` | Farm boulders (`Rocks/Rock<A–D>/Model`) | 0.2 m voxels, origin at ground level. Each fills its rock's box collider, except that B's model is 3.6 m tall against a 3.5 m collider. Built from Gemini's layer grids (`tools/voxgen/sheets/boulder_a.txt` … `boulder_d.txt`). MapFillNear uses the cute variant for rock gardens with smaller A and B boulders. |
| `tarantula_exuvia.glb` | Molted skin left after a molt (shown in the terrarium while the spider is molted and until the morning after the spool is taken) | 0.1 m voxels like `curlyhair`, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/tarantula_exuvia.txt`). |
| `soil_moisture_probe.glb` | Hand soil-moisture probe with a front dial (`SoilProbeModel` in the farm, beside the irrigation junction) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/soil_moisture_probe.txt`). |
| `steering_encoder_jig.glb` | Steering-encoder calibration jig (`EncoderJig` in the farm, beside the field calibration pad) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid, with Z = 2 corrected by Gemini Neon (`tools/voxgen/sheets/steering_encoder_jig.txt`). |
| `field_survey_tripod.glb` | Survey tripod with a target head (`FieldCalPad/Tripod` in the farm) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid for Z = 0 and Gemini Neon's corrected grids for Z = 1 to 13 (`tools/voxgen/sheets/field_survey_tripod.txt`). MapFillNear uses the cute variant for survey camps. OuterFill in Lab Quarter (cute look). |
| `crop_stage_0.glb` | Sun-pod crop, growth stage 0: seeded mound (on planted farm cells) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/crop_stage_0.txt`). |
| `crop_stage_1.glb` | Sun-pod crop, growth stage 1: twin-leaf sprout (on planted farm cells) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/crop_stage_1.txt`). |
| `crop_stage_2.glb` | Sun-pod crop, growth stage 2: leafy stalk and tight bud (on planted farm cells) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/crop_stage_2.txt`). |
| `crop_stage_3.glb` | Sun-pod crop, growth stage 3: mature sun-pod (on planted farm cells) | 0.1 m voxels, origin at ground level. Built from Gemini's layer grid (`tools/voxgen/sheets/crop_stage_3.txt`). |
| `crop_stage_wilted.glb` | Wilted, over-watered crop (on planted farm cells whose soil has left its band) | 0.1 m voxels, origin at ground level. Built from Ryan's Pack 3 grid (`tools/voxgen/sheets/crop_stage_wilted.txt`). |
| `tuber_stage_0.glb` | Fiber-tuber crop, growth stage 0: seeded root mound (on cells planted with Dust Turnip) | 0.1 m voxels, origin at ground level. Built from Ryan's Fiber-Tuber grid (`tools/voxgen/sheets/tuber_stage_0.txt`). |
| `tuber_stage_1.glb` | Fiber-tuber crop, growth stage 1: leaf tuft (on cells planted with Dust Turnip) | 0.1 m voxels, origin at ground level. Built from Ryan's Fiber-Tuber grid (`tools/voxgen/sheets/tuber_stage_1.txt`). |
| `tuber_stage_2.glb` | Fiber-tuber crop, growth stage 2: rosette (on cells planted with Dust Turnip) | 0.1 m voxels, origin at ground level. Built from Ryan's Fiber-Tuber grid (`tools/voxgen/sheets/tuber_stage_2.txt`). |
| `tuber_stage_3.glb` | Fiber-tuber crop, growth stage 3: mature root crown (on cells planted with Dust Turnip) | 0.1 m voxels, origin at ground level. Built from Ryan's Fiber-Tuber grid (`tools/voxgen/sheets/tuber_stage_3.txt`). |
| `tuber_stage_wilted.glb` | Fiber-tuber crop, wilted: soft-rotted (on cells planted with Dust Turnip) | 0.1 m voxels, origin at ground level. Built from Ryan's Fiber-Tuber grid (`tools/voxgen/sheets/tuber_stage_wilted.txt`). |
| `live_tarantula.glb` | Live Curlyhair, matching the exuvia (`Terrarium/Tarantula/SpiderModel`; replaced `curlyhair.glb` on 2026-11-22) | 0.1 m voxels, origin at ground level, same footprint as `curlyhair`. Built from Ryan's Pack 3 grid (`tools/voxgen/sheets/live_tarantula.txt`). |
| `irrigation_junction.glb` | Drip-line valve and manifold junction (in the farm, just outside the plot's front edge) | 0.1 m voxels, origin at ground level. Built from Ryan's Pack 3 grid (`tools/voxgen/sheets/irrigation_junction.txt`). |
| `mesa_scrub_bush.glb` | Wind-bent sage scrub, 2.0 m across and 1.6 m tall (two in the farm, scattered outside the plot) | 0.2 m voxels, origin at ground level. Built from Ryan's Plateau Clutter grid (`tools/voxgen/sheets/mesa_scrub_bush.txt`). MapFillNear uses the cute variant for bird baths and rock gardens. |
| `scatter_pebbles_cluster.glb` | Three flat-topped plateau cobbles, 2.0 m × 1.6 m (two in the farm, scattered outside the plot) | 0.2 m voxels, origin at ground level. Built from Ryan's Plateau Clutter grid (`tools/voxgen/sheets/scatter_pebbles_cluster.txt`). OuterFill in Basalt Ridge and Landing Field (cute look). |
| `mesa_dry_stump.glb` | Sun-bleached dry stump on red dust, 1.2 m tall (two in the farm, scattered outside the plot) | 0.2 m voxels, origin at ground level. Built from Ryan's Plateau Clutter grid (`tools/voxgen/sheets/mesa_dry_stump.txt`). |
| `water_cistern.glb` | Steel water cistern with pipe outlets and a brass handwheel, 1.6 m across and 1.8 m tall (in the farm, beside the irrigation junction) | 0.1 m voxels, origin at ground level. Built from Ryan's Farm Logistics grid (`tools/voxgen/sheets/water_cistern.txt`). |
| `harvest_crate.glb` | Safety-orange crate packed with sun-pods, 1.0 m × 0.8 m × 0.6 m (in the farm, at the plot's front edge) | 0.1 m voxels, origin at ground level. Built from Ryan's Farm Logistics grid (`tools/voxgen/sheets/harvest_crate.txt`). MapFillNear uses the cute variant for survey camps. OuterFill in Landing Field (cute look). |
| `shipping_pallet.glb` | Slatted wood pallet with steel corner shoes, 1.4 m × 1.2 m × 0.3 m (in the farm, beside the harvest crate) | 0.1 m voxels, origin at ground level. Built from Ryan's Farm Logistics grid (`tools/voxgen/sheets/shipping_pallet.txt`). MapFillNear uses the cute variant for supply drops. OuterFill in Landing Field (cute look). |
| `dry_gulch_straight.glb` | Dry wash channel along X between 1.2 m banks, a seamless 2.0 m terrain tile (six in a row in the farm, behind the plot) | 0.2 m voxels, origin at the center of the 2.0 m cell on the ground. Built from Ryan's Dry Gulch & Plateau Rim grid (`tools/voxgen/sheets/dry_gulch_straight.txt`). |
| `plateau_rim_straight.glb` | Stepped mesa cliff edge along X, 2.0 m tall, a seamless 2.0 m terrain tile (eight in the farm's plateau rim, behind the gulch) | 0.2 m voxels, origin at the center of the 2.0 m cell on the ground. Built from Ryan's Dry Gulch & Plateau Rim grid (`tools/voxgen/sheets/plateau_rim_straight.txt`). |
| `plateau_rim_corner.glb` | Outer 90° mesa headland corner, 2.0 m tall, a 2.0 m terrain tile (one at each end of the farm's plateau rim) | 0.2 m voxels, origin at the center of the 2.0 m cell on the ground. Built from Ryan's Dry Gulch & Plateau Rim grid (`tools/voxgen/sheets/plateau_rim_corner.txt`). |
| `lab_calibration_bench.glb` | ESD calibration workbench with a backsplash rail, a drawer, a brass ground lug and a brass terminal, 2.0 m × 1.4 m × 1.0 m tall (the dome's calibration bench, under the cal station) | 0.1 m voxels, origin at ground level. Built from Ryan's Metrology Lab grid (`tools/voxgen/sheets/lab_calibration_bench.txt`). |
| `ref_meter_ls85.glb` | Benchtop reference multimeter with a blank display bay, 0.4 m × 0.35 m × 0.15 m, on the chamber cart's lid in the dome | **0.025 m voxels**, origin at ground level. Built from Ryan's Metrology Lab grid (`tools/voxgen/sheets/ref_meter_ls85.txt`). |
| `field_meter_fm3.glb` | Yellow handheld digital multimeter lying face up on Tibby's bench in The Maybe, 0.15 m × 0.25 m × 0.1 m. The dome uses `fm3_field_meter_case`. | **0.025 m voxels**, origin at ground level. Built from Ryan's Metrology Lab grid (`tools/voxgen/sheets/field_meter_fm3.txt`). |
| `env_chamber_cart.glb` | Environmental chamber on a rolling cart, 1.4 m × 1.0 m × 1.6 m tall (in the dome, right of the calibration bench) | 0.1 m voxels, origin at ground level. Built from Ryan's Environmental Chamber grid (`tools/voxgen/sheets/env_chamber_cart.txt`). |
| `dry_well_calibrator.glb` | Dry-block temperature calibrator with a keypad, a blank screen bay, a vented tower and a probe well on top, 0.25 m × 0.25 m × 0.35 m tall (on the dome's calibration bench, back right) | **0.025 m voxels**, origin at ground level. Built from Ryan's Environmental Standards grid (`tools/voxgen/sheets/dry_well_calibrator.txt`). |
| `chilled_mirror_hygrometer.glb` | Chilled-mirror dew-point hygrometer with a blank screen bay, brass gas ports and a brass optical-head cap, 0.35 m × 0.3 m × 0.15 m tall (on the dome's calibration bench, front left) | **0.025 m voxels**, origin at ground level. Built from Ryan's Environmental Standards grid (`tools/voxgen/sheets/chilled_mirror_hygrometer.txt`). |
| `portable_core_drill.glb` | Tripod core drill, 1.2 m × 1.2 m × 1.6 m tall; placed on the farm as set dressing | 0.1 m voxels, origin at ground level. Built from Ryan's Mining & Crystal Extraction grid (`tools/voxgen/sheets/portable_core_drill.txt`). |
| `ore_sorting_skip.glb` | Hopper skip heaped with quartz and rock, 1.4 m × 1.2 m × 1.0 m tall; placed on the farm as set dressing | 0.1 m voxels, origin at ground level. Built from Ryan's Mining & Crystal Extraction grid (`tools/voxgen/sheets/ore_sorting_skip.txt`). |
| `seismic_thumper.glb` | Survey thumper with a yellow hammer weight, 0.8 m × 0.8 m × 1.0 m tall; placed on the farm as set dressing | 0.1 m voxels, origin at ground level. Built from Ryan's Mining & Crystal Extraction grid (`tools/voxgen/sheets/seismic_thumper.txt`). |
| `crystal_ore_fissure.glb` | Active crystal fissure, 2.0 m × 2.0 m × 1.6 m tall (does not replace `ore_fissure.glb`); not placed in any scene yet | 0.2 m voxels, origin at ground level; crystals are `emit_crystals`. Built from Ryan's Mining & Crystal Extraction grid (`tools/voxgen/sheets/crystal_ore_fissure.txt`). |
| `crystal_ore_fissure_depleted.glb` | The same fissure mined out, gray stubs, 1.0 m tall; not placed in any scene yet | 0.2 m voxels, origin at ground level. Built from Ryan's Mining & Crystal Extraction grid (`tools/voxgen/sheets/crystal_ore_fissure_depleted.txt`). |
| `plateau_weather_mast.glb` | Weather mast, 1.8 m tall; placed on the farm as set dressing | 0.1 m voxels, origin at ground level. Built from Ryan's Outdoor Infrastructure grid (`tools/voxgen/sheets/plateau_weather_mast.txt`). OuterFill in Lab Quarter (cute look). |
| `gulch_culvert_bridge.glb` | Culvert bridge for the straight gulch, 2.0 m × 2.0 m × 1.2 m tall; placed on the farm as set dressing | 0.2 m voxels, origin at the base. Built from Ryan's Outdoor Infrastructure grid (`tools/voxgen/sheets/gulch_culvert_bridge.txt`). |
| `solar_array_skid.glb` | Tilted solar panel on a skid, 1.2 m tall; placed on the farm as set dressing | 0.1 m voxels, origin at ground level. Built from Ryan's Outdoor Infrastructure grid (`tools/voxgen/sheets/solar_array_skid.txt`). |
| `silk_winding_spool.glb` | Hand-crank silk winding spool, 0.2 m × 0.2 m × 0.2 m tall (on the dome's terrarium bench) | **0.025 m voxels**, origin at ground level. Built from Ryan's Tarantula & Optical Silk grid (`tools/voxgen/sheets/silk_winding_spool.txt`). |
| `terrarium_mister_kit.glb` | Mister bottle and feeding tongs on a tray, 0.2 m × 0.15 m × 0.2 m tall (on the dome's terrarium bench) | **0.025 m voxels**, origin at ground level. Built from Ryan's Tarantula & Optical Silk grid (`tools/voxgen/sheets/terrarium_mister_kit.txt`). |
| `tarantula_silk_skein.glb` | Coiled silk skein, 0.6 m × 0.6 m × 0.4 m tall at 0.1 m voxels (the dome's silk pickup, shown at half size) | 0.1 m voxels, origin at ground level. Built from Ryan's Tarantula & Optical Silk grid (`tools/voxgen/sheets/tarantula_silk_skein.txt`). |
| `rover_docking_pad.glb` | Rover docking pad with guide curbs, 2.2 m × 2.6 m × 0.3 m tall (in Bram's bay, sunk 0.18 m) | 0.1 m voxels, origin at ground level. Built from Ryan's Rover Docking Pad & Air Dryer grid (`tools/voxgen/sheets/rover_docking_pad.txt`). |
| `twin_column_air_dryer.glb` | Twin-column desiccant air dryer, 1.0 m × 0.8 m × 1.4 m tall (beside Bram's bay) | 0.1 m voxels, origin at ground level. Built from Ryan's Rover Docking Pad & Air Dryer grid (`tools/voxgen/sheets/twin_column_air_dryer.txt`). |
| `bitterberry_shrub.glb` | Bitterberry shrub, 1.0 m × 1.0 m × 0.9 m tall; on the farm's hills | 0.1 m voxels, origin at ground level. Built from Ryan's Shrub, Basalt & Poppy grid (`tools/voxgen/sheets/bitterberry_shrub.txt`). |
| `basalt_column_cluster.glb` | Basalt columns, 2.0 m × 2.0 m × 2.8 m tall; seven on the farm's hills | 0.2 m voxels, origin at ground level. Built from Ryan's Shrub, Basalt & Poppy grid (`tools/voxgen/sheets/basalt_column_cluster.txt`). OuterFill in Basalt Ridge (cute look). |
| `plateau_poppy.glb` | Clump of yellow poppies, 0.8 m × 0.8 m × 1.1 m tall; on the farm's hills, at 0.4 to 0.6 of its size | 0.1 m voxels, origin at ground level. Built from Ryan's Shrub, Basalt & Poppy grid (`tools/voxgen/sheets/plateau_poppy.txt`). MapFillNear uses the cute variant for telescope benches. OuterFill in Lab Quarter (cute look). |
| `mesa_butte_stack.glb` | Banded sandstone butte on a talus apron, 2.4 m × 2.4 m × 2.8 m tall; three on the farm's hills | 0.2 m voxels, origin at ground level. Built from Ryan's Environment Variants grid (`tools/voxgen/sheets/mesa_butte_stack.txt`). |
| `gulch_bend_corner.glb` | 90° bend for the dry gulch, 2.0 m × 2.0 m × 1.2 m tall; at the gulch's west end | 0.2 m voxels, origin at ground level. Built from Ryan's Environment Variants grid (`tools/voxgen/sheets/gulch_bend_corner.txt`). |
| `cavern_crystal_grotto.glb` | Underground grotto with lit crystals, 2.4 m × 2.4 m × 2.0 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Environment Variants grid (`tools/voxgen/sheets/cavern_crystal_grotto.txt`). |
| `sub_shale_tunnel.glb` | Straight underground drift along X, 2.0 m × 2.0 m × 1.6 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Environment Variants grid (`tools/voxgen/sheets/sub_shale_tunnel.txt`). |
| `sub_sump_cistern.glb` | Underground seepage sump, 2.0 m × 2.0 m × 1.6 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Environment Variants grid (`tools/voxgen/sheets/sub_sump_cistern.txt`). |
| `mesa_arch_span.glb` | Sandstone arch on a ledge, 2.8 m × 2.0 m × 2.4 m tall; one on the farm's hills | 0.2 m voxels, origin at ground level. Built from Ryan's More Environment Variants grid (`tools/voxgen/sheets/mesa_arch_span.txt`). |
| `rim_inner_corner.glb` | Banded outcrop, a convex outer corner despite its name, 2.0 m × 2.0 m × 2.0 m tall; three on the farm's hills | 0.2 m voxels, origin at ground level. Built from Ryan's More Environment Variants grid (`tools/voxgen/sheets/rim_inner_corner.txt`). |
| `sub_crystal_seam_wall.glb` | Underground wall with a lit crystal seam, 2.0 m × 2.0 m × 2.0 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's More Environment Variants grid (`tools/voxgen/sheets/sub_crystal_seam_wall.txt`). |
| `sub_pillar_vault.glb` | Underground vault on two pillars, 2.4 m × 2.4 m × 2.0 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's More Environment Variants grid (`tools/voxgen/sheets/sub_pillar_vault.txt`). |
| `terrace_ramp_block.glb` | Terrace ramp block, 2.0 m × 2.0 m × 1.8 m tall; road edges beside sloped road stretches at 0.07 m voxels, 0.7 m square (`RoadEdges`) | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/terrace_ramp_block.txt`). |
| `terrace_mid_deck.glb` | Terrace mid deck with a basalt rim, 2.0 m × 2.0 m × 1.4 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/terrace_mid_deck.txt`). |
| `terrace_upper_bluff.glb` | Terrace upper bluff with a lit crystal and sage, 2.0 m × 2.0 m × 2.8 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/terrace_upper_bluff.txt`). |
| `retaining_wall_endcap.glb` | Retaining wall endcap, 1.2 m × 2.0 m × 1.8 m tall; in the hills' terrace rows (`HillDressing`) at full size, and road edge posts at bends and slope ends at 0.07 m voxels, 0.42 m × 0.7 m (`RoadEdges`) | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/retaining_wall_endcap.txt`). |
| `terrace_switchback_block.glb` | Terrace switchback, two stair flights, 2.4 m × 2.4 m × 2.4 m tall; beside road bends at 0.07 m voxels, 0.84 m square (`RoadEdges`) | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/terrace_switchback_block.txt`). |
| `rim_overhang_shelf.glb` | Rim overhang shelf over a dark recess, 2.0 m × 2.0 m × 2.0 m tall; not placed | 0.2 m voxels, origin at ground level. Built from Ryan's Terrace grid (`tools/voxgen/sheets/rim_overhang_shelf.txt`). |
| `geodesic_lab.glb` | The calibration lab's outside, a geodesic half dome 9.6 m across with its airlock vestibule (`Airlock/Lab`); east of the plot | 0.2 m voxels, origin at the dome centre at ground level, airlock facing −Z. Built by `geodesic_lab()` in `tools/voxgen/build_models.py`. The lit panels `emit_lab_l1..l3` show by lab size (`LabExterior`). Collision is `Airlock/Lab/Body`. |
| `dome_hvac_chiller.glb` | The lab's chiller, 2.0 m × 1.6 m × 1.6 m tall, beside the dome, on the side facing Bram's bay (`Airlock/Lab/ChillerModel`) | 0.2 m voxels, origin at ground level. Built from Gemini Neon's grid (`tools/voxgen/sheets/dome_hvac_chiller.txt`). |
| `cal_pad_sign.glb` | Sign at the field calibration pad, 1.6 m × 1.0 m × 1.8 m tall (`FieldCalPad/SignModel`) | 0.2 m voxels, origin at ground level. Built from Gemini Neon's grid (`tools/voxgen/sheets/cal_pad_sign.txt`). |
| `way_up_beacon_post.glb` | Teal beacon post at WAY UP pads from depth 1 down in the Lava Tubes, Colony Mine, Flooded Aquifer, Olympus Caves and Valles Marineris | 0.1 m voxels, origin at ground level, 0.6 m × 0.6 m × 3.0 m tall. Built from Gemini’s grid (`tools/voxgen/sheets/way_up_beacon_post.txt`). |
| `cobalt_body.glb`, `cobalt_leg.glb` | The Cobalt Sentinel's body and one leg, put together and moved by `TarantulaRig` (the wild one in the tunnels and the one in its tank) | 0.025 m voxels, origin at ground level. Built from Ryan's rigged spider grids (`tools/voxgen/sheets/cobalt_body.txt`, `cobalt_leg.txt`). |
| `sentinel_crib.glb` | The Cobalt Sentinel's tank in the dome | 0.05 m voxels, origin at ground level, glass see-through. Built from Ryan's crib grid (`tools/voxgen/sheets/sentinel_crib.txt`), without its built-in spider. |
| `substrate_frontier_moss_crib.glb` | Damp frontier moss & slate, placed in the dome tanks when a player lays it | 0.025 m voxels, 0.5 × 0.1 × 0.4 m, same origin as `sentinel_crib.glb`. Built by `tools/voxgen/build_substrates.py`. |
| `substrate_rust_sand_crib.glb` | Dry rust sand & shale, placed in the dome tanks when a player lays it | 0.025 m voxels, 0.5 × 0.05 × 0.4 m, same origin as `sentinel_crib.glb`. Built by `tools/voxgen/build_substrates.py`. |
| `river_reeds.glb` | Reeds along the West River and its lake, placed by `river_look.gd` | 0.05 m voxels, origin at the base. Built by Astra with `tools/voxgen/build_river_plants.py`. |
| `river_sedge.glb` | Flowering sedge tufts on the West River's banks | 0.05 m voxels, origin at the base. Built by Astra with `tools/voxgen/build_river_plants.py`. |
| `river_pebbles.glb` | Wet pebbles at the West River's shore | 0.05 m voxels, origin at the base. Built by Astra with `tools/voxgen/build_river_plants.py`. |
| `river_bridge_wall.glb` | Side wall of the West River's road bridge, 11.0 m × 4.0 m × 0.5 m, one a side | 0.1 m voxels, origin at the base; its foot stands under the water. Built by Astra with `tools/voxgen/build_river_bridge.py`. |
| `river_leaper.glb` | The fish that jumps out of the West River's deep water (looks only) | 0.05 m voxels. Built by Astra with `tools/voxgen/build_river_bridge.py`. |

Each slot's `model_scale` sets the voxel size (0.025 m, 0.1 m, 0.2 m or 0.5 m by class), assuming 1 export unit = 1 voxel. Full spec, palettes and the `emit_*` naming rule for glowing parts: `docs/art/voxel_models.md`.

Soil tiles: `soil_untilled.glb` and `soil_tilled.glb` (0.1 m voxels, centered on the cell; built from Gemini's layer grids in `tools/voxgen/sheets/soil_*.txt`) are packed into `soil_tiles.tres`, a MeshLibrary whose item IDs match `FarmGrid.Tile` (0 = soil_untilled, 1 = soil_tilled). It is assigned to `SoilGrid.mesh_library_override`. After changing either tile, rebuild it with `Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/voxgen/build_soil_library.gd`.

Rocks: each rock is a `StaticBody3D` on `collision_layer = 5` (world + signal_occluder) with a box `Shape`, so LOS keeps working whatever the `Model` slot shows. Keep that layer if you replace them.


## Outer biomes (slice 370)

`OuterFill` uses the rounded models from `assets/voxels_cute/` at varying sizes. The four new models use 0.1 m voxels in `build_models.py`. Regenerate their rounded versions with `build_cute.py <list.txt> --bevel 0.18`. The survey flag, beacon and debris use the existing sheet palettes and emit parts with a 0.12 bevel.

| File | Placement in the cute look |
|---|---|
| `steam_vent.glb` | Basalt Ridge column field, with steam particles |
| `cracked_crater.glb` | Basalt Ridge impact site and Lab Quarter lander wreck |
| `basalt_arch.glb` | Basalt Ridge, a natural arch with a hot seam in its crown |
| `basalt_organ.glb` | Basalt Ridge, stepped basalt pipes with hot crowns |
| `basalt_fault.glb` | Basalt Ridge, fallen columns along a lava seam |
| `frozen_pond.glb` | Frost Flats, with a snow lip and bands of blue ice |
| `snow_pebbles.glb` | Frost Flats pond edge |
| `polar_ice_spire.glb` | Frost Flats pond and ridge |
| `polar_frost_drift.glb` | Frost Flats snow banks |

## The shuttle (slices 413 and 498)

The Tubby Hopper, cute look only: the classic look draws `ShuttleModel.BOXES` instead. All five are smooth meshes, not voxels, written straight to `assets/voxels_cute/`: the ship, the dock and the hats by `python tools/voxgen/cute498_shuttle.py`, then the pad and the drifts by `cute413_shuttle.py` (which would also write the older ship over the new one: run 498 last). Their unit is 1 m, their origin is the middle of the pad at ground level, the nose is +X and the door is on +Z.

| File | What | Notes |
|---|---|---|
| `env_shuttle.glb` | The ship (`ShuttleModel`): at Phobos, Deimos, the Belt and Frostline Base, and at 0.7 size on the farm's Landing Field (`PadShuttle`) | Parts that move, each by its own node name: `door`, `legs`, `bubble` (in the level on the roof), `pod_a` / `pod_b` with `emit_thruster_a` / `_b` and `emit_flame_a` / `_b`, and the eyelids `lid_a` / `lid_b` over the headlamps. Lamps: the `emit_*` parts. Its colours, wear and soft shade are painted on the corners (`COLOR_0`), so it has one material per finish: `ShuttleModel.cute` turns that paint on. 498 prints where the eyelids turn (`ShuttleModel.LID_AT`, `LID_AXIS`): copy them over if the headlamps move. |
| `env_shuttle_dock.glb` | The step under the door and the cargo behind the ship, on the hubs' pads | Fills the wings' two collision boxes, so nothing solid is unseen. |
| `env_shuttle_hats.glb` | What the ship wears: a different hat at each of its five stops (`ShuttleModel.suit`) | One part `hat_<stop>` for each, in the ship's own frame; only the stop's own is shown (`"hat"` in `MoonLook.*_PAD`). `emit_hat_phobos` is the hard hat's lamp. |
| `env_shuttle_pad.glb` | The hubs' landing pad (`MoonLook.add_lander_pad`), and small on the farm's slab (`LandingDressing`) | The deck's top is 0.1 m up, as the classic drum's is. Its materials are named by their colours; `MoonLook.cute_pad` repaints the plates and marks per place (`*_PAD`) and adds the stop's number as dots. No collision. |
| `env_shuttle_drift.glb` | What the thrusters blew up against the pad's rim, at the hubs (`MoonLook._add_drift`) | Three drifts, `drift_a` to `drift_c`, each with its `stones_*`; a place has its own pick of them (`"drifts"` in `MoonLook.*_PAD`). Pale in the file and tinted per place: grit on the moons and the Belt, snow at Frostline Base. It keeps off the trails and the door side. No collision. |

## The Quills (slice 408)

The lost family at the landing spot 40 m east of the colony datum, cute look only: the classic look and a missing file get the plain shapes built in `QuillShip`. The ship is a smooth mesh, not voxels, written straight to `assets/voxels_cute/` by `python tools/voxgen/cute408_quills.py`. Its origin is on the ground under the middle and its front faces −Z. The crew are `cast_ondine.glb`, `cast_pim.glb` and `cast_ballast.glb`, below.

| File | What | Notes |
|---|---|---|
| `quill_ship.glb` | The Quills' ship: a cream pod with a glass dome, sage fins and three legs | Unit 0.1 m. The hull leans 7° over the front right leg, which is bent at a bandaged knee. The bent leg stays bent. |

## The star scope (slice 453)

Captain Quill's star scope and what the colony's datum gets at the end of Who Is Lost?, cute look only: the classic look and a missing file get the plain shapes built in `StarScope`. All three are smooth meshes, not voxels, written straight to `assets/voxels_cute/` by `python tools/voxgen/cute453_star_scope.py`. Each origin is on the ground under the middle and each front faces −Z.

| File | What | Notes |
|---|---|---|
| `star_scope_stand.glb` | A three-legged wooden stand with brass braces | Unit 0.062 m (`StarScope.VOXEL_M`). One stands by the ship and one at the colony's datum. Its top is 23 units up (`StarScope.STAND_TOP_VOXELS`). |
| `star_scope.glb` | The brass and cream scope, with a level vial on its base | Unit 0.062 m. Its origin is under its base, so it sits on a stand's top. It moves to the stand the next sight is wanted at. |
| `pim_sign.glb` | Pim's signpost: a small house, an arrow and Orin's hat hung on the post | Unit 0.07 m (`StarScope.SIGN_VOXEL_M`). Shown once the quest is done. The words are a label, not part of the mesh. |

## The ping set and Nana Bea's pod (slice 455)

What Three Rings puts on the ground, cute look only: the classic look and a missing file get the plain shapes built in `PingWorld`. All four are smooth meshes, not voxels, written straight to `assets/voxels_cute/` by `python tools/voxgen/cute455_three_rings.py`. Each origin is on the ground under the middle and each front faces −Z.

| File | What | Notes |
|---|---|---|
| `ping_post.glb` | One post of the ping set: a small box with a dial, and a dish | Unit 0.075 m (`PingWorld.POST_VOXEL_M`). Up to four, where players put them, until the pod is found. The number is a label. |
| `ping_case.glb` | The felt-lined case the four posts come in | Unit 0.062 m (`PingWorld.CASE_VOXEL_M`). Beside the Quills' ship from the offer on. |
| `ping_flag.glb` | The flag on the spot marked on the ping set's map | Unit 0.085 m (`PingWorld.FLAG_VOXEL_M`). |
| `supply_pod.glb` | The round, dented pod: door open with a note on it, and a teapot in a cosy tied on with aerial cable | Unit 0.088 m (`PingWorld.POD_VOXEL_M`). Placed only once it has been found, and it stays. |

## Environment props and season variants (slice 263)

Gemini Neon layer grids of 2026-12-09, copied to `tools/voxgen/sheets/` and built with `python tools/voxgen/build_new_sheets.py <name>[:<voxel_m>]` (0.1 m voxels unless noted; origin at ground level, front facing −Z). No grid needed fixes: every one has even rows and a single connected body. Slice 264 places them.

| File | What | Size | Notes |
|---|---|---|---|
| `zone_aquifer_walkway.glb` | Aquifer-zone walkway tile | 1.6 × 0.8 × 0.8 m | 0.1 m voxels, built by `build_new_sheets.py`. Placed in the Aquifer hub, slice 279. |
| `env_ventifact_rock.glb` | Wind-carved ventifact rock, fluted windward flank | 1.4 × 1.2 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge (cute look). |
| `env_ventifact_rock_b.glb` | Low ventifact rock, second shape | 1.6 × 0.7 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge (cute look). |
| `env_dust_drift.glb` | Wind-blown dust drift | 1.6 × 0.4 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge, Lab Quarter and Landing Field (cute look). |
| `env_frost_patch.glb` | Winter-morning CO2 frost patch (seasonal) | 1.6 × 0.2 × 1.6 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Frost Flats (cute look). |
| `env_frost_rock.glb` | Frost-rimed rock (seasonal) | 1.2 × 0.9 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Frost Flats (cute look). |
| `env_crater_rim_small.glb` | Small crater rim arc | 2.0 × 0.6 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Lab Quarter (cute look). |
| `env_layered_outcrop.glb` | Layered sedimentary outcrop | 2.0 × 1.4 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge (cute look). |
| `env_hematite_blueberries.glb` | Scatter of hematite spherules | 1.2 × 0.3 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Lab Quarter (cute look). |
| `env_dust_devil_track.glb` | Dust-devil track scar, one voxel thick | 2.4 × 0.1 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. Not placed. |
| `env_old_lander_debris.glb` | Old lander debris | 1.6 × 0.8 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Lab Quarter and Landing Field (cute look). |
| `env_survey_stake_flag.glb` | Survey stake with a flag | 0.6 × 1.8 × 0.6 m | 0.1 m voxels, built by `build_new_sheets.py`. Flag lamp `G1` is the `emit_flag_light` part. Placed at the corners of the river plant's pad (`river_pump_site.gd`, slice 389) and round the belt hub (`belt_hub.gd`). OuterFill in Lab Quarter and Landing Field (cute look). |
| `env_greenhouse_moss_patch.glb` | Greenhouse moss patch, growing | 1.4 × 0.6 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Lab Quarter and Landing Field (cute look). |
| `env_greenhouse_moss_patch_dormant.glb` | Greenhouse moss patch, dormant (swaps with the growing one) | 1.4 × 0.5 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. Not placed. |
| `env_lichen_crust_rock.glb` | Lichen-crusted rock | 1.0 × 0.8 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge and Lab Quarter (cute look). |
| `env_storm_marker_beacon.glb` | Storm marker beacon (for the storm event) | 0.6 × 1.6 × 0.6 m | 0.1 m voxels, built by `build_new_sheets.py`. Lamp `G` is the `emit_beacon` part. Placed by `EnvScatter.storm_props` on storm days (5 round the farm). OuterFill in Landing Field (cute look). |
| `env_wind_sock_mast.glb` | Wind-sock mast | 1.4 × 2.0 × 0.6 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Lab Quarter and Landing Field (cute look). |
| `env_ice_cliff_chunk.glb` | Chunk of ice cliff | 1.6 × 1.2 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Frost Flats (cute look). |
| `env_basalt_rubble_variant.glb` | Basalt rubble pile, variant of the basalt cluster | 1.4 × 0.6 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py`. OuterFill in Basalt Ridge (cute look). |
| `zone_ice_stalactite.glb` | Ice-cave stalactite cluster (hangs from a rock plate) | 1.0 × 1.6 × 0.8 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Not placed: needs a ceiling height. |
| `zone_lava_glass_shard.glb` | Lava-tube volcanic glass shards | 1.0 × 1.2 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_basalt_pillar_stub.glb` | Broken basalt column stub | 1.6 × 1.6 × 1.6 m | 0.2 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_aquifer_mineral_crust.glb` | Aquifer mineral crust on a rock lip | 1.4 × 0.5 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_moon_regolith_boulder.glb` | Phobos / Deimos regolith boulder | 1.6 × 1.2 × 1.6 m | 0.2 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_belt_ore_chunk.glb` | Belt ore chunk | 1.0 × 0.8 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed: one on each belt claim hold's rock (`BeltClaim._add_ore_chunk`, slice 291), and in the Belt outpost deck's clutter (ZoneEnvDressing, zone scatter). |
| `zone_phobos_grooved_rock.glb` | Phobos grooved rock | 1.6 × 1.0 × 1.2 m | 0.2 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_valles_layered_slab.glb` | Valles layered sedimentary slab | 1.6 × 1.2 × 1.2 m | 0.2 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_olympus_lava_bomb.glb` | Olympus lava bomb | 1.2 × 0.9 × 1.0 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_salt_crust.glb` | Dry-zone salt crust | 1.6 × 0.3 × 1.6 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |
| `zone_polar_co2_slab.glb` | Polar CO2 ice slab | 1.4 × 0.6 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). OuterFill in Frost Flats (cute look). |
| `zone_cave_drip_pool.glb` | Cave drip pool | 1.2 × 0.5 × 1.2 m | 0.1 m voxels, built by `build_new_sheets.py` (slice 281). Placed by slice 282 (ZoneEnvDressing, zone scatter). |

Season variants (`_mossy`, `_overrun`, `_rain`, `_snow`) of the farm's rocks, shrub and basalt columns. Each swaps in for its base model on the same footprint (some are 1–2 voxels taller or deeper, see the sheet). They regenerate byte for byte from the sheets with `build_new_sheets.py`. Not placed.

| Files | Base | Voxel size |
|---|---|---|
| `boulder_a_mossy.glb`, `boulder_a_overrun.glb`, `boulder_a_rain.glb`, `boulder_a_snow.glb` | `boulder_a.glb` | 0.2 m |
| `boulder_b_mossy.glb`, `boulder_b_overrun.glb`, `boulder_b_rain.glb`, `boulder_b_snow.glb` | `boulder_b.glb` | 0.2 m |
| `boulder_c_mossy.glb`, `boulder_c_overrun.glb`, `boulder_c_rain.glb`, `boulder_c_snow.glb` | `boulder_c.glb` | 0.2 m |
| `boulder_d_mossy.glb`, `boulder_d_overrun.glb`, `boulder_d_rain.glb`, `boulder_d_snow.glb` | `boulder_d.glb` | 0.2 m |
| `bitterberry_shrub_mossy.glb`, `bitterberry_shrub_overrun.glb`, `bitterberry_shrub_rain.glb`, `bitterberry_shrub_snow.glb` | `bitterberry_shrub.glb` | 0.1 m |
| `basalt_column_cluster_mossy.glb`, `basalt_column_cluster_overrun.glb`, `basalt_column_cluster_rain.glb`, `basalt_column_cluster_snow.glb` | `basalt_column_cluster.glb` | 0.2 m |

## The player character (slice 414)

The Remote Operator in the cute look is two models in `assets/voxels_cute/`, both in meters, facing −Z, feet at the origin. The classic look still builds it from simple shapes in code. The rounded fuel can it carries is there too.

| File | What it is | Notes |
| --- | --- | --- |
| `remote_operator.glb` | The scruffy field tech: hooded suit, face, scarf, calibration tags on the chest, a backpack with a bedroll, a big gauge and a wrench, a crash-test marker on the hood, meter | Built by `tools/voxgen/cute414_operator.py`. Every moving part is its own node, placed on its joint. Suit cloth is a part of its own, so `set_suit` can recolour it for guests. Hats hide `goggles` (which also holds the hood's marker) and `hair_out`. |
| `operator_wear.glb` | The loadout clothes, and the panels and sleeves of the lab coat in a player's colour | Built by `tools/voxgen/cute414_operator_wear.py`. One node a piece, named after the loadout part's id (`_l` and `_r` for legs, `_sleeve_l`, `_sleeve_r`, `_cuff_l` and `_cuff_r` for upper and lower arms, `_roll` for the blanket on the pack). |
| `fuel_can.glb` | The fuel can in the hand and on the rover's rack | Built by `tools/voxgen/cute414_fuel_can.py` in the same 0.05 m units, size and origin as the voxel can it stands in for. |
| `cast_bram.glb` | Bram's whole body in the cute look | Built by `tools/voxgen/cast464_bram.py` with the shared `cast464_kit.py`. Parts stand at their joints in meters (see `scripts/npc/cast_art.gd`); 29,726 triangles in 40 surfaces. |
| `cast_kestrel.glb` | Kestrel's whole body and her pack in the cute look | Built by `tools/voxgen/cast464_kestrel.py` with the shared `cast464_kit.py`; 29,860 triangles in 41 surfaces. |
| `cast_lin.glb` | Dr. Lin's whole body and her satchel in the cute look | Built by `tools/voxgen/cast464_lin.py` with the shared `cast464_kit.py`; 29,814 triangles in 36 surfaces. |
| `cast_ondine.glb` | Captain Ondine Quill's whole body, her chart and her pencils in the cute look | Built by `tools/voxgen/cast464_ondine.py` with the shared `cast464_kit.py`; 29,944 triangles in 37 surfaces. |

`OperatorArt` (`scripts/walker/operator_art.gd`) reads both, and `WalkerModel` puts the parts together. Keep the node names when you change a model. `tools/voxgen/glb_joints.py` moves parts onto their joints and lights the face a little, so it stays readable under the hood; both generators run it.

## The main cast, modelled (slice 465)

People from the farm as modelled bodies for the cute look, in `assets/voxels_cute/`, in meters, facing −Z, feet at the origin. The classic look keeps the bodies `NpcFigure` builds from boxes. `CastArt` (`scripts/npc/cast_art.gd`) lists the parts a model needs: one node a part, standing on its joint. The colors are vertex colors with soft contact shade painted in. `tools/voxgen/cast_sculpt.py` holds the shared clay (solids, cloth, hair, eyes, hands, boots) for the scripts below.

| File | What it is | Notes |
| --- | --- | --- |
| `cast_roz.glb` | Roz: straw hat with patches, curls, a grin, an open work jacket and three phones on her belt | Built by `tools/voxgen/cast465_roz.py`. The hat is `head__SunHat`. |
| `cast_tibby.glb` | Dr. Tibby: riveted goggles, a wild knot of hair, a knitted collar, one sleeve still smoking | Built by `tools/voxgen/cast465_tibby.py`. The cup is `arm_l__Teacup` and stands at the grip, so the figure can keep it level. |
| `cast_rill.glb` | Rick: a head of tight curls, a yellow toggle coat with a hood, wellies, a clipboard | Built by `tools/voxgen/cast465_rill.py`. The coil over the shoulder is `torso__HoseCoil`; the figure keeps one hand on it and the clipboard against the chest. |
| `cast_nana.glb` | Nana Bea in the cute look: hand-knitted cardigan, goggles in a silver bun | Built by `tools/voxgen/cast465_nana.py`. Her needles and the scarf are one hidden part, `torso__Knitting`, shown by `knit()` |
| `cast_aggie.glb` | Aggie Tolliver in the cute look: mustard overalls with the B, fists on her hips, one eyebrow up | Built by `tools/voxgen/cast474_aggie.py` on `cast474_kit.py`. The braid is `head__SideBraid`, the letter `torso__PocketB`. Trousers are one form cut at the hip, so her legs lean instead of sliding (`CAMP_LEANERS`) |
| `cast_bertram.glb` | Bertram Ngo in the cute look: a long apron, a red neckerchief, hands wringing, worried brows | Built by `tools/voxgen/cast474_bertram.py` on `cast474_kit.py`. The tall hat is `head__CooksHat` |
| `cast_juniper.glb` | Juniper Sato in the cute look: a black bob, an open smile, one arm up and pointing | Built by `tools/voxgen/cast474_juniper.py` on `cast474_kit.py`. The hand that points is `arm_l__PointingHand`; the figure lowers that arm to rest and to walk |
| `cast_wendell.glb` | Wendell Pryce in the cute look: white hair swept back, round brass glasses, a brass ruler and a stack of cards | Built by `tools/voxgen/cast474_wendell.py` on `cast474_kit.py`. The ruler stands out to his side, clear of the B on his pocket |
| `cast_philippa.glb` | Philippa in the cute look: three silver rolls with a red pencil through them, a plum dress, a fringed rose shawl held shut | Built by `tools/voxgen/cast474_philippa.py` on `cast474_kit.py` |
| `cast_chet.glb` | Chet in the cute look: a great ginger swoop of hair, a moustache, an open neon vest with silver bands, one hand on his hip and a thumb up | Built by `tools/voxgen/cast474_chet.py` on `cast474_kit.py` |
| `cast_bunting.glb` | Bunting Okafor-Lund in the cute look: patched top hat, striped waistcoat, brass speaking horn | Built by `tools/voxgen/cast465_bunting.py`. She holds the horn in `arm_r`, the hand the game puts it in, so she is the mirror of her picture |
| `cast_pim.glb` | Pim Quill, 11: a mop of curls, patched yellow overalls, his map of everything (lunch included) and a red crayon | Built by `tools/voxgen/cast493_pim.py`; 29,863 triangles in 23 surfaces. The map is `arm_l__Map`, the crayon `arm_r__Crayon`. `QuillShip` makes him breathe and blink. |
| `cast_ballast.glb` | Ballast, the Quills' egg-shaped robot: riveted shell, a worried face behind glass, two brass weights, a spirit level that is off | Built by `tools/voxgen/cast493_ballast.py`; 29,830 triangles in 18 surfaces. Its brows and mouth are the `head` part, its eyes blink. The folded paper under the left boot is meant. |
| `cast_odile.glb` | Odile Brack, 61, lifeguard of Pucker Lake: a white frilled bathing cap, a sun-faded red jacket, a teal swimsuit, bare feet | Built by `tools/voxgen/cast489_odile.py` on `cast474_kit.py`; 29,992 triangles in 31 surfaces. Her arms and legs are cut at the elbow and knee (`fore_l`, `shin_l`...), so `NpcFigure.act()` can seat her. She carries `torso__Whistle` and `torso__Binoculars`; `head__WhistleUp` is the same whistle at her lips, shown only while she blows. |
| `pucker_commodore.glb` | The Commodore, Odile's friend: a pearly fish as round as a melon, coral fins, heavy lids, very serious | Built by `tools/voxgen/cast489_commodore.py`; 11,308 triangles in 9 surfaces. Dorsal, tail, both fins and the bubble are nodes of their own; `PuckerCommodore.make()` moves them. |
| `fish_pucker_dace.glb` | The dace, a younger and slimmer sibling of the Commodore: pale pink, a coral kissing mouth, big shy eyes | Built by `tools/voxgen/fish490_pucker_dace.py`; 5 meshes, 5,694 triangles in 7 surfaces (body 4,084, dorsal 418, fin_l 338, fin_r 338, tail 516), 162 KB. `PuckerFish.make("pucker_dace")` moves the parts. |
| `fish_rustwhisker_mudminnow.glb` | The mudminnow in a rust-red scarf, with two orange whiskers | Built by `tools/voxgen/fish490_rustwhisker_mudminnow.py`; 8 meshes, 7,194 triangles in 11 surfaces (body 4,256, dorsal 418, fin_l 338, fin_r 338, scarf 448, tail 516, whisker_l 440, whisker_r 440), 204 KB. `PuckerFish.make("rustwhisker_mudminnow")` moves the parts. |
| `fish_grumble_tetra.glb` | A small purple studded tetra with a permanent frown and cross brows | Built by `tools/voxgen/fish490_grumble_tetra.py`; 5 meshes, 5,516 triangles in 7 surfaces (body 4,386, dorsal 258, fin_l 258, fin_r 258, tail 356), 163 KB. `PuckerFish.make("grumble_tetra")` moves the parts. |
| `fish_dribble_goby.glb` | A mint goby with frog eyes up top and a drip of water from its chin | Built by `tools/voxgen/fish490_dribble_goby.py`; 7 meshes, 5,778 triangles in 12 surfaces (body 4,068, dorsal 338, drip_a 170, drip_b 170, fin_l 258, fin_r 258, tail 516), 169 KB. `PuckerFish.make("dribble_goby")` moves the parts. |
| `fish_pickle_eel.glb` | An eel that is a warty green pickle, with buck teeth and a curled tail | Built by `tools/voxgen/fish490_pickle_eel.py`; 5 meshes, 6,144 triangles in 7 surfaces (body 4,636, dorsal 338, fin_l 258, fin_r 258, tail 654), 186 KB. `PuckerFish.make("pickle_eel")` moves the parts. |
| `fish_bathing_cap_bream.glb` | A blue bream in a white dimpled swim cap with a chin strap | Built by `tools/voxgen/fish490_bathing_cap_bream.py`; 5 meshes, 7,526 triangles in 9 surfaces (body 5,996, dorsal 338, fin_l 338, fin_r 338, tail 516), 210 KB. `PuckerFish.make("bathing_cap_bream")` moves the parts. |
| `fish_towel_stripe_darter.glb` | A darter in a striped beach towel, eyes shut happy, padding on its fins | Built by `tools/voxgen/fish490_towel_stripe_darter.py`; 5 meshes, 3,858 triangles in 6 surfaces (body 2,488, dorsal 338, fin_l 258, fin_r 258, tail 516), 111 KB. `PuckerFish.make("towel_stripe_darter")` moves the parts. |
| `fish_waterwing_sunfish.glb` | A gold sunfish wearing orange arm floats on its fins | Built by `tools/voxgen/fish490_waterwing_sunfish.py`; 5 meshes, 6,522 triangles in 9 surfaces (body 3,168, dorsal 418, fin_l 1,210, fin_r 1,210, tail 516), 184 KB. `PuckerFish.make("waterwing_sunfish")` moves the parts. |
| `fish_parasol_char.glb` | A teal char with cream spots and a red parasol for a dorsal fin | Built by `tools/voxgen/fish490_parasol_char.py`; 5 meshes, 5,150 triangles in 9 surfaces (body 3,722, dorsal 396, fin_l 258, fin_r 258, tail 516), 148 KB. `PuckerFish.make("parasol_char")` moves the parts. |
| `fish_blue_hour_trout.glb` | A navy trout with a row of glowing lamps along its side | Built by `tools/voxgen/fish490_blue_hour_trout.py`; 6 meshes, 6,112 triangles in 8 surfaces (body 3,302, body__Lights 1,440, dorsal 338, fin_l 258, fin_r 258, tail 516), 182 KB. `PuckerFish.make("blue_hour_trout")` moves the parts. |
| `pucker_chair.glb` | Odile's lifeguard chair: 3 m of white timber, a ladder, a faded coral and white umbrella (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 6,262 triangles in 4 surfaces. `Seat` is where her feet rest, not where she sits. `PuckerProps.make("chair")` shows it. |
| `pucker_hut.glb` | The lifeguard's hut, as big as a wardrobe: striped boards, half a door, a radio on the sill (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 11,304 triangles in 6 surfaces. The words hang on `Board`; the lantern's flame is a part of its own. `PuckerProps.make("hut")` shows it. |
| `pucker_towel_rack.glb` | Forty folded towels that nobody has used (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,828 triangles in 2 surfaces. Ten to a shelf. `PuckerProps.make("towel_rack")` shows it. |
| `pucker_sign.glb` | The beach sign, with an empty board (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 3,284 triangles in 3 surfaces. The game writes on `Words`. `PuckerProps.make("sign")` shows it. |
| `pucker_float_line.glb` | Six meters of rope and painted floats (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 5,498 triangles in 3 surfaces. `EndL` and `EndR` are its eyes. `PuckerProps.make("float_line")` shows it. |
| `pucker_buoy.glb` | A bell-shaped buoy with a round plate for its number (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 2,246 triangles in 3 surfaces. `Number` and `NumberBack`. `PuckerProps.make("buoy")` shows it. |
| `pucker_settling_pan.glb` | A low pan of orange mud, raked in rings (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 6,074 triangles in 3 surfaces. `Inlet` and `Mud`. `PuckerProps.make("settling_pan")` shows it. |
| `pucker_drum.glb` | The limestone drum: a slatted barrel of white stones and its water wheel (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,332 triangles in 6 surfaces. The wheel and barrel are one part that turns. `PuckerProps.make("drum")` shows it. |
| `pucker_raft.glb` | The sounding raft: planks on drums, a reel, a lead on its line (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,048 triangles in 6 surfaces. The reel is a part that turns. `PuckerProps.make("raft")` shows it. |
| `pucker_headwall.glb` | The old mine drain: a stone wall, three rusty pipes, an iron door (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 12,828 triangles in 5 surfaces. The door and the moss are parts of their own. `PuckerProps.make("headwall")` shows it. The lake draws it, with the fan, `PuckerLook.HEADWALL_SCALE` times as big (slice 550). |
| `pucker_fan.glb` | Fan 9: a mine fan in a thin cream hoop, six blades in two blues, a red hub, a tag on a string (slices 491, 550) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 5,968 triangles in 5 surfaces. The blades are a part that turns. `PuckerProps.make("fan")` shows it. |
| `pucker_dock.glb` | The swimmers' dock: six meters of planks, rope rails, a white ladder (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,052 triangles in 3 surfaces. `PuckerProps.make("dock")` shows it. |
| `pucker_umbrella.glb` | A beach umbrella with a mat and a towel, in three color sets, open or folded (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,650 triangles in 15 surfaces. One set shows at a time, about 3,100 triangles. `PuckerProps.make("umbrella")` shows it. |
| `pucker_float_ring.glb` | A yellow and white swimming ring with coral bands (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 2,998 triangles in 3 surfaces. `PuckerProps.make("float_ring")` shows it. |
| `pucker_bathing_cap.glb` | A white bathing cap of rubber petals with a coral flower (slice 491) | Built by `tools/voxgen/prop491_pucker.py` on `prop491_kit.py`; 7,442 triangles in 2 surfaces. Its origin is the crown of the head. `PuckerProps.make("bathing_cap")` shows it. |
| `burrow_bay.glb` | one bed in the room: brick, frame and glass over the soil (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 2,904 triangles in 4 surfaces. `BurrowEndProps.make("bay")` shows it. |
| `burrow_bench.glb` | the potting bench with its pots, trowel, bark and work lamp (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 7,971 triangles in 5 surfaces. `BurrowEndProps.make("bench")` shows it. |
| `burrow_cards.glb` | the wall of framed cards, drawings only (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 3,894 triangles in 4 surfaces. `BurrowEndProps.make("cards")` shows it. |
| `burrow_chair1.glb` | the worn chair (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 2,280 triangles in 2 surfaces. `BurrowEndProps.make("chair1")` shows it. |
| `burrow_chair2.glb` | the chair that looks new (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 2,196 triangles in 2 surfaces. `BurrowEndProps.make("chair2")` shows it. |
| `burrow_door.glb` | its glass door and stone step (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 1,950 triangles in 3 surfaces. `BurrowEndProps.make("door")` shows it. |
| `burrow_house.glb` | Burrow End's glasshouse: brick, timber, glass, beds and vines inside (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 11,992 triangles in 4 surfaces. `BurrowEndProps.make("house")` shows it. |
| `burrow_lamp.glb` | its red porch lamp (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 1,488 triangles in 4 surfaces. `BurrowEndProps.make("lamp")` shows it. |
| `burrow_porch.glb` | the room's porch and inner doors (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 4,440 triangles in 4 surfaces. `BurrowEndProps.make("porch")` shows it. |
| `burrow_red_lamp.glb` | a red work lamp on its cord, used twice (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 1,490 triangles in 3 surfaces. `BurrowEndProps.make("red_lamp")` shows it. |
| `burrow_shell.glb` | the room's walls, ribs and walk (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 6,324 triangles in 3 surfaces. `BurrowEndProps.make("shell")` shows it. |
| `burrow_sign.glb` | its name board, used twice (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 828 triangles in 3 surfaces. `BurrowEndProps.make("sign")` shows it. |
| `burrow_stove.glb` | the small stove and its pipe (slice 515b) | Built by `tools/voxgen/prop515b_burrow.py`; 3,712 triangles in 4 surfaces. `BurrowEndProps.make("stove")` shows it. |
| `elevator_door.glb` | The canyon door of the elevator: two brass leaves under a sea-green half sun, in an arch of canyon rock (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 10,012 triangles in 10 surfaces. `open` slides the leaves and the card goes with the right one. `Words` hangs on the card, `Step` is where a visitor stands. `ElevatorProps.make("door")` shows it. |
| `elevator_car.glb` | The car as a room of 6 by 6 m: plum and brass, checked tiles, a folding gate; no south wall and a low east one (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 13,740 triangles in 7 surfaces. `gate` folds the gate. Nine markers say where the lever, bell, keys, port, gauge, barometer, stool, Merritt and the words go. `ElevatorProps.make("car")` shows it. |
| `elevator_shaft.glb` | The rock the car goes past: three courses that the game stacks and tints, and a landing in five slices (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 6,785 triangles in 22 surfaces. `height` slides it, in meters of the canyon. `ElevatorProps.make("shaft")` shows it. |
| `elevator_lever.glb` | The car's lever on its plum stand; five notches are dull from use, the sixth is polished (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 4,186 triangles in 5 surfaces. `notch` turns the arm. `ElevatorProps.make("lever")` shows it. |
| `elevator_bell.glb` | The car's bell with its hammer on a plum board (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,834 triangles in 5 surfaces. `lift` draws the hammer back, `strike` lets it go. `ElevatorProps.make("bell")` shows it. |
| `elevator_key_board.glb` | Six hooks: five keys with tags in the floors' colors, and a duster hung just so (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 4,617 triangles in 3 surfaces. `Keys` of the car is its place. `ElevatorProps.make("key_board")` shows it. |
| `elevator_drum_house.glb` | The winding drum on its frame, its cable, motor and notice board (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 12,266 triangles in 7 surfaces. `turn` winds the drum and the wheel above it. `Card` and `TagBoard` are on the board. `ElevatorProps.make("drum_house")` shows it. |
| `elevator_tag_board.glb` | The shaft drawn as a board with five hooks for tags (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,084 triangles in 4 surfaces. `Tag1` is the lowest hook. `ElevatorProps.make("tag_board")` shows it. |
| `elevator_weight_rack.glb` | The counterweight's rack, and one iron plate (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,078 triangles in 5 surfaces. `plates` stacks 0 to 40. `ElevatorProps.make("weight_rack")` shows it. |
| `elevator_recorder.glb` | A weather recorder: a paper drum, bellows and a long pen under glass (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 5,284 triangles in 7 surfaces. `run` turns the drum. `Tape` is on the paper. `ElevatorProps.make("recorder")` shows it. |
| `elevator_barometer.glb` | A hand barometer hung by its ring; scuffs and a plaster for its twin (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 3,594 triangles in 7 surfaces. `second` shows the twin. `ElevatorProps.make("barometer")` shows it. |
| `elevator_tubes.glb` | Five speaking tubes on one board, a plug for each in its floor's color (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 6,008 triangles in 3 surfaces. `Mouth1` to `Mouth5`. `ElevatorProps.make("tubes")` shows it. |
| `elevator_port.glb` | The weather port: a brass tap with a red wheel (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,362 triangles in 3 surfaces. `Tap` is its mouth. `ElevatorProps.make("port")` shows it. |
| `elevator_gauge.glb` | A round pressure gauge (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,600 triangles in 5 surfaces. `needle` turns the needle. `ElevatorProps.make("gauge")` shows it. |
| `elevator_plate.glb` | A floor's plate, empty (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,322 triangles in 2 surfaces. The game writes on `Words`. `ElevatorProps.make("plate")` shows it. |
| `elevator_call_button.glb` | The call button with its lamp (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 1,453 triangles in 4 surfaces. `lamp` lights it. `ElevatorProps.make("call_button")` shows it. |
| `elevator_landing.glb` | The elevator's door on a floor: a plum arch, brass columns, a half sun of glass (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 7,947 triangles in 11 surfaces. `open` slides the leaves. `ElevatorProps.make("landing")` shows it. |
| `elevator_stairs_door.glb` | The door of the service stairs, with an empty board (slice 541a) | Built by `tools/voxgen/prop541a_elevator.py` on `prop541a_kit.py`; 2,389 triangles in 4 surfaces. The game writes on `Words`. `ElevatorProps.make("stairs_door")` shows it. |
| `elevator_aerial.glb` | The aerial: a brass tower with a hand wheel (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,008 triangles in 4 surfaces. `ElevatorFloorProps.make("aerial")` shows it. |
| `elevator_armchair.glb` | A plum armchair (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 3,622 triangles in 3 surfaces. `ElevatorFloorProps.make("armchair")` shows it. |
| `elevator_bean_wall.glb` | Beans climbing a trellis from a long box (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,572 triangles in 3 surfaces. `ElevatorFloorProps.make("bean_wall")` shows it. |
| `elevator_bed.glb` | The bed with a striped quilt (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 5,149 triangles in 3 surfaces. `ElevatorFloorProps.make("bed")` shows it. |
| `elevator_bell_case.glb` | Mrs. Bell's glass case with a lamp in its lid (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 5,306 triangles in 10 surfaces. `dim` and `lid` work it; `Soil` is the clear space inside. `ElevatorFloorProps.make("bell_case")` shows it. |
| `elevator_cups.glb` | A round table with cups for two (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 2,936 triangles in 3 surfaces. `ElevatorFloorProps.make("cups")` shows it. |
| `elevator_f1.glb` | The allotment floor's own things: straw rug, pots, hose, soil (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,854 triangles in 4 surfaces. `ElevatorFloorProps.make("f1")` shows it. |
| `elevator_f2.glb` | The hotel floor's own things: rugs, plants, table, laundry (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,926 triangles in 5 surfaces. `ElevatorFloorProps.make("f2")` shows it. |
| `elevator_f3.glb` | The luggage floor's own things: stacked trunks, scales, barrow, runner (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 7,401 triangles in 3 surfaces. `ElevatorFloorProps.make("f3")` shows it. |
| `elevator_f4.glb` | The band floor's own things: rug, drum, bench, quilted wall (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 7,080 triangles in 4 surfaces. `ElevatorFloorProps.make("f4")` shows it. |
| `elevator_f5.glb` | The radio floor's own things: star chart, cable, stool, crate (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,248 triangles in 4 surfaces. `ElevatorFloorProps.make("f5")` shows it. |
| `elevator_front_desk.glb` | The curved front desk with lamp, bell and book (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 6,653 triangles in 5 surfaces. `Aurelia`, `Leopold` and `Book` mark places. `ElevatorFloorProps.make("front_desk")` shows it. |
| `elevator_headphones.glb` | A pair of headphones (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 2,956 triangles in 4 surfaces. `ElevatorFloorProps.make("headphones")` shows it. |
| `elevator_hotel_sign.glb` | The hotel's sign with bulbs, its board empty (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 3,400 triangles in 3 surfaces. The game writes on `Words`. `ElevatorFloorProps.make("hotel_sign")` shows it. |
| `elevator_hotel_window.glb` | The hotel's bay window with a striped awning, over a canyon (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 5,150 triangles in 5 surfaces. `ElevatorFloorProps.make("hotel_window")` shows it. |
| `elevator_instrument_cases.glb` | A double bass, a trombone and a fiddle in their cases, hats on top (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 4,212 triangles in 3 surfaces. `ElevatorFloorProps.make("instrument_cases")` shows it. |
| `elevator_kettle.glb` | The kettle on its small stove (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 5,974 triangles in 6 surfaces. `steam` boils it. `ElevatorFloorProps.make("kettle")` shows it. |
| `elevator_key_cabinet.glb` | The cabinet of room keys (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 3,843 triangles in 4 surfaces. `ElevatorFloorProps.make("key_cabinet")` shows it. |
| `elevator_lamp.glb` | The standing lamp (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 1,946 triangles in 3 surfaces. `lit` lights it. `ElevatorFloorProps.make("lamp")` shows it. |
| `elevator_love_seat.glb` | The blue seat for two, with a blanket (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 4,880 triangles in 3 surfaces. `ElevatorFloorProps.make("love_seat")` shows it. |
| `elevator_luggage_desk.glb` | The counter of small drawers (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 3,880 triangles in 4 surfaces. `Case` and `Jar` mark places. `ElevatorFloorProps.make("luggage_desk")` shows it. |
| `elevator_music_stands.glb` | Three music stands and stools (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 5,232 triangles in 4 surfaces. `ElevatorFloorProps.make("music_stands")` shows it. |
| `elevator_padded_door.glb` | The band room's padded double door, light under it (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 7,432 triangles in 5 surfaces. `lights` dims it. `ElevatorFloorProps.make("padded_door")` shows it. |
| `elevator_planter.glb` | A planter of cabbages and leeks (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 4,280 triangles in 2 surfaces. `ElevatorFloorProps.make("planter")` shows it. |
| `elevator_radio_bench.glb` | A bench of four radios (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 7,560 triangles in 5 surfaces. `Headphones` marks their place. `ElevatorFloorProps.make("radio_bench")` shows it. |
| `elevator_seed_trays.glb` | Two steps of seed trays under a row of green lamps (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 7,762 triangles in 5 surfaces. `lights` dims them. `ElevatorFloorProps.make("seed_trays")` shows it. |
| `elevator_sunrise_window.glb` | The great window over Mars, with a sill to sit on (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 5,373 triangles in 7 surfaces. `sky` goes from night to the blue sunrise. `ElevatorFloorProps.make("sunrise_window")` shows it. |
| `elevator_tips_jar.glb` | The tips jar, its label empty (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 3,084 triangles in 4 surfaces. The game writes on `Words`. `ElevatorFloorProps.make("tips_jar")` shows it. |
| `elevator_top.glb` | Constance's room's own things: rugs, book shelf, coat hooks, bedside table (slice 541b) | Built by `tools/voxgen/prop541b_top.py` on `prop541b_kit.py`; 7,944 triangles in 4 surfaces. `ElevatorFloorProps.make("top")` shows it. |
| `elevator_towel_shelf.glb` | Shelves of folded towels (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 5,388 triangles in 3 surfaces. `ElevatorFloorProps.make("towel_shelf")` shows it. |
| `elevator_trunk_wall.glb` | A wall of left trunks in every color (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 10,128 triangles in 2 surfaces. `ElevatorFloorProps.make("trunk_wall")` shows it. |
| `elevator_wall_lamp.glb` | A small round wall lamp, on every floor (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 532 triangles in 2 surfaces. `ElevatorFloorProps.make("wall_lamp")` shows it. |
| `elevator_watering_can.glb` | A green watering can (slice 541b) | Built by `tools/voxgen/prop541b_floors.py` on `prop541b_kit.py`; 2,728 triangles in 3 surfaces. `ElevatorFloorProps.make("watering_can")` shows it. |
| `elevator_fiddle_case.glb` | The trio's fiddle case, open, a lump of rosin in it (slice 538b) | Built by `tools/voxgen/prop538_lasts.py` on `prop541b_kit.py`; 4,624 triangles in 4 surfaces. `ElevatorFloorProps.make("fiddle_case")` |
| `elevator_horn_case.glb` | The trio's cornet case, open, with two mutes (slice 538b) | Built by `tools/voxgen/prop538_lasts.py` on `prop541b_kit.py`; 4,944 triangles in 3 surfaces. `ElevatorFloorProps.make("horn_case")` |
| `elevator_music_stand.glb` | One music stand with sheets on it (slice 538b) | Built by `tools/voxgen/prop538_lasts.py` on `prop541b_kit.py`; 2,716 triangles in 5 surfaces. `ElevatorFloorProps.make("music_stand")` |
| `elevator_seed_trunk.glb` | Ansel's round-topped trunk of seeds with two belts (slice 538b) | Built by `tools/voxgen/prop538_lasts.py` on `prop541b_kit.py`; 4,851 triangles in 3 surfaces. `ElevatorFloorProps.make("seed_trunk")` |
| `elevator_slide_case.glb` | The trio's trombone case, open (slice 538b) | Built by `tools/voxgen/prop538_lasts.py` on `prop541b_kit.py`; 4,884 triangles in 4 surfaces. `ElevatorFloorProps.make("slide_case")` |
| `cast_fizz.glb` | Fizz of Hullabaloo in the cute look (slice 433): ginger quiff, checked jacket, bow tie, catalogue apron | Built by `tools/voxgen/cast433_fizz.py` with `cast464_kit.py`; 29,928 triangles in 49 surfaces. The box on his palm is `arm_r__StarredBox`. |
| `cast_pru.glb` | Pru Glossop of Hullabaloo in the cute look (slice 496): dark waves, two pencils, magenta scarf, sage jumpsuit, an armful of rolled posters | Built by `tools/voxgen/cast496_pru.py` with `cast_sculpt.py`; 29,857 triangles in 26 surfaces. The wooden ruler on her back is `torso__Kerning`, the posters are `torso__Posters`. |
| `cast_merritt.glb` | Merritt Upshaw in the cute look (slice 540): gray bob, plum uniform with brass buttons and cream piping, white gloves folded at the waist | Built by `tools/voxgen/cast540_merritt.py` with `cast_sculpt.py`; 29,988 triangles in 20 surfaces. The crooked pillbox cap is `head__PillboxCap`. |
| `cast_aurelia.glb` | Aurelia Penhallow in the cute look (slice 540): silver curls, reading glasses on a chain, mustard velvet jacket, both arms round her guest book | Built by `tools/voxgen/cast540_aurelia.py` with `cast_sculpt.py`; 29,960 triangles in 23 surfaces. The book is `torso__GuestBook`. |
| `cast_leopold.glb` | Leopold Penhallow in the cute look (slice 540): bald, white moustache, patched apron, slippers, one towel too many | Built by `tools/voxgen/cast540_leopold.py` with `cast_sculpt.py`; 29,996 triangles in 18 surfaces. The stack is `torso__Towels`. |
| `cast_taddy.glb` | Taddy Marrow, the keeper of Burrow End, in the cute look (slice 515a): gray hair in a loose low bun, long plum cardigan over a pale tunic, felt shoes, a watch pinned upside down | Built by `tools/voxgen/cast515_taddy.py` with `cast_sculpt.py`; 29,852 triangles in 23 surfaces. The notebook is `arm_l__NightBook`, the lamp `arm_r__NightLamp`. |
| `cast_hester.glb` | Hester Loveday of the Umbra Society in the cute look (slice 572), in marigold with a tin of badges | Built by `tools/voxgen/cast572_hester.py`. 29,854 triangles in 25 surfaces. The tin is `arm_l__BadgeTin`. Not placed yet: slices 564, 570, 571. |
| `cast_desmond.glb` | Desmond Oakes of the Umbra Society in the cute look (slice 572), in midnight blue with the accounts | Built by `tools/voxgen/cast572_desmond.py`. 29,911 triangles in 25 surfaces. The ledger is `arm_l__Ledger`. Not placed yet: slices 564, 570, 571. |
| `cast_umbra_member.glb` | The nine Umbra Society members in the cute look (slice 572), sharing one body with three heads and nine `poncho` colors | Built by `tools/voxgen/cast572_member.py`. Up to 29,840 triangles in 27 surfaces with one head. The mug is `arm_l__Mug`. Not placed yet: slices 564, 570, 571. |
| `cast_edda.glb` | Edda Fairweather in the cute look (slice 621), tall and silver-haired, with a dipstick longer than she is | Built by `tools/voxgen/cast621_edda.py`. 29,826 triangles in 22 surfaces. The dipstick is `arm_r__Dipstick`. Not placed yet: slice 610 (The Well That Wandered). |
| `cast_tallulah.glb` | Tallulah Pym in the cute look (slice 621), a painter in rolled dungarees with a loaded brush and an open pot | Built by `tools/voxgen/cast621_tallulah.py`. 29,403 triangles in 32 surfaces. The brush is `arm_r__Brush`, the pot `arm_l__PaintPot`. Not placed yet: slice 603 (Twelve Hundred Tall). |
| `prop_winifred_photo.glb` | Winifred's framed photograph in the cute look (slice 621), on its own easel back | Built by `tools/voxgen/cast621_winifred.py`. 7,891 triangles in 6 surfaces, one part, `photo`. Origin on the shelf, facing −Z. Read by `SidePeople.photo()`. Not placed yet: slice 609 (Seven Watches). |
| `cast_otto.glb` | Otto of Hullabaloo in the cute look (slice 433): silver bun, round glasses, lab coat, notebook | Built by `tools/voxgen/cast433_otto.py` with `cast464_kit.py`; 29,952 triangles in 43 surfaces. The thermometer in her hand is `arm_r__Thermometer`. |
| `robot_water.glb` | The farm's first Trellis: a watering can on wheels, growing its own tomatoes | Built by `tools/voxgen/robot494_water.py` on `robot494_kit.py` (slice 494), cute look only, in `assets/voxels_cute/`; 29,045 triangles in 10 surfaces. In meters, origin on the ground, facing −Z. Read by `RobotArt`. |
| `robot_spool.glb` | The second: a bobbin on casters, in a scarf of its own thread | Built by `tools/voxgen/robot494_spool.py` on `robot494_kit.py` (slice 494), cute look only, in `assets/voxels_cute/`; 29,751 triangles in 10 surfaces. In meters, origin on the ground, facing −Z. Read by `RobotArt`. |
| `robot_gauge.glb` | The third: a dial on a tripod, measuring its own lamp | Built by `tools/voxgen/robot494_gauge.py` on `robot494_kit.py` (slice 494), cute look only, in `assets/voxels_cute/`; 17,236 triangles in 10 surfaces. In meters, origin on the ground, facing −Z. Read by `RobotArt`. |
| `robot_clerk.glb` | The fourth, one day Sora-7: a clerk with an eyeshade, a clipboard and a badge | Built by `tools/voxgen/robot494_clerk.py` on `robot494_kit.py` (slice 494), cute look only, in `assets/voxels_cute/`; 25,558 triangles in 11 surfaces. In meters, origin on the ground, facing −Z. Read by `RobotArt`. |
| `robot_humid.glb` | The dome's humidity generator, a cousin of the farm's robots: a cabinet on casters in a rain hat, with weather behind its round window | Built by `tools/voxgen/robot501_humid.py` on `robot494_kit.py` (slice 501), cute look only, in `assets/voxels_cute/`; 23,793 triangles in 10 surfaces. In meters, origin on the ground, facing −Z. Hung by `DomePropArt` on `HumidityGeneratorModel`; the classic look keeps `md2p_humidity_generator.glb`. |
| `robot_parts.glb` | The robot parts found underground: a head, a waving arm and some gears on a dust sheet | Built by `tools/voxgen/robot494_parts.py` on `robot494_kit.py` (slice 494), cute look only, in `assets/voxels_cute/`; 14,248 triangles in 8 surfaces. In meters, origin on the ground, facing −Z. Read by `RobotArt`. |
| `cast_ferro.glb` | Ferro of the Groundfall camp: red overalls, a laugh, a spanner, everybody's washing on his back | Built by `tools/voxgen/cast466_ferro.py`, on `cast466_kit.py`. The sack is `torso__LaundryBag`, the spanner `arm_l__Spanner`. |
| `cast_tamsin.glb` | Tamsin of the Groundfall camp: a head of twisted locks, a yellow jacket, a clipboard hugged to her chest | Built by `tools/voxgen/cast466_tamsin.py`. The board is `torso__Clipboard`; her arms are folded over it, so the figure leaves them still. |
| `cast_posy.glb` | Posy of the Groundfall ring, modelled: floppy canvas hat (`SunHat`), chestnut waves and braid (`SideBraid`), and one seedling in a glass jar in both hands (`SeedlingJar`). | Built by `tools/voxgen/cast466_posy.py`. |
| `cast_dov.glb` | Dov of the Groundfall ring, modelled: all legs, hair by the wind, a navy suit under tan straps, arms folded (`FoldedArms`, both sleeves and hands). | Built by `tools/voxgen/cast466_dov.py`. |
| `cast_quade.glb` | Steward Hesper Quade, modelled: a slate coat with two rows of brass buttons, gold cuffs and shoulder boards, short grey hair, a peaked cap (`StewardCap`). | Built by `tools/voxgen/cast466_quade.py`. |
| `big_loud.glb` | BIG LOUD, the walking billboard of Ta-Dah: a mended tin box on six legs, with bulbs, three roof horns and a face under the boards. Parts: `leg_0` to `leg_5`, `face`, four `panel_*`, `sign`; faces +Z. No words on it, the game writes them. | Built by `tools/voxgen/cute499_loud_goat.py loud`; 44,796 triangles in 32 surfaces. |
| `asterisk.glb` | Asterisk the goat: curled wool, ribbed horns, a bell, his star, and a poster he is eating. Parts: `body`, `head`, `eyes`, `eyes_shut`, `ear_l`, `ear_r`, `tail`; faces -Z. | Built by `tools/voxgen/cute499_loud_goat.py goat`; 24,968 triangles in 13 surfaces. |

## Upgrade visuals

Wide treads widen the greybox `Wheel*` cylinders, or swap `tractor.glb` for
`tractor_wide.glb` once both exist.

## The dome's furniture, modelled (slice 497)

Furniture for the dome in the cute look, in `assets/voxels_cute/`, in meters, front to +Z, standing on y 0. All built by `python tools/voxgen/prop497_dome.py [name ...]` with `prop497_kit.py`. `DomePropArt` (`scripts/dome/dome_prop_art.gd`) hangs each on the old piece it stands in for, at the old size. The old piece keeps its name and is no longer drawn; the classic look, and a prop whose model can't be read, still draw it. The colors are vertex colors, and every prop shares one material a finish (satin, cloth, metal, gloss, glow, glass, water).

| File | What it is | Triangles and notes |
| --- | --- | --- |
| `prop_dome_lamp.glb` | The dome's hanging lamps, with a cable part | 5,036; one mesh, three lamps. `cable` is 1 m long and is scaled to each lamp's height. |
| `prop_airlock.glb` | The way out: a round door in two leaves, with a wheel and two portholes | 7,918. |
| `prop_tank_stand.glb` | The cabinet under a spider tank | 5,110; one mesh, five stands. |
| `prop_pairing_cabinet.glb` | The cabinet under the pairing tank | 5,574; its brass socket holds the status light. |
| `prop_fish_tank.glb` | The aquaponics tank | 7,312. |
| `prop_feeder.glb` | The roach box on its stool | 3,804; the roaches and the cup stay nodes of their own. |
| `prop_water_tap.glb` | The barrel and tap | 4,278. |
| `prop_travel_desk.glb` | The fast travel desk | 5,548. |
| `prop_loom.glb` | The Loom's desk, a real loom | 7,780. |
| `prop_kitchen.glb` | The kitchen counter | 7,738. |
| `prop_terrarium_bench.glb` | The bench under the terrarium | 7,996. |
| `prop_calibration_bench.glb` | The calibration bench | 7,792. |
| `prop_chamber_cart.glb` | The environment chamber on its cart | 7,840. |
| `prop_fab.glb` | The fabrication bench | 2,290. |
| `prop_trays.glb` | The hydroponic trays | 3,462. |
| `prop_stall.glb` | The trader's stall | 3,076. |
| `prop_sentinel_crib.glb` | The Cobalt Sentinel's tank | 7,950; built by `prop501_dome.py` (slice 501), as are the next two. The slot is stretched, so the model is pressed to match. Its brass socket holds the status light. Four parts (`body`, `bed`, `back`, `glass`): the close view fades only the glass and its frame. |
| `prop_silk_winder.glb` | The hand-crank silk reel on the long bench | 2,792. |
| `prop_mister_kit.glb` | The mister and the feeding tongs on their tray | 2,758. |
| `voxels_cute/tadah_homes.glb` | Ta-Dah: five houses (a tall one in teal and in mustard, a dome in magenta and in teal, a twin one in plum) (`tools/voxgen/cute505_tadah.py`) | 36,151. |
| `voxels_cute/tadah_gantry.glb` | Ta-Dah: the tower and its horn (`tools/voxgen/cute505_tadah.py`) | 12,422. |
| `voxels_cute/tadah_stall.glb` | Ta-Dah: the market stall (`tools/voxgen/cute505_tadah.py`) | 8,391. |
| `voxels_cute/tadah_signs.glb` | Ta-Dah: four billboards and three small signs, without words (`tools/voxgen/cute505_tadah.py`) | 15,862. |
| `voxels_cute/tadah_yard.glb` | Ta-Dah: two parasols with seats and three stacks of crates (`tools/voxgen/cute505_tadah.py`) | 10,462. |
| `voxels_cute/tadah_heap.glb` | Ta-Dah: Returns Mountain (`tools/voxgen/cute505_tadah.py`) | 7,111. |
| `voxels_cute/tadah_wall.glb` | Ta-Dah: the wall's blocks, posts and ribs, and the lamp (`tools/voxgen/cute505_tadah.py`) | 4,407. |
| `voxels_cute/tadah_ground.glb` | Ta-Dah: paving, plaza, stepping stones, craterlets, pebbles and tufts (`tools/voxgen/cute505_tadah.py`) | 6,777. |
| `voxels_cute/tadah_rocks.glb` | Ta-Dah: rocks outside the wall and on the rim (`tools/voxgen/cute505_tadah.py`) | 1,799. |
| `voxels_cute/tadah_house.glb` | Ta-Dah: what goes round the field house (`tools/voxgen/cute505_tadah.py`) | 5,965. |
| `cast_posy_brimble.glb` | Maple Brimble (the file keeps her first name, Posy), the seller at The Ice Point: grey bun under a mint knitted beanie, white pinafore over a rust jumper, straws in the pocket, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 23,336 triangles in 23 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its stand-in seller. |
| `cast_odalys.glb` | Odalys in the dome: lab coat with the sleeves rolled up over her striped dispatch jersey, headset round her neck, clipboard in one hand, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 25,852 triangles in 22 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its walking figure. |
| `cast_cust_elder_a.glb` | An old man who waits at the truck: checked cap, red cardigan, stick, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 21,046 triangles in 22 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_elder_b.glb` | An old woman who waits at the truck: white curls, violet cardigan, stick, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 23,344 triangles in 24 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_parent_a.glb` | A mother with a red pram: dungarees and a striped top, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 29,120 triangles in 26 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_parent_b.glb` | A father with a blue pram: dungarees and a yellow jumper, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 26,170 triangles in 25 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_hauler_a.glb` | A hauler with a beard, an orange work vest and a cup, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 22,248 triangles in 21 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_hauler_b.glb` | A hauler with a dotted kerchief, a yellow-green work vest and a cup, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 23,888 triangles in 23 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_teen_a.glb` | A teenager with two hair puffs, headphones and a hoodie, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 22,166 triangles in 24 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_teen_b.glb` | A teenager with teal hair, a cap, a yellow hoodie and a cup, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 21,768 triangles in 22 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_clerk_a.glb` | A clerk in a sand-coloured coat, headscarf and shoulder bag, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 23,746 triangles in 23 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cast_cust_clerk_b.glb` | A clerk in a plum coat with round glasses and a yellow scarf, in the cute look (slice 503) | Built by `tools/voxgen/cute503_truck_people.py` with `cast_sculpt.py`; 23,268 triangles in 22 surfaces. Lives in `assets/voxels_cute/`; the plain look keeps its boxes. |
| `cave_cache_a.glb` | A cache: a painted strongbox | 2,560. |
| `cave_cache_b.glb` | A cache: a violet chest | 3,060. |
| `cave_cache_c.glb` | A cache: a field trunk | 2,850. |
| `cave_lever.glb` | A lever on its post; the handle goes down when pulled | 2,045. |
| `cave_fan_badge.glb` | The fan sign on a fan's lever | 1,180. |
| `cave_valve.glb` | A valve wheel on a pipe stand | 3,560. |
| `cave_plate.glb` | A pressure plate; clips hold it down once used | 2,616. |
| `cave_switch.glb` | One of a pair of plunger switches | 1,868. |
| `cave_breaker.glb` | A breaker box; the arm goes up when thrown | 3,058. |
| `cave_keypad.glb` | A keypad on a post; dashes, then a tick | 2,320. |
| `cave_jack.glb` | The jack that heaves a bulkhead | 3,292. |
| `cave_log.glb` | A log on a reading stand, shut once read | 2,028. |
| `cave_ladder.glb` | A ladder | 3,164. |
| `cave_air_tank.glb` | An air refill | 3,544. |
| `cave_map_terminal.glb` | The vent maze's map terminal | 2,624. |
| `cave_heater.glb` | A small heater | 2,612. |
| `cave_beam_lamp.glb` | The lamp that throws a light beam | 2,920. |
| `cave_mirror.glb` | A mirror that turns | 2,389. |
| `cave_receiver.glb` | What a light beam has to reach | 3,408. |
| `cave_drop_ladder.glb` | A ladder folded up over its hatch | 3,452. |
| `cave_rungs.glb` | The ladder over one cell of ledge | 4,196. |
| `cave_winch.glb` | A winch with a crank | 3,400. |
| `cave_bridge.glb` | A piece of plank bridge | 2,892. |
| `cave_sled.glb` | A sled to push | 3,010. |
| `cave_sled_pad.glb` | Its rail and its pad | 2,332. |
| `cave_door.glb` | A bulkhead door, and its frost | 5,676. |
| `cave_crate_a.glb` | A scenery crate | 2,884. |
| `cave_crate_b.glb` | A scenery crate | 3,220. |
| `cave_crate_c.glb` | A scenery crate | 2,052. |
| `cave_console.glb` | A dead console | 3,558. |
| `cave_rubble.glb` | A heap of rubble | 1,424. |
| `cave_bunk.glb` | A bunk | 2,788. |
| `cave_bench.glb` | A workbench | 2,480. |
| `cave_planter.glb` | A dry planter | 4,692. |
| `cave_prop_crate.glb` | The mine's prop crate | 3,613. |
| `cave_dead_lamp.glb` | A dead mine lamp | 2,920. |
| `cave_pump_crate.glb` | The aquifer's pump | 4,696. |
| `cave_seal_valve.glb` | The aquifer's seal valve | 3,376. |
| `cave_heater_crate.glb` | The ice caves' crate of heaters | 5,368. |
| `cave_moon_crate.glb` | A lost crate on Deimos and its lock | 2,664. |
| `cave_moon_stock.glb` | A stock crate on Deimos and its lock | 2,628. |
| `cave_moon_cache.glb` | The locked cache on Deimos, shut and open | 5,916. |

`dome_room.glb` in the cute folder has the voxel airlock as a part of its own (`airlock`), so the modelled one can take its place.
