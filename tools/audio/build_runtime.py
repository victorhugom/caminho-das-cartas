"""Gera as COPIAS DE RUNTIME do audio (Sprint 11) a partir dos originais verificados. Nunca toca nos originais.

Uso:  python -I tools/audio/build_runtime.py <pasta Audio/ extraida fora de res://> [--out assets/audio]
Regras (docs/audio.md): sem normalizacao indiscriminada; so (1) remove DC, (2) apara silencio inicial > 3 ms, (3) fade curto no
fim (corte seco de MP3), (4) iguala APENAS takes do mesmo evento (+-6 dB, nunca entre eventos), (5) teto de pico verdadeiro
-1,0 dBTP por ATENUACAO. SFX curtos (<= 1,2 s) -> WAV 16 bit mono 48 kHz; longos -> WAV estereo; musica/ambiente -> OGG q6.
Saidas: <out>/..., tools/audio/runtime_manifest.json (analise + decisoes por arquivo).
"""
import csv, json, os, subprocess, sys, wave
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import audiolib as L

SR = L.SR
CEIL_DB = -1.0
MONO_MAX_S = 1.2
MIN_ACTIVE_RMS = -40.0   # take mais baixo que isto e "fraco" (candidato a exclusao)
MAX_BOOST_DB = 15.0


def write_wav(path, a):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    pcm = np.clip(np.round(a * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(a.shape[1]); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())


def write_ogg(path, a, q="6"):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    f32 = np.ascontiguousarray(a, dtype="<f4").tobytes()
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(a.shape[1]), "-i", "-",
                    "-c:a", "libvorbis", "-q:a", q, path], input=f32, check=True)


def clean(a):
    """DC fora, silencio inicial > 3 ms aparado (2 ms de pre-roll), microfade de entrada se a 1a amostra nao e ~0."""
    a = a - np.mean(a, axis=0, keepdims=True) if abs(L.dc_offset(a)) > 0.002 else a
    m = np.max(np.abs(a), axis=1)
    idx = np.nonzero(m > 10 ** (-48 / 20))[0]
    start = int(idx[0]) if len(idx) else 0
    cut = max(0, start - int(0.002 * SR)) if start > int(0.003 * SR) else 0
    a = a[cut:].copy()
    n = int(0.001 * SR)
    a[:n] *= np.linspace(0, 1, n)[:, None]
    return a, cut / SR * 1000.0


def tail_fade(a, ms):
    n = min(len(a), int(ms / 1000 * SR))
    a = a.copy()
    a[-n:] *= (np.cos(np.linspace(0, np.pi / 2, n)) ** 2)[:, None]
    return a


def loop_seam_error(a, s, e, w=0.05):
    """Descontinuidade na emenda (fim -> inicio do laco): salto de amostra + diferenca de inclinacao (0 = perfeito)."""
    n = int(w * SR)
    x = np.concatenate([a[e - n:e], a[s:s + n]]).mean(1)
    return float(abs(x[n] - x[n - 1]) + abs((x[n] - x[n - 2]) - (x[n - 1] - x[n - 3])) * 0.5)


def crossfade_loop(a, s, e, xf):
    """Laco [s, e) com a ultima `xf` s misturada (potencia constante) com o material que ANTECEDE o inicio (a[s-xf:s])."""
    n = int(xf * SR)
    body = a[s:e].copy()
    t = np.linspace(0, np.pi / 2, n)[:, None]
    body[-n:] = body[-n:] * np.cos(t) + a[s - n:s] * np.sin(t)
    return body


def best_pair(a, s0, e0, span=0.5):
    """Refina inicio/fim (+-span s, passos de 5 ms) pela menor descontinuidade (cruzamentos por zero favorecidos)."""
    best = (1e9, s0, e0)
    step = int(0.005 * SR)
    for ds in range(-int(span * SR), int(span * SR) + 1, step):
        for de in range(-int(span * SR), int(span * SR) + 1, step):
            s, e = s0 + ds, e0 + de
            if s < int(0.5 * SR) or e > len(a) - 1:
                continue
            err = loop_seam_error(a, s, e)
            if err < best[0]:
                best = (err, s, e)
    return best


