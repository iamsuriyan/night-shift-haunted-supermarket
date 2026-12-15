#!/usr/bin/env python3
"""Paint the 1024x1024 atlas for everything outside the store (tools/blender_exterior.py):
the night bus, bus shelter, streetlights, dumpster, parked car, fence, pines, store sign.

Regions (x0, y0, x1, y1) in pixels:
  BUS_BODY  faded cream paint, rust runs, road grime        (0, 0, 512, 256)
  BUS_LIVERY maroon band "WREN HOLLOW TRANSIT  No 13"        (512, 0, 1024, 128)
  DEST      destination blind "13  LAST STOP" (glows)        (512, 128, 1024, 192)
  RUBBER    tyre rubber                                      (512, 192, 640, 256)
  HUB       dull steel hubcap                                (640, 192, 768, 256)
  HEADLAMP  warm lamp lens (glows)                           (768, 192, 832, 256)
  TAIL      red lamp lens (glows)                            (832, 192, 896, 256)
  CABIN     bus interior seen through windows (glows dimly)  (896, 192, 1024, 256)
  POSTER    lightbox ad in the shelter (glows)               (0, 256, 256, 512)
  TIMETABLE route timetable                                  (256, 256, 384, 512)
  STOPSIGN  round "BUS STOP" plate                           (384, 256, 512, 384)
  BLACK     near-black (vents, rubber seals, gaps)           (384, 384, 512, 512)
  CONCRETE  weathered concrete                               (512, 256, 768, 512)
  RUSTGREEN dumpster paint gone to rust                      (768, 256, 1024, 512)
  CARPAINT  sun-bleached brown car paint                     (0, 512, 256, 768)
  BARK      pine bark                                        (256, 512, 384, 768)
  NEEDLES   dark pine needles                                (384, 512, 512, 768)
  POLE      galvanised steel                                 (512, 512, 640, 768)
  SODIUM    sodium lamp lens (glows)                         (640, 512, 768, 640)
  CHAIN     chain-link mesh (alpha)                          (768, 512, 1024, 768)
  FACADE    "LANTERN & SONS MARKET" sign, two letters dead   (0, 768, 1024, 896)
  OPEN      "OPEN ... AND AFTER" window sign (glows)         (0, 896, 512, 1024)
  FASCIA    dark metal fascia                                (512, 896, 1024, 1024)

All original art; nothing imitates a real brand.
"""
import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from gen_fixture_tex import font, grime, noise

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/models/exterior/exterior_atlas.png"
R = random.Random(613)


def fill(d, box, col):
    d.rectangle([box[0], box[1], box[2] - 1, box[3] - 1], fill=col)


