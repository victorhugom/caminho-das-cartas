# Roadmap executável — Demo 1.0: Mundo do Vazio · **V2.2**

V2.2 oficializada pelo usuário em 2026-12-04. Substitui o roadmap anterior (arquivado em [archive/roadmap-v2.1.md](archive/roadmap-v2.1.md), numeração antiga).
Legenda de status em todo o diretório: **FEITO/VALIDADO** (provado por teste, cenário ou gate) · **IMPLEMENTADO** (código existe, falta validação humana) · **PROPOSTA** (ainda não decidida) ·
**HIPÓTESE** (valor experimental de balanceamento) · **DECISÃO** (do usuário, em [decisions.md](decisions.md)).
Estimativas **relativas** (P = pequeno, M = médio, G = grande, GG = muito grande). Não há prazos: marcos terminam quando seus critérios de aceite forem atendidos e **você** aprovar.
Prioridade: **P0** essencial para a demo · **P1** importante · **P2** adiável.

## 0. Marcos V2.2 e correspondência com a numeração anterior

| V2.2 | Marco | Estado | Era (V2.1) | Documento |
|---|---|---|---|---|
| **M1** | Refinamento do combate | IMPLEMENTADO; **combate aprovado manualmente pelo usuário (2026-12-05, D-64)**; bugs do portal corrigidos (D-60, D-62); TriEye fora da dungeon 2 (D-63); 116 testes gdUnit4 + 14 node; baselines aprovados (12) e gates G1–G8 PASS (closure.md §14); **ENCERRADO: merge em `production/demo-1.0` e tag `demo-m1-accepted` (2026-12-05)** | M1 Combat 2.0 | [m1-combat-2.0/](m1-combat-2.0/) |
| **M2** | Adequação cromática (palette swap) | EM ANDAMENTO: **versão D aprovada (D-69)**; Mundo do Vazio completo (lobby, mapa/arena do chefe, 4 dungeons) recolorido e **aguardando sua aprovação final** ([void-world.md](m2-chromatic-adaptation/void-world.md), [color-map.md](m2-chromatic-adaptation/color-map.md)); baselines dos 3 cenários adiados criados (D-71) | parte do M3 (identidade visual) — **reformulação de arte descartada** | [m2-chromatic-adaptation/strategy.md](m2-chromatic-adaptation/strategy.md) |
| **M3** | Cartas, mana e inventário | PROPOSTA | M2 Card System (**substituído**: sem munição limitada) + parte do M4 (UI de cartas) | [m3-cards-mana-inventory/spec.md](m3-cards-mana-inventory/spec.md) |
| **M4** | Balanceamento, progressão e **metaprogressão por cartas** (D-98) | EM ANDAMENTO (M4.0, M4.0b entregues) | parte do M2/M5 (loot, upgrades) | [m4-balance-progression/plan.md](m4-balance-progression/plan.md) |
| **M5** | Transformação do Monstro (ultimate) | PROPOSTA | carta de Transformação (**removida do sistema de cartas**) | [m5-monster-transformation/spec.md](m5-monster-transformation/spec.md) |
| **M6** | Level design e narrativa | PROPOSTA (auditoria existente) | M5 Mundo do Vazio | [m6-level-design-narrative/](m6-level-design-narrative/) |
| **M7** | Pontuação e ranking global online | PROPOSTA | — (novo) | [m7-score-ranking/spec.md](m7-score-ranking/spec.md) |
| **M8** | Polimento e publicação (itch.io) | PROPOSTA | M4 UI/UX (polimento) + M6 Demo | [m8-polish-release/scope.md](m8-polish-release/scope.md) |

Marco anterior **M0** (base consolidada): FEITO localmente (branches `chore/godot-4.7-migration`, `production/demo-1.0`, tag `demo-base` existem; nada foi enviado ao remoto).

## 1. Estado real confirmado (2026-12-04)

