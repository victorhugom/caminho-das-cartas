"""Tabela de eventos sonoros (Sprint 11): handoff SFX_xxx -> evento do jogo. Gera tools/audio/events_spec.json.

Uso: python -I tools/audio/events_spec.py     (depois: .\\tools\\edit-sound.ps1 -Build)
`target` = RMS ativo desejado (dBFS) do evento ja no bus: o volume_db e calculado do take real (runtime_manifest.json),
arredondado a 0,5 dB. E mixagem POR EVENTO (importancia/frequencia), nao normalizacao geral; ajuste fino = edit-sound.ps1.
Colunas: id, asset, bus, target, (pitch_min, pitch_max), cooldown, voices, prio, spatial, paused, nota
"""
import json, os

H = os.path.dirname(__file__)
E = [
    # --- combate do jogador -------------------------------------------------------------------------------------------
    ("combat.player_cast", "SFX_001", "Player", -24, .95, 1.05, .06, 3, 7, 0, 0, "Disparo basico: projetil realmente criado pela carta (nunca no tiro recusado)."),
    ("combat.hit_enemy", "SFX_002", "Combat", -20, .93, 1.07, .04, 4, 8, 1, 0, "Projetil do jogador atinge um inimigo (um som por projetil)."),
    ("combat.hit_wall", "SFX_003", "Combat", -27, .93, 1.07, .06, 3, 4, 1, 0, "Projetil do jogador atinge parede/obstaculo."),
    ("enemy.death", "SFX_005", "Combat", -20, .94, 1.06, .05, 3, 7, 1, 0, "Transicao unica do inimigo para a morte (nao repete no despawn)."),
    ("mana.pickup", "SFX_009", "Player", -24, .98, 1.02, .08, 2, 5, 0, 0, "Mana realmente adicionada por um orbe coletado."),
    ("mana.full", "SFX_010", "Player", -25, 1, 1, 3.0, 1, 6, 0, 0, "Mana chega ao limite (so na transicao)."),
    ("player.hurt", "SFX_004", "Player", -17, .96, 1.04, .15, 1, 10, 0, 0, "Dano efetivo ao Maguinho (nao a tentativa absorvida)."),
    ("player.footstep", "SFX_011", "Player", -34, .92, 1.08, .16, 2, 2, 0, 0, "Passo do Maguinho enquanto ha deslocamento real."),
    ("player.dash", "SFX_012", "Player", -24, .97, 1.03, .1, 1, 6, 0, 0, "Esquiva realmente executada."),
    ("player.heal", "SFX_020", "Player", -22, 1, 1, .3, 1, 8, 0, 0, "Cura efetiva (carta de vida)."),
    ("player.low_hp", "SFX_021", "Player", -23, 1, 1, 6.0, 1, 9, 0, 0, "Cruzou para vida critica (histerese: 6 s)."),
    ("player.death", "SFX_041", "Player", -17, 1, 1, 0, 1, 10, 0, 0, "Morte do Maguinho."),
    # --- cartas ---------------------------------------------------------------------------------------------------------
    ("card.select", "SFX_006", "Player", -27, .98, 1.02, .08, 1, 6, 0, 0, "Selecao valida de carta na mao (tecla 1-3)."),
    ("card.acquire", "SFX_007", "SFX", -21, 1, 1, .2, 1, 8, 0, 0, "Carta realmente adquirida."),
    ("card.depleted", "SFX_008", "Player", -25, 1, 1, .4, 1, 7, 0, 0, "Carta recusada por mana/recarga insuficiente."),
    ("card.shuffle", "SFX_013", "UI", -27, 1, 1, .2, 1, 6, 0, 1, "Embaralhar confirmado no inventario."),
    ("card.earth_cast", "SFX_043", "Player", -23, .96, 1.04, .08, 2, 7, 0, 0, "Terra: lancamento dos espinhos."),
    ("card.earth_hit", "SFX_044", "Combat", -20, .94, 1.06, .07, 3, 8, 1, 0, "Terra: espinho atinge."),
    ("card.water_cast", "SFX_045", "Player", -24, .97, 1.03, .06, 3, 7, 0, 0, "Agua: lancamento."),
    ("card.water_hit", "SFX_046", "Combat", -21, .95, 1.05, .05, 3, 8, 1, 0, "Agua: impacto."),
    ("card.fire_cast", "SFX_047", "Player", -23, .97, 1.03, .1, 1, 7, 0, 0, "Fogo: conjuracao do meteoro."),
    ("card.fire_hit", "SFX_048", "Combat", -19, .96, 1.04, .1, 2, 9, 1, 0, "Fogo: impacto do meteoro."),
    ("card.air_cast", "SFX_049", "Player", -24, .97, 1.03, .06, 3, 7, 0, 0, "Ar: lancamento."),
    ("card.air_hit", "SFX_050", "Combat", -22, .95, 1.05, .05, 3, 8, 1, 0, "Ar: impacto."),
    # --- inimigos -------------------------------------------------------------------------------------------------------
    ("enemy.alert", "SFX_025", "Combat", -25, .97, 1.03, 1.5, 2, 6, 1, 0, "Inimigo passa a ver o jogador (uma vez por transicao)."),
    ("enemy.charge", "SFX_022", "Combat", -24, .98, 1.02, .3, 3, 7, 1, 0, "Inicio da antecipacao de ataque do inimigo."),
    ("enemy.cast", "SFX_023", "Combat", -27, .95, 1.05, .08, 3, 6, 1, 0, "Projetil hostil criado."),
    ("enemy.swipe", "SFX_024", "Combat", -25, .96, 1.04, .15, 2, 7, 1, 0, "Golpe corpo a corpo (janela de ataque)."),
    # --- boss e transformacao -------------------------------------------------------------------------------------------
    ("boss.appear", "SFX_026", "Combat", -15, 1, 1, 0, 1, 10, 0, 0, "Apresentacao do Monstro corrompido."),
    ("boss.charge", "SFX_027", "Combat", -17, .98, 1.02, .4, 1, 9, 1, 0, "Antecipacao de um ataque pesado do chefe."),
    ("boss.slam", "SFX_028", "Combat", -15, .97, 1.03, .25, 2, 9, 1, 0, "Impacto pesado do chefe (investida/golpe/leque)."),
    ("boss.death", "SFX_029", "Combat", -16, 1, 1, 0, 1, 10, 0, 0, "Derrota do chefe (uma vez)."),
    ("monster.awaken", "SFX_030", "Player", -16, 1, 1, 0, 1, 10, 0, 0, "Despertar narrativo do Monstro (integracao da sombra)."),
    ("monster.ultimate_start", "SFX_031", "Player", -15, 1, 1, 0, 1, 10, 0, 0, "Ativacao da Ultimate (Q)."),
    ("monster.swipe", "SFX_032", "Player", -19, .96, 1.04, .12, 2, 8, 0, 0, "Golpe do Maguinho transformado."),
    ("monster.footstep", "SFX_033", "Player", -24, .94, 1.06, .2, 2, 4, 0, 0, "Passo do Maguinho transformado."),
    ("monster.ultimate_end", "SFX_034", "Player", -17, 1, 1, 0, 1, 9, 0, 0, "Retorno a forma normal."),
    # --- progressao / mundo --------------------------------------------------------------------------------------------
    ("world.area_clear", "SFX_016", "SFX", -19, 1, 1, 2.0, 1, 9, 0, 0, "Area limpa (uma vez, apos o ultimo inimigo previsto)."),
    ("world.upgrade", "SFX_017", "SFX", -19, 1, 1, .5, 1, 9, 0, 0, "Aprimoramento efetivamente concedido."),
    ("world.portal_open", "SFX_018", "SFX", -19, 1, 1, 1.0, 1, 9, 0, 0, "Portal para outro mundo torna-se acessivel."),
    ("world.portal_traverse", "SFX_019", "SFX", -19, 1, 1, 1.0, 1, 9, 0, 0, "Travessia de portal entre MUNDOS (nunca de ponte entre regioes)."),
    ("story.awakening", "SFX_051", "SFX", -22, 1, 1, 0, 1, 8, 0, 0, "Despertar do Maguinho."),
    ("story.first_card", "SFX_052", "SFX", -21, 1, 1, 0, 1, 8, 0, 0, "Descoberta da primeira carta."),
    ("story.lilia", "SFX_053", "SFX", -25, 1, 1, 1.0, 1, 6, 0, 0, "Interacao com a Lilia."),
    ("story.secret", "SFX_054", "SFX", -22, 1, 1, 1.0, 1, 8, 0, 0, "Segredo revelado."),
    ("story.purification", "SFX_055", "SFX", -17, 1, 1, 0, 1, 10, 0, 0, "Purificacao do Monstro."),
    ("story.void_complete", "SFX_056", "SFX", -17, 1, 1, 0, 1, 10, 0, 0, "Conclusao do Mundo do Vazio (portal revelado)."),
    # --- interface ---------------------------------------------------------------------------------------------------------
    ("ui.inventory_open", "SFX_014", "UI", -27, 1, 1, .15, 1, 6, 0, 1, "Inventario/pausa abre (uma vez)."),
    ("ui.inventory_close", "SFX_015", "UI", -28, 1, 1, .15, 1, 6, 0, 1, "Inventario/pausa fecha (uma vez)."),
    ("ui.card_pick", "SFX_006", "UI", -27, .96, 1.04, .08, 2, 6, 0, 1, "Pegar/distribuir carta na mesa do inventario e na preparacao do baralho (toca com o jogo pausado)."),
    ("ui.navigate", "SFX_035", "UI", -29, .98, 1.02, .05, 1, 4, 0, 1, "Navegacao entre opcoes."),
    ("ui.confirm", "SFX_036", "UI", -27, 1, 1, .1, 1, 6, 0, 1, "Confirmar."),
    ("ui.cancel", "SFX_037", "UI", -27, 1, 1, .1, 1, 6, 0, 1, "Cancelar."),
    ("ui.unavailable", "SFX_038", "UI", -27, 1, 1, .15, 1, 6, 0, 1, "Acao indisponivel."),
    ("ui.pause", "SFX_039", "UI", -25, 1, 1, .3, 1, 6, 0, 1, "Pausa (uso: menus de pausa legados; o inventario usa ui.inventory_*)."),
    ("ui.resume", "SFX_040", "UI", -25, 1, 1, .3, 1, 6, 0, 1, "Retomar."),
    ("ui.results", "SFX_042", "UI", -23, 1, 1, 0, 1, 7, 0, 1, "Revelacao de resultados (tela final)."),
]
THEMES = [
    # id, asset, bus, volume_db, loop, nota
    ("void_echoes", "MUS_001", "Music", -10.0, True, "Ecos do Vazio: introducao 0..loop_offset, depois laco de 12 compassos (70 BPM)."),
    ("main_theme", "MUS_002", "Music", -5.0, True, "Tema principal (tela inicial)."),
    ("ending_beyond", "MUS_003", "Music", -3.5, False, "Alem do Vazio: encerramento da demo, reproducao unica."),
    ("void_ambience", "AMB_001", "Ambience", -19.0, True, "Atmosfera do Vazio: laco continuo sob a musica."),
]


