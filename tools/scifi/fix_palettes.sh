#!/bin/bash
# The space kit is coloured from 32-pixel palettes. Compressing or shrinking those mixes neighbouring
# colours, which turns white houses pink. Run this once per copy of the assets, then import:
#   bash tools/scifi/fix_palettes.sh && godot --headless --path . --import
cd "$(dirname "$0")/../.." || exit 1
find assets/scifi_runtime -name '*_Atlas.png.import' -exec sed -i 's/compress\/mode=2/compress\/mode=0/; s/mipmaps\/generate=true/mipmaps\/generate=false/; s/detect_3d\/compress_to=1/detect_3d\/compress_to=0/' {} +
grep -L 'compress/mode=0' $(find assets/scifi_runtime -name '*_Atlas.png.import') | wc -l
