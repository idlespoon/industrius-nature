# Audio Licensing Compliance Audit Report — 0.0.4c

**Date:** 2026-12-17  
**HEAD checkpoint before work:** `bcebc20` (tag `audit-0.0.4c-checkpoint-20261217`)  
**Engine:** Godot 4.8 · Repo: idlespoon/industrius-nature

## Counts (final on-disk classification)

| Metric | Count |
|--------|------:|
| Total audio files audited | 444 |
| Verified CC0 (PUBLIC_OK) | 178 |
| Custom royalty-free (Sonniss + VD) | 236 |
| Requiring manual review (QUARANTINE) | 30 |
| Safe for public repository distribution | 178 |
| Requiring private storage | 236 |

Source: `AUDIT_SUMMARY.json` / `AUDIO_INVENTORY.csv`.

## Verified PUBLIC_OK collections

- Kenney UI Audio (51) — packaged `License.txt` CC0  
- Fantozzi's Footsteps (12) — OGA CC0 notes  
- Delta12 RPG Sound Effect Pack (12) — previously “unlabeled”; matched OGA/Freesound filenames + sizes → CC0  
- Factory & Automation SFX (100) — packaged CC0 `LICENSE.txt`  
- Post-Apocalyptic daycycle music (3) — OGA CC0 notes  

## Restricted (PRIVATE_SOURCE_ONLY)

- Sonniss GDC 2026 curated subset (~206) — moved to `assets/audio_private/`  
- VD Sounds Industrial Machinery (~30) — moved to `assets/audio_private/`  

## Quarantine

- 30 files without reliable provenance (inbox leftovers / ambiguous commercial naming) under `assets/audio_quarantine/`

## Missing license / source packages

- Full Sonniss download-date EULA version not recorded in purchase metadata (packaged PDF + current URL retained; version-on-download governs)  
- “The World Fell Silent” never found locally  
- Staging archives remain outside git (`assets/sounds/`, `assets/music/`)

## Potential public redistribution / history issues

- Builds **0.0.3a** (`21156fb`) and **0.0.4b** (`bcebc20`) already published restricted audio under `assets/audio/` on GitHub.  
- **0.0.4c removes them from HEAD** and gitignores private/quarantine paths.  
- **Removing from HEAD does not erase git history.** Remediation (filter-repo / BFG / repo recreate) requires **explicit approval** — not performed.  
- Affected historical paths: curated Sonniss/VD/unverified files under `assets/audio/sfx/**`, `assets/audio/ambience/**` in those commits.

## Runtime / reference updates

- `game/audio_manager.gd`: PUBLIC_OK event bindings; optional private overlay when `assets/audio_private` present  
- Fire/wind spatial beds spawn only when private assets resolve; otherwise skipped  
- Manifest rebuilt for public tree only  

## Broken or missing audio references

- No PUBLIC_OK fire/wind beds — documented; private overlay restores when available  
- Vehicle horn / industrial hit remapped to Factory CC0 (`ind_factory_alarm`, `ind_hammer_on_metal`)  

## Corrective actions recommended

1. Commit 0.0.4c (this milestone) excluding private/quarantine binaries  
2. Decide on **history purge** for already-published restricted audio  
3. Manually review 30 quarantine files or delete  
4. Record Sonniss download date → exact EULA version for legal file  
5. Optional: CI check that `git ls-files assets/audio` contains only PUBLIC_OK paths  

**Compliance claim:** Public HEAD after 0.0.4c is organized for verified redistribution of tracked audio. **Historical commits still contain restricted files until a history remediation is approved.** Quarantine remains unresolved.
