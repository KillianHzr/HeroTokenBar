"""The small things: who stands by each title, the button, the treasure. `bits.py [folder]`: somewhere else, to have a look."""
import glob
import sys

from PIL import Image, ImageDraw

import kit
from kit import *

WIDTH = 1660
# Someone by each chapter's title.
KEEPERS = {"road": ("hero/brannok", "run"), "heroes": ("hero/pip", "stand"), "summon": ("monster/drownedSoul", "stand"), "citadel": ("monster/looseFlame", "stand"), "beasts": ("monster/cheeseRat", "stand"),
           "loot": ("monster/luckyStout", "stand"), "tokens": ("monster/bottleThief", "stand"), "panel": ("monster/maintenanceUnit", "stand"), "build": ("hero/ferrule", "stand"), "credits": ("monster/goodBoy", "stand")}


def keepers():
    for title, (name, pose) in KEEPERS.items():
        frames = [frame(name, pose, i, 2) for i in range(count(name, pose))]
        box = frames[0].getbbox()
        for image in frames:
            b = image.getbbox()
            box = (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        film("by-" + title, (image.crop(box) for image in frames), lossless=True)


def button():
    """The app as the Finder would show it, and where it runs. Quiet: the page above has done the talking."""
    wide, tall = 452, 128
    body = Image.new("RGBA", (wide, tall), (22, 25, 36, 255))
    fade(body, (0, 0, wide, tall), (34, 38, 54), 1.0, 0.0)
    line = Image.new("RGBA", body.size)
    ImageDraw.Draw(line).rounded_rectangle((1, 1, wide - 2, tall - 2), 26, outline=(255, 255, 255, 46), width=2)
    body.alpha_composite(line)
    icon = Image.open(os.path.join(ROOT, "assets/AppIcon.png")).convert("RGBA")
    icon = icon.crop(icon.getbbox()).resize((88, 88), Image.LANCZOS)
    body.alpha_composite(icon, (20, 20))
    write(body, "Download", (130, 19), "semi", 46, BONE, shadow=0)
    write(body, "macOS 14+, Apple silicon and Intel", (131, 74), "medium", 25, ASH, shadow=0)
    picture("download.png", rounded(body, 26))


def loot():
    """Unique finds, each on the light of its rank."""
    columns, cell, gap = 14, 106, 12
    paths = sorted(glob.glob(os.path.join(RES, "Art/unique/*.png")))[: columns * 2]
    left = (WIDTH - columns * cell - (columns - 1) * gap) // 2
    canvas = Image.new("RGBA", (WIDTH, cell * 2 + gap * 3), (0, 0, 0, 0))
    for i, path in enumerate(paths):
        low, high = [((194, 122, 30), (59, 36, 16)), ((106, 63, 184), (35, 23, 68)), ((194, 38, 79), (53, 16, 47)), ((42, 99, 176), (20, 35, 63))][(i * 7 + i // columns) % 4]
        tile = Image.new("RGBA", (cell, cell), high + (255,))
        fade(tile, (0, 0, cell, cell), low, 0.0, 1.0)
        item = Image.open(path).convert("RGBA")
        scale = 3 if item.width <= 32 else 2
        item = item.resize((item.width * scale, item.height * scale), Image.NEAREST)
        lay(tile, item, (cell - item.width) / 2, (cell - item.height) / 2)
        ImageDraw.Draw(tile).rounded_rectangle((1, 1, cell - 2, cell - 2), 20, outline=tuple(min(255, c + 60) for c in low) + (150,), width=2)
        canvas.alpha_composite(rounded(tile, 20), (left + i % columns * (cell + gap), gap + i // columns * (cell + gap)))
    picture("loot.webp", canvas, 90)


if __name__ == "__main__":
    if len(sys.argv) > 1:
        kit.OUT = sys.argv[1]
    keepers()
    button()
    loot()
