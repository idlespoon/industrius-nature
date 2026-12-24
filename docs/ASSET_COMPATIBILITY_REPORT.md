# Industrius Nature PRE-0.1.0a Asset and Plugin Compatibility Report

**Date:** 2026-12-20  
**Engine under test:** Godot 4.8.stable.official `6b1d9928d`  
**Production project:** `D:\Program Files (x86)\Grok\Projects\IN`  
**Production build:** 0.0.9a, protocol 10  
**Audit workspace:** `D:\Program Files (x86)\Grok\Projects\IN-asset-audit`  
**Production code:** inspected only. No production source, scene, or export preset was modified.  
**Third-party files:** kept in the isolated audit workspace. Nothing from this audit was committed.

This report records what was tested on this machine. A candidate is compatible only where a Godot 4.8 import, scene load, runtime, network, or export check actually ran. Headless scene loads are not playtests.

## 1. Scope

The audit evaluated seven candidates against the current server-authoritative survival prototype:

1. `walterpalladino/godot-tps-controller`
2. `NeonfireStudio/godot-advanced-third-person-controller`
3. `Jeh3no/Godot-Third-Person-Controller`
4. Quaternius Universal Animation Library Standard
5. `uzairdeveloper223/mixabridge`
6. `FrankVanris2/godot-proximity-voice`
7. Quaternius Modular Sci-Fi MegaKit, Standard and Source

Priority areas were crouch and prone, climbing and ledge transitions, animation blending, humanoid retargeting, voice chat, and modular environments.

Constraints followed during the audit:

- Existing gameplay systems were not replaced or integrated.
- Tests ran in isolated projects under the audit workspace.
- Compatibility is claimed only from recorded results.
- Third-party assets stay uncommitted until license and dependency review is accepted.

## 2. Production baseline

Industrius Nature already has the movement states these controllers advertise.

| Area | Current production behavior |
| --- | --- |
| Authority | Dedicated server simulates movement. Player nodes use multiplayer authority 1. Clients send input. Local owners predict with the same `Movement.step`. |
| Gaits | Walk, jog, sprint. |
| Stances | Stand, crouch, prone. Capsule heights 1.8, 1.15, and 0.7. |
| Climb | Stand only. Forward ray of 0.7 m, Space hold or forward input, climb speed 3.6. No ledge mantle or hang state. |
| Jump | Hold-to-extend jump. |
| Animation | Kenney GLB clips swapped on `AnimationPlayer`. No `AnimationTree`. Prone reuses the crouch clip. Climb reuses the walk clip. |
| Characters | Kenney medium, small, large, and feminine bodies. Medium skeleton has 45 bones. |
| Voice | `net/social.gd` captures PCM16 at 16 kHz, relays through the server, and plays `AudioStreamPlayer3D` with `max_distance` 28. The server relay does not cull by distance. Headless skips microphone setup. |
| World | Kenney pieces with generated box collision. Construction is a separate server-authoritative 2 m grid. |
| Session | ENet, UDP 7777, up to 8 peers. |

Any controller that owns movement locally would conflict with this authority model.

## 3. Comparison

| Candidate | Godot 4.8 result | License | Recommendation |
| --- | --- | --- | --- |
| TPS controller | FBX2glTF import failed on this machine. After switching those FBX files to ufbx, scenes loaded, but the character rig and animation tracks did not resolve cleanly. | Code MIT. Bundled Mixamo FBX files are not free to redistribute as raw files. | Reference |
| Advanced third-person controller | Imported and ran the menu scene after the Git LFS model was restored. Crouch, roll, and slide clips are present. Multiplayer is client-authority. | Code MIT. README says the character models are non-commercial only. | Reference |
| Jeheno third-person controller | Player and test map instantiated and the map ran on 4.8. No crouch, prone, or climb. | MIT | Reference |
| Quaternius UAL Standard | 46 clips imported, including crouch, walk, jog, sprint, and jump. No prone, crawl, or climb. Bone names do not match Kenney. | Pack `License.txt` is CC0. Quaternius site license updated 2026-08-28 restricts redistributing the raw assets. | Adapt, after license review and retargeting |
| MixaBridge | Editor addon imported. Mapped 52 Mixamo ybot bones. Kenney mapped only 28 bones. | MIT | Reference, unless the game later adopts Mixamo rigs |
| Proximity Voice | Addon tests passed on 4.8. Headless host and client connected, and one synthetic voice frame reached the host. Microphone audio was not tested. | MIT | Adapt |
| MegaKit Standard | After sibling textures were placed, 190 of 191 glTF files loaded with materials and no collision. `Decal_Line_90.gltf` failed. | Pack license text is CC0. Same Quaternius site restriction applies to raw redistribution. | Reference, or adapt only if Source is unavailable |
| MegaKit Source | Godot project and glTF files imported. 273 project meshes loaded with materials, 220 with collision. Example scene ran. | Pack `License_Source.txt` is CC0. Same raw-redistribution caution. | Adapt, after license review |

