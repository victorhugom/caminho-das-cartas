"""Stabilisation V0.4: classifies the V0.3 orphan candidates (read-only, deletes nothing).

Input : the JSON written by find_orphans.py (--json). Output: a Markdown manifest + CSV.
Classes: production (a literal of its name/dir appears in shipped code or data), tests (only tests/tools mention it),
reserved (third-party libraries and assets kept for announced future work), obsolete? (nothing mentions it).
usage: python -I tools/audit/classify_orphans.py orphans.json out_dir
"""
import csv
import json
import os
import sys
from collections import Counter, defaultdict

ROOT = os.getcwd()
TEXT = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".json", ".gdshader", ".gdshaderinc", ".txt", ".csv", ".ps1", ".mjs", ".py"}
RESERVED_DIRS = ("assets/external_resources/",)  # third-party libraries (kenney prompts, card decks): kept on purpose


def load(paths):
    out = []
    for p in paths:
        try:
            out.append(open(p, encoding="utf-8", errors="ignore").read())
        except OSError:
            pass
    return "\n".join(out)


def cited(text, path):
    """Quoted file name ("x.png") or a res:// folder literal ending at the quote/slash: no loose substring matches."""
    base = os.path.basename(path)
    folder = os.path.dirname(path)
    return (
        f'"{base}"' in text
        or f"'{base}'" in text
        or f"res://{path}" in text
        or (folder != "" and (f'res://{folder}"' in text or f"res://{folder}/" in text))
    )


def main():
    cand = json.load(open(sys.argv[1], encoding="utf-8"))["unreferenced"]
    out_dir = sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    prod_files, test_files = [], []
    for base, dirs, files in os.walk(ROOT):
        rel = os.path.relpath(base, ROOT).replace("\\", "/")
        if rel.startswith((".git", ".godot", "addons", "docs", "reports")):
            dirs[:] = []
            continue
        for f in files:
            if os.path.splitext(f)[1] in TEXT:
                p = (rel + "/" + f).lstrip("./")
                (test_files if p.startswith(("tests/", "tools/")) else prod_files).append(os.path.join(base, f))
    prod, tests = load(prod_files), load(test_files)
    rows = []
    for c in cand:
        p = c["path"]
        base = os.path.basename(p)
        stem = os.path.splitext(base)[0]
        if p.endswith(".import") or p.endswith(".uid"):
            continue
        if p.startswith(RESERVED_DIRS):
            cls, why = "reserved", "third-party library kept whole (input prompts / card decks)"
        elif cited(prod, p):
            cls, why = "production", "its exact name or its folder is a quoted literal in shipped code/data (built at run time)"
        elif cited(tests, p):
            cls, why = "tests", "cited only by tests/tools"
        elif p.startswith("levels/_test/"):
            cls, why = "tests", "development playground"
        else:
            cls, why = "obsolete?", "no mention anywhere (needs director approval to delete)"
        rows.append((cls, p, c["bytes"], why))
    with open(os.path.join(out_dir, "orphan-classification.csv"), "w", newline="", encoding="utf-8") as fh:
        w = csv.writer(fh)
        w.writerow(["class", "path", "bytes", "reason"])
        w.writerows(sorted(rows))
    by = defaultdict(lambda: [0, 0])
    for cls, p, b, _ in rows:
        by[cls][0] += 1
        by[cls][1] += b
    groups = defaultdict(Counter)
    for cls, p, b, _ in rows:
        groups[cls]["/".join(p.split("/")[:3]) if p.startswith("assets/") else p] += b
    with open(os.path.join(out_dir, "orphan-classification.md"), "w", encoding="utf-8") as fh:
        fh.write("# Classificacao dos candidatos orfaos (nada foi excluido)\n\n| Classe | Arquivos | MB |\n|---|---|---|\n")
        for cls in ("production", "tests", "reserved", "obsolete?"):
            n, b = by.get(cls, [0, 0])
            fh.write(f"| {cls} | {n} | {b / 1048576:.2f} |\n")
        for cls in ("production", "tests", "reserved", "obsolete?"):
            fh.write(f"\n## {cls}\n\n")
            for k, b in groups[cls].most_common(60):
                n = sum(1 for r in rows if r[0] == cls and (r[1] == k or r[1].startswith(k + "/")))
                fh.write(f"- `{k}` - {n} arquivo(s), {b / 1024:.0f} KB\n")
    print({k: v for k, v in by.items()})


main()
