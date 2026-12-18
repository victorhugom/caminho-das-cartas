# RC12 — Progressão, cartas no cenário, animações e variantes de inimigos

Branch `feature/progression-rc12` (base RC11.2 `27186377`), commits locais, **sem push/merge**. Godot: o testbed/suíte rodou no "4.8.stable.steam" apontado por `tools/local.config.ps1`; a APK foi exportada com o Godot 4.7.2 portátil (`_tools/android/godot_portable`) como nas RCs anteriores. CLAUDE.md diz 4.7.2: a divergência do executável local de testes fica registrada, não foi alterada.

Legenda: **[impl]** implementado · **[obs]** observado em execução (teste/captura) · **[dev]** depende de validação em aparelho.

## 1. Mecânicas [impl][obs]
* Perfil novo: 3 esferas de mana, 6 de vida. Mana: 4 aquisições distintas de +1 (3→7). Vida: 6 aquisições distintas de +1 (6→12). Sem vida extra por combate/mana.
* Cada carta = um `single_use_id` (`upg_arcane_1..4`, `upg_vitality_1..6`) + spot `upgrade:<região>:<id>`; identidade nunca vem de coordenada/ordem.
* Coleta automática (sem tecla de segurar, sem slot de mão). Capacidade ≠ saldo. Cura só o delta (3/6 → 4/7). Sem aumento falso no teto (12 / 7); perfil legítimo com mana >7 não é reduzido.
* Consistência: callback duplo no mesmo quadro = 1 benefício; reentrada não duplica; morrer logo após coletar mantém; falha de salvamento não dá sucesso falso e o pedestal continua interativo (`SAVE_FAILED_TEXT`; a reivindicação é desfeita).
* Descoberta coletada é permanente e **não reaparece** (decidido antes de criar o nó; sem quadro de reaparição). Substitui a regra antiga D-106. A carta continua na coleção e no preparo de deck.
* Recompensa de encontro pré-posicionada (pedestal selado que abre ao vencer). Perfil que já possui a carta conclui o encontro e abre a passagem; grupos de escolha com tudo desbloqueado funcionam.
* `r01_despertar` deixou de pagar a carta (ela é fixa no mapa); r02/r03 (orbe), r04/r05 (cura) seguem como recursos temporários.

## 2. Distribuição e manifesto [impl][obs]
Imagens no jogo: `evidence/contact_sheet.png` e `evidence/spot_*.png`. Dados: `evidence/rc12_manifest.txt` (gerado das regiões reais em perfil virgem).

| ID persistente | Tipo | Região | Posição (mundo) | Acesso |
|---|---|---|---|---|
| upg_arcane_1 | mana | 01 | (912, 2160) | obrigatória: ponte de saída trancada até coletar |
| upg_vitality_1 | vida | 02 | (400, 1552) | livre |
| upg_arcane_2 | mana | 03 | (1520, 1648) | obrigatória |
| upg_vitality_2 | vida | 03 | (1744, 2032) | livre |
| upg_arcane_3 | mana | 04 | (944, 976) | obrigatória |
| upg_vitality_3 | vida | 04 | (1200, 1424) | livre |
| upg_arcane_4 | mana | 05 | (656, 432) | obrigatória (antes do portão do chefe) |
| upg_vitality_4 | vida | S | (1776, 1296) | livre |
| upg_vitality_5 | vida | D | (304, 1072) | selada: vencer o desafio |
| upg_vitality_6 | vida | X | (16, 880) | livre |

Região 06: nenhuma, conforme a tabela. Toque: coleta por aproximação (mesma `Interactable` dos outros pedestais). As cartas mostram só o verso aprovado (sem nome/poder). "Obrigatória" é garantida pela trava da ponte (as ilhas são abertas, não há caminho fisicamente inevitável) e o portão do chefe também exige as 5 chaves.

## 3. Migração de save [impl][obs]
Política: nada é inferido do total antigo. Capacidade é **derivada** dos registros (`consumed`): vida = 6 + 1 por aquisição de vida válida (≤12); mana = 3 + 1 por `upg_arcane_*` válida (≤7, mas perfil com mais não é cortado). O antigo `upg_vitality_1` (+3) vale UMA aquisição de +1. `balance_version` = `rc12` é gravado no próximo salvamento. **A capacidade numérica pode cair** (ex.: perfil com a vitalidade antiga: 12 → 7) — é a consequência esperada do rebalanço. Corrida em memória com vida acima do novo máximo é limitada sem morte nem cura. Testado em cópias isoladas (`tests/test_progression_rc12.gd`); o perfil pessoal em `user://` não foi tocado. Perfil novo e perfil migrado são testados separadamente.

## 4. Animações dos props [impl][obs]
Causa: a composição fixa das regiões (`RegionComposition._add_object`) criava `Sprite2D` estático a partir de um recorte; só o lobby usava os quadros. Correção: `PropAnimator` (um por região; também o decor procedural) anima os mesmos Sprite2D com os quadros existentes (4 quadros, 5 fps, fase deslocada por prop), tremulação de energia nas luzes dos braseiros. Mesmo pivô/pé, escala, filtro, Y-sort, colisões e luzes (nada duplicado — testado por contagem); props a mais de 900 px do jogador não avançam; pausa real congela; reduzir movimento deixa no quadro inicial. Limite: os braseiros não têm sprite animado aprovado (só a luz oscila); o disco do portal e o círculo ritual continuam estáticos. Evidência: `evidence/props_animados_regiao04_tira.png` (o broto muda de forma entre capturas) e `tests/test_prop_animation.gd`.