Recommendations use four outcomes:

- **Adopt:** usable with little change. None of the seven candidates met that bar for this game.
- **Adapt:** useful after bounded integration work that keeps server authority.
- **Reference:** useful as a design sample. Do not drop into production.
- **Reject:** not suitable. None were rejected solely for failing to open in Godot 4.8. The three controllers are reference material because adopting them would replace systems the game already owns.

## 4. Technical findings

### 4.1 TPS controller

Source: `https://github.com/walterpalladino/godot-tps-controller`  
Advertised features: `4.7`, Forward Plus.  
Code license: MIT.

Advertised gameplay includes standing and crouched locomotion, step handling, jump, wall and ladder climbing, and a retargetable humanoid model slot. The sample project is single-player. No multiplayer authority code was found.

Shipped import settings set `fbx/importer=1` on six files, including `mixamo-ybot.fbx` and `mixamo-basic-locomotion.fbx`. That importer needs FBX2glTF. The Godot 4.8 editor setting `filesystem/import/fbx/fbx2gltf_path` is empty on this machine, so those six imports failed. The TPS scene then failed to load the ybot and basic locomotion resources, and `TPSInteractionController` crashed on a null node.

A second isolated copy switched every FBX import to ufbx (`fbx/importer=0`). All 26 FBX files then imported. `y-bot.tscn` instantiated with 2 meshes, 1 skeleton, and 78 bones, with recovery warnings that `Alpha_Surface` and `LookAtModifier3D` lost their parent path. The TPS test scene instantiated with the UAL clips and Mixamo climb-hang clips present. Runtime still reported a null animation library, a `TPSInteractionController` error, and unresolved `%GeneralSkeleton` tracks, including crouch and climb clips. The exported Windows client started and repeated the unresolved-track warnings.

The bundled UAL library and Mixamo climb animations are the useful reference material. The controller itself is not ready to adopt on this Godot 4.8 setup, and its Mixamo source files should not be copied into the public game repository.

### 4.2 Advanced third-person controller

Source: `https://github.com/NeonfireStudio/godot-advanced-third-person-controller`  
Advertised features: `4.3`, Forward Plus.  
Code license: MIT.

The controller includes crouch, roll, slide, strafing, emotes, footsteps, and an `AnimationTree`. The player scene requires clips named `CrouchIdle`, `CrouchWalking`, `Rolling`, and `Sliding`. The inspected player scene contained 23 animations, including those crouch, roll, and slide clips. Prone and climb were not present.

A shallow clone left `Godette_Model.fbx` as a 133-byte Git LFS pointer. After the real file was downloaded, import succeeded and wrote the scene resource, with light-null errors during import. The menu scene ran on Godot 4.8 with an invalid UID warning that fell back to the text path. The exported Windows client started.

`--script` scene probes failed because the `Global` autoload is not registered the same way under `--script`. That failure is a probe limitation. The normal main-scene run is the valid runtime check.

Multiplayer assigns authority to the player whose node name matches the peer id. Non-authority peers skip local movement. That is client authority, which conflicts with Industrius Nature.

The README says the project code is MIT and the 3D model animations are for non-commercial projects only. The Godette model must stay out of a commercial build unless a separate license is obtained.

### 4.3 Jeheno third-person controller

Source: `https://github.com/Jeh3no/Godot-Third-Person-Controller`  
README support: Godot 4.4 through 4.7. Godot 4.8 is not listed.  
Godot Asset Store version 2.3, updated 2026-11-03, is marked unstable by the publisher.  
License: MIT.

Features are walk, run, jump, coyote time, camera modes, and a finite state machine. The inspected player scene had 11 animations: idle, walk, run, fall, up, wave, blink, footsteps, and tilt. Crouch, prone, and climb are absent.

The addon hardcodes `res://Godot-State-Machine-Third-Person-Controller/...` paths. Both a drop-in layout and a rooted layout instantiated the player and test map on Godot 4.8 because UIDs resolved. The rooted map ran, with warnings that the `play_char_*` input actions were missing and were added temporarily at runtime. The exported Windows client started and repeated those input warnings.

This controller is a clean single-player movement sample. It does not cover the priority movement states, and it is not a server-authoritative multiplayer controller.

### 4.4 Quaternius Universal Animation Library Standard

