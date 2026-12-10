#!/usr/bin/env python3
"""Copy only the approved general-purpose OpenMoji groups into the APK."""
import json
import shutil
from pathlib import Path

source_root = Path("/tmp/openmoji")
source_catalogue = source_root / "data/openmoji.json"
source_images = source_root / "color/72x72"
target_root = Path("assets/ours_stickers")
target_images = target_root / "openmoji"
target_images.mkdir(parents=True, exist_ok=True)

allowed_groups = {
    "smileys-emotion",
    "people-body",
    "animals-nature",
    "travel-places",
    "activities",
    "symbols",
    "flags",
}
catalogue = json.loads(source_catalogue.read_text(encoding="utf-8"))
filtered = []
for item in catalogue:
    if item.get("group") not in allowed_groups:
        continue
    hexcode = str(item.get("hexcode", "")).strip()
    if not hexcode:
        continue
    image = source_images / f"{hexcode}.png"
    if not image.is_file():
        continue
    shutil.copy2(image, target_images / image.name)
    filtered.append(item)

if not filtered:
    raise SystemExit("No approved OpenMoji assets were copied")
(target_root / "openmoji.json").write_text(
    json.dumps(filtered, ensure_ascii=False, separators=(",", ":")),
    encoding="utf-8",
)
print(f"Bundled {len(filtered)} OpenMoji entries from {len(allowed_groups)} general-purpose categories.")
