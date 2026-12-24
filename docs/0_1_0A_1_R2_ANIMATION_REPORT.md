# Build 0.1.0a.1 Revision 2 animation report

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**Baseline HEAD at the start of this revision:** `d8479c8`  
**Checkpoint branch:** `checkpoint/pre-0.1.0a.1-r2`  
**Engine:** Godot 4.8.stable  
**Build:** 0.1.0a.1, protocol 11

This revision re-evaluates the Quaternius character pipeline after Universal Animation Library was added to the asset directory. Previous UAL2-only gaps are not assumed to remain valid. Server-authoritative movement, prediction, combat, inventory, crafting, construction, and persistence stay on the existing controllers. Character animation is presentation only.

Sky3D was not started.

## Asset locations

Recursive search under `assets/` found all three packs:

- `assets/Universal Base Characters/`
- `assets/Universal Animation Library/`
- `assets/Universal Animation Library 2/`

Runtime copies used by the game stay in the gitignored folder `assets/quaternius_runtime/`. Gameplay uses the in-place files `UAL1.glb` and `UAL2.glb`, not the `_RM` root-motion files. Raw packs were not overwritten.

## 1. Total clips discovered

Godot imported **254** clips:

- Universal Animation Library: **120**
- Universal Animation Library 2: **134**

Every imported clip used 56 tracks on 55 bones. The first track path is `Armature/Skeleton3D:pelvis`. None of the in-place clips had a root position track, and measured root delta was 0.

## 2. Clips from UAL1

A_TPose, BackFlip, Celebration, ClimbLedge, Climb_Down, Climb_Enter, Climb_Exit, Climb_Idle, Climb_Left, Climb_Right, Climb_Up, Counter_Angry, Counter_Enter, Counter_Exit, Counter_Give, Counter_Idle, Counter_Show, Crawl_Bwd, Crawl_Enter, Crawl_Exit, Crawl_Fwd, Crawl_Idle, Crawl_Left, Crawl_Right, Crouch_Bwd, Crouch_Bwd_L, Crouch_Bwd_R, Crouch_Enter, Crouch_Exit, Crouch_Fwd, Crouch_Fwd_L, Crouch_Fwd_R, Crouch_Idle, Crouch_Left, Crouch_Right, Crying, Dance, Death01, Death02, Dodge_Left, Dodge_Right, Drink, Driving, Fixing_Kneeling, GroundSit_Enter, GroundSit_Exit, GroundSit_Idle, Hit_Chest, Hit_Head, Hit_Shoulder_L, Hit_Shoulder_R, Hit_Stomach, Idle, Idle_LookAround, Idle_Paper, Idle_Rock, Idle_Scissors, Idle_Talking, Idle_Tired, Idle_Torch, Interact, Jog_Bwd, Jog_Bwd_L, Jog_Bwd_R, Jog_Fwd, Jog_Fwd_L, Jog_Fwd_LeanL, Jog_Fwd_LeanR, Jog_Fwd_R, Jog_Left, Jog_Right, Jump, Jump_Land, Jump_Start, Kick, PickUp_Kneeling, PickUp_Table, Pistol_Aim_Down, Pistol_Aim_Neutral, Pistol_Aim_Up, Pistol_Idle, Pistol_Reload, Pistol_Shoot, PunchKick_Enter, PunchKick_Exit, Punch_Cross, Punch_Jab, Push, Push_Enter, Push_Exit, Roll, Sitting_Enter, Sitting_Exit, Sitting_Idle, Sitting_Idle02, Sitting_Idle03, Sitting_Nodding, Sitting_Talking, Spell_Double_Enter, Spell_Double_Exit, Spell_Double_Idle, Spell_Double_Shoot, Spell_Simple_Enter, Spell_Simple_Exit, Spell_Simple_Idle, Spell_Simple_Shoot, Sprint, Sprint_Enter, Sprint_Exit, Swim_Fwd, Swim_Idle, Sword_Attack, Sword_Attack_Standing, Sword_Enter, Sword_Exit, Sword_Idle, Turn90_L, Turn90_R, Walk, Walk_Formal.

The installed UAL1 pack is the fuller Universal Animation Library. It is not the earlier 46-clip Standard audit set.

## 3. Clips from UAL2

