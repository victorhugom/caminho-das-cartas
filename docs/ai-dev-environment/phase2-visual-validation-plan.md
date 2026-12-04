# Fase 2 — Plano técnico de validação visual (registro histórico)

> **Implementado na etapa 3** — veja [visual-validation.md](visual-validation.md). Este documento mantém os experimentos E1–E8 que fundamentaram o desenho (E1 headless=null, E2 janela OK, E3 Movie Maker 40/40 idêntico, etc.) e todas as medidas continuam válidas.

Objetivo: a IA executa o jogo/cenas, captura imagens reais, lê logs, simula entradas, compara antes/depois e
reproduz cenários de forma determinística. Abaixo: **o que foi medido** e **o que propor** a partir disso.

## 1. Experimentos realizados (testbed isolado, GPU RTX 3060, Vulkan/Forward+, Godot 4.7.2)

| # | Experimento | Resultado | Conclusão |
|---|---|---|---|
| E1 | `--headless` + `get_viewport().get_texture().get_image()` | `img = null` (renderer "dummy") | **Captura impossível em headless** |
| E2 | Janela real (`--resolution 1280x720`) + mesmo código, cena `lobby.tscn` | PNG 1280×720 (289 KB), quadro real do jogo (estátuas, vela, Lilia, HUD) — `omdc-captures\probe_viewport.png` | **Captura via Viewport funciona** com janela |
| E3 | Movie Maker: `--write-movie f.png --fixed-fps 30 --quit-after 40 res://levels/lobby.tscn` ×2 | 40 PNG + `f.wav` por execução; **40/40 quadros idênticos byte a byte** entre as execuções | **Reprodução determinística confirmada** (cena idle) |
| E4 | `ffmpeg -lavfi ssim / psnr` (já instalado, ffmpeg 9.0.2) | idênticos: SSIM 1.000000, PSNR ∞; quadro 0 × 39: SSIM 0.977 | Comparador pronto, sem dependência nova |
| E5 | Rodar o jogo no testbed com `config/use_custom_user_dir=true` | `user://` isolado (`OMdC_testbed`) | Saves reais do jogador **não** são tocados |
| E6 | Script `-s` (SceneTree) carregando o lobby | `Identifier not found: Globals` (autoloads indisponíveis na compilação em modo `-s`) | Não usar `-s` para cenas; usar execução normal + autoload de teste |
| E7 | Editor headless do testbed (`--headless --editor`) + servidor MCP fixado | `godot_status: connected`, 126 ferramentas | A IA pode usar o MCP **sem tocar no editor do usuário** |
| E8 | Fontes de não determinismo no código | só 4 chamadas: `void_boss.gd` (3× `randf_range/randi_range`), `card_hand.gd` (1× `randi_range`); `Time.get_*` só em logs do loading | Resolvível com `seed()` global no driver |

## 2. Viewport × captura da janela

| Critério | Viewport (`get_image`) / Movie Maker | Janela do SO (`PrintWindow`, `ffmpeg gdigrab`) |
|---|---|---|
| O que captura | exatamente os pixels renderizados do jogo | o que o SO compõe (bordas, DPI, overlays, outro app por cima) |
| Determinismo | alto (E3) | baixo (depende de foco, escala, compositor) |
| Funciona em headless | **não** (E1) | **não** (não há janela) |
| Precisa de janela visível/GPU | sim (abre janela, ~segundos) | sim |
| Captura o **editor** (UI do Godot) | não | sim |
| Uso recomendado | **padrão** para jogo e regressão visual | só para depurar o editor ou problemas de janela/DPI |

Decisão: **Viewport + Movie Maker como método principal**; captura de janela apenas como ferramenta auxiliar.
Em CI sem GPU/ display (ex.: runner Linux sem GPU) a regressão visual não roda — rodar só os testes lógicos headless.

## 3. Arquitetura proposta

