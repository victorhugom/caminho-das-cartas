# O Mistério das Cartas — Menu Principal V0.2 · Relatório de implementação e validação técnica

Branch `feature/menu-v02` (base `demo/v22-earth-spikes`). Commit de implementação preservado: `7069b6c2`. A validação técnica está no commit seguinte.
**Nada foi mesclado nem enviado. Nenhuma baseline foi alterada.** O menu está pronto para o playtest presencial de Mateos; a aprovação final (artística, sonora, controle físico) é humana e continua **pendente**.

## 1. Resumo da etapa de validação técnica

| Frente | Resultado |
|---|---|
| Performance | 10 configurações medidas por 60 s (após 5 s de aquecimento) + 2 medições da transição. Limitado a 60 FPS: P99 16,81 ms, 0 quadros acima de 25 ms. Com vsync em 120 Hz: P99 ≤ 10,5 ms. Sem limite: 1.270–1.770 FPS. |
| Responsividade | Menu executado em 6 resoluções exatas (4 também em janela/tela cheia reais). Layout, fonte, hover e clique conferidos em todas. Emulação validada contra execuções reais (layout idêntico; diferença média de pixel ≈ 2/255). |
| Regressões | Aviso de navegação confirmado como pré-existente (é do Lobby). `boot_landing`/`landing_to_lobby` tinham perdido o propósito ao trocar a cena principal: foram fixados na cena legada. Estratégia de baselines proposta (§5), nada aprovado. |
| Auditoria visual/sonora | 4 defeitos reais corrigidos (§7). Avaliação por escuta e controle físico: **pendentes de playtest humano**. MUS_002 continua provisória. |

## 2. Ambiente e metodologia das medições

| Item | Valor |
|---|---|
| CPU / RAM | Intel Core i5-8400 (6 threads) · 15,9 GB |
| GPU / driver | NVIDIA GeForce RTX 3060 (12 GB) · driver 610.88 · Vulkan 1.4.341 |
| Renderer | Godot 4.7.2 (Steam) · Forward+ (Vulkan) |
| SO / monitor | Windows 11 Pro 10.0.26200 · 1920×1080 a **119,98 Hz** |
| Condições | Janela real (nunca headless), áudio com driver Dummy, projeto espelhado num *testbed* isolado (`user://` próprio), sem outros processos de teste simultâneos, tempo real (sem `--fixed-fps`). Aquecimento de 5 s descartado; 60 s medidos por configuração. |
| Carga "ativa" | Entrada de parallax varrendo −1…1 em órbita contínua; seta ↓ a cada 1,5 s (hover/foco/partículas/cartas reagindo); painel de Opções aberto/fechado a cada 12 s (5 ciclos por medição). Splash confirmada como o jogador faz (Enter). |
| Métricas | Intervalo entre quadros por `Time.get_ticks_usec` (inclui a espera do vsync), `Performance` (draw calls, VRAM, memória estática), `RenderingServer` (tempo de render CPU/GPU do viewport). Percentis sobre todos os quadros. |
| Ferramentas | `tools/perf/menu_perf.gd` + `tools/perf/run_menu_perf.ps1` (novas, fora das builds). JSON bruto de cada medição em `docs/menu-v02/evidence/perf/`. |

**Limitações honestas.** (1) Não existe "hardware de referência" definido no projeto: os números são da máquina de desenvolvimento (CPU de 2018, GPU de média gama) e **não** provam desempenho em PCs mais fracos nem em dispositivos móveis. (2) O monitor roda a 120 Hz; por isso a medição "vsync" mira 8,33 ms e o orçamento de 16,67 ms/60 FPS foi verificado com o limitador em 60 FPS (C/D) e pela folga das medições sem limite. (3) "RAM" é a memória estática do Godot (`OS.get_static_memory_usage`), não o *working set* do processo. (4) Em 1920×1080 a medição foi em tela cheia (§4); 2560×1440 não foi medido em desempenho.

## 3. Resultados de performance

