"""Turns tools/AppIcon-render.png into the asset catalog's app icon, without an alpha channel
(App Store Connect rejects icons with transparency)."""
import json, pathlib
from PIL import Image

root = pathlib.Path(__file__).resolve().parent.parent
icon_set = root / "TidalTycoon/Assets.xcassets/AppIcon.appiconset"
icon_set.mkdir(parents=True, exist_ok=True)
Image.open(root / "tools/AppIcon-render.png").convert("RGB").resize((1024, 1024)).save(icon_set / "AppIcon.png", optimize=True)
(icon_set / "Contents.json").write_text(json.dumps({
    "images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
    "info": {"author": "xcode", "version": 1},
}, indent=2) + "\n")
print("Wrote", icon_set / "AppIcon.png")
