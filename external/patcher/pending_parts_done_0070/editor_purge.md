## 2026-12-10 - Talos cut down to Morpheas, Animation and Effects; Cyclops removed

**Asked:** "from the editors keep morpheas, animations and effect. Delete all the other editors and their relevant code,
also delete cyclops completely" (Proteas gone, Morpheas gets no Edit source code button; the Mod Editor and the Level
editor go too; the Patcher - Patch Notes - stays and tools/patch.py keeps working).

**Done:**
- **Proteas** (the code editor) deleted: scripts/editor/proteas/, scenes/editor/proteas.tscn, tests/test_proteas.gd,
  its Talos entry, its key (talos_proteas, Ctrl+7) and its docs chapter.
- **The data editor** (DevMode: Dialogue, Chapters, Lore, Citizens pages) deleted: scripts/core/dev_mode.gd and the
  formatted-text field only it used (scripts/ui/rich_field.gd, RichField); its keys (talos_dialogue/chapters/lore/citizens,
  data_reload, data_preview, text_bold, text_italic) and docs chapter. The game data it edited (data/main_quest.json,
  data/interactions.json) stays and the game reads it as before.
- **The Mod Editor** deleted: scripts/editor/mod_editor.gd, scenes/editor/mod_editor.tscn, the `-- --mod-editor` start,
  the Mods screen's "Mod Editor" and "Edit" buttons, its mod_test key, its docs section and tests. Mods themselves (Mods
  autoload, the title's Mods screen, install / export / load order) are untouched; EditTarget keeps its mod path (the Live
  Editor's Save target still uses it).
- **The Level editor** (a 2D-game leftover no screen opened) deleted: scripts/editor/level_editor.gd, docs chapter.
- **Cyclops** deleted completely: scripts/editor/cyclops/ (Cyclops, CyCode, CyBlocks, CyCalls, CyMap, CyGlossary,
  CyEngine, CyExplain, CyEye, CyGraphic, CyLesson, CyNotes, CyOverlay), data/cyclops/ (402 notes + engine_docs.json),
  tools/cyclops_notes.py, tools/cyclops_docs.py, tools/cyclops_blocks.gd, tests/test_cyclops.gd, its 4 keys (cy_next /
  cy_back / cy_skip / cy_play), MorpheasCode's cy_locked checks, Cyclops's eye icon and the old icon painter kept only
  for it (Icons.paint_v1), patch.py's auto-note for data/cyclops files, the publish-game skill's mention.
- **Talos** now lists only Morpheas, Animation, Effects (TalosNav TOOLS / PAGES / SCENES / TOOL_IDS; DATA_PAGES gone);
  it opens on Morpheas, no longer building a data editor first. Keys: Ctrl+1 Morpheas, Ctrl+2 (or F7) Animation, Ctrl+3
  (or F4) Effects, F6 modelling.
- LiveLink: no data-editor page in its restart resume; its file watcher skips folders deleted while the game runs (it
  printed "Couldn't open directory" twice a second once proteas/ and cyclops/ went).
- Docs: editor.md's data editor, Level Editor and Proteas chapters and the Mod Editor section removed, the overview,
  shortcuts and every "in the Mod Editor" save note fixed; devnotes.md's Cyclops-cost note removed.
- Tests: test_cyclops, test_proteas deleted; test_mods (a test that the Mod Editor is gone, the Talos tool list exact),
  test_tooltips, test_fx, test_icons, test_keybinds, test_live (its self-named-class fixture now turntable_hover.gd),
  test_morpheas, fps_tour (+ the four data-page entries in fps_baseline.json) updated.

**Numbers** (lines: deleted files at HEAD, edited files as diffed by this change alone; 483 files):

| Area | files | lines removed | lines added |
|---|---|---|---|
| Cyclops code | 26 | 6104 | 0 |
| Cyclops data/notes | 403 | 76560 | 0 |
| Data editors | 4 | 768 | 0 |
| Level editor | 2 | 314 | 0 |
| Mod Editor | 3 | 931 | 0 |
| Proteas | 5 | 589 | 0 |
| docs | 3 | 152 | 31 |
| fixes elsewhere | 21 | 243 | 77 |
| tests | 11 | 480 | 30 |
| tools | 5 | 325 | 0 |
| **Total** | 483 | 86466 | 138 |

| Kind | files | lines removed | lines added |
|---|---|---|---|
| GDScript | 50 | 9394 | 107 |
| GDScript(.uid) | 21 | 21 | 0 |
| Python | 3 | 299 | 0 |
| data/JSON | 404 | 76576 | 0 |
| docs | 3 | 152 | 31 |
| scenes | 2 | 24 | 0 |

Before / after (tracked .gd/.py/.md/.tscn/.json at HEAD, the whole repo): GDScript 730,049 -> 720,762 (-9,287),
data/JSON 1,068,697 -> 992,121 (-76,576), Python 33,022 -> 32,723 (-299), docs 27,404 -> 27,283 (-121), scenes 1,995 ->
1,971 (-24); all kinds 1,884,042 -> 1,797,735 (-86,307, -4.6%). (.uid files - 21 lines - aren't in the baseline.)

**Files deleted** (50 outside data/cyclops): scripts/editor/proteas/ (proteas.gd + uid), scenes/editor/proteas.tscn,
scripts/editor/cyclops/ (13 scripts + uids), data/cyclops/ (403 files), tools/cyclops_notes.py, tools/cyclops_docs.py,
tools/cyclops_blocks.gd (+ uid), tests/test_cyclops.gd, tests/test_proteas.gd (+ uids), scripts/editor/mod_editor.gd
(+ uid), scenes/editor/mod_editor.tscn, scripts/editor/level_editor.gd (+ uid), scripts/core/dev_mode.gd (+ uid),
scripts/ui/rich_field.gd (+ uid).

**Files changed:** scripts/core/keybinds.gd, live_link.gd, music.gd; scripts/editor/talos_nav.gd, editor_screen.gd,
editor_icons.gd, editor_docs.gd, edit_target.gd, anim_editor.gd, fx_editor.gd, mesh/material_tools.gd,
mesh/shape_tools.gd, mesh_editor/me_files.gd, mesh_editor/me_screen.gd, morpheas/morpheas.gd (one message),
morpheas/morpheas_code.gd, morpheas/morpheas_material_tab.gd, morpheas/morpheas_panels.gd; scripts/ui/icons.gd,
main_menu.gd, mods_screen.gd; tools/patch.py; tests/test_mods.gd, test_tooltips.gd, test_fx.gd, test_icons.gd,
test_keybinds.gd, test_live.gd, test_morpheas.gd, fps_tour.gd, fps_baseline.json; data/docs/editor.md, devnotes.md;
.claude/skills/publish-game/SKILL.md.
