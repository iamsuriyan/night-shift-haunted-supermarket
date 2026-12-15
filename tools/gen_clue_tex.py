#!/usr/bin/env python3
"""Paint the clue sheet (1024x512, eight 256x256 cells) for the collectible lore objects:
  0 note     torn lined paper, pencil scrawl         4 photo    faded family snapshot, one child blurred
  1 memo     typed management memo, 1974             5 tally    shelf tag covered in tally marks
  2 receipt  register receipt                        6 drawing  crayon drawing of two kids and a store
  3 letter   envelope in your own handwriting        7 badge    frosted staff badge
Original art. Writes assets/models/fixtures/clues.png."""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from gen_fixture_tex import font, grime, noise

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/models/fixtures/clues.png"
R = random.Random(31)


def cell(i):
    x, y = (i % 4) * 256, (i // 4) * 256
    return (x, y, x + 256, y + 256)


def main():
    img = Image.new("RGB", (1024, 512), (20, 18, 16))
    d = ImageDraw.Draw(img)
    # 0 note
    x0, y0, x1, y1 = cell(0)
    d.polygon([(x0 + 18, y0 + 14), (x1 - 12, y0 + 22), (x1 - 20, y1 - 10), (x0 + 10, y1 - 18)], fill=(226, 220, 196))
    for k in range(10):
        d.line([(x0 + 18, y0 + 50 + k * 18), (x1 - 18, y0 + 54 + k * 18)], fill=(150, 170, 200), width=1)
    for k, t in enumerate(["don't trust", "the clock", "", "  - D."]):
        d.text((x0 + 30, y0 + 40 + k * 36), t, font=font(34, "hand"), fill=(50, 50, 60))
    # 1 memo
    x0, y0, x1, y1 = cell(1)
    d.rectangle([x0 + 20, y0 + 10, x1 - 20, y1 - 10], fill=(232, 226, 206))
    d.text((x0 + 34, y0 + 22), "MEMORANDUM", font=font(26, "mono"), fill=(30, 30, 30))
    for k in range(9):
        d.line([(x0 + 34, y0 + 66 + k * 18), (x1 - 34 - R.randint(0, 60), y0 + 66 + k * 18)], fill=(70, 70, 70), width=3)
    d.text((x0 + 120, y1 - 52), "R.H.", font=font(34, "hand"), fill=(30, 30, 90))
    # 2 receipt
    x0, y0, x1, y1 = cell(2)
    d.rectangle([x0 + 78, y0 + 4, x1 - 78, y1 - 4], fill=(240, 238, 230))
    for k in range(13):
        d.line([(x0 + 88, y0 + 20 + k * 17), (x0 + 88 + R.randint(30, 80), y0 + 20 + k * 17)], fill=(60, 60, 60), width=2)
        d.line([(x1 - 120, y0 + 20 + k * 17), (x1 - 90, y0 + 20 + k * 17)], fill=(60, 60, 60), width=2)
    # 3 letter
    x0, y0, x1, y1 = cell(3)
    d.rectangle([x0 + 10, y0 + 50, x1 - 10, y1 - 50], fill=(214, 200, 168))
    d.line([(x0 + 10, y0 + 50), (x0 + 128, y0 + 128), (x1 - 10, y0 + 50)], fill=(180, 166, 136), width=3)
    d.rectangle([x1 - 60, y0 + 60, x1 - 22, y0 + 104], fill=(150, 40, 40))
    d.text((x0 + 40, y0 + 132), "to: you", font=font(36, "hand"), fill=(40, 40, 70))
    # 4 photo
    x0, y0, x1, y1 = cell(4)
    d.rectangle([x0 + 20, y0 + 16, x1 - 20, y1 - 16], fill=(236, 232, 220))
    ph = Image.new("RGB", (196, 170), (150, 130, 100))
    pd = ImageDraw.Draw(ph)
    pd.rectangle([0, 0, 196, 70], fill=(170, 160, 140))
    pd.rectangle([10, 30, 186, 70], fill=(120, 50, 40))
    for cx, h, col in [(50, 110, (80, 90, 120)), (110, 70, (60, 100, 70)), (150, 66, (200, 180, 90))]:
        pd.ellipse([cx - 12, 170 - h - 24, cx + 12, 170 - h], fill=(220, 190, 160))
        pd.rectangle([cx - 15, 170 - h, cx + 15, 170], fill=col)
    blur = ph.crop((130, 60, 175, 170)).filter(ImageFilter.GaussianBlur(7))
    ph.paste(blur, (130, 60))
    img.paste(ph, (x0 + 30, y0 + 26))
    noise(img, (x0 + 30, y0 + 26, x0 + 226, y0 + 196), 14, 0.6, 9)
    # 5 tally
    x0, y0, x1, y1 = cell(5)
    d.rectangle([x0 + 8, y0 + 80, x1 - 8, y0 + 176], fill=(230, 200, 60))
    for k in range(34):
        gx = x0 + 18 + (k % 17) * 13
        gy = y0 + 90 + (k // 17) * 40
        if k % 5 == 4:
            d.line([(gx - 52, gy + 24), (gx + 4, gy + 4)], fill=(30, 30, 30), width=2)
        else:
            d.line([(gx, gy), (gx + 2, gy + 30)], fill=(30, 30, 30), width=2)
    # 6 drawing
    x0, y0, x1, y1 = cell(6)
    d.rectangle([x0 + 10, y0 + 24, x1 - 10, y1 - 24], fill=(240, 236, 226))
    d.rectangle([x0 + 120, y0 + 60, x1 - 30, y0 + 150], outline=(200, 40, 40), width=5)
    d.polygon([(x0 + 116, y0 + 62), (x0 + 172, y0 + 34), (x1 - 26, y0 + 62)], outline=(200, 40, 40))
    for cx, h in [(50, 90), (90, 70)]:
        d.ellipse([x0 + cx - 14, y0 + 210 - h - 28, x0 + cx + 14, y0 + 210 - h], outline=(30, 60, 200), width=4)
        d.line([(x0 + cx, y0 + 210 - h), (x0 + cx, y0 + 200)], fill=(30, 60, 200), width=4)
    for k in range(30):
        d.line([(x0 + 72 + R.randint(0, 36), y0 + 100 + R.randint(0, 40)), (x0 + 72 + R.randint(0, 36), y0 + 100 + R.randint(0, 40))], fill=(20, 20, 20), width=3)
    d.text((x0 + 30, y1 - 60), "ME AND", font=font(30, "hand"), fill=(30, 120, 40))
    # 7 badge
    x0, y0, x1, y1 = cell(7)
    d.rounded_rectangle([x0 + 40, y0 + 30, x1 - 40, y1 - 30], radius=12, fill=(200, 205, 210))
    d.rectangle([x0 + 40, y0 + 30, x1 - 40, y0 + 70], fill=(88, 22, 26))
    d.text((x0 + 56, y0 + 34), "LANTERN & SONS", font=font(22, "bold"), fill=(230, 220, 190))
    d.rectangle([x0 + 60, y0 + 84, x0 + 120, y0 + 160], fill=(120, 120, 120))
    d.text((x0 + 130, y0 + 90), "R. HALLOWAY", font=font(20, "mono"), fill=(20, 20, 20))
    d.text((x0 + 130, y0 + 114), "NIGHT MGR", font=font(20, "mono"), fill=(20, 20, 20))
    d.text((x0 + 130, y0 + 138), "1974", font=font(20, "mono"), fill=(20, 20, 20))
    frost = Image.new("L", (256, 256), 0)
    fd = ImageDraw.Draw(frost)
    for _ in range(300):
        fx, fy = R.randrange(256), R.randrange(256)
        fd.ellipse([fx, fy, fx + R.randint(2, 9), fy + R.randint(2, 9)], fill=R.randint(60, 160))
    frost = frost.filter(ImageFilter.GaussianBlur(2))
    reg = img.crop(cell(7))
    img.paste(Image.composite(Image.new("RGB", (256, 256), (225, 235, 245)), reg, frost), cell(7)[:2])
    for i in range(8):
        grime(img, cell(i), 40, i)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