| Item | Achado |
|---|---|
| Repositório | `O Mistério das Cartas (GIT)/aprendendoGodot`; `origin` = `victorhugom/caminho-das-cartas` (outro dono) — **sem push** |
| Branch de trabalho | `demo/m2-chromatic-adaptation` (local, a partir da tag `demo-m1-accepted`). M1: merge em `production/demo-1.0` e tag `demo-m1-accepted` feitos em 2026-12-05 (ver `closure.md` §14) |
| Branch remota `card_system` | existe (`22c5be0 Card System projectiles`); **comparar antes do M3** para não duplicar trabalho |
| Baselines visuais | 12 baselines aprovados e versionados (sem LFS, 13 MB); 16 cenários `expectations_only`; 0 `baseline_deferred` (os 3 do lobby ganharam baseline no M2: D-71) |
| Combate (M1) | mira 360° pelo mouse, carta orbital em pé com profundidade, crosshair próprio, origem do projétil na carta, projéteis comuns não colidem, impactos por tipo, som de tiro restaurado. Detalhes: `m1-combat-2.0/final-polish.md` |
| Cartas hoje (pré-M3) | cada carta é um "pente" de N usos; compra aleatória com `Q` (1 HP); saves sem versão. **Será substituído pelo M3.** Estado do código lido: [archive/m2-card-system-spec-v2.1.md §1](archive/m2-card-system-spec-v2.1.md) |
| Mundo | fluxo completo do lobby ao chefe; faltam ritmo, tutorial, fases do chefe, reset na derrota, tela de conclusão. [m6-level-design-narrative/content-audit.md](m6-level-design-narrative/content-audit.md) |
| Vida do jogador hoje | 9 HP nos cenários atuais (= **3 corações** no HUD, 1 coração = 3 PV). Hipótese V2.2 era 6 HP; a D-98 define **3 corações** no início; o valor do coração em PV é a decisão aberta O-1 do [relatório M4.0b](m4-balance-progression/report-m4-0b.md); não alterada |
| Paleta oficial da animação | existe no projeto paralelo da animação (D-58); **esse projeto não foi encontrado localmente**; candidatos antigos **não** são oficiais (ver §4 e [m2 strategy §6](m2-chromatic-adaptation/strategy.md)) |

## 2. Dependências entre marcos

```mermaid
flowchart LR
  M1[M1 Combate<br/>aprovação manual + baselines] --> M2[M2 Adequação cromática]
  M1 --> M3[M3 Cartas, mana, inventário]
  PAL[Paleta oficial] -.bloqueia.-> M2
  M3 --> M4[M4 Balanceamento e progressão]
  M3 --> M5[M5 Transformação do Monstro]
  M4 --> M5
  M3 --> M6[M6 Level design e narrativa]
  M4 --> M6
  M5 --> M6
  M6 --> M7[M7 Pontuação e ranking]
  M4 --> M7
  M2 --> M8[M8 Polimento e publicação]
  M6 --> M8
  M7 --> M8
```

* **Não há avanço automático entre marcos.** Cada marco só começa com a sua aprovação explícita do marco anterior.
* M2 só depende do M1 aprovado e da paleta oficial; é independente de M3 em código e pode, **só se você decidir**, ser feito antes ou depois dele.
* M7 depende da definição de pontuação do M4/M6 (balanceamento fixa a "versão" do ranking).
* Cutscenes (animação) são produzidas fora deste repositório (motor de animação do projeto paralelo): o M6 prepara só pontos de integração.

## 3. Backlog (IDs antigos preservados; novos a partir de B-40)