A_TPose, Bandage, Bow_Aim_Down, Bow_Aim_Neutral, Bow_Aim_Up, Bow_Notch, Bow_RapidShoot, Bow_Shoot, Chest_Open, ClimbUp_1m, ClimbUp_2m, Consume, DoubleJump, Farm_Harvest, Farm_PickingTree, Farm_PlantSeed, Farm_ScatteringSeeds, Farm_Watering, Fish_Cast, Fish_Cast_Idle, Fish_OH_Idle, Fish_Reel, Fish_Reel_Failed, GetOffWall_2m, Hit_Knockback, IdleToLay, Idle_FoldArms, Idle_Lantern, Idle_No, Idle_Rail, Idle_Rail_Call, Idle_Shield, Idle_Shield_Break, Idle_TalkingPhone, JogToFlip, KipUp, LayToIdle, LiftAir, LiftAir_Fall, LiftAir_Fall_Air, LiftAir_Fall_Impact, LiftAir_Hit_L, LiftAir_Hit_R, LiftAir_Idle, Melee_Combo, Melee_Hook, Melee_Hook_Rec, Melee_Knee, Melee_Knee_Rec, Melee_Uppercut, Mining, MonsterTransformation, NinjaJump_Double, NinjaJump_Idle, NinjaJump_Land, NinjaJump_Start, OverhandThrow, SafetyVault, Shield_Dash, Shield_OneShot, Slide, Slide_Exit, Slide_Start, Sprint_Shield, StepUp, Surprise, Sword_Aerial_A, Sword_Aerial_A_Rec, Sword_Aerial_B, Sword_Aerial_Combo, Sword_Aerial_Idle, Sword_Block, Sword_Dash, Sword_GroundPound, Sword_Heavy_A, Sword_Heavy_A_Rec, Sword_Heavy_B, Sword_Heavy_B_Rec, Sword_Heavy_C, Sword_Heavy_C_Rec, Sword_Heavy_Combo, Sword_Heavy_D, Sword_Light_A, Sword_Light_A_Rec, Sword_Light_B, Sword_Light_B_Rec, Sword_Light_C, Sword_Light_C_Rec, Sword_Light_Combo, Sword_Light_D, Sword_Regular_A, Sword_Regular_A_Rec, Sword_Regular_B, Sword_Regular_B_Rec, Sword_Regular_C, Sword_Regular_Combo, Sword_UpperCut, TreeChopping, Turn180_L, Turn180_R, Walk_Bwd, Walk_Bwd_L, Walk_Bwd_R, Walk_Carry, Walk_Fwd, Walk_Fwd_L, Walk_Fwd_R, Walk_L, Walk_R, WallRun_Jump_L, WallRun_Jump_R, WallRun_L, WallRun_R, Yes, Zombie_Bite, Zombie_Idle, Zombie_Run_Bwd, Zombie_Run_Bwd_L, Zombie_Run_Bwd_R, Zombie_Run_Fwd, Zombie_Run_Fwd_L, Zombie_Run_Fwd_R, Zombie_Run_L, Zombie_Run_R, Zombie_Scratch, Zombie_Spawn, Zombie_Walk_Bwd, Zombie_Walk_Bwd_L, Zombie_Walk_Bwd_R, Zombie_Walk_Fwd, Zombie_Walk_Fwd_L, Zombie_Walk_Fwd_R, Zombie_Walk_L, Zombie_Walk_R.

Overlapping names include `A_TPose`. Locomotion preference went to UAL1 because that library contains the matching idle, walk, jog, sprint, crouch, crawl, jump, and death set. Gathering, mining, chopping, blade attacks, and scavenger zombie clips stayed on UAL2 because those clips are present there and already matched the gameplay actions.

## 4. Clips integrated

Active character scenes load only the registry clips, not the full 254. The character test confirmed the loaded clip count stays under 80. Gameplay identifiers live in `game/animation_registry.gd`.

