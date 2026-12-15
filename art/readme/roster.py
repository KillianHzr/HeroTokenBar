#!/usr/bin/env python3
"""Every hero of the game on one picture, faction by faction, the rarest first: assets/readme/roster.webp.

    python3 art/readme/roster.py
"""
from __future__ import annotations
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
UNITS = ROOT / "Sources/HeroTokenBar/Resources/Units/u"
ORDER = ["sunguard", "mistblades", "dunes", "abyss", "primal", "frostborn", "clockwork", "stone", "conclave", "pack", "free", "wanderers", "outer"]
RARITY = {"mythic": 5, "legendary": 4, "epic": 3, "rare": 2, "uncommon": 1, "common": 0}
CELL, COLS = 52, 33


def still(unit: str) -> Image.Image | None:
    layout = json.loads((UNITS / f"{unit}.json").read_text())
    sheet = Image.open(UNITS / f"{unit}.png").convert("RGBA")
    x, y, w, h, ox, oy = layout["poses"]["stand"][0]
    frame = Image.new("RGBA", (layout["width"], layout["height"]))
    frame.paste(sheet.crop((x, y, x + w, y + h)), (ox, oy))
    box = frame.getbbox()
    return frame.crop(box) if box else None


def main() -> None:
    roster = json.loads((ROOT / "Sources/HeroRules/Data/roster.json").read_text())
    roster.sort(key=lambda h: (ORDER.index(h["faction"]), -RARITY[h["rarity"]], h["id"]))
    rows = (len(roster) + COLS - 1) // COLS
    picture = Image.new("RGBA", (COLS * CELL, rows * CELL), (13, 15, 23, 255))
    for i, hero in enumerate(roster):
        face = still(hero["id"])
        if face is None:
            continue
        scale = min((CELL - 4) / face.width, (CELL - 4) / face.height, 1.0)
        face = face.resize((max(1, int(face.width * scale)), max(1, int(face.height * scale))), Image.NEAREST)
        x, y = (i % COLS) * CELL + (CELL - face.width) // 2, (i // COLS) * CELL + CELL - face.height - 2
        picture.alpha_composite(face, (x, y))
    target = ROOT / "assets/readme/roster.webp"
    picture.convert("RGB").save(target, quality=86, method=6)
    print(len(roster), "heroes,", picture.size, target.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
