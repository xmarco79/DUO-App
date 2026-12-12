#!/usr/bin/env python3
"""Bundle openly licensed mssgs animated sticker packs as compact animated WebP assets."""
from __future__ import annotations

import io
import json
import re
import zipfile
from pathlib import Path

from PIL import Image

PACKS = {
    "little-moods": "Little Moods",
    "party-time": "Party Time",
    "snack-break": "Snack Break",
    "cozy-days": "Cozy Days",
    "work-and-play": "Work & Play",
    "garden-friends": "Garden Friends",
    "tiny-adventures": "Tiny Adventures",
    "daily-life": "Daily Life",
    "play-and-move": "Play & Move",
    "seasonal-joy": "Seasonal Joy",
    "little-bear-playtime": "Little Bear Playtime",
    "bright-eyes": "Bright Eyes",
    "tiny-drama": "Tiny Drama",
    "streaks": "Streaks",
    "trending-picks": "Trending Picks",
    "chat-reactions": "Chat Reactions",
    "chat-signs": "Chat Signs",
}

ROOT = Path("assets/ours_stickers/animated")
ROOT.mkdir(parents=True, exist_ok=True)
records: list[dict[str, str]] = []
seen: set[str] = set()

for pack, pack_title in PACKS.items():
    archive = Path("/tmp/ours-sticker-zips") / f"{pack}.zip"
    if not archive.is_file():
        print(f"Skipping unavailable sticker pack: {pack}")
        continue
    with zipfile.ZipFile(archive) as zf:
        members = [name for name in zf.namelist() if name.lower().endswith(".apng") and not name.startswith("__MACOSX/")][:6]
        if not members:
            raise SystemExit(f"No APNG files found in {archive}")
        for member in members:
            raw_name = Path(member).name
            stem = Path(raw_name).stem.lower()
            stem = re.sub(r"^sticker-", "", stem)
            stem = re.sub(r"-v[0-9]+$", "", stem)
            if not stem:
                continue
            sticker_id = re.sub(r"[^a-z0-9-]+", "-", f"{pack}-{stem}").strip("-")
            if sticker_id in seen:
                continue
            seen.add(sticker_id)
            try:
                source = Image.open(io.BytesIO(zf.read(member)))
                frames: list[Image.Image] = []
                durations: list[int] = []
                for frame_index in range(min(getattr(source, "n_frames", 1), 14)):
                    source.seek(frame_index)
                    frame = source.convert("RGBA")
                    frame.thumbnail((144, 144), Image.Resampling.LANCZOS)
                    # Preserve transparent pixels instead of letting GIF's default
                    # palette turn them into opaque black.
                    canvas = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
                    canvas.alpha_composite(
                        frame,
                        ((160 - frame.width) // 2, (160 - frame.height) // 2),
                    )
                    alpha = canvas.getchannel("A")
                    rgb = canvas.convert("RGB")
                    palette_frame = rgb.quantize(
                        colors=255, method=Image.Quantize.MEDIANCUT,
                        dither=Image.Dither.FLOYDSTEINBERG,
                    )
                    palette_frame.paste(255, mask=alpha.point(lambda value: 255 if value < 128 else 0))
                    palette = palette_frame.getpalette() or []
                    palette.extend([0] * (768 - len(palette)))
                    palette[255 * 3:255 * 3 + 3] = [0, 0, 0]
                    palette_frame.putpalette(palette)
                    palette_frame.info["transparency"] = 255
                    frames.append(palette_frame)
                    durations.append(max(50, int(source.info.get("duration", 100))))
                if not frames:
                    continue
                target = ROOT / f"{sticker_id}.gif"
                frames[0].save(
                    target,
                    format="GIF",
                    save_all=True,
                    append_images=frames[1:],
                    duration=durations,
                    loop=0,
                    disposal=2,
                    optimize=False,
                    transparency=255,
                )
                with Image.open(target) as verification:
                    actual_frames = getattr(verification, "n_frames", 1)
                    if actual_frames != len(frames):
                        raise ValueError(
                            f"Animated WebP frame count mismatch for {member}: "
                            f"{actual_frames} != {len(frames)}"
                        )
                title = re.sub(r"[-_]+", " ", stem).strip().title()
                records.append({
                    "id": sticker_id,
                    "name": title,
                    "pack": pack,
                    "pack_name": pack_title,
                    "asset": f"assets/ours_stickers/animated/{sticker_id}.gif",
                })
            except Exception as exc:
                raise SystemExit(f"Could not convert {member} from {pack}: {exc}") from exc

if not records:
    raise SystemExit("No animated stickers were bundled")
(ROOT / "manifest.json").write_text(
    json.dumps({"provider": "mssgs-stickers.com", "credit": "Stickers by mssgs-stickers.com", "stickers": records}, ensure_ascii=False, separators=(",", ":")),
    encoding="utf-8",
)
total_bytes = sum((ROOT / f"{row['id']}.gif").stat().st_size for row in records)
print(f"Bundled {len(records)} animated stickers from {len(PACKS)} licensed packs; optimized GIF total: {total_bytes / 1024 / 1024:.1f} MiB")
