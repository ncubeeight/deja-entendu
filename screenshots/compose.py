"""Turns raw window captures into Mac App Store images (2880x1800, no alpha).

Usage: compose.py <captures dir> <output dir>    needs Pillow and the Inter font
"""
import pathlib, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 2880, 1800
START, END = (0x15, 0x57, 0x99), (0x15, 0x99, 0x57)  # the app's own header gradient
FONTS = "/usr/share/fonts/opentype/inter/"
SHOTS = [
    ("home", "Remember the words you overhear", "Pick up your samples and words where you left off."),
    ("word", "Click any word to save it", "Hear it spoken, then add it to your vocabulary."),
    ("flashcard", "Study it on a flashcard", "Pronunciation, translation and an example sentence."),
    ("samples", "Bring in audio, text and photos", "Everything you're studying, in one list."),
    ("vocabulary", "Build your own vocabulary", "Every word you save is ready to review."),
    ("settings", "Over 40 languages", "Turn on the ones you're studying."),
]


def background():
    small = Image.new("RGB", (288, 180))
    for y in range(180):
        for x in range(288):
            t = (x / 287 * 0.75) + (y / 179 * 0.25)
            small.putpixel((x, y), tuple(round(a + (b - a) * t) for a, b in zip(START, END)))
    return small.resize((W, H), Image.BICUBIC)


src, out = map(pathlib.Path, sys.argv[1:3])
out.mkdir(parents=True, exist_ok=True)
title = ImageFont.truetype(FONTS + "InterDisplay-Bold.otf", 136)
sub = ImageFont.truetype(FONTS + "Inter-Medium.otf", 60)
base = background()
for n, (name, head, line) in enumerate(SHOTS, 1):
    win = Image.open(src / f"{name}.png").convert("RGBA")
    assert win.size == (1920, 1200), (name, win.size)
    img = base.copy()
    d = ImageDraw.Draw(img)
    d.text((W / 2, 200), head, font=title, fill="white", anchor="mm")
    d.text((W / 2, 335), line, font=sub, fill=(226, 240, 240), anchor="mm")
    x, y = (W - win.width) // 2, 470
    shadow = Image.new("L", (W, H), 0)
    shadow.paste(win.getchannel("A").point(lambda a: a * 90 // 255), (x, y + 30))
    img.paste((0, 20, 40), (0, 0), shadow.filter(ImageFilter.GaussianBlur(45)))
    img.paste(win, (x, y), win)
    img.save(out / f"{n}-{name}.png", optimize=True)
