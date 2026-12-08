"""What the README's films are made with: the game's own sprites, places, letters and colors, put together in Python."""
import functools
import json
import math
import os
import re
import shutil
import subprocess
import tempfile

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RES = os.path.join(ROOT, "Sources/HeroTokenBar/Resources")
OUT = os.path.join(ROOT, "assets/readme")
# A sprite's frame lasts this long in the game: one picture of a film each.
BEAT = 80
# Fourteen, twelve, seven and twenty-eight all divide it: whoever stands starts again where they stopped.
LOOP = 84
GROUND = 16

PIT, CAVE, BONE, ASH, DUST = (7, 8, 13), (13, 15, 23), (246, 244, 238), (180, 185, 201), (130, 137, 160)
LANTERN, COAL, TIDE, GOLD = (255, 203, 122), (255, 148, 102), (121, 210, 255), (255, 217, 138)
RANK = {"rare": (90, 174, 255), "epic": (185, 138, 255), "legendary": (255, 196, 79), "mythic": (255, 107, 142)}


# ------------------------------------------------------------------ sprites

@functools.lru_cache(None)
def unit(name):
    """Every pose of someone, each frame on their whole canvas."""
    base = os.path.join(RES, "Units", name)
    layout, sheet = json.load(open(base + ".json")), Image.open(base + ".png").convert("RGBA")
    poses = {}
    for pose, places in layout["poses"].items():
        poses[pose] = []
        for x, y, w, h, px, py in places:
            canvas = Image.new("RGBA", (layout["width"], layout["height"]))
            canvas.paste(sheet.crop((x, y, x + w, y + h)), (px, py))
            poses[pose].append(canvas)
    return poses, layout["blow"]


def count(name, pose):
    return len(unit(name)[0][pose])


@functools.lru_cache(4096)
def frame(name, pose, index, scale, flip=False, tint=None, strength=0.0):
    """One frame, in whole pixels. `tint` and `strength`: how much of another color covers it."""
    frames = unit(name)[0][pose]
    image = frames[index % len(frames)]
    if flip:
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    if tint is not None and strength > 0:
        cover = Image.new("RGBA", image.size, tint + (255,))
        cover.putalpha(image.getchannel("A"))
        image = Image.blend(image, cover, strength)
    return image.resize((image.width * scale, image.height * scale), Image.NEAREST)


def put(canvas, name, pose, index, foot, scale, flip=False, shadow=0.45, **looks):
    """Someone with their feet on `foot`."""
    image = frame(name, pose, index, scale, flip, **looks)
    if shadow:
        body = unit(name)[0]["stand"][0].getbbox()
        width = (body[2] - body[0]) * scale * 0.72
        shade(canvas, foot, width, shadow)
    lay(canvas, image, foot[0] - image.width / 2, foot[1] - image.height + GROUND * scale)


def lay(canvas, image, x, y):
    """One picture on the other, wherever it falls."""
    x, y = round(x), round(y)
    if -image.width < x < canvas.width and -image.height < y < canvas.height:
        canvas.alpha_composite(image, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))