| Identifier | Source | Clip |
| --- | --- | --- |
| locomotion.idle | UAL1 | Idle |
| locomotion.walk | UAL1 | Walk |
| locomotion.jog | UAL1 | Jog_Fwd |
| locomotion.sprint | UAL1 | Sprint |
| locomotion.jump_start | UAL1 | Jump_Start |
| locomotion.jump | UAL1 | Jump |
| locomotion.land | UAL1 | Jump_Land |
| stance.crouch_enter | UAL1 | Crouch_Enter |
| stance.crouch_idle | UAL1 | Crouch_Idle |
| stance.crouch_walk | UAL1 | Crouch_Fwd |
| stance.crouch_exit | UAL1 | Crouch_Exit |
| stance.prone_enter | UAL1 | Crawl_Enter |
| stance.prone_idle | UAL1 | Crawl_Idle |
| stance.prone_crawl | UAL1 | Crawl_Fwd |
| stance.prone_exit | UAL1 | Crawl_Exit |
| traversal.climb_enter | UAL1 | Climb_Enter |
| traversal.climb | UAL1 | Climb_Up |
| traversal.climb_idle | UAL1 | Climb_Idle |
| traversal.climb_exit | UAL1 | Climb_Exit |
| traversal.ledge | UAL1 | ClimbLedge |
| combat.melee | UAL2 | Sword_Regular_A |
| combat.melee_recover | UAL2 | Sword_Regular_A_Rec |
| combat.unarmed | UAL1 | Punch_Jab |
| combat.firearm_idle | UAL1 | Pistol_Idle |
| combat.firearm_aim | UAL1 | Pistol_Aim_Neutral |
| combat.firearm_fire | UAL1 | Pistol_Shoot |
| combat.reload | UAL1 | Pistol_Reload |
| combat.hit | UAL1 | Hit_Chest |
| combat.death | UAL1 | Death01 |
| interaction.gather | UAL2 | Farm_Harvest |
| interaction.mine | UAL2 | Mining |
| interaction.chop | UAL2 | TreeChopping |
| interaction.craft | UAL1 | Fixing_Kneeling |
| interaction.object | UAL1 | Interact |
| npc.idle | UAL2 | Zombie_Idle |
| npc.patrol | UAL2 | Zombie_Walk_Fwd |
| npc.chase | UAL2 | Zombie_Run_Fwd |
| npc.attack | UAL2 | Zombie_Scratch |

No clip named `Jog` was invented. The library clip is `Jog_Fwd`.

## 5. Skeleton compatibility results

Universal Base Character `Regular_Male_FullBody` and both animation libraries use the same 65-bone hierarchy:

`root, pelvis, spine_01, spine_02, spine_03, neck_01, Head`, both arms and hands, and both legs and feet.

- Root bone: `root`
- Animation tracks start at `pelvis`
- Body scale remains 1.0 meter scale
- Direct reuse works by remapping track paths onto the body `Skeleton3D`
- Kenney retargeting was not used
- Kenney bodies are not spawned in gameplay

Pelvis rest origins differ slightly: body `(0.0, 0.9491, -0.043)`, libraries `(0.0, 0.9167, -0.0501)`. The shared bone names and hierarchy were sufficient for direct playback. Root position tracks stay disabled so animation cannot override server movement.

Walk tracks on the rebuilt character resolved to bones on the 65-bone skeleton.

## 6. Corrected animation defects

- Neutral idle, jog, and sprint now play UAL1 clips instead of repeating the walk cycle.
- Jump uses `Jump_Start`, airborne uses `Jump`, and landing uses `Jump_Land`.
- Crouch plays enter, idle, forward movement, and exit. Measured pelvis height: idle 0.877 m, crouch 0.470 m.
- Prone plays crawl enter, crawl idle, crawl forward, and crawl exit. Measured pelvis height: 0.148 m.
- Idle arm pose differs from rest by 1.563 radians, so the standing pose is not a T-pose or rest pose.
- AnimationTree stays active during actions. AnimationPlayer playback is stopped while the tree drives the skeleton.
- Death can leave the death state after respawn.
- Server stance is no longer overwritten by the last replicated stance during `_process`. That wipe had prevented remote stance changes from sticking on the dedicated server.

C crouch and Z prone still drive the existing server stance, capsule, camera, and clearance checks. Capsule heights remain 1.15 m crouched and 0.7 m prone.

## 7. Remaining animation gaps

- No hang clip exists in either library.
- Directional walk, jog, crouch, and crawl variants exist and are not blended yet. Forward clips are used because the body already faces movement.
- `interaction.craft` is registered to `Fixing_Kneeling`. Station jobs still play the object-interact action.
- Rifle and shotgun fire use the pistol fire, idle, and reload clips. No separate rifle clip exists in these packs.
- Swim clips exist and are unused because swimming is not a current gameplay state.
- Sitting, emotes, fishing, bow, shield, and spell clips were inventoried and left out of active scenes.

## 8. Combat animation results

Melee blade attacks play `Sword_Regular_A`, then `Sword_Regular_A_Rec` after the attack action ends. Unarmed attacks play `Punch_Jab`. Firearm idle uses `Pistol_Idle` while standing still with a firearm. Firing plays `Pistol_Shoot`. Reload plays `Pistol_Reload` after a successful magazine refill. Damage plays `Hit_Chest`. Death plays `Death01`.

