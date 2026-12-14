#!/usr/bin/env python3
"""Auditoria (somente leitura) do pacote "Mapa completo do Vazio V03" contra o checkout atual.

Confere layouts, marcadores de ponte, tabela de pontes do WorldMap, rota principal, tabela ACCESS das dungeons e a
coerencia das costuras globais (origem_global * 64 + costura_local, os dois lados da mesma ponte). Nao toca em arquivos
do jogo: so le e escreve o relatorio indicado em --out.

Uso: python -I tools/world/audit_mapa_vazio_v03.py --pacote <pasta OMDC_Mapa_Completo_Vazio_V03> [--out relatorio.json]
"""
import argparse
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RESULTS: list[dict] = []


def check(name: str, ok: bool, detail: str = "") -> None:
    RESULTS.append({"check": name, "ok": bool(ok), "detail": detail})


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--pacote", required=True)
    ap.add_argument("--out", default="")
    args = ap.parse_args()
    pkg = Path(args.pacote)
    plan = json.loads((pkg / "plantas" / "implantacao_vazio_v03.json").read_text(encoding="utf-8"))
    src = pkg / "plantas" / "fontes_planta"

    # 1. layouts identicos aos do snapshot e ao JSON
    for region in plan["regions"]:
        layout = ROOT / region["layout"].replace("res://", "")
        snapshot = src / layout.name
        check(f"layout {layout.name} existe", layout.exists())
        if not layout.exists():
            continue
        check(f"layout {layout.name} == fonte do pacote", sha(layout) == sha(snapshot))
        check(f"layout {layout.name} sha == implantacao.json", sha(layout) == region["source_layout_sha256"])
        rows = layout.read_text(encoding="utf-8").split("---", 1)[1].strip("\n").split("\n")
        check(f"layout {layout.name} linhas == json", rows == region["rows"])
        check(f"cena {region['scene']} existe", (ROOT / region["scene"].replace("res://", "")).exists())

    # 2. marcadores de ponte nos layouts atuais
    pairs_in_layouts: dict[str, int] = {}
    for region in plan["regions"]:
        layout = ROOT / region["layout"].replace("res://", "")
        for line in layout.read_text(encoding="utf-8").split("---", 1)[0].splitlines():
            m = re.match(r"\s*bridge\s+\S\s+(\S+)", line)
            if m:
                pairs_in_layouts[m.group(1)] = pairs_in_layouts.get(m.group(1), 0) + 1
    plan_ids = sorted(b["id"] for b in plan["bridges"])
    check("8 pontes no plano", len(plan_ids) == 8, ",".join(plan_ids))
    check(
        "cada ponte tem marcador nos DOIS layouts atuais",
        sorted(pairs_in_layouts) == plan_ids and all(v == 2 for v in pairs_in_layouts.values()),
        str(pairs_in_layouts),
    )

    # 3. WorldMap: pontes, rota principal, sem atalho
    wm = (ROOT / "world" / "world_map.gd").read_text(encoding="utf-8")
    code_bridges = re.findall(r'"(\w+_\w+)":\s*\{"a":\s*"(\w+)",\s*"b":\s*"(\w+)",\s*"main":\s*(true|false)\}', wm)
    check("WorldMap.BRIDGES tem 8 entradas", len(code_bridges) == 8, str(len(code_bridges)))
    check("ids de ponte do WorldMap == plano", sorted(b[0] for b in code_bridges) == plan_ids)
    main_ids = sorted(b[0] for b in code_bridges if b[3] == "true")
    check("5 pontes principais (rota 01>02>03>04>05>06)", main_ids == ["01_02", "02_03", "03_04", "04_05", "05_06"])
    check("3 pontes opcionais (04_d, 04_s, d_x)", sorted(b[0] for b in code_bridges if b[3] == "false") == ["04_d", "04_s", "d_x"])

    # 4. ACCESS das dungeons (sem trava nova em D4; sem exigencia 4/4 do chefe)
    ident = (ROOT / "world" / "dungeon_identity.gd").read_text(encoding="utf-8")
    contracts = json.loads((src / "contratos_adicionais.json").read_text(encoding="utf-8"))
    check("dungeon_identity.gd sha == snapshot", sha(ROOT / "world" / "dungeon_identity.gd") == contracts["source_sha256"])
    for scene, acc in contracts["access"].items():
        pat = re.escape(f'"{scene}": {{"requires_key": {str(acc["requires_key"]).lower()}, "quantity": {acc["quantity"]}}}')
        check(f"ACCESS {scene.split('/')[-1]} == contrato", re.search(pat, ident) is not None)
    gating = [
        f"{p.name}:{i}"
        for p in (ROOT / "world").glob("*.gd")
        for i, ln in enumerate(p.read_text(encoding="utf-8").splitlines(), 1)
        if re.search(r"dungeons?_(done|cleared|completed)|completed_dungeons|4/4", ln)
    ]
    check("nenhum bloqueio 'quatro dungeons' no world/", not gating, ",".join(gating))

    # 5. costuras globais: os dois lados da ponte caem no mesmo ponto
    origins = {r["code"].lower(): r["origin_px"] for r in plan["regions"]}
    for b in plan["bridges"]:
        pts = []
        for end in b["ends"]:
            ox, oy = origins[end["region"].lower()]
            sx, sy = end["seam_local_px"]
            pts.append((ox + sx, oy + sy))
        check(f"ponte {b['id']}: costuras coincidem", pts[0] == pts[1], str(pts))
        check(f"ponte {b['id']}: largura 96, vao 704", b["width_px"] == 96 and b["edge_gap_px"] == 704)

    # 6. regioes sem sobreposicao
    rects = [(r["code"], r["origin_px"][0], r["origin_px"][1], *r["nominal_region_extent_px"]) for r in plan["regions"]]
    overlap = [
        (a[0], b[0])
        for i, a in enumerate(rects)
        for b in rects[i + 1 :]
        if a[1] < b[1] + b[3] and b[1] < a[1] + a[3] and a[2] < b[2] + b[4] and b[2] < a[2] + a[4]
    ]
    check("nenhuma sobreposicao entre as 9 ilhas", not overlap, str(overlap))

    failed = [r for r in RESULTS if not r["ok"]]
    for r in RESULTS:
        print(("OK   " if r["ok"] else "FALHA"), r["check"], ("- " + r["detail"]) if r["detail"] and not r["ok"] else "")
    print(f"\n{len(RESULTS) - len(failed)}/{len(RESULTS)} verificacoes ok")
    if args.out:
        Path(args.out).write_text(json.dumps(RESULTS, ensure_ascii=False, indent=1), encoding="utf-8")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
