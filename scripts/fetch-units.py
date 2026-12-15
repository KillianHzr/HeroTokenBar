#!/usr/bin/env python3
"""Fills Sources/HeroTokenBar/Resources/Units and Scenes from art/units.json: heroes, creatures and effects, the icons of
skills, and the painted places behind them.

Whoever moves gets one picture with all its frames, trimmed, and a small file that says where they are. The art comes from
a game whose makers put it in the public domain (CC0). To change a face, change its line in art/units.json and run again.

    scripts/fetch-units.py               download what is missing
    scripts/fetch-units.py --all         make everything again
    scripts/fetch-units.py --from DIR    read a local checkout of the resources folder instead

Needs Pillow.
"""
import argparse
import json
import plistlib
import re
import sys
import urllib.request
from io import BytesIO
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Sources/HeroTokenBar/Resources/Units"
SCENES = ROOT / "Sources/HeroTokenBar/Resources/Scenes"
# The game's poses, and the library's names for them, best first.
POSES = {"stand": ["breathing", "breath", "idle"], "idle": ["idle"], "run": ["run", "breathing", "idle"], "attack": ["attack"], "hit": ["hit"], "death": ["death"]}
WIDTH = 1024


def numbers(text: str) -> list[float]:
    return [float(n) for n in re.findall(r"-?[\d.]+", text)]


def frames(sheet: Image.Image, plist: dict, only: str = "") -> dict[str, list[Image.Image]]:
    found: dict[str, dict[int, Image.Image]] = {}
    for name, entry in plist["frames"].items():
        match = re.match(r".+_([a-zA-Z]+)_(\d+)\.png$", name) if not only else re.match(r"(.*?)(\d+)\.png$", name)
        if not match:
            continue
        x, y, w, h = (int(n) for n in numbers(entry["frame"]))
        if entry.get("rotated"):
            piece = sheet.crop((x, y, x + h, y + w)).transpose(Image.ROTATE_90)
        else:
            piece = sheet.crop((x, y, x + w, y + h))
        dx, dy = numbers(entry.get("offset", "{0,0}"))
        width, height = (int(n) for n in numbers(entry["sourceSize"]))
        whole = Image.new("RGBA", (width, height))
        whole.paste(piece, (int((width - piece.width) / 2 + dx), int((height - piece.height) / 2 - dy)))
        found.setdefault(only or match.group(1).lower(), {})[int(match.group(2))] = whole
    return {pose: [some[k] for k in sorted(some)] for pose, some in found.items()}


def blow(attack: list[Image.Image], stand: Image.Image) -> int:
    """The frame where the blow lands: the one that reaches the furthest forward, or the largest."""
    front = (stand.getbbox() or (0, 0, 0, 0))[2]
    best, index = -1.0, len(attack) // 2
    for i, frame in enumerate(attack):
        box = frame.getbbox()
        if not box:
            continue
        reach = (box[2] - front) * 3 + (box[2] - box[0]) * (box[3] - box[1]) / 200
        if reach > best:
            best, index = reach, i
    return index


