# Industrius Nature — Audio Asset Licenses

Build **0.0.4b** foundational audio library + spatial playback.  
This document covers only assets imported under `assets/audio/`. Staging dumps under `assets/sounds/` and `assets/music/` are local source caches and are **not** part of the shipped repository tree.

> Do not assume royalty-free means CC0. Each pack is listed with its stated license. Assets with unclear provenance are flagged for manual review.

---

## Summary

| Pack | Imported | License | Status |
|------|----------|---------|--------|
| Kenney UI Audio | `sfx/ui/` | CC0 1.0 | Cleared |
| Fantozzi's Footsteps | `sfx/player/` | CC0 1.0 | Cleared (verified via OpenGameArt) |
| Factory & Automation SFX | `sfx/industrial/`, `sfx/gathering/` | CC0 1.0 | Cleared |
| Industrial Machinery SFX (VD Sounds) | `sfx/industrial/`, `sfx/vehicles/`, `ambience/`, `sfx/gathering/` | Royalty-free (custom) | Cleared for game use; redistribution restrictions apply |
| Post-Apocalyptic Morning, Afternoon and Night | `music/` | CC0 1.0 | Cleared (verified via OpenGameArt) |
| Sonniss GDC 2026 Game Audio Bundle | curated subset across `sfx/`, `ambience/` | Royalty-free (Sonniss GDC terms) | Cleared for game use; **full pack dumps kept outside Git** |
| Unlabeled RPG-style SFX | `sfx/combat/`, `sfx/player/`, `sfx/ui/` | **Unclear** | **FLAGGED — manual review** |
| The World Fell Silent | — | — | **Missing — not downloaded** |
| Named “RPG Sound Effect Pack” archive | — | — | **Not found as a labeled pack** (loose files only) |

Original license artifacts are preserved under `assets/audio/licenses/`.

---

## 1. Kenney UI Audio

- **Asset pack name:** UI Audio / UI SFX Set
- **Original creator:** Kenney Vleugels (Kenney.nl)
- **Source URL:** https://kenney.nl (pack: Kenney UI Audio)
- **License type:** Creative Commons Zero (CC0 1.0)
- **Attribution requirements:** Not mandatory; credit appreciated
- **Download date:** Unknown (present in local Downloads / project staging)
- **Imported directory:** `assets/audio/sfx/ui/`
- **Redistribution restrictions:** None beyond CC0 terms
- **Preserved license file:** `licenses/kenney_ui_audio/License.txt`

---

## 2. Fantozzi's Footsteps

