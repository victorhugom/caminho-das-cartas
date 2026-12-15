# Feedback pós-RC6 (RC7) — HUD-01/02/03, MOB-03, PERF-01

## MOB-03 (P0) — um só mecanismo de disparo no mobile
- Soltar o analógico de mira lança **a carta selecionada** (Básico, Água, Fogo…), pelos mesmos pontos de entrada do
  teclado/mouse (`Player._cast`, `press_slot`, alvo): custo, recarga, cargas e recusas continuam do jogador.
- Tocar na carta só seleciona. A seleção inicial é a carta Básico (o analógico continua disparando o básico por padrão).
- Cartas de tiro/instantâneas/alvo **não têm mais botão separado**. O botão "action" só aparece para poderes de
  *segurar* (UNLOCK), que não podem ser lançados na soltura.
- Sem mana/recarga: recusa única, sem gasto. Trocar de carta durante a mira vale na soltura.
- Testes: `test_touch_combat`, `test_touch_controls`, `test_touch_aim_audit`; cenários `touch_hud_*` atualizados.

## HUD-01/02/03 (P1) — barra como um único objeto
- **Revisão (RC8):** os berços/caixinhas foram removidos. Mana, munição e chaves são impressos direto na barra, todos
  na mesma linha central da faixa útil (linhas 25..36 da arte). A barra desceu 5 unidades e agora encosta na borda
  inferior da tela (sem vão), como uma barra de tarefas; leque de cartas e Ultimate acompanharam o deslocamento.
- Chaves: contador movido para o segmento esquerdo da barra, maior (altura 20 un. de design).
- Esquerda = chaves · centro = cartas + mana · direita = munição. Teste de geometria: `test_hud_refine_p1`.

## PERF-01 — Galaxy Tab S9 FE (análise sem aparelho)
Não há como perfilar no aparelho a partir deste ambiente; o que segue é análise estática + proxies de desktop.
Achados:
1. Tela da tablet ~2304×1440 com `stretch=canvas_items`: todo pixel do mundo é sombreado/iluminado em resolução nativa.
   Perfil **Desempenho** usa `viewport` stretch (resolução de design, ampliada por fator inteiro; pixel art nítida).
2. `PointLight2D` em jogador, inimigos, projéteis, props e níveis; vários com `shadow_enabled`. Desempenho: sombras
   desligadas em todas as luzes e brilho dos projéteis desligado (muitos vivos ao mesmo tempo).
3. Renderer mobile = `gl_compatibility` (já adequado). Shaders de céu/névoa são por pixel em tela cheia: o ganho
   do item 1 os reduz proporcionalmente.
4. HUD: `TouchAimIndicator` pedia `queue_redraw()` todo quadro mesmo parado — agora só durante a mira.
5. Ferramenta de medição: Configurações > Vídeo > **Qualidade gráfica** (Alta/Desempenho, padrão Desempenho no Android)
   e **Mostrar FPS** (fps, draw calls, objetos, nós, resolução) para medir no aparelho.
Pendente (precisa de aparelho): comparar FPS Alta × Desempenho nas regiões abertas e decidir cortes extras
(partículas, luzes de inimigos). Nenhuma mecânica ou balanceamento foi alterado.