The character test confirmed the AnimationTree stays active through attack, shoot, and reload. Damage and magazine changes remain server-side. Weapon damage and combat balance were not changed.

Combat actions still play as full-body one-shots over locomotion. Upper-body filtering was not required for the recovery checks that passed, and it was not added.

## 9. Equipment attachment results

Attachment bones remain `hand_r`, `hand_l`, `spine_03`, `pelvis`, and `Head`. Blade, firearm, axe, and pickaxe parent to the right-hand attachment. Per-item offsets remain configurable.

Measured mesh-to-hand distances after placement:

| Item | Mesh center distance to hand |
| --- | ---: |
| basic_melee | 0.168 m |
| basic_firearm | 0.048 m |
| primitive_axe | 0.274 m |
| primitive_pickaxe | 0.273 m |

The firearm mesh origin sits away from the mesh because the source gun AABB starts near x=1.95. The visible mesh still lands at the hand. No Kenney bone names are used.

## 10. NPC behavior results

Scavengers still use the existing server AI and the Quaternius scavenger body. Idle, patrol, chase, and attack continue to use the zombie clip set. Death now plays `Death01` instead of repeating the hit reaction. Wildlife remains a non-humanoid capsule and is not forced onto the humanoid rig.

In the character test, a nearby scavenger entered attack and reduced player health. Survival tests still kill an enemy and confirm loot-table rolls.

## 11. Multiplayer test results

Headless dedicated server plus clients:

- Character probe: both clients spawned `regular_male` with a skeleton and replicated names.
- Movement probe: passed.
- Stance probe: the watching client saw the other player at `stance=2` and `locomotion=6` after the drive client went prone.
- Inventory, production, distribution, construction, and persistence probes passed.
- Full regression list in `README.md` passed, including `run_stance_net_probe.gd`.

A windowed two-client play session was not run in this revision. Bone transforms are not replicated. Clients derive animation from replicated locomotion, stance, held item, and action state.

## 12. Performance observations

Measured on this machine:

| Measurement | Result |
| --- | --- |
| Regular male visual rebuild, including both libraries, hair, and AnimationTree | 435543 microseconds |
| Kenney medium instantiate | 2783 microseconds |
| Regular male triangles | 13880 |

Those two spawn timings are not the same operation. Client FPS, skeleton CPU cost, animation memory, and server CPU were not measured. No benchmark numbers are claimed for those.

Unused clips stay out of active character scenes.

## 13. Licensing status

| Pack | Creator | License in the pack | Source on this machine |
| --- | --- | --- | --- |
| Universal Base Characters Source | Quaternius | CC0 1.0 | `assets/Universal Base Characters/` |
| Universal Animation Library | Quaternius | CC0 1.0 | `assets/Universal Animation Library/` |
| Universal Animation Library 2 | Quaternius | CC0 1.0 | `assets/Universal Animation Library 2/` |

Notices are copied to `docs/licenses/`. A previously reviewed Quaternius site notice restricts redistribution of the raw files. Raw packs, runtime copies, Blender sources, and FBX sources stay out of Git. Export presets exclude the three raw pack folders. Exported builds may embed the runtime bodies and animations required to run the game.

## 14. Known limitations

- Climbing remains disabled behind `Movement.CLIMB_ENABLED = false`. UAL1 contains climb enter, up, idle, exit, and ledge clips, and UAL2 contains short climb-up and vault clips. A full server-authoritative ledge sequence with maximum height, ledge detection, and return to movement was not tested, so climbing was not re-enabled.
- Crouch, prone, and crawl were verified by capsule checks, AnimationTree state, and measured pelvis height in headless Godot. They were not rechecked in a windowed play session.
- Firearm orientation still uses the existing grip solver. A windowed barrel-alignment pass was not repeated.
- Wildlife still has no animal mesh.
- Runtime Quaternius files are local and gitignored. A fresh clone needs those runtime copies before characters can load.
- One baseline distribution network probe failed with "character is already connected" and passed on the later full rerun.

## 15. Recommended next steps

1. Windowed two-client playtest of crouch, prone, crawl, firearm fire, reload, gathering, and death.
2. Build and test the climb enter, climb loop, ledge, and exit sequence before turning climbing back on.
3. Blend directional locomotion clips if strafing presentation needs them.
4. Trigger `Fixing_Kneeling` from station crafting if that presentation is wanted.
5. Add a non-humanoid wildlife mesh.

Stop here. Do not begin Sky3D integration until this build is approved.
