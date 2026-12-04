# VirtualJoystick × Godot 4.7.2 — correção e validação

Problema (confirmado pelo autor do addon: MarcoFazioRandom/Virtual-Joystick-Godot#107): o 4.7 criou uma classe
nativa `VirtualJoystick`; `addons/virtual_joystick/virtual_joystick.gd` declarava `class_name VirtualJoystick` ⇒
`Parse Error: Class "VirtualJoystick" hides a native class` e, no autoload `Hud`, `Trying to assign value of type
'Control' to a variable of type 'VirtualJoystick'`.

## Correção mínima aplicada (3 linhas de código + 1 comentário)

| Arquivo | Mudança |
|---|---|
| `addons/virtual_joystick/virtual_joystick.gd` | `class_name VirtualJoystick` → `class_name CardGameVirtualJoystick` (+ comentário com o motivo e o link) |
| `gui/hud.gd:7` | `@onready var virtual_joystick: VirtualJoystick` → `: CardGameVirtualJoystick` |
| `addons/virtual_joystick/test/player.gd:5,7` | 2 `@export var joystick_*` → `CardGameVirtualJoystick` (demo do próprio addon) |

**Todas as referências** foram mapeadas (`grep` case-sensitive por `VirtualJoystick` em todo o projeto exceto `.godot`):
essas 4 linhas + a própria declaração. As cenas (`HUD.tscn`, `virtual_joystick_scene.tscn`, `test/test.tscn`) referenciam
o **script por caminho**, não pelo nome da classe ⇒ não mudam. O plugin registra o tipo customizado `"Virtual Joystick"`
(com espaço; nome distinto, sem colisão). Aparência, parâmetros e comportamento são **idênticos**; o joystick nativo
**não** foi adotado. Nenhum asset, cena ou configuração foi alterado.

## Validação

| Camada | Resultado |
|---|---|
| Logs do motor antes → depois | os 2 erros (`hides a native class`, `Control → VirtualJoystick`) existiam no import e na execução do lobby; **sumiram** (logs de import, testes e dos 9 cenários) |
| gdUnit4 `tests/test_virtual_joystick.gd` (13 testes, **simulados**) | raiz da cena é `CardGameVirtualJoystick`; o registro global aponta o script ao novo nome e não colide com classe nativa; o `Hud` resolve o joystick com o tipo certo; configuração padrão preservada (deadzone 10, clamp 75, FIXED, ALWAYS, ações `ui_*`); toque na base → saída ≈ 0,31–0,46 e `ui_right` acionada; soltar → saída zero, ações liberadas, ponta e `_touch_index` restaurados; arrasto troca ações (direita→esquerda→cima); saída limitada a norma 1; deadzone sem saída; toque fora da base ignorado (modo FIXED); **segundo dedo ignorado** enquanto o primeiro está ativo e soltar o outro dedo não reseta; modo DYNAMIC move a base e a devolve; `use_input_actions=false` não toca o Input Map; o `Hud` segue o estado do joystick |
| Cenário visual `joystick_touch` (**pelo pipeline real do motor**) | layout mobile forçado visível; toque/arrasto/soltura injetados com `Input.parse_input_event`: saída (0,31,0) → (0,92,0) → (0,0,77) → (0,0); `is_pressed` true→false; o jogador anda e para; PNG mostra a ponta deslocada e os botões A/B/X/Y |

### Simulado × dispositivo físico

* **Simulado (feito):** lógica do joystick (testes diretos em `_input`) e entrega pelo pipeline de entrada do motor
  (eventos de toque injetados em janela real, com a conversão de coordenadas do `stretch`).
* **Não testado em dispositivo físico (pendente):** entrega de toque pelo SO Android/iOS, multitoque real, DPI/áreas
  seguras, desempenho, latência e o layout real (`OS.get_name()` em Android/iOS é quem exibe `MobileButtons`).
  Checklist para o teste manual: (1) joystick visível e centrado; (2) mover em 8 direções; (3) soltar para parar;
  (4) segundo dedo no botão de ataque enquanto move; (5) **tocar no joystick não deve atacar** (ver abaixo);
  (6) rotação do aparelho; (7) 5 min de jogo sem queda de FPS.

## Defeito A — tocar no joystick também atacava (CORRIGIDO na etapa 4)

**Causa (provada):** `ui_attack` inclui o botão esquerdo do mouse e o projeto mantém `input_devices/pointing/emulate_mouse_from_touch`
ligado (padrão), que converte cada toque em um clique de mouse **emulado** (`device = DEVICE_ID_EMULATION`). O toque no joystick
chegava ao `Player._input` como clique ⇒ `prepare_attack()`. Evidência antes: quadro 71 do cenário `touch_attack_inputs`
(`player_attacking=true` um quadro depois do toque) e no `joystick_touch`, movimento só no quadro 27.

**Por que NÃO desligar a emulação:** `Button`/`TextureButton` das cenas `landing`, `pauseScreen`, `deathScreen`, `deckBuilder` e `chatBox`
só reagem a eventos de mouse; sem a emulação, a UI deixaria de funcionar no celular. O ataque mobile já tem controle próprio:
`AttackButton` (`TouchScreenButton`, `action = ui_attack`), que envia `InputEventAction`, não mouse.

**Correção (4 linhas):** `Helper.is_touch_emulated_mouse(event)` (autoload `utils/helper.gd`) identifica o mouse sintetizado a partir de toque;
`player.gd` e `sausage_monster.gd` ignoram `ui_attack` vindo desse evento. Mouse **real** (desktop) e `AttackButton` continuam atacando;
o Input Map e as configurações do projeto não foram alterados.

| Verificação | Antes | Depois |
|---|---|---|
| Cenário `touch_attack_inputs` (6 asserções `expect`): clique de mouse real ataca · o joystick recebe o toque · **tocar no joystick não ataca** · `AttackButton` ataca com o joystick mantido · o joystick continua pressionado durante o ataque · solta ao final | **1 falha** (a do defeito, quadro 71); as outras 5 passam | **6/6** |
| `tests/test_input_filters.gd` (5): mouse emulado detectado; mouse real e outros eventos não filtrados; `ui_attack` segue em Espaço+mouse; emulação segue ligada | — | 5/5 |
| `joystick_touch` | movimento no quadro 27; 15 quadros atacando | movimento no quadro **15**; **0** quadros atacando (diferença **esperada**, aguarda aprovação do baseline) |

Ataques e movimento **simultâneos**: o joystick mantido não impede o ataque pelo botão e continua engajado durante o ataque; durante a
animação de ataque o jogador não se move (regra existente da mecânica, `player.gd:_physics_process`), e volta a andar ao terminar.
Continua **simulado**: falta confirmar em aparelho.

## Achado correlato (não corrigido)

`Hud._process` rotaciona o nó do HUD pelo ângulo do joystick (`rotation = output.angle()`): comportamento legado, registrado por
teste de caracterização (`test_hud_follows_joystick_state`); não parece intencional.
