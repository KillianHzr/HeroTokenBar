"""The README's first picture: tokens fall from the menu bar, and four heroes spend them on a phoenix."""
import sys

from PIL import Image, ImageDraw

from kit import *

WIDTH, HEIGHT = 1660, 800
FLAME = (1236, 24)
HEROES = [("hero/azhurane", (205, 660), 18), ("hero/orphiel", (372, 728), 54), ("hero/solenne", (530, 664), 2), ("hero/thessarak", (700, 734), 38)]
BOSS, LAIR = "monster/lastPhoenix", (1300, 716)
# When a blow lands, what it looks like, what it costs.
BLOWS = [(20, "fx/hit/fire", "12.4K", (-60, -170)), (40, "fx/hit/frost", "18.9K", (50, -200)), (52, "fx/hit/physical", "31K", (-30, -110))]


def bar(canvas, beat):
    """A menu bar like any other, but for the flame in it."""
    veil = Image.new("RGBA", (WIDTH, 50), (10, 12, 22, 150))
    canvas.alpha_composite(veil)
    for i, (text, face) in enumerate([("Terminal", "bold"), ("File", "medium"), ("Edit", "medium"), ("View", "medium"), ("Window", "medium"), ("Help", "medium")]):
        write(canvas, text, (30 + [0, 106, 160, 218, 284, 378][i], 9), face, 27, BONE, shadow=0)
    pill = Image.new("RGBA", (WIDTH, 50))
    ImageDraw.Draw(pill).rounded_rectangle((FLAME[0] - 28, 5, FLAME[0] + 74, 45), 10, fill=(255, 255, 255, 46))
    canvas.alpha_composite(pill)
    light(canvas, FLAME, 64 + 8 * math.sin(beat / LOOP * math.tau * 6), LANTERN, 0.55)
    flame(canvas, FLAME, beat)
    write(canvas, "8-10", (FLAME[0] + 22, 9), "bold", 27, BONE, shadow=0)
    # Battery, network, hour.
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((1372, 16, 1410, 35), 5, outline=BONE, width=2)
    draw.rounded_rectangle((1376, 20, 1400, 31), 2, fill=BONE)
    draw.rectangle((1412, 22, 1414, 29), fill=BONE)
    for r in (20, 13, 6):
        draw.arc((1446 - r, 34 - r, 1446 + r, 34 + r), 225, 315, fill=BONE, width=4)
    write(canvas, "Tue 9:41 AM", (1632, 9), "medium", 27, BONE, anchor="right", shadow=0)


def flame(canvas, at, beat):
    """The little flame of the menu bar."""
    sway = math.sin(beat / LOOP * math.tau * 6) * 1.5
    big = Image.new("RGBA", (160, 160))
    draw = ImageDraw.Draw(big)
    for size, color in ((1.0, COAL), (0.66, LANTERN), (0.34, (255, 247, 226))):
        points = []
        for i in range(40):
            a = i / 40 * math.tau
            r = 46 * size * (1 + 0.55 * max(0, -math.cos(a)) ** 6 * 1.6)
            points.append((80 + math.sin(a) * r * 0.86 + sway * 4 * max(0, -math.cos(a)) ** 2, 96 + (46 * (1 - size)) * 0.7 + math.cos(a) * r))
        draw.polygon(points, fill=color + (255,))
    small = big.resize((40, 40), Image.LANCZOS)
    canvas.alpha_composite(small, (at[0] - 20, at[1] - 23))