| ID | Tarefa | Marco V2.2 | Prior. | Tam. | Estado |
|---|---|---|---|---|---|
| B-00 | Consolidação em commits locais + baselines | M0 | P0 | P | consolidação FEITA; baselines: ver M1 |
| B-01..B-08 | Testes de caracterização, `aim`/`mouse_move`, API vetorial, `CardAim`, disparo no clique, origem junto a paredes (revisada: D-39), cadência 0,5 s, feedback | M1 | P0 | — | IMPLEMENTADO (101 testes gdUnit4 verdes) |
| B-09 | `RunCardInventory` (regras puras) | M3 | P0 | M | **redefinido**: inventário 12 + 3 equipadas + tiragem (sem usos por carta) |
| B-10 | Mão por seleção manual | M3 | P0 | M | **substituído** por equipar 3 cartas + tiragem de tarô |
| B-11 | Loot com capacidade (fica no chão quando cheio) | M3 | P0 | P | mantido, adaptado (aquisição por tiragem) |
| B-12 | Persistência entre salas, estado separado dos dados, `save_version` + migração | M3 | P0 | M | mantido |
| B-13 | Upgrade de capacidade | M3/M4 | P1 | P | **+3 cartas** por upgrade (HIPÓTESE) |
| B-14 | Auditoria de assets | M2 | P0 | M | **redefinido**: inventário cromático |
| B-15 | Paletas dos 5 mundos | M2 | — | — | **descartado**: usa a paleta oficial (dependência) |
| B-16 | Amostra de reformulação do Vazio | M2 | P0 | M | **redefinido**: comparativos antes/depois do palette swap |
| B-17 | Reformulação completa de arte do Vazio | — | — | — | **descartado** (preservar desenhos, silhuetas, proporções, sprites, animações) |
| B-18 | Resolução-base / escala inteira / filtro de textura (D-21, D-22) | M8 | P1 | P | PENDENTE |
| B-19..B-23 | Wireframes, `Theme`, telas, menu, arrastar e soltar | M3 (tiragem/inventário) e M8 (demais) | P0/P2 | G | PROPOSTA |
| B-24 | Bugs de fluxo: porta da d4, chaves acumulando, saves sem reset, recompensas interagíveis antes do chefe | M6 | P0 | P | PENDENTE |
| B-25 | Ritmo do overworld (≈30–40 inimigos) | M6 | P0 | G | PROPOSTA (revisar contra "4 dungeons") |
| B-26 | Tutorial integrado ao nível | M6 | P0 | M | PROPOSTA |
| B-27 | Chefe: fases, barra de vida, telegrafia | M6 | P0 | G | PROPOSTA |
| B-28 | Introdução/conclusão narrativas + tela de conclusão | M6 | P0 | M | depende de D-30 |
| B-29 | Dano elemental (fraquezas) | M4 | P1 | M | PROPOSTA; identidades: fogo/água/vento/cura |
| B-30 | Música de chefe, mixagem, volume nas configurações | M8 | P1 | M | PROPOSTA |
| B-31 | Revisão de textos | M6/M8 | P1 | P | PENDENTE |
| B-32 | Mira por joystick direito (mobile/gamepad) | futuro | P2 | M | — |
| B-33..B-36 | Playtests externos, build Windows, balanceamento final, limpeza da build | M8 | P0/P1 | — | PROPOSTA |
| B-40 | Inventário cromático dos assets + tabela de correspondência | M2 | P0 | M | bloqueado pela paleta |
| B-41 | Script de recoloração em lote (originais preservados) | M2 | P0 | M | bloqueado pela paleta |
| B-42 | Comparativos antes/depois + validação de contraste e legibilidade no Godot | M2 | P0 | M | — |
| B-43 | Recursos: vida, mana regenerável, energia de transformação | M3 | P0 | M | PROPOSTA |
| B-44 | Habilidades reutilizáveis: custo de mana + cooldown individual por carta | M3 | P0 | M | PROPOSTA |
| B-45 | Ataque básico independente (infinito, gratuito, dano menor) | M3 | P0 | P | PROPOSTA (conflito de cadência: D-43) |
| B-46 | Tiragem de tarô (3 opções, 1ª grátis, troca grátis, shuffle 1 HP) + proteção contra percorrer o deck | M3 | P0 | G | PROPOSTA |
| B-47 | Interface de tiragem (300/350/150 ms, juice) | M3 | P0 | G | PROPOSTA |
| B-48 | Separar dados estáticos de estado da partida (`CardConfig` × estado) | M3 | P0 | M | PROPOSTA |
| B-49 | Planilha de balanceamento versionada + simulador de economia | M4 | P0 | M | PROPOSTA |
| B-50 | Efeitos: queimadura, desaceleração, repulsão | M4 | P0 | M | PROPOSTA |
| B-51 | Ultimate de transformação (energia, duração, sem custo de mana, anti-ciclo) | M5 | P0 | G | PROPOSTA |
| B-52 | Pontos de integração de cutscene (sem bloquear) | M6 | P1 | P | PROPOSTA |
| B-53 | Pontuação e rastreamento de run | M7 | P0 | M | PROPOSTA |
| B-54 | Cliente do ranking (offline-first) + backend de baixo custo + validação servidor | M7 | P0 | G | PROPOSTA |
| B-55 | Acessibilidade e otimização | M8 | P1 | M | PROPOSTA |