| Configuração | Janela | Quadros | FPS médio | FPS mín. (1 s) | Frame ms médio | P95 | P99 | Máx. | >25 ms | CPU render ms | GPU ms (méd/P95) | Draw calls (méd/máx) | VRAM MB | RAM Godot MB (início → fim) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A. Normal · vsync (120 Hz) · 1152×648 | 1152×648 | 7200 | 120.0 | 119.4 | 8.33 | 8.86 | 9.95 | 11.8 | 0 | 0.16 | 0.80 / 2.28 | 74 / 101 | 206 | 99 → 102 |
| B. Reduzido · vsync (120 Hz) · 1152×648 | 1152×648 | 7200 | 120.0 | 119.8 | 8.33 | 9.21 | 10.04 | 11.0 | 0 | 0.14 | 0.97 / 2.03 | 63 / 88 | 206 | 99 → 101 |
| C. Normal · limitado a 60 FPS · 1152×648 | 1152×648 | 3602 | 60.0 | 60.0 | 16.67 | 16.68 | 16.81 | 17.6 | 0 | 0.16 | 1.78 / 3.94 | 74 / 101 | 206 | 99 → 101 |
| D. Reduzido · limitado a 60 FPS · 1152×648 | 1152×648 | 3602 | 60.0 | 60.0 | 16.67 | 16.68 | 16.86 | 17.2 | 0 | 0.14 | 0.99 / 1.88 | 63 / 88 | 206 | 99 → 101 |
| E. Normal · sem limite · 1152×648 | 1152×648 | 94130 | 1568.8 | 1357.9 | 0.64 | 0.78 | 0.89 | 10.8 | 0 | 0.13 | 0.19 / 0.21 | 74 / 100 | 206 | 99 → 125 |
| F. Reduzido · sem limite · 1152×648 | 1152×648 | 106084 | 1768.0 | 1501.3 | 0.57 | 0.70 | 0.80 | 10.6 | 0 | 0.12 | 0.06 / 0.08 | 62 / 88 | 206 | 99 → 125 |
| G. Normal · vsync · 1920×1080 (tela cheia) | 1920×1080 | 7200 | 120.0 | 119.3 | 8.33 | 8.77 | 9.49 | 14.4 | 0 | 0.16 | 1.42 / 2.05 | 74 / 101 | 240 | 101 → 105 |
| H. Reduzido · vsync · 1920×1080 (tela cheia) | 1920×1080 | 7200 | 120.0 | 119.3 | 8.33 | 9.39 | 10.42 | 14.4 | 0 | 0.15 | 0.72 / 0.94 | 63 / 88 | 240 | 101 → 105 |
| I. Normal · sem limite · 1920×1080 (tela cheia) | 1920×1080 | 76305 | 1271.7 | 1177.9 | 0.79 | 1.01 | 1.19 | 13.9 | 0 | 0.14 | 0.38 / 0.43 | 74 / 100 | 240 | 101 → 120 |
| J. Reduzido · sem limite · 1920×1080 (tela cheia) | 1920×1080 | 93400 | 1556.6 | 1223.4 | 0.64 | 0.79 | 0.94 | 14.1 | 0 | 0.12 | 0.11 / 0.15 | 62 / 88 | 240 | 101 → 129 |

Transição de Novo jogo (8 s, a cena de destino não é trocada para medir só o efeito):

| Configuração | Janela | Quadros | FPS médio | FPS mín. (1 s) | Frame ms médio | P95 | P99 | Máx. | >25 ms | CPU render ms | GPU ms (méd/P95) | Draw calls (méd/máx) | VRAM MB | RAM Godot MB (início → fim) |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Transição Novo jogo · normal · vsync | 1152×648 | 961 (8 s) | 120.0 | 119.7 | 8.34 | 8.82 | 9.68 | 11.1 | 0 | 0.16 | 0.88 / 3.20 | 78 / 80 | 206 | 99 → 100 |
| Transição Novo jogo · reduzido · vsync | 1152×648 | 961 (8 s) | 120.0 | 120.0 | 8.33 | 9.95 | 10.17 | 10.6 | 0 | 0.15 | 1.75 / 2.77 | 67 / 68 | 206 | 99 → 100 |

