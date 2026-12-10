## 2026-12-10 - ECurves quads only, core track C3: the construction kit, the materials registry, the base shader

Asked: the quad-only ECurve overhaul's core (design external/reports/ecurve_quads/design.md §3, §5, §7 Phase 1 C3): the kit
generators build ECurve objects with, the material ids and their table, the one shader, an example look.

Done:
- scripts/world/ecurve/ec_kit.gd (new, no class_name): makers box (+ rounded: a 3 x 3 a side cage, the bands' edges arcs),
  quad_sphere (cube sphere, arcs), tube (n/4 x n/4 quad caps), revolve (poles become quad caps), loft (Catmull-Rom rails, quad
  caps), extrude, sweep, plate (on a surface), panel; changers add_quad, set_edge, cap (the only hole closer), bridge, inset,
  extrude_faces (regions, side quads), loop_cut (rings, shapes kept), mirror, mirrored_copy, paint, paint_by, place, merge (rims
  welded); layers by code: start / begin_layer / end_layer / finish (per thread), LAYERS checked. Every result all quads and
  valid; everything neutral.
- scripts/world/ecurve/ec_materials.gd (new): EMPIRE_ZONES (15) and BUILDING_SLOTS (26) as material ids, permanent numbers in
  data/ecurve/material_ids.json (44 ids, append-only; the user's from 4096), definitions (base + up to 8 layers), the table
  texture (64 RGBA32F texels a row: 8 base + 8 x 7), palette_mat(empire, kind) with EmpireKit's LOOKS colours.
- shaders/world/ecurve/: ec_material.gdshader (opaque), ec_glass.gdshader, ec_body.gdshaderinc, ec_layers.gdshaderinc: each
  face's material read from the table by CUSTOM0.x; the solid layer works (the rest come with the materials track).
- CosmosWarm draws it at the title (`_ecurve`).
- scripts/world/looks/ec_crate_look.gd: an empire's crate as ECurve objects (body + the lid as a moving part), built through ec_build and seen in all 7
  empires' palettes.

Numbers: tests 8 (kit) + 6 (materials) pass; the crate: 8 objects, meshed in ~27 ms on the main thread (no workers) per crate.

Files: scripts/world/ecurve/ec_kit.gd, ec_materials.gd, data/ecurve/material_ids.json, shaders/world/ecurve/* (4),
scripts/world/looks/ec_crate_look.gd, scripts/world/models/cosmos_warm.gd (`_ecurve`), tests/test_ec_kit.gd,
tests/test_ec_materials.gd, Cyclops notes for the new scripts.