def rnd(x):
    return round(x * 2) / 2


def main():
    man = json.load(open(os.path.join(H, "runtime_manifest.json"), encoding="utf-8"))
    by_asset = {}
    for f in man["files"]:
        by_asset.setdefault(f["asset"], []).append(f)
    out = {"events": [], "themes": []}
    for (eid, asset, bus, target, pmin, pmax, cd, voices, prio, spatial, paused, note) in E:
        files = sorted(by_asset[asset], key=lambda f: f["name"])
        rms = sorted(f["orig_active_rms_db"] + f["gain_db"] for f in files)[len(files) // 2]
        out["events"].append({"id": eid, "source": asset, "bus": bus, "volume_db": max(-24.0, min(9.0, rnd(target - rms))),
                              "pitch_min": pmin, "pitch_max": pmax, "cooldown": cd, "max_voices": voices, "priority": prio,
                              "spatial": bool(spatial), "plays_when_paused": bool(paused), "note": note,
                              "variants": [f["runtime"] for f in files]})
    for (tid, asset, bus, vol, loop, note) in THEMES:
        f = by_asset[asset][0]
        out["themes"].append({"id": tid, "source": asset, "bus": bus, "volume_db": vol, "loop": loop,
                              "loop_offset": (f.get("loop") or {}).get("loop_offset", 0.0), "note": note, "layers": [f["runtime"]]})
    json.dump(out, open(os.path.join(H, "events_spec.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    used = {v for e in out["events"] for v in e["variants"]} | {l for t in out["themes"] for l in t["layers"]}
    print("eventos:", len(out["events"]), "temas:", len(out["themes"]), "arquivos usados:", len(used))


if __name__ == "__main__":
    main()