**Leitura**

- **Meta de 60 FPS / 16,67 ms: atendida com folga.** Limitado a 60 FPS o intervalo é 16,67 ms (P99 16,81 e 16,86 ms; máx. 17,6 ms; 0 quadros > 25 ms). Sem limite o menu roda a ~1.270–1.770 FPS (média 0,57–0,79 ms/quadro): o orçamento de 60 FPS é usado em ~4–5 %.
- **Estabilidade durante animações:** FPS mínimo por segundo ≥ 119,3 com vsync (120 Hz) em todas as configurações; nenhum quadro > 25 ms; nenhum > 33 ms; o pior pico foi 14,4 ms (tela cheia 1080p, quadro isolado). A transição narrativa manteve 120 FPS (P99 ≤ 10,2 ms).
- **Normal × reduzido:** o modo reduzido tem menos draw calls (74 → 63, −15 %; transição 78 → 67) e o GPU cai de 0,19 → 0,06 ms (1152×648) e 0,38 → 0,11 ms (1080p) sem limite, ≈ 3× mais barato; média de quadro 0,64 → 0,57 ms. Com vsync o tempo de GPU medido é dominado pelo estado de energia da placa (baixa carga) e **não** deve ser comparado entre linhas A/B/G/H.
- **VRAM:** 206 MB (1152×648) · 240 MB (1080p), dos quais 122/128 MB em texturas; idêntica entre normal e reduzido (as camadas continuam carregadas no modo reduzido). Constante durante os 60 s.
- **RAM (Godot):** 99 → 101–102 MB em 60 s nas configurações com vsync/limite; o crescimento nas medições sem limite (99 → 120–129 MB) é proporcional ao nº de quadros e é compatível com os 4 *arrays* de amostras do próprio medidor (~100 mil quadros); a contagem de objetos oscila de 3.276 a 3.365 (painel aberto/fechado) e volta a ~3.285, **sem tendência de vazamento**. Não foi feito um experimento separado que isole o medidor (hipótese, não prova).
- **Draw calls:** 74 médios (máx. 101) com painéis abertos; 15 na splash.
- **Alocação por quadro:** não medida diretamente; sem `Array` novo por quadro no código do menu, exceto o anel de 12 pontos dos rastros das cartas (a cada 45 ms) — registrado como limitação.

## 4. Responsividade

**Por que dois métodos.** O Windows limita qualquer janela ao tamanho máximo do monitor: um pedido de 2560×1440 virou 1924×1061 neste monitor 1920×1080 (descoberto ao executar o antigo cenário "ultrawide": a janela era sempre 1152×648). Causa raiz adicional **no próprio jogo**: `MenuSettings.apply()` forçava a janela a 1152×648 em toda abertura, mesmo sem escolha do jogador (corrigido, §7). Solução:

1. **Cenários reais** (`menu_res_1280x720|1280x800|1024x768`, janela real; `menu_res_1920x1080`, tela cheia real). A resolução efetiva sai do próprio relatório do cenário (`viewport_size`) e da sonda `layout`.
2. **Harness exato** (`tests/visual/menu_res_harness.gd`, `tools/visual/run_menu_res.ps1`): o menu roda dentro de um `SubViewport` de L×A pixels reais que reproduz o esticamento do projeto (`canvas_items` + `EXPAND`, base 1152×648); hover e clique entram por `push_input` nas posições reais dos botões. Usado nas 6 resoluções, inclusive as que excedem o monitor.

**Validação cruzada (real × exato):** nas 4 resoluções que o SO permite, tamanho de botão, fonte e estado (hover/painel/créditos) são idênticos nos dois métodos e a diferença média entre capturas é 1,5–2,3 de 255 (camadas animadas) — `evidence/resolutions/real_vs_exact_crosscheck.json`.

