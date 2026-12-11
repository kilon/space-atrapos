
## 2026-12-10 - Morpheas Materials tab shows only the selection
Asked: "too much ui ... when i select a face i want to see only the preview of the material used for that face and its extra info"; the tab follows every selection; the preview turns with the left mouse and a click opens a Material browser; the library list goes.
Done: ec_material_panel.gd - a "Focus" view (selected faces' materials: swatch, id, family, layers kind/blend/opacity, set flags, selected/on-object face counts, Select faces, Edit material; none selected: one compact row per object material; converted parts with meta ec_source show the source material, its shader parameters in the tab only after Edit material), rebuilt only when a selection signature (object, faces, face materials, mode) changes; library list, swatch grid, Assign row removed (old controls of a running panel freed on reload); preview ball left-drag rotates, click (<4 px) opens the Material browser; rename_mine, browse(). New morpheas_material_browser.gd (families as folders, search, path bar, background thumbnails with a progress bar, double-click/Select assigns to the faces as one undo step, New/Duplicate/Rename/Delete/Save). morpheas_material_tab.gd: shader rows behind Edit material for ec_source. Docs: data/docs/editor.md (Tools). Tests: test_mesh_materials (focus follows selection, browser).
Not done: dragging a material from the browser onto the view (the browser covers it; double-click assigns).

## 2026-12-10 - Materials tab titled like Layers

Asked: the Layers panel's design (the tool's name and the slashes) for the Materials tool too. Done: the Materials tab
opens with a "MATERIALS" section title (UI.section, made if missing so a running Morpheas gets it on reload); the dock's
slashes sit at its right end as on Layers. Also: MorpheasView.pick skips parts whose node was freed (reference parts
taken out by their ECurve copies) instead of erroring on every click.
Files: scripts/editor/morpheas/morpheas_material_tab.gd, scripts/editor/morpheas/morpheas_view.gd.

## 2026-12-10 - The preview shows the picked face's material

Asked: the material preview showed the wrong material for the selected face. The ball kept the source material a
converted object (ec_source) had put on it: picking a face of an object without one (the generator-cage hull) only
redrew the ball when the material's id changed. Now the focus view redraws the ball in the face's material every time.
File: scripts/editor/morpheas/ec_material_panel.gd.

## 2026-12-10 - One material, its editor in the panel, sliders with resets

Asked, in a row: remove the "show this material in preview" button; no Edit material button - "put everything in that
panel"; "a face can only have one material"; material properties as sliders for quick edits; buttons to reset them to
their defaults. Done: Tools > Materials shows the last selected face's material only (and how many selected faces wear
it; nothing with no face selected), read from Edit mode's own selection (the copy in a meta went stale - ~150 faces
listed for 1 picked); under it the preview, the palette and the full layer stack at once (no Edit material / Done; a
converted part's shader parameters shown at once); the swatch button gone. Every number (base metal, roughness, glow,
alpha; each layer's parameters; mask values) a slider + a field to type it exactly + a reset to its default - the
material as it ships (MAT.builtin), else the layer kind's default; layer parameter ranges 0..1 or sized to the value.
Files: ec_material_panel.gd, morpheas_material_tab.gd; tests/test_mesh_materials.gd (focus test to the new rules).
Tests: test_mesh_materials 14/14, test_tooltips 10/10.
(And the entry's layer summary lines removed - the stack under the preview shows the layers: "no need to show the layer
summary info".)
(The count reads "N selected face(s) | M on this object" - asked "selected faces not just selected".)
