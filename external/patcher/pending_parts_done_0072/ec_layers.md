
## 2026-12-10 - Layers named for the asset, every object in its group; picking and focusing layers; materials live
Asked: "every object into a sub layer with other objects of similar kind (engines...)", "the top layer take the name of
the asset, the sub layers take the name of the group of objects", "selecting a layer should select all the layers and
objects that belong to that layer and any other sublayer", "double click on an object or layer should focus on that in
viewport", "what i change in materials does not live update the viewport".
Done: ECM.group_by_kind(ecm, title) - one top layer named after the asset ("Minoan ships - Fighter"), every object in its
group's sub-layer, nested by its name (Fittings > Thrusters / Legs / Lights; group_path, sides like "rimR" taken off);
a reference layer (a look not ported yet, e.g. the ships) shows the same groups in Layers. A click on a layer picks it
with every sub-layer and object under it; a double-click frames them in the view (F2 renames; the row's fold kept).
The ECurve materials panel asks the view to draw again on every change (it draws on request - a change showed only when
the view turned); MorpheasMaterials.plan's type error fixed. Files: ec_model.gd, morpheas_model.gd, morpheas_layers.gd,
ec_material_panel.gd, morpheas_materials.gd, tests (test_morpheas_ecm, test_recipes, test_morpheas.test_layers_tool),
data/docs/editor.md.