| Pedida | Efetiva (px) | Execução | Unidades de layout | Fonte dos botões (px efetivos) | Botões dentro da tela / sobrepostos | Hover real | Clique real: Opções / Créditos | Capturas |
|---|---|---|---|---:|---|---|---|---|
| 1280×720 | 1280×720 | janela real + exato | 1152×648 | 22.0 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_1280x720_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_1280x720_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_1280x720_credits_by_click.jpg) |
| 1920×1080 | 1920×1080 | tela cheia real + exato | 1152×648 | 33.0 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_1920x1080_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_1920x1080_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_1920x1080_credits_by_click.jpg) |
| 2560×1440 | 2560×1440 | exato (SubViewport) | 1152×648 | 44.0 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_2560x1440_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_2560x1440_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_2560x1440_credits_by_click.jpg) |
| 1280×800 | 1280×800 | janela real + exato | 1152×720 | 22.0 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_1280x800_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_1280x800_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_1280x800_credits_by_click.jpg) |
| 2560×1080 | 2560×1080 | exato (SubViewport) | 1536×648 | 33.0 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_2560x1080_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_2560x1080_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_2560x1080_credits_by_click.jpg) |
| 1024×768 | 1024×768 | janela real + exato | 1152×864 | 17.6 px | true / false | sim | sim / sim | [menu](docs/menu-v02/evidence/resolutions/exact_1024x768_menu.jpg) · [opções](docs/menu-v02/evidence/resolutions/exact_1024x768_options_by_click.jpg) · [créditos](docs/menu-v02/evidence/resolutions/exact_1024x768_credits_by_click.jpg) |

Verificações por execução: título, coluna de botões, rótulo "Mundo do Vazio" e painéis dentro da tela; botões sem sobreposição; hover muda a seleção para "Baralho"; clique real abre Opções e Créditos (as áreas clicáveis coincidem com os retângulos visíveis, também em 21:9 e 4:3).

**Observações visuais** (capturas em `docs/menu-v02/evidence/resolutions/`):

- **16:9 (720p, 1080p, 1440p):** composição idêntica à do protótipo, escalada; texto legível (22 → 44 px de fonte).
- **16:10 e 4:3:** a arte cobre sem barras e os personagens permanecem inteiros; mais área vertical livre sob a coluna (136 e 229 unidades). Em 4:3 a fonte é 17,6 px (piso de escala 0,75): legível, mas é o menor tamanho do conjunto.
- **21:9:** a coluna e o título ficam proporcionalmente à esquerda, os personagens à direita; sem esticar a arte.
- **Limite de resolução da arte:** em 2560×1440 as camadas dos personagens ficam levemente suaves (a arte aprovada tem resolução menor); sem halos nem bordas de máscara visíveis nas ampliações inspecionadas.
- **Cobertura da arte** continua testada por teste unitário (`test_art_covers_every_aspect_ratio_even_at_maximum_parallax`), mas **não** é mais usada como prova de responsividade.

## 5. Regressões

### 5.1 Aviso de navegação na transição Menu → Lobby
`Navigation map synchronization had 572 edge error(s)…` — **pré-existente e do Lobby, não do menu.** Evidências:

1. A baseline aprovada de `landing_to_lobby` (aprovada em 2026-12-05, antes de qualquer arquivo do menu) já lista esse aviso no seu `log_baseline`.
2. `lobby_walk` carrega o Lobby diretamente (o menu nem é instanciado) e emite o mesmo aviso no quadro 1.
3. `docs/ai-dev-environment/limitations-and-pending.md`, `migration-4.7-audit.md` e `technical-backlog.md` registram "malha de navegação com 572 arestas sobrepostas" como estado conhecido.
4. Na transição do menu (`menu_new_game_transition`) ele aparece uma vez, no quadro ~112, quando o Lobby carrega: é o único aviso/erro da execução.

