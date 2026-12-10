## 2026-12-10 - Sub-layers: layers nest; every look's objects grouped by kind

Asked (the user): "layers can have sub layers, make sure each ecurve object is group to its own sub layer with other
objects of a similar type, for example fins grouped together".

Done:
- Data (ec_model.gd, ec_io.gd): a layer may name a `parent` - layers nest to any depth; old files load flat (the key is
  optional, written only when set). Booleans stay per unit: a top layer, a group folder's layer, or a sub-layer with a
  part of its own (a moving part) is meshed on its own; any other sub-layer is organising only - its objects are meshed
  and booleaned with its unit's (flatten merges them, their places through the sub-layers' xf). Visibility, lock and
  weight cascade down (ECM.cascaded). Recipe format 2 records a layer's parent when you change it.
- Grouping (ECM.group_by_kind - one helper for every port, run on each generated model in Morpheas): kinds from names
  (ECM.kind_of: numbers, sides L/R / _l / _r / left / right / port / starboard, indices and paths stripped, plural -
  "part:fins#L" and "fin_2_r" are both "fins"). Inside a layer, two or more objects of a kind go to a sub-layer
  "<layer>/<kind>" (the crate: body/posts, body/roundels); top layers of one kind go under a folder "group:<kind>" (a
  ship's fins#L / fins#R under "Fins", its engines, plating, fittings; a town's houses and gardens). A group of one stays
  where it is. Objects keep their ids, so recipes find them wherever they're grouped (rerolls keep your edits).
- Layers panel (morpheas_layers.gd): sub-layers nest in the tree (folded at first), their own eyes, locks, weight
  sliders; drag a layer onto a layer = nest it, between rows = beside that row's layer (un-nest); "New sub-layer" in the
  right-click menu; Move to layer lists the whole tree; select / solo / merge down / duplicate nest-aware; each change one
  undo step.
- Morpheas's scene (morpheas_ecm.gd): sub-layer nodes under their layer's node; booleans, the blend view and the
  change check per unit (MECM.is_unit / unit_of / unit_objects / tree_layers).
- Left as is: the fox's objects named "fox#n" (generic) - grouped only where named (ruffs, eyes, whiskers).

Numbers: the crate 2 sub-layers; a small Minoan ship's fins / horns / engines / emblems / fittings / plating / rams /
legs grouped; a village's 9 gardens and 3 houses each under one folder. Tests: test_morpheas_ecm +5 (11), test_ec_model
8, test_recipes reroll, test_morpheas layers tool.

Files: scripts/world/ecurve/ec_model.gd, ec_io.gd, scripts/editor/morpheas/morpheas_ecm.gd, morpheas_layers.gd,
morpheas_model.gd, tests/test_morpheas_ecm.gd, test_morpheas.gd, test_recipes.gd.