@functools.lru_cache(256)
def _shade(width, strength):
    height = max(6, width // 4)
    image = Image.new("L", (width + 24, height + 24))
    ImageDraw.Draw(image).ellipse((12, 12, width + 12, height + 12), fill=round(255 * strength))
    out = Image.new("RGBA", image.size)
    out.putalpha(image.filter(ImageFilter.GaussianBlur(4)))
    return out


def shade(canvas, foot, width, strength):
    image = _shade(round(width), strength)
    lay(canvas, image, foot[0] - image.width / 2, foot[1] - image.height / 2)


# ------------------------------------------------------------------ light

@functools.lru_cache(512)
def glow(radius, color, strength):
    size = radius * 2
    mask = Image.radial_gradient("L").resize((size, size), Image.BILINEAR)
    mask = ImageChops.invert(mask).point(lambda v: max(0, v - 75) / 180 * 255).point(lambda v: (v / 255) ** 2 * 255 * strength)
    return Image.merge("RGB", [mask.point(lambda v, c=c: v * c / 255) for c in color])


def light(canvas, center, radius, color, strength=1.0):
    """Adds light: black adds nothing."""
    radius = max(1, round(radius))
    image = glow(radius, tuple(color), round(strength, 2))
    x, y = round(center[0] - radius), round(center[1] - radius)
    box = (max(0, x), max(0, y), min(canvas.width, x + radius * 2), min(canvas.height, y + radius * 2))
    if box[2] <= box[0] or box[3] <= box[1]:
        return
    under = canvas.crop(box)
    lit = ImageChops.add(under.convert("RGB"), image.crop((box[0] - x, box[1] - y, box[2] - x, box[3] - y)))
    lit.putalpha(under.getchannel("A"))
    canvas.paste(lit, box)


def noise(*seed):
    """Always the same number between 0 and 1 for the same seed."""
    value = math.sin(sum((i + 1) * 127.1 * s for i, s in enumerate(seed)) + 311.7) * 43758.5453
    return value - math.floor(value)


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ places

@functools.lru_cache(None)
def place(name, width, height, focus=(0.5, 0.5)):
    """A painted place that fills this box."""
    image = Image.open(os.path.join(RES, "Scenes", name + ".jpg")).convert("RGB")
    scale = max(width / image.width, height / image.height)
    image = image.resize((math.ceil(image.width * scale), math.ceil(image.height * scale)), Image.LANCZOS)
    x, y = round((image.width - width) * focus[0]), round((image.height - height) * focus[1])
    return image.crop((x, y, x + width, y + height)).convert("RGBA")


def fade(canvas, box, color, top, bottom):
    """A veil of this color, from one opacity to the other going down."""
    x0, y0, x1, y1 = box
    veil = Image.new("RGBA", (x1 - x0, y1 - y0), tuple(color) + (255,))
    ramp = Image.linear_gradient("L").resize(veil.size)
    veil.putalpha(ramp.point(lambda v: round(255 * (top + (bottom - top) * v / 255))))
    canvas.alpha_composite(veil, (x0, y0))


def rounded(image, radius):
    mask = Image.new("L", (image.width * 2, image.height * 2))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * 2, fill=255)
    mask = mask.resize(image.size, Image.LANCZOS)
    out = image.convert("RGBA")
    out.putalpha(ImageChops.multiply(out.getchannel("A"), mask))
    return out


# ------------------------------------------------------------------ letters

FACES = {"title": "Marcellus-Regular", "bold": "BarlowCondensed-Bold", "semi": "BarlowCondensed-SemiBold", "medium": "BarlowCondensed-Medium"}


@functools.lru_cache(None)
def font(face, size):
    return ImageFont.truetype(os.path.join(RES, "Fonts", FACES[face] + ".ttf"), size)


@functools.lru_cache(2048)
def words(text, face, size, color=BONE, low=None, shadow=0.6, spread=6):
    """A line of text on nothing, with its shadow. `low`: the color at the foot of the letters. Returns the picture and the margin."""
    letters, margin = font(face, size), spread * 3 + 4
    x0, y0, x1, y1 = letters.getbbox(text)
    ascent, descent = letters.getmetrics()
    size_ = (math.ceil(x1) + margin * 2, ascent + descent + margin * 2)
    mask = Image.new("L", size_)
    ImageDraw.Draw(mask).text((margin, margin), text, font=letters, fill=255)
    fill = Image.new("RGB", size_, color)
    if low:
        top, foot = margin + y0, margin + y1
        ramp = Image.new("L", (1, size_[1]))
        for y in range(size_[1]):
            ramp.putpixel((0, y), round(255 * max(0, min(1, (y - top) / max(1, foot - top)))))
        fill = Image.composite(Image.new("RGB", size_, low), fill, ramp.resize(size_))
    out = Image.new("RGBA", size_)
    if shadow:
        dark = mask.filter(ImageFilter.GaussianBlur(spread)).point(lambda v: min(255, round(v * shadow * 1.6)))
        out.paste(Image.new("RGBA", size_, PIT + (255,)), (0, 2), dark)
        out.putalpha(ImageChops.offset(dark, 0, 2))
    face_ = fill.convert("RGBA")
    face_.putalpha(mask)
    out.alpha_composite(face_)
    return out, margin