- **Asset pack name:** Fantozzi's Footsteps (Grass/Sand & Stone)
- **Original creator:** Fantozzi (sliced/submitted by qubodup)
- **Source URL:** https://opengameart.org/content/fantozzis-footsteps-grasssand-stone  
  (Also FreeSound pack https://freesound.org/people/Fantozzi/packs/10338/)
- **License type:** CC0 1.0
- **Attribution requirements:** Not required; credit appreciated
- **Download date:** Unknown (local archive `Fantozzi-footsteps.7z`)
- **Imported directory:** `assets/audio/sfx/player/` (OGG only; FLAC retained outside git in staging)
- **Redistribution restrictions:** None beyond CC0 terms
- **Notes:** Archive contained no embedded license text; license confirmed from OpenGameArt listing. See `licenses/fantozzi_footsteps/LICENSE_NOTES.txt`.

---

## 3. Factory & Automation SFX

- **Asset pack name:** Factory & Automation SFX Pack
- **Original creator:** Not named in pack `LICENSE.txt` / `README.txt` (CC0 dedication in-pack)
- **Source URL:** Local archive `Factory_Automation_SFX_Pack.zip` (origin URL not recorded in download metadata)
- **License type:** CC0 1.0 Universal
- **Attribution requirements:** Not required; credit appreciated
- **Download date:** Unknown
- **Imported directory:** Curated OGG subset → `assets/audio/sfx/industrial/` and `assets/audio/sfx/gathering/`
- **Redistribution restrictions:** None beyond CC0 terms
- **Preserved license files:** `licenses/factory_automation/LICENSE.txt`, `README.txt`
- **Curation note:** Full pack (WAV/MP3/OGG) kept outside the repo in local staging; only a practical preliminary OGG selection was imported.

---

## 4. Industrial Machinery SFX

- **Asset pack name:** Industrial Machinery SFX
- **Original creator / licensor:** VD Sounds
- **Source URL:** Local archive `industrial-machinery-sfx.zip`
- **License type:** Custom royalty-free license (not CC0)
- **Attribution requirements:** Not required; welcome but optional
- **Download date:** Unknown
- **Imported directory:** Curated WAV subset → `assets/audio/sfx/industrial/`, `assets/audio/sfx/vehicles/`, `assets/audio/ambience/`, `assets/audio/sfx/gathering/`
- **Redistribution restrictions:**
  - **Allowed:** Use inside finished games/media (including commercial), edit/combine
  - **Prohibited:** Resell or redistribute the sounds on their own or as part of a sound/sample/asset library
- **Preserved license file:** `licenses/industrial_machinery/LICENSE.txt`

---

## 5. Post-Apocalyptic Morning, Afternoon and Night

- **Asset pack name:** Post-Apocalyptic Morning, Afternoon and Night
- **Original creator:** MintoDog
- **Source URL:** https://opengameart.org/content/post-apocalyptic-morning-afternoon-and-night
- **License type:** CC0 1.0
- **Attribution requirements:** Not required; credit appreciated
- **Download date:** Unknown (loose files in Downloads / `assets/music/` staging)
- **Imported directory:** `assets/audio/music/` (OGG only; MP3 retained outside git)
- **Redistribution restrictions:** None beyond CC0 terms
- **Notes:** No license file accompanied the loose downloads; license confirmed from OpenGameArt listing. See `licenses/post_apocalyptic_daycycle/LICENSE_NOTES.txt`.

---

## 6. Sonniss GDC 2026 Game Audio Bundle (curated)

- **Asset pack name:** Sonniss.com GDC 2026 Game Audio Bundle (supplier packs extracted locally)
- **Original creators:** Multiple (344 Audio, Alexander Kopeikin, CB_Sounddesign, Cinematic Sound Design, David Dumais Audio, Epic Stock Media, Federico Soler, and others listed in Sonniss readme)
- **Source URL:** https://sonniss.com (GDC Game Audio Bundle)
- **License type:** Royalty-free (Sonniss GDC bundle terms — personal or commercial use without attribution)
- **Attribution requirements:** Not required per bundle readme
- **Download date:** Local ZIP + extracted supplier folders
- **Imported directories (size-capped ≤12 MB per file):**
  - `assets/audio/sfx/ui/`
  - `assets/audio/sfx/player/`
  - `assets/audio/sfx/combat/`
  - `assets/audio/sfx/industrial/`
  - `assets/audio/sfx/vehicles/`
  - `assets/audio/ambience/`
- **Redistribution restrictions:** Follow Sonniss GDC bundle license PDF. Sounds may be used in games; do not republish the full bundle. **Full multi-GB collection stays outside GitHub.**
- **Preserved license artifacts:** `licenses/sonniss_gdc2026/License - GDC Game Audio.pdf`, `Readme.txt`
- **Local staging (gitignored):** `assets/sounds/sonniss_gdc2026_inbox/` holds the full dumped supplier folders (~1.5 GB). Files over 12 MB (long ambiences, large weapon beds, etc.) stay there only. Additional inbox drops also land under `assets/sounds/inbox/` before sorting.
- **Curation logs:** `tools/sort_sonniss_curation_log.txt`, `tools/sort_audio_last_run.txt`
- **Skipped for now:** VO / announcer / fake-ad packs; oversized campfire/church/walla/wave beds — kept in staging, not copied into the game library.
- **Playback:** Build 0.0.4b `AudioManager` plays UI/music in 2D and world SFX via `AudioStreamPlayer3D` pools, with looping spatial beds at factory / campfire / wind anchors. Oversized source beds remain in local staging only.

---

## 7. Unlabeled RPG-style SFX — FLAGGED

- **Asset pack name:** Unknown (possibly intended as “RPG Sound Effect Pack”)
- **Original creator:** Unknown
- **Source URL:** Unknown — found as loose `.ogg` files under local `assets/sounds/`
- **License type:** **Unclear — do not assume CC0**
- **Attribution requirements:** Unknown
- **Download date:** Unknown
- **Imported directories:** `assets/audio/sfx/combat/`, `assets/audio/sfx/player/`, `assets/audio/sfx/ui/`
- **Redistribution restrictions:** Treat as **not cleared** for redistribution until provenance is identified
- **Action required:** Manual license identification before shipping a public/commercial build that depends on these files
- **Notes:** See `licenses/unlabeled_rpg_sfx/LICENSE_NOTES.txt`

Files in this set (filenames preserved):

- `punch.ogg`, `hurt.ogg`, `explosion.ogg`, `explosion1.ogg`, `baseballbat.ogg`, `bat.ogg`, `bee.ogg`
- `steps.ogg`, `grass.ogg`, `door.ogg`
- `item.ogg`, `cancel.ogg`

---

## Missing / Skipped Packs

| Pack | Reason |
|------|--------|
| **The World Fell Silent** | Not found in local Downloads or project staging |
| **Sonniss GDC 2026 (full set)** | Parts beyond `…Bundle1of5.zip` not required; full archive deliberately kept **outside** the repository. Only a small curated subset was imported |
| **Industrial Machinery / Factory full archives** | Source ZIPs / full format trees kept outside git; curated game-ready selection imported only |
| **Named RPG Sound Effect Pack** | No labeled archive found; only unlabeled loose OGGs (flagged above) |

---

## Machine-Readable Manifest

See `assets/audio/audio_manifest.json` for per-file identifiers, paths, categories, source packs, intended use, looping hints, and `status: not_implemented`.

Playback systems (AudioManager, spatial emitters, music transitions, etc.) are deferred to Build **0.0.3b**.