```
tools\capture_scene.ps1 -Scene res://levels/lobby.tscn -Scenario tests\visual\scenarios\lobby_idle.json -Out <pasta>
   1. mirror → testbed (reuso do run_tests.ps1), user:// isolado, resolução fixa (ex.: 1280×720)
   2. registra no project.godot DO TESTBED o autoload ScenarioDriver (nunca no projeto vivo)
   3. Godot com --write-movie --fixed-fps 30 --quit-after N, timeout rígido, stdout/stderr em arquivos
   4. ScenarioDriver (tests\visual\scenario_driver.gd, versionado):
        seed(1234) · ações por quadro (Input.action_press/parse_input_event) · snapshots PNG em quadros-chave
        · dump JSON do estado (posição do jogador, vida, cartas, cena atual) · quit()
   5. compara com baseline (ffmpeg ssim/psnr + imagem de diferença `blend=difference`) · varre logs
tests\visual\baselines\*.png        # aprovados manualmente; versionar (Git LFS 3.7.1 já instalado) ou manter fora do repo
```

Cenários iniciais (pequenos, uma mecânica cada): `lobby_idle` (E3 já cobre), `lobby_walk_and_interact`
(W/A/S/D + `ui_interact` na Lilia → diálogo), `draw_cards` (`ui_draw_cards`), `attack_projectile` (`ui_attack`),
`pause_menu`, `death_screen`. Cada cenário = JSON de entradas por quadro + quadros a capturar.

### Cada requisito do pedido

| Requisito | Solução |
|---|---|
| Executar jogo/cenas específicas | `capture_scene.ps1` (cena como argumento) e `run_scene`/`run_project` do MCP no editor do testbed |
| Capturar imagens reais | Viewport/Movie Maker em janela (E2/E3) |
| Inspecionar erros e logs | stdout/stderr do Godot em arquivos + `get_debug_output` (MCP); falhar em `SCRIPT ERROR|ERROR:` fora de uma allowlist versionada (hoje: `VirtualJoystick`, `chair.tscn`) |
| Simular interações básicas | `ScenarioDriver` dentro do jogo (funciona em janela; **não** em headless — limitação do gdUnit/Godot) |
| Comparar antes/depois | `ffmpeg ssim` com limiar (proposta: SSIM ≥ 0,995 por quadro) + PNG de diferença para a IA "olhar" |
| Reprodução determinística | fixed-fps + `seed()` + resolução e renderer fixos + `user://` isolado + sem entrada humana |

## 4. Limitações e riscos (a validar na implementação)

1. **Hardware**: baselines dependem de GPU/driver/versão do Godot (aqui: RTX 3060, driver 610.88). Guardar esses
   metadados e usar tolerância SSIM; testar `--rendering-method gl_compatibility` como alternativa mais estável (hipótese **não testada**).
2. **Janela aparece** durante a captura (alguns segundos). Testar `--position` fora da tela / `--minimized`
   (não testado) para não atrapalhar o usuário.
3. **Determinismo comprovado só para cena ociosa** (E3). Precisa ser re-medido com inimigos, projéteis, partículas
   e entradas; as 4 fontes de aleatoriedade conhecidas serão fixadas por seed.
4. Cenas que usam `Time`/tween dependentes do relógio real ficam estáveis sob `--fixed-fps`, mas conferir caso a caso.
5. **Áudio**: Movie Maker grava WAV; não será comparado nesta etapa.
6. **Bloqueador atual**: o erro do `VirtualJoystick` (migração 4.7) entraria como erro de log em toda captura; deve
   estar na allowlist ou corrigido antes (ver migration-4.7-audit.md).
7. Mudar `project.godot` **só no testbed**; qualquer ferramenta que escreva no projeto vivo está fora do desenho.

## 5. Entregas e critérios de aceite

| Etapa | Entrega | Aceite |
|---|---|---|
| 2a (feito) | experimentos E1–E8 | números acima |
| 2b | `capture_scene.ps1` + `ScenarioDriver` + cenário `lobby_idle` | 2 execuções → hashes idênticos; log sem erros fora da allowlist |
| 2c | baselines + comparador SSIM + PNG de diferença | mudança deliberada de 1 sprite é detectada; ruído zero |
| 2d | cenários com entradas (andar, interagir, atacar, carta) | determinismo medido em ≥ 3 execuções por cenário |
| 2e | integração MCP (editor headless do testbed) e skill própria `godot-visual-validate` (auditada por você) | a IA roda captura → lê PNG → compara → relata sem intervenção |

Estimativa de risco: baixo para 2b–2c (provado por E2–E4), médio para 2d (entradas + física), baixo para 2e (E7).
