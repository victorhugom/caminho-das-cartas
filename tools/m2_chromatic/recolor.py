#!/usr/bin/env python3
"""Deterministic, non-destructive palette swap for ONE world (M2 chromatic adaptation).

  python -I tools/m2_chromatic/recolor.py [--map vazio_lobby_map.json] [--package <dir of EP01_Vazio_Palette_Package>] [--out <dir>]
                                          [--install] [--with-poc-alternatives]

  --install               also copies the verified output into assets/world/void_c2/ (the production atlases Godot imports; the
                          copy is byte-identical to <out>/vazio_poc/, and the original atlases are never written)
  --with-poc-alternatives also writes the vegetation alternatives V0-V3 (comparison only, NOT used by the game)

Rules: per-atlas colour LUT from an explicit map (never a global/hue shift); alpha, size and every unlisted colour stay
byte-identical; no resampling (pixel-by-pixel lookup); originals are only READ (sha256 checked before and after);
every target colour must exist in the official package under the declared id(s). Writes <out>/<set>/*.png and manifest.json.
Needs Pillow. Run with python -I.
"""
import argparse, hashlib, json, os, shutil, sys
from collections import Counter
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
INSTALL_DIR = "assets/world/void_c2/"
DEFAULT_PKG = r"D:\Dev\Gamedev\_tools\omdc-palette-package\EP01_Vazio_Palette_Package_v1.0"


def sha(path):
    with open(path, "rb") as f:
        return hashlib.sha256(f.read()).hexdigest()


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def load_package(pkg_dir):
    p = os.path.join(pkg_dir, "paleta_vazio_ep01.json")
    data = json.load(open(p, encoding="utf-8"))
    by_id = {c["id"]: c["hex"].upper() for g in data["grupos"].values() for c in g["cores"]}
    return by_id, sha(p)


def rel_out(path):
    try:
        return os.path.relpath(path, ROOT).replace("\\", "/")
    except ValueError:  # another drive (e.g. a temp dir)
        return path.replace("\\", "/")


def check_targets(rows, by_id):
    """Every target must be a colour of the official package under each declared id."""
    for r in rows:
        for pid in r["pkg"]:
            if pid not in by_id:
                sys.exit(f"map error: package id {pid} does not exist")
            if by_id[pid] != r["to"].upper():
                sys.exit(f"map error: {pid} is {by_id[pid]} in the package, not {r['to']}")


def apply_lut(src, dst, lut):
    im = Image.open(src).convert("RGBA")
    px = im.load()
    w, h = im.size
    out = Image.new("RGBA", (w, h))
    po = out.load()
    changed = Counter()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            t = lut.get((r, g, b))
            if t is not None and a > 0:
                po[x, y] = (*t, a)
                changed[(r, g, b)] += 1
            else:
                po[x, y] = (r, g, b, a)
    assert out.size == im.size and list(out.getchannel("A").getdata()) == list(im.getchannel("A").getdata()), "alpha/size changed"
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    out.save(dst, optimize=False)
    return changed, Counter(px[x, y][:3] for y in range(h) for x in range(w) if px[x, y][3] > 0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--map", default=os.path.join(HERE, "vazio_lobby_map.json"))
    ap.add_argument("--package", default=os.environ.get("OMDC_PALETTE_PACKAGE", DEFAULT_PKG))
    ap.add_argument("--out", default=os.path.join(HERE, "out"))
    ap.add_argument("--install", action="store_true")
    ap.add_argument("--with-poc-alternatives", action="store_true")
    a = ap.parse_args()
    cfg = json.load(open(a.map, encoding="utf-8"))
    by_id, pkg_sha = load_package(a.package)
    manifest = {"world": cfg["world"], "map": os.path.basename(a.map), "map_sha256": sha(a.map),
                "package": cfg["package"], "package_palette_json_sha256": pkg_sha, "sets": {}, "originals": {}}
    before = {}
    # main recolor ---------------------------------------------------------------------------------
    for cat in cfg["categories"].values():
        check_targets(cat["rows"], by_id)
    sets = {"vazio_poc": {}}
    for rel, spec in cfg["atlases"].items():
        src = os.path.join(ROOT, rel)
        before[rel] = sha(src)
        rows = cfg["categories"][spec["category"]]["rows"]
        lut = {rgb(r["from"]): rgb(r["to"]) for r in rows}
        dst = os.path.join(a.out, "vazio_poc", spec["out"])
        changed, present = apply_lut(src, dst, lut)
        merged = Counter(r["to"].upper() for r in rows)
        sets["vazio_poc"][rel] = {
            "category": spec["category"], "output": rel_out(dst), "output_sha256": sha(dst),
            "pixels_changed": sum(changed.values()),
            "rows": [{"from": r["from"], "to": r["to"], "pkg": r["pkg"], "pixels": changed.get(rgb(r["from"]), 0)} for r in rows],
            "unmapped_colours_kept_identical": len([c for c in present if c not in lut]),
            "mapped_rows_absent_from_this_atlas": [r["from"] for r in rows if rgb(r["from"]) not in present],
            "tones_merged_into_one_target": {k: v for k, v in merged.items() if v > 1},
        }
    # vegetation alternatives (separate, never part of the main set) ---------------------------------
    va = cfg["vegetation_alternatives"]
    for name in [k for k in va if k.startswith("V") and a.with_poc_alternatives]:
        spec = va[name]
        lut = {rgb(k): rgb(v) for k, v in spec.items() if k.startswith("#")}
        for pid_hex in lut.values():
            if "#%02X%02X%02X" % pid_hex not in by_id.values():
                sys.exit(f"{name}: target #%02X%02X%02X not in the package" % pid_hex)
        for tex in va["targets"]:
            src = os.path.join(ROOT, "assets", "world", tex)
            before["assets/world/" + tex] = sha(src)
            dst = os.path.join(a.out, "veg_" + name.split("_")[0], tex)
            changed, _ = apply_lut(src, dst, lut)
            sets.setdefault("veg_" + name.split("_")[0], {})["assets/world/" + tex] = {
                "output": rel_out(dst), "output_sha256": sha(dst),
                "pixels_changed": sum(changed.values()), "pkg": spec.get("pkg", []), "why": spec.get("why", "")}
    manifest["sets"] = sets
    # originals must be untouched -----------------------------------------------------------------
    for rel, h in before.items():
        assert sha(os.path.join(ROOT, rel)) == h, f"ORIGINAL CHANGED: {rel}"
        manifest["originals"][rel] = h
    open(os.path.join(a.out, ".gdignore"), "w").close()
    if a.install:
        dst_dir = os.path.join(ROOT, INSTALL_DIR)
        os.makedirs(dst_dir, exist_ok=True)
        for rel, st in sets["vazio_poc"].items():
            src = os.path.join(a.out, "vazio_poc", cfg["atlases"][rel]["out"])
            dst = os.path.join(dst_dir, cfg["atlases"][rel]["out"])
            shutil.copyfile(src, dst)
            assert sha(dst) == st["output_sha256"], f"install copy differs: {dst}"
            st["installed_as"] = INSTALL_DIR + cfg["atlases"][rel]["out"]
    with open(os.path.join(a.out, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2, ensure_ascii=False)
        f.write("\n")
    for s, files in sets.items():
        for rel, st in files.items():
            print(f"{s:10} {rel:38} changed={st['pixels_changed']:7d} -> {st['output']}")
    print("originals unchanged:", len(before), "files verified (sha256)")


if __name__ == "__main__":
    main()
