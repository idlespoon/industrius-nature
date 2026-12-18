# Industrius Nature — Audio License Register

**Status:** Reconciled for build **0.0.4c** (2026-12-17).  
This register indexes source collections, licensing references, and **public redistribution policy**. It is **not** a substitute for original license texts.

Canonical references:
- CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/legalcode
- Sonniss GDC bundle: https://sonniss.com/gdc-bundle-license/ (version in effect on download date governs; packaged PDF retained under `licenses/sonniss_gdc2026/`)
- VD Sounds: original `LICENSE.txt` under `licenses/industrial_machinery/`

Per-file evidence: `docs/audio_audit/AUDIO_INVENTORY.csv` (sha256, path, class).

## Source register

| source_pack_key | Collection | Creator | Source | License | Public repo policy | Evidence |
|---|---|---|---|---|---|---|
| kenney_ui | Kenney UI Audio | Kenney Vleugels | https://kenney.nl/assets/ui-audio | CC0-1.0 | **PUBLIC_OK** | `licenses/kenney_ui_audio/License.txt` |
| fantozzi | Fantozzi's Footsteps | Fantozzi / qubodup | https://opengameart.org/content/fantozzis-footsteps-grasssand-stone | CC0-1.0 | **PUBLIC_OK** | `licenses/fantozzi_footsteps/LICENSE_NOTES.txt` |
| delta12 | RPG Sound Effect Pack | Delta12 Studio | https://opengameart.org/content/rpg-sound-effect-pack | CC0-1.0 | **PUBLIC_OK** | `licenses/delta12_rpg_sfx/LICENSE_NOTES.txt` (filename+size match) |
| riclmbr | Factory & Automation SFX | Pack author (CC0 in LICENSE.txt) / Riclmbr itch listing | https://riclmbr.itch.io/factory-automation-sfx-pack-100-sounds-machines-conveyors-robots-assembly-mal | CC0-1.0 | **PUBLIC_OK** | `licenses/factory_automation/LICENSE.txt` |
| mintodog | Post-Apocalyptic Morning, Afternoon and Night | MintoDog | https://opengameart.org/content/post-apocalyptic-morning-afternoon-and-night | CC0-1.0 | **PUBLIC_OK** | `licenses/post_apocalyptic_daycycle/LICENSE_NOTES.txt` |
| tsorthan | The World Fell Silent | Tsorthan Grove | https://opengameart.org/content/the-world-fell-silent | CC0-1.0 | PUBLIC_OK *if present* | **Not present locally** |
| sonniss2026 | Sonniss GDC 2026 Game Audio Bundle | Sonniss Ltd + suppliers | https://sonniss.com/gdc-bundle-license/ | Custom GDC EULA (RF) | **PRIVATE_SOURCE_ONLY** | `licenses/sonniss_gdc2026/` + URL |
| vdsounds | Industrial Machinery SFX | VD Sounds | https://vdsounds.itch.io/industrial-machinery-sfx | Custom royalty-free | **PRIVATE_SOURCE_ONLY** | `licenses/industrial_machinery/LICENSE.txt` |
| quarantine | Unverified / unlabeled | Unknown | — | UNVERIFIED | **QUARANTINE** | Manual review required |

## Publishing gates

1. **Public git tree (`assets/audio/`)**: only **PUBLIC_OK** (verified CC0 or explicit source-redistribution permission).
2. **Private library (`assets/audio_private/`)**: gitignored; Sonniss + VD Sounds curated copies for local/full builds.
3. **Quarantine (`assets/audio_quarantine/`)**: gitignored; unverified provenance — do not wire into shipping builds.
4. **Finished game distributions**: review each proprietary license for embedding rules. A raw `res://assets/audio*` source tree is not the same as a finished binary.
5. License **metadata** may be public when audio binaries are private.
6. Do **not** send Sonniss audio to AI training/enhancement services.
7. Unknown provenance ⇒ quarantine; never silently relabel as CC0.

## Layout after 0.0.4c

| Path | Git | Contents |
|------|-----|----------|
| `assets/audio/` | tracked | PUBLIC_OK gameplay library + public license docs + `audio_manifest.json` |
| `assets/audio_private/` | **ignored** | PRIVATE_SOURCE_ONLY binaries + `audio_manifest_private.json` |
| `assets/audio_quarantine/` | **ignored** | QUARANTINE binaries + `audio_manifest_quarantine.json` |
| `assets/sounds/`, `assets/music/` | ignored | Staging dumps / full packs |

`AudioManager` loads the public manifest always, and merges the private manifest when present. Event bindings default to PUBLIC_OK; a private overlay restores Sonniss/VD beds when the private library exists.