def embers(canvas, beat):
    """The tokens: from the flame to whoever spends them."""
    for i in range(64):
        target = HEROES[i % 4][1]
        t = (beat / LOOP * 2 + noise(i, 1)) % 1
        lean = noise(i, 2)
        middle = (FLAME[0] - 250 - 420 * lean, 60 + 330 * noise(i, 3))
        end = (target[0] + 70 * (noise(i, 4) - 0.5), target[1] - 110 - 60 * noise(i, 5))
        x = (1 - t) ** 2 * FLAME[0] + 2 * t * (1 - t) * middle[0] + t * t * end[0]
        y = (1 - t) ** 2 * (FLAME[1] + 12) + 2 * t * (1 - t) * middle[1] + t * t * end[1]
        strength = min(1, t * 8) * min(1, (1 - t) * 6)
        side = 4 if i % 3 else 6
        light(canvas, (x, y), 20 if side == 4 else 28, LANTERN if i % 4 else COAL, round(0.6 * strength, 1))
        if strength > 0.3:
            spot = (round(x / 2) * 2, round(y / 2) * 2)
            ImageDraw.Draw(canvas).rectangle((spot[0] - side // 2, spot[1] - side // 2, spot[0] + side // 2 - 1, spot[1] + side // 2 - 1), fill=(255, 240, 205, 255))


def hero(canvas, beat, name, foot, start):
    attack = count(name, "attack")
    if name == "hero/thessarak":
        # He goes to it, strikes, and comes back.
        reach, leave = 8, start + 8 + attack
        if start <= beat < start + reach:
            t = ease((beat - start) / reach)
            return put(canvas, name, "run", beat - start, (foot[0] + 330 * t, foot[1]), 4)
        if start + reach <= beat < leave:
            return put(canvas, name, "attack", beat - start - reach, (foot[0] + 330, foot[1]), 4)
        if leave <= beat < leave + reach:
            t = ease((beat - leave) / reach)
            return put(canvas, name, "run", beat - leave, (foot[0] + 330 * (1 - t), foot[1]), 4, flip=True)
    elif start <= beat < start + attack:
        return put(canvas, name, "attack", beat - start, foot, 4)
    put(canvas, name, "stand", beat, foot, 4)


@functools.lru_cache(None)
def night(place_):
    """The place after dark, so that whatever burns shows."""
    canvas = place(place_, WIDTH, HEIGHT, (0.5, 0.35)).copy()
    dark = ImageChops.multiply(canvas.convert("RGB"), Image.new("RGB", canvas.size, (112, 122, 190))).convert("RGBA")
    canvas = Image.blend(canvas, dark, 0.92)
    fade(canvas, (0, 0, WIDTH, 420), (8, 10, 30), 0.6, 0.0)
    fade(canvas, (0, 560, WIDTH, HEIGHT), (8, 11, 34), 0.0, 0.6)
    light(canvas, (1010, 250), 520, (70, 190, 200), 0.35)
    light(canvas, (LAIR[0], LAIR[1] - 130), 460, COAL, 0.6)
    light(canvas, (450, 640), 430, (90, 130, 220), 0.35)
    return canvas


def scene(beat, place_="place/frozen"):
    canvas = night(place_).copy()
    # The phoenix takes the blows.
    pose, index, flash = "stand", beat, 0.0
    for landing, *_ in BLOWS:
        if 0 <= beat - landing < 4:
            pose, index, flash = "hit", min(2, beat - landing), [0.85, 0.5, 0.2, 0.0][beat - landing]
    put(canvas, BOSS, pose, index, LAIR, 6, flip=True, tint=(255, 255, 255), strength=flash)
    for name, foot, start in HEROES:
        hero(canvas, beat, name, foot, start)
    for landing, effect, cost, offset in BLOWS:
        age = beat - landing
        at = (LAIR[0] + offset[0], LAIR[1] + offset[1])
        if 0 <= age < count(effect, "play"):
            light(canvas, at, 200, LANTERN, round(max(0, 0.6 - age * 0.06), 1))
            image = frame(effect, "play", age, 5)
            canvas.alpha_composite(image, (round(at[0] - image.width / 2), round(at[1] - image.height / 2)))
        if 0 <= age < 16:
            write(canvas, cost, (at[0] + 20, at[1] - 110 - 6 * age ** 0.8), "bold", 64, GOLD, anchor="middle", opacity=min(1, (16 - age) / 5))
    embers(canvas, beat)
    write(canvas, "HeroTokenBar", (WIDTH / 2, 92), "title", 176, (255, 250, 236), anchor="middle", low=(255, 196, 104), shadow=0.75, spread=14)
    write(canvas, "Your tokens burn. Your heroes fight.", (WIDTH / 2, 292), "medium", 52, BONE, anchor="middle", shadow=0.9, spread=8)
    bar(canvas, beat)
    return rounded(canvas, 28)


if __name__ == "__main__":
    if len(sys.argv) > 1:
        for beat in map(int, sys.argv[2:]):
            scene(beat).save(f"{sys.argv[1]}/banner{beat:02d}.png")
    else:
        film("banner", (scene(beat) for beat in range(LOOP)), quality=54)
        # What chats and networks show of a link to the repository: twice as wide as high, under a megabyte.
        wide = scene(44).convert("RGB").crop((30, 0, 1630, 800))
        picture("social.jpg", wide.resize((1280, 640), Image.LANCZOS), 90)