Source pack: Universal Animation Library Standard, OpenGameArt download extracted for this audit.  
Pack file: `Animation Library[Standard]/License.txt`, CC0 1.0.  
Current site license: `https://quaternius.com/license.html`, last updated 2026-08-28.

Godot 4.8 imported `AnimationLibrary_Godot_Standard.glb`. The probe counted 46 animations and 53 bones. Present locomotion clips include `Idle`, `Walk`, `Jog_Fwd`, `Sprint`, `Jump`, `Jump_Start`, `Jump_Land`, `Crouch_Idle`, and `Crouch_Fwd`. Searches for crawl, prone, and climb returned no matches.

Kenney `character-medium.glb` has 45 bones. UAL uses `DEF-*` names. The retarget probe found bone overlap 0 and `Crouch_Idle` track match 0 of 53. Playing these clips on the current Kenney bodies requires a retarget map. A successful visual retarget was not performed in this audit.

UAL Standard is the best animation source in this set for crouch and locomotion blending. It does not supply prone or climb. The Windows client and dedicated-server exports of the isolated UAL project both succeeded, and the exported client started.

### 4.5 MixaBridge

Source: `https://github.com/uzairdeveloper223/mixabridge`  
README: Godot 4.4+ editor addon.  
License: MIT.

The addon imported and its panel scene loaded. On Mixamo ybot it created a humanoid bone map and mapped 52 bones. Unmapped names were end bones and fingertips. On Kenney `character-medium.glb` it mapped 28 of 45 bones. Unmapped Kenney bones included toes, chest, upper chest, and the IK or control bones. There is no `mixamorig` prefix on the Kenney rig.

`Run_Fwd.FBX` from the local MixaBridge test set is an Unreal mannequin take, 89 bones, animation name `Unreal Take`. MixaBridge did not treat that file as a Mixamo rig.

MixaBridge helps a Mixamo pipeline. It does not retarget UAL `DEF-*` clips onto Kenney, and it does not convert the current Kenney animation set by itself. The isolated project exported and the exported client started. The addon is an editor tool, so a blank runtime export only shows that the project can be packaged.

### 4.6 Proximity Voice

Source: `https://github.com/FrankVanris2/godot-proximity-voice`  
README: Godot 4.6 or newer.  
License: MIT.

The addon is host-relayed PCM voice with push-to-talk or voice activity detection, host distance culling, 3D playback, mute and volume, and device selection. Default hearing radius is 10 m. Capture is skipped when the display server is headless. Avatars must be `Node3D` nodes named after the peer id in group `proximity_voice_avatar`, or the game must set `avatar_resolver`.

The isolated project imported on Godot 4.8. The addon's own headless tests passed: 34 tests, 299 assertions, 0 failures. A normal demo scene load instantiated. A `--script` probe failed because the autoload was absent. That is a probe limitation.

A later scene-run probe started a headless host and client on port 24681. Both reported the autoload present, display server `headless`, and a connected peer. The client injected one 640-byte synthetic frame. The host recorded received count 1 for that client peer. The client received count from the host stayed 0 because the host did not inject a frame. The host process logged 2 leaked ObjectDB instances at exit.

Microphone capture, two-window audible playback, distance fade, and a dedicated server with no player avatar were not tested. `capture_enabled` remained true in the probe print, while the addon source skips capture setup on the headless display server.

This is the closest voice candidate. It still needs adaptation:

- Keep the Industrius dedicated server as the relay authority.
- Resolve avatars from the existing player nodes and `owner_peer_id`.
- Decide hearing radius against the current client playback distance of 28.
- Leave microphone capture off on the headless server.
- Replace or wrap the current `Social` voice path rather than running two relays.

Windows client and dedicated-server exports succeeded, and both exported binaries started headless.

### 4.7 Modular Sci-Fi MegaKit

Standard download and Source pack were both inspected. The Source pack was also extracted by the owner into the production folder `assets/Modular SciFi MegaKit/`. That production folder is untracked and was not committed.

**Standard.** The extracted Standard glTF folders did not sit beside their textures at first, and the first import missed materials. After the Standard textures were copied into each glTF folder in the isolated project, the mesh probe loaded 190 files, all with materials, and 0 with collision. One file failed: `Decal_Line_90.gltf` references missing `Decal_Line_90_001.bin`. The pack contains `Decal_Line_90.bin`.

**Source Godot project.** The Source project advertises Godot 4.3. On Godot 4.8 it imported. The mesh probe loaded 273 resources, all with materials, and 220 with collision. `L_Example.tscn` loaded with 17 meshes. Runtime of that scene exited cleanly, with a deprecated `graph_offset` warning from the visual shader. The Windows client and dedicated-server exports succeeded, and the exported client started.

