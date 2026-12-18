# Industrius Nature — Audio Asset Licenses

Build **0.0.4c** — public redistribution policy enforced.  
This document covers assets under tracked `assets/audio/` (**PUBLIC_OK** only).

Restricted packs (Sonniss GDC, VD Sounds) and unverified files live in **gitignored**  
`assets/audio_private/` and `assets/audio_quarantine/`. See:

- `AUDIO_LICENSE_REGISTER.md` — collection register + publishing gates  
- `docs/audio_audit/` — per-file inventory (sha256), move log, audit summary  

> Do not assume royalty-free means CC0. Custom licenses are **not** cleared for public source redistribution.

---

## Public library summary (git-tracked)

| Pack | Location | License | Status |
|------|----------|---------|--------|
| Kenney UI Audio | `sfx/ui/` | CC0 1.0 | Cleared — PUBLIC_OK |
| Fantozzi's Footsteps | `sfx/player/` | CC0 1.0 | Cleared — PUBLIC_OK |
| RPG Sound Effect Pack (Delta12 Studio) | `sfx/combat/`, `sfx/player/`, `sfx/ui/` | CC0 1.0 | Cleared — PUBLIC_OK (reclassified from unlabeled after OGA match) |
| Factory & Automation SFX | `sfx/industrial/` | CC0 1.0 | Cleared — PUBLIC_OK |
| Post-Apocalyptic Morning, Afternoon and Night | `music/` | CC0 1.0 | Cleared — PUBLIC_OK |

Original license artifacts for these packs: `assets/audio/licenses/`.

---

## Private / quarantine (not in public git)

| Pack | Local path | License | Repo policy |
|------|------------|---------|-------------|
| Sonniss GDC 2026 (curated) | `assets/audio_private/` | Sonniss GDC Bundle EULA | PRIVATE_SOURCE_ONLY |
| Industrial Machinery SFX (VD Sounds) | `assets/audio_private/` | Custom royalty-free | PRIVATE_SOURCE_ONLY |
| Unverified inbox leftovers | `assets/audio_quarantine/` | UNVERIFIED | QUARANTINE |

Evidence docs remain public under `licenses/sonniss_gdc2026/` and `licenses/industrial_machinery/` (license text / notes, not the restricted audio binaries).

**Sonniss:** https://sonniss.com/gdc-bundle-license/ — game use OK; do not redistribute as a raw asset pack; no AI training.  
**VD Sounds:** finished-game use OK; no standalone sound-library redistribution.

---

## Missing packs

| Pack | Reason |
|------|--------|
| The World Fell Silent | Not found locally |
| Full Sonniss / Factory / VD archives | Staging only (`assets/sounds/`, gitignored) |

---

## Runtime

`AudioManager` loads `assets/audio/audio_manifest.json` (PUBLIC_OK).  
If `assets/audio_private/audio_manifest_private.json` exists locally, it merges and prefers private overlays for selected events (melee, beds, etc.).

Machine-readable index: `audio_manifest.json` (public) + private/quarantine sidecars (local only).