def pack(poses: dict[str, list[Image.Image]]) -> tuple[Image.Image, dict]:
    places: dict[bytes, list[int]] = {}
    rows, layout, x, y, tall = [], {}, 0, 0, 0
    for pose, some in poses.items():
        layout[pose] = []
        for frame in some:
            box = frame.getbbox() or (0, 0, 1, 1)
            piece = frame.crop(box)
            key = piece.tobytes() + bytes(str(piece.size), "ascii")
            if key not in places:
                if x + piece.width > WIDTH:
                    x, y, tall = 0, y + tall + 1, 0
                places[key] = [x, y, piece.width, piece.height]
                rows.append((piece, x, y))
                x += piece.width + 1
                tall = max(tall, piece.height)
            layout[pose].append(places[key] + [box[0], box[1]])
    sheet = Image.new("RGBA", (max(p.width + a for p, a, _ in rows), y + tall))
    for piece, a, b in rows:
        sheet.paste(piece, (a, b))
    return sheet, layout


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--from", dest="local", type=Path)
    args = parser.parse_args()
    manifest = json.loads((ROOT / "art/units.json").read_text())

    def read(name: str) -> bytes:
        if args.local:
            return (args.local / name).read_bytes()
        with urllib.request.urlopen(manifest["source"] + name, timeout=30) as answer:
            return answer.read()

    def drawn(path: str, only: str = "") -> dict[str, list[Image.Image]]:
        return frames(Image.open(BytesIO(read(f"{path}.png"))).convert("RGBA"), plistlib.loads(read(f"{path}.plist")), only)

    def keep(key: str, poses: dict[str, list[Image.Image]], **more) -> None:
        sheet, layout = pack(poses)
        target = OUT / f"{key}.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        sheet.save(target, optimize=True)
        width, height = next(iter(poses.values()))[0].size
        target.with_suffix(".json").write_text(json.dumps({"width": width, "height": height, **more, "poses": layout}, separators=(",", ":")))

    done, names = 0, set()
    # Every unit of the pack becomes a hero (art/pack-inventory.json), but for the characters of other brands.
    inventory = json.loads((ROOT / "art/pack-inventory.json").read_text())
    excluded = set(manifest.get("excluded", []))
    for unit in inventory:
        name = unit["unit"]
        if name in excluded or not unit.get("has_idle"):
            continue
        key = f"u/{name}"
        names.add(key)
        if args.all or not (OUT / f"{key}.json").exists():
            found = drawn(f"units/{name}")
            still = next(found[n] for n in ("breathing", "idle") if found.get(n))
            poses = {pose: next((found[n] for n in some if found.get(n)), still) for pose, some in POSES.items()}
            keep(key, poses, blow=blow(poses["attack"], poses["stand"][0]))
            done += 1
            if done % 50 == 0:
                print(done, "made", flush=True)
    for key, unit in manifest["units"].items():
        names.add(key)
        if args.all or not (OUT / f"{key}.json").exists():
            found = drawn(f"units/{unit}")
            poses = {pose: next(found[name] for name in some if found.get(name)) for pose, some in POSES.items()}
            keep(key, poses, blow=blow(poses["attack"], poses["stand"][0]))
            done += 1
    for key, effect in manifest["effects"].items():
        names.add(f"fx/{key}")
        if args.all or not (OUT / f"fx/{key}.json").exists():
            keep(f"fx/{key}", {"play": drawn(f"fx/{effect}", "play")["play"]}, blow=0)
            done += 1
    for key, icon in manifest["skills"].items():
        names.add(f"skill/{key}")
        target = OUT / f"skill/{key}.png"
        if args.all or not target.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            picture = drawn(f"icons/{icon}", "icon")["icon"][0]
            picture.crop(picture.getbbox()).save(target, optimize=True)
            done += 1
    for key, (path, left, width, height) in manifest["scenes"].items():
        target = SCENES / f"{key}.jpg"
        if args.all or not target.exists():
            picture = Image.open(BytesIO(read(path))).convert("RGB")
            scale = max(width / picture.width, height / picture.height)
            picture = picture.resize((round(picture.width * scale), round(picture.height * scale)), Image.LANCZOS)
            x, y = round((picture.width - width) * left), (picture.height - height) // 3
            target.parent.mkdir(parents=True, exist_ok=True)
            picture.crop((x, y, x + width, y + height)).save(target, quality=84, optimize=True, progressive=True)
            done += 1
    # What the manifest no longer names is an orphan.
    for old in [*OUT.rglob("*.png"), *OUT.rglob("*.json")]:
        if str(old.relative_to(OUT).with_suffix("")) not in names:
            old.unlink()
    for old in SCENES.rglob("*.jpg"):
        if str(old.relative_to(SCENES).with_suffix("")) not in manifest["scenes"]:
            old.unlink()
    print(f"{done} pictures made, {len(names) + len(manifest['scenes'])} in all")
    return 0


if __name__ == "__main__":
    sys.exit(main())