**Source glTF.** With sibling textures present, 272 glTF files loaded, 0 failed, all with materials, and 217 with collision.

Source is the stronger environment candidate because the Godot project already carries materials and many collision bodies. Standard is a partial free kit and needs collision authored in the game. Neither kit should replace server-authoritative construction. Construction pieces, permissions, costs, and persistence stay in `net/construction.gd` and `game/building_registry.gd`. MegaKit pieces can dress the range or supply visual meshes after collision, scale, and snap rules are checked.

The Source Godot materials live under `addons/quaternius/materials`. The glTF files still reference local PNG URIs, so a glTF-only copy still needs those textures beside the meshes.

## 5. License and redistribution

These notes are audit findings, not legal advice.

| Item | What the files or publishers say | Audit consequence |
| --- | --- | --- |
| TPS, Advanced, Jeheno, MixaBridge, Proximity Voice code | MIT | Code can be studied or adapted with the MIT notice kept. |
| TPS Mixamo FBX and climb clips | Adobe Mixamo FAQ, updated 2021-09-14: characters and animations are royalty free for video games. Adobe community licensing notes say raw character and animation files must not be redistributed as the product. Mixamo Additional Terms effective 2021-06-23 restrict AI/ML use. | Do not commit the bundled Mixamo FBX files to the public repository. |
| Advanced controller models | README: code MIT; 3D model animations non-commercial only. | Do not ship Godette or the bundled character models in a commercial build without a separate grant. |
| UAL Standard pack | `License.txt` in the downloaded pack: CC0 1.0. | Pack text allows use, including commercial use. |
| MegaKit Standard and Source packs | `License_Standard.txt` and `License_Source.txt`: CC0 1.0. Source text also says the Source project targets Godot 4.3 or newer. | Pack text allows use. |
| Quaternius site license | Updated 2026-08-28. Games may incorporate the assets. Raw assets may not be resold or redistributed as assets. Section 7 says the license in effect when the assets were obtained governs, and later changes are not retroactive. | The pack text and the current site text are not the same. Do not commit raw Quaternius files to the public repository until that conflict is reviewed. Shipping a built game that incorporates the assets is the use both texts allow. |
| Kenney characters already in production | Already part of the current game. | Unchanged by this audit. |

Downloads of UAL Standard and MegaKit Standard for this audit came from the Standard archives. The Source MegaKit was added by the owner during the audit. The date those files were obtained matters under the Quaternius site terms.

## 6. Test record

Engine binary: `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`  
Export templates: `C:\Users\Michael\AppData\Roaming\Godot\export_templates\4.8.stable`

| Test | Result |
| --- | --- |
| UAL import and clip inventory | Passed. 46 clips, no prone or climb. |
| UAL to Kenney bone-name retarget | Failed as a direct match. Overlap 0. Visual retarget not attempted. |
| Jeheno drop-in and rooted import, scene load, map runtime | Passed on 4.8, with missing InputMap warnings. |
| Advanced import after LFS restore, menu runtime | Passed, with UID fallback warning. |
| Advanced `--script` player and world probes | Failed on missing `Global` autoload. Not treated as a 4.8 incompatibility. |
| TPS shipped FBX2glTF import | Failed. Editor FBX2glTF path is empty. |
| TPS ufbx reimport | Passed for all 26 FBX files. |
| TPS ufbx scene and editor runtime | Scene instantiated. Runtime errors and unresolved animation tracks remained. |
| MixaBridge import, ybot map, Kenney map | Passed as an editor mapping test. Kenney map incomplete. |
| Proximity Voice addon tests | Passed. 299 assertions, 0 failures. |
| Proximity Voice headless host/client synthetic frame | Connected. Host received 1 frame. Microphone not tested. |
| MegaKit Standard mesh probe after texture placement | 190 loaded, 1 failed, 0 collision. |
| MegaKit Source project mesh probe | 273 loaded, 220 with collision. |
| MegaKit Source glTF mesh probe | 272 loaded, 217 with collision. |
| MegaKit Source example scene runtime | Passed, with `graph_offset` deprecation warning. |
| Windows client export | Succeeded for UAL, MegaKit Standard, MegaKit Source project, MegaKit Source glTF, Proximity Voice, Jeheno, Advanced, TPS ufbx, and MixaBridge. |
| Windows dedicated-server export | Succeeded for UAL, MegaKit Source project, and Proximity Voice. |
| Exported headless start | UAL, MegaKit Source, voice client, voice server, Jeheno, Advanced, TPS, and MixaBridge clients started. TPS repeated unresolved-track warnings. |

