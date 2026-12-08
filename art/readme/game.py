"""The films made of the game itself, from the pictures `HeroTokenBar --reel` and `--specimens` leave in a folder.
`game.py <folder> [home|battle|citadel|summon-<hero>|how|variants|pages]`, with `--look <folder> <beat>...` for a look."""
import glob
import sys

from PIL import Image, ImageDraw

from kit import *

WIDTH = 1660
REEL = 15.0


def reel(folder, name):
    return sorted(glob.glob(os.path.join(folder, name, "*.png")))


def shown(path, size):
    return Image.open(path).convert("RGB").resize(size, Image.LANCZOS).convert("RGBA")


def edge(image, radius, opacity=40):
    """Rounded, with the thin line of light every panel of the game has."""
    line = Image.new("RGBA", image.size)
    ImageDraw.Draw(line).rounded_rectangle((1, 1, image.width - 2, image.height - 2), radius, outline=(255, 255, 255, opacity), width=2)
    image = image.copy()
    image.alpha_composite(line)
    return rounded(image, radius)


# ------------------------------------------------------------------ as they are

def thinned(paths, keep, of):
    """Some pictures out of each handful: a film weighs what its pictures weigh."""
    return [p for i, p in enumerate(paths) if i % of < keep]


def home(folder):
    """The first page while answers come in."""
    return [lambda p=p: edge(shown(p, (540, 884)), 24) for p in reel(folder, "home")[::2]]


def battle(folder):
    """The end of a boss fight, at ten pictures a second, as fast as it was played."""
    return [lambda p=p: edge(shown(p, (1320, 624)), 24) for p in thinned(reel(folder, "battle")[-131:], 2, 3)]


def citadel(folder):
    """It starts on the citadel at its best: that is what stays when nothing may move."""
    paths = reel(folder, "citadel")
    paths = paths[-24:] + paths[:-24]
    return [lambda p=p: edge(shown(p, (540, 884)), 24) for p in paths[::2]]


def summon(folder, who):
    paths = thinned(reel(folder, "summon-" + who), 2, 3)
    paths = paths[-21:] + paths[:-21]
    return [lambda p=p: edge(shown(p, (540, 884)), 24) for p in paths]


# ------------------------------------------------------------------ how it works

ASKED = "fix the flaky login test"
# The film starts on the work done: that is what stays when nothing may move.
DONE = 66
TOLD = [(26, "Read  LoginTests.swift"), (36, "Edit  Session.swift"), (46, "Run   swift test"), (58, "All tests pass.")]


def caption(canvas, number, title, line):
    fade(canvas, (0, canvas.height - 190, canvas.width, canvas.height), CAVE, 0.0, 1.0)
    fade(canvas, (0, canvas.height - 92, canvas.width, canvas.height), CAVE, 0.75, 1.0)
    draw = ImageDraw.Draw(canvas)
    y = canvas.height - 98
    disc = Image.new("RGBA", (168, 168))
    ImageDraw.Draw(disc).ellipse((4, 4, 163, 163), fill=LANTERN + (255,))
    lay(canvas, disc.resize((42, 42), Image.LANCZOS), 24, y + 2)
    write(canvas, str(number), (45, y + 3), "bold", 31, CAVE, anchor="middle", shadow=0)
    write(canvas, title, (80, y - 2), "title", 37, BONE)
    write(canvas, line, (80, y + 46), "medium", 27, ASH)


MARCH = [("hero/thessarak", (420, 318)), ("hero/solenne", (292, 284)), ("hero/orphiel", (186, 330)), ("hero/azhurane", (96, 280))]


@functools.lru_cache(None)
def road(tall):
    """A place and its mirror image, so that it never ends."""
    image = place("place/mines", 840, tall + 40, (0.5, 0.4)).crop((0, 0, 840, tall))
    out = Image.new("RGBA", (840 * 3, tall))
    for i in range(3):
        out.paste(image if i % 2 == 0 else image.transpose(Image.FLIP_LEFT_RIGHT), (840 * i, 0))
    return Image.blend(out, ImageChops.multiply(out.convert("RGB"), Image.new("RGB", out.size, (150, 130, 170))).convert("RGBA"), 0.8)


