"""TEMPORARY (dev only): approximate contrast metrics on the comparison snapshots. WCAG ratio of mean colour of a colour-keyed
class against the median colour of the remaining play area (HUD zones masked). Method is crude and identical for A and D."""
import colorsys, glob, json, os, sys, statistics
from PIL import Image
R = "D:/Dev/Gamedev/_tools/omdc-runs"
def lin(c):
    c /= 255; return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
def lum(rgb): return 0.2126 * lin(rgb[0]) + 0.7152 * lin(rgb[1]) + 0.0722 * lin(rgb[2])
def ratio(a, b):
    la, lb = lum(a), lum(b); hi, lo = max(la, lb), min(la, lb); return (hi + 0.05) / (lo + 0.05)
def lab(rgb):
    r,g,b=[lin(c) for c in rgb]
    X=(0.4124*r+0.3576*g+0.1805*b)/0.95047; Y=0.2126*r+0.7152*g+0.0722*b; Z=(0.0193*r+0.1192*g+0.9505*b)/1.08883
    f=lambda t: t**(1/3) if t>0.008856 else 7.787*t+16/116
    return (116*f(Y)-16, 500*(f(X)-f(Y)), 200*(f(Y)-f(Z)))
def de(a,b):
    A,B=lab(a),lab(b); return sum((x-y)**2 for x,y in zip(A,B))**0.5
def classify(p):
    h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in p]); h *= 360
    if s > .45 and v > .6 and (h >= 320 or h <= 15): return "red"
    if s > .6 and v > .75 and 35 <= h <= 55: return "yellow"
    return None
def analyse(path):
    im = Image.open(path).convert("RGB"); W, H = im.size; px = im.load()
    cls = {"red": [], "yellow": []}; floor = []
    for y in range(0, H, 2):
        for x in range(0, W, 2):
            if y < 90 or y > 400 and 200 < x < 600 or x > 860 and (y < 90 or y > 480): continue  # HUD zones
            p = px[x, y]; c = classify(p)
            if c: cls[c].append(p)
            else: floor.append(p)
    fl = tuple(statistics.median(ch) for ch in zip(*floor))
    out = {"floor_lum": round(lum(fl), 4), "mean_lum": round(statistics.mean(lum(p) for p in floor), 4)}
    for k, v in cls.items():
        if len(v) > 12:
            m = tuple(statistics.mean(ch) for ch in zip(*v)); out[k + "_contrast"] = round(ratio(m, fl), 2); out[k + "_dE"] = round(de(m, fl), 1)
    return out
if __name__ == "__main__":
    res = {}
    for env in ["lobby", "main", "d1", "d2", "d3", "d4"]:
        for v in sys.argv[1:]:
            rows = [analyse(f) for f in sorted(glob.glob(f"{R}/m2v_{env}_{v}/{v}/snapshots/*.png"))]
            agg = {k: round(statistics.mean(r[k] for r in rows if k in r), 3) for k in {k for r in rows for k in r}}
            res[f"{env}/{v}"] = agg
            print(f"{env:6} {v:3}", agg)
    json.dump(res, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "metrics.json"), "w"), indent=1)
