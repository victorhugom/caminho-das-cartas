"""Stabilisation V0.4: one contact sheet per FAILED visual scenario (baseline | current | diff of the 2 most divergent snapshots).
Read-only on the suite output; never approves or rewrites a baseline. Usage: python build_visual_sheets.py <suite_dir> <out_dir>"""
import glob, json, os, sys
from PIL import Image, ImageDraw

suite, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
W = 480
md = ["# Divergências visuais — baseline | atual | diff\n",
      "Cada imagem traz os 2 snapshots mais divergentes (menor SSIM) do cenário: baseline aprovado, execução atual e diferença. "
      "**Nada foi aprovado nem sobrescrito.** Classificação: `docs/consolidation-v03/visual-classification.md`.\n"]
n = 0
for cj in sorted(glob.glob(os.path.join(suite, "*", "suite-*", "compare", "compare.json"))):
    d = json.load(open(cj, encoding="utf-8"))
    if d.get("verdict") != "FAIL":
        continue
    sc, cdir = d["scenario"], os.path.dirname(cj)
    shots = sorted([s for s in d["snapshots"] if not s.get("hashEqual")], key=lambda s: s.get("ssim") or 1)
    rows = []
    for s in shots[:2]:
        ims = []
        for k in ("baseline", "run", "diff"):
            p = os.path.join(cdir, "img", f"{s['name']}.{k}.png")
            if not os.path.exists(p):
                break
            im = Image.open(p).convert("RGB")
            ims.append(im.resize((W, round(im.height * W / im.width)), Image.LANCZOS))
        if len(ims) == 3:
            rows.append((s, ims))
    if not rows:
        continue
    sheet = Image.new("RGB", (W * 3 + 8, sum(r[1][0].height + 18 for r in rows)), (17, 17, 17))
    dr, y = ImageDraw.Draw(sheet), 0
    for s, ims in rows:
        dr.text((4, y + 3), f"{sc} / {s['name']}  SSIM {s['ssim']:.4f}   [baseline | atual | diff]", fill=(230, 230, 230))
        y += 18
        for i, im in enumerate(ims):
            sheet.paste(im, (i * (W + 4), y))
        y += ims[0].height
    sheet.save(os.path.join(out, f"{sc}.jpg"), quality=80)
    n += 1
    md.append(f"## {sc}\n![{sc}]({sc}.jpg)\n")
    md.append("Snapshots alterados: " + ", ".join(f"`{s['name']}` ({s['ssim']:.3f})" for s in shots) + "\n")
open(os.path.join(out, "README.md"), "w", encoding="utf-8").write("\n".join(md))
print(n, "sheets")