Logs are under `IN-asset-audit\results`.

## 7. Recommended acquisitions

Acquire or keep only what the next milestone will actually adapt:

1. Keep the already downloaded Quaternius UAL Standard archive for a later retarget prototype. Do not commit the raw library yet.
2. Keep the Source MegaKit the owner already downloaded. Prefer Source over Standard if an environment pass starts. Do not commit the untracked production copy yet.
3. Keep Proximity Voice as source to adapt. Do not enable it beside the current voice relay without a single authority path.
4. Do not acquire the Advanced controller models for shipping.
5. Do not add Mixamo raw files from the TPS repository to the public game repo.
6. MixaBridge is optional and only useful if a Mixamo character pipeline is chosen later.

No new purchase is required to continue. The Source MegaKit is already on disk.

## 8. Integration order

Do this only after a later development request. This audit does not integrate anything.

1. License gate. Decide whether raw Quaternius and any Mixamo files may live in the public repository, or only inside exported builds.
2. Animation presentation. Keep `Movement.step` and server authority. Add a retarget path from UAL onto the Kenney skeletons, then an `AnimationTree` or equivalent blend for idle, walk, jog, sprint, jump, and crouch. Prone and climb still need clips from somewhere else.
3. Voice. Adapt Proximity Voice or extend `net/social.gd` with distance culling, avatar lookup, and headless server behavior. Keep one relay.
4. Environment dressing. Use Source MegaKit meshes as visuals or collision references. Keep construction placement, costs, permissions, and saves on the server.
5. Controller study only. Use the three controllers as references for camera, crouch feel, and climb presentation. Do not replace `net/movement.gd`.

## 9. Risks

| Risk | Why it matters |
| --- | --- |
| Controller replacement | Would fight server authority, client prediction, crouch, prone, climb, persistence, and combat. |
| Direct UAL playback on Kenney | Track names do not match. Clips will not drive the current skeletons. |
| Missing prone and climb clips | UAL Standard does not contain them. Current prone and climb animations are placeholders. |
| Dual voice stacks | Two relays can double audio, skip dedicated-server rules, or disagree on hearing range. |
| MegaKit collision and scale | Source collision exists on many meshes, but snap size, door openings, and construction footprints were not measured against the 2 m build grid. |
| Standard MegaKit collision | Standard meshes loaded with zero collision bodies. |
| Public repository contents | Raw Mixamo files and raw Quaternius files can violate redistribution terms even when game use is allowed. |
| Untracked Source pack in production | `assets/Modular SciFi MegaKit/` is present and untracked. A broad `git add` could publish it by accident. |
| Export success is not gameplay proof | Exported binaries started headless. They were not played with keyboard, microphone, or two networked game clients. |
| Stale project docs | `docs/COPILOT_HANDOFF.md`, `docs/HOSTING.md`, and `docs/SECURITY_0_0_8.md` still describe 0.0.8 in places. |

## 10. Effort

| Work | Effort | Notes |
| --- | --- | --- |
| License review and repo ignore rules | Small | Needed before any third-party commit. |
| UAL retarget prototype on one Kenney body | Medium | Bone map, rest-pose check, and visual inspection. Not done here. |
| Locomotion blend for current states | Medium to large | Needs retargeted clips plus prone and climb sources. |
| Proximity Voice adaptation | Medium | Avatar resolver, dedicated server, one relay, distance rules, mic test. |
| MegaKit Source dressing pass | Medium to large | Scale, collision, materials, and separation from construction authority. |
| Drop-in replacement with any audited controller | Large and not recommended | High conflict with current multiplayer movement. |

## 11. Not tested

- Interactive play of any controller with keyboard and mouse.
- Visual quality of a completed UAL-to-Kenney retarget.
- Prone, crawl, mantle, or ledge-transition animation.
- Microphone speech, device switching, mute, and distance fade in two game windows.
- Proximity Voice on the Industrius dedicated server with real player avatars.
- MegaKit scale against the player capsule and the 2 m construction grid.
- Linux dedicated-server export of the candidate projects.
- A second machine or a remote network.

## 12. Bottom line

Godot 4.8 can import and start the isolated candidate projects, with the exceptions recorded above. None of the three controllers should replace the current movement stack. UAL Standard is worth adapting for crouch and locomotion after retargeting. Proximity Voice is worth adapting for distance-aware voice. MegaKit Source is worth adapting for modular environment art and collision. MixaBridge is a Mixamo tool, not a Kenney retargeter. Keep every raw third-party pack out of the public repository until the license review is done.