def rust_runs(img, box, n, seed, col=(92, 52, 26)):
    x0, y0, x1, y1 = box
    over = Image.new("L", (x1 - x0, y1 - y0), 0)
    od = ImageDraw.Draw(over)
    rr = random.Random(seed)
    for _ in range(n):
        x = rr.randrange(x1 - x0)
        y = rr.randrange((y1 - y0) // 2)
        ln = rr.randint(20, y1 - y0)
        for k in range(ln):
            od.point((x + int(math.sin(k * 0.08) * 2), y + k), fill=max(0, 200 - k * 2))
        od.ellipse([x - 2, y - 1, x + 2, y + 2], fill=120)
    over = over.filter(ImageFilter.GaussianBlur(1.6))
    region = img.crop(box)
    img.paste(Image.composite(Image.new("RGB", region.size, col), region, over), box[:2])


def main():
    img = Image.new("RGBA", (1024, 1024), (128, 128, 128, 255))
    rgb = Image.new("RGB", (1024, 1024), (128, 128, 128))
    d = ImageDraw.Draw(rgb)

    # BUS_BODY: cream, gone yellow; rust under every seam, grime up from the road.
    b = (0, 0, 512, 256)
    fill(d, b, (196, 184, 150))
    noise(rgb, b, 10, 1.2, 1)
    for y in (64, 128, 192):
        d.line([(0, y), (512, y)], fill=(150, 140, 112), width=2)
    rust_runs(rgb, b, 26, 2)
    grime(rgb, b, 140, 3)

    # BUS_LIVERY: maroon band with the transit name.
    b = (512, 0, 1024, 128)
    fill(d, b, (88, 22, 26))
    noise(rgb, b, 8, 1.0, 4)
    d.text((540, 22), "WREN HOLLOW TRANSIT", font=font(54, "bold"), fill=(206, 190, 150))
    d.text((540, 82), "NIGHT SERVICE      No 13", font=font(30, "bold"), fill=(176, 160, 124))
    rust_runs(rgb, b, 8, 5)

    # DEST: flip-blind destination sign, amber on black.
    b = (512, 128, 1024, 192)
    fill(d, b, (8, 6, 4))
    d.text((530, 128), "13", font=font(60, "mono"), fill=(255, 150, 40))
    d.text((640, 128), "LAST STOP", font=font(60, "mono"), fill=(255, 150, 40))
    for x in range(512, 1024, 4):
        d.line([(x, 128), (x, 191)], fill=(0, 0, 0), width=1)

    # Small parts.
    fill(d, (512, 192, 640, 256), (22, 22, 22))
    noise(rgb, (512, 192, 640, 256), 6, 0.8, 6)
    for k in range(6):
        d.line([(512, 196 + k * 10), (640, 196 + k * 10)], fill=(12, 12, 12), width=2)
    fill(d, (640, 192, 768, 256), (120, 122, 120))
    d.ellipse([656, 196, 752, 252], outline=(70, 70, 70), width=6)
    noise(rgb, (640, 192, 768, 256), 10, 1.0, 7)
    fill(d, (768, 192, 832, 256), (255, 236, 190))
    d.ellipse([772, 196, 828, 252], fill=(255, 250, 225))
    fill(d, (832, 192, 896, 256), (150, 12, 8))
    d.rectangle([840, 200, 888, 248], fill=(230, 30, 20))
    # CABIN: rows of seats in sick green light.
    b = (896, 192, 1024, 256)
    fill(d, b, (34, 46, 30))
    for k in range(5):
        x = 900 + k * 25
        d.rectangle([x, 226, x + 16, 256], fill=(60, 40, 30))
        d.rectangle([x, 214, x + 16, 226], fill=(70, 48, 34))
    d.rectangle([896, 192, 1024, 198], fill=(150, 170, 120))

    # POSTER: lightbox ad. A family portrait under the store's name; the father's face is gone.
    b = (0, 256, 256, 512)
    fill(d, b, (232, 222, 196))
    d.rectangle([12, 268, 244, 420], fill=(140, 110, 80))
    for i, (cx, h) in enumerate([(60, 110), (110, 120), (160, 92), (205, 70)]):
        d.ellipse([cx - 20, 420 - h - 40, cx + 20, 420 - h], fill=(222, 190, 160))
        d.rectangle([cx - 26, 420 - h, cx + 26, 420], fill=[(60, 70, 110), (120, 40, 40), (70, 100, 70), (190, 160, 60)][i])
        if i != 1:
            d.ellipse([cx - 8, 420 - h - 26, cx - 4, 420 - h - 22], fill=(20, 20, 20))
            d.ellipse([cx + 4, 420 - h - 26, cx + 8, 420 - h - 22], fill=(20, 20, 20))
    for k in range(40):  # scratched-out face
        x, y = 110 + R.randint(-14, 14), 280 + R.randint(-14, 14)
        d.line([(x - 12, y - 6), (x + 12, y + 6)], fill=(30, 20, 18), width=2)
    d.text((16, 428), "LANTERN & SONS", font=font(34, "bold"), fill=(120, 24, 20))
    d.text((16, 468), "Family owned. Always open.", font=font(24, "hand"), fill=(60, 50, 40))
    noise(rgb, b, 6, 0.8, 8)

    # TIMETABLE.
    b = (256, 256, 384, 512)
    fill(d, b, (214, 210, 196))
    d.rectangle([256, 256, 383, 290], fill=(88, 22, 26))
    d.text((264, 258), "ROUTE 13", font=font(26, "bold"), fill=(230, 220, 190))
    rows = ["MON-SUN", "", "dep  arr", "6:00 ----", "6:00 ----", "6:00 ----", "", "no other", "service"]
    for i, t in enumerate(rows):
        d.text((262, 296 + i * 22), t, font=font(22, "mono"), fill=(30, 28, 24))
    grime(rgb, b, 70, 9)

    # STOPSIGN.
    b = (384, 256, 512, 384)
    fill(d, b, (40, 40, 40))
    d.ellipse([388, 260, 508, 380], fill=(200, 196, 180))
    d.ellipse([396, 268, 500, 372], fill=(88, 22, 26))
    d.text((412, 296), "BUS", font=font(30, "bold"), fill=(230, 220, 190))
    d.text((406, 328), "STOP", font=font(26, "bold"), fill=(230, 220, 190))
    fill(d, (384, 384, 512, 512), (10, 10, 10))

    # CONCRETE.
    b = (512, 256, 768, 512)
    fill(d, b, (128, 126, 120))
    noise(rgb, b, 18, 1.4, 10)
    grime(rgb, b, 60, 11)

    # RUSTGREEN.
    b = (768, 256, 1024, 512)
    fill(d, b, (44, 70, 48))
    noise(rgb, b, 12, 1.2, 12)
    rust_runs(rgb, b, 30, 13, (84, 46, 22))
    grime(rgb, b, 90, 14)

    # CARPAINT.
    b = (0, 512, 256, 768)
    fill(d, b, (96, 66, 44))
    noise(rgb, b, 9, 2.0, 15)
    rust_runs(rgb, b, 10, 16, (70, 36, 18))
    grime(rgb, b, 80, 17)

    # BARK.
    b = (256, 512, 384, 768)
    fill(d, b, (52, 40, 32))
    for k in range(40):
        x = 256 + R.randrange(128)
        d.line([(x, 512), (x + R.randint(-4, 4), 768)], fill=(30, 24, 20), width=R.randint(1, 4))
    noise(rgb, b, 14, 0.8, 18)

    # NEEDLES.
    b = (384, 512, 512, 768)
    fill(d, b, (18, 30, 22))
    for k in range(900):
        x, y = 384 + R.randrange(128), 512 + R.randrange(256)
        d.line([(x, y), (x + R.randint(-5, 5), y + R.randint(2, 8))], fill=(30 + R.randrange(20), 48 + R.randrange(24), 34), width=1)

    # POLE.
    b = (512, 512, 640, 768)
    fill(d, b, (120, 124, 122))
    noise(rgb, b, 10, 0.6, 19)
    grime(rgb, b, 70, 20)
    fill(d, (640, 512, 768, 640), (255, 190, 110))
    d.ellipse([650, 522, 758, 630], fill=(255, 220, 160))

    # CHAIN: diamond mesh; alpha painted separately below.
    b = (768, 512, 1024, 768)
    fill(d, b, (110, 112, 108))
    noise(rgb, b, 10, 0.6, 21)

    # FACADE: "LANTERN & SONS MARKET" in red channel letters; two have died.
    b = (0, 768, 1024, 896)
    fill(d, b, (14, 12, 12))
    f = font(92, "bold")
    x = 24
    for i, ch in enumerate("LANTERN & SONS MARKET"):
        dead = i in (4, 16)
        col = (60, 20, 18) if dead else (255, 70, 50)
        d.text((x, 780), ch, font=f, fill=col)
        x += int(d.textlength(ch, font=f)) + 4
    fill(d, (0, 888, 1024, 896), (40, 36, 34))

    # OPEN sign.
    b = (0, 896, 512, 1024)
    fill(d, b, (6, 6, 8))
    d.rounded_rectangle([10, 904, 502, 1016], radius=24, outline=(255, 60, 40), width=5)
    d.text((40, 906), "OPEN", font=font(90, "bold"), fill=(255, 80, 50))
    d.text((280, 936), "...and after", font=font(46, "hand"), fill=(120, 220, 255))

    # FASCIA.
    b = (512, 896, 1024, 1024)
    fill(d, b, (34, 34, 36))
    noise(rgb, b, 8, 0.8, 22)
    rust_runs(rgb, b, 14, 23)

    img.paste(rgb)
    # Chain-link alpha: 2-px wires in a diamond lattice, everything else see-through.
    alpha = Image.new("L", (1024, 1024), 255)
    ad = ImageDraw.Draw(alpha)
    ad.rectangle([768, 512, 1023, 767], fill=0)
    step = 32
    for k in range(-256, 256 + step, step):
        ad.line([(768 + k, 512), (768 + k + 256, 768)], fill=255, width=3)
        ad.line([(768 + k + 256, 512), (768 + k, 768)], fill=255, width=3)
    img.putalpha(alpha)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
