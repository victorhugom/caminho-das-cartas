# Sprint 09C — Level design e encontros: relatório

Guia de uso e formatos: `docs/level-design.md`. Este arquivo registra a análise de economia, os achados e o estado de validação. Valores **provisórios**.

## Análise de economia / softlock (simulador do catálogo + contas sobre os dados reais)

Fontes: `.\tools\export-catalog.ps1` + `node tools/balance/run_catalog.mjs` (catálogo real) e os `EnemyDefinition` (PV: melee_t1 3, melee_t2 6, melee_t3 9, eye_t1 3, eye_t2 5, eye_t3 9, xama_t1 7).
Economia V01: capacidade 3, regeneração 0,5/s, **abates não pagam mana**, orbe = 3 unidades, Expansão Arcana = +1 de capacidade, embaralhar = 1 PV.

| Região | Inimigos | PV total | Mana necessária a 1 dano/mana (básico/terra) | idem a 2 dano/mana (grupo) | Capacidade na rota |
|---|---:|---:|---|---|---:|
| 01 | 3 | 9 | 9 − 3 = 6 un. → 12 s de regeneração | 2 un. → 3 s | 3 |
| 02 | 8 | 24 | 21 un. → 42 s | 9 un. → 18 s | 3 |
| 03 | 15 | 50 | 46 un. → 92 s | 21 un. → 42 s | 4 (após a Expansão Arcana do 02) |
| 04 | 25 | 109 | 105 un. → 210 s | 50 un. → 101 s | 4 |
| 05 | 40 | 226 | 222 un. → 444 s | 109 un. → 218 s | 4 |

(A mana necessária = PV ÷ eficiência − capacidade inicial cheia; tempo = ÷ 0,5/s. Eficiência de referência: básico 1,00, terra 1,00 (2,20 em grupo de 5), fogo 0,63 (2,2 em grupo), água 0,75.)

**Conclusões**

1. **Sem softlock estrutural de mana.** A carta básica custa 1, nunca deixa de existir na mão (regra `hand_has_shot`) e a mana regenera sem parar: nunca há estado em que o jogador não possa atacar de novo. Os tutoriais 01–03 terminam só com recursos reais: 01 exige ~12 s de regeneração além da carga inicial; 02 ~42 s; o orçamento dos encontros é finito, então o jogo sempre termina. Nenhuma recompensa é gratuita nem repetível (recompensa única por run, `world.claim`).
2. **Atrito, não bloqueio.** A região 05 (226 PV) exige ~2–3,7 min de regeneração pura mesmo com boa eficiência; com a pressão simultânea (até 12 vivos) o limite real é a vida, não a mana. É uma questão de **balanceamento**, não de impossibilidade; nada foi alterado.
3. **Achado (decisão necessária): teto de capacidade 4 na rota.** A única fonte de capacidade no percurso é a Expansão Arcana (+1) do 02; o orbe de mana só enche o saldo. Logo **vento (custo 5) e vida (custo 6) são inconjuráveis** na rota (a recompensa do Desafio e a do Segredo, e a opção "vida" do 03). Fogo (4) só pode ser conjurado com a barra cheia. Reprodução: `.\tools\playtest.ps1 -Fresh -World`, pegar a recompensa do D (vento) e tentar usá-la: "mana insuficiente" mesmo com a barra cheia (capacidade 4 < custo 5). **Proposta (não aplicada, precisa de aprovação):** (a) uma segunda Expansão Arcana como recompensa do Santuário/Desafio, ou (b) trocar as recompensas D/X por cartas de custo ≤ 4. Nenhuma regra de economia foi mudada.
4. Outras observações: `Health.increase_health` não limita ao máximo (pré-existente) — a cura do 04/05 pode passar do máximo se o jogador estiver cheio; o orçamento de PV por região é muito maior que a mana inicial, então o jogador depende de regeneração + esquiva + escolha de carta (por isso o corpo a corpo T1 de 3 PV importa).

## Verificação real (janela, `--fixed-fps`, estado por quadro)

| Cenário | Prova |
|---|---|
| `world_region_*` (9) | cada região carrega, jogador no início, terreno/portais/ambiente; capturas `player_view` e `island_view` lidas |
| `world_encounter_r01` | gatilho → ACTIVE (quadro 8) → aviso → 1 vivo por vez → 3 abates → CLEARED uma vez (quadro 500) → saída abre; sem erro de motor |
| `world_encounter_r04_waves` | 25 gerados/25 abatidos, 0 perdidos, nunca > 8 vivos, Xamã só após o 4º gerado, no máximo 1 vivo, saídas abrem no fim |
| `world_portal_branch_04_d` | aperto antes da carência (0,5 s) não viaja; 04 → Desafio e Desafio → 04 com a chegada ao lado do portal pareado; sem erro |

Testes de unidade: `tests/test_world_encounters.gd` (23) + `test_hud_ritual_ui` (botão Embaralhar). Quick: PASSED (30/30 relacionados, lint limpo, motor limpo).

## Correção cosmética
"Revela outras 3" ultrapassava a largura do botão Embaralhar: `ShuffleButton._fit()` reduz a fonte (mínimo 12) para caber; teste `test_every_shuffle_button_line_fits_inside_the_button_in_both_states`. A tiragem centralizada não foi tocada.

## Limitações / pendências
* Região 06: só estrutura física e marcadores B/U (chefe, purificação, transformação e portal final = Sprint 10). Não está funcionalmente completa.
* Os pedestais de escolha (03) e as curas (S, 04, 05) usam desenho em código (sem arte nova).
* Baselines dos cenários novos **não aprovados** (G5/G6 reprovam de propósito até a aprovação humana). Integration **não executada** nesta sprint.
* Playtest humano do percurso completo (01→06 com os 91 inimigos) **não** feito; os cenários provam blocos (01, 04, portais), não o percurso inteiro.
* `levels/lobby.tscn` está divergente do HEAD no disco (mudança de salvamento do editor após operação MCP: `camera_zoom` removido, `only_exit/requires_key/required_quantity` = null na `DoorMain`); não foi restaurado nem salvo por mim. Backup/diff no scratchpad da sessão. Correção proposta: `git checkout -- levels/lobby.tscn` + recarregar a cena no editor (precisa de autorização).
* `enemies/enemyXama.tscn` e `assets/enemies/xama/xama_sprite_frames.tres` foram re-serializados pelo editor do usuário (uids/estado de preview); não commitados.