## 5. Variantes de inimigos [impl][obs]
Diagnóstico (`tools/diag/run_enemy_tier_audit.ps1`, `evidence/rc12_enemy_tier_audit.txt`): 207 inimigos auditados (catálogo, regiões 03/04/05 com encontros reais, dungeons 1–4 e mapa principal): **0 divergências** entre textura configurada e aplicada; tier 2/3 têm aura e luz própria; os pré-posicionados das dungeons são o cenário base (tier 1 por desenho). **Causa da diferença fraca: não era textura — a aura Médio tem poucas faíscas por quadro e a luz de todos os tiers era igual.** Correção só visual: `EnemyDefinition.light_energy_scale/size_scale` (tier 2: 1,8×/1,6×; tier 3: 2,4×/2,0×). Stats, tempos e arte intactos. Comparação lado a lado na região real: `evidence/tiers_region05_antes.png` × `tiers_region05_depois.png` e `tiers_region03_depois.png`. O brilho do tier 3 é grande: ajuste fino é decisão artística (dois números por `.tres`, via `tools\edit-enemy.ps1`). Xamã: tier único, sem variantes recoloridas.

## 6. Mundo contínuo [avaliação]
`mundo-continuo-avaliacao.md`: comparação residente estático × carga por proximidade, protótipo proposto de 2 ilhas (01+02), o que medir. Nenhuma promessa de FPS. Achado independente: `loading_screen.gd` não trata `THREAD_LOAD_INVALID_RESOURCE` (travaria em silêncio) — não alterado.

## 7. Testes
* Suíte gdUnit completa: **1109 casos, 0 erros, 0 falhas, 246 órfãos**, saída 101 (padrão só-órfãos; RC11.2: 1074/0/224 — 35 casos novos e +22 órfãos dos testes de mundo). Rodada com `-TimeoutSec 2400` (o padrão de 300 s estoura na suíte inteira; a primeira tentativa foi só timeout do script).
* Testes novos/atualizados: `test_progression_rc12`, `test_prop_animation`, atualizações de contratos antigos (9 PV, +3, segurar-para-usar, saídas abertas).
* Cenários visuais: os mapeados rodam sem erro de motor (aviso antigo de UID do Xamã). **CORREÇÃO (ver `fechamento-rc12.md` §4):** a suíte tem 138 cenários (não 137): 1 PASS, 22 com baseline e diferença, 23 só por expectativas, 92 sem baseline. A diferença de imagem do lobby vem do Godot 4.8 × baseline de 4.7.2, e o estado só difere em `player_hp` 9→6. **Nenhum baseline foi aprovado ou sobrescrito.**
* **CORREÇÃO:** o `validate.ps1 -Mode Full` aceita `-BaseRef`; a justificativa anterior estava errada. O gate foi executado em `fechamento-rc12.md` §7. `mutation`: NÃO EXECUTADO por desenho.
* gdlint dos arquivos novos limpo; `check_export -Boot` executado no fechamento (PCK desktop no PC, ver `fechamento-rc12.md` §8).

## 8. Desempenho
Sem aparelho Android conectado (`adb devices` vazio): **nenhuma medição no Tab S9 FE; playtest físico e frame time PENDENTES.** Medido apenas por contagem: o `PropAnimator` anima só props próximos (<900 px) com varredura a cada 0,4 s.

## 9. APK
`O-Misterio-das-Cartas-Demo1.0-RC12-Progressao.apk` — 65.665.180 bytes (62,6 MB) — SHA-256 `7009267c265020c0247e422e64eb1be9114a7790b1cc5ff3099a290d692ba0bc`.
Em `D:\Dev\Gamedev\_tools\omdc-export\` e cópia em `D:\Dev\Gamedev\O Mistério das Cartas\builds\android\`. `com.omdc.misteriodascartas`, versionCode 2, versionName 0.4-playtest, certificado e6dced4e…4839 (igual RC10–RC11.2), `apksigner verify` OK (v2/v3) ⇒ instala por cima sem apagar o save. APKs anteriores preservadas. Enviada ao Drive privado no fechamento (ver `fechamento-rc12.md` §10).

## 10. Limites conhecidos
* Carta de capacidade antiga já "encontrada, mas não usada" mantém o fluxo de segurar-para-usar.
* Não há persistência de corrida em disco (só em memória).
* Tab S9 FE: nada medido. Brilho do tier 3 e comparação visual dependem de olhar humano.

## Roteiro curto de playtest Android
1. Instalar por cima da RC11.2. Abrir: mana deve começar em 3 e vida em 6 (2 triângulos).
2. Região 01: pegar a carta de mana (esfera brilhando no pedestal); a ponte de saída só abre depois (dica na tela). Mana 4.
3. Região 02: carta de vida livre → vida 7 (só a nova esfera enche).
4. Regiões 03/04: uma de mana (obrigatória) e uma de vida cada. Região 05: mana 7 antes do portão do chefe.
5. Morrer e começar nova jornada: as cartas já pegas **não** reaparecem; capacidades se mantêm.
6. Olhar plantas mexendo em 01–05; comparar o brilho dos inimigos médio/avançado.
7. Anotar frame time/aquecimento e qualquer erro de toque nos pedestais.
