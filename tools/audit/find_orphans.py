"""Static reachability audit of the Godot project (Consolidation V0.3). Read-only: prints a manifest, deletes nothing.

Roots: project.godot (main scene, autoloads, settings), every `*.gd` outside tests/tools/addons that is reachable, and
every file under directories that the game scans at run time (DirAccess / ResourceLoader of a folder).
A file is "unreferenced" when no reachable text file mentions its res:// path or its uid. This is a CANDIDATE list:
dynamic paths (`"res://x/%s.txt" % id`) are matched by prefix/suffix patterns and folders scanned at run time are
treated as roots, but a human must still confirm each removal.

usage: python -I tools/audit/find_orphans.py [--json out.json]
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SKIP_DIRS = {".git", ".godot", ".import", "reports", "node_modules", "baselines", ".drive_stage_tmp"}
TEXT_EXT = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".json", ".md", ".shader", ".gdshader", ".gdshaderinc", ".txt", ".csv", ".ps1", ".mjs", ".py"}
ASSET_EXT = {".png", ".jpg", ".jpeg", ".webp", ".svg", ".wav", ".mp3", ".ogg", ".ttf", ".otf", ".tres", ".tscn", ".gd", ".gdshader", ".txt", ".res", ".atlas", ".aseprite"}
# code under these folders is tooling/tests: it is not "the game", so a reference from it does not keep a file alive
NON_GAME = ("tests/", "tools/", "docs/", "addons/gdUnit4/", "addons/godot_mcp/")


def rel(p):
    return os.path.relpath(p, ROOT).replace("\\", "/")


def walk():
    for d, dirs, files in os.walk(ROOT):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        for f in files:
            yield os.path.join(d, f)


def read(p):
    try:
        with open(p, encoding="utf-8", errors="ignore") as fh:
            return fh.read()
    except OSError:
        return ""


def main():
    files = [rel(p) for p in walk()]
    fileset = set(files)
    uid_to_path = {}
    for f in files:
        if f.endswith(".uid"):
            uid = read(os.path.join(ROOT, f)).strip()
            if uid:
                uid_to_path[uid] = f[:-4]
        elif f.endswith(".import"):
            m = re.search(r'^uid="(uid://[^"]+)"', read(os.path.join(ROOT, f)), re.M)
            if m:
                uid_to_path[m.group(1)] = f[:-7]
        elif f.endswith((".tscn", ".tres")):
            m = re.match(r'\[gd_(?:scene|resource)[^\]]*uid="(uid://[^"]+)"', read(os.path.join(ROOT, f)))
            if m:
                uid_to_path[m.group(1)] = f
    text = {f: read(os.path.join(ROOT, f)) for f in files if os.path.splitext(f)[1] in TEXT_EXT}
    game_text = {f: t for f, t in text.items() if not f.startswith(NON_GAME) and not f.endswith(".md")}

    def refs_of(t):
        out = set()
        for m in re.finditer(r'res://([^"\'\s\)\]\}%]+)', t):
            out.add(m.group(1).rstrip("\\,.;:"))
        for m in re.finditer(r"uid://[a-z0-9]+", t):
            p = uid_to_path.get(m.group(0))
            if p:
                out.add(p)
        return out

    # dynamic references. (1) format strings "res://a/%s/b.png" -> a regex over file paths. (2) a folder opened with
    # DirAccess / get_files_at / list_dir keeps its whole subtree. (3) a folder constant ending in "/" or a literal
    # followed by `+` is a prefix: every file below it is kept (cannot know which ids are built at run time).
    dyn_patterns = []
    dyn_dirs = set()
    fmt = re.compile(r'"res://([^"\n]*%[sd][^"\n]*)"')
    opened = re.compile(r'(?:DirAccess\.open|get_files_at|get_directories_at|list_dir|dir_contents)\s*\(\s*"res://([^"]+)"')
    prefix = re.compile(r'"res://([^"\n%]+/)"\s*(?:\+|%|\))')
    const_dir = re.compile(r'(?:const|var)\s+\w+\s*:?=\s*"res://([^"\n%]+/)"')
    for f, t in game_text.items():
        for m in fmt.finditer(t):
            rx = re.escape(m.group(1)).replace("%s", "[^/]*").replace("%d", "[0-9]*").replace("\%s", "[^/]*")
            dyn_patterns.append(re.compile("^" + rx + "$"))
        for rx in (opened, prefix, const_dir):
            for m in rx.finditer(t):
                dyn_dirs.add(m.group(1).rstrip("/"))

    reach = set()
    queue = ["project.godot"]
    for f in files:  # run-time scanned folders / format strings are roots (their own references must be followed too)
        if any(f.startswith(d + "/") for d in dyn_dirs) or any(p.match(f) for p in dyn_patterns):
            queue.append(f)
    seen_text = set()
    while queue:
        f = queue.pop()
        if f in seen_text:
            continue
        seen_text.add(f)
        reach.add(f)
        t = text.get(f)
        if t is None:
            continue
        for r in refs_of(t):
            if r in fileset:
                reach.add(r)
                # an import sidecar keeps its asset alive and vice versa
                if r + ".import" in fileset:
                    reach.add(r + ".import")
                if os.path.splitext(r)[1] in (".gd", ".tscn", ".tres", ".gdshader", ".gdshaderinc") and r not in seen_text:
                    queue.append(r)
    # class_name scripts are reachable by NAME (not by path): a script whose class_name is used by reachable game code
    classes = {}
    for f, t in text.items():
        if f.endswith(".gd"):
            m = re.search(r"^class_name\s+(\w+)", t, re.M)
            if m:
                classes[m.group(1)] = f
    changed = True
    while changed:
        changed = False
        for name, f in classes.items():
            if f in reach or f.startswith(NON_GAME):
                continue
            pat = re.compile(r"\b%s\b" % re.escape(name))
            for g in list(reach):
                if g != f and g in game_text and g.endswith((".gd", ".tscn", ".tres")) and pat.search(game_text[g]):
                    reach.add(f)
                    queue.append(f)
                    changed = True
                    break
        while queue:
            f = queue.pop()
            if f in seen_text:
                continue
            seen_text.add(f)
            for r in refs_of(text.get(f, "")):
                if r in fileset and r not in reach:
                    reach.add(r)
                    if r + ".import" in fileset:
                        reach.add(r + ".import")
                    if os.path.splitext(r)[1] in (".gd", ".tscn", ".tres", ".gdshader") and r not in seen_text:
                        queue.append(r)
                    changed = True
    # dynamically scanned / formatted folders keep their contents alive
    for f in files:
        if any(f.startswith(d + "/") for d in dyn_dirs) or any(p.match(f) for p in dyn_patterns):
            reach.add(f)
            reach.add(f + ".import")
    # sidecars
    for f in files:
        if f.endswith(".uid") and f[:-4] in reach:
            reach.add(f)
    result = {"unreferenced": [], "junk": [], "by_ext": {}}
    for f in sorted(files):
        if f.startswith(NON_GAME) or f.endswith(".import") or f.endswith(".uid") or f in reach:
            continue
        ext = os.path.splitext(f)[1].lower()
        if ext == ".tmp":
            result["junk"].append(f)
            continue
        if f.startswith(("addons/",)) or f.startswith(".") or ext in (".md", ".ps1", ".py", ".mjs", ".json", ".cfg", ".txt", ".csv") and "/" not in f:
            continue
        if ext in ASSET_EXT or ext in (".gd", ".tscn"):
            size = os.path.getsize(os.path.join(ROOT, f))
            result["unreferenced"].append({"path": f, "bytes": size, "ext": ext})
            result["by_ext"][ext] = result["by_ext"].get(ext, 0) + size
    result["dynamic_dirs"] = sorted(dyn_dirs)
    result["dynamic_patterns"] = [p.pattern for p in dyn_patterns]
    out = None
    if "--json" in sys.argv:
        out = sys.argv[sys.argv.index("--json") + 1]
        with open(out, "w", encoding="utf-8") as fh:
            json.dump(result, fh, indent=1)
    total = sum(x["bytes"] for x in result["unreferenced"])
    print("tracked+untracked files scanned:", len(files), "| reachable:", len(reach))
    print("junk (*.tmp):", len(result["junk"]))
    print("unreferenced candidates:", len(result["unreferenced"]), "= %.1f MB" % (total / 1048576))
    for ext, b in sorted(result["by_ext"].items(), key=lambda kv: -kv[1]):
        print("  %-8s %8.2f MB" % (ext, b / 1048576))


if __name__ == "__main__":
    main()
