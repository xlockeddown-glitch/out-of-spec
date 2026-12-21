1. Fixed by capping adjoining spans independently when the arc radius cannot exceed the half-width by 1 cm.
2. Fixed by removing consecutive duplicate waypoints before sampling.
3. Already guarded by _quad’s cross-product threshold. Tests now check cap triangle counts, areas and winding.
4. Fixed by carrying column indices through winding changes and skipped triangles.
5. Fixed by scaling all cute columns with ROAD_HALF_M.
6. Verified safe. Height and biome multipliers are opaque, pads change height, and farm tiles use a separate shader branch. Only plaza paint changes cute terrain alpha.
7. Verified safe. Terrain chunks and the apron omit UVs, leaving zero coverage and inset. A test checks the chunk format.
8. Intentional. Cute shading retains height tint, adds season and detail, then applies base once. Farm tiles shade separately and F8 shows raw biome colours times base.
9. Fixed by awaiting Ground readiness and using its final duplicated material.
10. Fixed by caching the mode on TerrainGround and DayNight and passing Ground’s mode through every ribbon rebuild.
11. Verified safe. DayNight resolves the installed sky each update, storms restore saved fog and sky, and ice and polar environments lack procedural skies so receive no depth haze.
12. Verified covered. BiomeData.segment_gap clamps to the endpoints, so half-width clearance includes both caps.
13. Fixed by typing the cached _ground field as TerrainGround.
