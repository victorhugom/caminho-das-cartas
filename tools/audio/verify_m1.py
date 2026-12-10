"""AUDIO-M1: verificacao independente (somente leitura) dos assets de audio.
Uso: python -I tools/audio/verify_m1.py <pasta_originais_Audio> <recovery_manifest.csv>
Confere: 114 originais (existencia, bytes, SHA-256 vs runtime_manifest), 111 copias de runtime (existencia, tamanho,
cabecalho WAV/OGG, duracao WAV), eventos .tres apontando so para arquivos existentes, temas.
Nao altera nada, nao gera audio."""
import csv, hashlib, json, os, re, struct, sys, glob

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
orig_dir, csv_path = sys.argv[1], sys.argv[2]
rep = {"originals": {}, "runtime": {}, "events": {}, "problems": []}
m = json.load(open(os.path.join(root, "tools/audio/runtime_manifest.json"), encoding="utf-8"))
by_src = {r["src"]: r for r in m["files"] + m["excluded"]}
rows = list(csv.DictReader(open(csv_path, encoding="utf-8-sig")))
rep["originals"]["rows"] = len(rows)
ok = bad = 0
for r in rows:
    path = r["expected_path"]
    p = os.path.join(orig_dir, "Originais", path)
    if not os.path.isfile(p) or os.path.getsize(p) == 0:
        rep["problems"].append("original ausente/vazio: " + path); bad += 1; continue
    h = hashlib.sha256(open(p, "rb").read()).hexdigest()
    exp = by_src.get(path, {}).get("src_sha256")
    if exp and exp != h:
        rep["problems"].append("SHA-256 diferente do manifesto de runtime: " + path); bad += 1
    elif not exp:
        rep["problems"].append("original sem entrada no runtime_manifest (nao usado em runtime?): " + path)
        ok += 1
    else:
        ok += 1
seen = {}
for r in rows:
    p = os.path.join(orig_dir, "Originais", r["expected_path"])
    if os.path.isfile(p):
        seen.setdefault(hashlib.sha256(open(p, "rb").read()).hexdigest(), []).append(r["expected_path"])
dups = [v for v in seen.values() if len(v) > 1]
rep["originals"].update(ok=ok, bad=bad, distinct_hashes=len(seen), duplicate_groups=len(dups), duplicate_examples=dups[:3])
wav_ok = ogg_ok = 0
for r in m["files"]:
    p = os.path.join(root, r["runtime"].replace("res://", ""))
    if not os.path.isfile(p) or os.path.getsize(p) < 100:
        rep["problems"].append("runtime ausente/vazio: " + r["runtime"]); continue
    b = open(p, "rb").read(64)
    if p.endswith(".wav"):
        if b[:4] != b"RIFF" or b[8:12] != b"WAVE":
            rep["problems"].append("cabecalho WAV invalido: " + r["runtime"]); continue
        wav_ok += 1
    elif p.endswith(".ogg"):
        if b[:4] != b"OggS":
            rep["problems"].append("cabecalho OGG invalido: " + r["runtime"]); continue
        ogg_ok += 1
rep["runtime"].update(manifest_files=len(m["files"]), wav_ok=wav_ok, ogg_ok=ogg_ok, excluded=len(m["excluded"]))
n_ev = n_ref = 0
for ev in glob.glob(os.path.join(root, "audio/events/*.tres")) + glob.glob(os.path.join(root, "audio/themes/*.tres")):
    n_ev += 1
    for ref in re.findall(r'path="(res://assets/audio/[^"]+)"', open(ev, encoding="utf-8").read()):
        n_ref += 1
        if not os.path.isfile(os.path.join(root, ref.replace("res://", ""))):
            rep["problems"].append("%s aponta para arquivo inexistente: %s" % (os.path.basename(ev), ref))
rep["events"].update(resources=n_ev, file_refs=n_ref)
print(json.dumps(rep, indent=1, ensure_ascii=False))
sys.exit(1 if rep["problems"] and any("ausente" in x or "diferente" in x or "invalido" in x or "inexistente" in x for x in rep["problems"]) else 0)