def march(beat, wide, tall):
    """The team on the road, at a run."""
    x = beat * 1680 // LOOP
    canvas = road(tall).crop((x, 0, x + wide, tall)).copy()
    fade(canvas, (0, 170, wide, tall), CAVE, 0.0, 0.7)
    light(canvas, (270, 250), 300, LANTERN, 0.3)
    for i, (name, foot) in sorted(enumerate(MARCH), key=lambda m: m[1][1][1]):
        # Eight steps, or six: as many as the loop holds.
        steps = count(name, "run")
        put(canvas, name, "run", round(beat * steps * round(LOOP / steps) / LOOP) + i, foot, 3)
    return canvas


def how(folder, beat):
    wide, tall, gap = 540, 440, 20
    canvas = Image.new("RGBA", (WIDTH, tall))
    # You work: a terminal like the one open right now.
    one = Image.new("RGBA", (wide, tall), (17, 19, 29, 255))
    draw = ImageDraw.Draw(one)
    draw.rectangle((0, 0, wide, 44), fill=(28, 31, 44, 255))
    for i in range(3):
        draw.ellipse((20 + i * 26, 15, 34 + i * 26, 29), fill=(92, 98, 120, 255))
    typed = ASKED[: max(0, round((beat - 2) * 1.3))]
    write(one, ">", (24, 66), "bold", 32, LANTERN, shadow=0)
    write(one, typed, (48, 66), "medium", 32, BONE, shadow=0)
    if beat % 12 < 7:
        x = 50 + width(typed, "medium", 32)
        draw.rectangle((x + 2, 72, x + 14, 100), fill=LANTERN + (255,))
    for i, (start, text) in enumerate(TOLD):
        if beat >= start:
            last = i == len(TOLD) - 1
            write(one, text, (48, 116 + i * 42), "medium", 29, TIDE if last else ASH, shadow=0, opacity=min(1, (beat - start + 1) / 3))
    burnt = round(48210 * ease((beat - 18) / 46))
    write(one, f"{burnt:,} tokens", (wide - 24, 284), "bold", 38, LANTERN, anchor="right", shadow=0)
    caption(one, 1, "You work", "Claude Code, Codex, Cursor, Gemini...")
    # The lantern burns: the great flame of the citadel.
    paths = reel(folder, "citadel")
    flame = Image.open(paths[-40 + beat % 36]).convert("RGB")
    two = flame.crop((170, 0, 170 + 540, 440)).resize((wide, tall), Image.LANCZOS).convert("RGBA")
    fire, power = (270, 80), ease((beat - 20) / 12) * (1 - ease((beat - 70) / 12))
    light(two, fire, 230 + 16 * math.sin(beat / LOOP * math.tau * 7), LANTERN, round(0.25 + 0.45 * power, 1))
    for i in range(46):
        t = (beat / LOOP * 3 + noise(i, 7)) % 1
        turn = noise(i, 8) * math.tau
        far = (1 - t) * (170 + 180 * noise(i, 9))
        x, y = fire[0] + math.cos(turn) * far, fire[1] + 40 + abs(math.sin(turn)) * far * 0.9
        light(two, (x, y), 18, LANTERN, round(0.7 * min(1, t * 4), 1))
        ImageDraw.Draw(two).rectangle((round(x) - 2, round(y) - 2, round(x) + 1, round(y) + 1), fill=(255, 240, 205, round(255 * min(1, t * 4))))
    caption(two, 2, "Tokens feed the flame", "Read from local logs. Nothing to set up.")
    three = march(beat, wide, tall)
    caption(three, 3, "Your heroes march on", "They fight, loot and learn while you work.")
    for i, panel in enumerate((one, two, three)):
        canvas.alpha_composite(edge(panel, 24), (i * (wide + gap), 0))
    return canvas


# ------------------------------------------------------------------ four of a kind

