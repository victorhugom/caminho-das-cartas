"""Stabilisation V0.4: gallery of the visual divergences (scenarios whose baseline comparison FAILED), for later art review.
Copies baseline / current / diff of every CHANGED snapshot from the suite's compare output and writes index.html + index.md.
Never touches baselines. Usage: python build_visual_gallery.py <suite_dir> <out_dir>"""
import glob, json, os, shutil, sys
from PIL import Image
MAXW = int(os.environ.get('GALLERY_MAXW', '0'))  # 0 = full-size PNG copies; >0 = JPEG downscaled to this width

suite, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
rows = []
for cj in sorted(glob.glob(os.path.join(suite, "*", "suite-*", "compare", "compare.json"))):
    d = json.load(open(cj, encoding="utf-8"))
    if d.get("verdict") != "FAIL":
        continue
    sc = d["scenario"]
    cdir = os.path.dirname(cj)
    shots = []
    for s in d.get("snapshots", []):
        if s.get("status") == "SAME" or s.get("hashEqual"):
            continue
        name = s["name"]
        item = {"name": name, "ssim": s.get("ssim"), "files": {}}
        for kind in ("baseline", "run", "diff"):
            src = os.path.join(cdir, "img", f"{name}.{kind}.png")
            if os.path.exists(src):
                dst_dir = os.path.join(out, sc)
                os.makedirs(dst_dir, exist_ok=True)
                if MAXW:
                    im = Image.open(src).convert("RGB")
                    if im.width > MAXW:
                        im = im.resize((MAXW, round(im.height * MAXW / im.width)), Image.LANCZOS)
                    dst = os.path.join(dst_dir, f"{name}.{kind}.jpg")
                    im.save(dst, quality=82)
                    item["files"][kind] = f"{sc}/{name}.{kind}.jpg"
                else:
                    shutil.copy(src, os.path.join(dst_dir, f"{name}.{kind}.png"))
                    item["files"][kind] = f"{sc}/{name}.{kind}.png"
        shots.append(item)
    rows.append({"scenario": sc, "failures": d.get("failures", []), "shots": shots})

with open(os.path.join(out, "index.md"), "w", encoding="utf-8") as f:
    f.write(f"# Divergências visuais ({len(rows)} cenários)\n\nBaseline | atual | diff por snapshot alterado. Nada foi aprovado.\n\n")
    for r in rows:
        f.write(f"## {r['scenario']}\n")
        for s in r["shots"]:
            f.write(f"- `{s['name']}` SSIM {s['ssim']}\n")
        f.write("\n")
with open(os.path.join(out, "index.html"), "w", encoding="utf-8") as f:
    f.write("<!doctype html><meta charset=utf-8><title>Divergências visuais V0.4</title>"
            "<style>body{background:#111;color:#ddd;font:14px sans-serif}img{max-width:32%;border:1px solid #444}h2{margin-top:2em}</style>"
            f"<h1>Divergências visuais ({len(rows)} cenários) — baseline | atual | diff</h1><p>Nada foi aprovado ou sobrescrito.</p>")
    for r in rows:
        f.write(f"<h2>{r['scenario']}</h2>")
        for s in r["shots"]:
            f.write(f"<p><b>{s['name']}</b> — SSIM {s['ssim']}</p>")
            for kind in ("baseline", "run", "diff"):
                if kind in s["files"]:
                    f.write(f"<img src='{s['files'][kind]}' title='{kind}'>")
print(len(rows), "scenarios,", sum(len(r["shots"]) for r in rows), "snapshots")
