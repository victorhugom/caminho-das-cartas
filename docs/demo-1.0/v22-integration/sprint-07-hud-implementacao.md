# Sprint 07 — Fase B: implementação da UI "Altar de Tarô"

Aprovada a proposta (`sprint-07-hud-proposta.md`) e as seis decisões. Nada de balanceamento, economia de mana, mecânicas ou
cartas novas foi alterado.

## Design system (`gui/ui_tokens.gd`, `UiTokens`)
Paleta, escala (carta 88×132, orbe 24 px, margem 24), tempos de animação, fonte Minecraft sem suavização, `Theme` em código
(Label/Button/Panel), ícones 16/24 px e partes da face V03 (`assets/cards/face_v03/`, `assets/gui/icons/`). Texturas usadas só em
`_draw()` ficam retidas em um cache forte (o cache de recursos é fraco e elas apareciam como retângulo branco).
Movimento reduzido: `UiTokens.reduce_motion` ou `OMDC_REDUCE_MOTION=1`.

## Componentes (todos leem `AbilityDef`; carta nova aparece na HUD e no inventário sem código específico)
| Componente | Papel |
|---|---|
| `CardWidget` (`card_widget.gd`) | A única carta: HUD, tiragem, coleção. Seleção, custo inteiro, usos, recarga (ampulheta + segundos), falta de mana (`-N`), esgotada (X) — cada estado muda uma forma, nunca só a cor |
| `ManaOrbs` | só unidades liberadas, enchimento radial, animação de nova unidade, anel de mana insuficiente |
| `AbilityHud` | mana sob os corações, mão de 3 cartas, selo "Inventário n/m", vinheta de vida crítica (≤2 terços), tremor/flash de dano e brilho de cura |
| `ReserveStack` | pilha física da reserva: 1 camada por carta até 16, deslocamentos de 1 px, estado vazio tracejado, riffle ao embaralhar; contagem exata abaixo |
| `ShuffleButton` | um só componente com estados habilitado (`-1`, "Revela outras 3") e desabilitado (X, "precisa de 2+") |
| `CardCompare` | colunas de largura fixa (a linha de recarga não sobrepõe mais), deltas sempre com sinal, verde = melhoria |
| `PickupCardView` | cartas no chão mostram nome/arte/usos da `CardDefinition`, não os números legados do `CardConfig` |

`CardDefinition` ganhou `face_art` e `short_name` (Básico). Vidinha segue com a arte legada na moldura V03 (sem arte V03 ainda).
Rótulos "MP" removidos (“+3 de mana”, “Recupera 3 de mana”). A legenda de controles aparece no primeiro minuto ou segurando **H**.
Os `.tres` legados de `cards/configs` foram mantidos (cenas/consumidores dependem deles).

## Playtest unificado
`.\tools\playtest.ps1 -Fresh -Ui` — mão Fogo/Água/Vento, reserva = resto do catálogo, regras reais. **Q** abre a tiragem.
F1/Shift+F1 dano · F2 cura · F3 recargas · F4 tamanho da reserva (0/1/3/7/9/todas) · F5 legenda · F6/F7 carta da arena · F9–F12 mana.

## Validação
Quick: lint/format limpos, 318 testes. Novos: `tests/test_ui_components.gd` (todas as cartas do catálogo, estados, pilha, botão,
comparação, tokens) e `tests/test_hud_ritual_ui.gd` (HUD e tiragem em um Player real). Visual: cenários `ritual_draw_flow`,
`mana_hud_units`, `deck_fan_screen`, `ability_mana_cooldown`, `damage_taken` mudam de propósito; **baselines NÃO aprovados**.

## Pendências
Arte V03 da Vidinha; baselines visuais; smoke com template real de release; ajuste fino da legenda (H) em mobile (não testado em aparelho).
