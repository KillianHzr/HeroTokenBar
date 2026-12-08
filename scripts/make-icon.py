#!/usr/bin/env python3
"""Draws the app icon from the game's own pictures: a hero of fire before a painted sky. Needs Pillow and iconutil."""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RESOURCES = ROOT / "Sources/HeroTokenBar/Resources"
HERO, SCENE = "hero/solenne", "origin/road"
SIZE = 1024


def standing(name: str) -> Image.Image:
    """The first frame of someone standing."""
    sheet = Image.open(RESOURCES / f"Units/{name}.png").convert("RGBA")
    x, y, w, h, _, _ = json.loads((RESOURCES / f"Units/{name}.json").read_text())["poses"]["stand"][0]
    return sheet.crop((x, y, x + w, y + h))


def icon() -> Image.Image:
    scene = Image.open(RESOURCES / f"Scenes/{SCENE}.jpg").convert("RGBA")
    side = min(scene.size)
    left = (scene.width - side) // 2
    body = Image.new("RGBA", (SIZE, SIZE))
    body.paste(scene.crop((left, 0, left + side, side)).resize((824, 824), Image.LANCZOS), (100, 100))
    # Dark at the feet, light behind the hero.
    shade = Image.new("L", (1, SIZE))
    for y in range(SIZE):
        shade.putpixel((0, y), int(190 * max(0.0, (y - 480) / 544)))
    body = Image.composite(Image.new("RGBA", (SIZE, SIZE), (10, 8, 18, 255)), body, shade.resize((SIZE, SIZE)))
    glow = Image.new("RGBA", (SIZE, SIZE))
    ImageDraw.Draw(glow).ellipse((232, 232, 792, 792), fill=(255, 196, 110, 170))
    body = Image.alpha_composite(body, glow.filter(ImageFilter.GaussianBlur(90)))
    hero = standing(HERO)
    times = min(680 // hero.width, 690 // hero.height)
    hero = hero.resize((hero.width * times, hero.height * times), Image.NEAREST)
    place = (512 - hero.width // 2, 856 - hero.height)
    shadow = Image.new("RGBA", (SIZE, SIZE))
    shadow.paste((10, 6, 16, 200), (place[0] + 10, place[1] + 14), hero.getchannel("A"))
    body = Image.alpha_composite(body, shadow.filter(ImageFilter.GaussianBlur(14)))
    body.alpha_composite(hero, place)
    # The macOS shape: 824 points of 1024, rounded.
    mask = Image.new("L", (SIZE, SIZE))
    ImageDraw.Draw(mask).rounded_rectangle((100, 100, 923, 923), radius=186, fill=255)
    out = Image.new("RGBA", (SIZE, SIZE))
    out.paste(body, (0, 0), mask)
    return out


def main() -> None:
    image = icon()
    target = ROOT / "assets"
    target.mkdir(exist_ok=True)
    image.save(target / "AppIcon.png")
    with tempfile.TemporaryDirectory() as folder:
        iconset = Path(folder) / "AppIcon.iconset"
        iconset.mkdir()
        for points in (16, 32, 128, 256, 512):
            for scale in (1, 2):
                name = f"icon_{points}x{points}{'@2x' if scale == 2 else ''}.png"
                image.resize((points * scale, points * scale), Image.LANCZOS).save(iconset / name)
        subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(target / "AppIcon.icns")], check=True)
    print(target / "AppIcon.icns")


if __name__ == "__main__":
    main()