def write(canvas, text, at, face="semi", size=30, color=BONE, anchor="left", opacity=1.0, **looks):
    """`at`: the top of the line, at its left, middle or right."""
    image, margin = words(text, face, size, tuple(color), **looks)
    width = image.width - margin * 2
    x = at[0] - margin - {"left": 0, "middle": width / 2, "right": width}[anchor]
    if opacity < 1:
        image = image.copy()
        image.putalpha(image.getchannel("A").point(lambda v: round(v * max(0, opacity))))
    lay(canvas, image, x, at[1] - margin)
    return width


def width(text, face, size):
    return font(face, size).getlength(text)


def star(canvas, center, radius, color):
    """A rank's star, smooth."""
    big = 4
    image = Image.new("L", (round(radius * 2 * big) + 8,) * 2)
    middle = image.width / 2
    ImageDraw.Draw(image).polygon([(middle + math.sin(i * math.pi / 5) * radius * big * (1 if i % 2 == 0 else 0.46), middle - math.cos(i * math.pi / 5) * radius * big * (1 if i % 2 == 0 else 0.46)) for i in range(10)], fill=255)
    image = image.resize((image.width // big,) * 2, Image.LANCZOS)
    out = Image.new("RGBA", image.size, tuple(color) + (255,))
    out.putalpha(image)
    canvas.alpha_composite(out, (round(center[0] - out.width / 2), round(center[1] - out.height / 2)))


# ------------------------------------------------------------------ the cast

def cast():
    """Everyone who may answer, in the game's order: id, name, title, trade, rank, origin."""
    source = open(os.path.join(ROOT, "Sources/HeroTokenBar/Game/Content/Cast.swift")).read()
    found = re.findall(r'(?:who|star)\("(\w+)", "([^"]+)", "([^"]+)", "[^"]*", \.(\w+), \.(\w+), \.(\w+)', source)
    return [dict(id=i, name=n.split("/")[0], title=t[0].upper() + t[1:], trade=c, rank=r, origin=o) for i, n, t, c, r, o in found]


# ------------------------------------------------------------------ films

def film(name, frames, quality=72, beat=BEAT, lossless=False):
    """Pictures one after the other, as an animated WebP: GIF's 256 colors are not enough for painted places."""
    os.makedirs(OUT, exist_ok=True)
    folder = tempfile.mkdtemp()
    try:
        paths = []
        for i, picture in enumerate(frames):
            paths.append(os.path.join(folder, f"{i:04d}.png"))
            picture.save(paths[-1], compress_level=1)
        target = os.path.join(OUT, name + ".webp")
        mode = ["-lossless"] if lossless else ["-lossy", "-q", str(quality)]
        subprocess.run(["img2webp", "-loop", "0", "-min_size", *mode, "-m", "4", "-d", str(beat), *paths, "-o", target], check=True, capture_output=True)
        print(f"{name}.webp {len(paths)} pictures, {os.path.getsize(target) // 1024} KB")
    finally:
        shutil.rmtree(folder)


def picture(name, image, quality=88):
    os.makedirs(OUT, exist_ok=True)
    target = os.path.join(OUT, name)
    image.save(target, quality=quality, **({"lossless": True} if name.endswith(".webp") and quality == 100 else {}))
    print(f"{name} {image.size}, {os.path.getsize(target) // 1024} KB")
