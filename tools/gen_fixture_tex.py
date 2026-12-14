#!/usr/bin/env python3
"""Paint the 1024x1024 texture atlas shared by every store fixture (shelving, checkout, lights).

Regions (x0, y0, x1, y1), in pixels; tools/blender_fixtures.py maps faces onto these:
  METAL    painted off-white steel, grime toward the bottom     (0, 0, 512, 256)
  PEG      pegboard back panel                                   (512, 0, 1024, 256)
  PRICE    shelf-edge price strip: tags, barcodes, markdowns      (0, 256, 1024, 320)
  KICK     dark kick plate with vent slots                       (0, 320, 512, 448)
  LAMINATE faded beige counter laminate                          (512, 320, 1024, 576)
  BELT     ribbed black rubber                                   (0, 448, 512, 576)
  GLASS    scanner window: dark glass, red laser cross           (0, 576, 256, 832)
  STEEL    brushed stainless                                     (256, 576, 512, 832)
  DIFFUSER prismatic troffer lens                                (512, 576, 768, 832)
  REGISTER beige plastic register with keypad and display        (768, 576, 1024, 832)
  PLASTIC  dark grey plastic                                     (0, 832, 256, 1024)
  SIGN     "LANE 1 / CASH ONLY AFTER MIDNIGHT" header sign       (256, 832, 1024, 1024)

All original art; nothing here imitates a real brand.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/models/fixtures/fixtures_atlas.png"
FONT_DIR = ROOT / "assets/fonts"
R = random.Random(1974)


def font(size, kind="mono"):
    names = {"mono": ["VT323-Regular.ttf"], "hand": ["ReenieBeanie.ttf", "HomemadeApple-Regular.ttf"],
             "bold": ["Oswald.ttf"]}[kind]
    for n in names:
        p = FONT_DIR / n
        if p.exists():
            return ImageFont.truetype(str(p), size)
    for p in FONT_DIR.glob("*.ttf"):
        return ImageFont.truetype(str(p), size)
    return ImageFont.load_default()


def noise(img, box, amount, blur=0.0, seed=0):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    rr = random.Random(seed)
    n = Image.new("L", (w, h))
    n.putdata([128 + int(rr.gauss(0, amount)) for _ in range(w * h)])
    if blur:
        n = n.filter(ImageFilter.GaussianBlur(blur))
    region = img.crop(box).convert("RGB")
    out = Image.new("RGB", (w, h))
    rp, npx = region.load(), n.load()
    op = out.load()
    for y in range(h):
        for x in range(w):
            d = npx[x, y] - 128
            r, g, b = rp[x, y]
            op[x, y] = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)))
    img.paste(out, (x0, y0))


def grime(img, box, strength=60, seed=0):
    """Darker toward the bottom edge, with a few drip streaks and scuffs."""
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    over = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(over)
    for y in range(h):
        t = (y / h) ** 2.2
        d.line([(0, y), (w, y)], fill=int(strength * t))
    rr = random.Random(seed)
    for _ in range(w // 30):
        x = rr.randrange(w)
        d.line([(x, rr.randrange(h)), (x + rr.randint(-3, 3), h)], fill=int(strength * 0.6), width=rr.randint(1, 3))
    for _ in range(w // 60):
        cx, cy = rr.randrange(w), rr.randrange(h)
        d.ellipse([cx - 10, cy - 4, cx + 14, cy + 5], fill=int(strength * 0.5))
    over = over.filter(ImageFilter.GaussianBlur(2))
    region = img.crop(box)
    dark = Image.new("RGB", (w, h), (20, 18, 14))
    img.paste(Image.composite(dark, region, over), (x0, y0))


def main():
    img = Image.new("RGB", (1024, 1024), (128, 128, 128))
    d = ImageDraw.Draw(img)

    # METAL
    d.rectangle([0, 0, 511, 255], fill=(196, 196, 186))
    noise(img, (0, 0, 512, 256), 10, 1.2, 1)
    grime(img, (0, 0, 512, 256), 70, 2)

    # PEG: perforated hardboard, painted, holes on a 1-inch grid.
    d.rectangle([512, 0, 1023, 255], fill=(170, 168, 156))
    noise(img, (512, 0, 1024, 256), 8, 1.0, 3)
    for gy in range(8, 256, 21):
        for gx in range(520, 1024, 21):
            d.ellipse([gx - 3, gy - 3, gx + 3, gy + 3], fill=(26, 24, 22))
    grime(img, (512, 0, 1024, 256), 45, 4)

    # PRICE strip: white tags on a grey channel.
    d.rectangle([0, 256, 1023, 319], fill=(90, 92, 90))
    mono, small, hand = font(30), font(15), font(22, "hand")
    x = 6
    i = 0
    while x < 1000:
        w = R.choice([118, 126, 140])
        if x + w > 1018:
            break
        yel = R.random() < 0.22
        d.rectangle([x, 262, x + w, 314], fill=(232, 205, 70) if yel else (236, 234, 224))
        price = f"${R.randint(0, 9)}.{R.randint(0, 99):02d}"
        d.text((x + 6, 262), price, font=mono, fill=(20, 20, 20))
        for b in range(30):
            if R.random() < 0.55:
                bx = x + w - 46 + b
                d.line([(bx, 296), (bx, 311)], fill=(25, 25, 25))
        d.text((x + 6, 296), f"{R.randint(10000, 99999)}", font=small, fill=(60, 60, 60))
        if yel:
            d.text((x + w - 52, 266), "SALE", font=small, fill=(150, 20, 20))
        if i == 5:
            d.text((x + 10, 288), "remember", font=hand, fill=(140, 20, 20))
        x += w + R.randint(6, 30)
        i += 1
    noise(img, (0, 256, 1024, 320), 6, 0.6, 5)

    # KICK plate with vent slots.
    d.rectangle([0, 320, 511, 447], fill=(46, 46, 44))
    for sx in range(24, 500, 40):
        d.rounded_rectangle([sx, 350, sx + 26, 420], radius=4, fill=(12, 12, 12))
    noise(img, (0, 320, 512, 448), 6, 0.8, 6)
    grime(img, (0, 320, 512, 448), 40, 7)

    # LAMINATE: faded beige with faint grain and a darker band where knees and carts hit.
    d.rectangle([512, 320, 1023, 575], fill=(176, 160, 132))
    for y in range(320, 576, 3):
        c = R.randint(-8, 8)
        d.line([(512, y), (1023, y + R.randint(-2, 2))], fill=(170 + c, 154 + c, 126 + c))
    noise(img, (512, 320, 1024, 576), 7, 1.5, 8)
    grime(img, (512, 320, 1024, 576), 80, 9)

    # BELT: black rubber with fine ribs.
    d.rectangle([0, 448, 511, 575], fill=(22, 22, 22))
    for y in range(448, 576, 6):
        d.line([(0, y), (511, y)], fill=(34, 34, 34))
    noise(img, (0, 448, 512, 576), 5, 0.6, 10)

    # GLASS: scanner window.
    d.rectangle([0, 576, 255, 831], fill=(18, 14, 14))
    d.rectangle([6, 582, 249, 825], outline=(70, 70, 70), width=4)
    for a, b in [((30, 600), (226, 808)), ((226, 600), (30, 808)), ((128, 594), (128, 814))]:
        d.line([a, b], fill=(150, 10, 10), width=5)
    noise(img, (0, 576, 256, 832), 5, 1.0, 11)

    # STEEL: brushed stainless.
    d.rectangle([256, 576, 511, 831], fill=(160, 162, 162))
    for y in range(576, 832):
        c = R.randint(-14, 14)
        d.line([(256, y), (511, y)], fill=(160 + c, 162 + c, 162 + c))
    grime(img, (256, 576, 512, 832), 35, 12)

    # DIFFUSER: prismatic lens.
    d.rectangle([512, 576, 767, 831], fill=(236, 240, 232))
    for gy in range(576, 832, 8):
        for gx in range(512, 768, 8):
            d.rectangle([gx, gy, gx + 3, gy + 3], fill=(214, 220, 210))
    d.rectangle([512, 576, 767, 831], outline=(180, 182, 176), width=6)
    # A few dead insects in the bottom corner of the lens.
    for _ in range(6):
        cx, cy = 720 + R.randint(-16, 30), 800 + R.randint(-14, 20)
        d.ellipse([cx, cy, cx + 5, cy + 3], fill=(40, 36, 30))

    # REGISTER: beige plastic, green display, keypad.
    d.rectangle([768, 576, 1023, 831], fill=(190, 180, 158))
    d.rectangle([786, 590, 1006, 650], fill=(20, 32, 22))
    d.text((796, 596), "0.00", font=font(44), fill=(90, 230, 110))
    for r in range(4):
        for c in range(5):
            kx, ky = 790 + c * 43, 666 + r * 40
            d.rounded_rectangle([kx, ky, kx + 34, ky + 30], radius=4,
                                fill=(110, 104, 92) if c < 3 else (150, 60, 40) if r == 3 else (205, 198, 182))
    noise(img, (768, 576, 1024, 832), 6, 0.8, 13)
    grime(img, (768, 576, 1024, 832), 40, 14)

    # PLASTIC
    d.rectangle([0, 832, 255, 1023], fill=(38, 38, 40))
    noise(img, (0, 832, 256, 1024), 6, 1.0, 15)

    # SIGN: lane header.
    d.rectangle([256, 832, 1023, 1023], fill=(150, 26, 22))
    d.rectangle([266, 842, 1013, 1013], outline=(230, 220, 200), width=5)
    big = font(96, "bold")
    d.text((300, 846), "LANE 1", font=big, fill=(240, 232, 214))
    d.text((300, 960), "CASH ONLY AFTER MIDNIGHT", font=font(34), fill=(240, 232, 214))
    d.text((800, 870), "no exceptions", font=font(30, "hand"), fill=(20, 10, 10))
    noise(img, (256, 832, 1024, 1024), 8, 1.0, 16)
    grime(img, (256, 832, 1024, 1024), 50, 17)

    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT)
    print("wrote", OUT)


def rule_sheet():
    """The handwritten rule sheet taped up behind the register (read up close via the HUD note)."""
    w, h = 300, 400
    img = Image.new("RGB", (w, h), (226, 219, 196))
    noise(img, (0, 0, w, h), 7, 1.2, 21)
    d = ImageDraw.Draw(img)
    for y in range(70, h - 20, 26):
        d.line([(14, y), (w - 14, y)], fill=(170, 186, 205))
    d.line([(40, 0), (40, h)], fill=(205, 150, 150))
    hand = font(44, "hand")
    d.text((70, 12), "NIGHT RULES", font=hand, fill=(30, 30, 50))
    small = font(25, "hand")
    lines = ["1. dont look at the monitors", "   when they flicker", "2. close the freezer", "3. never scan him twice",
             "4. red drinks ONLY", "5. return every bone", "", "  - H."]
    for i, t in enumerate(lines):
        d.text((48, 46 + 26 * i), t, font=small, fill=(25, 25, 45))
    d.line([(150, 250), (270, 250)], fill=(150, 20, 20), width=2)
    d.text((140, 330), "they read this too", font=font(22, "hand"), fill=(140, 25, 25))
    # Coffee ring and fold creases.
    d.ellipse([190, 290, 270, 370], outline=(170, 140, 100), width=4)
    d.line([(0, h // 2), (w, h // 2 + 3)], fill=(200, 192, 168), width=2)
    # Tape on the corners.
    for (tx, ty) in ((8, 4), (w - 64, 6)):
        d.rectangle([tx, ty, tx + 56, ty + 20], fill=(236, 232, 200))
    grime(img, (0, 0, w, h), 40, 22)
    out = OUT.parent / "rule_sheet.png"
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
    rule_sheet()