## 4. Dependências externas (registradas, **não inventadas**)

| # | Dependência | Bloqueia | Estado |
|---|---|---|---|
| X-1 | **Paleta oficial da animação** (valores exatos) | M2 inteiro | Existe no projeto paralelo da animação. **Busca de leitura em D:/E: não achou esse projeto.** Só há arquivos antigos de 2024 (incl. `assets/player/palleta de cor 1.aseprite`, 16×2 px, 28 cores, rastreado no repositório) **não confirmados como oficiais**; lista em [m2 strategy §6](m2-chromatic-adaptation/strategy.md). Preciso do caminho do projeto ou do arquivo/valores |
| X-2 | Respostas narrativas (D-30) | M5 (desbloqueio), M6 | PENDENTE |
| X-3 | Cutscenes definitivas | integração final (M6/M8) | fora do repositório; não bloqueia |
| X-4 | Escolha do backend e conta no provedor | M7 | PROPOSTA (§ spec M7) |
| X-5 | Som de impacto (decisão de asset) | M1 (opcional) | PENDENTE (D-40) |

## 5. Riscos

| # | Risco | Tipo | Mitigação |
|---|---|---|---|
| R-T1 | Produzir sem ponto de recuperação por marco | técnico | merge `--no-ff` + tag local por marco aceito |
| R-T2 | Mouse injetado pode não atualizar `get_global_mouse_position()` nos cenários | técnico | `aim_override`; documentado (M1) |
| R-T3 | Cooldown/mana mudam a dificuldade de todos os encontros | design | simulador de economia (B-49) + playtest |
| R-T4 | Migração 4.7 de mão única, remoto de outro dono | processo | combinar com o dono antes de qualquer push |
| R-T5 | Branch remota `card_system` com trabalho paralelo | processo | comparar antes do M3 |
| R-T6 | `main.tscn` grande, editado só via MCP | técnico | sessões curtas, commits pequenos |
| R-T7 | Palette swap automático degrada anti-aliasing/gradientes | técnico | inventário cromático mede cores por arquivo; mapeamento por faixa de luminância; revisão visual |
| R-T8 | Ranking online exposto a fraude/farming | técnico/segurança | validação no servidor, limite máximo por versão, idempotência (M7) |
| R-D1 | Economia infinita: mana regenerável + cura + shuffle | design | análise em M4; testes de invariantes |
| R-D2 | Trocas grátis percorrendo o deck sem pagar o shuffle | design | limite de cartas visíveis por tiragem; teste de propriedade (M3) |
| R-D3 | Transformação em ciclo infinito | design | energia só por abates, recarga mínima, sem energia durante a transformação (M5) |
| R-D4 | Câmera lenta na tiragem permite abusar de mana/cooldown/invulnerabilidade/pontuação | design | relógios de jogo congelados ou reescalados juntos; testes (M3) |
| R-C1 | Paleta oficial indisponível | criativo/prazo | X-1; M2 não inicia sem ela |
| R-C2 | Perder leitura inimigos × fundo após recoloração | criativo | validação de contraste e escala de cinza (M2) |
| R-C3 | Narrativa do Monstro/chefe não documentada | criativo | só fatos fornecidos (D-30) |

## 6. Critérios de aceite por marco

