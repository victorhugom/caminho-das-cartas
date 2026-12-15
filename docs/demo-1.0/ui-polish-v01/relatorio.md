# UI Polish V01 — Refinamento Visual RC5

Branch `feature/ui-polish-v01` (a partir de `develop` @ `00bb31f8`). Sem push, sem merge, **nenhum baseline atualizado**.
Aprovação artística final: Mateos, pelas capturas comparativas e pelo playtest da RC5.

## O que entrou

| Item | Implementação |
|---|---|
| Kit ornamental | 40 sprites curados (50 %) em `assets/gui/ui_ornamental_v01/` (painéis, botões, divisores, HUD, cantos, bordas, ícones, ornamentos). Filtro Nearest, sem escala fracionária. |
| Sistema reutilizável | `gui/ornament/ui_ornament.gd` (`UiOrnament`: texturas em cache, `panel_style`, `button_style`, `draw_panel`, `apply_to_theme`), `ornate_panel.gd` (`OrnatePanel`), `ornate_divider.gd` (`OrnateDivider`). `UiTokens.theme()` instala o kit → todo botão/painel do tema herda o visual. |
| Botões | 6 estados: normal (ouro), hover (ouro claro + texto dourado), pressed (texto 1 px abaixo), selected (violeta), disabled (violeta apagado), focus (contorno em forma, não só cor). Áreas de clique inalteradas; elementos decorativos ignoram o mouse. |
| HUD | Moldura de vida = painel do kit dimensionado por `HudGeometry.life_panel_rect(grupos)` (cresce com a vida sem deformar), anel do retrato do kit + sprite original do Maguinho. Barra inferior = peça contínua 601×46 do kit 1:1 + recorte do arco na frente das cartas; mana dentro da barra (entre as linhas douradas), munição no arco central, Ultimate preservado. Os 5 aros decorativos foram removidos dos derivados (`hud_bar_base/front.png`) porque a munição real é dinâmica. |
| Pausa/Tiragem | Título com divisor, mesa de tiragem em moldura (reserva, cartas reveladas, dica), mão em moldura, vagas = painel quadrado do kit, comparador de cartas ornamentado, botão Continuar em destaque. `DropFrame` extraído para `drop_frame.gd` (limite de linhas). |
| Modais | Reinício: painel MODAL + divisor, acima das cartas (z 200). Painéis do menu (Opções, Créditos, Ranking, Sair…): `MenuPanel` usa MODAL. Descoberta de carta: placa ornamental **acima** da carta (corrige texto sobre a mão); toast = painel do kit. Botão "Voltar ao baralho" com o tema do kit. |
| Menu principal | Preservado (já ornamentado e aprovado). |
| Mobile | Layout e dinâmica **inalterados** (sticks, disparo ao soltar, cartas, esquiva, ultimate). Só herdou a nova barra/moldura. |

## Validação

* `tools/check.ps1`: OK. gdUnit4 completo: 973 casos, 0 falhas (orphans já existentes).
* Testes novos/reescritos: `test_hud_refine_p1.gd` (geometria da barra, mana dentro da barra, munição no arco, moldura × grupos de vida, chave abaixo da moldura).
* Cenários visuais: 23 do conjunto "antes" + `ui_polish_modals` (novo). Todos `ok` (expectativas de jogo cumpridas). Os veredictos `FAIL` são só de **baseline** (mudança visual intencional; baselines não atualizados, ou sem baseline). `ritual_draw_flow` e `deck_fan_screen` também mostram `state=DIFF` contra baselines gravados em Godot 4.7.2; as execuções atuais rodam em 4.8 (`sameEnv=false`), e as 20/20 expectativas do cenário passam → diferença de motor/tempo, não da UI. Não aprovado automaticamente.
* Capturas: antes (88), depois (88), comparativos lado a lado (88).

## Pendências / limites declarados

* Não executado em aparelho; entrada mobile é simulada.
* Controles de toque: acabamento só herdado (círculos semitransparentes já legíveis); um acabamento ornamental dos botões de toque não foi feito para não arriscar o layout aprovado.
* Telas não retocadas nesta rodada: morte, fim da demo, pausa legada do lobby (`pause_screen`), painel de áudio e tutorial/diálogos — ainda no estilo anterior (herdam o tema onde usam `UiTokens.theme()`).
* Tela de coleção/baralho: só o botão; molduras em colchete mantidas.
* Dicas de teclado (números 1-3 da mão no menu de pausa, "Tab") seguem em toque — a revisar.
* Margens de nine-patch (10/12) conferidas por captura em 960×540 e 1152×648; 1920×1080/16:10/20:9 só pelos cenários de toque e HUD.
* Derivados do kit: `hud_bar_base.png`/`hud_bar_front.png` (limpos dos aros). Originais intactos na prancha.
