## 2026-12-10 - Characters and their gear as ECurve quad cages (track D7) - beside the old, switched off

Asked: port the characters' kit (kit / poly / build / skins / weapons) so every character and gear item is built as
ECurve quad cages meshed by the shared mesher, with `bone` per object or per-point weights, smooth where the old was
smooth, every name the game counts on kept (bones, materials, clips, node paths, tracks), KIT_Ink never drawn, clean
surfaces; beside the old code and switched off until the user approves; the bake working both ways.

Done:
- scripts/world/models/android/ec/char_ec.gd (new, no class_name): the switch (`USE_EC := false` over the Engine meta
  "char_ec": `on()`, `set_on(b)` - live), and the recorder: what build.gd drew from the merged PolyMeshes (Body,
  Detail, each gear's mesh) is turned into quad cages - points a zero-length edge joins welded, degenerate faces
  dropped, a face that would break the manifold given points of its own; triangles paired into quads across shared
  edges (same material and shading, flat enough, convex, the mesher's diagonal kept); every odd face (a lone triangle,
  a bisected pentagon) joined to the nearest other odd face (or an open rim) by a path of edges split at their middles,
  so every face is even and no T-junction is left; each even face cut into a strip of quads (no new point) or a fan
  round its middle. Shading: sharp where the kit had sharp edges and where a flat face meets another, smooth elsewhere
  (`smooth` on objects holding smooth faces, `split_material: false`). Objects: each connected piece rigid on one bone
  goes into that bone's object (`bone`), the weighted ones (coat cloth on the chains, the Minoan apron, the bow's
  string) into one `skinned` object with `wb` / `ww` / `bones` (4 a point, summing to 1). Layers "body", "detail",
  "part:<gear id>"; all neutral. Meshed by ec_mesher on workers (an object a task) and regrouped into the same
  per-material surfaces as before (identical vertices shared), drawn with the same materials - the names contract and
  the game's recolouring unchanged. The ECO's `mats` carry the char.* ids (ec_materials) for the editor.
- build.gd: `node_of()` picks the old mesh_node or the cages; with the switch on the result also carries "ecm" (the
  model: Body / Detail / gear layers, `rig: {id, bones}`) and info "ec" (the conversion's numbers).
- characters.gd: the signature gets "-ec<hash of char_ec + ec_mesher + ec_object + ec_curve>" when on (both folders
  kept, never wiped against each other); stale() notices the switch flipped (people remade live).
- tools/bake_characters.gd: `--ec`. tools/char_sheet.gd (new): old | EC | EC wire (the cage's quads as skinned lines
  that follow the pose) per id, rest and action clip.
- tests/test_ec_characters.gd (new, 6 tests).

Numbers (headless/windowed, this machine, other agents' work running):
- 15 ids (13 characters + rifle + labrys): old builds 46.5 s, EC 50.7 s (+9%); cage conversion 4.8 s CPU, the mesher
  2.3 s (on workers), regrouping ~1.5 s. EC bake of everything (13 characters + 14 gear): 54.4 s.
- Triangles drawn: 256.8k -> 268.5k (+4.5%; 0% on the rifles, +1.6% the automaton, +6.9% the pirate).
- Cages: 3.5k (demon) - 17.9k (pirate) quads a character, 19-24 objects; 0 invalid, 0 T-junctions.
- Sheets (external/reports/ecurve_quads/characters/, 29 pictures): 0.4-3.0% of the model's pixels differ by more
  than 24/255 - highlights only (the shared mesher averages corner normals evenly, the old by corner angle).
- Bake size 7.0 MB -> 7.5 MB.

Files: scripts/world/models/android/ec/char_ec.gd (new), scripts/world/models/android/build.gd,
scripts/world/models/android/characters.gd, tools/bake_characters.gd, tools/char_sheet.gd (new),
tests/test_ec_characters.gd (new).
