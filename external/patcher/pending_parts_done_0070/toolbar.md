## 2026-12-10 - Morpheas: one top toolbar; the code panel, the debugger and the Modifiers tool gone

**Asked:** merge the header and the viewport's toolbar into one bar. Then, in order: put Object Mode on the left. Double the icons and call the bar "top toolbar". Show the Edit mode select modes (vertex / edge / face / auto). Add a Gizmo toggle. Give every icon button the same size. Remove the code panel and the debugger panel, and the Modifiers tool. No Cyclops in Morpheas. Keep the MORPHEAS and Object Mode drop-downs at their old sizes. An "Edit source code" button into Proteas was added at one point. It was dropped again when Proteas and Cyclops were taken out of Talos (another part's change).

**Done:**
- **The top toolbar** (node `TopToolbar`, scripts/editor/morpheas/morpheas_bar.gd, loaded by path). The old header and ECurves' toolbar row are now one bar. From the left:
  - X, the MORPHEAS drop-down and the Object/Edit Mode drop-down.
  - In Edit mode: Vertex, Edge and Face select plus Auto select (1/2/3), then the Gizmo toggle (the move/rotate/scale gizmo, in both modes).
  - Undo / Redo.
  - The viewport's tools in one clipped row. What doesn't fit goes into More.
  - Revert and Save.
  - More (a menu: New asset, Duplicate, the panel switches, Docs, Tutorial, the model's file and variant actions, and the tools that overflowed).
  - The FPS counter, docked at the right end.
- **Sizing.** One rule, `fit()`, is applied every frame. Every icon button is a 56 px square (BAR_H) with a 40 px glyph (ICON_PX) and the same padding. Other drop-downs are 260 x 56 (DROP_W). The MORPHEAS and Object Mode drop-downs keep their own sizes (OWN_SIZE).
- **The status line** moved under the viewport, beside the build's counts. The panels' caption strips are gone.
- **Removed panels.**
  - The code panel and the debugger dock are gone. The asset's files are kept out of sight: the builds read them, and Morpheas's own edits (a colour, a bone) write them.
  - Find in files is gone.
  - Cyclops's eye is gone.
  - The Modifiers tab is gone, along with the right-click menu's Boolean/Mirror modifier groups. mesh_mods.gd and mesh_bool.gd stay: saved modifier stacks still load and show.
  - modifiers_panel.gd is deleted.
- **Live.** A Morpheas built by older code rebuilds its bar by itself: the meta `layout_bar` holds VERSION. The helper node `TopToolbarLink` (morpheas_link.gd, no class_name; the old `ProteasLink` is renamed) keeps the tools to one line, docks the FPS counter and fills More.
- **Docs and tests.**
  - data/docs/editor.md: the top toolbar is described. The Morpheas code editor, live editing, Cyclops and debugger sections are removed, as are the Modifiers tool and the keys.
  - The tutorial texts and targets are updated.
  - Tests: tests/test_morpheas.gd has test_top_toolbar (same sizes, order, select modes, More) and test_no_code_or_debugger_panel. Also changed: tests/test_modifiers.gd (test_no_modifiers_tool) and tests/test_morpheas_tutorial.gd.

**Numbers:** 2 rows merged into 1 bar. Icon buttons went from 28 px to 56 px, glyphs from 20 px to 40 px. Morpheas went from 4 panels to 2 (tools, viewport).

**Files:**
- New: scripts/editor/morpheas/morpheas_bar.gd and morpheas_link.gd.
- Changed: morpheas.gd, morpheas_tutorial.gd, scripts/editor/mesh_editor/me_input.gd, scripts/editor/mesh/mesh_mods.gd (comment only), data/docs/editor.md, and tests test_morpheas / test_modifiers / test_morpheas_tutorial.
- Deleted: scripts/editor/mesh/modifiers_panel.gd (+ .uid).

**Later the same day (the user):**
- The MORPHEAS and mode drop-downs are now as tall as the buttons (56 px).
- The mode drop-down:
  - Its items read **Object** / **Edit** (it was Object Mode / Edit Mode).
  - Its text is the tools' size (24 px), with 30 px icons, and it is only as wide as "Object" needs.
  - Its arrow is the MORPHEAS drop-down's.
  - **Edit** is greyed out while nothing is selected. Tab refuses then too. Edit mode drops back to Object mode when what it edits is deselected or gone.
- The status line is one line: line breaks are joined, the rest is cut with an ellipsis, and the full text is in its tooltip.
- Files: morpheas_bar.gd, me_screen.gd (the item names), tests/test_morpheas.gd, data/docs/editor.md.
