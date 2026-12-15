## 2026-12-15 - Enemy tactics (track "tactics")
Asked: pirates on planets that roam in groups; smarter enemy combat - cover, hiding in rooms, retreat when low, healing, surround, ambush.
Done:
- New scripts/world/life/npc_tactics.gd (no class_name; state in metas "tac" / cosmos "tac_groups"): cover (rocks, ring samples, hulls, town walls and ridges via a blocked-line test, a peek point, crouch and step out to fire, re-pick when flanked; one cover search a frame in the world), rooms (a town's door, walked into, held), retreat under 30% hp until 70%, a band medic (one per band: lowest id) healing 12% max hp/s out of combat only (kneel pose + green glow), surround slots (slot_point), ambush (roam/hunt bands hold fire until the target is within 16 m, one is hurt, or 25 s).
- cosmos_npc.gd: pirates on a planet run TACT.planet_step (obeys metas band_mode / band_goal / band_target / band_lead; camp = old guard pacing; attacks non-pirate NPCs by a harmless bolt + hit chance); town guards use TACT.act for movement, firing gate and clip.
- moves.gd: new clips crouch, gun_crouch, heal (names added, none renamed).
- tests/test_npc_tactics.gd (8 tests); docs: tutorial.md t-combat paragraph.
Numbers: think every 0.4 s; sight 48 m; retreat 30% / return 70%; heal range 2.4 m; ambush close 16 m.
Files: scripts/world/life/npc_tactics.gd (new), scripts/world/life/cosmos_npc.gd, scripts/world/models/android/moves.gd, tests/test_npc_tactics.gd (new), data/docs/tutorial.md.

Also (2026-12-15, checked together): pirates circling a target (no cover near - a camp's levelled ground) fire as they move,
not only once on their slot (a palisade or a hull pushing them off it held their fire for good); the pause after a shot or a
blow is timed by the game's own delta, not by the clip's playback. test_cosmos.test_pirate_camps_fight_back puts you on the
camp's levelled ground after the camp is made (you stood 3 m under it - every bolt struck the ground); its plant count reads
only shader materials (the camp's palisade is a standard one). The pirate director's freed-NPC lookups untyped (an error a
second once a pirate was gone).
Files (also): scripts/world/life/npc_tactics.gd, scripts/world/life/pirate_director.gd, tests/test_cosmos.gd.

### Follow-up 2026-12-15: trees and the dead of dungeons / caves
- Trees: the planet's `rocks_near` already holds the trunks (patch.stand_solids: [pos, radius, height]); the line test (hits_rocks) now measures along the ground and checks the height, so a trunk blocks a chest-high line (before it measured 3-D from the trunk's foot and missed), and rock_cover picks the nearest 9 boulders/trunks behind-the-foe points.
- Dungeon / cave foes: TACT.foe_intent (skeleton, demon, guardian; not lords over scale 1.5, not the Minotaur) used in _dungeon_fight and _cave_fight: melee packs take slots (outer ring 9 m, then 1.7 m), demons take cover behind pillars/walls (dungeon.cam_hit as the line test, candidates kept where dungeon.push / floor_top say it can stand; caves: carved rock density) and fire from it, all retreat under 30% hp. Boss fights untouched.
- Tests: trunk cover + blocking, skeleton pack slots, demon behind a pillar, low-health retreat, lord excluded (test_npc_tactics, 10 tests).

### Follow-up 2026-12-15: pirates walk into and out of ships (no teleporting)
- CosmosNpc.board_pirate(ship): the crew's walk (_to_ride) - round the hull, up the ramp, in at the door, a few steps along the deck as a child of its interior; then meta "boarded" = true (it stands there). Started by npc_tactics.planet_step when band_mode == "roam" and meta "band_board" is a live ship; cancelled (walk back out, disembark) when band_board is removed.
- CosmosNpc.disembark(ship): placed inside at the door, walks the ramp (_walk_ramp) to a step past the foot, then the planet's frame again; metas "disembarking" while on the ramp, "disembarked" = true at the end.
- Tests: boarding passes the ramp's middle before "boarded"; disembarking starts at the door and ends at the foot.
Also: test_cosmos.test_caves_and_dungeons's "far off: put away" check moves you away too (the world's own round in the awaited frame woke the dungeon again round you, where you still stood).

## 2026-12-15 - Checked live: dungeon fights, and fixes from it
Asked: "check those now" (the dungeon / cave fights and a raid by ship, live). Found and fixed:
- Dungeon monsters walked straight at you and pressed against the wall when you were in another room. CosmosDungeon.way_to:
  its rooms are a tree on a 15 m grid joined by straight corridors, so the next room on the one way to you is found from
  the plan's parent links; they head for this room's doorway on that side, then down the corridor (the Labyrinth keeps
  the Minotaur's own way). The plan is laid out once and kept in the meta "route_L".
- A skeleton's slot round you could lie in the rock or another room (the outer ring at 9 m): then it comes straight for
  you, the way through the doorways.
- Demons in cover inside 6 m dropped their tactics and charged: now only inside 3 m (their claws), so they hold cover.
- Monsters stood inside one another (three on one spot): NpcTactics.spacing nudges each a body width off its packmates
  (the groups' lists shared, rebuilt twice a second), and never into you (a 0.8 m keep-off) - in dungeons and caves.
- Live check: in a dungeon 15 skeletons came through the corridors and surrounded you within seconds, three demons held cover
  8-9 m off; a band of 5 walked up its ship's ramp, lifted off, came back, and walked out down the ramp into its camp.
Files: scripts/world/life/cosmos_dungeon.gd, cosmos_npc.gd, npc_tactics.gd.

## 2026-12-15 - The riflemen's moves: full walk, run and close-combat animations
Asked: "have you implemented full walk and attack animations for the pirates?" then "implement everything, realistic and
detailed". Before: the pirate had no run or idle (dropped in the port to code), walked with its rifle gone (plain "walk"),
stood about in a boxer's guard, slid its feet (the walk cycle is 1.07 m/s, they moved at 2.2-4.4 m/s), walked forwards
while strafing, froze its legs mid-step to fire, lost its rifle when hit, and never struck in close.
- New clips (moves.gd, every armed character's gun set): gun_aim (on the sights, breathing), gun_advance (a crouched
  tactical walk, the chest steadied on the sights, hips swinging, the muzzle still), gun_back (the backpedal: toes down
  first), gun_strafe_l / gun_strafe_r (step-close side-steps: the leading foot lifts out, the weight follows, the trailing
  foot closes - never crossing; the hips dip as the stance widens and sway over the bearing foot), gun_run (low ready:
  both hands, the stock under the arm, the muzzle down ahead), gun_butt (a horizontal butt-stroke: coil to the right hip,
  uncoil with a step in, the butt round at the head; hit frame 8), gun_kick (a front kick holding the rifle; hit frame 6),
  gun_hit (knocked back, the rifle pulled in, kept in both hands), gun_ko (the left hand lets go, the muzzle drops, the
  right hand lets go mid-fall, the rifle tumbles and lies on its side by him). The pirate's run, idle and gun_run back.
- The gait (npc_tactics.gd gait()): the clip by the way it moves against the way it faces - ahead / sideways / back on the
  sights, a carry or a run otherwise - the pace held to what that gait does (sideways 1.3, back 1.15, aimed advance 2.0
  m/s) and the clip's rate matched to the ground speed (each gait's pace from its stride: walk 1.07, advance 1.39, back
  0.92, side-step 0.94, run 2.99 m/s) - the feet planted. Pirates and the towns' riflemen / archers.
- Planted to fire and to strike (no sliding under a standing pose); in close (2 m) a rifle-butt or a kick instead of a shot,
  the blow landing on the clip's own frame; a pirate walking about carries its rifle, stands easy with it.
- Live (bot window, a camp's fight): side-steps 1.33 m/s at 1.38x, backpedal 1.18 at 1.25x, aimed advance 2.0 at 1.44x,
  shots planted (0.01 m/s), the butt-stroke planted through its swing.
Files: scripts/world/models/android/moves.gd, scripts/world/life/npc_tactics.gd, cosmos_npc.gd, cosmos_traveller.gd;
new test tests/test_pirate_moves.gd (5 tests: the clips, each stride against its pace, feet never crossing, the rifle
falling to the ground, the gait choice).
