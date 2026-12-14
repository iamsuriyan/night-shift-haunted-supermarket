#!/usr/bin/env python3
"""Packaging art for every product (all brands fictional, designed for the game).

Writes assets/models/products/tex/<id>.png, 512x512:
  rows 0..383   : the label artwork (wraps around cylinders / box sides)
  rows 384..511 : 8 flat swatches, 64 px wide, used for caps, lids, metal, glass, cardboard...
The Blender script (tools/blender_products.py) maps faces onto those regions.
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "models", "products", "tex")
FONTS = os.path.join(ROOT, "assets", "fonts")
W, LH = 512, 384
SW = 64  # swatch width

# Swatch slots (x index)
BODY, BAND, METAL, CAP, WHITE, DARK, CARD, GLASS = range(8)


def font(name, size, weight=None):
    f = ImageFont.truetype(os.path.join(FONTS, name), size)
    if weight:
        try:
            f.set_variation_by_axes([weight])
        except Exception:
            pass
    return f


def oswald(size, w=700):
    return font("Oswald.ttf", size, w)


def serif(size):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", size)


def typew(size):
    return font("SpecialElite-Regular.ttf", size)


def hand(size):
    return font("ReenieBeanie.ttf", size)


def centered(d, cx, y, text, f, fill, stroke=0, stroke_fill=None):
    w = d.textlength(text, font=f)
    d.text((cx - w / 2, y), text, font=f, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)


def age(img, amount=0.12, seed=0):
    """Shelf wear: noise, faded patches, a few scuffs. The store has had these a long time."""
    rnd = random.Random(seed)
    noise = Image.effect_noise(img.size, 40).convert("L")
    grain = Image.merge("RGB", (noise, noise, noise))
    img = Image.blend(img, grain, amount * 0.5)
    fade = Image.new("RGB", img.size, (225, 215, 190))
    mask = Image.new("L", img.size, 0)
    md = ImageDraw.Draw(mask)
    for _ in range(6):
        x, y = rnd.randint(0, img.width), rnd.randint(0, LH)
        r = rnd.randint(30, 110)
        md.ellipse((x - r, y - r // 2, x + r, y + r // 2), fill=int(255 * amount))
    mask = mask.filter(ImageFilter.GaussianBlur(25))
    img = Image.composite(fade, img, mask)
    d = ImageDraw.Draw(img)
    for _ in range(14):
        x, y = rnd.randint(0, img.width), rnd.randint(0, LH)
        d.line((x, y, x + rnd.randint(-30, 30), y + rnd.randint(-4, 4)), fill=(200, 195, 180), width=1)
    return img


def canvas(bg):
    img = Image.new("RGB", (W, W), bg)
    return img, ImageDraw.Draw(img)


def swatches(img, colors):
    d = ImageDraw.Draw(img)
    for i, c in enumerate(colors):
        d.rectangle((i * SW, LH, i * SW + SW - 1, W - 1), fill=c)


def barcode(d, x, y, w, h, seed):
    rnd = random.Random(seed)
    d.rectangle((x - 4, y - 4, x + w + 4, y + h + 16), fill=(245, 242, 232))
    cx = x
    while cx < x + w:
        bw = rnd.choice([1, 1, 2, 3])
        if rnd.random() < 0.55:
            d.rectangle((cx, y, cx + bw - 1, y + h), fill=(15, 15, 15))
        cx += bw
    d.text((x, y + h + 1), "0 %05d %05d" % (rnd.randint(0, 99999), rnd.randint(0, 99999)), font=typew(10), fill=(15, 15, 15))


def std_swatches(body, band, cap=(200, 30, 30), glass=(120, 150, 140)):
    return [body, band, (168, 170, 172), cap, (238, 236, 228), (28, 26, 24), (176, 146, 104), glass]


# ---------------------------------------------------------------------------- designs

def milk():
    # Four carton walls, each 128 x 224 px (rows 0..223) = 9 x 15.7 cm.
    img, d = canvas((236, 233, 222))
    for i in range(4):
        x0, cx = i * 128, i * 128 + 64
        d.rectangle((x0, 0, x0 + 127, 44), fill=(46, 96, 160))
        centered(d, cx, 2, "HOLLOW CREEK", oswald(17), (240, 240, 235))
        centered(d, cx, 23, "DAIRY", oswald(14, 400), (220, 230, 245))
        if i % 2 == 0:
            centered(d, cx, 50, "Whole", serif(20), (46, 96, 160))
            centered(d, cx, 72, "MILK", oswald(40), (30, 60, 110))
            d.ellipse((cx - 28, 140, cx + 22, 170), fill=(30, 30, 30))
            d.ellipse((cx + 14, 134, cx + 32, 152), fill=(30, 30, 30))
            d.ellipse((cx - 16, 146, cx - 4, 158), fill=(236, 233, 222))
            for lx in (-24, -12, 6, 16):
                d.rectangle((cx + lx, 168, cx + lx + 3, 184), fill=(30, 30, 30))
            centered(d, cx, 196, "VITAMIN D · 1 QT", typew(11), (46, 96, 160))
        else:
            # Side panel: a missing-child notice, the kind milk cartons used to carry.
            centered(d, cx, 50, "HAVE YOU SEEN ME?", oswald(13, 500), (30, 30, 30))
            d.rectangle((cx - 28, 72, cx + 28, 138), fill=(150, 150, 150))
            d.ellipse((cx - 13, 82, cx + 13, 112), fill=(115, 115, 115))
            d.rectangle((cx - 21, 110, cx + 21, 138), fill=(115, 115, 115))
            centered(d, cx, 142, "THEO, age 6", typew(14), (30, 30, 30))
            barcode(d, cx - 36, 172, 72, 26, 11 + i)
    img = age(img, 0.14, 1)
    swatches(img, std_swatches((236, 233, 222), (46, 96, 160), cap=(46, 96, 160)))
    return img


def bread():
    # One design across both loaf sides: 512 x 216 px (rows 0..215) = 26 x 11 cm.
    img, d = canvas((240, 232, 210))
    for k in range(12):
        d.ellipse((8 + k * 42, 8, 40 + k * 42, 40), fill=(214, 60, 52) if k % 2 else (236, 190, 60))
    centered(d, 256, 46, "WREN'S BAKERY", oswald(64), (150, 40, 30))
    centered(d, 256, 128, "Sandwich White", serif(30), (70, 50, 30))
    centered(d, 160, 170, "baked fresh daily", hand(34), (90, 70, 50))
    d.text((360, 184), "NET WT 20 OZ", font=typew(14), fill=(70, 50, 30))
    img = age(img, 0.08, 2)
    swatches(img, std_swatches((201, 154, 91), (232, 216, 176), cap=(214, 60, 52)))
    return img


def peaches():
    img, d = canvas((232, 138, 60))
    d.rectangle((0, 0, W, 60), fill=(120, 40, 20))
    d.rectangle((0, LH - 60, W, LH), fill=(120, 40, 20))
    for x0 in (0, 256):
        cx = x0 + 128
        centered(d, cx, 8, "GOLDEN ORCHARD", oswald(30), (242, 210, 107))
        # peach halves
        for k, (px, py) in enumerate([(cx - 60, 110), (cx + 20, 96), (cx - 16, 150)]):
            d.ellipse((px, py, px + 70, py + 62), fill=(246, 172, 80), outline=(170, 70, 30), width=3)
            d.ellipse((px + 26, py + 22, px + 44, py + 40), fill=(150, 60, 30))
        centered(d, cx, 222, "Sliced Peaches", serif(30), (90, 30, 10))
        centered(d, cx, 262, "in heavy syrup", hand(34), (90, 30, 10))
        centered(d, cx, LH - 50, "15 OZ  ·  PUT UP SUMMER 1998", typew(13), (242, 210, 107))
    barcode(d, 228, 290, 56, 26, 3)
    img = age(img, 0.16, 3)
    swatches(img, std_swatches((232, 138, 60), (120, 40, 20), cap=(170, 172, 174)))
    return img


def red_soda():
    img, d = canvas((179, 20, 27))
    for x0 in (0, 256):
        cx = x0 + 128
        for k in range(5):
            d.arc((cx - 160, 30 + k * 14, cx + 160, 330 + k * 14), 200, 340, fill=(220, 60, 60), width=3)
        centered(d, cx, 90, "FIZZ", oswald(110), (245, 245, 245), 3, (90, 0, 0))
        centered(d, cx, 230, "RED", oswald(64), (245, 245, 245))
        centered(d, cx, 320, "12 FL OZ CAN", typew(13), (245, 230, 230))
    img = age(img, 0.08, 4)
    swatches(img, std_swatches((179, 20, 27), (240, 240, 240), cap=(170, 172, 174)))
    return img


def tomato_juice():
    img, d = canvas((60, 122, 42))
    for x0 in (0, 256):
        cx = x0 + 128
        d.ellipse((cx - 58, 40, cx + 58, 150), fill=(200, 36, 26), outline=(120, 10, 10), width=3)
        d.polygon([(cx - 20, 44), (cx, 30), (cx + 20, 44), (cx, 56)], fill=(40, 100, 30))
        centered(d, cx, 166, "VALE", oswald(66), (245, 235, 210))
        centered(d, cx, 250, "Tomato Juice", serif(26), (245, 235, 210))
        centered(d, cx, 300, "salt added", hand(32), (240, 220, 190))
    img = age(img, 0.1, 5)
    swatches(img, std_swatches((163, 32, 26), (60, 122, 42), cap=(200, 190, 60), glass=(150, 30, 24)))
    return img


def cherry_cola():
    img, d = canvas((94, 10, 18))
    for x0 in (0, 256):
        cx = x0 + 128
        d.rectangle((x0 + 20, 40, x0 + 236, 300), outline=(217, 180, 74), width=4)
        centered(d, cx, 66, "Dr. Cherry", serif(36), (217, 180, 74))
        centered(d, cx, 120, "COLA", oswald(90), (240, 230, 200))
        d.ellipse((cx - 20, 240, cx - 2, 258), fill=(200, 20, 30))
        d.ellipse((cx + 4, 244, cx + 22, 262), fill=(200, 20, 30))
        d.line((cx - 10, 242, cx + 4, 214, cx + 14, 246), fill=(60, 100, 30), width=3)
        centered(d, cx, 318, "SINCE 1931", typew(14), (217, 180, 74))
    img = age(img, 0.1, 6)
    swatches(img, std_swatches((60, 8, 14), (217, 180, 74), cap=(217, 180, 74), glass=(55, 12, 14)))
    return img


def water():
    img, d = canvas((210, 232, 244))
    for x0 in (0, 256):
        cx = x0 + 128
        for k in range(3):
            d.arc((cx - 100, 150 + k * 16, cx + 100, 250 + k * 16), 190, 350, fill=(90, 150, 200), width=4)
        centered(d, cx, 54, "CLEAR", oswald(64), (40, 90, 150))
        centered(d, cx, 126, "SPRING", oswald(30, 500), (40, 90, 150))
        centered(d, cx, 270, "drawn from deep under", hand(30), (40, 90, 150))
        centered(d, cx, 300, "wren hollow", hand(30), (40, 90, 150))
    img = age(img, 0.06, 7)
    swatches(img, std_swatches((185, 215, 230), (255, 255, 255), cap=(40, 90, 170), glass=(170, 205, 225)))
    return img


def cereal():
    # Front panel: 264 x 384 px (cols 0..263) = 19 x 28 cm. Cols 264.. = side panel.
    img, d = canvas((227, 182, 45))
    d.rectangle((0, 0, 263, 74), fill=(194, 52, 31))
    centered(d, 132, 4, "SUNNY-O'S", oswald(50), (255, 240, 200), 2, (120, 20, 10))
    cx, cy = 132, 196
    for a in range(0, 360, 20):
        r = math.radians(a)
        d.polygon([(cx + math.cos(r - 0.13) * 74, cy + math.sin(r - 0.13) * 74),
                   (cx + math.cos(r) * 104, cy + math.sin(r) * 104),
                   (cx + math.cos(r + 0.13) * 74, cy + math.sin(r + 0.13) * 74)], fill=(240, 140, 30))
    d.ellipse((cx - 74, cy - 74, cx + 74, cy + 74), fill=(255, 205, 60), outline=(200, 110, 20), width=4)
    d.ellipse((cx - 34, cy - 28, cx - 12, cy - 6), fill=(30, 20, 10))
    d.ellipse((cx + 12, cy - 28, cx + 34, cy - 6), fill=(30, 20, 10))
    d.chord((cx - 46, cy - 16, cx + 46, cy + 50), 10, 170, fill=(120, 20, 10))
    for t in range(-38, 40, 9):  # a few too many teeth
        d.rectangle((cx + t, cy + 17, cx + t + 6, cy + 26), fill=(250, 245, 230))
    d.text((12, 82), "NEW!", font=oswald(26), fill=(194, 52, 31))
    centered(d, 132, 312, "toasted oat rings", hand(34), (120, 40, 10))
    d.text((12, 356), "NET WT 12 OZ", font=typew(13), fill=(120, 40, 10))
    # side panel: nutrition facts
    d.rectangle((264, 0, 511, 383), fill=(240, 228, 190))
    d.rectangle((280, 20, 496, 300), outline=(30, 30, 30), width=3)
    d.text((290, 26), "Nutrition Facts", font=oswald(28), fill=(30, 30, 30))
    for i, line in enumerate(["Serving size 1 cup", "Calories 110", "Sugars 9g", "Iron 25%", "Remembrance 0%"]):
        d.line((288, 74 + i * 42, 488, 74 + i * 42), fill=(30, 30, 30), width=2)
        d.text((290, 82 + i * 42), line, font=typew(17), fill=(30, 30, 30))
    barcode(d, 330, 320, 120, 36, 8)
    img = age(img, 0.12, 8)
    swatches(img, std_swatches((227, 182, 45), (194, 52, 31), cap=(194, 52, 31)))
    return img


def candles():
    img, d = canvas((239, 233, 216))
    d.rectangle((10, 10, W - 10, LH - 10), outline=(122, 106, 79), width=6)
    centered(d, W / 2, 40, "VIGIL", serif(84), (90, 70, 45))
    centered(d, W / 2, 150, "HOUSEHOLD CANDLES", oswald(34, 500), (122, 106, 79))
    for k in range(6):
        x = 96 + k * 58
        d.rectangle((x, 220, x + 24, 330), fill=(250, 246, 235), outline=(150, 135, 110), width=2)
        d.ellipse((x + 6, 196, x + 18, 218), fill=(250, 190, 60))
    centered(d, W / 2, 340, "6 COUNT  ·  UNSCENTED", typew(16), (90, 70, 45))
    img = age(img, 0.1, 9)
    swatches(img, std_swatches((239, 233, 216), (122, 106, 79)))
    return img


def salt():
    img, d = canvas((43, 79, 140))
    for x0 in (0, 256):
        cx = x0 + 128
        centered(d, cx, 40, "MORROW'S", oswald(52), (250, 250, 250))
        centered(d, cx, 120, "TABLE SALT", oswald(30, 500), (250, 250, 250))
        d.ellipse((cx - 40, 176, cx + 40, 256), outline=(250, 250, 250), width=4)
        centered(d, cx, 192, "SALT", oswald(28), (250, 250, 250))
        centered(d, cx, 272, "keeps what's inside, inside", hand(28), (200, 215, 240))
        centered(d, cx, 326, "IODIZED · 26 OZ", typew(14), (220, 230, 250))
    img = age(img, 0.1, 10)
    swatches(img, std_swatches((43, 79, 140), (255, 255, 255), cap=(168, 170, 172)))
    return img


def matches():
    img, d = canvas((194, 58, 34))
    d.rectangle((16, 16, W - 16, LH - 16), outline=(29, 29, 29), width=5)
    centered(d, W / 2, 34, "LANTERN", oswald(80), (245, 225, 160), 3, (29, 29, 29))
    centered(d, W / 2, 150, "STRIKE ANYWHERE", oswald(34, 500), (29, 29, 29))
    d.polygon([(256, 200), (236, 262), (276, 262)], fill=(250, 200, 60))
    d.polygon([(256, 222), (246, 262), (266, 262)], fill=(240, 120, 30))
    d.rectangle((250, 262, 262, 330), fill=(220, 190, 140))
    centered(d, W / 2, 338, "250 WOODEN MATCHES", typew(16), (29, 29, 29))
    img = age(img, 0.12, 11)
    swatches(img, std_swatches((194, 58, 34), (29, 29, 29), cap=(80, 60, 50)))
    return img


def liver():
    # Butcher sticker (top region) + meat texture painted into the lower label area.
    img, d = canvas((245, 243, 236))
    d.rectangle((0, 0, 256, 190), fill=(255, 255, 255), outline=(60, 60, 60), width=4)
    d.text((14, 10), "LANTERN & SONS", font=oswald(28), fill=(30, 30, 30))
    d.text((14, 48), "MEAT DEPT.", font=typew(18), fill=(30, 30, 30))
    d.text((14, 80), "CALF LIVER", font=oswald(34), fill=(150, 20, 20))
    d.text((14, 128), "PACKED: ", font=typew(16), fill=(30, 30, 30))
    d.text((110, 118), "today?", font=hand(34), fill=(30, 30, 120))
    d.text((150, 156), "$6.75", font=oswald(26), fill=(30, 30, 30))
    # meat (right half): wet, dark, marbled
    rnd = random.Random(12)
    for _ in range(900):
        x, y = rnd.randint(256, 511), rnd.randint(0, 383)
        r = rnd.randint(3, 14)
        c = rnd.choice([(110, 18, 22), (92, 12, 16), (130, 30, 34), (70, 8, 12), (150, 50, 55)])
        d.ellipse((x - r, y - r, x + r, y + r), fill=c)
    img.paste(img.crop((256, 0, 512, 384)).filter(ImageFilter.GaussianBlur(2)), (256, 0))
    swatches(img, std_swatches((109, 20, 20), (255, 255, 255), cap=(245, 243, 236), glass=(230, 228, 222)))
    return img


def bone_broth():
    img, d = canvas((181, 154, 106))
    for x0 in (0, 256):
        cx = x0 + 128
        d.rectangle((x0 + 14, 30, x0 + 242, 330), fill=(240, 228, 200), outline=(90, 61, 34), width=4)
        centered(d, cx, 46, "OLD KETTLE", oswald(36), (90, 61, 34))
        # a bone, drawn plainly
        d.rounded_rectangle((cx - 52, 130, cx + 52, 146), 8, fill=(235, 225, 205), outline=(90, 61, 34), width=2)
        for ex in (-56, 48):
            d.ellipse((cx + ex, 118, cx + ex + 16, 136), fill=(235, 225, 205), outline=(90, 61, 34), width=2)
            d.ellipse((cx + ex, 140, cx + ex + 16, 158), fill=(235, 225, 205), outline=(90, 61, 34), width=2)
        centered(d, cx, 186, "Bone Broth", serif(30), (90, 61, 34))
        centered(d, cx, 236, "simmered all night", hand(32), (120, 80, 40))
        centered(d, cx, 292, "16 OZ", typew(16), (90, 61, 34))
    img = age(img, 0.12, 13)
    swatches(img, std_swatches((150, 105, 50), (90, 61, 34), cap=(60, 55, 50), glass=(140, 95, 45)))
    return img


def eggs():
    img, d = canvas((216, 199, 168))
    centered(d, W / 2, 30, "FARM FRESH", oswald(70), (138, 117, 82))
    centered(d, W / 2, 130, "GRADE A  LARGE  EGGS", oswald(30, 500), (110, 90, 60))
    for k in range(6):
        x = 70 + k * 64
        d.ellipse((x, 200, x + 44, 260), fill=(250, 245, 235), outline=(170, 150, 120), width=2)
    d.ellipse((70 + 4 * 64 + 14, 222, 70 + 4 * 64 + 28, 236), fill=(120, 20, 20))  # one is spotted with something
    centered(d, W / 2, 290, "one dozen", hand(40), (110, 90, 60))
    img = age(img, 0.16, 14)
    swatches(img, std_swatches((206, 190, 160), (138, 117, 82), cap=(216, 199, 168)))
    return img


DESIGNS = {
    "milk": milk, "bread": bread, "peaches": peaches, "red_soda": red_soda,
    "tomato_juice": tomato_juice, "cherry_cola": cherry_cola, "water": water, "cereal": cereal,
    "candles": candles, "salt": salt, "matches": matches, "liver": liver,
    "bone_broth": bone_broth, "eggs": eggs,
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for pid, fn in DESIGNS.items():
        fn().save(os.path.join(OUT, pid + ".png"))
        print("label", pid)