* **M0** — FEITO.
* **M1** — gates G1–G4, G7, G8 em PASS (G6 não aplicável: nenhum asset gráfico mudou); 101/101 testes; cenários determinísticos; **baselines dos 5 cenários reprovados revisados e aprovados por você** (ou ajuste pedido); decisão sobre baselines dos cenários novos; playtest manual do [roteiro final](m1-combat-2.0/playtest-final.md) com OK em cada item; pendências decididas (som de impacto, órbita 14×10, tamanho da cruz, tiro paralelo encostado); commit isolado dos `.uid`; sua autorização para o merge.
* **M2** — paleta oficial recebida; inventário cromático de todos os assets usados na demo; tabela de correspondência aprovada por você; script em lote reprodutível e idempotente; **originais intactos** (verificação de hash); dimensões, transparência e grade de spritesheet idênticas (verificação automática); comparativos antes/depois aprovados por você; contraste e legibilidade validados no Godot (capturas em cena e escala de cinza); nenhum desenho, silhueta, proporção, sprite ou animação alterado.
* **M3** — todas as regras da spec cobertas por testes gdUnit (lista no documento) com 0 falhas; invariantes (não duplicação, bound de cartas visíveis por tiragem, shuffle bloqueado em 1 HP, cooldown preservado na troca); dados estáticos separados do estado; saves antigos migram; interface de tiragem com os tempos 300/350/150 ms medidos em cenário; decisão sobre câmera lenta com testes anti-abuso.
* **M4** — planilha de balanceamento versionada; simulador de economia mostra ausência de ciclo de recursos infinito sob os valores adotados; efeitos elementais implementados e testados; valores finais decididos por você após playtest (todos os valores atuais são HIPÓTESE).
* **M5** — ultimate independente do sistema de cartas; desbloqueio narrativo; sem ciclo infinito (teste de propriedade); jogador consegue experimentá-la durante a demo (verificado por jornada de playtest).
* **M6** — jornada jogável de início ao fim (referência: 4 dungeons + chefe, 20–30 min, medido com ≥ 3 jogadores); orientação intuitiva; picos e descanso mapeados; pontos de integração de cutscene com placeholder; bugs B-24 corrigidos com testes.
* **M7** — ranking com pontuação experimental; validação no servidor; duplicatas rejeitadas; modo offline; nenhum segredo privilegiado no cliente (auditoria); ranking por versão de balanceamento.
* **M8** — ≥ 2 rodadas de playtest externo (≥ 5 pessoas novas no total); build Windows testada em máquina sem Godot; desempenho estável na máquina-alvo mínima (a definir); auditoria técnica; pacote para o itch.io. A demo será lançada junto com os quatro episódios da animação; **marketing fica fora deste escopo**.

## 7. Governança

* Trabalho por marcos; testes automatizados e gates (G1–G8) a cada marco; **não avançar automaticamente**.
* Assets nunca modificados de forma destrutiva (originais preservados); baselines **nunca** aprovados sem revisão humana.
* Sem push e sem merge sem autorização explícita. Sem prazos artificiais.
* Propostas, implementações e resultados validados são sempre distinguidos (legenda acima).
* Prioridade: qualidade, sustentabilidade técnica e consistência artística.

## 8. Organização das branches (tudo local; push só com sua autorização)

```
main (= origin/main)                   ← não recebe trabalho direto
 └─ chore/godot-4.7-migration          ← consolidação (M0)   → tag local demo-base
     └─ production/demo-1.0            ← integração (merge --no-ff de cada marco aceito)
         ├─ demo/m1-combat-aim           (atual; aguarda aprovação)
         ├─ demo/m2-chromatic
         ├─ demo/m3-cards-mana-inventory
         ├─ demo/m4-balance-progression
         ├─ demo/m5-monster-transformation
         ├─ demo/m6-level-narrative
         ├─ demo/m7-score-ranking
         └─ demo/m8-polish-release
```

* Uma branch por marco, saindo de `production/demo-1.0` atualizada; commits pequenos e organizados (`feat:`, `fix:`, `test:`, `docs:`, `art:`).
* Ao aceitar um marco: merge `--no-ff` + tag local `demo-mN-accepted`.
* O branch de recoloração (M2) trabalha **em arquivos novos**; originais intactos. Decidir sobre Git LFS **antes** do M2 (baselines e imagens recoloridas somam dezenas de MB).
* `refs/backup/pre-fase0` permanece intocado.