### 5.2 `boot_landing` e `landing_to_lobby` após trocar `main_scene`
**Sim, o propósito foi comprometido** (confirmado por execução, não só por inspeção): ambos usavam `"scene": ""` (cena principal). Com o menu como principal, `boot_landing` passou a capturar o menu e `landing_to_lobby` falhava (`op 'call' failed… _on_start_button_pressed`, nunca chegando ao Lobby: cena final `main_menu.tscn`).
Correção mínima (definição do cenário, **não** baseline): `"scene": "res://gui/landing.tscn"` nos dois, preservando o teste da tela de entrada legada e da cadeia loading → Lobby. Cobertura da nova cena principal: `menu_boot_default` (cena padrão do projeto = menu) e `menu_new_game_transition` (menu → Lobby). Comparação com as baselines existentes (somente leitura):

| Cenário | Veredito `compare.mjs` | Detalhe |
|---|---|---|
| `boot_landing` | **PASS** | snapshot idêntico, estado igual, 0 erros novos |
| `landing_to_lobby` | FAIL (pré-existente) | `landing` idêntico, `loading` similar, **`lobby_loaded` SSIM 0,27**: o Lobby mudou desde a baseline (arte/cena); estado igual, 0 erros novos |
| `lobby_walk` (sem menu) | FAIL (pré-existente) | os 3 snapshots do Lobby com SSIM 0,21–0,29: **mesma divergência sem o menu envolvido** |

Conclusão: a divergência visual do Lobby é anterior e independente do menu (o `levels/lobby.tscn` tem alteração de terceiros no working tree; ver CLAUDE.md, "baselines com diferença esperada").

### 5.3 Estratégia proposta para as baselines (nada foi aprovado ou sobrescrito)
1. **Manter** as baselines de `boot_landing` e `landing_to_lobby` como estão (agora fixadas na tela legada). `boot_landing` já passa.
2. **Revisão humana única do Lobby** (marco): as baselines de Lobby (`landing_to_lobby/lobby_loaded`, `lobby_*`, etc.) divergem pela arte V2.2, não pelo menu. Aprovar por `run_suite.ps1 -Approve` *depois* de olhar o `report.html` de cada uma.
3. **Criar baselines novas** dos cenários `menu_*` só depois do playtest de Mateos (aprovação artística): estado exato (fase/seleção/layout) é determinístico; imagens usam SSIM porque shaders de névoa/estrelas e cartas usam relógio próprio (`image_determinism=false`, justificado no JSON). Rodar `determinism.ps1 -Runs 3` antes.
4. Decidir se `landing.tscn` será removida: se sim, remover os dois cenários legados no mesmo commit; se não, mantê-los fixados.
5. `coverage.json`: adicionada a regra `gui/menu/**` → 15 cenários do menu, para o gate G5.

## 6. Auditoria visual e sonora (protótipo V0.2 aprovado como referência)

Comparativo lado a lado: `evidence/visual/prototype_vs_implementation_1280x720.jpg`.

