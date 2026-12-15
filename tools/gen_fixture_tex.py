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
import math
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


def decals():
    """1024x512 sheet of signs and posters. Regions (used by store.gd and blender_fixtures.py):
      AUTO_DOOR (0,0,256,96)      PULL-free automatic door sticker
      HOURS     (256,0,512,128)   store hours, with a handwritten addition
      STORE     (512,0,1024,128)  LANTERN & SONS MARKET sign
      MISSING   (0,128,256,512)   missing poster for Dale M., the last night cashier
      EMPLOYEE  (256,128,512,512) employee of the month, face scratched out
      COOLER    (512,128,768,384) walk-in cooler sign
      FROST     (768,128,1024,384) frosted glass
      AISLE     (512,384,1024,512) aisle marker strip ("AISLE 1..4" across 4 cells of 128)
    """
    img = Image.new("RGB", (1024, 512), (200, 200, 200))
    d = ImageDraw.Draw(img)
    hand, mono, bold = font(30, "hand"), font(28), font(40, "bold")

    d.rectangle([0, 0, 255, 95], fill=(240, 200, 40))
    d.text((14, 8), "AUTOMATIC DOOR", font=font(30, "bold"), fill=(20, 20, 20))
    d.text((14, 52), "STAND CLEAR", font=font(26, "bold"), fill=(20, 20, 20))

    d.rectangle([256, 0, 511, 127], fill=(245, 242, 232))
    d.text((270, 6), "STORE HOURS", font=font(30, "bold"), fill=(150, 25, 25))
    d.text((270, 46), "MON-SUN 7AM - 11PM", font=font(24), fill=(20, 20, 20))
    d.text((300, 78), "...and after", font=hand, fill=(30, 30, 60))

    d.rectangle([512, 0, 1023, 127], fill=(28, 52, 40))
    d.rectangle([520, 8, 1015, 119], outline=(214, 190, 120), width=4)
    d.text((546, 10), "LANTERN & SONS", font=font(62, "bold"), fill=(232, 214, 160))
    d.text((560, 88), "MARKET  -  WREN HOLLOW  -  EST. 1952", font=font(22), fill=(214, 190, 120))

    d.rectangle([0, 128, 255, 511], fill=(236, 232, 220))
    d.text((40, 134), "MISSING", font=font(54, "bold"), fill=(20, 20, 20))
    d.rectangle([40, 206, 216, 380], fill=(120, 120, 116))
    d.ellipse([92, 226, 164, 300], fill=(70, 70, 68))
    d.rectangle([76, 300, 180, 380], fill=(70, 70, 68))
    d.text((24, 388), "DALE M.  age 34", font=font(24), fill=(20, 20, 20))
    d.text((24, 416), "last seen working", font=font(20), fill=(20, 20, 20))
    d.text((24, 438), "the night shift", font=font(20), fill=(20, 20, 20))
    d.text((30, 466), "he never clocked out", font=font(24, "hand"), fill=(140, 20, 20))

    d.rectangle([256, 128, 511, 511], fill=(120, 30, 30))
    d.rectangle([268, 140, 499, 499], outline=(220, 190, 110), width=5)
    d.text((300, 150), "EMPLOYEE", font=font(34, "bold"), fill=(240, 228, 200))
    d.text((290, 190), "OF THE MONTH", font=font(26, "bold"), fill=(240, 228, 200))
    d.rectangle([306, 236, 462, 420], fill=(176, 160, 140))
    d.ellipse([346, 260, 422, 340], fill=(200, 170, 150))
    d.rectangle([334, 340, 434, 420], fill=(60, 70, 90))
    rr = random.Random(9)
    for _ in range(40):  # the face, scratched out with a key
        x0, y0 = 346 + rr.randint(0, 70), 262 + rr.randint(0, 70)
        d.line([(x0, y0), (x0 + rr.randint(-30, 30), y0 + rr.randint(-30, 30))], fill=(245, 240, 230), width=2)
    d.text((340, 432), "DALE", font=font(36, "bold"), fill=(240, 228, 200))
    d.text((330, 462), "OCTOBER", font=font(20), fill=(220, 190, 110))

    d.rectangle([512, 128, 767, 383], fill=(30, 80, 150))
    d.rectangle([522, 138, 757, 373], outline=(240, 240, 240), width=4)
    d.text((540, 150), "WALK-IN", font=font(50, "bold"), fill=(240, 240, 240))
    d.text((540, 214), "COOLER", font=font(50, "bold"), fill=(240, 240, 240))
    d.text((540, 286), "KEEP DOOR CLOSED", font=font(22), fill=(240, 240, 240))
    d.text((560, 320), "PLEASE", font=font(40, "hand"), fill=(200, 30, 30))

    d.rectangle([768, 128, 1023, 383], fill=(196, 210, 214))
    noise(img, (768, 128, 1024, 384), 24, 2.5, 31)
    # Four fingers dragged down through the frost... from the inside.
    streak = Image.new("L", (256, 256), 0)
    sd = ImageDraw.Draw(streak)
    for f in range(4):
        x = 70 + f * 22 + (8 if f in (1, 2) else 0)
        top = 40 + (0 if f in (1, 2) else 14)
        pts = [(x + int(6 * math.sin(t / 30)) + t // 8, top + t) for t in range(0, 170, 5)]
        sd.line(pts, fill=255, width=11)
    streak = streak.filter(ImageFilter.GaussianBlur(3))
    region = img.crop((768, 128, 1024, 384))
    img.paste(Image.composite(Image.new("RGB", (256, 256), (70, 82, 88)), region, streak), (768, 128))
    d = ImageDraw.Draw(img)

    for i in range(4):
        x0 = 512 + i * 128
        d.rectangle([x0, 384, x0 + 127, 511], fill=(30, 90, 60))
        d.rectangle([x0 + 4, 388, x0 + 123, 507], outline=(230, 230, 220), width=3)
        d.text((x0 + 18, 392), "AISLE", font=font(28, "bold"), fill=(240, 240, 230))
        d.text((x0 + 46, 434), str(i + 1), font=font(56, "bold"), fill=(240, 240, 230))

    grime(img, (0, 128, 256, 512), 40, 33)
    grime(img, (256, 128, 512, 512), 40, 34)
    out = OUT.parent / "decals.png"
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
    rule_sheet()
    decals()
