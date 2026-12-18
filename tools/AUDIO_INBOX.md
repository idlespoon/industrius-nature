# Audio inbox workflow (local staging)

New downloads stay **outside Git** under `assets/sounds/` and `assets/music/` (see `.gitignore`). Only curated files in `assets/audio/` are committed.

## Where to drop new files

1. **Sound effects / mixed packs:** `assets/sounds/inbox/` (subfolders OK)
2. **Music tracks:** `assets/music/inbox/`
3. **Sonniss / large supplier dumps:** `assets/sounds/sonniss_gdc2026_inbox/` (or leave packs there after an agent sort)
4. Full source archives (ZIP/7z, complete Kenney/Factory trees) can stay in `assets/sounds/` as reference — do not commit them.

**Do not drop multi-GB pack folders into `assets/audio/`.** That directory is the curated game library only (`sfx/`, `ambience/`, `music/`, `licenses/`).

## Sort into the game library

From the project root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/sort_audio_inbox.ps1
```

Dry run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools/sort_audio_inbox.ps1 -DryRun
```

The script:

- Classifies by filename/path heuristics into `assets/audio/{sfx/*, ambience, music}`
- Skips duplicates (same name + size already in library)
- Moves unrecognized files to `assets/sounds/inbox/_needs_review/`
- Regenerates `assets/audio/audio_manifest.json`
- Writes `tools/sort_audio_last_run.txt`

After sorting, run Godot import (or open the editor) so `.import` sidecars update:

```powershell
& "$env:LOCALAPPDATA\Godot\4.8\Godot_v4.8-stable_win64.exe" --headless --path . --import
```

Update `assets/audio/AUDIO_LICENSES.md` when adding a **new licensed pack**, not for every single file.