| Item | Método | Resultado | Pendência humana |
|---|---|---|---|
| Fidelidade da composição | Protótipo × implementação em 1280×720 | Mesmo enquadramento (título à esquerda, coluna de 7 botões, personagens à direita, rótulo "Mundo do Vazio"). Diferenças deliberadas: rótulos Baralho/Opções (pedidos), fonte serifada de sistema (provisória), dica de teclado. **Corrigido:** o ícone ▷ de "Continuar" desabilitado virava "·" (o protótipo mantém ▷ esmaecido). | Aprovação artística |
| Qualidade do parallax | Sonda de posição por camada em 3 entradas fixas | Camadas deslocam-se em proporção 0,3 : 1 : 1,5 — entrada +1,0: fundo +1,4 px, personagens +4,7 px, névoa +7,0 px; entrada (−1; +0,6): −1,9 / −6,4 / −9,5 px; limitado por `MAX_SHIFT` e pela sobre-escala; teste confirma que nenhuma borda aparece nas 5 proporções × 4 diagonais. `evidence/visual/parallax_center_right_leftdown.jpg` | Sentir o "peso" do movimento com mouse real |
| Artefatos nas camadas reconstruídas | Ampliação de recortes a 2560×1440 e extremos do parallax | Sem halos, serrilhado de máscara ou emendas visíveis; arte suave em QHD (limite da fonte). | Olho humano em monitor real |
| Intensidade dos shaders | Capturas em 6 resoluções + modo reduzido | Névoa e estrelas discretas (não encobrem o texto dos botões); pulso da luz 0,65 ± 0,15; reduzido troca para a arte plana aprovada. | Ajuste fino se Mateos quiser mais/menos |
| Fluidez das cartas | Teste de passos por quadro (900 quadros a 60 FPS, 2 reações) | **Defeito real corrigido:** ao selecionar um botão a carta "teleportava" até 198 px num quadro; agora o deslocamento é suavizado e limitado (150 px/s): ≤ 4 px/quadro, rotação ≤ 0,3 rad. | Fluidez percebida |
| Feedback visual dos botões | Capturas (foco/hover/pressionado/desabilitado) | Estados distintos; **corrigido:** o halo de foco era um retângulo com borda visível, agora 3 camadas suaves. | Aprovação artística |
| Transição narrativa | `menu_new_game_transition` (frames `t_start/t_mid/t_dark/t_black`, `evidence/visual/transition_sequence.jpg`) | Entrada bloqueada; interface some; luz intensifica; zoom limitado nos personagens; escurece e entra no Lobby (cena real). Sem cutscene/diálogo novos. 120 FPS durante a transição. | Ritmo/emoção da transição |
| Efeitos sonoros (comportamento) | `tests/test_menu_audio_feedback.gd` (3 testes) | `ui.navigate/confirm/cancel/unavailable` existem, têm áudio, usam o bus UI, tocam com a pausa; cada ação do menu dispara o cue certo (navegar, indisponível, confirmar, Esc/Voltar); 40 pedidos simultâneos de navegação nunca excedem `max_voices` (cooldown 50 ms). | **Escuta**: timbre, volume, fadiga |
| Música | — | `MUS_002` continua **PROVISÓRIA** (nenhuma música definitiva do menu foi entregue; licença comercial do áudio não verificada). | Escuta + decisão de música definitiva |
| Controle físico | — | **NÃO TESTADO**: navegação por ações `ui_*` simuladas apenas. | Testar com controle real |

## 7. Problemas identificados e corrigidos nesta etapa

| # | Problema | Evidência | Correção |
|---|---|---|---|
| 1 | O jogo forçava a janela a 1152×648 a cada abertura (e ignorava o tamanho de abertura), invalidando a responsividade. Mudar só "Reduzir movimento" gravava a resolução e passava a controlar a janela. | Cenário "ultrawide" 1720×720 gerava captura 1152×648 | `MenuSettings.window_managed`: só mexe na janela depois de uma escolha de vídeo do jogador; `save()` só grava vídeo se gerenciado; 1 teste novo |
| 2 | Painéis largos (Opções/Baralho) cobriam metade do título e deixavam botões "fantasmas" ao lado | Capturas 2560×1440 | Painel posicionado à direita da coluna; título e coluna recuam a 30 % com painel aberto |
| 3 | Carta flutuante "teleportava" (198 px/quadro) ao reagir à seleção | `test_floating_cards_move_smoothly…` falhou com 197,9 antes da correção | Atração suavizada e limitada |
| 4 | Ícone ▷ de "Continuar" virava "·" desabilitado; halo de foco com caixa visível | Comparação com o protótipo | Mantido o ícone; halo em 3 camadas |
| 5 | Cenários `menu_aspect_*` não validavam nada (janela sempre 1152×648) | `viewport_size` do relatório | Substituídos por `menu_res_*` (janela real) + harness exato |
| 6 | `boot_landing`/`landing_to_lobby` perderam o propósito com a nova `main_scene` | Execução: `op 'call' failed`, cena final = menu | Fixados na `landing.tscn` legada (baselines intactas); `menu_boot_default` novo |
| 7 | **Infraestrutura de teste:** o *testbed* guardava `settings.cfg` entre execuções (o script limpava o diretório errado), então uma medição "reduzido" deixou o modo reduzido ligado nas execuções seguintes (cenário `menu_parallax` congelado: 2 quadros distintos). Detectado e corrigido antes de usar os resultados. | `distinct frames` 2/130 → 130/130 | `run_scenario.ps1`, `run_menu_res.ps1`, `run_menu_perf.ps1` limpam `settings.cfg`/`audio_settings.cfg` do user dir real do testbed |
| 8 | Medidor: argumentos do Godot truncados por uma construção de array do PowerShell (medição travava) | Timeout reproduzido | Argumentos montados passo a passo |

