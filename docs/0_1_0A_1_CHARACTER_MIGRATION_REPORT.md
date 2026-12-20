# Build 0.1.0a.1 character migration report

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**Baseline HEAD at the start of this milestone:** `2fbf9e2`  
**Engine:** Godot 4.8.stable  
**Build:** 0.1.0a.1, protocol 11

This milestone replaces the Kenney player bodies used in normal gameplay with Quaternius Universal Base Characters and uses Universal Animation Library 2 where the installed clips actually match the requested state. Server-authoritative movement, prediction, collision, persistence, and spawning stay on the player controller. The character model is presentation only.

Phase A2 was not started.

## Asset locations

Both purchased packs were found by recursive search under `assets/`:

- `assets/Universal Animation Library 2/`
- `assets/Universal Base Characters/`

Runtime copies used by the game are staged locally in `assets/quaternius_runtime/`. That folder, both raw packs, and `checkpoints/` stay gitignored.

## Character models discovered

The Source pack contains six FullBody glTF bodies, matching hair rigs, dark and light body textures, FBX and Blender sources, and Godot, Unity, and Unreal project archives. Upper-body variants exist and were not used.

| Model id | File | Bones | Meshes | Measured triangles | Height observation |
| --- | --- | ---: | ---: | ---: | --- |
| regular_male | Regular_Male_FullBody.gltf | 65 | 3 | 13880 | About 1.82 m, feet near y=0 |
| regular_female | Regular_Female_FullBody.gltf | 65 | 3 | 14932 | Same skeleton family |
| superhero_male | Superhero_Male_FullBody.gltf | 65 | 3 | 14318 | Same skeleton family |
| superhero_female | Superhero_Female_FullBody.gltf | 65 | 3 | 15060 | Same skeleton family |
| teen_male | Teen_Male_FullBody.gltf | 65 | 3 | 13992 | Same skeleton family |
| teen_female | Teen_Female_FullBody.gltf | 65 | 3 | 15136 | Same skeleton family |

Regular male inspection:

- Skeleton path: `Armature/Skeleton3D`
- Bone order starts `root, pelvis, spine_01, spine_02, spine_03, neck_01, Head`
- Hands are `hand_l` and `hand_r`
- Feet are `foot_l` and `foot_r`
- Pelvis rest origin about `(0.0, 0.949, -0.043)`
- Meshes: eyebrows, eyes, body
- Native scale is already in meters. The old Kenney `0.48` scale is not applied.

Hair glTF files use the same 65-bone rig and are parented to the body skeleton. Customization exposed in the menus is limited to the six bodies, dark and light tones, and the hair styles present for that body. No extra colors were invented.

Kenney bodies remain under `art/characters/` as development backups. They are no longer listed or spawned in normal gameplay. Old save ids `medium`, `small`, `large`, and `feminine` map onto the new bodies.

## Animation clips discovered

`UAL2.glb` imported 134 clips on the same 65-bone skeleton. Tracks address `Armature/Skeleton3D` bones, starting at `pelvis`. The pack README says the file without `_RM` has root motion disabled. Gameplay uses `UAL2.glb`, not `UAL2_RM.glb`. Root position tracks, if present, are disabled. Character position stays on the server-authoritative body.

Discovered clip names, with the durations and loop flags printed by the Godot import:

