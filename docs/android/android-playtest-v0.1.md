# Relatório técnico — Android Playtest V0.1

Branch `feature/android-playtest` · Godot 4.7.2 · APK: `O-Misterio-das-Cartas-Android-Playtest-v0.1.apk` (86,1 MB)
SHA-256: `96615ea7421fc1ab9e8b18139d09f2c23bc1fdb855882f2c8ac68be5127e893f`
Assinatura: debug (Godot), esquemas v2+v3 verificados com `apksigner`. Pacote `com.omdc.misteriodascartas`, 0.1-playtest, ARM64, paisagem, API 24+, sem permissões.

## O que NÃO foi feito (leia primeiro)
- **Nenhum teste em aparelho físico.** `adb devices` estava vazio. O playtest físico está **PENDENTE** (`PLAYTEST_CHECKLIST.md`).
- **Desempenho em celular NÃO foi medido.** Métricas do desktop (i5-8400/RTX 3060) não valem como evidência mobile.
- Os gates do menu (MENU-G1..G10) seguem separados e pendentes de playtest humano; nada aqui os aprova.
- Baselines visuais não foram alteradas (nenhuma, inclusive as do Lobby).

## Evidências por nível (separadas)
| Nível | O que foi feito | Resultado |
|---|---|---|
| Unitário / integração (gdUnit4, desktop headless) | suíte completa exceto `test_ritual_drag.gd` | **798 casos, 0 falhas** (167 órfãos reportados pelo gdUnit) |
| Toque **simulado** (eventos sintéticos no desktop) | `test_touch_aim_router` (11), `test_touch_combat`, `test_touch_controls`, `test_touch_layout`, `test_menu_touch`; cenários `touch_hud_16x9/20x9/16x10` | passam |
| Emulador Android (API 34 x86_64, GPU do host, APK x86_64 **não** a entregue; a ARM64 entregue foi instalada e abriu via tradução ARM) | instalação, abertura, splash→menu→Novo jogo→Lobby, HUD de toque, analógico move o personagem (`adb input`) | funciona; capturas em `evidence/` |
| Hardware real | — | **NÃO EXECUTADO** |

Falhas/pendências de teste registradas à parte: `tests/test_ritual_drag.gd` estoura o tempo (também antes das minhas mudanças); `test_audio_system::test_user_volumes_...` falhou numa execução anterior e passou na final (instável, pré-existente).

## Achado do emulador
Com o GPU de **software** do emulador (swiftshader) a tela fica cinza: `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` num shader do canvas. Com o GPU do host o jogo renderiza normalmente. É um limite típico do rasterizador de software; GPUs de celulares reais costumam ter limites bem maiores, mas **não verificado**. Se algum aparelho mostrar tela cinza com esse erro no `adb logcat`, é o primeiro suspeito (shader mais pesado do canvas).
Também: no Lobby de um perfil novo não há cartas na mão (por desenho do início), então os botões de carta só aparecem após obter/equipar cartas; os controles das cartas foram verificados apenas por simulação.

## Etapa A — atomicidade das cargas
`Player._cast`: (1) valida (mana ou carga paga, cooldown, mira) → (2) emite o projétil/efeito → (3) só então `CardCharges.pay` cobra mana ou consome 1 carga. Tiro bloqueado, cancelado, pausa, ou carta trocada não cobra nada (`test_card_charges`, 12 casos; cenário `combat_aim_wall`). Uma carga consumida = um tiro; não há tiro grátis nem cobrança dupla coberta por teste. **Não** foi feita revisão por mutação (protocolo V2.2).

## Limitações conhecidas
1. **Cargas pagas se perdem ao salvar/carregar** (estado por unidade, nunca serializado; por decisão, sem redesenho do save).
2. Pausa e Mesa abrem o mesmo inventário/pausa (ambos mapeiam `ui_draw_cards`).
3. Indicadores de mira de vento/água são formas funcionais genéricas por módulo, sem arte própria.
4. Splash ainda diz "Pressione Enter, clique…" (aceita toque, texto não adaptado).
5. Cenários visuais de combate mudam por causa das luzes de carga no HUD e do tiro básico de 5 cargas; `ability_mana_cooldown`, `card_select_fire`, `ability_earth_wall`, `combat_walls_corners`, `ritual_draw_flow` também mudam de estado. Também divergem cenários que já divergiam antes (Lobby) e vários sem baseline. **Revisão humana necessária; nada foi aprovado.**
6. Renderer: Compatibility no mobile (só shaders `canvas_item` no projeto). A auditoria desktop (Compat × Forward+ ≈0,24/255 de diferença média) não é evidência de GPU móvel.
7. Chave de assinatura de debug; não é build de loja.

## Comandos
```
.\tools\android\export_apk.ps1                  # APK entregue (ARM64)
.\tools\android\export_apk.ps1 -EmulatorBuild   # APK x86_64 só para o emulador
```
