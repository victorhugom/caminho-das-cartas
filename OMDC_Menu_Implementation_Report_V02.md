# O Mistério das Cartas — Implementação do Menu Principal V0.2 (relatório)

Branch: `feature/menu-v02` (base `demo/v22-earth-spikes`). Nada foi mesclado nem enviado. **Aguarda playtest e aprovação de Mateos.**

## Arquitetura (`gui/menu/`)
Cena `main_menu.tscn` (raiz Control + `main_menu.gd`), UI numa `CanvasLayer` 60 (cobre o Hud global).
Camadas: 1 fundo · 2 luz azul pulsante · 3 personagens · 4 névoa (shader) · 5 estrelas (shader) · 6 cartas flutuantes · 7 interface · 8 transição/fade.
Scripts: `menu_backdrop` (camadas + parallax), `menu_floating_cards`, `omdc_menu_button` (normal/hover/focus/pressed/disabled/selected),
`menu_style`, `menu_panel*` (confirmação, créditos, ranking, opções, baralho), `menu_flow` (regras de continuar/novo jogo/entrada),
`menu_transition`, `menu_settings` (persistência), `menu_credits_data`, `ranking_service`, `shaders/menu_mist|menu_stars.gdshader`.
`run/main_scene` = menu. `gui/landing.tscn` permanece como legado.

## Funcional
- Continuar: habilitado só com progresso real do perfil; desabilitado e sem foco caso contrário (clique = som de "indisponível").
- Novo jogo: confirmação só se houver progresso (foco inicial em "Voltar"); `reset_progress` mantém cópia; perfil de versão futura (somente leitura) nunca é sobrescrito; transição (bloqueia input, UI some, luz intensifica) → fluxo existente (Lobby/intro). Sem cutscene/diálogo novo.
- Baralho: coleção permanente real (CardCatalog/perfil), cartas não possuídas ocultas; texto distingue coleção × mão/reserva.
- Ranking global: estados carregando/indisponível/erro/vazio; **sem dados falsos**. Hoje exibe "indisponível (serviço não configurado)".
- Opções: geral/música/efeitos (buses reais), modo de janela, resolução, reduzir movimento; persistidos.
- Créditos: autoria real (Mateos Prestes, Victor Hugo Marques; ver `menu_credits_data.gd`). Sair: confirmação + `quit`.
- Navegação mouse/teclado/controle com foco circular pulando desabilitados; Esc/ui_cancel volta; painéis prendem o foco e o devolvem.
- Reduzir movimento: arte plana aprovada (splash), sem parallax/animações; navegação intacta.

## Gates
| Gate | Veredito | Evidência |
|---|---|---|
| G1 projeto abre sem erros | PASS | cenários `menu_*`: 0 erros do motor; `check.ps1` OK |
| G2 fidelidade visual | PARTIAL / aguarda humano | PNGs em `omdc-runs/menu_*`; layout em proporção fluida (protótipo é 1280×720 fixo); fonte serifa de sistema e `title.png` provisórios |
| G3 navegação mouse/teclado/controle | PASS (mouse/teclado simulados) / SKIP controle físico | `menu_navigation`, testes de foco; controle apenas por ações `ui_*` simuladas |
| G4 animações/parallax sem artefato | PASS (técnico) | teste: deslocamento limitado a `MAX_SHIFT` e à sobre-escala; arte cobre 5 proporções em todos os extremos; `menu_parallax` |
| G5 saves/novo jogo | PASS | `test_main_menu.gd` (continue/overwrite/cópia/versão futura) |
| G6 configurações persistentes | PASS | `test_menu_presentation.gd` (roundtrip, fallback, sliders→buses) |
| G7 transições de cena | PASS | `menu_new_game_transition`: menu→Lobby, 1 aviso de navegação pré-existente (572 arestas) |
| G8 áudio/feedback | PARTIAL | cues `ui.navigate/confirm/cancel/unavailable` ligados; música `play_menu` reutiliza MUS_002 provisória. **Não avaliado por escuta** |
| G9 responsividade/performance | PARTIAL | cobertura de arte testada em 5 proporções. **Cenários `menu_aspect_*` não redimensionam a janela (todos 1152×648): sem evidência visual real em outras proporções.** Medição de frame time NÃO executada; sem alocação por quadro além dos pontos do rastro |
| G10 sem regressão de gameplay | PASS (escopo testado) | 55 casos gdUnit (menu, perfil, áudio, menus/build) 0 falhas; `boot_landing` e `landing_to_lobby` rodam |

Testes novos: `tests/test_main_menu.gd` (18), `tests/test_menu_presentation.gd` (6); 13 cenários `tests/visual/scenarios/menu_*.json`.

## Impactos e pendências
- Trocar `main_scene` altera o que `boot_landing`/`landing_to_lobby` exercitam: **baselines não foram tocados**; revisar ao aprovar.
- `project.godot`: apenas `main_scene` pertence a esta entrega (diff do plugin godot_mcp é de terceiros, não incluído).
- Pendências externas: backend do ranking global (endpoint/credenciais), música definitiva do menu, confirmação do texto dos créditos, licença comercial do áudio, escolha final de fonte/título, teste com controle físico, medição de performance em hardware-alvo, ajuste de cenário de proporções.
- Ativos: definitivos = arte do pacote V0.2 aprovado; provisórios = `title.png`, fonte serifa, MUS_002.
