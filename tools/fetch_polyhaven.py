#!/usr/bin/env python3
"""Download CC0 PBR textures from Poly Haven (1k JPG: diffuse, GL normal, roughness)
into assets/third_party/polyhaven/<id>/ and log them in LICENSES.csv."""
import json, os, sys, urllib.request

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "third_party", "polyhaven")
LIC = os.path.join(ROOT, "assets", "third_party", "LICENSES.csv")
MAPS = {"Diffuse": "diff", "nor_gl": "nor", "Rough": "rough"}
UA = {"User-Agent": "night-shift-asset-fetch/1.0"}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()


for asset in sys.argv[1:]:
    info = json.loads(get("https://api.polyhaven.com/info/" + asset))
    files = json.loads(get("https://api.polyhaven.com/files/" + asset))
    d = os.path.join(OUT, asset)
    os.makedirs(d, exist_ok=True)
    for key, short in MAPS.items():
        if key not in files:
            continue
        url = files[key]["1k"]["jpg"]["url"]
        path = os.path.join(d, f"{asset}_{short}.jpg")
        with open(path, "wb") as f:
            f.write(get(url))
    rel = f"assets/third_party/polyhaven/{asset}/"
    lines = open(LIC).read() if os.path.exists(LIC) else ""
    if rel not in lines:
        authors = ";".join(info.get("authors", {}).keys())
        with open(LIC, "a") as f:
            f.write(f"{rel},https://polyhaven.com/a/{asset},{authors},CC0\n")
    print("ok", asset)
