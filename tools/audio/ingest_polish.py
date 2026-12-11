"""Audio Polish V0.2/V0.3: confere os binarios recuperados do ElevenLabs contra o manifesto de 37 takes e prepara as
copias de runtime. NAO gera audio, NAO acessa a rede, NAO altera originais.
Uso: python -I tools/audio/ingest_polish.py <manifesto.csv> <pasta_originais> <pasta_saida> [--revision V03|V02|all]
  <pasta_originais> contem os MP3 (qualquer subpasta); o arquivo e achado pelo nome-base de `original_path_proposed`.
  <pasta_saida> recebe: manifesto_verificado.csv (hash, codec, duracao, taxa, canais, pico, status) e runtime/*.wav
  (PCM 16 bit, 44,1 kHz, mono, SEM normalizacao nem compressao; so conversao de formato).
Saida de processo: 0 = todos os takes pedidos verificados; 2 = algum ausente/invalido (nada e fabricado)."""
import csv, hashlib, json, os, subprocess, sys, re

def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")

def probe(path):
    r = run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name,sample_rate,channels:format=duration",
             "-of", "json", path])
    if r.returncode != 0:
        return None
    j = json.loads(r.stdout or "{}")
    st = (j.get("streams") or [{}])[0]
    return {"codec": st.get("codec_name", ""), "sr": st.get("sample_rate", ""), "ch": st.get("channels", ""),
            "dur": float(j.get("format", {}).get("duration", 0) or 0)}

def full_decode_ok(path):
    return run(["ffmpeg", "-v", "error", "-i", path, "-f", "null", "-"]).stderr.strip() == ""

def peak_db(path):
    r = run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"])
    m = re.search(r"max_volume:\s*(-?[\d.]+) dB", r.stderr)
    return float(m.group(1)) if m else None

def main():
    if len(sys.argv) < 4:
        print(__doc__); return 1
    manifest, src, out = sys.argv[1:4]
    rev = sys.argv[sys.argv.index("--revision") + 1] if "--revision" in sys.argv else "V03"
    rows = [r for r in csv.DictReader(open(manifest, encoding="utf-8-sig")) if rev == "all" or r["revision"] == rev]
    found = {}
    for d, _, files in os.walk(src):
        for f in files:
            found.setdefault(f.lower(), os.path.join(d, f))
    os.makedirs(os.path.join(out, "runtime"), exist_ok=True)
    result, bad = [], 0
    for r in rows:
        name = os.path.basename(r["original_path_proposed"])
        p = found.get(name.lower())
        row = dict(r)
        if not p or os.path.getsize(p) == 0:
            row.update(binary_verified="MISSING", notes=(r["notes"] + " | binario nao recuperado").strip(" |"))
            bad += 1; result.append(row); continue
        info = probe(p)
        if info is None or not full_decode_ok(p):
            row.update(binary_verified="INVALID", notes=(r["notes"] + " | falha de decodificacao").strip(" |"))
            bad += 1; result.append(row); continue
        h = hashlib.sha256(open(p, "rb").read()).hexdigest()
        pk = peak_db(p)
        wav = os.path.join(out, "runtime", os.path.splitext(name)[0] + ".wav")
        cv = run(["ffmpeg", "-y", "-v", "error", "-i", p, "-ac", "1", "-ar", "44100", "-sample_fmt", "s16", wav])
        flags = []
        if pk is not None and pk >= -0.1:
            flags.append("pico %.1f dBFS: possivel clipping, escutar" % pk)
        if cv.returncode != 0:
            flags.append("conversao para WAV falhou"); bad += 1
        row.update(binary_verified="yes" if cv.returncode == 0 else "INVALID", sha256_original=h,
                   measured_duration_s="%.3f" % info["dur"],
                   codec_original="%s %s Hz %s ch" % (info["codec"], info["sr"], info["ch"]),
                   notes=(r["notes"] + " | pico %.2f dBFS" % pk + (" | " + "; ".join(flags) if flags else "")).strip(" |")
                   if pk is not None else r["notes"])
        result.append(row)
    cols = list(rows[0].keys()) if rows else []
    with open(os.path.join(out, "manifesto_verificado.csv"), "w", newline="", encoding="utf-8-sig") as f:
        w = csv.DictWriter(f, fieldnames=cols); w.writeheader(); w.writerows(result)
    ok = sum(1 for r in result if r["binary_verified"] == "yes")
    print("INGEST %s: %d verificados, %d ausentes/invalidos de %d" % (rev, ok, len(result) - ok, len(result)))
    for r in result:
        if r["binary_verified"] != "yes":
            print("  %s %s -> %s" % (r["event_id"], os.path.basename(r["original_path_proposed"]), r["binary_verified"]))
    return 0 if bad == 0 else 2

sys.exit(main())