def main():
    src = sys.argv[1].rstrip("/\\")
    out = "assets/audio"
    if "--out" in sys.argv:
        out = sys.argv[sys.argv.index("--out") + 1]
    rows = list(csv.DictReader(open(os.path.join(src, "manifesto_audio_verificado.csv"), encoding="utf-8")))
    events: dict[str, list] = {}
    for r in rows:
        events.setdefault(r["asset"], []).append(r)
    manifest = {"files": [], "loops": {}, "excluded": []}
    for asset, takes in events.items():
        kind = "music" if asset.startswith("MUS") else "ambience" if asset.startswith("AMB") else "sfx"
        decoded = []
        for r in takes:
            raw = L.decode(os.path.join(src, "Originais", r["path"]))
            decoded.append((r, raw))
        if kind == "sfx":
            _build_sfx(asset, decoded, out, manifest)
        else:
            _build_long(asset, decoded[0], out, manifest, kind)
    json.dump(manifest, open(os.path.join(os.path.dirname(__file__), "runtime_manifest.json"), "w", encoding="utf-8"), indent=1)
    print("runtime files:", len(manifest["files"]), "excluded:", len(manifest["excluded"]))


def _build_sfx(asset, decoded, out, manifest):
    prepared = []
    for r, raw in decoded:
        a, cut_ms = clean(raw)
        prepared.append((r, raw, a, cut_ms, L.active_rms_db(a)))
    healthy = [p[4] for p in prepared if p[4] >= MIN_ACTIVE_RMS]
    target = float(np.median(healthy)) if healthy else None
    for r, raw, a, cut_ms, rms in prepared:
        name = os.path.splitext(os.path.basename(r["path"]))[0]
        category = r["path"].split("/")[1].lower() if "/" in r["path"] else "misc"
        entry = {"asset": asset, "name": name, "src": r["path"], "src_sha256": r["sha256"], "lead_trim_ms": round(cut_ms, 1),
                 "orig_sample_peak_db": round(L.sample_peak_db(raw), 1), "orig_true_peak_db": round(L.true_peak_db(raw), 1),
                 "orig_active_rms_db": round(rms, 1), "orig_tail_ms": round(L.tail_ms(raw)), "orig_side_db": round(L.side_ratio_db(raw), 1),
                 "notes": []}
        if raw.max() > 1.0 or raw.min() < -1.0:
            entry["notes"].append("decodificado acima de 0 dBFS (excederia 16 bit): resolvido pelo teto de pico")
        if target is None:
            want = -23.0   # evento sem nenhum take saudavel: leva o melhor ao nivel tipico de um SFX de interface
            gain = min(want - rms, 24.0)
            entry["notes"].append("evento inteiro muito fraco: ganho %+.1f dB aplicado, CONFERIR NA ESCUTA (ruido de MP3 sobe junto)" % gain)
        else:
            gain = float(np.clip(target - rms, -6.0, MAX_BOOST_DB))
            if target - rms > MAX_BOOST_DB + 0.01 or rms < MIN_ACTIVE_RMS:
                entry["excluded"] = "take %.0f dB abaixo do nivel do evento (precisaria de %+.0f dB): nao ativado" % (rms, target - rms)
                manifest["excluded"].append(entry)
                continue
        a = a * (10 ** (gain / 20))
        a = tail_fade(a, 12 if (len(a) / SR) <= 0.6 else 40)
        tp = L.true_peak_db(a)
        if tp > CEIL_DB:
            g = CEIL_DB - tp
            a = a * (10 ** (g / 20)); gain += g
            entry["notes"].append("teto %.1f dBTP: atenuado %.1f dB" % (CEIL_DB, g))
        dur = len(a) / SR
        mono = dur <= MONO_MAX_S
        if mono:
            mid = a.mean(1, keepdims=True)
            loss = L.db(np.sqrt(np.mean(mid ** 2))) - L.db(np.sqrt(np.mean(a ** 2)))
            if loss < -4.0:
                entry["notes"].append("mono perde %.1f dB (fase): mantido ESTEREO" % loss)
                mono = False
            else:
                a = mid
        if a.shape[1] == 1 and False:
            pass
        arr = a if a.shape[1] == 2 else np.repeat(a, 1, axis=1)
        rel = "sfx/%s/%s.wav" % (category, name)
        write_wav(os.path.join(out, rel), arr)
        entry.update({"runtime": "res://%s/%s" % (out, rel), "gain_db": round(gain, 1), "channels": arr.shape[1],
                      "duration": round(dur, 3), "final_true_peak_db": round(L.true_peak_db(a), 1)})
        manifest["files"].append(entry)