Também validado: `tools/check_export.ps1 -Boot` — o pacote exportado (59,1 MB) carrega sem erros de script, sem arquivos de dev, e as 6 cartas pelo catálogo.

## 8. Estado dos dez gates (atualizado)

| Gate | Veredito | Evidência / ressalva |
|---|---|---|
| MENU-G1 Projeto abre sem erros | **PASS** | 0 erros do motor em todos os cenários do menu; `check.ps1` OK; `check_export.ps1 -Boot` OK |
| MENU-G2 Fidelidade visual | **PARCIAL — aguarda aprovação humana** | Comparativo com o protótipo; fonte e `title.png` provisórios; 2 desvios corrigidos (▷, halo) |
| MENU-G3 Navegação mouse/teclado/controle | **PASS (mouse e teclado) · SKIP (controle físico)** | Hover/clique reais em 6 resoluções; foco circular por teste/cenário; controle só simulado por `ui_*` |
| MENU-G4 Animações/parallax sem artefatos | **PASS (técnico)** | Parallax em camadas medido; sem bordas reveladas; salto de carta corrigido; percepção humana pendente |
| MENU-G5 Saves e novo jogo | **PASS** | 18 testes de integração (continuar/sobrescrita/cópia/perfil de versão futura) |
| MENU-G6 Configurações persistentes | **PASS** | Roundtrip/fallback testados; bug da janela corrigido (§7.1) |
| MENU-G7 Transições de cena | **PASS** | Menu → Lobby (cena real); fixação dos cenários legados; pacote exportado inicia |
| MENU-G8 Áudio e feedback | **PARCIAL — escuta pendente** | Ligação/limites/cooldown testados; MUS_002 provisória; avaliação sonora e mixagem = playtest humano |
| MENU-G9 Responsividade e performance | **PASS (com ressalvas)** | 6 resoluções exatas + 4 reais; 60 FPS com folga; ressalva: sem hardware de referência definido, QHD sem medição de desempenho, RAM/alocação por quadro com limitações (§2–3) |
| MENU-G10 Sem regressão no gameplay | **PASS (escopo testado)** | Só `gui/menu`, `project.godot` (main_scene), cenários e ferramentas; suítes de perfil/áudio/menus-e-build passam; `lobby_walk`/`landing_to_lobby` divergem da baseline **sem relação com o menu** (§5) |

Nenhum gate foi dado como "aprovado" por inferência: onde depende de escuta, olho ou controle físico, está PARCIAL/SKIP.

## 9. Testes e validações executadas

- gdUnit4: `test_main_menu.gd` (18), `test_menu_presentation.gd` (8), `test_menu_audio_feedback.gd` (3) = **29 casos, 0 falhas**; junto com perfil, áudio e menus/build: **60 casos, 0 falhas** na rodada final. `check.ps1` OK.
- Cenários visuais: 15 do menu + `boot_landing`, `landing_to_lobby`, `lobby_walk` (0 erros do motor, exceto o aviso de navegação do Lobby).
- Harness exato: 6 resoluções · Medições: 12 JSON em `docs/menu-v02/evidence/perf/`.

