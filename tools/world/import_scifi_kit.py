"""Points every material of the sci-fi kit at the shared ones in world/materials/facility.

Run once after new .gltf files are added to art/world/scifi and imported by Godot, then import again.
It edits only the .import files.
"""
import json
import pathlib
import re

KIT = pathlib.Path(__file__).resolve().parents[2] / "art/world/scifi"
# Kit material names that share one of ours.
SAME = {"MI_Trim_03_Cables_Blue": "MI_Trim_03_Cables", "M_LightFade_Red": "M_Light_Red"}

for path in sorted(KIT.glob("*.gltf")):
    names = [m["name"] for m in json.loads(path.read_text()).get("materials", []) if m["name"] != "Collision"]
    chosen = {
        name: {"use_external/enabled": True, "use_external/path": f"res://world/materials/facility/{SAME.get(name, name)}.tres"}
        for name in names
    }
    settings = pathlib.Path(f"{path}.import")
    text = settings.read_text()
    block = json.dumps({"materials": chosen}, indent=0)
    text = re.sub(r"_subresources=\{.*?\n(?=\w|$)", lambda _: f"_subresources={block}\n", text, flags=re.S)
    settings.write_text(text)

for path in sorted(KIT.glob("*.png.import")):
    text = path.read_text()
    text = re.sub(r"compress/mode=\d", "compress/mode=2", text)
    text = re.sub(r"mipmaps/generate=\w+", "mipmaps/generate=true", text)
    text = re.sub(r"compress/normal_map=\d", f"compress/normal_map={1 if 'Normal' in path.name else 0}", text)
    text = re.sub(r"detect_3d/compress_to=\d", "detect_3d/compress_to=0", text)
    path.write_text(text)
