# UI Polish V02 e Personalização dos Controles Mobile (RC6)

Branch `feature/ui-polish-v02` (sobre `feature/ui-polish-v01`). Sem push/merge; **nenhum baseline atualizado**. Aprovação definitiva: próximo playtest humano.

## Entregue

| Pedido | Implementação |
|---|---|
| Moldura da vida | Peça única e orgânica: medalhão (anel do retrato + disco) + faixa estreita que acompanha os triângulos de vida (placas superior/inferior do kit, só a coluna do meio é esticada, na horizontal) + terminal ornamental (`curl_right`) à direita. Cresce com a capacidade (`HudGeometry.life_band_rect`, 1 coluna por grupo, 2ª linha a partir do 4º). Sem números, vida perdida preservada, comportamento do Monstro intocado. |
| Mana | Voltou ao centro, imediatamente abaixo das 3 cartas, centralizada e simétrica, 3→10 unidades dentro da moldura; sem sobrepor cartas/Ultimate. |
| Munição | Segmento direito da barra (entre o arco e a Ultimate), mesmo desenho de pontos, centrada no segmento. |
| Barra | Compacta: 35 colunas da linha reta cortadas de cada lado (uniformes, nada esticado) → 531 px; terminais e arco intactos; Ultimate livre do terminal. Leque de 3 cartas, seleção e continuidade no lobby preservados. |
| Mira (auditoria) | Ver abaixo. |
| Configurações | Novo `SettingsPanel` (Áudio · Vídeo · Controles) no menu de pausa: Configurações · Reiniciar · Voltar ao Lobby (+ Continuar). Reutiliza `AudioSettingsPanel` e `MenuSettings` (sem duplicar lógica). Em toque, "Personalizar controles touch". Esc/Tab saem das configurações antes de fechar o menu. |
| Editor de controles | `TouchLayoutEditor`: prévia do jogo pausado, selecionar/arrastar cada controle (mover, mirar, ação, esquiva, Ultimate, Agir, Inventário), seleção destacada, limite pela área segura, aviso de sobreposição (inclui a faixa da mão), combate desativado (árvore pausada + camada que engole o ponteiro), Salvar / Cancelar / Restaurar padrão, tamanho individual, opacidade, zonas mortas (mov./mira). |
| Persistência | `TouchLayoutPrefs` em `user://touch_layout.cfg`, separado do save: posições normalizadas à área segura, valores inválidos descartados individualmente, arquivo ausente/corrompido = padrão. Padrão de fábrica = ausência de preferências (layout aprovado intacto). Vale também para os controles do Monstro. |

## Auditoria da mira (toque)

Verificado em código e por teste (`tests/test_touch_aim_audit.gd`) com um Player real:

* A direção vem **sempre** do analógico, qualquer que seja a carta selecionada; soltar dispara o tiro **básico** (nunca a carta selecionada); tocar na carta só seleciona (inclusive com um 2º dedo durante a mira — nada dispara nem cancela).
* **Defeito encontrado e corrigido:** cartas de ponto no chão (meteoro/dirigidas) usam a força do analógico como distância, mas `select()` não relia a mira; trocar de carta depois de mirar deixava a distância desatualizada (a carta "pulava" para o alcance máximo). Agora `select()` reaplica a mira.
* **Indicador:** a linha é sempre a mesma linguagem do analógico; a carta de ponto no chão acrescenta **um** anel no ponto de impacto (o mesmo que o botão de ação usaria). Cartas de tiro não acrescentam nada.
* Sem mana ou em recarga: a soltura espera no máximo `FIRE_BUFFER` e é descartada, nada fica pendente; cancelamento (foco/toque cancelado) não dispara. Monstro: testes `test_monster_touch` seguem verdes.
* Sem alteração de balanceamento ou da natureza das habilidades.

## Validação

* `tools/check.ps1`: OK. gdUnit4 completo: **997 casos, 0 falhas** (orphans já existentes).
* Testes novos: `test_touch_layout_prefs` (padrão, persistência, valores inválidos, normalização entre resoluções, área segura, zonas, sobreposição), `test_touch_layout_editor` (arrastar, salvar, cancelar, restaurar, aviso, multitouch após personalizar, zonas mortas/opacidade), `test_touch_aim_audit`, e novos casos em `test_hud_refine_p1`/`test_hud_fan` (mana 3→10 centrada, moldura de vida, munição no segmento direito).
* 26 cenários visuais executados (nenhum erro novo; expectativas de jogo cumpridas): os 23 da V01 + `ui_polish_modals`, `ui_polish_touch_editor` (toque, simulado), `ui_polish_settings_desktop`. Proporções vistas: 16:9, 16:10, 20:9 (cenários de toque) e 960×540 / 1152×648 / 1280×720 (menus).
* `ritual_draw_flow` e `deck_fan_screen` seguem com `state=DIFF` contra baselines antigos gravados no Godot 4.7.2 (hoje 4.8, `sameEnv=false`); as expectativas dos cenários passam. Nada aprovado automaticamente.
* Capturas V01 × V02 (90 comparativos + 13 novas) em arquivo zip no Drive.

## Pendências / limites

* Entrada de toque **simulada**; o editor foi exercitado com eventos de mouse/toque simulados, não em aparelho físico (o arrasto no aparelho usa o mouse emulado do Godot).
* Telas ainda sem acabamento ornamental: morte, fim da demo, pausa legada do lobby, tutorial/diálogos. Botões de toque (círculos) seguem simples e semitransparentes, só com opacidade/tamanho/posição configuráveis.
* Dicas de teclado na mão do menu de pausa seguem em toque.
* Sensibilidade da mira (7.3): não implementada — a força do analógico só define distância em cartas de ponto no chão; as zonas mortas foram entregues.
* Resoluções 1920×1080 e telas muito estreitas só por testes de geometria (não por captura).
