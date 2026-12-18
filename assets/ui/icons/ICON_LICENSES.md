# Industrius Nature — UI Icon Licenses

Build **0.0.5a** icon library documentation.

## Summary

| Pack | Creator | License | Public git policy |
|------|---------|---------|-------------------|
| Low Poly Icon Pack | polyperfect | Unity Asset Store EULA (Standard) | **PRIVATE_SOURCE_ONLY** — do not commit pack PNGs |
| Fallback `general/fallback.png` | Industrius Nature | Project-owned | **PUBLIC_OK** |

## 1. Low Poly Icon Pack (polyperfect)

- **Asset pack:** Low Poly Icon Pack  
- **Creator:** polyperfect  
- **Source URL:** https://assetstore.unity.com/packages/2d/gui/icons/low-poly-icon-pack-183824  
- **Publisher page:** https://www.polyperfect.com/low-poly-icon-pack  
- **License:** Unity Asset Store End User License Agreement (Standard / Single Entity)  
  - Canonical terms: https://unity.com/legal/as-terms (Appendix 1 — Asset Store EULA)  
- **Attribution:** Not required by the standard Asset Store EULA for embedded use (credit still appreciated).  
- **Allowed:** Incorporate icons as **embedded components** of a Licensed Product (the game) with substantial original content.  
- **Prohibited (relevant excerpts):** Redistributing the Assets themselves as a library / transferable asset pack; enabling end users to extract/resell Assets; AI/ML training use without consent.  
- **Project policy:**  
  - Keep original dump under `assets/Low Poly Icon Pack/` (**gitignored**).  
  - Curated resized copies under `assets/ui/icons/**` (**gitignored** except fallback).  
  - Ship `icon_manifest.json`, `IconRegistry`, and UI wiring in git.  
  - Run `tools/import_icon_pack.ps1` then `tools/rebuild_icon_manifest.ps1` on each developer machine that has the pack.  
- **Download date:** Present in workspace 2026-12-17 (exact purchase timestamp unknown).  
- **Preserved docs:** Pack includes `README_LowPolyIconPack.pdf` locally (not redistributed via git).

> Royalty-free / commercial game use ≠ permission to publish the raw icon library on a public GitHub repository.

## 2. Fallback icon

- **File:** `assets/ui/icons/general/fallback.png`  
- **Creator:** Industrius Nature (generated for missing bindings)  
- **License:** Project-owned; free to redistribute with the repository  
- **Use:** Default when `icon_id` is missing or the texture file is absent locally  

## Machine-readable index

See `icon_manifest.json` for per-icon ids, categories, paths, and `status` (`implemented` vs `library`).
