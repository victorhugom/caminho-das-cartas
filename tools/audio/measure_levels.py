"""Audio Polish V0.3: mede nivel (RMS medio e pico em dBFS) dos takes atuais dos eventos e dos candidatos V0.3, para
igualar o volume percebido no A/B (comparacao justa) sem normalizar nenhum arquivo.
Uso: python -I tools/audio/measure_levels.py <runtime_v03_dir> > saida.md   (le audio/events/*.tres; somente leitura)"""
import os, re, subprocess, sys, glob

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EVENTS = ["combat.player_cast", "combat.hit_enemy", "card.earth_hit", "card.water_hit", "card.fire_hit"]
CAND = {"combat.player_cast": ["sfx_basic_cast_polish_01"], "combat.hit_enemy": ["sfx_basic_hit_polish_01"],
        "card.earth_hit": ["sfx_earth_spikes_rupture_01"], "card.water_hit": ["sfx_water_splash_hit_01"],
        "card.fire_hit": ["sfx_meteor_impact_01"]}

def levels(path):
    r = subprocess.run(["ffmpeg", "-hide_banner", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
                       capture_output=True, text=True, encoding="utf-8", errors="replace").stderr
    mean = re.search(r"mean_volume:\s*(-?[\d.]+)", r); mx = re.search(r"max_volume:\s*(-?[\d.]+)", r)
    return (float(mean.group(1)) if mean else None, float(mx.group(1)) if mx else None)

def main():
    v03 = sys.argv[1]
    print("| Evento | Take | RMS medio dBFS | Pico dBFS | volume_db do evento |\n|---|---|---|---|---|")
    for ev in EVENTS:
        t = open(os.path.join(root, "audio/events", ev + ".tres"), encoding="utf-8").read()
        vol = re.search(r"^volume_db = (-?[\d.]+)", t, re.M)
        paths = re.findall(r'ext_resource type="AudioStream" path="res://([^"]+)"', t)
        for p in paths:
            m, x = levels(os.path.join(root, p))
            print("| %s | atual `%s` | %s | %s | %s |" % (ev, os.path.basename(p), m, x, vol.group(1) if vol else "0"))
        for c in CAND[ev]:
            m, x = levels(os.path.join(v03, c + ".wav"))
            print("| %s | **V0.3** `%s` | %s | %s | (a definir) |" % (ev, c, m, x))

main()