KINDS = [("Usual", ASH, "The ones you know"), ("Strange", TIDE, "One in 220"), ("Gilded", GOLD, "One in 1,400"), ("Prismatic", (255, 150, 220), "One in 9,000")]
BEASTS = ["salamanderSmith", "stagFirstSnow", "landlord"]
# All of them stand in fourteen pictures; the hues go round in two of these.
KINDRED = 28


def variants(folder, beat):
    tall = 620
    canvas = Image.new("RGBA", (WIDTH, tall), CAVE + (255,))
    step_ = WIDTH / 4
    sizes = {e["id"]: e for e in json.load(open(os.path.join(folder, "specimens/list.json")))}
    for column, (kind, color, line) in enumerate(KINDS):
        middle = step_ * (column + 0.5)
        tint = tuple(round(127 + 127 * math.cos(beat / KINDRED * math.tau + k * 2.1)) for k in range(3)) if kind == "Prismatic" else color
        light(canvas, (middle, 330), 300, tint, 0.28)
        for i, beast in enumerate(BEASTS):
            entry, scale = sizes[beast], (4, 2, 2)[i]
            index = beat * 18 // KINDRED if kind == "Prismatic" else beat % entry["frames"]
            sheet = specimen(folder, beast)
            image = sheet.crop((index * entry["width"], column * entry["height"], (index + 1) * entry["width"], (column + 1) * entry["height"]))
            image = image.resize((image.width * scale, image.height * scale), Image.NEAREST)
            foot = (middle + (0, -104, 104)[i], (330, 500, 500)[i])
            shade(canvas, foot, image.width * 0.6, 0.5)
            lay(canvas, image, foot[0] - image.width / 2, foot[1] - image.height + 4)
        write(canvas, kind, (middle, 520), "title", 42, tint if kind == "Prismatic" else color, anchor="middle")
        write(canvas, line, (middle, 570), "medium", 27, ASH, anchor="middle")
    return rounded(canvas, 28)


@functools.lru_cache(None)
def specimen(folder, beast):
    return Image.open(os.path.join(folder, "specimens", beast + ".png")).convert("RGBA")


# ------------------------------------------------------------------ the panel

def top(path, wide, tall, skip=0):
    """The top of a page, however long it is, or what comes after `skip` points."""
    image = Image.open(path).convert("RGB")
    return image.crop((0, skip * 2, image.width, skip * 2 + round(image.width * tall / wide))).resize((wide, tall), Image.LANCZOS).convert("RGBA")


def page(folder, name, skip=0):
    return edge(top(os.path.join(folder, "shots", name + ".png"), 540, 884, skip), 24)


if __name__ == "__main__":
    folder, rest = sys.argv[1], sys.argv[2:]
    looks = rest[rest.index("--look") + 1:] if "--look" in rest else None
    wanted = rest[:rest.index("--look")] if looks else rest
    # What to film, how long a picture lasts, how fine.
    films = {
        "home": lambda: (home(folder), 133, 66),
        "battle": lambda: (battle(folder), 100, 46),
        "citadel": lambda: (citadel(folder), 133, 66),
        "summon-velvet": lambda: (summon(folder, "velvet"), 100, 42),
        "summon-aurelienne": lambda: (summon(folder, "aurelienne"), 100, 42),
        "summon-nyxathra": lambda: (summon(folder, "nyxathra"), 100, 42),
        "how": lambda: ([lambda b=b: how(folder, (b + DONE) % LOOP) for b in range(LOOP)], BEAT, 42),
        "variants": lambda: ([lambda b=b: variants(folder, b) for b in range(KINDRED)], BEAT, 74),
    }
    for name, make in films.items():
        if wanted and name not in wanted:
            continue
        frames, beat, quality = make()
        if looks:
            for b in map(int, looks[1:]):
                frames[b % len(frames)]().save(f"{looks[0]}/{name}{b:03d}.png")
        else:
            film(name, (frame_() for frame_ in frames), quality=quality, beat=beat)
    if not wanted or "pages" in wanted:
        picture("statistics.webp", page(folder, "16-limits"), 88)
        picture("models.webp", page(folder, "16-limits", 1108), 88)
        picture("map.webp", page(folder, "33-map-page"), 88)
        picture("team.webp", page(folder, "03-team"), 88)