def _build_long(asset, item, out, manifest, kind):
    r, raw = item
    name = os.path.splitext(os.path.basename(r["path"]))[0]
    a = raw
    entry = {"asset": asset, "name": name, "src": r["path"], "src_sha256": r["sha256"], "notes": [],
             "orig_true_peak_db": round(L.true_peak_db(raw), 1), "orig_active_rms_db": round(L.active_rms_db(raw), 1)}
    loop = None
    if asset == "AMB_001":
        # laco: fim ~12,0 s de menor descontinuidade contra a cabeca; ultimos 0,5 s misturados (potencia constante) com
        # a[0:0,5 s]; o laco recomeca em 0,5 s, logo o material seguinte ao fim e a continuacao natural da cabeca.
        xf = 0.5
        best = (1e9, int(12.0 * SR))
        for e in range(int(11.95 * SR), int(12.04 * SR)):
            err = loop_seam_error(a, 0, e)
            if err < best[0]:
                best = (err, e)
        err, e = best
        n = int(xf * SR); t = np.linspace(0, np.pi / 2, n)[:, None]
        body = a[:e].copy()
        body[-n:] = body[-n:] * np.cos(t) + a[:n] * np.sin(t)
        a = body[n:]
        entry["notes"].append("laco de %.3f s (original %.3f s) com crossfade de %.1f s; emenda nativa %.5f" % (len(a) / SR, e / SR, xf, err))
        loop = {"loop_offset": 0.0, "length": len(a) / SR, "seam_error": err}
    elif asset == "MUS_001":
        bar = 4 * 60.0 / 70.0
        s0, e0 = int(2 * bar * SR), int(14 * bar * SR)   # compassos 3..14 (tema estavel); 15-16 sao o fade final
        err, s, e = best_pair(a, s0, e0, 0.35)
        a = crossfade_loop(a, s, e, 0.45)
        a = a[:]  # o arquivo comeca em 0 (introducao) e laca de s em diante: ver loop_offset
        entry["notes"].append("70 BPM (compasso %.3f s); introducao 0..%.3f s; laco %.3f..%.3f s (12 compassos); fim com fade original NAO usado" % (bar, s / SR, s / SR, e / SR))
        full = np.concatenate([raw[:s], a])
        a = full
        loop = {"loop_offset": s / SR, "length": len(a) / SR, "seam_error": err, "bar_seconds": bar}
    elif asset == "MUS_002":
        s0, e0 = int(5.0 * SR), int(46.0 * SR)
        err, s, e = best_pair(a, s0, e0, 1.0)
        a = crossfade_loop(a, s, e, 0.8)
        a = np.concatenate([raw[:s], a])
        entry["notes"].append("BPM nao confirmado (periodo ~7,1 s); laco %.2f..%.2f s com crossfade 0,8 s" % (s / SR, e / SR))
        loop = {"loop_offset": s / SR, "length": len(a) / SR, "seam_error": err}
    elif asset == "MUS_003":
        a = tail_fade(a, 60)
        entry["notes"].append("reproducao unica, final definido (sem laco)")
    tp = L.true_peak_db(a)
    if tp > CEIL_DB:
        a = a * (10 ** ((CEIL_DB - tp) / 20))
    cat = {"MUS_001": "music/void", "MUS_002": "music/menu", "MUS_003": "music/ending", "AMB_001": "ambience/void"}[asset]
    rel = "%s/%s.ogg" % (cat, name)
    write_ogg(os.path.join(out, rel), a)
    entry.update({"runtime": "res://%s/%s" % (out, rel), "duration": round(len(a) / SR, 3), "channels": 2, "loop": loop,
                  "final_true_peak_db": round(L.true_peak_db(a), 1)})
    manifest["files"].append(entry)
    if loop:
        manifest["loops"][asset] = loop


if __name__ == "__main__":
    main()