A_TPose 2.5, Bandage 0.667 loop, Bow_Aim_Down 1.333, Bow_Aim_Neutral 2.5, Bow_Aim_Up 1.333, Bow_Notch 2.5, Bow_RapidShoot 0.433 loop, Bow_Shoot 0.667, Chest_Open 1.367, ClimbUp_1m 0.667, ClimbUp_2m 1.3, Consume 1.333, DoubleJump 0.9, Farm_Harvest 2.5, Farm_PickingTree 2.233, Farm_PlantSeed 2.767, Farm_ScatteringSeeds 1.567, Farm_Watering 3.8, Fish_Cast 1.833, Fish_Cast_Idle 2.333 loop, Fish_OH_Idle 2.333 loop, Fish_Reel 2.3, Fish_Reel_Failed 2.767, GetOffWall_2m 0.633, Hit_Knockback 0.833, IdleToLay 3.0, Idle_FoldArms 2.5 loop, Idle_Lantern 2.5 loop, Idle_No 2.5 loop, Idle_Rail 2.5 loop, Idle_Rail_Call 2.5, Idle_Shield 2.5 loop, Idle_Shield_Break 1.067, Idle_TalkingPhone 2.933 loop, JogToFlip 1.2, KipUp 1.167, LayToIdle 1.533, LiftAir 0.467, LiftAir_Fall 0.933, LiftAir_Fall_Air 1.3 loop, LiftAir_Fall_Impact 0.667, LiftAir_Hit_L 0.5, LiftAir_Hit_R 0.5, LiftAir_Idle 2.0 loop, Melee_Combo 2.267, Melee_Hook 0.467, Melee_Hook_Rec 0.6, Melee_Knee 0.867, Melee_Knee_Rec 0.233, Melee_Uppercut 1.067, Mining 0.9 loop, MonsterTransformation 2.233, NinjaJump_Double 0.9, NinjaJump_Idle 2.0 loop, NinjaJump_Land 1.267, NinjaJump_Start 0.967, OverhandThrow 1.333, SafetyVault 0.733, Shield_Dash 1.1, Shield_OneShot 0.833, Slide 2.0 loop, Slide_Exit 0.5, Slide_Start 0.833, Sprint_Shield 0.667 loop, StepUp 0.667, Surprise 2.467, Sword_Aerial_A 0.4, Sword_Aerial_A_Rec 0.433, Sword_Aerial_B 0.567, Sword_Aerial_Combo 1.0 loop, Sword_Aerial_Idle 1.067 loop, Sword_Block 1.233, Sword_Dash 1.567, Sword_GroundPound 1.167, Sword_Heavy_A 0.733, Sword_Heavy_A_Rec 1.0, Sword_Heavy_B 0.5, Sword_Heavy_B_Rec 0.767, Sword_Heavy_C 0.7, Sword_Heavy_C_Rec 0.567, Sword_Heavy_Combo 4.333, Sword_Heavy_D 2.333, Sword_Light_A 0.367, Sword_Light_A_Rec 0.5, Sword_Light_B 0.433, Sword_Light_B_Rec 0.567, Sword_Light_C 0.867, Sword_Light_C_Rec 0.7, Sword_Light_Combo 3.4, Sword_Light_D 1.667, Sword_Regular_A 0.433, Sword_Regular_A_Rec 0.967, Sword_Regular_B 0.533, Sword_Regular_B_Rec 1.033, Sword_Regular_C 2.0, Sword_Regular_Combo 3.0, Sword_UpperCut 0.7, TreeChopping 0.967 loop, Turn180_L 1.667, Turn180_R 1.667, Walk_Bwd 1.333 loop, Walk_Bwd_L 1.333 loop, Walk_Bwd_R 1.333 loop, Walk_Carry 2.0 loop, Walk_Fwd 1.333 loop, Walk_Fwd_L 1.333 loop, Walk_Fwd_R 1.333 loop, Walk_L 1.333 loop, Walk_R 1.333 loop, WallRun_Jump_L 0.733, WallRun_Jump_R 0.733, WallRun_L 0.733 loop, WallRun_R 0.733 loop, Yes 2.5, Zombie_Bite 1.5, Zombie_Idle 1.333 loop, Zombie_Run_Bwd 0.733 loop, Zombie_Run_Bwd_L 0.733 loop, Zombie_Run_Bwd_R 0.733 loop, Zombie_Run_Fwd 0.733 loop, Zombie_Run_Fwd_L 0.733 loop, Zombie_Run_Fwd_R 0.733 loop, Zombie_Run_L 0.733 loop, Zombie_Run_R 0.733 loop, Zombie_Scratch 1.8, Zombie_Spawn 2.833, Zombie_Walk_Bwd 1.333 loop, Zombie_Walk_Bwd_L 1.333 loop, Zombie_Walk_Bwd_R 1.333 loop, Zombie_Walk_Fwd 1.333 loop, Zombie_Walk_Fwd_L 1.333 loop, Zombie_Walk_Fwd_R 1.333 loop, Zombie_Walk_L 1.333 loop, Zombie_Walk_R 1.333 loop.

## Character models integrated

All six FullBody models are selectable. Appearance replicates `model_id`, `skin_id`, `hair_id`, and `display_name`. Saves store model, tone, and hair. Legacy saves are sanitized on load.

The reusable presentation scene is `scenes/player/character_visual.tscn`. `CharacterBody3D` authority was not moved onto the model.

## Animation clips integrated

| Gameplay state | Clip used | Note |
| --- | --- | --- |
| Stand | Idle_No | Neutral Idle is absent. Idle_No is the looping stand clip that leaves the hands free for held items. |
| Walk | Walk_Fwd | Present |
| Jog | Walk_Fwd | Jog clip is absent. Jog speed still runs. The walk cycle is the only forward locomotion clip in this edition. |
| Sprint | Walk_Fwd | Sprint clip is absent. Sprint speed still runs. |
| Airborne | LiftAir_Fall_Air | Standard Jump and Fall clips are absent. |
| Jump start family | NinjaJump_Start is loaded | The airborne state currently travels to the fall loop. |
| Prone enter | IdleToLay | No prone loop exists. The end pose is held. |
| Prone exit | LayToIdle is loaded | Return travel goes back to locomotion. |
| Melee blade | Sword_Regular_A | Present |
| Unarmed | Melee_Hook | Present |
| Mining | Mining | Present |
| Chopping | TreeChopping | Present |
| Other harvest | Farm_Harvest | Present |
| Container open | Chest_Open | Present |
| Hit reaction | Hit_Knockback | Present |
| Scavenger idle, walk, run, attack | Zombie_Idle, Zombie_Walk_Fwd, Zombie_Run_Fwd, Zombie_Scratch | Present |

