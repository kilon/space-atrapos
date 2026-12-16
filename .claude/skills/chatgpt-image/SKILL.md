---
name: chatgpt-image
description: "chatgpt image" - write the ChatGPT prompts for a creature, character or asset the user names: first the prompt that makes its reference sheet, then the prompts for the helper images that define the 3D model (tracing lines, part map, depth map, unlit colours, close-ups, a true orthographic turnaround). The user pastes them by hand. Use when the user says "chatgpt image" (with what to make), or asks for ChatGPT prompts for an asset.
---

The user pastes every prompt into ChatGPT themselves (their rule, 2026-12-16): **never automate a browser, never call
the OpenAI API.** Your job is good prompts, ready to paste, plus where to save each result.

1. **The asset id and subject.** From the user's words pick a snake_case id (`triceratops`, `minoan_guard`, `cargo_hauler`)
   and the subject ("a triceratops", "a Minoan palace guard in bronze armour"). `--kind` is creature / character / ship /
   building / object (used in the close-ups prompt). Anything they said about it (species, era, colours, armour, mood)
   goes in `--details` - complete sentences, concrete and visual. For a character or a thing that isn't an animal, pick
   close-ups that matter for it with `--closeups "..."` (a hand and the face; an engine, a cockpit, the landing gear...).
   A description of the creature's own design is fine; never ask for a copy of a specific existing game's or film's
   character or design.
2. **Generate:** `python3 tools/gpt_prompts.py <id> --subject "..." --kind ... [--details "..."] [--closeups "..."]`
   -> external/refs/<id>/gpt/prompts.md: every job in order - `sheet` (the reference sheet itself: left side, front, top,
   orthographic, white background; nothing attached), then `lines` (tracing lines in pure colours - imported by
   `ref_compare.py inks`), `parts` (flat part map), `depth` (depth map), `albedo` (unlit colours), `closeups` (eye /
   foot / mouth with tracing lines, or the --closeups ones), `ortho` (a true orthographic turnaround with a back view).
   The templates are tools/gpt_prompts.json - improve them there (not by hand in prompts.md) when a result shows a
   prompt's weakness.
3. **Give the user**, in the reply: the path of prompts.md, then **the first prompt (sheet) in full in a code block**,
   and the others listed by name with one line each on what it gives the 3D model (they're in the file to copy). Say:
   a new chat for each; the sheet first; for the others attach the saved sheet; save each image under the name given.
4. **When they say the images are in Downloads:** the newest files in ~/Downloads, viewed (Read, scaled down) to tell
   which is which; copied to external/refs/<id>/refs/<id>_sheet.png (the sheet) or gpt/<job>.png. Check the aligned ones
   against the sheet (silhouette IoU - over 0.95 means usable pixel for pixel; lower: say so, use by eye only). Import
   lines with `python3 tools/ref_compare.py inks <id> external/refs/<id>/gpt/lines.png`. Then the asset-from-reference
   skill builds or refines the asset with them (its workspace: `ref_compare.py init` once the sheet is in).
