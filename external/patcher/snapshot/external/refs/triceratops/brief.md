# triceratops - the reading of the reference

The user's specification (2026-12-16, pasted in the session - the checklist this asset is judged by), in its priority
order: 1 silhouette and proportions - 2 anatomy - 3 horn and frill geometry - 4 head and face - 5 legs and feet -
6 skin folds and wrinkles - 7 surface texture and colour. Its hard requirements: three separate horns with real bases;
eyes recessed in the skull under thick lids; a frill with real thickness, a defined rim, scalloped, a bony knob a
scallop, radial structure, rust-orange and dark radial markings; head, neck and torso one continuous structure; legs
joined naturally at shoulder and pelvis, coherent joints; every toe and nail modelled; a tail running smoothly out of the
pelvis with a low ridge; folds that follow the anatomy; detail never at the silhouette's cost; hide not smooth plastic
and not uniformly repeated scales; earthy brown and grey-brown, rust and charcoal on the back and flanks, a lighter face,
ivory horns, a dark beak, dark nails.

## The references
- refs/triceratops_sheet.png: left side (crop 0,0,1005,887), front (955,0,450,887), top (1415,0,359,887, turned 180).
  The animal is mid-stride: its left legs back, its right legs forward. The front view is in perspective.

## Measured (s = metres back from the far horn's tip; 8.03 m long, 4.3 m to the frill's top)
- beak: front s 0.2, hook's tip (0.38, 1.70); mouth line y 2.0 back to s 0.95; nostril (0.52, 2.2); nose horn tip (0.22, 2.83)
- eye (1.40, 2.78); brow horn base s 1.2-1.7 at y 3.0, tips (0.42, 3.92) near and (0.02, 3.70) far; cheek horn (1.75, 2.38)
- frill: its crest from (1.7, 3.15) to (2.3, 4.2); rim back to s 3.05; lower lobes at (2.2-2.6, 2.35); 3.1 m wide
- body: back 3.6 at s 4.0-4.6, belly 1.08 at s 4.2, half width 1.15 (shoulders and hips to 1.26); tail tip (8.03, 0.75)
- legs: near fore foot s 3.0-3.8 (elbow (3.85, 1.25)), far fore 1.8-2.6; near hind foot 5.2-6.0 (knee (4.75, 1.5)),
  far hind 4.2-4.85; feet's outer edges at x 1.2

## How it's made
scripts/world/looks/triceratops_look.gd - its header. Sculpted by hand (the main session, not an agent), judged by
close-up renders: `python3 tools/ref_compare.py render triceratops --views left,34,front --size 2560 --out DIR`.
