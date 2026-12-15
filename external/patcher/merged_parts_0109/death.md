## 2026-12-15 - Falling on a planet: woken close by, robbed, and winning it back

Asked: "when i die i dont want to spawn in a city but rather in a very close safe location" - then "safe respawn should not be any more than few hundred meters away, on death drop a portion of the items, the enemies steal those items and you can recover them by killing them as they drop them together with their other loot".
Done:
- Downed on foot you wake within 300 m of where you fell. First choice: where you last stood safe, if within 300 m and with no foe within 60 m (out of a pirate's 48 m sight; it was 20 m). Else open ground searched on rings of 35-300 m round where you fell, the side away from the foes first: dry, gentle, not dug, outside any town's or camp's cleared ground, no foe within 60 m - or, with foes all about, the ring spot furthest from them. Your bed, a town's field or your ship only when there's no open ground at all (under the ground, in a dungeon).
- Robbed as you fall: a quarter of each stack you carry (a stack of one: a quarter's chance), never a story item or what's on your toolbar, taken by the foes within 60 m and dealt round the nearest three (meta "stolen"). A pirate keeps it on his People record too, so he has it when you meet him again. Kill one and it drops in his pouch with his own loot (CosmosLoot.contents_for). With no foe near (a fall), it lies in a pouch where you fell for half an hour. The event log says what was taken and by whom.
Numbers: live on Amnissos by a pirate camp - woke 60 m away; 3 of 12 game meat, 1 of 4 raw hides and an energy drink taken by the camp's lord.
Files: scripts/world/space/cosmos/cw_life.gd (_robbed, _open_spot_near, _foe_dist, _is_foe; _foe_near takes a radius), scripts/world/life/cosmos_loot.gd (stolen goods in the loot), scripts/world/life/pirate_director.gd (a pirate's stolen goods from his record), tests/test_cosmos.gd (test_pirate_camps_fight_back: woken close by on open ground, robbed, the thief's loot).

## 2026-12-15 - One gun in first person
Asked: "in first person when i draw my gun two guns appear instead of one". The camera's copy of the weapon (fp_gun.gd) was
drawn while the body's own rifle - merged into the Body mesh on its "gun" bone - stayed in view low on the left. Now while
the copy shows the body's "gun" bone is shrunk to nothing (as the head is through your eyes), and restored when the copy
hides: looking down, the weapon put away, out of first person. Files: scripts/world/player/fp_gun.gd; new test
tests/test_fp_gun.gd (1 test).

## 2026-12-15 - Downed underground: out by the mouth
Downed in a dungeon or a cave, you woke on a town's landing field (the open-ground search skips carved ground, so it fell
through to the bed / town / ship). Now the nearest cave or dungeon mouth within 600 m is the start of the open-ground search:
you wake outside its entrance (live: 112 m from where you fell, 35 m from the mouth). Files: cw_life.gd (_mouth_over);
tests/test_cosmos.gd test_caves_and_dungeons checks it.
