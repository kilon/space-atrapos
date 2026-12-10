## 2026-12-10 - ECurves quads only, core track C1: the data, the files, the edge curves, recipes format 2

Asked: the quad-only ECurve overhaul's first core track (design external/reports/ecurve_quads/design.md §1, §7 C1, §9.1):
the ECurve object and model as plain data, their save format, the edge shapes moved out of the editor, and recipes
format 2 with layer weights.

Done:
- scripts/world/ecurve/ec_object.gd (new, no class_name): an ECurve object is a Dictionary of packed arrays, every face a
  quad. make / add_point / add_face, edges (only non-line edges kept, controls min -> max; edge(o, a, b) turns them),
  adjacency (cached by the faces' hash), loop_next (the edge loop's next point - for auto edges), validate (every
  invariant: quads of 4 distinct points, at most 2 faces an edge, consistent winding, no zero-length edge, edge records
  sound and on real edges, per-face / per-point sizes, positive / negative closed after the mirror), canonical + key (md5
  + the mesher's MESHER_V + a salt: identical cages share a mesh), mirrored (X/Y/Z, welded on the plane, faces in the
  plane not doubled, corner 0 kept), moved, same_cage.
- scripts/world/ecurve/ec_curve.gd (new): lines, Bezier paths (3n-1 controls) and exact 3-point arcs - point, tangent,
  length, sample(edge, a, b, n) by arc length (Gauss-Legendre table + Newton steps: exact; the ends exactly a and b),
  split at a length share or a parameter (de Casteljau; an arc into two arcs), auto (Catmull-Rom) handles from the loop
  (of(o, a, b)), to_bezier (arcs in quarter-turn spans), with_spans. Ported from ct_base.gd's sample / arc3 / _path_span;
  the game needs nothing from the editor.
- scripts/world/ecurve/ec_model.gd (new): models of layers (collections): make / layer / find / find_layer / add /
  remove / move_to_layer (keeps the object where it was) / validate; apply_recipe (format 2: overrides whole - for every
  seed - or deleted, added layers, states, levels, material slots, the layers' eye / lock / order, weights); the layer
  weights (§9.1): objects matched by id with the same cage blend their points and edge controls by LayerMorph's stack /
  coefficients maths (a key at 1 covers what's under it; an unmatched object shows from 0.5); flatten for the mesher.
- scripts/world/ecurve/ec_io.gd (new): <name>.ecm.json (format "ecm", v 2): points flat rounded to 1e-5, faces flat,
  edges [a, b, k, [controls], s], transforms 12 numbers; through EditTarget; anything older dropped with a log line.
- scripts/world/assets/recipes.gd: format 2 ({format 2, asset, overrides, added, states, levels, mats, layers,
  weights}); format-1 files dropped with a log line; new is_empty / set_override / set_deleted / revert / apply_ecm /
  for_asset. Format 1's helpers are harmless no-ops now (apply_layer, morph_part, modified, model_parts, build, the
  surface-level generator layers apply / apply_merged / has_layers - every generator's output exactly as before);
  no more MeshIO / MeshMods / LayerMorph use.
- Shared contract changes logged in external/reports/ecurve_quads/contracts_changes.md.

Numbers: 4 new scripts (~1,350 lines); tests/test_ec_model.gd 8 tests, all passing (one checks add_point / add_face grow the object - packed arrays are values in a Dictionary) (validate: 24 broken cases caught;
an object and a whole model through JSON identical; Bezier samples even by length to 0.2% at 200 steps, arcs exact to
1e-6); tests/test_recipes.gd rewritten for format 2 (10 passing; 3 format-1 tests removed, 1 added).

Files: scripts/world/ecurve/ec_object.gd, ec_curve.gd, ec_model.gd, ec_io.gd (new); scripts/world/assets/recipes.gd;
tests/test_ec_model.gd (new); tests/test_recipes.gd; data/cyclops/notes/scripts/world/ecurve/*.json (new),
data/cyclops/notes/scripts/world/assets/recipes.gd.json.
