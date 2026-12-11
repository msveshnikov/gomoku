"""Google Play graphics for Gomoku 3D.

    godot --path . --resolution 1920x1080 -- --autotest --store --lang=en   (and --lang=ru)
    godot --path . --resolution 2048x1000 -- --autotest --card --tx=-4.5 --tz=-3 ; cp renders/game/card.png store/play/feature_src.png
    python scripts/tools/play_store.py
Output: store/play/ (icon_512.png is made by the icon script, see decisions.md)
"""
import os, shutil
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "store", "play")
SHOTS = os.path.join(ROOT, "renders", "game")
HEAD = os.path.join(ROOT, "assets", "fonts", "PlayfairDisplay.ttf")
BODY = os.path.join(ROOT, "assets", "fonts", "Rubik.ttf")
ORDER = ["3_threat", "4_five", "1_title", "6_hardware", "2_levels", "7_marbles", "8_gems", "5_victory", "9_collection"]


def font(path, size, var=None):
    f = ImageFont.truetype(path, size)
    if var:
        try:
            f.set_variation_by_name(var)
        except Exception:
            pass
    return f


def banner(lang):
    img = Image.open(os.path.join(OUT, "feature_src.png")).convert("RGB").resize((1024, 500), Image.LANCZOS)
    shade = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(shade)
    for x in range(1024):
        d.line([(x, 0), (x, 500)], fill=int(215 * max(0.0, 1 - x / 560) ** 1.2))
    img = Image.composite(Image.new("RGB", img.size, (22, 14, 8)), img, shade)
    d = ImageDraw.Draw(img)
    title = "ГОМОКУ" if lang == "ru" else "GOMOKU"
    sub = ["Пять в ряд", "Сильный ИИ • онлайн-дуэли"] if lang == "ru" else ["Five in a row", "Strong AI • online duels"]
    f1 = font(HEAD, 84, "Bold")
    f2 = font(HEAD, 44, "Bold")
    f3 = font(BODY, 30, "Medium")
    x = 56
    d.text((x, 130), title, font=f1, fill=(255, 214, 140), stroke_width=4, stroke_fill=(40, 22, 8))
    d.text((x + 4, 266), sub[0], font=f2, fill=(250, 240, 222), stroke_width=2, stroke_fill=(30, 18, 8))
    d.text((x + 4, 334), sub[1], font=f3, fill=(235, 210, 170))
    d.rectangle((x + 4, 244, x + 110, 248), fill=(214, 60, 46))
    img.save(os.path.join(OUT, "feature_%s.png" % lang))


def screenshots(lang):
    for i, name in enumerate(ORDER, 1):
        src = os.path.join(SHOTS, "store_%s_%s.png" % (lang, name))
        if not os.path.exists(src):
            print("missing", src)
            continue
        im = Image.open(src).convert("RGB")
        w, h = im.size
        if (w, h) != (1920, 1080):   # the window may be clipped by the taskbar (1920x1055): crop to 16:9
            nw = round(h * 16 / 9)
            x = (w - nw) // 2
            im = im.crop((x, 0, x + nw, h)).resize((1920, 1080), Image.LANCZOS)
        im.save(os.path.join(OUT, "%s_%d.png" % (lang, i)))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for lang in ("en", "ru"):
        banner(lang)
        screenshots(lang)
    print(sorted(os.listdir(OUT)))