AnimationTree stays active during actions. Action clips play through a one-shot layered over locomotion so recovery returns to the current locomotion pose instead of dropping the tree.

## Remaining animation gaps

These requested clips are not in the installed UAL2 edition and were not replaced with unrelated clips:

- Idle, the neutral stand cycle
- Jog
- Sprint
- Jump
- Fall
- Crouch
- Crouch movement
- Prone
- Crawl
- Death
- Shoot

Crouch still lowers the capsule, camera, and movement speed. The body does not play a crouch animation because none is installed. Prone lowers the capsule and camera and plays `IdleToLay`, then holds the lay pose. There is no crawl cycle, so prone movement keeps that held pose. Death has no clip. Firearm attacks have no shoot clip.

## Crouch, prone, and climbing

C and Z were bound, but the local stance was overwritten every frame by the last replicated stance before the server acknowledged the toggle. Local owners now keep the stance they requested. The capsule and camera update immediately. Other clients still read the replicated stance.

Standing is refused when a standing capsule would overlap world geometry.

Climb clips exist: `ClimbUp_1m`, `ClimbUp_2m`, `GetOffWall_2m`, and `SafetyVault`. Climbing stays disabled behind `Movement.CLIMB_ENABLED = false`. The old climb code remains in `Movement.step` for the existing unit test. Players no longer start a climb, so the wall-walk presentation is off. Climbing was not re-enabled because a full ledge traversal was not tested.

## Equipment attachments

Attachment bones are `hand_r`, `hand_l`, `spine_03`, `pelvis`, and `Head`. Held blade, firearm, axe, and pickaxe parent to the right-hand attachment. Preview captures showed the axe, pickaxe, blade, and firearm on the right hand rather than floating away from the body. The firearm barrel is not yet aligned cleanly with the character forward axis. Per-item offsets exist for further tuning.

## NPC behavior

Scavengers use a Quaternius body and the zombie locomotion and attack clips. Wildlife uses a non-humanoid capsule body. The existing scavenger AI was not replaced. In the character test, a nearby scavenger entered attack and reduced player health. Wildlife is not forced onto the humanoid rig. No death clip exists, so death presentation uses the hit reaction and the existing despawn.

## Multiplayer test results

Headless dedicated server plus two clients on protocol 11:

- Existing movement probe passed.
- Character probe saw both clients with `regular_male`, a 65-bone skeleton, and replicated display names.
- Inventory, production, distribution, and construction network probes passed.
- Appearance persistence was checked by save-blob restore and by the persistence restart probe. A separate windowed reconnect play session was not run.

Bone transforms are not replicated. Clients derive animation from replicated locomotion, stance, and action state.

## Performance observations

Measured on this machine:

| Asset | Triangles |
| --- | ---: |
| Kenney medium body | 1604 |
| Regular male | 13880 |
| Regular female | 14932 |
| Superhero male | 14318 |
| Superhero female | 15060 |
| Teen male | 13992 |
| Teen female | 15136 |

One Quaternius visual rebuild, including UAL2 library load, hair, and AnimationTree setup, took 463138 microseconds. Instantiating the Kenney medium scene alone took 2701 microseconds. Those two timings are not the same operation.

Client FPS, server CPU, draw calls, and texture memory were not measured. No benchmark numbers are claimed for those.

## Licensing status

Both packs include a CC0 1.0 notice from Quaternius. Copies of those notices are in `docs/licenses/`. A previously reviewed Quaternius site notice restricts redistribution of the raw files. Raw packs, Blender sources, FBX sources, and engine project archives stay out of Git. Export presets exclude the raw pack folders. Local runtime copies remain available for this machine and for a local export. They are not part of the public repository commit.

## Known limitations

- Jog and sprint movement work, but both currently present the walk cycle.
- Crouch is physical only.
- Prone uses a lay-down transition and a held pose. There is no crawl animation.
- Climbing is disabled.
- Neutral idle, standard jump, death, and shoot clips are missing.
- Firearm orientation still needs a hand-axis tune.
- Wildlife has no animal mesh in these packs, so it uses a simple non-humanoid body.
- Runtime Quaternius files are local and gitignored. A fresh clone needs those runtime copies before characters can load.
- Windowed multiplayer combat, gathering, and reconnect were not playtested beyond the headless probes and local preview captures.

## Recommended next steps

1. Obtain a Quaternius library edition that actually contains neutral idle, jog, sprint, jump, crouch, and death, or approve a documented substitute set.
2. Tune firearm and tool grips on `hand_r`.
3. Build and test a server-authoritative climb and ledge sequence before turning climbing back on.
4. Add a real wildlife mesh that is not a humanoid rig.
5. Run a windowed two-client playtest of crouch, prone, combat, gathering, and reconnect.

Stop here. Do not begin 0.1.0a Phase A2 without explicit approval.
