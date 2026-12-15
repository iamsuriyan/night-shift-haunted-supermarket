#!/usr/bin/env python3
"""Paint the stock-box cardboard texture (512x512): kraft board, packing tape, stencil marks.
Original art. Writes assets/models/fixtures/box_cardboard.png."""
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from gen_fixture_tex import font, grime, noise

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/models/fixtures/box_cardboard.png"


def main():
    r = random.Random(7)
    img = Image.new("RGB", (512, 512), (168, 128, 84))
    d = ImageDraw.Draw(img)
    noise(img, (0, 0, 512, 512), 9, 1.5, 1)
    # Corrugation ripples.
    for x in range(0, 512, 6):
        d.line([(x, 0), (x, 512)], fill=(158, 119, 77), width=1)
    # Packing tape across the middle.
    d.rectangle([0, 226, 511, 286], fill=(190, 160, 110))
    for x in range(0, 512, 3):
        d.line([(x, 226), (x + r.randint(-2, 2), 286)], fill=(198, 170, 120))
    # Stencilled shipper marks.
    d.text((24, 30), "LANTERN & SONS", font=font(44, "bold"), fill=(70, 46, 30))
    d.text((24, 82), "WAREHOUSE  WREN HOLLOW", font=font(28, "bold"), fill=(80, 54, 34))
    d.text((24, 400), "THIS SIDE UP", font=font(34, "bold"), fill=(70, 46, 30))
    d.polygon([(420, 380), (450, 330), (480, 380)], fill=(70, 46, 30))
    d.rectangle([442, 380, 458, 430], fill=(70, 46, 30))
    d.text((24, 448), "KEEP DRY  -  12 UNITS", font=font(26, "mono"), fill=(80, 54, 34))
    # Water stains and scuffs.
    for _ in range(6):
        cx, cy, rr = r.randrange(512), r.randrange(512), r.randint(30, 90)
        ov = Image.new("L", (512, 512), 0)
        ImageDraw.Draw(ov).ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=120, width=5)
        ov = ov.filter(ImageFilter.GaussianBlur(3))
        img = Image.composite(Image.new("RGB", (512, 512), (120, 84, 52)), img, ov)
    grime(img, (0, 0, 512, 512), 70, 2)
    img.save(OUT)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