## 10. Arquivos desta etapa

- **Corrigidos:** `gui/menu/main_menu.gd` (painéis, véu, `layout_report`), `gui/menu/menu_settings.gd`, `gui/menu/menu_floating_cards.gd`, `gui/menu/omdc_menu_button.gd`, `tests/test_menu_presentation.gd`, `tests/visual/scenarios/boot_landing.json`, `landing_to_lobby.json`, `tests/visual/coverage.json`, `tools/visual/run_scenario.ps1` (borderless/fullscreen opcionais + limpeza de configurações do testbed).
- **Novos:** `tests/test_menu_audio_feedback.gd`, `tests/visual/menu_res_harness.gd`, `tools/visual/run_menu_res.ps1`, `tools/perf/menu_perf.gd`, `tools/perf/run_menu_perf.ps1`, 5 cenários (`menu_res_*`, `menu_boot_default`), `docs/menu-v02/evidence/` (JSON de medição + capturas reduzidas).
- **Removidos:** `menu_aspect_16x10|4x3|small|ultrawide.json` (não validavam nada).
- **Não tocados:** baselines; assets artísticos; arquivos de terceiros no working tree (`xama_sprite_frames.tres`, `enemyXama.tscn`, `lobby.tscn`, lista de plugins em `project.godot`, `.import`/`.uid` alheios).

## 11. Pendências para validação humana (playtest presencial)

1. **Escuta** (menu): SFX de navegação/confirmar/voltar/indisponível, mixagem com a música, transição sonora splash → menu → jogo. `MUS_002` provisória; música definitiva e licença comercial do áudio seguem sem decisão.
2. **Controle físico**: navegação, confirmar, voltar, foco consistente, Opções com direcional.
3. **Olho humano**: composição vs protótipo, parallax com mouse real, intensidade da névoa/estrelas, fluidez das cartas, glow dos botões, ritmo da transição, legibilidade em 4:3 (17,6 px).
4. **Em máquinas/monitores reais**: 1440p, 21:9, monitor 60 Hz; definir o hardware de referência.
5. **Fluxo com progresso real**: Continuar habilitado, Novo jogo com confirmação e arquivamento (cobertos por teste; falta ver no jogo).
6. Decisões externas: backend do ranking global (hoje "indisponível"), texto dos créditos, fonte/título definitivos, destino da `landing.tscn`, aprovação das baselines (§5.3).

## 12. Roteiro do playtest presencial

**Abrir:** Godot 4.7.2 → abrir o projeto → F5 (a cena principal já é o menu). Sem editor: `tools\playtest.ps1` não é necessário; o jogo inicia direto no menu.
**Atalhos úteis:** `OMDC_REDUCE_MOTION=1` (variável de ambiente) liga o modo reduzido sem passar pelo menu; Opções → Reduzir movimento faz o mesmo e persiste.

1. Splash: Enter, clique e botão do controle iniciam. 2. Mouse: passar sobre cada botão (hover/som/cartas), clicar. 3. Teclado: ↑/↓, Enter, Esc em cada painel. 4. Controle: direcional/A/B. 5. Continuar: sem progresso aparece desabilitado e toca "indisponível"; com progresso (conclua uma jornada) aparece habilitado. 6. Novo jogo: sem progresso entra direto; com progresso pede confirmação e arquiva o perfil. 7. Baralho: coleção permanente (cartas não obtidas ocultas). 8. Ranking: estado "indisponível", sem dados falsos. 9. Opções: volumes (Geral/Música/Efeitos), tela cheia/janela, resolução, reduzir movimento; fechar e reabrir o jogo para ver a persistência. 10. Créditos e Sair (confirmação). 11. Transição de Novo jogo até o Lobby. 12. Redimensionar/maximizar a janela e observar o enquadramento.

Marcar em cada item: OK / ajuste necessário / reprovado. Nada será mesclado antes da sua aprovação.
