# Sprint 12A — Balanceamento e revisão funcional

Estado: **diagnóstico entregue; nenhum valor de jogo foi alterado.** Tudo abaixo separa **MODELO** (estimativa por
`tools/balance`, determinística, reproduzível com `node tools/balance/run_12a.mjs`) de **MEDIÇÃO** (jogo real).
Dados do modelo: `docs/demo-1.0/v22-integration/balance-12a-simulation.md` (gerado). Dados exportados do jogo real:
`tools/balance/data/balance_data.json` (`tools/export-balance.ps1`).

## 1. O que foi medido de verdade
* **Não existe telemetria humana.** `RunTelemetry` agora registra segmentos por região, chefe, mortes, recompensas,
  Ultimates e usos restantes (2 testes novos, passando) — pronta para a primeira rodada humana.
* **Bot sem assistência** (`playtest.ps1 -Fresh -World -Bot`, `world/balance_bot.gd`): mira no inimigo mais próximo,
  carta mais barata que a mana paga, sem esquiva nem leitura de telégrafos; **não é um jogador**, é uma linha de base
  reprodutível. Resultado único (perfil Atual, mão básico+água, 9 PV, sem reposição de vida):
  * região 01: limpa em ~9 s de jogo, 2 PV perdidos, 3 abates;
  * região 02: **não limpa em 420 s** (1 abate; 97 % do tempo sem mana para atacar) — compatível com o achado de
    mana do modelo, mas também limitado pela qualidade do bot; **não use como veredito de dificuldade**.
  * Regiões 03–06 e chefe: **NÃO MEDIDOS** (o bot parou na 02).
* Piloto de regressão `-Route` estendido (chefe → purificação → integração → Ultimate → retorno → fim da demo, com
  verificações de câmera/HUD/vida/mana/hurtbox após o retorno): **escrito e passa lint, NÃO EXECUTADO até o fim**
  (a rota completa excede o tempo desta sessão). Pendência de verificação humana/automática.

## 2. Achados estruturais (modelo + leitura dos dados)
1. Ataque básico custa 1 de mana (`CardCatalog` força 1–10) mas a descrição diz "gratuito e infinito": contradição com a decisão original.
2. Encontros 04/05 e o chefe são limitados por **regeneração de mana**, não por spawn: o jogador passa a maior parte do tempo sem poder atacar com `max_alive` inimigos vivos. Esquiva necessária (modelo, 9 PV): ~99 % nos encontros 04–05, ~95 % no chefe.
3. Capacidade de mana presa em 4 na rota: vento (5) e vida (6) nunca são conjuráveis.
4. `melee_t3` (e `melee_t2` com Xamã) é mais rápido que o jogador: dano inevitável sem esquiva.
5. Telégrafo do tentáculo do chefe = 0,5 s: quase inevitável.
6. Ultimate indisponível na luta do chefe (só se desbloqueia ao integrar a sombra); o teste de 10 inimigos enche a carga direto, sem exigir 12 abates.
7. Duração da run (modelo): ~23–26 min sem dungeons com o perfil Atual.

## 3. Propostas (comparativo; **nada aplicado**, aguardam decisão da direção)
Perfis em `tools/balance/profiles/{atual,moderado,desafiador}.json` são **rascunhos de modelo**; os rascunhos Moderado e
Desafiador ainda não estão calibrados (Moderado: run ~10 min, esquiva no chefe ~76 %; Desafiador ≈ Atual).
O aplicador reversível (`tools/balance-profile.ps1`) **não foi construído**; hoje o caminho reversível é
`edit-card.ps1` / `edit-enemy.ps1` / `edit-encounter.ps1` (todos validam antes de gravar) + git.
Alavancas candidatas, em ordem de custo/benefício: (a) regeneração de mana ou custo do básico; (b) orçamentos e
`max_alive` das regiões 04/05; (c) velocidade `melee_t2/t3`; (d) HP/telégrafo do chefe; (e) cronograma de capacidade
(novas linhas aditivas em `UpgradeCatalog`); (f) custo de vento/vida. Mana: manter início 3, máx 10, custos inteiros.

## 4. Áudio (§7)
Painel "Áudio" no inventário (geral/música/efeitos/ambiência + mudo), persistente (`GlobalAudio.save_settings`), 5 testes.
**Escuta humana pendente:** `ui.unavailable`; lacunas Xamã/meteoro/chefe. **Licença comercial do áudio: NÃO verificada
— obrigatória antes de qualquer distribuição** (`docs/audio.md`).

## 5. Dívida técnica (§8)
Ultimate extraída de `player.gd` para `player/player_ultimate.gd` (`PlayerUltimate`); `player.gd` 997 linhas → regressão de lint do Sprint 10 resolvida.

## 6. Ranking (§12)
Auditoria apenas de leitura: **não há infraestrutura de ranking** no jogo; nada contratado, nenhuma dependência paga, nenhum backend.

## 7. Limitações / não feito
Perfis calibrados e aplicador reversível; curva de dificuldade medida 03–06; chefe e Ultimate medidos; execução completa
do piloto estendido; rota sem assistência para humanos (o bot `-Bot` serve de ponto de partida, não substitui); verificação
das 6 divergências antigas de estado; nenhuma aprovação humana de demo completa. Nada foi enviado/mesclado.
